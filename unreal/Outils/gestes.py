"""Convertir les mouvements de doigts et de chargeur en coordonnées locales de la vue FPS.
Un os par influence réelle du fichier source. Les os de contrôle ne sont pas exportés.
"""
from pathlib import Path
import copy
import struct
import json
import numpy as np


def quat(rot):
    # Choisir la composante dominante évite l'instabilité près d'un demi-tour.
    m = rot
    d = np.diag(m)
    q = np.empty(4)
    q[3] = np.sqrt(max(0, 1 + d.sum())) / 2
    if q[3] > .25:
        q[:3] = np.array([m[2,1]-m[1,2],m[0,2]-m[2,0],m[1,0]-m[0,1]])/(4*q[3])
    else:
        i = d.argmax()
        j, k = (i+1)%3, (i+2)%3
        q[i] = np.sqrt(max(0, 1 + d[i] - d[j] - d[k])) / 2
        q[j] = (m[j,i]+m[i,j])/(4*q[i])
        q[k] = (m[k,i]+m[i,k])/(4*q[i])
        q[3] = (m[k,j]-m[j,k])/(4*q[i])
    return q/np.linalg.norm(q)


def exporter(path, original, data, read, idle, rotation, scale, center, matrix):
    j = copy.deepcopy(original)
    nodes = j['nodes']
    parts = []
    used = set()
    for node in nodes:
        if 'mesh' not in node:
            continue
        skin = node['skin']
        for prim in j['meshes'][node['mesh']]['primitives']:
            a = prim['attributes']
            weights = read(a['WEIGHTS_0'])
            joints = read(a['JOINTS_0'])
            used.update((skin, int(i)) for i in np.unique(joints[weights>0]))
            parts.append((prim, skin, weights, joints))

    def store(values, kind, dtype='<f4'):
        values = np.asarray(values, dtype=dtype)
        data.extend(bytes(-len(data)%4))
        j['bufferViews'].append(dict(buffer=0,byteOffset=len(data),byteLength=values.nbytes))
        data.extend(values.tobytes())
        a = dict(bufferView=len(j['bufferViews'])-1,componentType=5126 if dtype=='<f4' else 5123,
                 count=len(values),type=kind)
        if kind in ('VEC3','SCALAR'):
            a.update(min=values.min(axis=0).tolist(),max=values.max(axis=0).tolist())
        j['accessors'].append(a)
        return len(j['accessors'])-1

    # C est la transformation qui centre la vue statique sur le canon.
    C = np.eye(4)
    C[:3,:3] = scale*rotation
    C[:3,3] = -scale*rotation@center
    inv = [read(s['inverseBindMatrices']).reshape(-1,4,4).transpose(0,2,1) for s in j['skins']]
    used = sorted(used)
    bones = [j['skins'][s]['joints'][i] for s,i in used]
    # Les sommets et les poses d'origine peuvent avoir des échelles différentes.
    # Placer les sommets avec un repère commun par peau, puis annuler ce repère
    # à droite des matrices de déformation. Le résultat conserve chaque influence.
    bases = {}
    for s,i in used:
        if s not in bases:
            bases[s] = C @ idle[j['skins'][s]['joints'][i]] @ inv[s][i]
    bind = np.stack([inv[s][i] @ np.linalg.inv(bases[s]) for s,i in used])
    primitives = []
    for prim,skin,w,joints in parts:
        a = prim['attributes']
        ids = np.zeros_like(joints,dtype='<u2')
        for index,(s,i) in enumerate(used):
            if s==skin:
                ids[joints==i]=index+1
        M = bases[skin]
        v = read(a['POSITION']) @ M[:3,:3].T + M[:3,3]
        normal = read(a['NORMAL']) @ np.linalg.inv(M[:3,:3])
        normal /= np.maximum(1e-8,np.linalg.norm(normal,axis=1,keepdims=True))
        attrs = {k:v for k,v in a.items() if k.startswith('TEXCOORD_')}
        attrs.update(POSITION=store(v,'VEC3'),NORMAL=store(normal,'VEC3'),
                     WEIGHTS_0=store(w,'VEC4'),JOINTS_0=store(ids,'VEC4','<u2'))
        primitives.append(dict(prim,attributes=attrs))

    clips = []
    for title,keys in [('Recharger',['reload']),('Tirer',['shot','fire_loop','fire'])]:
        clip = next((a for key in keys for a in original['animations'] if key in a['name'].lower()),None)
        if not clip:
            continue
        channels = []
        for field in clip['channels']:
            t = field['target']
            sampler = clip['samplers'][field['sampler']]
            times = read(sampler['input']).ravel()
            values = read(sampler['output']).astype(float)
            channels.append((t['node'],t['path'],times,values))
        duration = max(c[2][-1] for c in channels)
        frames = np.linspace(0,duration,round(duration*30)+1)
        poses=[]
        local = copy.deepcopy(nodes)
        for t in frames:
            for i,key,times,values in channels:
                hi = np.searchsorted(times,t).clip(0,len(times)-1)
                lo = max(0, hi-1)
                k = np.clip((t-times[lo])/max(1e-8,times[hi]-times[lo]),0.,1.)
                a,b = values[lo],values[hi]
                if key=='rotation' and a@b < 0:
                    b = -b
                v = a*(1-k)+b*k
                local[i][key] = v/np.linalg.norm(v) if key=='rotation' else v
            W = {}
            def walk(i,parent):
                W[i] = parent @ matrix(local[i])
                for child in local[i].get('children',[]):
                    walk(child,W[i])
            for i in j['scenes'][j.get('scene',0)]['nodes']:
                walk(i,C)
            poses.append(np.stack([W[i] for i in bones]) @ bind)
        poses = np.asarray(poses)
        assert np.isfinite(poses).all()
        timeline = store(frames[:,None], 'SCALAR')
        anim = dict(name=title, samplers=[], channels=[])
        for i in range(len(used)):
            r = poses[:,i,:3,:3]
            sizes = np.linalg.norm(r,axis=1)
            q = np.stack([quat(m) for m in r/np.maximum(sizes[:,None,:],1e-9)])
            for k in range(1,len(q)):
                if q[k]@q[k-1]<0:
                    q[k]*=-1
            for key,vals in [('translation',poses[:,i,:3,3]),('rotation',q),('scale',sizes)]:
                if key=='scale' and np.allclose(vals,1,atol=.0002):
                    continue
                anim['channels'].append(dict(sampler=len(anim['samplers']),target=dict(node=i+1,path=key)))
                anim['samplers'].append(dict(input=timeline,output=store(vals,'VEC4' if key=='rotation' else 'VEC3'),interpolation='LINEAR'))
        clips.append(anim)
    name = 'Gestes_'+path.stem
    count = len(used)+1
    j['nodes'] = [dict(name='Racine', children=list(range(1,count)))] + [dict(name='Os_%03d'%i) for i in range(1,count)]
    j['nodes'].append(dict(name=name,mesh=0,skin=0))
    j['meshes'] = [dict(name=name,primitives=primitives)]
    j['scenes'] = [dict(nodes=[0,count])]
    j['scene']=0
    j['skins']=[dict(joints=list(range(count)),skeleton=0,
                     inverseBindMatrices=store(np.tile(np.eye(4).reshape(1,16),(count,1)),'MAT4'))]
    j['animations']=clips
    j['buffers'][0]['byteLength']=len(data)
    meta=json.dumps(j,separators=(',',':')).encode()
    meta+=b' '*(-len(meta)%4)
    dest=Path(__file__).resolve().parents[1]/'ZMBLAND/Saved/Gestes'
    dest.mkdir(exist_ok=True,parents=True)
    (dest/(name+'.glb')).write_bytes(struct.pack('<4sIII4s',b'glTF',2,28+len(meta)+len(data),len(meta),b'JSON')+meta+struct.pack('<I4s',len(data),b'BIN\0')+data)
    print(name,count,len(clips))
