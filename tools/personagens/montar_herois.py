"""Monta os heróis e os moradores: junta as camadas de herois_receitas.py (corpo, roupa, cabelo, armadura), passa tudo
para o esqueleto do jogo (os eixos de osso de homem.glb, com as medidas de cada corpo), tinge as texturas, empacota em
poucas texturas e escreve <destino>/<nome>.glb, as imagens (PNG, para converter com empacotar_texturas.gd) e um JSON
com as correntes de mola e as cores médias de cada região.
Uso: python3 -I tools/personagens/montar_herois.py <raiz das fontes> <pasta de trabalho> [nome ...]
"""
import ctypes
import json
import os
import re
import sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np
from PIL import Image
from scipy import ndimage
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components
from scipy.spatial import cKDTree
import meshoptimizer
from meshoptimizer._loader import lib as meshopt
from gltf_util import Gltf, Writer
from herois_fontes import Source
import herois_receitas as R
import pintar_rosto as PR
import mechas

AQUI = os.path.dirname(os.path.abspath(__file__))
REF = os.path.join(AQUI, 'esqueleto.json')
LADOS = ('l', 'r')
DEDOS = ('thumb', 'index', 'middle', 'ring', 'pinky')
FILHO = {}
for s in LADOS:
    FILHO.update({'upperarm_' + s: 'lowerarm_' + s, 'lowerarm_' + s: 'hand_' + s, 'hand_' + s: 'middle_01_' + s, 'thigh_' + s: 'calf_' + s, 'calf_' + s: 'foot_' + s})
    for d in DEDOS:
        FILHO.update({'%s_01_%s' % (d, s): '%s_02_%s' % (d, s), '%s_02_%s' % (d, s): '%s_03_%s' % (d, s)})
MORFOS = {'pisca': ('EYE_Close', 'BLK_Close', 'EYE_Extra_Close'), 'feliz': ('ALL_Fun',), 'bravo': ('ALL_Angry',), 'triste': ('ALL_Sorrow',), 'boca': ('MTH_A',)}


def rot(a, b):
    """menor rotação que leva a direção a na b"""
    a, b = a / np.linalg.norm(a), b / np.linalg.norm(b)
    v, c = np.cross(a, b), a @ b
    k = np.array([[0, -v[2], v[1]], [v[2], 0, -v[0]], [-v[1], v[0], 0]])
    return np.eye(3) + k + k @ k / (1 + c) if c > -0.9999 else np.diag([1, -1, -1.0])


def quat(m):
    q = np.array([1 + m[0, 0] + m[1, 1] + m[2, 2], 1 + m[0, 0] - m[1, 1] - m[2, 2], 1 - m[0, 0] + m[1, 1] - m[2, 2], 1 - m[0, 0] - m[1, 1] + m[2, 2]])
    i = int(q.argmax())
    s = 2 * np.sqrt(q[i])
    r = [[s / 4, (m[2, 1] - m[1, 2]) / s, (m[0, 2] - m[2, 0]) / s, (m[1, 0] - m[0, 1]) / s], [(m[2, 1] - m[1, 2]) / s, s / 4, (m[0, 1] + m[1, 0]) / s, (m[0, 2] + m[2, 0]) / s],
         [(m[0, 2] - m[2, 0]) / s, (m[0, 1] + m[1, 0]) / s, s / 4, (m[1, 2] + m[2, 1]) / s], [(m[1, 0] - m[0, 1]) / s, (m[0, 2] + m[2, 0]) / s, (m[1, 2] + m[2, 1]) / s, s / 4]][i]
    return [float(r[1]), float(r[2]), float(r[3]), float(r[0])]


class Esqueleto:
    """ossos do jogo: nomes, pais, base global de repouso e posições de homem.glb"""

    def __init__(self):
        d = json.load(open(REF))
        self.nomes = [o['nome'] for o in d]
        self.pai = {o['nome']: o['pai'] for o in d}
        self.base = {o['nome']: np.array(o['base']) for o in d}
        self.pos = {o['nome']: np.array(o['pos']) for o in d}


ESQ = Esqueleto()


def completar(J):
    """juntas que a fonte não tem: interpoladas ou postas nas proporções do esqueleto do jogo"""
    J = {k: np.array(v, 'f8') for k, v in J.items()}
    if 'spine_02' not in J and 'spine_01' in J and 'spine_03' in J:
        J['spine_02'] = J['spine_01'] * .5 + J['spine_03'] * .5
    if 'spine_03' not in J and 'spine_02' in J:
        J['spine_03'] = J['spine_02'] * .45 + J['neck_01'] * .55
    for s in LADOS:
        if 'ball_' + s not in J and 'foot_' + s in J:
            J['ball_' + s] = J['foot_' + s] * [1, .4, 1] + [0, 0, .12]
        if 'hand_' + s in J:
            k = np.linalg.norm(J['hand_' + s] - J['lowerarm_' + s]) / np.linalg.norm(ESQ.pos['hand_' + s] - ESQ.pos['lowerarm_' + s])
            G = rot(ESQ.pos['hand_' + s] - ESQ.pos['lowerarm_' + s], J['hand_' + s] - J['lowerarm_' + s])
            for d in DEDOS:
                for i in '123':
                    n = '%s_0%s_%s' % (d, i, s)
                    if n not in J:
                        J[n] = J['hand_' + s] + G @ (ESQ.pos[n] - ESQ.pos['hand_' + s]) * k
    return J


def alvo(J, medidas):
    """posições finais das juntas: tronco, ombros, quadril e pés como na fonte; membros e dedos nas direções do jogo"""
    H = ESQ.pos
    P = {k: J[k].copy() for k in ('spine_01', 'spine_02', 'spine_03', 'neck_01', 'Head')}
    mL = medidas.get('perna', 1.0)
    larg = medidas.get('ombros', 1.0)
    mA = medidas.get('braco', 1.0)
    for s in LADOS:
        P['clavicle_' + s] = J['clavicle_' + s] * [larg, 1, 1]
        P['upperarm_' + s] = J['upperarm_' + s] * [larg, 1, 1]
        P['thigh_' + s] = J['thigh_' + s] * [medidas.get('quadril', 1.0), 1, 1]
        for a in ('upperarm_', 'lowerarm_', 'thigh_', 'calf_'):
            b = FILHO[a + s]
            d = H[b] - H[a + s]
            P[b] = P[a + s] + d / np.linalg.norm(d) * np.linalg.norm(J[b] - J[a + s]) * (mA if 'arm' in a else mL)
        P['ball_' + s] = P['foot_' + s] + (J['ball_' + s] - J['foot_' + s])
        k = np.linalg.norm(J['middle_01_' + s] - J['hand_' + s]) / np.linalg.norm(H['middle_01_' + s] - H['hand_' + s])
        for d in DEDOS:
            for i in '123':
                n = '%s_0%s_%s' % (d, i, s)
                p = '%s_0%d_%s' % (d, int(i) - 1, s) if i != '1' else 'hand_' + s
                v = H[n] - H[p]
                P[n] = P[p] + (v * k if i == '1' else v / np.linalg.norm(v) * np.linalg.norm(J[n] - J[p]))
    m = (P['thigh_l'] + P['thigh_r']) / 2
    P['pelvis'] = m + (H['pelvis'] - (H['thigh_l'] + H['thigh_r']) / 2)
    P['root'] = np.zeros(3)
    return P


