#!/usr/bin/env python3
"""Monta os painéis, botões e aros da interface (client/assets/ui/paineis/) juntando peças pintadas por artistas:
pergaminho e botões (MELLE, CC0), moldura de filigrana (StumpyStrust, CC0), esfera (itsmars, CC0) e o enfeite de losangos
(SunGraphica, CC BY 4.0). Aqui só se recorta, clareia, dá o tom de ouro e se junta em imagens de nove partes. Uso:

    python3 -I tools/interface/montar_paineis.py PASTA_DOS_PACOTES PASTA_SUNGRAPHICA_V2 client/assets/ui/paineis
"""
import os
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

SRC, SUN, OUT = sys.argv[1:4]
os.makedirs(OUT, exist_ok=True)
GUI = Image.open(os.path.join(SRC, "fantasy-gui-0/GUI_1.png")).convert("RGBA")
K = GUI.size[0] / 1400.0


def corte(x0, y0, x1, y1):
    return GUI.crop(tuple(int(v * K) for v in (x0, y0, x1, y1)))


def arr(im):
    return np.asarray(im.convert("RGBA")).astype(float) / 255


def img(a):
    return Image.fromarray((np.clip(a, 0, 1) * 255).astype("uint8"), "RGBA")


def hexa(c):
    return np.array([int(c[i:i + 2], 16) for i in (1, 3, 5)], float) / 255


def ouro(im, claro="#fff0bf", meio="#dcae55", escuro="#8a5a24"):
    """Mapa de tom: a luminância da peça original vira ouro."""
    a = arr(im)
    l = (a[..., :3] * [0.3, 0.59, 0.11]).sum(axis=2, keepdims=True)
    l = np.clip(l * 1.05, 0, 1)
    c = np.where(l < 0.5, hexa(escuro) * (1 - l * 2) + hexa(meio) * l * 2, hexa(meio) * (2 - l * 2) + hexa(claro) * (l * 2 - 1))
    a[..., :3] = c
    return img(a)


def papel(w, h, alvo="#f7ecd2", contraste=0.5):
    """Miolo do pergaminho, clareado para creme, com o grão original em volume baixo."""
    p = corte(930, 440, 1320, 720).convert("RGB").resize((w, h), Image.LANCZOS)
    a = np.asarray(p).astype(float) / 255
    med = a.mean(axis=(0, 1))
    return np.clip(hexa(alvo) + (a - med) * contraste, 0, 1)


def arredondado(w, h, caixa, r, s=4):
    m = Image.new("L", (w * s, h * s))
    ImageDraw.Draw(m).rounded_rectangle([v * s for v in caixa], r * s, fill=255)
    return m.resize((w, h), Image.LANCZOS)


def sombra(w, h, caixa, r, blur, forca, dy=3):
    m = arredondado(w, h, (caixa[0], caixa[1] + dy, caixa[2], caixa[3] + dy), r).filter(ImageFilter.GaussianBlur(blur))
    o = Image.new("RGBA", (w, h), (74, 52, 92, 0))
    o.putalpha(m.point(lambda v: int(v * forca)))
    return o


def fio(w, h, caixa, r, larg, cor):
    a = arredondado(w, h, caixa, r)
    b = arredondado(w, h, (caixa[0] + larg, caixa[1] + larg, caixa[2] - larg, caixa[3] - larg), max(1, r - larg))
    m = np.clip(np.asarray(a).astype(float) - np.asarray(b).astype(float), 0, 255).astype("uint8")
    c = Image.new("RGBA", (w, h), tuple(int(v * 255) for v in hexa(cor)) + (0,))
    c.putalpha(Image.fromarray(m))
    return c


def filigrana():
    """Só a moldura da caixa: os quatro cantos e os filetes; o miolo escuro sai."""
    im = Image.open(os.path.join(SRC, "fantasy-ui-box/x/boxNormal.png")).convert("RGBA")
    a = arr(im)
    mx, mn = a[..., :3].max(axis=2), a[..., :3].min(axis=2)
    prata = np.clip((mn - 0.30) / 0.22, 0, 1) * np.clip(1 - (mx - mn) * 6, 0, 1)
    n = a.shape[0]
    y, x = np.mgrid[0:n, 0:n]
    d = np.minimum(np.minimum(x, n - 1 - x), np.minimum(y, n - 1 - y))
    prata[d > 34] = 0
    a[..., 3] *= prata
    return img(a)


