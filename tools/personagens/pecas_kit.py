"""Peças de corpo dos aventureiros KayKit (CC0) ajustadas aos corpos de client/assets/characters/heroes: chapéu de mago,
elmo, capa e saia de veste, medidas pelo corpo de destino e presas (com pesos) ao esqueleto dele. As cores
do atlas viram quatro regiões (pano, segundo pano, couro, metal) com o claro-escuro pintado, como nas roupas."""
import io
import numpy as np
from PIL import Image
from gltf_util import Gltf

COLS, ROWS = 4, 32   # paleta: coluna = região, linha = claro-escuro
LO, HI = 0.35, 1.45


def raw(g, name):
    """Malha de um nó (com ou sem pele): posição, triângulos e cor do atlas por vértice."""
    im = g.j['images'][0]
    v = g.j['bufferViews'][im['bufferView']]
    o = v.get('byteOffset', 0)
    a = np.asarray(Image.open(io.BytesIO(g.b[0][o:o + v['byteLength']])).convert('RGB'), 'f4') / 255
    n = next(x for x in g.j['nodes'] if x.get('name') == name)
    p = g.j['meshes'][n['mesh']]['primitives'][0]
    P = g.acc(p['attributes']['POSITION']).astype('f8')
    U = g.acc(p['attributes']['TEXCOORD_0'])
    s = a.shape[0]
    C = a[np.clip((U[:, 1] * s).astype(int), 0, s - 1), np.clip((U[:, 0] * s).astype(int), 0, s - 1)]
    return P, g.acc(p['indices']).reshape(-1, 3).astype('i8'), C


def split(P, T, C, times):
    """Divide cada triângulo em quatro (mais linhas para a peça dobrar com as pernas)."""
    for _ in range(times):
        a, b, c = T[:, 0], T[:, 1], T[:, 2]
        n = len(P)
        mids = np.concatenate([P[a] + P[b], P[b] + P[c], P[c] + P[a]]) / 2
        cm = np.concatenate([C[a], C[b], C[c]])
        k = len(T)
        ab, bc, ca = np.arange(k) + n, np.arange(k) + n + k, np.arange(k) + n + 2 * k
        P = np.concatenate([P, mids])
        C = np.concatenate([C, cm])
        T = np.concatenate([np.stack(x, 1) for x in [(a, ab, ca), (ab, b, bc), (ca, bc, c), (ab, bc, ca)]])
    return P, T, C


def normals(P, T, smooth=True):
    """Normais suaves pela posição (as cópias de vértice da mesma quina somam)."""
    key = np.round(P * 2000).astype('i8')
    _, inv = np.unique(key, axis=0, return_inverse=True)
    inv = inv.reshape(-1)
    f = np.cross(P[T[:, 1]] - P[T[:, 0]], P[T[:, 2]] - P[T[:, 0]])
    N = np.zeros((inv.max() + 1, 3))
    for k in range(3):
        np.add.at(N, inv[T[:, k]], f)
    N = N[inv]
    return N / np.maximum(np.linalg.norm(N, axis=1, keepdims=True), 1e-9)


def region(C):
    mx, mn = C.max(1), C.min(1)
    s = (mx - mn) / np.maximum(mx, 1e-5)
    r, g, b = C.T
    warm = (r > g) & (g > b) & (s > 0.25)
    grey = s < 0.2
    return np.where(grey, 3, np.where(warm, 2, 0))


def uv(C, reg):
    lum = C @ np.array([0.299, 0.587, 0.114])
    k = np.ones(len(C))
    for i in range(4):
        m = reg == i
        if m.any():
            k[m] = lum[m] / max(np.median(lum[m]), 1e-3)
    v = np.clip((k - LO) / (HI - LO), 0.02, 0.98)
    return np.stack([(reg + 0.5) / COLS, v], 1)


def palette(dst):
    y = np.linspace(LO, HI, ROWS)
    g = np.clip(0.6 * y, 0, 1)
    cor = np.repeat(g[:, None], COLS * 8, 1)
    reg = np.zeros((ROWS, COLS * 8, 3))
    for i in range(3):
        reg[:, i * 8:(i + 1) * 8, i] = 1
    big = lambda a: Image.fromarray((a * 255).astype('u1')).resize((64, 128), Image.NEAREST)
    big(np.stack([cor] * 3, -1)).save(dst + '/kit_cor.png', optimize=True)
    big(reg).save(dst + '/kit_regioes.png', optimize=True)


