"""Leitura das fontes dos heróis (VRM 0 do VRoid, GLB com esqueleto Biped/próprio, GLB sem esqueleto) numa forma só:
peças com vértices em metros, +Y para cima e +Z para a frente, pesos por osso com os nomes do esqueleto do jogo e as
juntas (posições) da pose do arquivo. As fontes não vão para o repositório; ver heroes/LICENCA.txt."""
import io
import json
import re
import struct
import numpy as np
from PIL import Image
from gltf_util import Gltf

FINGERS = {'Thumb': 'thumb', 'Index': 'index', 'Middle': 'middle', 'Ring': 'ring', 'Little': 'pinky'}
VRM = {'hips': 'pelvis', 'spine': 'spine_01', 'chest': 'spine_02', 'upperChest': 'spine_03', 'neck': 'neck_01', 'head': 'Head'}
for s in ('left', 'right'):
    q = s[0]
    VRM.update({s + 'Shoulder': 'clavicle_' + q, s + 'UpperArm': 'upperarm_' + q, s + 'LowerArm': 'lowerarm_' + q, s + 'Hand': 'hand_' + q,
                s + 'UpperLeg': 'thigh_' + q, s + 'LowerLeg': 'calf_' + q, s + 'Foot': 'foot_' + q, s + 'Toes': 'ball_' + q})
    for f, g in FINGERS.items():
        for k, n in enumerate(('Proximal', 'Intermediate', 'Distal')):
            VRM[s + f + n] = '%s_0%d_%s' % (g, k + 1, q)

BIP = {'Pelvis': 'pelvis', 'Spine': 'spine_01', 'Spine1': 'spine_03', 'Neck': 'neck_01', 'Head': 'Head'}
for q in 'LR':
    l = q.lower()
    BIP.update({q + ' Clavicle': 'clavicle_' + l, q + ' UpperArm': 'upperarm_' + l, q + ' Forearm': 'lowerarm_' + l, q + ' Hand': 'hand_' + l,
                q + ' Thigh': 'thigh_' + l, q + ' Calf': 'calf_' + l, q + ' Foot': 'foot_' + l, q + ' Toe0': 'ball_' + l})
    for i, g in enumerate(('thumb', 'index', 'middle', 'ring', 'pinky')):
        for k, e in enumerate(('', '1', '2')):
            BIP['%s Finger%d%s' % (q, i, e)] = '%s_0%d_%s' % (g, k + 1, l)
PAL = {'hips': 'pelvis', 'spine': 'spine_01', 'chest': 'spine_03', 'neck': 'neck_01', 'head': 'Head'}
for q in 'LR':
    l = q.lower()
    PAL.update({q + '_shoulder': 'clavicle_' + l, q + '_arm': 'upperarm_' + l, q + '_elbow': 'lowerarm_' + l, q + '_wrist': 'hand_' + l,
                q + '_leg': 'thigh_' + l, q + '_knee': 'calf_' + l, q + '_ankle': 'foot_' + l, q + '_foot': 'ball_' + l})
    for a, g in (('thumb', 'thumb'), ('point', 'index'), ('middle', 'middle'), ('ring', 'ring'), ('pink', 'pinky')):
        for k in '123':
            PAL['%s_%s%s' % (q, a, k)] = '%s_0%s_%s' % (g, k, l)


def load(f):
    raw = open(f, 'rb').read()
    n = struct.unpack('<I', raw[12:16])[0]
    g = Gltf.__new__(Gltf)
    g.j = json.loads(raw[20:20 + n])
    g.b = [raw[20 + n + 8:]]
    return g


def image(g, i):
    im = g.j['images'][i]
    v = g.j['bufferViews'][im['bufferView']]
    o = v.get('byteOffset', 0)
    return Image.open(io.BytesIO(g.b[0][o:o + v['byteLength']])).convert('RGBA')