def salvar(im, nome):
    im.save(os.path.join(OUT, nome + ".webp"), "WEBP", lossless=True, exact=False)


def painel(nome, alvo, contraste, com_filigrana, alfa=1.0):
    n = 192
    c = (14, 12, n - 15, n - 17)
    o = sombra(n, n, c, 14, 6, 0.55)
    p = papel(n, n, alvo, contraste)
    y, x = np.mgrid[0:n, 0:n]
    d = np.minimum(np.minimum(x - c[0], c[2] - x), np.minimum(y - c[1], c[3] - y))
    borda = np.clip(1 - d / 26.0, 0, 1)[..., None] ** 1.6   # borda do papel levemente dourada
    p = p * (1 - borda * 0.16) + hexa("#e6c98e") * borda * 0.16
    a = np.dstack([p, np.asarray(arredondado(n, n, c, 14)).astype(float) / 255 * alfa])
    o.alpha_composite(img(a))
    o.alpha_composite(fio(n, n, c, 14, 2.4, "#c99a45"))
    o.alpha_composite(fio(n, n, (c[0] + 0.8, c[1] + 0.8, c[2] - 0.8, c[3] - 0.8), 13, 0.8, "#f6dd9c"))
    if com_filigrana:
        f = ouro(filigrana(), escuro="#9a6a2c")
        cx = 38
        w = f.size[0]
        # cada canto por cima do canto do papel (a filigrana sai um pouco para fora, como no original)
        for (sx, sy, dx, dy) in ((0, 0, c[0] - 9, c[1] - 9), (w - cx, 0, c[2] + 9 - cx, c[1] - 9), (0, w - cx, c[0] - 9, c[3] + 9 - cx), (w - cx, w - cx, c[2] + 9 - cx, c[3] + 9 - cx)):
            o.alpha_composite(f.crop((sx, sy, sx + cx, sy + cx)), (int(dx), int(dy)))
    salvar(o, nome)


painel("painel", "#f8eed7", 0.55, True)
painel("painel_leve", "#f8efda", 0.4, False, 0.93)


def botao(nome, y0, x0, tom, claro):
    """Botão de gema (MELLE) sem as pontas de metal: miolo da pintura, cantos redondos e fio de ouro."""
    w, h = 160, 56
    c = (6, 4, w - 7, h - 9)
    o = sombra(w, h, c, 11, 3, 0.45, 2)
    if tom is None:
        a = papel(w, h, claro, 0.35)
        g = np.linspace(0, 1, h)[:, None, None]
        a = np.clip(a * (1.03 - 0.10 * g), 0, 1)
    else:
        src = corte(x0 + 34, y0 + 10, x0 + 290, y0 + 82).convert("RGB").resize((w, h), Image.LANCZOS)
        a = np.asarray(src).astype(float) / 255
        l = a.mean(axis=2, keepdims=True)
        l = (l - l.min()) / (l.max() - l.min() + 1e-6)
        a = hexa(tom) * (1 - l) + hexa(claro) * l
    im = np.dstack([a, np.asarray(arredondado(w, h, c, 11)).astype(float) / 255])
    o.alpha_composite(img(im))
    o.alpha_composite(fio(w, h, c, 11, 2.0, "#b98434"))
    o.alpha_composite(fio(w, h, (c[0] + 2, c[1] + 2, c[2] - 2, c[3] - 2), 9, 0.9, "#ffeebb"))
    salvar(o, nome)