def st(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def ring_only(P, T, C):
    """Só o pano que dá a volta no corpo (tira livro, bolsa e fivela soltos na cintura)."""
    _, inv = np.unique(np.round(P * 1000).astype('i8'), axis=0, return_inverse=True)
    lab = np.arange(inv.max() + 1)
    t = inv.reshape(-1)[T]
    while True:
        m = lab[t].min(1)
        new = lab.copy()
        for k in range(3):
            np.minimum.at(new, t[:, k], m)
        new = new[new]
        if (new == lab).all():
            break
        lab = new
    comp = lab[t[:, 0]]
    ok = np.zeros(len(T), bool)
    for c in np.unique(comp):
        q = P[T[comp == c]].reshape(-1, 3)
        ok[comp == c] = q[:, 0].min() < -0.25 and q[:, 0].max() > 0.25 and q[:, 2].min() < -0.15 and q[:, 2].max() > 0.15
    used, i2 = np.unique(T[ok], return_inverse=True)
    return P[used], i2.reshape(-1, 3), C[used]


def below(P, T, C, cut):
    """A parte da malha abaixo de y = cut, com os triângulos aparados no plano."""
    oP, oC, oT = [], [], []
    for t in T:
        poly = []
        for i in range(3):
            a, b = t[i], t[(i + 1) % 3]
            ya, yb = P[a][1], P[b][1]
            if ya <= cut:
                poly.append((P[a], C[a]))
            if (ya < cut < yb) or (yb < cut < ya):
                w = (cut - ya) / (yb - ya)
                poly.append((P[a] + (P[b] - P[a]) * w, C[a]))
        for i in range(1, len(poly) - 1):
            n = len(oP)
            for q in (poly[0], poly[i], poly[i + 1]):
                oP.append(q[0])
                oC.append(q[1])
            oT.append((n, n + 1, n + 2))
    return np.array(oP), np.array(oT), np.array(oC)


def fill_side(P, T, C):
    """Fecha os buracos que não dão a volta no corpo (o pano que ficava atrás do livro)."""
    _, first, inv = np.unique(np.round(P * 1000).astype('i8'), axis=0, return_index=True, return_inverse=True)
    t = inv.reshape(-1)[T]
    E = {}
    for a, b, c in t:
        for u, v in ((a, b), (b, c), (c, a)):
            E[(u, v)] = E.get((u, v), 0) + 1
    nxt = {}
    for (u, v) in E:
        if (v, u) not in E:
            nxt.setdefault(v, []).append(u)      # sentido contrário: fecha com a mesma face para fora
    extraP, extraT, extraC = [], [], []
    seen = set()
    for a in list(nxt):
        if a in seen:
            continue
        loop, u = [], a
        while u not in seen and u in nxt:
            seen.add(u)
            loop.append(u)
            u = nxt[u][0]
        if len(loop) < 3 or u != a:
            continue
        L = P[first[loop]]
        if np.ptp(L[:, 0]) > 0.45 and np.ptp(L[:, 2]) > 0.3:
            continue
        m = L.mean(0)
        m[[0, 2]] *= np.hypot(L[:, 0], L[:, 2]).mean() / np.hypot(m[0], m[2])
        n = len(P) + len(extraP)
        extraP.append(m)
        extraC.append(np.median(C[first[loop]], axis=0))
        extraT += [(first[loop[i]], first[loop[(i + 1) % len(loop)]], n) for i in range(len(loop))]
        print('  buraco fechado', len(loop), m.round(2))
    if not extraP:
        return P, T, C
    return np.vstack([P, extraP]), np.vstack([T, extraT]), np.vstack([C, extraC])


def pieces(kk, sex, rest, names):
    """rest: osso -> posição em repouso; devolve nome -> (atributos, triângulos)."""
    out = {}
    fem = sex == 'Female'
    B = {n: rest[k][:3, 3] for k, n in enumerate(names)}
    ix = {n: k for k, n in enumerate(names)}
    head_top = 1.767 if fem else 1.81
    hz = -0.005

    def done(name, P, T, C, reg, wb):
        J = np.zeros((len(P), 4), 'u1')
        W = np.zeros((len(P), 4), 'f4')
        for k, (b, w) in enumerate(wb):
            J[:, k] = ix[b]
            W[:, k] = w
        W /= W.sum(1, keepdims=True)
        out['Kit_' + name] = ({'POSITION': P.astype('f4'), 'NORMAL': normals(P, T).astype('f4'), 'TEXCOORD_0': uv(C, reg).astype('f4'),
                               'JOINTS_0': J, 'WEIGHTS_0': W}, T.astype('u4'))
    one = lambda P: np.ones(len(P))
    mage, knight = kk['Mage'], kk['Knight']
    # chapéu: aba de ~0,24 m de raio, copa até a testa
    P, T, C = raw(mage, 'Mage_Hat')
    P, T, C = split(P, T, C, 1)
    k = 0.228
    Q = np.stack([P[:, 0] * k, P[:, 1] * 0.31 + head_top - 0.02 + P[:, 2] * k * 0.2, P[:, 2] * k + hz - 0.02], 1)
    done('Hat', Q, T, C, region(C), [('Head', one(P))])
    # elmo
    P, T, C = raw(knight, 'Knight_Helmet')
    k = 0.255 if not fem else 0.245
    Q = np.stack([P[:, 0] * k * 0.98, P[:, 1] * 0.262 + head_top - 0.283, P[:, 2] * k * 1.02 + hz - 0.004], 1)
    done('Helmet', Q, T, C, region(C), [('Head', one(P))])
    # capa: dos ombros à canela, curvada nas costas; embaixo acompanha as coxas
    P, T, C = raw(knight, 'Knight_Cape')
    P, T, C = split(P, T, C, 2)
    y = P[:, 1]
    d = (0.02 - y) / 1.14                      # 0 no ombro, 1 na barra
    top = B['upperarm_l'][1] + (0.055 if fem else 0.06)
    half = 0.33 if fem else 0.40
    X = P[:, 0] * (half + 0.06 * d)
    Z = P[:, 2] * 0.42 - 0.085 - 0.10 * d - 0.02 * np.cos(P[:, 0] * 14) * d
    Q = np.stack([X, top - d * (1.0 if fem else 1.03), Z], 1)
    low = st(0.45, 1.0, d)
    mid = st(0.12, 0.5, d) * (1 - low)
    side = st(-0.16, 0.16, Q[:, 0])
    done('Cape', Q, T, C * 0 + 0.6 * (1 - 0.25 * d[:, None]), np.zeros(len(P), int),
         [('spine_03', np.maximum(1 - low - mid, 0) + 1e-4), ('pelvis', mid + low * 0.45), ('thigh_l', low * 0.55 * side), ('thigh_r', low * 0.55 * (1 - side))])
    # saia da veste: a barra da veste do mago (do cinto para baixo) alongada até o tornozelo ou o joelho
    P0, T0, C0 = raw(mage, 'Mage_Body')
    cut = 0.60
    P1, T1, C1 = fill_side(*ring_only(*below(P0, T0, C0, cut)))
    r0 = np.hypot(P1[:, 0], P1[:, 2])
    P1, T1, C1 = split(P1, T1, C1, 2)
    reg = region(C1)
    y0 = P1[:, 1].min()
    d = np.clip((cut - P1[:, 1]) / (cut - y0), 0, 1)
    ang = np.arctan2(P1[:, 0], P1[:, 2])
    r = np.hypot(P1[:, 0], P1[:, 2])
    big = 0.42
    waist = B['spine_01'][1] - 0.03
    for nm, bottom, rx, rz in [('Robe', 0.13, 0.33, 0.33), ('Skirt', 0.55, 0.30, 0.285)]:
        tx, tz = (0.205, 0.18) if fem else (0.24, 0.205)
        if nm == 'Skirt':
            tx, tz = tx + 0.012, tz + 0.015
        e = d ** 0.62
        fold = 1 + 0.045 * np.cos(ang * 9) * d
        k = np.clip(r / big, 0.0, 1.08) / np.maximum(1.0, 1e-6)
        Q = np.stack([np.sin(ang) * (tx + (rx - tx) * e) * fold * k, waist - d * (waist - bottom), np.cos(ang) * (tz + (rz - tz) * e) * fold * k - (0.025 if nm == 'Robe' else 0.008)], 1)
        s = st(-0.1, 0.1, Q[:, 0])
        low = st(0.1, 0.8, d) * 0.9 if nm == 'Robe' else st(0.0, 0.45, d) * 0.92
        done(nm, Q, T1, C1, reg, [('pelvis', 1 - low), ('thigh_l', low * s), ('thigh_r', low * (1 - s))])
    return out


def mirror(at, tri, names):
    """A mesma peça do outro lado do corpo."""
    ix = {n: k for k, n in enumerate(names)}
    sw = np.array([ix.get(n[:-2] + '_r' if n.endswith('_l') else (n[:-2] + '_l' if n.endswith('_r') else n), k) for k, n in enumerate(names)])
    o = {k: v.copy() for k, v in at.items()}
    o['POSITION'][:, 0] *= -1
    o['NORMAL'][:, 0] *= -1
    o['JOINTS_0'] = sw[at['JOINTS_0'].astype(int)].astype(at['JOINTS_0'].dtype)
    return o, tri[:, ::-1].copy()


def sources(src):
    import glob
    d = glob.glob(src + '/kaykit_git/KayKit-Character-Pack-Adventures-1.0/addons/*/Characters/gltf')[0]
    return {n: Gltf('%s/%s.glb' % (d, n)) for n in ['Mage', 'Knight']}
