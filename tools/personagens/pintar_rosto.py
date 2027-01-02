"""Pintura dos rostos e cabelos dos heróis (montar_herois.py): íris, sobrancelha, cílios e fios pintados na própria
textura; pele com tom por classe, blush, lábios e sombra quente pela posição de cada ponto do rosto; normais de esfera
(luz limpa, sem sombra dura de nariz e bochecha) e franja recolhida até a sobrancelha."""
import re
import numpy as np
from PIL import Image
from scipy import ndimage

TIPO = lambda m: ('iris' if re.search('EyeIris|EyeHighlight|EyeExtra', m) else 'branco' if 'EyeWhite' in m else 'traco' if re.search('Brow|Eyeline|Eyelash|EyeLine|EyeLash', m)
                  else 'boca' if 'Mouth' in m else 'pele' if re.search('Face_00_SKIN', m) else 'pescoco')


def cor(h):
    return np.array([int(h[i:i + 2], 16) for i in (0, 2, 4)], 'f4') / 255


def sm(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def mescla(c, k, a):
    return c * (1 - a[..., None]) + np.asarray(k, 'f4') * a[..., None]


def iris(c, al, cores):
    """íris nova, na forma da original: aro escuro, sombra da pálpebra, luz embaixo, pupila e dois brilhos"""
    esc, meio, luz = (cor(x) for x in cores)
    l, n = ndimage.label(al > .5)
    if not n:
        return c, al
    tam = ndimage.sum(al > .5, l, range(1, n + 1))
    H, W = al.shape
    Y, X = np.mgrid[:H, :W].astype('f4')
    fora = np.zeros_like(al)
    for i in np.argsort(-tam)[:2] + 1:
        ys, xs = np.where(l == i)
        cx, cy, rx, ry = (xs.min() + xs.max()) / 2, (ys.min() + ys.max()) / 2, (np.ptp(xs) + 1) / 2, (np.ptp(ys) + 1) / 2
        x, y = (X - cx) / rx, (Y - cy) / ry
        r = np.hypot(x, y)
        q = r < 1.25
        t = np.clip(y * .5 + .5, 0, 1)
        k = esc + (meio - esc) * sm(.08, .55, t)[..., None]
        k = mescla(k, luz, sm(.48, 1.0, t) * .92 * sm(1.02, .55, r))
        ang = np.arctan2(y, x)
        fib = np.sin(ang * 23 + np.sin(ang * 7) * 2) * .5 + .5
        k = k * (1 - .16 * fib * sm(.3, .6, r))[..., None]
        k = mescla(k, meio * .5 + luz * .5, sm(.13, .0, np.abs(np.hypot(x, y * .95 - .12) - .62)) * sm(-.1, .5, y) * .55)
        k = mescla(k, esc * .28, sm(.42, .33, np.hypot(x / .92, (y - .02) / 1.05)))                  # pupila
        k = mescla(k, esc * .38, sm(.80, .97, r) * .95)                                                 # aro
        k = mescla(k, esc * .33, sm(-.18, -.85, y) * .72)                                               # sombra da pálpebra
        k = mescla(k, luz * .6 + .4, sm(.24, .10, np.hypot((x - .34) / 1.1, (y - .52) / .8)) * .85)     # brilho de baixo
        k = mescla(k, (1, 1, 1), sm(1.06, .92, np.hypot((x + .33) / .27, (y + .36) / .29)))              # brilho grande
        k = mescla(k, (1, 1, 1), sm(1.1, .85, np.hypot((x - .40) / .12, (y + .10) / .13)) * .9)
        c = np.where(q[..., None], k, c)
        fora = np.maximum(fora, sm(1.03, .985, r))
    return c, fora


def traco(c, al, escura, clara, dil, alfa=.6):
    """sobrancelha e cílios: traço mais cheio e escuro, de borda limpa"""
    a = ndimage.maximum_filter(al, size=(dil, max(1, dil // 2))) if dil > 1 else al
    a = np.clip(ndimage.gaussian_filter(a, 1.0) ** alfa * 1.15 - .08, 0, 1)
    H = al.shape[0]
    g = sm(0, 1, np.linspace(0, 1, H))[:, None] * np.ones_like(al)
    return mescla(np.broadcast_to(cor(clara), c.shape), cor(escura), g * .6 + .4), a


def fios(c, forca, semente=3):
    """fios pintados: mechas largas e finas ao longo do cabelo, por cima do desenho da fonte"""
    H, W = c.shape[:2]
    rng = np.random.default_rng(semente)
    lum = c @ np.array([.3, .59, .11], 'f4')
    s = np.zeros((H, W), 'f4')
    for passo, peso in ((3, .35), (8, .5), (22, .6)):
        n = max(4, W // passo)
        ln = 5
        g = rng.standard_normal((ln, n)).astype('f4')
        m = ndimage.map_coordinates(g, [np.repeat(np.linspace(0, ln - 1, H)[:, None], W, 1), np.repeat(np.linspace(0, n - 1, W)[None], H, 0)], order=1)
        s += m * peso
    s = np.tanh(s * 1.3)
    det = lum - ndimage.gaussian_filter(lum, (24, 7))
    k = 1 + s * forca + det * 1.6
    q = c * np.clip(k, .45, 1.6)[..., None]
    return np.clip(mescla(q, c * [1.12, .98, .86], np.clip(s, 0, 1) * .4), 0, 1)


def mapa(ps, lado):
    """posição 3D de cada ponto do atlas usado pelas peças"""
    Q, ok = np.zeros((lado, lado, 3), 'f4'), np.zeros((lado, lado), bool)
    for p in ps:
        uv, V = p['UV'] * lado, p['V']
        for f in p['F']:
            a, b, c = uv[f]
            d = (b[0] - a[0]) * (c[1] - a[1]) - (c[0] - a[0]) * (b[1] - a[1])
            if abs(d) < 1e-6:
                continue
            x0, y0 = np.maximum(np.floor(uv[f].min(0)).astype(int) - 2, 0)
            x1, y1 = np.minimum(np.ceil(uv[f].max(0)).astype(int) + 3, lado)
            gx, gy = np.meshgrid(np.arange(x0, x1) + .5, np.arange(y0, y1) + .5)
            w1 = ((gx - a[0]) * (c[1] - a[1]) - (c[0] - a[0]) * (gy - a[1])) / d
            w2 = ((b[0] - a[0]) * (gy - a[1]) - (gx - a[0]) * (b[1] - a[1])) / d
            dentro = (w1 >= -1e-3) & (w2 >= -1e-3) & (w1 + w2 <= 1.001)
            e = 2.5 / max(abs(d) ** .5, 1e-3)
            m = dentro | ((w1 > -e) & (w2 > -e) & (w1 + w2 < 1 + e) & ~ok[y0:y1, x0:x1])
            q = V[f[0]] * (1 - w1 - w2)[..., None] + V[f[1]] * w1[..., None] + V[f[2]] * w2[..., None]
            Q[y0:y1, x0:x1][m] = q[m]
            ok[y0:y1, x0:x1] |= dentro
    v = ok | (Q != 0).any(-1)
    return Q, v


def marcos(prims):
    ro = [p for p in prims if p['grupo'] == 'rosto']
    de = lambda t: [p for p in ro if TIPO(p['mat']) == t]
    ir = np.concatenate([p['V'] for p in de('iris') if 'EyeExtra' not in p['mat']] or [p['V'] for p in de('branco')])
    so = np.concatenate([p['V'] for p in ro if 'Brow' in p['mat']])
    pe = np.concatenate([p['V'] for p in de('pele')])
    x = np.abs(ir[:, 0]).mean()
    olho = np.array([x, (ir[:, 1].min() + ir[:, 1].max()) / 2, ir[:, 2].max()])
    u = x / .036
    boca = None
    for p in de('pele'):
        if 'boca' in p['morphs']:
            d = -p['morphs']['boca'][:, 1]
            s = (np.abs(p['V'][:, 0]) < .012 * u) & (d > .35 * d.max())
            if s.any() and d.max() > .001:
                boca = max(boca or 0, p['V'][s, 1].max())
    if boca is None:
        boca = np.concatenate([p['V'] for p in de('boca')])[:, 1].max() - .006 * u
    n = pe[(np.abs(pe[:, 0]) < .004 * u) & (pe[:, 1] > boca + .008 * u) & (pe[:, 1] < olho[1])]
    nariz = n[n[:, 2].argmax()] if len(n) else np.array([0, boca + .02 * u, olho[2]])
    return dict(olho=olho, u=u, sob=(so[:, 1].min(), so[:, 1].max()), boca=boca, nariz=nariz, queixo=pe[pe[:, 2] > olho[2] - .03 * u][:, 1].min(), ro=ro, de=de)


def pele(C, prims, lado, est):
    m = marcos(prims)
    u, (ex, ey, ez), bo, na = m['u'], m['olho'], m['boca'], m['nariz']
    tom = cor(est.get('tom', 'fad4bd'))
    ex /= u
    fem = est.get('fem', False)
    lab = cor(est.get('labio', 'c9635c' if fem else 'b06a58'))
    for p in m['de']('pele') + m['de']('pescoco'):
        eh_rosto = TIPO(p['mat']) == 'pele'
        Q, ok = mapa([p], lado)
        yy, xx = np.where(ok)
        if not len(yy):
            continue
        cx = slice(yy.min(), yy.max() + 1), slice(xx.min(), xx.max() + 1)
        Q, ok, c = Q[cx], ok[cx], C[..., :3][cx].copy()
        x, y, z = np.abs(Q[..., 0]) / u, Q[..., 1], Q[..., 2]
        d = lambda y0, x0, ry, rx: np.hypot((x - x0) / rx, (y - y0) / u / ry)
        med = np.median(c[ok], 0)
        lum = c @ np.array([.3, .59, .11], 'f4')
        fina = np.clip(lum / np.maximum(ndimage.gaussian_filter(lum, 9), .05), .3, 1.15)      # só o desenho fino da fonte
        larga = np.clip(ndimage.gaussian_filter(lum, 14) / float(med @ [.3, .59, .11]), .72, 1.08)
        k = tom * (.55 + .45 * larga)[..., None]
        quente, funda = tom * [.93, .74, .69], tom * [.80, .56, .53]
        if eh_rosto:
            frente = sm(-.01, .03, (z - ez) / u + .05)
            nz = d(na[1] - .001 * u, 0, .017, .011)
            fina = 1 + (fina - 1) * sm(.8, 1.5, nz)      # a mancha do nariz da fonte sai; a pintura nova entra abaixo
            k = mescla(k, quente, sm(m['sob'][1] + .012 * u, m['sob'][1] + .05 * u, y) * .62)                # sombra do cabelo na testa
            k = mescla(k, quente, sm(.052, .092, x) * .7)                                                # lados do rosto
            k = mescla(k, quente, sm(bo - .012 * u, m['queixo'] - .002 * u, y) * .45)                         # queixo
            k = mescla(k, quente, sm(1.25, .5, d(ey + .017 * u, ex, .012, .027)) * .42)                      # pálpebra
            k = mescla(k, funda, sm(1.2, .3, d(ey + .012 * u, ex + .018, .010, .014)) * (.42 if fem else .3))   # canto de fora
            k = mescla(k, quente, sm(1.2, .3, d(ey - .018 * u, ex, .006, .024)) * .3)                       # olheira macia
            k = mescla(k, quente, sm(1.1, .2, d(ey + .004 * u, .009, .020, .007)) * .17)                      # lado do nariz
            k = mescla(k, tom * [1.0, .60, .56], sm(1.15, .0, d(ey - .030 * u, ex + .012, .013, .024)) * (.34 if fem else .2) * frente)   # blush
            k = mescla(k, tom * [1.0, .70, .65], sm(1.2, .1, d(na[1], 0, .008, .010)) * .45)
            k = mescla(k, funda * .85, sm(1.1, .5, d(na[1] - .0062 * u, .0042, .0017, .0030)) * .62)           # narinas
            k = mescla(k, quente, sm(1.1, .2, d(na[1] - .007 * u, 0, .003, .009)) * .55)
            k = mescla(k, np.minimum(tom * 1.12 + .05, 1), sm(1.0, .2, d(na[1] + .003 * u, 0, .0042, .0028)) * .75)
            k = mescla(k, np.minimum(tom * 1.08 + .03, 1), sm(1.0, .1, d(ey - .021 * u, ex + .002, .006, .017)) * .4)
            # lábios: o de cima mais escuro, o de baixo com brilho
            fo = .72 if fem else .3
            cima = sm(1.12, .8, d(bo + .0004 * u, 0, .0034, .0118)) * (y > bo)
            baixo = sm(1.12, .75, d(bo - .0004 * u, 0, .0062, .0098)) * (y <= bo)
            k = mescla(k, lab * .82, cima * fo)
            k = mescla(k, lab * .75 + tom * .25, baixo * fo)
            k = mescla(k, np.minimum(lab * .4 + .6, 1), sm(1, .2, d(bo - .0036 * u, 0, .0012, .0036)) * .6 * fo)
            k = mescla(k, quente, sm(1.1, .2, d(bo - .0125 * u, 0, .0030, .011)) * .55)
            k = mescla(k, lab * .30, sm(1.1, .4, d(bo, 0, .00075, .0150)) * .7)                                    # linha da boca
        else:
            k = mescla(k, funda, sm(m['queixo'] - .055 * u, m['queixo'] + .005 * u, y) * .55)
        k = k * (np.clip(fina, .3, 1.1) ** 1.25)[..., None]
        s = ok[..., None]
        C[..., :3][cx] = np.where(s, np.clip(k, 0, 1), C[..., :3][cx])
    for p in m['de']('branco'):
        Q, ok = mapa([p], lado)
        t = sm(ey - .002 * u, ey + .013 * u, Q[..., 1])
        k = mescla(np.ones(3, 'f4') * [.985, .965, .96], np.array([.60, .52, .60], 'f4'), t * .85)
        C[..., :3][ok] = k[ok]


def normais(prims):
    """esfera na frente do rosto, cúpula no cabelo; marca cada peça na cor do vértice (R traço, G íris, B branco)"""
    m = marcos(prims)
    u, ol = m['u'], m['olho']
    c = np.array([0, ol[1] - .012 * u, ol[2] - .085 * u])
    for p in prims:
        V = p['V']
        if p['grupo'] == 'rosto':
            t = TIPO(p['mat'])
            if t == 'iris':      # íris um pouco maior: o olhar fica mais doce, sem branco em volta
                for s in (-1, 1):
                    q = V[:, 0] * s > 0
                    if q.any():
                        o = (V[q].min(0) + V[q].max(0)) / 2
                        V[q, :2] = o[:2] + (V[q, :2] - o[:2]) * 1.09
            p['marca'] = {'traco': (1, 0, 0), 'iris': (0, 1, 0), 'branco': (0, 0, 1)}.get(t, (0, 0, 0))
            e = (V - c) * [1, .55, 1.15]
            e /= np.linalg.norm(e, axis=1, keepdims=True)
            w = np.zeros(len(V)) if t == 'pescoco' else np.ones(len(V)) if t != 'pele' else sm(ol[2] - .085 * u, ol[2] - .03 * u, V[:, 2]) * sm(m['queixo'] - .012 * u, m['queixo'] + .006 * u, V[:, 1]) * .9
        elif p['grupo'] == 'cabelo' and not p['parte'] and 'Hair001' not in p.get('nao', ''):
            e = V - [0, ol[1] + .012 * u, ol[2] - .085 * u]
            e[:, 1] = np.maximum(e[:, 1], e[:, 1] * .08)
            e /= np.maximum(np.linalg.norm(e, axis=1, keepdims=True), 1e-9)
            w = np.full(len(V), .72)
        else:
            continue
        n = p['N'] * (1 - w[:, None]) + e * w[:, None]
        p['N'] = n / np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-9)


def franja(prims, op):
    """recolhe a franja: as mechas da frente encurtam até logo acima da sobrancelha, com as pontas inteiras"""
    m = marcos(prims)
    u, ol = m['u'], m['olho']
    b = m['sob'][0] + (m['sob'][1] - m['sob'][0]) * op.get('ate', .45)
    hs = [p for p in prims if p['grupo'] == 'cabelo' and not p['parte'] and not re.search('HairBack', p['mat']) and p['src'] != 'gsan']
    if not hs:
        return
    yt = m['sob'][1] + op.get('raiz', .06) * u
    L = op.get('larg', .056) * u
    V = np.concatenate([p['V'] for p in hs])
    s = (V[:, 2] > ol[2] - .012 * u) & (np.abs(V[:, 0]) < L) & (V[:, 1] < yt) & (V[:, 1] > ol[1] - .07 * u)
    if not s.any():
        return
    lo = np.percentile(V[s, 1], 12)
    if lo >= b:
        return
    k = max((yt - b) / (yt - lo), op.get('minimo', .66))
    print('  franja', round(k, 2), flush=True)
    for p in hs:
        v = p['V']
        w = sm(ol[2] - .035 * u, ol[2] - .008 * u, v[:, 2]) * sm(L * 1.75, L * .8, np.abs(v[:, 0]))
        y = np.where(v[:, 1] < yt, yt - (yt - v[:, 1]) * k, v[:, 1])
        v[:, 1] = v[:, 1] * (1 - w) + y * w
        # nenhuma mecha por cima dos olhos: as do meio param na sobrancelha, as do lado abrem até a têmpora
        x = np.abs(v[:, 0])
        meio = w * sm(.052 * u, .042 * u, x) * (v[:, 1] < b)
        v[:, 1] += (b - v[:, 1]) * .9 * meio
        T = .070 * u
        x2 = np.where(x < 1.4 * T, .98 * T + .3 * x, x)
        w = sm(ol[2] - .06 * u, ol[2] - .03 * u, v[:, 2]) * sm(b + .010 * u, b - .026 * u, v[:, 1]) * sm(m['queixo'] - .05 * u, m['boca'], v[:, 1]) * sm(.030 * u, .045 * u, x)
        v[:, 0] = np.sign(v[:, 0]) * (x * (1 - w) + x2 * w)


def ajuste(prims, op):
    """proporções do rosto: olhos=(largura, altura) encolhe o olho inteiro, com pálpebra e cílios, sem mexer no nariz;
    sob=(espessura, sobe) afina a sobrancelha em volta da própria linha"""
    if not op:
        return
    m = marcos(prims)
    u, (ex, ey, _) = m['u'], m['olho']
    for p in m['ro']:
        V, t = p['V'], TIPO(p['mat'])
        if 'Brow' in p['mat']:
            if 'sob' in op:
                k, sobe = op['sob']
                for s in (-1, 1):
                    q = V[:, 0] * s > 0
                    if q.sum() > 3:
                        l = np.polyval(np.polyfit(V[q, 0], V[q, 1], 2), V[q, 0])
                        V[q, 1] = l + (V[q, 1] - l) * k + sobe * u
            continue
        if t == 'pescoco':
            continue
        if 'longo' in op and t != 'traco':      # rosto adulto: um pouco mais comprido dos olhos ao queixo
            b = V[:, 1] < ey - .012 * u
            V[b, 1] = ey - .012 * u + (V[b, 1] - ey + .012 * u) * op['longo']
        dx, dy = (np.abs(V[:, 0]) - ex) / u, (V[:, 1] - ey) / u
        if 'olhos' not in op or t == 'boca':
            continue
        w = sm(-.036, -.026, dx) * sm(.066, .044, dx) * sm(.045, .018, np.abs(dy))
        for i, (c, k) in enumerate(zip((dx, dy), op['olhos'])):
            f = 1 - w * (1 - k)
            novo = c * f
            V[:, i] = (np.sign(V[:, 0]) * (ex + novo * u)) if i == 0 else ey + novo * u
            for d in p['morphs'].values():
                d[:, i] *= f
