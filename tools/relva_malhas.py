#!/usr/bin/env python3
"""Níveis de detalhe da relva (D228): lê os três tufos do kit e escreve client/scripts/relva_malhas.gd.

O importador do Godot não simplifica folha solta (trava as bordas), então o tufo ia inteiro para a placa a qualquer
distância. Aqui cada folha perde arestas da que menos muda para a que mais muda; o erro é a maior distância medida entre
a folha original e a simplificada, nos dois sentidos (ou a largura perdida), em unidades do modelo. Uso: python3 tools/relva_malhas.py
"""
import base64
import collections
import json
import os

import numpy as np

RAIZ = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "client")
R = os.path.join(RAIZ, "assets", "mundo", "natureza", "")
ERROS = [0.004, 0.008, 0.013, 0.02, 0.03, 0.045]


def load(n):
    j = json.load(open(R + n + ".gltf"))
    bufs = [open(R + b["uri"], "rb").read() for b in j["buffers"]]

    def acc(i):
        a = j["accessors"][i]
        v = j["bufferViews"][a["bufferView"]]
        k = {"SCALAR": 1, "VEC3": 3}[a["type"]]
        t = {5126: "f4", 5123: "u2", 5125: "u4"}[a["componentType"]]
        ini = v.get("byteOffset", 0) + a.get("byteOffset", 0)
        return np.frombuffer(bufs[v["buffer"]], t, a["count"] * k, ini).reshape(-1, k)

    p = j["meshes"][0]["primitives"][0]
    pos = acc(p["attributes"]["POSITION"]).astype(float)
    u, inv = np.unique(np.round(pos, 4), axis=0, return_inverse=True)
    return u, inv.ravel()[acc(p["indices"]).reshape(-1, 3).astype(int)]


def dist(P, A, B, C):
    """Distância de cada ponto ao triângulo mais próximo."""
    P = P[:, None]
    ab, ac, ap = B - A, C - A, P - A
    n = np.cross(ab, ac)
    nn = (n ** 2).sum(1)
    with np.errstate(all="ignore"):
        v = (np.cross(ap, ac) * n).sum(2) / nn
        w = (np.cross(ab, ap) * n).sum(2) / nn
        d = np.abs((ap * n).sum(2)) / np.sqrt(nn)
    dentro = (v >= 0) & (w >= 0) & (v + w <= 1) & (nn > 1e-14)

    def seg(a, b):
        e = b - a
        t = np.clip(((P - a) * e).sum(2) / np.maximum((e ** 2).sum(1), 1e-14), 0, 1)
        return np.linalg.norm(P - (a + t[..., None] * e), axis=2)

    return np.where(dentro, d, np.minimum(np.minimum(seg(A, B), seg(B, C)), seg(C, A))).min(1)


def amostras(P, T):
    a, b, c = P[T[:, 0]], P[T[:, 1]], P[T[:, 2]]
    return np.concatenate([a, b, c, (a + b) / 2, (b + c) / 2, (c + a) / 2, (a + b + c) / 3])


def folhas(T):
    pai = {}

    def raiz(x):
        pai.setdefault(x, x)
        while pai[x] != x:
            x = pai[x]
        return x

    for t in T:
        for q in t[1:]:
            pai[raiz(q)] = raiz(t[0])
    g = collections.defaultdict(list)
    for t in T:
        g[raiz(t[0])].append(t)
    return [np.array(x) for x in g.values()]


def area(P, T):
    return np.linalg.norm(np.cross(P[T[:, 1]] - P[T[:, 0]], P[T[:, 2]] - P[T[:, 0]]), axis=1).sum() / 2


def simplifica(P, T):
    A0, L = area(P, T), np.ptp(P[T.ravel()], axis=0).max()
    S = np.unique(amostras(P, T), axis=0)
    seq, atual, erro = [(0.0, T)], T, 0.0
    while len(atual) > 1 and erro <= ERROS[-1]:
        E = {(a, b) for t in atual for a, b in ((t[0], t[1]), (t[1], t[2]), (t[2], t[0]))}
        melhor = None
        for u, v in sorted(E | {(b, a) for a, b in E}):
            N = np.where(atual == u, v, atual)
            N = N[(N[:, 0] != N[:, 1]) & (N[:, 1] != N[:, 2]) & (N[:, 0] != N[:, 2])]
            if len(N) == 0:
                continue
            e = max(dist(S, *(P[N[:, i]] for i in range(3))).max(), dist(amostras(P, N), *(P[T[:, i]] for i in range(3))).max())
            # a folha também não pode afinar: a perda de área vale como largura perdida, senão a relva rareia de longe
            e = max(e, 2.0 * abs(area(P, N) - A0) / L)
            if melhor is None or e < melhor[0]:
                melhor = (e, N)
        if melhor is None:
            break
        erro, atual = max(erro, melhor[0]), melhor[1]
        seq.append((erro, atual))
    return [[t for e, t in seq if e <= x][-1] for x in ERROS]


def b64(a, t):
    return base64.b64encode(np.asarray(a, t).tobytes()).decode()


saida = """extends RefCounted
## Gerado por tools/relva_malhas.py: não editar à mão. Os três tufos do kit só com as posições (grass.gdshader não usa
## normal nem UV) e com níveis de detalhe de verdade.

const DADOS := {
"""
for nome in ["Grass_Common_Short", "Grass_Wispy_Short", "Grass_Common_Tall"]:
    P, T = load(nome)
    niveis = [simplifica(P, f) for f in folhas(T)]
    saida += '\t"natureza/%s": {"v": "%s", "i": "%s", "niveis": {\n' % (nome, b64(P, "f4"), b64(T, "i4"))
    print(nome, len(T), end="")
    for k, e in enumerate(ERROS):
        N = np.concatenate([f[k] for f in niveis])
        saida += '\t\t%s: "%s",\n' % (e, b64(N, "i4"))
        print(" ", e, len(N), end="")
    print()
    saida += "\t}},\n"
saida += """}

static var _prontas := {}

## O Godot troca de nível quando "erro / distância" passa de mesh_lod_threshold (2 pontos da tela): com o erro dobrado,
## a folha simplificada nunca se afasta mais de 1 ponto da original.
static func malha(id: String) -> ArrayMesh:
	if not _prontas.has(id):
		var d: Dictionary = DADOS[id]
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = Marshalls.base64_to_raw(d["v"]).to_vector3_array()
		a[Mesh.ARRAY_INDEX] = Marshalls.base64_to_raw(d["i"]).to_int32_array()
		var niveis := {}
		for e in d["niveis"]:
			niveis[float(e) * 2.0] = Marshalls.base64_to_raw(d["niveis"][e]).to_int32_array()
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], niveis)
		_prontas[id] = m
	return _prontas[id]
"""
open(os.path.join(RAIZ, "scripts", "relva_malhas.gd"), "w").write(saida)
