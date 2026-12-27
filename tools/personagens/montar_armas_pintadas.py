"""Armas, escudos, aljava e livro pintados à mão (CC BY e CC0; autores em client/assets/characters/weapons/LICENCA.txt):
põe cada modelo nos eixos do jogo (+Y para a ponta, lâmina em X, cabeça de machado para +X, arco com o tiro em +Z,
escudo com a face em +Z), no tamanho da família e com a origem na mão; simplifica, tinge e grava um GLB com todas as
malhas, um PNG por arma e a máscara de tinta (R metal, G guarnição).
Uso: python montar_armas_pintadas.py <pasta com uid/uid.glb> <saída>"""
import json, os, re, sys
import numpy as np
import trimesh
from PIL import Image
from scipy import ndimage
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from montar_herois import componentes, reduzir, hsv, Writer

# nome: (uid, malhas, comprimento m, ponto da mão 0..1, extras). vira: ponta para o outro lado; gira: graus em volta
# do cabo; tris: teto; eixo: vetor do cabo na fonte (senão, ajuste pela metade fina); 'plano': escudo (normal da face)
ITENS = {
    'espada_a': ('55de87', '.', .98, .16, {}),
    'espada_b': ('e076a1', 'Espada', 1.0, .14, {}),
    'espada_c': ('41ec50', '.', 1.0, .15, {}),
    'espada_d': ('516d74', '.', 1.02, .15, {}),
    'montante_a': ('46c689', 'Object_0', 1.34, .15, {}),
    'montante_b': ('979c74', 'greatsword', 1.36, .17, {}),
    'montante_c': ('f12a0a', '.', 1.36, .18, {}),
    'machado_a': ('88965e', '.', .78, .2, {}),
    'machado_b': ('6fa909', '.', .84, .2, {}),
    'machado_c': ('aa25ad', '.', .86, .22, {}),
    'machadao_s': ('6fa909', '.', 1.2, .28, {}),
    'machadao_a': ('b67795', 'FantasyAxe', 1.24, .28, {}),
    'machadao_b': ('d265fe', '.', 1.26, .3, {}),
    'machadao_c': ('21f7d9', '.', 1.26, .3, {}),
    'martelo_a': ('c5b39a', '.', .82, .18, {}),
    'martelo_b': ('776bed', '.', .84, .18, {}),
    'martelo_c': ('9cdb16', '.', .88, .18, {}),
    'lanca_a': ('8dda9e', '.', 1.95, .42, {}),
    'lanca_b': ('0168a9', '.', 1.95, .42, {}),
    'lanca_c': ('dfa2df', 'PikeAxe_PikeAxe', 2.0, .42, {}),
    'lanca_d': ('fa16bf', '.', 2.0, .42, {}),
    'arco_a': ('2c1c2d', '.', 1.16, .5, {'arco': 1}),
    'arco_b': ('767116', '^bow_low1', 1.2, .5, {'arco': 1}),
    'arco_c': ('c2b6e4', 'Cylinder.006_Bow|Sphere3D', 1.24, .5, {'arco': 1, 'tris': 3200}),
    'aljava_a': ('767116', '^Quiver1', .62, .5, {'tris': 1500}),
    'aljava_b': ('c2b6e4', 'Cube_Quiver', .62, .5, {'tris': 1500}),
    'cajado_a': ('be964c', '.', 1.62, .46, {'tris': 3000}),
    'cajado_b': ('f76dac', '.', 1.66, .46, {}),
    'cajado_c': ('891292', '.', 1.62, .46, {}),
    'cajado_d': ('371b07', '.', 1.66, .46, {'tris': 3000}),
    'cetro_a': ('f76dac', '.', .82, .22, {'curto': .62}),
    'cetro_b': ('371b07', '.', .82, .22, {'curto': .55, 'tris': 2200}),
    'varinha_a': ('be964c', '.', .5, .2, {'curto': .5, 'tris': 1400}),
    'varinha_b': ('891292', '.', .5, .2, {'curto': .6}),
    'adaga_a': ('8ea3ff', '.', .42, .22, {}),
    'adaga_b': ('2f482d', '.', .42, .24, {'tris': 1500}),
    'garra_a': ('a5ecd8', '.', .46, .3, {}),
    'escudo_a': ('e076a1', 'Escudo', .62, .5, {'plano': 1}),
    'escudo_b': ('1975fe', 'Low|low', .66, .5, {'plano': 1}),
    'broquel_a': ('ca2538', '.', .46, .5, {'plano': 1}),
    'broquel_b': ('233d6e', '.', .48, .5, {'plano': 1, 'tris': 2400}),
    'broquel_c': ('b67795', 'FantasyShield_Mat', .5, .5, {'plano': 1, 'tris': 2400}),
    'livro_a': ('d3be15', '.', .3, .5, {'plano': 1}),
}
AJUSTE = json.load(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), 'armas_ajuste.json'))) if os.path.exists(os.path.join(os.path.dirname(os.path.abspath(__file__)), 'armas_ajuste.json')) else {}


