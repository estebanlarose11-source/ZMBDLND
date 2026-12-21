"""Exprimer le squelette en mètres avant import Interchange, sans modifier les sources."""
import json
import struct


def normaliser(source, fichier):
    brut = source.read_bytes()
    fin = 20 + struct.unpack_from('<I', brut, 12)[0]
    doc = json.loads(brut[20:fin])
    donnees = bytearray(brut[fin + 8:])
    racine, = doc['scenes'][doc.get('scene', 0)]['nodes']
    rig = doc['nodes'][racine]
    if rig.get('scale') != [.01, .01, .01]:
        raise ValueError('Échelle inattendue ' + str(source))
    del rig['scale']
    # Le repère du maillage conserve sa rotation. Les translations des os,
    # les positions et les poses inverses doivent toutes changer d'unité.
    positions = {p['attributes']['POSITION'] for m in doc['meshes'] for p in m['primitives']}
    for clip in doc['animations']:
        for c in clip['channels']:
            if c['target']['path'] == 'translation':
                positions.add(clip['samplers'][c['sampler']]['output'])
    for node in doc['nodes']:
        if 'translation' in node:
            node['translation'] = [x * .01 for x in node['translation']]
    matrices = {skin['inverseBindMatrices'] for skin in doc['skins']}
    for i in positions | matrices:
        acc = doc['accessors'][i]
        buf = doc['bufferViews'][acc['bufferView']]
        assert 'sparse' not in acc and acc['componentType'] == 5126
        offset = buf.get('byteOffset', 0) + acc.get('byteOffset', 0)
        stride = buf.get('byteStride', 64 if i in matrices else 12)
        for k in range(acc['count']):
            at = offset + k * stride + (48 if i in matrices else 0)
            vec = struct.unpack_from('<3f', donnees, at)
            struct.pack_into('<3f', donnees, at, *(x * .01 for x in vec))
        for key in ('min','max'):
            if key in acc:
                acc[key] = [x * .01 for x in acc[key]]
    meta = json.dumps(doc, separators=(',', ':')).encode()
    meta += b' ' * (-len(meta) % 4)
    fichier.parent.mkdir(parents=True, exist_ok=True)
    fichier.write_bytes(struct.pack('<4sIII4s', b'glTF', 2, 28+len(meta)+len(donnees), len(meta), b'JSON')
                        + meta + brut[fin:fin+8] + donnees)