def transformacoes(J, P, cam):
    """osso -> (3x3, posição na fonte, posição final) de uma camada: v' = P + M (v - J)"""
    e = cam.get('escala', 1.0)
    grosso = cam.get('grosso', {})
    T = {}
    for b in ESQ.nomes:
        if b not in J or b not in P:
            continue
        nome = b[:-2] if b[-2:] in ('_l', '_r') else b
        g = np.array(grosso.get(b, grosso.get(nome, 1.0))) * np.ones(3)
        c = FILHO.get(b)
        if c and c in J and c in P and b not in ('hand_l', 'hand_r'):
            a, t = J[c] - J[b], P[c] - P[b]
            eixo = t / np.linalg.norm(t)
            k = np.linalg.norm(t) / np.linalg.norm(a)
            ex = np.outer(eixo, eixo)
            esc = (np.eye(3) - ex) @ np.diag(g) * e + ex * k
            M = esc @ rot(a, t)
        elif c:
            M = np.diag(g) * e @ rot(J[c] - J[b], P[c] - P[b])
        else:
            M = np.diag(g) * e
            # tronco: a altura entre as juntas segue o corpo de destino
            nx = {'pelvis': 'spine_01', 'spine_01': 'spine_02', 'spine_02': 'spine_03', 'spine_03': 'neck_01', 'neck_01': 'Head'}.get(b)
            if nx and nx in J and nx in P and cam.get('ajusta_tronco', True):
                M = M.copy()
                M[1] = [0, (P[nx][1] - P[b][1]) / max(J[nx][1] - J[b][1], 1e-3), 0]
        if b == 'pelvis':       # o osso do quadril do jogo fica noutra altura: a peça se guia pelas juntas das coxas
            T[b] = (np.diag(g) * e, (J['thigh_l'] + J['thigh_r']) / 2, (P['thigh_l'] + P['thigh_r']) / 2)
            continue
        T[b] = (M, J[b] + np.array(cam.get('desvio', {}).get(b, [0, 0, 0])) * 0, P[b] + np.array(cam.get('desvio', {}).get(b, [0, 0, 0])))
    for f, d in (('ball_l', 'foot_l'), ('ball_r', 'foot_r')):
        if f in T and d in T:
            T[f] = (T[d][0], J[f], T[d][2] + T[d][0] @ (J[f] - J[d]))
    return T


def seg_pesos(V, J, ossos, dureza):
    """pesos por distância aos segmentos dos ossos dados (peças sem esqueleto)"""
    if len(ossos) == 1:
        return np.zeros((len(V), 4), int), np.tile([1.0, 0, 0, 0], (len(V), 1))
    D = []
    ponta = {'pelvis': 'spine_01', 'spine_01': 'spine_02', 'spine_02': 'spine_03', 'spine_03': 'neck_01', 'neck_01': 'Head', 'foot_l': 'ball_l', 'foot_r': 'ball_r', 'clavicle_l': 'upperarm_l', 'clavicle_r': 'upperarm_r'}
    for b in ossos:
        a = J[b]
        c = J.get(FILHO.get(b) or ponta.get(b, ''), a + [0, .1, 0])
        t = np.clip(((V - a) @ (c - a)) / max((c - a) @ (c - a), 1e-9), 0, 1)
        D.append(np.linalg.norm(V - (a + t[:, None] * (c - a)), axis=1))
    D = np.stack(D, 1)
    w = np.exp(-(D - D.min(1, keepdims=True)) * dureza)
    o = np.argsort(-w, 1)[:, :4]
    w = np.take_along_axis(w, o, 1)
    w /= w.sum(1, keepdims=True)
    if o.shape[1] < 4:
        o = np.pad(o, ((0, 0), (0, 4 - o.shape[1])))
        w = np.pad(w, ((0, 0), (0, 4 - w.shape[1])))
    return o, w


def cor(h):
    h = h.lstrip('#')
    return np.array([int(h[i:i + 2], 16) for i in (0, 2, 4)]) / 255.0


def hsv(c):
    mx, mn = c.max(-1), c.min(-1)
    d = mx - mn
    r, g, b = c[..., 0], c[..., 1], c[..., 2]
    with np.errstate(all='ignore'):
        h = np.where(mx == r, ((g - b) / d) % 6, np.where(mx == g, (b - r) / d + 2, (r - g) / d + 4)) * 60
        s = np.where(mx > 0, d / mx, 0)
    return np.nan_to_num(h), np.nan_to_num(s), mx


