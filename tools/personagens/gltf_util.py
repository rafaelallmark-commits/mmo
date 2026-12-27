"""Leitura e escrita mínimas de glTF/GLB (numpy), para montar os corpos de client/assets/characters/heroes."""
import json
import os
import struct
import numpy as np

CT = {5120: 'i1', 5121: 'u1', 5122: '<i2', 5123: '<u2', 5125: '<u4', 5126: '<f4'}
NC = {'SCALAR': 1, 'VEC2': 2, 'VEC3': 3, 'VEC4': 4, 'MAT4': 16}


class Gltf:
    def __init__(self, path):
        raw = open(path, 'rb').read()
        if path.endswith('.glb'):
            n = struct.unpack('<I', raw[12:16])[0]
            self.j = json.loads(raw[20:20 + n])
            self.b = [raw[20 + n + 8:]]
        else:
            self.j = json.loads(raw)
            self.b = [open(os.path.join(os.path.dirname(path), x['uri']), 'rb').read() for x in self.j['buffers']]

    def acc(self, i):
        a = self.j['accessors'][i]
        v = self.j['bufferViews'][a['bufferView']]
        n = NC[a['type']]
        d = np.dtype(CT[a['componentType']])
        off = v.get('byteOffset', 0) + a.get('byteOffset', 0)
        st = v.get('byteStride') or d.itemsize * n
        buf = self.b[v['buffer']]
        if st == d.itemsize * n:
            r = np.frombuffer(buf, d, a['count'] * n, off).reshape(-1, n)
        else:
            r = np.stack([np.frombuffer(buf, d, n, off + k * st) for k in range(a['count'])])
        if a.get('normalized'):
            r = r.astype('f4') / np.iinfo(d).max
        return r

    def meshes(self):
        """nome do nó -> (vértices por atributo, índices, matrizes inversas) das malhas com pele."""
        out = {}
        for n in self.j['nodes']:
            if 'mesh' not in n or 'skin' not in n:
                continue
            p = self.j['meshes'][n['mesh']]['primitives'][0]
            at = {k: self.acc(v).copy() for k, v in p['attributes'].items() if k in ('POSITION', 'NORMAL', 'TEXCOORD_0', 'JOINTS_0', 'WEIGHTS_0')}
            sk = self.j['skins'][n['skin']]
            names = [self.j['nodes'][i]['name'] for i in sk['joints']]
            out[n['name']] = (at, self.acc(p['indices']).reshape(-1, 3).astype('u4').copy(), self.acc(sk['inverseBindMatrices']).copy(), names)
        return out


class Writer:
    def __init__(self):
        self.bin = bytearray()
        self.j = {'asset': {'version': '2.0', 'generator': 'cinzas tools/personagens'}, 'scene': 0, 'scenes': [{'nodes': []}],
                  'nodes': [], 'meshes': [], 'skins': [], 'materials': [], 'accessors': [], 'bufferViews': [], 'buffers': []}

    def acc(self, arr, typ, target=None, minmax=False):
        while len(self.bin) % 4:
            self.bin.append(0)
        raw = arr.tobytes()
        self.j['bufferViews'].append({'buffer': 0, 'byteOffset': len(self.bin), 'byteLength': len(raw), **({'target': target} if target else {})})
        self.bin += raw
        ct = {v: k for k, v in CT.items()}[arr.dtype.str.replace('|', '')]
        a = {'bufferView': len(self.j['bufferViews']) - 1, 'componentType': ct, 'count': arr.size // NC[typ], 'type': typ}
        if minmax:
            a['min'] = arr.min(0).tolist()
            a['max'] = arr.max(0).tolist()
        self.j['accessors'].append(a)
        return len(self.j['accessors']) - 1

    def save(self, path):
        while len(self.bin) % 4:
            self.bin.append(0)
        self.j['buffers'] = [{'byteLength': len(self.bin)}]
        t = json.dumps({k: v for k, v in self.j.items() if v != []}, separators=(',', ':')).encode()
        t += b' ' * (-len(t) % 4)
        with open(path, 'wb') as f:
            f.write(struct.pack('<III', 0x46546C67, 2, 12 + 8 + len(t) + 8 + len(self.bin)))
            f.write(struct.pack('<II', len(t), 0x4E4F534A) + t + struct.pack('<II', len(self.bin), 0x004E4942) + self.bin)


def cut(at, tri, keep):
    """Fica só com os triângulos marcados e descarta os vértices que sobram."""
    tri = tri[keep]
    used, inv = np.unique(tri, return_inverse=True)
    return {k: v[used] for k, v in at.items()}, inv.reshape(-1, 3).astype('u4')
