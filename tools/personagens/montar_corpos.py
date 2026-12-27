"""Monta client/assets/characters/heroes a partir dos pacotes CC0 já extraídos em <origem> (de Quaternius,
quaternius_universal_base_characters e quaternius_modular_outfits_fantasy; de KayKit, kaykit_git: ver pecas_kit.py): um GLB por corpo (homem, mulher) com a
cabeça, as mãos, os cabelos e todas as peças das roupas num esqueleto só, e as texturas em até 2048 px. Nas roupas, as
regiões de pano, de forro e de couro são achatadas em cinza (o desenho pintado fica) e marcadas numa máscara
(R pano, G segundo pano, B couro), para o jogo pintar cada classe e cada peça sem perder a textura.
Uso: python3 -I tools/personagens/montar_corpos.py <origem> <destino>
"""
import glob
import os
import sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np
from PIL import Image, ImageFilter
from gltf_util import Gltf, Writer, cut
import pecas_kit

SRC, DST = sys.argv[1], sys.argv[2]
OUT = glob.glob(SRC + '/quaternius_modular_outfits_fantasy/extracted/*/Exports/glTF*/Outfits')[0]
TEX = glob.glob(SRC + '/quaternius_modular_outfits_fantasy/extracted/*/Textures')[0]
BASE = glob.glob(SRC + '/quaternius_universal_base_characters/extracted/*/Base*/God*')[0]
BTEX = glob.glob(SRC + '/quaternius_universal_base_characters/extracted/*/Base*/Textures')[0]
HAIR = glob.glob(SRC + '/quaternius_universal_base_characters/extracted/*/Hair*/Rigged*/glTF*')[0]
KK = pecas_kit.sources(SRC)
HAIRS = ['Hair_Long', 'Hair_Buns', 'Hair_BuzzedFemale', 'Hair_Buzzed', 'Hair_SimpleParted', 'Hair_Beard']


def rests(sex):
    g = Gltf('%s/%s_Ranger.gltf' % (OUT, sex))
    sk = g.j['skins'][0]
    return np.linalg.inv(g.acc(sk['inverseBindMatrices']).reshape(-1, 4, 4).transpose(0, 2, 1).astype('f8'))


def quat(m):
    q = np.array([1 + m[0, 0] - m[1, 1] - m[2, 2], 1 - m[0, 0] + m[1, 1] - m[2, 2], 1 - m[0, 0] - m[1, 1] + m[2, 2], 1 + m[0, 0] + m[1, 1] + m[2, 2]])
    x, y, z, w = np.sqrt(np.maximum(q, 0)) / 2
    return [float(np.copysign(x, m[2, 1] - m[1, 2])), float(np.copysign(y, m[0, 2] - m[2, 0])), float(np.copysign(z, m[1, 0] - m[0, 1])), float(w)]