def tingir(im, ops, metal=None):
    """aplica as tintas de uma peça; devolve a imagem e a máscara do que ficou de fora (dourados, metal)"""
    a = np.asarray(im).astype('f4') / 255
    c, al = a[..., :3].copy(), a[..., 3]
    fora = np.zeros(al.shape, 'f4')
    for op in ops:
        if op['op'] == 'amplia':     # traço fino (íris, sobrancelha): pinta no dobro da resolução da fonte
            q = Image.fromarray((np.dstack([c, al]) * 255).round().astype('u1')).resize((c.shape[1] * 2, c.shape[0] * 2), Image.BICUBIC)
            q = np.asarray(q).astype('f4') / 255
            c, al = q[..., :3].copy(), q[..., 3]
            fora = np.zeros(al.shape, 'f4')
            continue
        if op['op'] == 'iris':
            c, al = PR.iris(c, al, op['cores'])
            continue
        if op['op'] == 'traco':
            c, al = PR.traco(c, al, *op['cores'], op.get('dil', 1), op.get('alfa', .6))
            continue
        if op['op'] == 'fios':
            c = PR.fios(c, op.get('forca', .16))
            continue
        if op['op'] == 'dobras':    # pregas pintadas na saia: lado iluminado, vinco fundo e um fio de luz na quina
            hh, ll = c.shape[:2]
            yy, xx = np.meshgrid(np.linspace(0, 1, hh), np.linspace(0, 1, ll), indexing='ij')
            rg = np.random.default_rng(op.get('semente', 4))
            f1, f2 = rg.uniform(0, 6.28, 2)
            q = xx * op.get('n', 15) + .32 * np.sin(xx * 17 + f1) + .10 * np.sin(yy * 4.2 + xx * 23 + f2)
            q = q - np.floor(q)
            sm = lambda lo, hi, x: np.clip((x - lo) / (hi - lo), 0, 1) ** 2 * (3 - 2 * np.clip((x - lo) / (hi - lo), 0, 1))
            k = 1.16 - .62 * sm(.30, .92, q) + .62 * sm(.93, 1.0, q)      # clareia, cai no vinco e volta
            fio = np.exp(-((q - .10) / .035) ** 2) * .22
            g = op.get('forca', 1.0) * (.55 + .45 * sm(0, .5, yy))
            c = np.clip(c * (1 + ((k - 1) + fio) * g)[..., None], 0, 1).astype('f4')
            continue
        if op['op'] == 'espelha':   # apaga a sombra que outra peça deixou no alto do pano: o trecho de baixo, espelhado
            h = int(op['y'] * len(c))
            n0 = min(h, len(c) - h)
            b = c[h:h + n0][::-1]
            v = al[h:h + n0][::-1] > .5
            c[h - n0:h][v] = b[v]
            continue
        base = c.copy()
        w = np.ones(al.shape, 'f4')
        H, S, L = hsv(c)
        if 'metal' in op and metal is not None:   # só o metal (ou só o resto), pela textura de metal da fonte
            w *= metal if op['metal'] else 1 - metal
        if 'so' in op:          # só os matizes dados [de, até, saturação mínima]
            h0, h1, s0 = op['so'][:3]
            dentro = ((H - h0) % 360 <= (h1 - h0) % 360) & (S >= s0)
            if len(op['so']) > 3:
                dentro &= (L >= op['so'][3])
            w *= ndimage.gaussian_filter(dentro.astype('f4'), 0.8)
        if 'poupa' in op:       # tudo menos esses matizes (galões dourados, fivelas)
            for h0, h1, s0, v0 in op['poupa']:
                dentro = ((H - h0) % 360 <= (h1 - h0) % 360) & (S >= s0) & (L >= v0)
                m = ndimage.gaussian_filter(dentro.astype('f4'), 0.8)
                w *= 1 - m
                fora = np.maximum(fora, m)
        k = op['op']
        lum = base @ np.array([.299, .587, .114], 'f4')
        if k == 'rampa':        # sombra, meio e luz por luminância (mantém dobras e desenho)
            v = al > .5
            sel = lum[v & (w > .5)] if (v & (w > .5)).any() else lum
            lo, hi = np.percentile(sel, op.get('faixa', (2, 99)))
            t = np.clip((lum - lo) / max(hi - lo, op.get('minimo', .08)), 0, 1) ** op.get('gama', 1.35)
            d, m, l = (cor(x) for x in op['cores'])
            t = t[..., None]
            n = np.where(t < .5, d + (m - d) * t * 2, m + (l - m) * (t * 2 - 1))
        elif k == 'mul':
            n = np.clip(base * cor(op['cor']) * op.get('ganho', 1.0), 0, 1)
        elif k == 'nivel':
            n = np.clip((base * op.get('ganho', 1.0) + op.get('soma', 0.0)), 0, 1) ** op.get('gama', 1.0)
        elif k == 'matiz':
            h2, s2, v2 = (H + op.get('gira', 0)) % 360 if 'para' not in op else np.full_like(H, op['para']), np.clip(S * op.get('sat', 1.0) + op.get('mais_sat', 0), 0, 1), np.clip(L * op.get('val', 1.0), 0, 1)
            q = (h2 / 60)[..., None]
            f = np.clip(np.abs((q + np.array([0, 4, 2])) % 6 - 3) - 1, 0, 1)
            n = v2[..., None] * (1 - s2[..., None] * (1 - f))
        elif k == 'cor':
            n = np.broadcast_to(cor(op['cor']), base.shape)
        w = (w * op.get('forca', 1.0))[..., None]
        c = base * (1 - w) + n * w
    return np.dstack([np.clip(c, 0, 1), al]), fora


def reduzir(p, alvo_tris, trava=True):
    F = p['F'].astype('u4')
    if alvo_tris >= len(F):
        return
    V = p['V'].astype('f4')
    at = np.concatenate([p['N'], p['UV'] * 2], 1).astype('f4')
    dst = np.zeros(F.size, 'u4')
    err = np.zeros(1, 'f4')
    p_ = lambda a, t: a.ctypes.data_as(ctypes.POINTER(t))
    f = meshopt.meshopt_simplifyWithAttributes
    z = ctypes.c_size_t
    f.restype = z
    pf, pu = ctypes.POINTER(ctypes.c_float), ctypes.POINTER(ctypes.c_uint)
    f.argtypes = [pu, pu, z, pf, z, z, pf, z, pf, z, ctypes.c_void_p, z, ctypes.c_float, ctypes.c_uint, pf]
    I = F.ravel().copy()
    w = np.array([.25, .25, .25, .5, .5], 'f4')
    n = f(p_(dst, ctypes.c_uint), p_(I, ctypes.c_uint), I.size, p_(V, ctypes.c_float), len(V), 12, p_(at, ctypes.c_float), 20, p_(w, ctypes.c_float), 5, None, int(alvo_tris) * 3, .08, 8, p_(err, ctypes.c_float))
    G = dst[:n].reshape(-1, 3).astype('i8')
    recorta(p, G)


def recorta(p, F):
    u, F = np.unique(F, return_inverse=True)
    p['F'] = F.reshape(-1, 3)
    for k in ('V', 'N', 'UV', 'J', 'W'):
        p[k] = p[k][u]
    p['morphs'] = {k: d[u] for k, d in p['morphs'].items()}


def componentes(p):
    """número da parte solta de cada triângulo (costuras de UV contam como ligadas)"""
    _, inv = np.unique(p['V'].round(4), axis=0, return_inverse=True)
    J = inv.ravel()[p['F']]
    m = J.max() + 1
    _, l = connected_components(coo_matrix((np.ones(len(J) * 2), (np.r_[J[:, 0], J[:, 1]], np.r_[J[:, 1], J[:, 2]])), (m, m)), False)
    return l[J[:, 0]]


def esconder(corpo, roupas, dist=.03):
    """tira do corpo os triângulos cobertos pela roupa"""
    Q = np.concatenate([np.concatenate([r['V'], r['V'][r['F']].mean(1)]) for r in roupas])
    t = cKDTree(Q)
    V, N = corpo['V'], corpo['N']
    d, i = t.query(V, k=8, distance_upper_bound=dist)
    ok = np.isfinite(d)
    q = Q[np.minimum(i, len(Q) - 1)]
    fora = np.einsum('nkj,nj->nk', q - V[:, None], N)
    cob = (ok & (fora > -.004)).sum(1) >= 3
    f = cob[corpo['F']].all(1)
    # margem: um anel de triângulos cobertos fica junto do que aparece
    viz = np.zeros(len(V), bool)
    viz[corpo['F'][~f].ravel()] = True
    f &= ~viz[corpo['F']].any(1)
    recorta(corpo, corpo['F'][~f])


