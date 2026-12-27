"""Cabelo curto penteado para trás e barba cheia feitos pelo projeto, mecha por mecha, sobre o crânio de uma fonte
(montar_herois.py, FONTES[...]['mechas']). Medidas em metros, no espaço da fonte; as mechas presas ao osso da cabeça."""
import numpy as np
from PIL import Image
from scipy import ndimage
from scipy.spatial import cKDTree

LADO, COL = 1024, 8


def textura(tons):
    """oito colunas de tom (castanhos e grisalhos), com fios finos, raiz funda e beirada escura: cada mecha usa uma"""
    rng = np.random.default_rng(5)
    larg = LADO // COL
    v = np.linspace(0, 1, LADO)[:, None]
    im = np.zeros((LADO, LADO, 3), 'f4')
    for k in range(COL):
        c = np.array([int(tons[k][i:i + 2], 16) for i in (0, 2, 4)], 'f4') / 255
        g = rng.standard_normal((7, larg))
        f = ndimage.map_coordinates(ndimage.gaussian_filter1d(g, 1.1, axis=1) * 1.6, np.meshgrid(np.linspace(0, 6, LADO), np.arange(larg), indexing='ij'), order=1)
        x = np.abs(np.linspace(-1, 1, larg))[None]
        s = (.62 + .46 * np.clip(v / .45, 0, 1)) * (1 - .42 * x ** 3) * (1 + .20 * np.clip(f, -1.6, 1.6))
        im[:, k * larg:(k + 1) * larg] = c * s[..., None]
    return Image.fromarray(np.dstack([np.clip(im, 0, 1) * 255, np.full((LADO, LADO), 255)]).astype('u1'))


class Malha:
    def __init__(self):
        self.V, self.N, self.U, self.F, self.n = [], [], [], [], 0

    def mecha(self, P, Nn, w, col, alto=.35):
        """fita em arco ao longo de P (pontos) com normais Nn, largura w e ponta fina"""
        m = len(P)
        t = np.linspace(0, 1, m)
        T = np.gradient(P, axis=0)
        B = np.cross(T, Nn)
        B /= np.maximum(np.linalg.norm(B, axis=1, keepdims=True), 1e-9)
        Nn = Nn / np.linalg.norm(Nn, axis=1, keepdims=True)
        lar = w * np.minimum(.10 + t * 3.0, 1) * np.clip(1 - t ** 3.2, .04, 1)
        us = np.array([-1, -.55, 0, .55, 1.0])
        for u in us:
            self.V.append(P + B * (lar * u / 2)[:, None] + Nn * (lar * alto * (1 - u * u))[:, None])
            q = Nn + B * u * .8
            self.N.append(q / np.linalg.norm(q, axis=1, keepdims=True))
            self.U.append(np.stack([np.full(m, (col + .5 + u * .46) / COL), .01 + t * .98], 1))
        o = self.n
        for a in range(4):
            for i in range(m - 1):
                p, q, r, s = o + a * m + i, o + (a + 1) * m + i, o + (a + 1) * m + i + 1, o + a * m + i + 1
                self.F += [[p, q, r], [p, r, s]]
        self.n += 5 * m

    def touca(self, V, N, F, fora, col):
        """fundo na cor do cabelo por baixo das mechas"""
        u, G = np.unique(F, return_inverse=True)
        self.V.append(V[u] + N[u] * fora)
        self.N.append(N[u])
        self.U.append(np.tile([(col + .5) / COL, .10], (len(u), 1)))
        self.F += (G.reshape(-1, 3) + self.n).tolist()
        self.n += len(u)

    def prim(self, nome, base):
        V = np.concatenate(self.V)
        J = np.zeros((len(V), 4), int)
        return dict(base, name=nome, mat='Mecha', img='mecha', V=V, N=np.concatenate(self.N), UV=np.concatenate(self.U), F=np.array(self.F), J=J, W=np.tile([1.0, 0, 0, 0], (len(V), 1)), bones=['Head'], morphs={})