def body(sex, out):
    ref = Gltf('%s/%s_Ranger.gltf' % (OUT, sex))
    w = Writer()
    sk = ref.j['skins'][0]
    order = sk['joints']
    # os dois corpos com os mesmos eixos de osso (os do homem), cada um com as suas medidas: uma biblioteca de
    # animações serve aos dois. old: repouso do arquivo; new: o que vai para o GLB
    old = rests(sex)
    new = old.copy()
    man = rests('Male')
    for k in range(len(order)):
        r = man[k][:3, :3]
        new[k][:3, :3] = r / np.linalg.norm(r, axis=0)
    parent = {c: i for i in order for c in ref.j['nodes'][i].get('children', [])}
    names = [ref.j['nodes'][i]['name'] for i in order]
    remap = {old: k for k, old in enumerate(order)}
    for k, i in enumerate(order):
        loc = new[k] if i not in parent else np.linalg.inv(new[remap[parent[i]]]) @ new[k]
        n = {'name': names[k], 'rotation': quat(loc[:3, :3]), 'translation': loc[:3, 3].tolist()}
        ch = [remap[c] for c in ref.j['nodes'][i].get('children', []) if c in remap]
        if ch:
            n['children'] = ch
        w.j['nodes'].append(n)
    arm = {'name': 'Armature', 'children': [remap[order[0]]]}
    w.j['nodes'].append(arm)
    w.j['scenes'][0]['nodes'] = [len(w.j['nodes']) - 1]
    parts = {}
    for o in ['Ranger', 'Peasant']:
        parts.update({k.replace(sex + '_', ''): v for k, v in Gltf('%s/%s_%s.gltf' % (OUT, sex, o)).meshes().items()})
    for name, (at, tri, ibm, nm) in Gltf('%s/Superhero_%s_FullBody.gltf' % (BASE, sex)).meshes().items():
        if name in ('Eyes', 'Eyebrows'):
            parts[name] = (at, tri, ibm, nm)
            continue
        J, W = at['JOINTS_0'], at['WEIGHTS_0']
        def share(test):
            s = np.zeros(len(J))
            for k in range(4):
                s += np.where(np.array([test(nm[j]) for j in J[:, k]]), W[:, k], 0)
            return s
        head = share(lambda n: n in ('Head', 'neck_01'))
        hand = share(lambda n: n.startswith(('hand_', 'index_', 'middle_', 'ring_', 'pinky_', 'thumb_')))
        parts['Head'] = (*cut(at, tri, (head[tri] > 0.3).all(1)), ibm, nm)
        parts['Hands'] = (*cut(at, tri, (hand[tri] > 0.5).all(1)), ibm, nm)
    for h in HAIRS:
        for name, v in Gltf('%s/%s.gltf' % (HAIR, h)).meshes().items():
            parts[h] = v
    # peças KayKit ajustadas (chapéu, elmo, capa, veste) e a ombreira espelhada para o outro ombro
    ident = ref.acc(sk['inverseBindMatrices'])
    for name, (at, tri) in pecas_kit.pieces(KK, sex, old, names).items():
        parts[name] = (at, tri, ident, names)
    for k in [k for k in parts if 'Pauldron' in k]:
        at, tri, ibm, nm = parts[k]
        parts['Ranger_Acc_PauldronR'] = (*pecas_kit.mirror(at, tri, names), ibm, nm)
    mats = {}
    for name, (at, tri, ibm, nm) in sorted(parts.items()):
        assert nm == names, name
        mat = name.split('_')[0] if not name.startswith('Hair') else 'Hair'
        if mat not in mats:
            mats[mat] = len(w.j['materials'])
            w.j['materials'].append({'name': mat, 'doubleSided': True})
        ibm = (np.linalg.inv(new) @ old @ ibm.reshape(-1, 4, 4).transpose(0, 2, 1)).transpose(0, 2, 1).reshape(-1, 16)
        ws = at['WEIGHTS_0'] / np.maximum(at['WEIGHTS_0'].sum(1, keepdims=True), 1e-6)
        prim = {'attributes': {
            'POSITION': w.acc(at['POSITION'].astype('<f4'), 'VEC3', 34962, True), 'NORMAL': w.acc(at['NORMAL'].astype('<f4'), 'VEC3', 34962),
            'TEXCOORD_0': w.acc(at['TEXCOORD_0'].astype('<f4'), 'VEC2', 34962), 'JOINTS_0': w.acc(at['JOINTS_0'].astype('u1'), 'VEC4', 34962),
            'WEIGHTS_0': w.acc(ws.astype('<f4'), 'VEC4', 34962)},
            'indices': w.acc(tri.astype('<u2').reshape(-1, 1), 'SCALAR', 34963), 'material': mats[mat]}
        w.j['meshes'].append({'name': 'M_' + name, 'primitives': [prim]})
        w.j['skins'].append({'joints': list(range(len(order))), 'inverseBindMatrices': w.acc(ibm.astype('<f4'), 'MAT4')})
        w.j['nodes'].append({'name': 'M_' + name, 'mesh': len(w.j['meshes']) - 1, 'skin': len(w.j['skins']) - 1})
        arm['children'].append(len(w.j['nodes']) - 1)
    w.save('%s/%s.glb' % (DST, out))
    print(out, {k: len(v[1]) for k, v in parts.items()})