def ler(raiz, uid, rx):
    s = trimesh.load('%s/%s/%s.glb' % (raiz, uid, uid))
    V, N, U, F, I = [], [], [], [], []
    o = 0
    ims = []
    for n in s.graph.nodes_geometry:
        t, g = s.graph[n]
        if not re.search(rx, g):
            continue
        m = s.geometry[g]
        nb = np.linalg.inv(t[:3, :3]).T
        mt = m.visual.material
        im = mt.baseColorTexture
        if im is None:
            continue
        k = next((i for i, (a, _) in enumerate(ims) if a is im or a.tobytes() == im.tobytes()), None)
        if k is None:
            k = len(ims)
            ims.append((im, mt.emissiveTexture))
        V.append(trimesh.transform_points(m.vertices, t))
        q = m.vertex_normals @ nb.T
        N.append(q / np.maximum(np.linalg.norm(q, axis=1, keepdims=True), 1e-9))
        uv = m.visual.uv.copy()
        uv[:, 1] = 1 - uv[:, 1]
        uv -= np.floor(uv.min(0) + 1e-4)
        U.append(uv)
        F.append((m.faces if np.linalg.det(t[:3, :3]) > 0 else m.faces[:, ::-1]) + o)
        I.append(np.full(len(m.vertices), k))
        o += len(m.vertices)
    V, N, U, F, I = map(np.concatenate, (V, N, U, F, I))
    # mais de uma textura: lado a lado
    if len(ims) > 1:
        q = len(ims)
        U = np.clip(U, 0, 1)
        U[:, 0] = (U[:, 0] + I) / q
        im = Image.new('RGBA', (1024 * q, 1024))
        em = Image.new('RGB', im.size)
        for i, (a, e) in enumerate(ims):
            im.paste(a.convert('RGBA').resize((1024, 1024)), (1024 * i, 0))
            if e is not None:
                em.paste(e.convert('RGB').resize((1024, 1024)), (1024 * i, 0))
    else:
        im = ims[0][0].convert('RGBA')
        em = ims[0][1].convert('RGB').resize(im.size) if ims[0][1] is not None else None
    return V, N, U, F, im, em


def eixos(V, F, ex, aj):
    a = np.linalg.norm(np.cross(V[F[:, 1]] - V[F[:, 0]], V[F[:, 2]] - V[F[:, 0]]), axis=1)
    c = V[F].mean(1)
    def pca(c, a):
        m = np.average(c, axis=0, weights=a)
        _, v = np.linalg.eigh(np.cov((c - m).T, aweights=a))
        return m, v[:, ::-1].T
    m, v = pca(c, a)
    if ex.get('plano'):
        v[0] = np.eye(3)[np.abs(v[0]).argmax()] if np.abs(v[0]).max() > .9 else v[0]
        z = v[2]
        y = np.array([0, 1., 0]) - z * z[1]
        if np.linalg.norm(y) < .3:
            y = np.array([0, 0, 1.]) - z * z[2]
        y /= np.linalg.norm(y)
        R = np.stack([np.cross(y, z), y, z])
    else:
        y = v[0]
        if not ex.get('arco'):
            for _ in range(4):      # o cabo: a metade em que a peça é mais fina
                t = (c - m) @ y
                r = np.linalg.norm(c - m - np.outer(t, y), axis=1)
                q = np.quantile(t, [.0, .5, 1])
                mm = (q[0] + q[2]) / 2
                lado = t < mm if np.average(r[t < mm], weights=a[t < mm]) < np.average(r[t >= mm], weights=a[t >= mm]) else t >= mm
                m2, v2 = pca(c[lado], a[lado])
                if v2[0] @ y < 0:
                    v2[0] *= -1
                if v2[0] @ y > .93:
                    y, m = v2[0], m2
        if np.abs(y).max() > .985:
            y = np.eye(3)[np.abs(y).argmax()] * np.sign(y[np.abs(y).argmax()])
        if y @ np.array([.1, 1, .05]) < 0:
            y = -y
        if aj.get('vira'):
            y = -y
        d = c - m - np.outer((c - m) @ y, y)
        _, v3 = np.linalg.eigh(np.cov(d.T, aweights=a))
        x = v3[:, 2] - y * (v3[:, 2] @ y)
        x /= np.linalg.norm(x)
        R = np.stack([x, y, np.cross(x, y)])
    g = np.radians(aj.get('gira', 0))
    G = np.array([[np.cos(g), 0, np.sin(g)], [0, 1, 0], [-np.sin(g), 0, np.cos(g)]])
    g = np.radians(aj.get('rola', 0))
    Z = np.array([[np.cos(g), -np.sin(g), 0], [np.sin(g), np.cos(g), 0], [0, 0, 1]])
    return m, Z @ G @ R