def gera(s, tons):
    rng = np.random.default_rng(11)
    pele = [p for p in s.prims if 'Face_00_SKIN' in p['mat'] or ('Body_00_SKIN' in p['mat'] and p['V'][:, 1].min() > s.joints['Head'][1] - .05)]
    crn = [p for p in pele if not (np.abs(p['V'][:, 0]).max() > .092 and len(p['F']) < 600 and p['V'][:, 1].max() < 1.68)]     # sem as orelhas
    A = np.concatenate([p['V'][p['F']] for p in crn])
    b = rng.dirichlet([1, 1, 1], (len(A), 10))
    S = np.concatenate([np.einsum('nk,nkj->nj', b[:, i], A) for i in range(10)])
    # ---- cabelo: meridianos de orelha a orelha; cada mecha sai da frente e corre para trás
    C = np.array([0, 1.655, .005])
    D = S - C
    R = np.linalg.norm(D, axis=1)
    arv = cKDTree(D / R[:, None])

    def sup(lat, beta):
        d = np.stack([np.sin(lat), np.cos(lat) * np.sin(beta), np.cos(lat) * np.cos(beta)], -1)
        di, i = arv.query(d, k=12)
        return d, C + d * (R[i].mean(-1))[..., None]
    linha = lambda la: np.interp(abs(la), [0, 14, 34, 52, 66, 80], [27, 30, 26, 13, -1, -16])     # contorno da testa, com entradas leves
    H = Malha()
    for p in crn:
        d = p['V'] - C
        la, be = np.degrees(np.arcsin(np.clip(d[:, 0] / np.linalg.norm(d, axis=1), -1, 1))), np.degrees(np.arctan2(d[:, 1], d[:, 2])) % 360
        be = np.where(be > 300, be - 360, be)
        dentro = np.array([linha(a) for a in la]) + 3 < be
        dentro &= (be < 214)
        f = p['F'][dentro[p['F']].all(1)]
        if len(f):
            H.touca(p['V'], p['N'], f, .003, 0)
    for r in range(9):
        for la0 in np.arange(-56, 56.1, 5.6 if r else 2.8):
            la = la0 + (r % 2) * 2.8 + rng.uniform(-1.3, 1.3)
            if abs(la) > 58:
                continue
            b0 = linha(la) + r * 21 + rng.uniform(-3, 3) - (rng.uniform(1, 7) if r == 0 else 0)
            comp = rng.uniform(50, 64) * (1.12 if r == 0 else 1)
            b1 = min(b0 + comp, 216)
            if b1 - b0 < 24:
                continue
            t = np.linspace(0, 1, 9)
            lat = np.radians(la + rng.uniform(-5, 5) * t ** 2)
            d, P = sup(lat * np.ones(9), np.radians(b0 + (b1 - b0) * t))
            frente = np.clip(1 - r / 3, 0, 1) * np.clip(1 - abs(la) / 62, 0, 1)
            alt = .003 + (.0095 + .019 * frente) * np.sin(np.pi * np.minimum(t * 1.12, 1)) ** .8 + .003 * t + rng.uniform(0, .003)
            w = (.0150 if r else .0135) * (.62 + .38 * np.cos(np.radians(la))) * rng.uniform(.9, 1.2)
            lado = abs(la) > 48
            col = rng.choice([4, 5, 6, 7, 2]) if lado and rng.random() < .62 else rng.choice([0, 1, 2, 3, 0, 1, 2, 5, 6])
            H.mecha(P + d * alt[:, None], d, w, col, .26)
    # lados: por cima e por trás da orelha as mechas correm para trás e para baixo; na frente descem até a costeleta
    for s_ in (-1, 1):
        for r, el0 in enumerate(np.arange(-46, 41, 7.0)):
            for az0 in np.arange(58, 176, 10.0):
                az, el = az0 + (r % 2) * 5 + rng.uniform(-2, 2), el0 + rng.uniform(-1.5, 1.5)
                piso = np.interp(az, [60, 66, 84, 90, 104, 118, 180], [14, -26, -30, -4, -4, -38, -46])
                teto = np.interp(az, [58, 72, 180], [22, 40, 34])
                if el < piso or el > teto:
                    continue
                t = np.linspace(0, 1, 7)
                cost = 1 - np.clip((az - 66) / 14, 0, 1)
                az_, el_ = np.radians(az + (44 - 38 * cost * (el < 0)) * t), np.radians(el - (12 + 10 * cost * (el < 0)) * t ** 1.3)
                d = np.stack([s_ * np.sin(az_) * np.cos(el_), np.sin(el_), np.cos(az_) * np.cos(el_)], -1)
                P = C + d * R[arv.query(d, k=12)[1]].mean(-1)[..., None]
                alt = .004 + .0100 * np.sin(np.pi * np.minimum(t * 1.1, 1)) + .00004 * (el + 46) + rng.uniform(0, .0015)
                H.mecha(P + d * alt[:, None], d, .0145 * rng.uniform(.9, 1.2), rng.choice([4, 5, 6, 7, 6, 1, 2, 0]), .26)
    # ---- barba: cheia e aparada, acompanha o maxilar; mechas curtas em camadas de cima para baixo
    E = np.array([0, 0, .015])
    fi = np.degrees(np.arctan2(S[:, 0], S[:, 2] - E[2]))
    ra = np.hypot(S[:, 0], S[:, 2] - E[2])
    q = (S[:, 1] < 1.64) & (np.abs(fi) < 100)
    T2, r2 = cKDTree(np.stack([fi[q] * .0016, S[q, 1]], 1)), ra[q]
    topo = lambda f: np.interp(abs(f), [0, 17, 24, 40, 60, 80, 90], [1.524, 1.527, 1.549, 1.556, 1.575, 1.606, 1.622])
    base = lambda f: np.interp(abs(f), [0, 25, 55, 90], [1.499, 1.503, 1.522, 1.545])
    G = Malha()

    def ponto(f, y):
        d_, i = T2.query([f * .0016, y], k=14)
        r_ = np.percentile(r2[i], 75)
        a = np.radians(f)
        return np.array([np.sin(a), 0, np.cos(a)]), np.array([np.sin(a) * r_, y, E[2] + np.cos(a) * r_])
    for p in crn:
        v = p['V']
        f_ = np.degrees(np.arctan2(v[:, 0], v[:, 2] - E[2]))
        ok = (np.abs(f_) < 86) & (v[:, 1] < np.array([topo(a) for a in f_]) - .002)
        f = p['F'][ok[p['F']].all(1)]
        if len(f):
            G.touca(v, p['N'], f, .0025, 0)
    nr = 6
    for r in range(nr):             # de baixo para cima: a camada de cima cai por cima da outra
        for f0 in np.arange(-88, 88.1, 6.0):
            f = f0 + (r % 2) * 3 + rng.uniform(-1.3, 1.3)
            if abs(f) > 84:
                continue
            h = r / (nr - 1)
            y = base(f) + (topo(f) - base(f)) * h + rng.uniform(-.002, .002)
            n, P0 = ponto(f, y)
            fr = np.clip(1 - abs(f) / 85, 0, 1)
            comp = (.022 + .027 * fr ** .8) * rng.uniform(.88, 1.12) + .012 * h * fr
            t = np.linspace(0, 1, 7)[:, None]
            fora = .003 + (.007 + .010 * fr) * np.sin(np.pi * np.minimum(t * .78, 1)) + .003 * h
            P = P0 + n * fora + np.array([0, -1, 0]) * comp * t
            P[:, 0] *= (1 - .20 * t ** 1.6)[:, 0]
            P[:, 2] += (.010 * fr * t ** 1.4)[:, 0]
            col = rng.choice([4, 5, 6, 7]) if rng.random() < (.42 if abs(f) < 22 else .20) else rng.choice([0, 1, 2, 3, 1, 2])
            G.mecha(P, np.tile(n + [0, .15, 0], (7, 1)), .0135 * rng.uniform(.9, 1.2), col, .30)
    for s_ in (-1, 1):              # bigode
        for k in range(8):
            u = k / 7
            f = np.linspace(1 + 9 * u, 27 + 12 * u, 7) * s_
            y = np.linspace(1.5600 - .001 * u, 1.533 + .004 * u, 7) + .0035 * np.sin(np.linspace(0, np.pi, 7)) - .0012 * (k % 2)
            q_ = [ponto(a, b_) for a, b_ in zip(f, y)]
            n, P = np.array([x[0] for x in q_]), np.array([x[1] for x in q_])
            P[:, [0, 2]] = ndimage.gaussian_filter1d(P[:, [0, 2]], 1.0, axis=0, mode='nearest')
            G.mecha(P + n * (.004 + .005 * np.sin(np.linspace(.3, np.pi, 7)))[:, None], n, .0092, rng.choice([1, 2, 3, 5, 2, 1]), .36)
    mod = crn[0]
    img = textura(tons)
    velha = s.image
    s.image = lambda i: img if i == 'mecha' else velha(i)
    s.prims += [H.prim('Mecha_cabelo', mod), G.prim('Mecha_barba', mod)]