def liso(p):
    """normais suaves por posição (o contorno e a luz não abrem nas costuras)"""
    _, inv = np.unique(p['V'].round(5), axis=0, return_inverse=True)
    inv = inv.ravel()
    A = p['V'][p['F']]
    n = np.cross(A[:, 1] - A[:, 0], A[:, 2] - A[:, 0])
    S = np.zeros((inv.max() + 1, 3))
    for k in range(3):
        np.add.at(S, inv[p['F'][:, k]], n)
    n = S[inv]
    p['N'] = n / np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-9)


_fontes = {}


def fonte(raiz, nome):
    if nome not in _fontes:
        f = R.FONTES[nome]
        s = Source(os.path.join(raiz, f['arq']), f['tipo'], f.get('altura'))
        for p in s.prims:
            p['img'] = f.get('imagem', {}).get(p['mat'], p['img'])
        if 'veste' in f:     # peça solta posta no corpo de outra fonte: escala por eixo e deslocamento; as juntas são as dela
            de, k, d = f['veste']
            s.joints, s.extra = dict(fonte(raiz, de).joints), {}
            for p in s.prims:
                p['V'] = p['V'] * k + d
                n = p['N'] / np.array(k)
                p['N'] = n / np.linalg.norm(n, axis=1, keepdims=True)
        if 'juntas' in f:
            for k, v in f['juntas'].items():
                if k.endswith('_'):
                    s.joints[k + 'l'], s.joints[k + 'r'] = np.array(v, 'f8'), np.array(v, 'f8') * [-1, 1, 1]
                else:
                    s.joints[k] = np.array(v, 'f8')
        if 'mechas' in f:
            mechas.gera(s, f['mechas'])
        _fontes[nome] = s
    return _fontes[nome]