def hsv(a):
    mx, mn = a.max(-1), a.min(-1)
    d = np.maximum(mx - mn, 1e-5)
    r, g, b = a[..., 0], a[..., 1], a[..., 2]
    h = np.where(mx == r, ((g - b) / d) % 6, np.where(mx == g, (b - r) / d + 2, (r - g) / d + 4)) * 60
    return h, np.where(mx > 0, (mx - mn) / np.maximum(mx, 1e-5), 0), mx


def blur(m, r):
    return np.asarray(Image.fromarray((np.clip(m, 0, 1) * 255).astype('u1')).filter(ImageFilter.GaussianBlur(r)), 'f4') / 255


def cloth(name, src, rule):
    a = np.asarray(Image.open(src).convert('RGB').resize((2048, 2048), Image.LANCZOS), 'f4') / 255
    masks = [m.astype('f4') for m in rule(a, *hsv(a))]
    masks = [(blur(m, 2.5) > 0.5).astype('f4') for m in masks]
    lum = a @ np.array([0.299, 0.587, 0.114], 'f4')
    out = a.copy()
    soft = []
    for m in masks:
        # luminância local da região: o desenho pintado (dobras, costuras, luz) fica como razão em torno de 0,6
        big = np.asarray(Image.fromarray((m * 255).astype('u1')).resize((256, 256)).filter(ImageFilter.GaussianBlur(14)).resize((2048, 2048)), 'f4') / 255 + 1e-3
        num = np.asarray(Image.fromarray((m * lum * 255).astype('u1')).resize((256, 256), Image.BOX).filter(ImageFilter.GaussianBlur(14)).resize((2048, 2048), Image.BILINEAR), 'f4') / 255
        mean = (lum * m).sum() / max(m.sum(), 1)
        ref = np.maximum(0.55 * mean + 0.45 * num / big, 0.02)
        ratio = np.clip((lum + 0.01) / (ref + 0.01), 0.25, 1.65)
        out = out * (1 - m[..., None]) + (np.clip(ratio * 0.6, 0, 1) * m)[..., None]
        soft.append(blur(m, 1.0))
        print('  ', name, 'região', round(float(m.mean()), 3), 'lum', round(float(mean), 3))
    Image.fromarray((np.clip(out, 0, 1) * 255).astype('u1')).save('%s/%s_cor.jpg' % (DST, name), quality=90, subsampling=0)
    Image.fromarray((np.stack(soft, -1) * 255).astype('u1')).resize((1024, 1024), Image.LANCZOS).save('%s/%s_regioes.png' % (DST, name), optimize=True)


def ranger(a, h, s, v):
    return [(h > 72) & (h < 108) & (s > 0.35), (h >= 108) & (h < 180) & (s > 0.3), (h < 45) & (s > 0.3)]


def peasant(a, h, s, v):
    blue = (h > 110) & (h < 240) & (s > 0.1) & (v < 0.5)
    cream = (h < 45) & (s < 0.5) & (v > 0.38)
    return [blue, cream, (h < 40) & (s >= 0.5) & (v > 0.12)]


if __name__ == '__main__':
    os.makedirs(DST, exist_ok=True)
    pecas_kit.palette(DST)
    body('Female', 'mulher')
    body('Male', 'homem')
    cloth('ranger', TEX + '/Ranger/T_Ranger_BaseColor.png', ranger)
    cloth('peasant', TEX + '/Peasant/T_Peasant_3_BaseColor.png', peasant)
    for src, dst in [('T_Superhero_Female_Light_BaseColor.png', 'pele_mulher_clara'), ('T_Superhero_Female_Dark_BaseColor.png', 'pele_mulher_escura'),
                     ('T_Superhero_Male_Ligh.png', 'pele_homem_clara'), ('T_Superhero_Male_Dark.png', 'pele_homem_escura'),
                     ('T_Hair_1_BaseColor.png', 'cabelo_1'), ('T_Hair_2_BaseColor.png', 'cabelo_2')]:
        Image.open('%s/%s' % (BTEX, src)).convert('RGB').resize((1024, 1024), Image.LANCZOS).save('%s/%s.jpg' % (DST, dst), quality=92, subsampling=0)
    Image.open(BTEX + '/T_Eye_Brown.png').convert('RGB').save(DST + '/olhos.png')