def main(raiz, saida, so):
    os.makedirs(saida, exist_ok=True)
    w = Writer()
    info = {}
    for nome, (uid, rx, comp, mao, ex) in ITENS.items():
        if so and nome not in so:
            continue
        aj = AJUSTE.get(nome, {})
        V, N, U, F, im, em = ler(raiz, uid, rx)
        m, R = eixos(V, F, ex, aj)
        V, N = (V - m) @ R.T, N @ R.T
        if ex.get('arco'):
            V[:, [0, 2]] = V[:, [2, 0]] * [-1, 1]
            N[:, [0, 2]] = N[:, [2, 0]] * [-1, 1]
            z = np.abs(V[:, 1]) > .8 * np.abs(V[:, 1]).max()
            if V[z, 2].mean() > np.median(V[:, 2]):     # pontas para trás
                V[:, [0, 2]] *= -1
                N[:, [0, 2]] *= -1
        elif re.match('machado|martelo', nome) and V[F].mean(1)[:, 0].mean() < 0 and not aj.get('gira'):
            V[:, [0, 2]] *= -1
            N[:, [0, 2]] *= -1
        if aj.get('avesso'):
            V[:, [0, 2]] *= -1
            N[:, [0, 2]] *= -1
        corda = None
        if ex.get('arco'):      # a corda do modelo sai: o jogo desenha a dele, que dobra na mão
            l = componentes(dict(V=V, F=F))
            tira = np.zeros(len(F), bool)
            for q in range(l.max() + 1):
                v = V[F[l == q].ravel()]
                if np.ptp(v[:, 1]) > .55 * np.ptp(V[:, 1]) and np.ptp(v[:, 2]) < .035 * np.ptp(V[:, 1]):
                    tira |= l == q
                    corda = [v[:, 1].max(), v[:, 1].min(), v[:, 2].mean()]
            F = F[~tira]
            V[:, 2] -= V[F.ravel()][np.abs(V[F.ravel()][:, 1] - V[:, 1].mean()) < .08 * np.ptp(V[:, 1])][:, 2].mean() * 0
        k = comp / np.ptp(V[:, 1])
        if ex.get('curto'):         # cetro e varinha: a cabeça do cajado com menos cabo
            y0 = V[:, 1].min() + np.ptp(V[:, 1]) * ex['curto']
            b = V[:, 1] < y0
            V[b, 1] = y0 + (V[b, 1] - y0) * aj.get('cabo', .35)
            k = comp / np.ptp(V[:, 1])
        V *= k * aj.get('grosso', 1.0) if ex.get('plano') else 1
        if not ex.get('plano'):
            V *= np.array([k * aj.get('largo', 1.0), k, k * aj.get('largo', 1.0)])
        dy = V[:, 1].min() + np.ptp(V[:, 1]) * mao
        V[:, 1] -= dy
        if ex.get('arco'):      # o punho na origem
            meio = V[np.abs(V[:, 1]) < .09]
            dz = (meio[:, 2].max() + np.median(meio[:, 2])) / 2 - .06
            V[:, 2] -= dz
            V[:, 0] -= np.median(V[:, 0])
            corda = [corda[0] * k - dy, corda[1] * k - dy, corda[2] * k - dz] if corda else [V[:, 1].max() * .97, V[:, 1].min() * .97, V[:, 2].min() + .01]
        if ex.get('plano') or nome.startswith('aljava'):
            V[:, [0, 2]] -= (V[:, [0, 2]].max(0) + V[:, [0, 2]].min(0)) / 2
        # textura 512 (o brilho próprio entra na cor) e máscara de tinta
        a = np.asarray(im.resize((512 * (im.size[0] // im.size[1] or 1), 512), Image.LANCZOS)).astype('f4') / 255
        c = a[..., :3]
        if em is not None:
            c = 1 - (1 - c) * (1 - np.asarray(em.resize((a.shape[1], 512))).astype('f4') / 255 * .8)
        usa = c[a[..., 3] > .5] if (a[..., 3] > .5).any() else c.reshape(-1, 3)
        lum = float(np.median(usa @ [.299, .587, .114]))
        gan = np.clip(aj.get('luz', .46) / max(lum, .02), .8, 2.4)     # pinturas escuras demais para a luz do jogo
        c = np.clip(1 - np.exp(-c * gan * 1.25), 0, 1) if gan > 1.3 else np.clip(c * gan, 0, 1)
        H, S, L = hsv(c)
        metal = np.clip((.30 - S) / .12, 0, 1) * np.clip((L - .15) / .15, 0, 1)
        ouro = ((H > 22) & (H < 58) & (S > .38) & (L > .42)).astype('f4')
        M = np.dstack([ndimage.gaussian_filter(metal, 1), ndimage.gaussian_filter(ouro, 1) * (1 - metal), np.zeros_like(metal)])
        lin = (c ** 2.2) @ [.299, .587, .114]
        info[nome] = [round(float(np.average(lin, weights=M[..., i] + 1e-6)), 3) for i in (0, 1)] + ([round(float(x), 3) for x in corda] if corda else [])
        Image.fromarray((np.dstack([c, np.ones_like(H)]) * 255).round().astype('u1')).convert('RGB').save('%s/%s.png' % (saida, nome))
        Image.fromarray((M * 255).astype('u1')).resize((M.shape[1] // 2, 256)).save('%s/%s_regioes.png' % (saida, nome))
        for suf, teto in (('', ex.get('tris', 2400)),):
            p = dict(V=V.copy(), N=N.copy(), UV=U.copy(), F=F.copy(), J=np.zeros((len(V), 4), int), W=np.tile([1., 0, 0, 0], (len(V), 1)), morphs={}, bones=['x'])
            if len(F) > teto:
                reduzir(p, teto, trava=False)
            pr = {'attributes': {'POSITION': w.acc(p['V'].astype('<f4'), 'VEC3', 34962, True), 'NORMAL': w.acc(p['N'].astype('<f4'), 'VEC3', 34962), 'TEXCOORD_0': w.acc(p['UV'].astype('<f4'), 'VEC2', 34962)},
                  'indices': w.acc(p['F'].astype('<u4').ravel(), 'SCALAR', 34963), 'material': 0}
            w.j['meshes'].append({'name': nome + suf, 'primitives': [pr]})
            w.j['nodes'].append({'name': nome + suf, 'mesh': len(w.j['meshes']) - 1})
            if not suf:
                print(nome, uid, len(p['F']), V.min(0).round(2), V.max(0).round(2), 'luz %.2f' % gan, flush=True)
    w.j['materials'] = [{'name': 'arma', 'doubleSided': True}]
    w.j.pop('skins', None)
    w.j['scenes'][0]['nodes'] = list(range(len(w.j['nodes'])))
    w.save(saida + '/armas_pintadas.glb')
    with open(os.path.join(os.path.dirname(os.path.abspath(__file__)), '../../client/scripts/armas_dados.gd'), 'w') as g:
        g.write('extends RefCounted\n## Gerado por tools/personagens/montar_armas_pintadas.py: de cada arma, a luminância média do metal e da\n## guarnição (referência da tinta) e, nos arcos, onde a corda prende: alto, baixo (y) e a posição em z.\nconst ARMAS := {\n')
        for k, v in info.items():
            g.write('\t"%s": %s,\n' % (k, json.dumps(v)))
        g.write('}\n')


if __name__ == '__main__':
    main(sys.argv[1], sys.argv[2], sys.argv[3:])