def montar(raiz, saida, nome):
    rec = R.HEROIS[nome]
    med = rec.get('medidas', {})
    base = fonte(raiz, rec['corpo'])
    kb = med.get('escala', 1.0)
    JB = {k: v * kb for k, v in completar(base.joints).items()}
    P = alvo(JB, med)
    # o passo e a queda foram animados para o quadril de homem.glb: mesma altura de quadril
    H = ESQ.pos
    k0 = (H['thigh_l'][1]) / (P['thigh_l'][1] - P['ball_l'][1] + JB['ball_l'][1])
    chao = P['ball_l'][1] - JB['ball_l'][1]
    P = {k: (v - [0, chao, 0]) * k0 for k, v in P.items()}
    P['root'] = np.zeros(3)
    prims, extra, molas = [], {}, []
    for ci, cam in enumerate(rec['camadas']):
        src = fonte(raiz, cam['de'])
        J = completar(src.joints)
        if cam.get('proprio'):   # peça posta direto no corpo: as juntas dela são as do destino
            J = dict(J)
        c2 = dict(cam, escala=cam.get('escala', kb if cam['de'] == rec['corpo'] else kb * JB['Head'][1] / kb / J['Head'][1]) * k0)
        T = transformacoes(J, P, c2)
        novas = []
        for pi, p0 in enumerate(src.prims):
            rot_ = p0['name'] + '|' + p0['mat'] + '|%d' % pi
            regra = None
            for r in cam['pecas']:
                if re.search(r['re'], rot_):
                    regra = r
                    break
            if regra is None or regra.get('tira'):
                continue
            p = {k: (v.copy() if isinstance(v, np.ndarray) else v) for k, v in p0.items()}
            p['morphs'] = {k: v for k, v in p0['morphs'].items()}
            if len(p['F']) == 0:
                continue
            c = p['V'][p['F']].mean(1)
            m = np.ones(len(c), bool)
            for ax, lo, hi in regra.get('corte', []):
                q = np.abs(c[:, 0]) if ax == 'ax' else c[:, 'xyz'.index(ax)]
                m &= (q >= lo) & (q <= hi)
            if 'franja' in regra:       # corta a franja: na frente, só o cabelo acima de y
                m &= (c[:, 2] < regra['franja'][1]) | (c[:, 1] > regra['franja'][0])
            if 'comp' in regra:
                m &= np.isin(componentes(p), regra['comp'])
            if 'sem_comp' in regra and re.search(regra['sem_comp'][0], rot_):
                m &= ~np.isin(componentes(p), regra['sem_comp'][1])
            if 'ossos_so' in regra or 'ossos_nao' in regra:
                dom = p['J'][np.arange(len(p['V'])), p['W'].argmax(1)]
                rx = re.compile(regra.get('ossos_so', regra.get('ossos_nao')))
                b = np.array([bool(rx.search(x or '')) for x in p['bones']])[dom][p['F']]
                m &= b.any(1) if 'ossos_so' in regra else ~b.any(1)
            if not m.any():
                continue
            if not m.all():
                recorta(p, p['F'][m])
            if 'encurta' in regra:      # barba comprida vira barba curta: aperta o que passa abaixo de y0
                y0, k, larg = regra['encurta']
                b = p['V'][:, 1] < y0
                recorta(p, p['F'][~(b & (np.abs(p['V'][:, 0]) > larg))[p['F']].any(1)])
                b = p['V'][:, 1] < y0
                p['V'][b, 1] = y0 + (p['V'][b, 1] - y0) * k
                if larg < 1:
                    p['V'][b, 0] *= .5 + .5 * np.clip(1 - (y0 - p['V'][b, 1]) / .12, 0, 1)
            if 'pesos' in regra:
                p['bones'] = regra['pesos']
                p['J'], p['W'] = seg_pesos(p['V'], J, regra['pesos'], regra.get('dureza', 30.0))
            p.update(regra=regra, src=cam['de'], parte=regra.get('parte', cam.get('parte', '')), grupo=regra.get('grupo', cam.get('grupo') or ('rosto' if re.search('Face|EYE|FACE|Brow|Eye', p0['mat']) and not re.search('HairBack', p0['mat']) else ('cabelo' if re.search('HAIR|Hair', p0['mat']) else 'corpo'))))
            novas.append(p)
        # juntas soltas: guarda as correntes pedidas, o resto vai para o osso do jogo mais perto
        quer = re.compile(cam.get('molas', 'Skirt|Hair|Sleeve|Hood|Coat|Tail|cloak|skirt|hair'))
        nao = re.compile(cam.get('sem_molas', 'Bust|FaceEye|TopsUpper|Root'))
        massa = {}
        for p in novas:
            for bi, b in enumerate(p['bones']):
                if b in src.extra:
                    massa[b] = massa.get(b, 0) + (p['W'] * (p['J'] == bi)).sum()
        filhos = {}
        for b, (pai, _, _) in src.extra.items():
            filhos.setdefault(pai, []).append(b)
        cadeias = []
        for b, (pai, q, a) in src.extra.items():
            if pai in src.extra or not quer.search(b) or nao.search(b):
                continue
            c = [b]
            while filhos.get(c[-1]):
                c.append(filhos[c[-1]][0])
            ms = sum(massa.get(x, 0) for x in c)
            if ms > 0 and len(c) >= 2:
                cadeias.append((ms, c, a))
        cadeias.sort(key=lambda x: -x[0])
        fica = {}
        for ms, c, a in cadeias[:cam.get('max_molas', 26)]:
            tipo = 'saia' if re.search('[Ss]kirt', c[0]) else ('capa' if re.search('cloak|Coat|Tail', c[0]) else ('manga' if 'Sleeve' in c[0] else 'cabelo'))
            r = []
            for x in c:
                n = 'S%d_%d_%s' % (ci, len(fica), re.sub(r'\W', '_', x.split('#')[0]))
                M, a0, b0 = T[a]
                extra[n] = (a if not r else r[-1], b0 + M @ (src.extra[x][1] - a0))
                fica[x] = n
                r.append(n)
            molas.append(dict(tipo=tipo, raiz=r[0], fim=r[-1], pai=a, n=len(r)))
        rosto_c = T.get('Head')
        for p in novas:
            regra = p['regra']
            nb, idx = [], {}
            Ms, A0, B0 = [], [], []
            for b in p['bones']:
                h = b
                dst = b
                if b in src.extra:
                    h = src.extra[b][2]
                    dst = fica.get(b) or h
                if h not in T:
                    h = dst = cam.get('osso_padrao', 'pelvis')
                M, a0, b0 = T[h]
                nb.append(dst)
                Ms.append(M)
                A0.append(a0)
                B0.append(b0)
            Ms, A0, B0 = map(np.array, (Ms, A0, B0))
            J4, W4 = p['J'], p['W']
            V = np.zeros_like(p['V'])
            N = np.zeros_like(p['V'])
            for k in range(4):
                w = W4[:, k:k + 1]
                M = Ms[J4[:, k]]
                V += w * (np.einsum('nij,nj->ni', M, p['V'] - A0[J4[:, k]]) + B0[J4[:, k]])
                N += w * np.einsum('nij,nj->ni', np.linalg.inv(M).transpose(0, 2, 1), p['N'])
            p['V'], p['N'] = V, N / np.maximum(np.linalg.norm(N, axis=1, keepdims=True), 1e-9)
            if p['morphs']:
                M = Ms[J4[:, 0]]
                novo = {}
                for alvo_m, cand in MORFOS.items():
                    for cd in cand:
                        ks = [k for k in p['morphs'] if k.endswith(cd)]
                        if ks:
                            novo[alvo_m] = np.einsum('nij,nj->ni', M, p['morphs'][ks[0]])
                            break
                # expressão fixa da classe (um meio sorriso, a testa franzida)
                for k, w in regra.get('cara', cam.get('cara', {})).items():
                    for x in p['morphs']:
                        if x.endswith(k):
                            p['V'] = p['V'] + w * np.einsum('nij,nj->ni', M, p['morphs'][x])
                p['morphs'] = novo
            p['nb'] = nb
            if 'incha' in regra:
                p['V'] = p['V'] + p['N'] * regra['incha']
            if 'move' in regra:
                p['V'] = p['V'] + np.array(regra['move'])
            if regra.get('liso'):
                liso(p)
            if 'fora' in regra:
                fora(p, prims, regra['fora'], P['pelvis'][1] - regra.get('fora_ate', .1))
            if 'cadeias' in regra:
                molas += pano(p, regra['cadeias'], P, extra, '%d_%d' % (ci, len(prims)))
            prims.append(p)
    # peças que já existiam em outra: "tira_atras" etc. ficam na receita; aqui só o corpo coberto pela roupa
    for p in prims:
        if p['regra'].get('coberto'):
            rp = [q for q in prims if q is not p and q['grupo'] == 'corpo' and not q['regra'].get('coberto') and not q['parte'] and not q['regra'].get('aberto')]
            if rp:
                esconder(p, rp, p['regra'].get('dist', .03))
    prims = [p for p in prims if len(p['F'])]
    for p in prims:
        r = p['regra'].get('tris')
        if r:
            reduzir(p, r if r > 1 else int(len(p['F']) * r))
    cab = any(p['grupo'] == 'rosto' for p in prims)
    if cab:
        if rec.get('franja') is not False:
            PR.franja(prims, rec.get('franja', {}))
        PR.ajuste(prims, rec.get('ajuste', {}))
        PR.normais(prims)
    tex = atlas(prims, rec, saida, nome, raiz)
    escrever(prims, P, extra, saida, nome)
    tri = {}
    for p in prims:
        k = p['grupo'] + ('_' + p['parte'] if p['parte'] else '')
        tri[k] = tri.get(k, 0) + len(p['F'])
    print(nome, 'tris', tri, sum(tri.values()), 'molas', len(molas), 'altura', round(max(p['V'][:, 1].max() for p in prims), 2), 'cabeça', round(P['Head'][1], 3), flush=True)
    return dict(molas=molas, tex=tex)


def fora(p, prims, margem, y1):
    """capa por fora da armadura: empurra cada ponto para trás do que houver no corpo naquela altura e deixa cair"""
    B = np.concatenate([q['V'][np.unique(q['F'])] for q in prims if q['grupo'] == 'corpo' and not q['parte']])
    B = B[(B[:, 2] < .02) & (np.abs(B[:, 0]) < .2)]
    V = p['V']
    ys = np.arange(V[:, 1].max(), V[:, 1].min() - .02, -.02)
    xs = np.arange(-.24, .25, .04)
    Z = np.array([[min((B[(np.abs(B[:, 1] - y) < .035) & (np.abs(B[:, 0] - x) < .05), 2].min(initial=0.)), 0) for x in xs] for y in ys])
    d = np.zeros((len(ys), len(xs)))
    lim = 0
    for i, y in enumerate(ys):      # quanto falta recuar em cada altura; abaixo da cintura só mantém
        s = np.abs(V[:, 1] - y) < .04
        for j, x in enumerate(xs):
            q = s & (np.abs(V[:, 0] - x) < .06)
            z = V[q, 2].min() if q.any() else 0
            d[i, j] = max(0, z - (Z[i, j] - margem)) if q.any() and y > y1 else 0
        lim = np.maximum(lim * .985, d[i])
        d[i] = lim
    d = ndimage.gaussian_filter(np.maximum(d, d.mean(1, keepdims=True) * .9), (2, 1.5), mode='nearest')
    fi = np.interp(-V[:, 1], -ys, np.arange(len(ys)))
    fj = np.interp(V[:, 0], xs, np.arange(len(xs)))
    V[:, 2] -= ndimage.map_coordinates(d, [fi, fj], order=1, mode='nearest')