def globals_(g):
    W = [None] * len(g.j['nodes'])
    P = [-1] * len(g.j['nodes'])

    def loc(n):
        if 'matrix' in n:
            return np.array(n['matrix'], 'f8').reshape(4, 4).T
        m = np.eye(4)
        x, y, z, w = n.get('rotation', [0, 0, 0, 1])
        m[:3, :3] = [[1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w)], [2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w)],
                     [2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y)]]
        m[:3, :3] *= np.array(n.get('scale', [1, 1, 1]))
        m[:3, 3] = n.get('translation', [0, 0, 0])
        return m

    def go(i, p, M):
        W[i] = M @ loc(g.j['nodes'][i])
        P[i] = p
        for c in g.j['nodes'][i].get('children', []):
            go(c, i, W[i])
    for r in g.j['scenes'][g.j.get('scene', 0)]['nodes']:
        go(r, -1, np.eye(4))
    return W, P


class Source:
    """prims: [{name, mat, img (índice), V, N, UV, F, bones [nomes], J (n,4), W (n,4), morphs {nome: dV}}];
    joints: osso -> posição; extra: junta solta (cabelo, saia) -> (pai, posição); springs: raízes das juntas soltas."""

    def __init__(self, path, kind, height=None):
        self.g = g = load(path)
        self.W, self.P = globals_(g)
        self.joints, self.extra, self.springs, self.prims = {}, {}, [], []
        self._img = {}
        names = {}
        flip = np.eye(3)
        ground = 0.0
        if kind == 'vrm':
            v = g.j['extensions']['VRM']
            for b in v['humanoid']['humanBones']:
                if b['bone'] in VRM:
                    names[b['node']] = VRM[b['bone']]
            if not any(x == 'spine_03' for x in names.values()):
                names = {k: ('spine_03' if x == 'spine_02' else x) for k, x in names.items()}
            flip = np.diag([-1.0, 1.0, -1.0])
            for bg in v['secondaryAnimation']['boneGroups']:
                self.springs += [g.j['nodes'][i].get('name', str(i)) + '#%d' % i for i in bg['bones']]
        elif kind in ('bip', 'pal'):
            T = BIP if kind == 'bip' else PAL
            for i, n in enumerate(g.j['nodes']):
                nm = re.sub(r'_\d+$', '', n.get('name', '')).replace('Bip001 ', '')
                if nm in T and T[nm] not in names.values():
                    names[i] = T[nm]
        self.names = names
        # Biped e afins: usa a pose de repouso do esqueleto (braços abertos), não a pose em que o arquivo foi salvo
        repouso = kind in ('bip', 'pal')
        if repouso:
            sk0 = g.j['skins'][0]
            m = g.acc(sk0['inverseBindMatrices']).reshape(-1, 4, 4).transpose(0, 2, 1).astype('f8')
            for k, i in enumerate(sk0['joints']):
                if self.W[i] is not None and abs(np.linalg.det(m[k])) > 1e-12:
                    self.W[i] = np.linalg.inv(m[k])
        for i, nm in names.items():
            self.joints[nm] = flip @ self.W[i][:3, 3]
        near = {}

        def anc(i):
            """osso do jogo mais perto subindo a árvore"""
            while i >= 0 and i not in names:
                i = self.P[i]
            return names.get(i)
        jointname = {}
        joints = sorted({j for s in g.j.get('skins', []) for j in s['joints']})
        for i in joints:
            if i in names:
                jointname[i] = names[i]
                continue
            nm = g.j['nodes'][i].get('name', str(i)) + '#%d' % i
            jointname[i] = nm
            p = self.P[i]
            self.extra[nm] = (names[p] if p in names else (g.j['nodes'][p].get('name', '') + '#%d' % p if p in joints else anc(i)), flip @ self.W[i][:3, 3], anc(i))
        mats = {i: m.get('name', '') for i, m in enumerate(g.j.get('materials', []))}
        for ni, n in enumerate(g.j['nodes']):
            if 'mesh' not in n or self.W[ni] is None:
                continue
            mesh = g.j['meshes'][n['mesh']]
            sk = g.j['skins'][n['skin']] if 'skin' in n else None
            for p in mesh['primitives']:
                at = p['attributes']
                F = g.acc(p['indices']).reshape(-1, 3).astype('i8') if 'indices' in p else np.arange(len(g.acc(at['POSITION']))).reshape(-1, 3)
                used, F = np.unique(F, return_inverse=True)
                F = F.reshape(-1, 3)
                V = g.acc(at['POSITION'])[used].astype('f8')
                N = g.acc(at['NORMAL'])[used].astype('f8')
                UV = g.acc(at['TEXCOORD_0'])[used].astype('f8') if 'TEXCOORD_0' in at else np.zeros((len(V), 2))
                mo = {}
                tn = p.get('extras', {}).get('targetNames') or mesh.get('extras', {}).get('targetNames') or []
                for k, t in enumerate(p.get('targets', [])):
                    if k < len(tn) and 'POSITION' in t:
                        a = g.j['accessors'][t['POSITION']]
                        mo[tn[k]] = (g.acc(t['POSITION'])[used].astype('f8') if 'bufferView' in a else np.zeros_like(V))
                if sk:
                    ibm = g.acc(sk['inverseBindMatrices']).reshape(-1, 4, 4).transpose(0, 2, 1).astype('f8')
                    B = np.stack([(self.W[j] if self.W[j] is not None else np.eye(4)) @ ibm[k] for k, j in enumerate(sk['joints'])])
                    J = g.acc(at['JOINTS_0'])[used].astype(int)
                    W = g.acc(at['WEIGHTS_0'])[used].astype('f8')
                    W /= np.maximum(W.sum(1, keepdims=True), 1e-9)
                    M = (B[J] * W[..., None, None]).sum(1)
                    bones = [jointname[j] for j in sk['joints']]
                else:
                    M = np.broadcast_to(self.W[ni], (len(V), 4, 4))
                    J = np.zeros((len(V), 4), int)
                    W = np.zeros((len(V), 4))
                    W[:, 0] = 1
                    bones = [None]
                V = np.einsum('nij,nj->ni', M[:, :3, :3], V) + M[:, :3, 3]
                N = np.einsum('nij,nj->ni', M[:, :3, :3], N)
                N /= np.maximum(np.linalg.norm(N, axis=1, keepdims=True), 1e-9)
                mo = {k: np.einsum('nij,nj->ni', M[:, :3, :3], d) @ flip.T for k, d in mo.items()}
                mt = g.j['materials'][p['material']] if 'material' in p else {}
                t = mt.get('pbrMetallicRoughness', {}).get('baseColorTexture', {}).get('index')
                if t is None:
                    t = mt.get('emissiveTexture', {}).get('index')
                self.prims.append(dict(name=mesh.get('name', ''), mat=mt.get('name', '').replace(' (Instance)', ''), img=g.j['textures'][t]['source'] if t is not None else None,
                                       V=V @ flip.T, N=N @ flip.T, UV=UV, F=F, bones=bones, J=J, W=W, morphs=mo))
        if height:   # fontes em centímetros ou fora da origem: assenta no chão, com a altura pedida
            lo = min(p['V'][:, 1].min() for p in self.prims)
            hi = max(p['V'][:, 1].max() for p in self.prims)
            k = height / (hi - lo)
            c = np.array([0, lo, 0.0])
            z = np.concatenate([p['V'][:, 2] for p in self.prims])
            c[2] = (z.min() + z.max()) / 2 if kind == 'solto' else 0.0
            for p in self.prims:
                p['V'] = (p['V'] - c) * k
            self.joints = {b: (q - c) * k for b, q in self.joints.items()}
            self.extra = {b: (a, (q - c) * k, h) for b, (a, q, h) in self.extra.items()}

    def image(self, i):
        if i not in self._img:
            self._img[i] = image(self.g, i)
        return self._img[i]
