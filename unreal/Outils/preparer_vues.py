"""Prépare des GLB statiques à partir des poses de repos. Python 3 + numpy."""
from pathlib import Path
import json, struct, sys
import copy
import numpy as np

def matrix(n):
    if 'matrix' in n:
        return np.array(n['matrix']).reshape(4,4).T
    x,y,z,w = n.get('rotation',[0,0,0,1])
    r = np.eye(4)
    r[:3,:3] = np.array([[1-2*(y*y+z*z),2*(x*y-z*w),2*(x*z+y*w)],
                         [2*(x*y+z*w),1-2*(x*x+z*z),2*(y*z-x*w)],
                         [2*(x*z-y*w),2*(y*z+x*w),1-2*(x*x+y*y)]])*n.get('scale',[1,1,1])
    r[:3,3] = n.get('translation',[0,0,0])
    return r

def bake(path):
    raw=path.read_bytes()
    end=20+struct.unpack_from('<I',raw,12)[0]
    j=json.loads(raw[20:end])
    data=bytearray(raw[end+8:])
    nodes=copy.deepcopy(j['nodes'])
    def read(i):
        a=j['accessors'][i]
        v=j['bufferViews'][a['bufferView']]
        d=np.dtype({5121:'u1',5123:'<u2',5125:'<u4',5126:'<f4'}[a['componentType']])
        size={'VEC2':2,'VEC3':3,'VEC4':4,'MAT4':16,'SCALAR':1}[a['type']]
        values=np.ndarray((a['count'],size),d,data,v.get('byteOffset',0)+a.get('byteOffset',0),
                          (v.get('byteStride',size*d.itemsize),d.itemsize)).copy()
        return values/np.iinfo(d).max if a.get('normalized') else values
    clips=j.get('animations',[])
    if clips and "--corps" not in sys.argv:
        clip=next((c for c in clips if 'idle' in c['name'].lower()),clips[0])
        for c in clip['channels']:
            t=c['target']
            samp=clip['samplers'][c['sampler']]
            vals=read(samp['output'])
            nodes[t['node']][t['path']]=vals[-1 if path.stem=='m4a1' else 0]
    world={}
    def walk(k,m):
        world[k]=m@matrix(nodes[k])
        for child in nodes[k].get('children',[]): walk(child,world[k])
    for k in j['scenes'][j.get('scene',0)]['nodes']: walk(k,np.eye(4))
    parts=[]
    for k,n in enumerate(nodes):
        if 'mesh' not in n or k not in world: continue
        for prim in j['meshes'][n['mesh']]['primitives']:
            a=prim['attributes']
            mat=world[k][None,:,:]
            if 'skin' in n:
                skin=j['skins'][n['skin']]
                joint=np.array([world[i] for i in skin['joints']])@read(skin['inverseBindMatrices']).reshape(-1,4,4).transpose(0,2,1)
                mat=(joint[read(a['JOINTS_0'])]*read(a['WEIGHTS_0'])[:,:,None,None]).sum(axis=1)
            pos=(mat[:,:3,:3]@read(a['POSITION'])[:,:,None])[:,:,0]+mat[:,:3,3]
            norm=(mat[:,:3,:3]@read(a['NORMAL'])[:,:,None])[:,:,0]
            norm/=np.maximum(1e-10,np.linalg.norm(norm,axis=1,keepdims=True))
            parts.append((n['mesh'],prim,pos,norm))
    name=path.stem
    if '--corps' in sys.argv:
        from poses_sol import coucher
        parts = coucher(parts, name)
        center,scale,rot,arms = np.zeros(3),1.,np.eye(3),[]
    else:
        arms={'deagle':range(5),'scorpion':range(1,6),'m4a1':[0,1],'spas12':[0,1]}.get(name,[0] if clips else [])
        gun=np.vstack([p for i,_,p,_ in parts if i not in arms])
        low,high=gun.min(0),gun.max(0)
        print(name,low.round(3),high.round(3),'arms',np.vstack([p for i,_,p,_ in parts if i in arms]).mean(0).round(2) if arms else '')
        # cm de longueur en jeu, pivot au centre de l'arme, canon vers +X.
        lengths=dict(xd=21,deagle=27,ak74=93,m4a1=84,m134=88,saiga=78,scorpion=68,kdw=37,spas12=96,sniper=112)
        if name=='deagle':
            low=np.vstack([p for i,_,p,_ in parts if i in (5,6)]).min(0)
        scale=lengths.get(name,100*(high-low)[2])/(100*(high-low)[2])
        center=(high+low)/2
        rot=np.array([[0,0,1],[0,1,0],[-1,0,0]])
        if '--gestes' in sys.argv:
            if not clips or any('mesh' in n and 'skin' not in n for n in j['nodes']):
                return
            from gestes import exporter
            exporter(path, j, data, read, world, rot, scale, center, matrix)
            return
    def append(v):
        data.extend(bytes(-len(data)%4))
        j['bufferViews'].append(dict(buffer=0,byteOffset=len(data),byteLength=v.size*4))
        data.extend(v.astype('<f4').tobytes())
        j['accessors'].append(dict(bufferView=len(j['bufferViews'])-1,componentType=5126,count=len(v),
                                   type='VEC3',min=v.min(0).tolist(),max=v.max(0).tolist()))
        return len(j['accessors'])-1
    pieces=[]
    for i,prim,p,norm in parts:
        a=prim['attributes']
        attrs={k:v for k,v in a.items() if k.startswith('TEXCOORD_')}
        attrs.update(POSITION=append(((p-center)*scale)@rot.T),NORMAL=append(norm@rot.T))
        pieces.append((i,dict(prim,attributes=attrs)))
    for key in ('animations','skins','cameras'): j.pop(key,None)
    j.update(nodes=[dict(mesh=0,name=name)],scenes=[dict(nodes=[0])],scene=0)
    j['buffers'][0]['byteLength']=len(data)
    for prefix in (['Corps'] if '--corps' in sys.argv else ['Sol','Vue'] if clips else ['Sol']):
        label=prefix+'_'+name
        j['nodes'][0]['name']=label
        j['meshes']=[dict(name=label,primitives=[q for i,q in pieces if prefix=='Vue' or i not in arms])]
        meta=json.dumps(j,separators=(',',':')).encode()
        meta+=b' '*(-len(meta)%4)
        blob=struct.pack('<4sIII4s',b'glTF',2,28+len(meta)+len(data),len(meta),b'JSON')+meta+struct.pack('<I4s',len(data),b'BIN\0')+data
        dest=base.parents[1]/'ZMBLAND'/'Saved'/('CorpsGLB' if prefix=='Corps' else 'ArmesGLB')
        dest.mkdir(exist_ok=True)
        (dest/(label+'.glb')).write_bytes(blob)

if __name__=='__main__':
    base=Path(__file__).resolve().parents[1]/'Import'/'Sources'
    if '--corps' in sys.argv:
        for name in ['blouse', 'ouvrier', 'policier', 'soldat']:
            bake(base/'zombies3d'/(name+'.glb'))
        sys.exit(0)
    for folder in ['armes','bricole']:
        for path in (base/folder).glob('*.glb'): bake(path)