def pano(p, op, P, extra, tag):
    """correntes de mola para um pano sem juntas próprias (vestido comprido, painéis, capa): colunas em volta do osso,
    com parte do peso nas pernas para o pano acompanhar o passo"""
    n, m = op.get('colunas', 8), op.get('juntas', 3)
    osso = op.get('osso', 'pelvis')
    y0 = op.get('y0', P['pelvis'][1])
    y1 = p['V'][:, 1].min()
    c = P[osso]
    a = np.arctan2(p['V'][:, 0] - c[0], p['V'][:, 2] - c[2])
    r = np.hypot(p['V'][:, 0] - c[0], p['V'][:, 2] - c[2])
    out, nomes = [], []
    arco = op.get('arco')    # capa: só atrás [centro, meia largura] em graus
    for k in range(n):
        t = (np.radians(arco[0] - arco[1] + 2 * arco[1] * k / (n - 1)) if arco else 2 * np.pi * k / n)
        d = np.abs((a - t + np.pi) % (2 * np.pi) - np.pi)
        rr = []
        for j in range(m + 1):
            y = y0 + (y1 - y0) * j / m
            s = (np.abs(p['V'][:, 1] - y) < .09) & (d < np.pi / n * 1.5)
            raio = np.median(r[s]) if s.any() else (rr[-1][3] if rr else .12)
            rr.append((c[0] + np.sin(t) * raio, y, c[2] + np.cos(t) * raio, raio))
        lin = []
        for j in range(m + 1):
            nm = 'P%s_%d_%d' % (tag, k, j)
            extra[nm] = (osso if not lin else lin[-1], np.array(rr[j][:3]))
            lin.append(nm)
        nomes.append(lin)
        out.append(dict(tipo=op.get('tipo', 'saia'), raiz=lin[0], fim=lin[-1], pai=osso, n=m + 1))
    # pesos novos: coluna por ângulo, linha por altura
    V = p['V']
    bones = list(p['nb'])
    ix = {}

    def oi(b):
        if b not in ix:
            if b not in bones:
                bones.append(b)
            ix[b] = bones.index(b)
        return ix[b]
    J, W = p['J'].copy(), p['W'].copy()
    seg = op.get('segue', .4)
    for i in range(len(V)):
        f = np.clip((y0 - V[i, 1]) / max(y0 - y1, 1e-6), 0, 1) * m
        if V[i, 1] >= y0:
            if arco:            # o alto da capa segue as costas, não os braços
                J[i], W[i] = oi(osso), [1, 0, 0, 0]
            continue
        if arco:
            u = np.clip((np.degrees((a[i] - np.radians(arco[0]) + np.pi) % (2 * np.pi) - np.pi) + arco[1]) / (2 * arco[1]), 0, 1) * (n - 1)
            k0, k1 = int(min(u, n - 2)), int(min(u, n - 2)) + 1
            fu = u - k0
        else:
            u = (a[i] % (2 * np.pi)) / (2 * np.pi) * n
            k0, fu = int(u) % n, u - int(u)
            k1 = (k0 + 1) % n
        j = int(min(f, m - 1e-6))
        ent = min(1.0, f / .35)          # junto da cintura ainda é o quadril
        w = {}
        perna = seg * ent
        s = 'l' if V[i, 0] >= 0 else 'r'
        lado = np.clip(abs(V[i, 0]) / .08, 0, 1)
        if perna:
            for q, ww in ((s, .5 + .5 * lado), ('r' if s == 'l' else 'l', .5 - .5 * lado)):
                # abaixo do joelho a barra acompanha também a canela, para a perna não furar o pano ao correr
                cn = op.get('canela', 0) * np.clip((P['calf_' + q][1] + .05 - V[i, 1]) / .22, 0, 1)
                w['thigh_' + q] = w.get('thigh_' + q, 0) + perna * ww * (1 - cn)
                if cn:
                    w['calf_' + q] = w.get('calf_' + q, 0) + perna * ww * cn
        for kk, ww in ((k0, 1 - fu), (k1, fu)):
            w[nomes[kk][j]] = w.get(nomes[kk][j], 0) + ww * (ent - perna)
        w[osso] = w.get(osso, 0) + 1 - ent
        it = sorted(w.items(), key=lambda x: -x[1])[:4]
        tt = sum(x[1] for x in it)
        for q in range(4):
            J[i, q] = oi(it[q][0]) if q < len(it) else 0
            W[i, q] = it[q][1] / tt if q < len(it) else 0
    p['J'], p['W'], p['nb'] = J, W, bones
    return out