botao("botao", 0, 0, None, "#f4e4bf")
botao("botao_foco", 0, 0, None, "#fff4d6")
botao("botao_aperta", 0, 0, None, "#e3cb98")
botao("botao_ouro", 407, 22, "#d99a35", "#ffe08a")
botao("botao_ouro_foco", 407, 366, "#ecb04a", "#fff0b0")
botao("botao_verde", 16, 22, "#3f9c86", "#a8ecd0")
botao("botao_verde_foco", 16, 366, "#55b79c", "#ccfbe6")

# esfera: aro (ouro), brilho e sombra de vidro, líquido (cinza, tingido no jogo)
OB = os.path.join(SRC, "health-orb-11/x/itsmars_orb_%s.png")
aro = Image.open(OB % "border").convert("RGBA")
a = arr(aro)
l = a[..., :3].mean(axis=2, keepdims=True)
a[..., :3] = np.repeat(np.clip(0.30 + l * 1.5, 0, 1), 3, axis=2)
salvar(ouro(img(a)), "aro")
for k in ("highlight", "shadow", "fill"):
    salvar(Image.open(OB % k).convert("RGBA"), "esfera_" + k)
Image.open(os.path.join(SRC, "health-orb-11/x/itsmars_scroll_fill.png")).convert("L").convert("RGB").save(os.path.join(OUT, "esfera_fumaca.webp"), "WEBP", quality=80)

# enfeite de losangos (SunGraphica): a crista do alto do menu
sg = Image.open(os.path.join(SUN, "Game Menu/1x/Asset 9 - 1080p.png")).convert("RGBA")
bb = sg.getbbox()
top = sg.crop((bb[0], bb[1], bb[2], bb[1] + 74))
a = arr(top)
m = np.clip((a[..., 0] - a[..., 2] - 0.18) / 0.2, 0, 1) * np.clip((a[..., 0] - 0.25) / 0.2, 0, 1)
a[..., 3] *= m
top = ouro(img(np.clip(a * [1.25, 1.25, 1.25, 1], 0, 1)), escuro="#8f5f26")
bb = top.getchannel("A").point(lambda v: 255 if v > 30 else 0).getbbox()
salvar(top.crop(bb), "enfeite")

# só a crista (alto da barra de habilidades) e a crista com um pouco da linha, sumindo nas pontas (títulos)
enf = Image.open(os.path.join(OUT, "enfeite.webp")).convert("RGBA")
w, h = enf.size
salvar(enf.crop((int(w * 0.36), 0, int(w * 0.64), h)), "enfeite_centro")
a = arr(enf.crop((int(w * 0.1), 0, int(w * 0.9), h)))
x = np.linspace(-1, 1, a.shape[1])[None, :]
a[..., 3] *= np.clip((1 - np.abs(x)) / 0.35, 0, 1)
salvar(img(a), "enfeite_linha")

# berço dos orbes: o trançado de pedra da mesma esfera (itsmars, CC0) em ouro, com contorno marrom e sombra violeta
b = Image.open(os.path.join(SRC, "health-orb-11/x/itsmars_orb_back1.png")).convert("RGBA")
a = arr(b)
l = (a[..., :3] * [0.3, 0.59, 0.11]).sum(axis=2)
lo, hi = np.percentile(l[a[..., 3] > 0.5], [3, 97])
a[..., :3] = np.clip((l - lo) / (hi - lo), 0, 1)[..., None] ** 0.8
b = ouro(img(a), claro="#fff3c4", meio="#d9a548", escuro="#6b3f22")
tela = Image.new("RGBA", (b.width + 16, b.height + 16), (0, 0, 0, 0))
m = Image.new("L", tela.size)
m.paste(b.getchannel("A"), (8, 8))
for cor, raio, forca in (((58, 38, 84), 9, 0.55), ((70, 42, 26), 5, 1.0)):
    borda = m.filter(ImageFilter.MaxFilter(raio))
    if raio == 9:
        borda = borda.filter(ImageFilter.GaussianBlur(3))
    f = Image.new("RGBA", tela.size, cor + (0,))
    f.putalpha(borda.point(lambda v: int(v * forca)))
    tela = Image.alpha_composite(tela, f)
tela.alpha_composite(b, (8, 8))
tela.save(os.path.join(OUT, "berco.webp"), quality=92)