def atlas(prims, rec, saida, nome, raiz):
    info = {}
    for grupo in sorted({p['grupo'] for p in prims}):
        lado = rec.get('atlas', {}).get(grupo, {'corpo': 2048, 'cabelo': 2048, 'rosto': 2048}[grupo])
        tiles = {}
        for p in prims:
            if p['grupo'] != grupo:
                continue
            f = np.floor(p['UV'].min(0) + 1e-4)
            p['UV'] = p['UV'] - f
            if grupo == 'cabelo':       # mecha que passa da borda da textura volta espelhada (cortada, ficava lisa)
                p['UV'][:, 0] = np.where(p['UV'][:, 0] > 1, 2 - p['UV'][:, 0], p['UV'][:, 0])
            p['UV'] = np.clip(p['UV'], 0, 1)
            k = (p['src'], p['img'], json.dumps(p['regra'].get('tinta', [])), p['regra'].get('regiao', ''))
            t = tiles.setdefault(k, dict(ps=[], lo=np.ones(2), hi=np.zeros(2), w=0))
            t['ps'].append(p)
            u = p['UV'][np.unique(p['F'])]
            t['lo'], t['hi'] = np.minimum(t['lo'], u.min(0)), np.maximum(t['hi'], u.max(0))
            t['w'] = max(t['w'], p['regra'].get('nitidez', 1.0))
        L = []
        for (s, i, op, reg), t in tiles.items():
            im = _fontes[s].image(i) if i is not None else Image.new('RGBA', (64, 64), (200, 200, 200, 255))
            W, H = im.size
            m = 6 / max(W, H)
            lo, hi = np.clip(t['lo'] - m, 0, 1), np.clip(t['hi'] + m, 0, 1)
            x0, y0, x1, y1 = int(lo[0] * W), int(lo[1] * H), int(np.ceil(hi[0] * W)), int(np.ceil(hi[1] * H))
            mt = None
            if '"metal"' in op:
                mi = R.FONTES[s]['metal'][str(i)]
                q = _fontes[s].image(mi).resize((W, H)).crop((x0, y0, x1, y1))
                mt = np.clip((np.asarray(q)[..., 2].astype('f4') / 255 - .35) * 3.3, 0, 1)
            c, fora = tingir(im.crop((x0, y0, x1, y1)), json.loads(op), mt)
            al = c[..., 3]
            if (al < .05).any() and (al > .5).any():   # sem franja escura onde é transparente
                ii = ndimage.distance_transform_edt(al < .5, return_distances=False, return_indices=True)
                c[..., :3] = c[..., :3][ii[0], ii[1]]
            L.append(dict(t=t, c=c, fora=fora, reg=reg, metal=mt, box=(x0, y0, x1, y1), dim=(W, H), w=(x1 - x0) * t['w'], h=(y1 - y0) * t['w']))
        if grupo == 'corpo' and 'atlas' not in rec and sum(t['w'] * t['h'] for t in L) > 2.2 * lado * lado:
            lado = 4096     # roupa de textura grande: sem isto os galões e as dobras perdiam mais da metade da nitidez
        esc = 1.0
        PAD = 6
        while True:
            X = sorted(L, key=lambda t: -t['h'])
            # prateleiras com aproveitamento de sobras (skyline simples)
            sky = [(0, 0, lado)]
            ok = True
            for t in X:
                w, h = int(t['w'] * esc) + PAD, int(t['h'] * esc) + PAD
                best = None
                for a in range(len(sky)):
                    x = sky[a][0]
                    if x + w > lado:
                        break
                    y, rest, b = 0, w, a
                    while rest > 0 and b < len(sky):
                        y = max(y, sky[b][1])
                        rest -= sky[b][2]
                        b += 1
                    if y + h <= lado and (best is None or y < best[1]):
                        best = (x, y)
                if best is None:
                    ok = False
                    break
                t['pos'] = best
                x, y = best
                ns = []
                for sx, sy, sw in sky:
                    if sx + sw <= x or sx >= x + w:
                        ns.append((sx, sy, sw))
                    else:
                        if sx < x:
                            ns.append((sx, sy, x - sx))
                        if sx + sw > x + w:
                            ns.append((x + w, sy, sx + sw - x - w))
                ns.append((x, y + h, w))
                sky = sorted(ns)
            if ok:
                break
            esc *= .97
        C = np.zeros((lado, lado, 4), 'f4')
        C[..., :3] = .5
        M = np.zeros((lado, lado, 3), 'f4')
        soma = {}
        for t in L:
            x, y = t['pos']
            w, h = max(1, int(t['w'] * esc)), max(1, int(t['h'] * esc))
            im = Image.fromarray((t['c'] * 255).round().astype('u1')).resize((w, h), Image.LANCZOS)
            a = np.asarray(im).astype('f4') / 255
            b = np.pad(a, ((PAD // 2, PAD // 2), (PAD // 2, PAD // 2), (0, 0)), mode='edge')
            C[y:y + b.shape[0], x:x + b.shape[1]] = b
            # 'bc': o metal da peça é a região b e o resto (couro, pano) a c
            for letra, q in ([(t['reg'], 1 - t['fora'])] if len(t['reg']) == 1 else [(t['reg'][0], t['metal']), (t['reg'][1], 1 - t['metal'])] if t['reg'] else []):
                r = 'abc'.index(letra)
                f = np.asarray(Image.fromarray((q * 255).astype('u1')).resize((w, h), Image.BILINEAR)).astype('f4') / 255
                f = np.pad(f, PAD // 2, mode='edge')
                M[y:y + b.shape[0], x:x + b.shape[1], r] = f
                v = (f > .5) & (b[..., 3] > .5)
                lin = b[..., :3][v] ** 2.2
                soma.setdefault(letra, []).append((v.sum(), (lin @ [.299, .587, .114]).mean() if v.any() else .3))
            x0, y0, x1, y1 = t['box']
            W, H = t['dim']
            for p in t['t']['ps']:
                u = p['UV'] * [W, H]
                p['UV'] = np.stack([(x + PAD // 2 + (u[:, 0] - x0) / (x1 - x0) * w) / lado, (y + PAD // 2 + (u[:, 1] - y0) / (y1 - y0) * h) / lado], 1)
        # degradê pintado (barra mais escura, ombro mais claro): a altura de cada ponto da peça escolhe a tinta
        for t in L:
            feito = np.zeros((lado, lado), bool)
            for p in t['t']['ps']:
                dg = p['regra'].get('degrade')
                if dg:
                    Y, ok = altura_uv(p, lado)
                    x, y = t['pos']
                    ok[:, :x] = ok[:, x + max(1, int(t['w'] * esc)) + PAD:] = False
                    ok &= ~feito
                    feito |= ok
                    ys = [q[0] for q in dg]
                    cs = np.array([cor(q[1]) for q in dg])
                    mul = np.stack([np.interp(Y, ys, cs[:, k]) for k in range(3)], -1) * 2
                    C[..., :3][ok] = np.clip(C[..., :3][ok] * mul[ok], 0, 1)
        if grupo == 'rosto':
            PR.pele(C, prims, lado, rec.get('rosto', {}))
        Image.fromarray((np.clip(C, 0, 1) * 255).round().astype('u1')).save('%s/%s_%s.png' % (saida, nome, grupo))
        inf = {}
        if soma:
            Image.fromarray((M * 255).round().astype('u1')).resize((1024, 1024) if lado >= 2048 else (lado // 2, lado // 2), Image.BILINEAR).save('%s/%s_%s_regioes.png' % (saida, nome, grupo))
            inf['ref'] = {k: round(float(sum(a * b for a, b in v) / max(sum(a for a, _ in v), 1)), 4) for k, v in soma.items()}
        v = C[..., 3] > .5
        inf['lum'] = round(float((C[..., :3][v] ** 2.2 @ [.299, .587, .114]).mean()), 4)
        info[grupo] = inf
        print('  atlas', nome, grupo, lado, 'escala', round(esc, 2), flush=True)
    return info


def altura_uv(p, lado):
    """altura (y) da peça em cada ponto do atlas, e quais pontos ela usa"""
    Y, ok = np.zeros((lado, lado), 'f4'), np.zeros((lado, lado), bool)
    uv, y = p['UV'] * lado, p['V'][:, 1]
    for f in p['F']:
        a, b, c = uv[f]
        d = (b[0] - a[0]) * (c[1] - a[1]) - (c[0] - a[0]) * (b[1] - a[1])
        if abs(d) < 1e-6:
            continue
        x0, y0 = np.maximum(np.floor(uv[f].min(0)).astype(int) - 1, 0)
        x1, y1 = np.minimum(np.ceil(uv[f].max(0)).astype(int) + 2, lado)
        gx, gy = np.meshgrid(np.arange(x0, x1) + .5, np.arange(y0, y1) + .5)
        w1 = ((gx - a[0]) * (c[1] - a[1]) - (c[0] - a[0]) * (gy - a[1])) / d
        w2 = ((b[0] - a[0]) * (gy - a[1]) - (gx - a[0]) * (b[1] - a[1])) / d
        e = 1.5 / max(abs(d) ** .5, 1e-3)
        m = (w1 > -e) & (w2 > -e) & (w1 + w2 < 1 + e)
        q = y[f[0]] * (1 - w1 - w2) + y[f[1]] * w1 + y[f[2]] * w2
        novo = m & ~ok[y0:y1, x0:x1]
        Y[y0:y1, x0:x1][novo] = q[novo]
        ok[y0:y1, x0:x1] |= m
    return Y, ok


def escrever(prims, P, extra, saida, nome):
    ossos = [b for b in ESQ.nomes if b in P]
    B = {b: ESQ.base[b] for b in ossos}
    pos = dict(P)
    pai = {b: ESQ.pai[b] for b in ossos}
    for b, (a, q) in extra.items():
        ossos.append(b)
        B[b] = np.eye(3)
        pos[b] = q
        pai[b] = a
    idx = {b: i for i, b in enumerate(ossos)}
    w = Writer()
    for b in ossos:
        M = B[b]
        q = pos[b]
        if pai[b] in idx:
            R_ = B[pai[b]]
            M, q = R_.T @ M, R_.T @ (q - pos[pai[b]])
        n = {'name': b, 'rotation': quat(M), 'translation': [float(x) for x in q]}
        ch = [idx[c] for c in ossos if pai[c] == b]
        if ch:
            n['children'] = ch
        w.j['nodes'].append(n)
    ibm = []
    for b in ossos:
        m = np.eye(4)
        m[:3, :3] = B[b].T
        m[:3, 3] = -B[b].T @ pos[b]
        ibm.append(m.T)
    w.j['skins'].append({'joints': list(range(len(ossos))), 'skeleton': 0, 'inverseBindMatrices': w.acc(np.array(ibm, '<f4').reshape(-1, 16), 'MAT4')})
    filhos = [0]
    nomes = {}
    for p in prims:
        nomes.setdefault(p['grupo'] + ('_' + p['parte'] if p['parte'] else ''), []).append(p)
    for nm in sorted(nomes):
        ps = nomes[nm]
        V, N, U, F, J, W = [], [], [], [], [], []
        mk = sorted({k for p in ps for k in p['morphs']})
        D = {k: [] for k in mk}
        o = 0
        for p in ps:
            V.append(p['V'])
            N.append(p['N'])
            U.append(p['UV'])
            F.append(p['F'] + o)
            mp = np.array([idx[b] for b in p['nb']])
            J.append(mp[p['J']] * (p['W'] > 0))
            W.append(p['W'])
            for k in mk:
                D[k].append(p['morphs'].get(k, np.zeros_like(p['V'])))
            o += len(p['V'])
        V, N, U, F, J, W = map(np.concatenate, (V, N, U, F, J, W))
        W = W / W.sum(1, keepdims=True)
        Wq = np.round(W * 65535).astype('<u2')
        Wq[np.arange(len(W)), W.argmax(1)] += (65535 - Wq.astype(int).sum(1)).astype('<u2')
        F2 = np.zeros(F.size, 'u4')
        meshoptimizer.optimize_vertex_cache(F2, F.astype('u4').ravel().copy(), F.size, len(V))
        prim = {'attributes': {'POSITION': w.acc(V.astype('<f4'), 'VEC3', 34962, True), 'NORMAL': w.acc(N.astype('<f4'), 'VEC3', 34962), 'TEXCOORD_0': w.acc(U.astype('<f4'), 'VEC2', 34962),
                               'JOINTS_0': w.acc(J.astype('<u2'), 'VEC4', 34962), 'WEIGHTS_0': w.acc(Wq, 'VEC4', 34962)},
                'indices': w.acc(F2.astype('<u2') if len(V) < 65536 else F2.astype('<u4'), 'SCALAR', 34963), 'material': 0}
        w.j['accessors'][prim['attributes']['WEIGHTS_0']]['normalized'] = True
        if any('marca' in p for p in ps):    # o que é traço, íris e branco do olho, para o shader do rosto
            K = np.concatenate([np.tile(np.array([*p.get('marca', (0, 0, 0)), 1], '<f4'), (len(p['V']), 1)) for p in ps])
            prim['attributes']['COLOR_0'] = w.acc(K, 'VEC4', 34962)
        m = {'name': nm, 'primitives': [prim]}
        if mk:
            prim['targets'] = [{'POSITION': w.acc(np.concatenate(D[k]).astype('<f4'), 'VEC3', None, True)} for k in mk]
            m['extras'] = {'targetNames': mk}
        w.j['meshes'].append(m)
        w.j['nodes'].append({'name': 'H_' + nm, 'mesh': len(w.j['meshes']) - 1, 'skin': 0})
        filhos.append(len(w.j['nodes']) - 1)
    w.j['materials'] = [{'name': 'heroi', 'doubleSided': True}]
    w.j['nodes'].append({'name': 'Armature', 'children': filhos})
    w.j['scenes'][0]['nodes'] = [len(w.j['nodes']) - 1]
    w.save('%s/%s.glb' % (saida, nome))


def gravar_gd(dados, arq):
    """as correntes de mola e as medidas de tinta, para o jogo (client/scripts/herois_dados.gd)"""
    L = ['extends RefCounted', '## Gerado por tools/personagens/montar_herois.py: não editar à mão.',
         '## Por modelo: correntes de mola [tipo, primeiro osso, último osso], a luminância média de cada região de tinta (ref) e a do cabelo.', 'const DADOS := {']
    for n in sorted(dados):
        d = dados[n]
        t = d['tex']
        ref = t.get('corpo', {}).get('ref', {})
        L.append('\t"%s": {"ref": Vector3(%s), "cabelo": %s,' % (n, ', '.join(str(ref.get(k, .3)) for k in 'abc'), t.get('cabelo', {}).get('lum', .3)))
        L.append('\t\t"molas": %s},' % json.dumps([[m['tipo'], m['raiz'], m['fim']] for m in d['molas']]))
    open(arq, 'w').write('\n'.join(L + ['}', '']))


if __name__ == '__main__':
    raiz, saida = sys.argv[1], sys.argv[2]
    os.makedirs(saida, exist_ok=True)
    f = saida + '/dados.json'
    dados = json.load(open(f)) if os.path.exists(f) else {}
    for n in sys.argv[3:] or R.HEROIS:
        dados[n] = montar(raiz, saida, n)
        json.dump(dados, open(f, 'w'), indent=1, ensure_ascii=False)
    dados = {k: v for k, v in dados.items() if k in R.HEROIS}
    gravar_gd(dados, os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', 'client', 'scripts', 'herois_dados.gd'))
