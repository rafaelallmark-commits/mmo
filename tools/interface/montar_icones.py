#!/usr/bin/env python3
"""Monta os ícones de item e de habilidade em client/assets/ui/ a partir de pacotes de ícones PINTADOS por
artistas (lista e licenças em client/assets/ui/LICENCA.txt). O script não desenha nada: recorta, gira, reduz,
dá o tom do material (faixa de nível) e emoldura. Uso:

    python3 -I tools/interface/montar_icones.py PASTA_DOS_PACOTES client/assets/ui

PASTA_DOS_PACOTES tem uma pasta por pacote, com o nome do endereço dele no OpenGameArt, extraída em x/.
"""
import glob
import json
import os
import sys

from PIL import Image, ImageChops, ImageDraw, ImageFilter
import numpy as np

SRC, OUT = sys.argv[1], sys.argv[2]
ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
PX = 112

RAV = "fantasy-icon-pack-by-ravenmore-0/x/128/%s.png"
RUP = "golden-items-rip-upgrade-pack/x/RIP2014Upg/512/%s.png"
LUD = "handpainted-rpg-icons/x/256x256/%s.png"
KNI = "game-icons-knight-armor/x/PNG/%s.png"
MAG = "game-icons-of-fantasy-mage-outfit/x/PNG/%s.png"
THI = "game-icons-fantasy-things/x/Game Icons Fantasy things/PNG/%s.png"
STV = "staves-2d-weapon/x/PNG/Staves_%s.png"
ARD = "drawn-rpg-inventory-icons-ardentryst/x/Ardentryst-InvItems_v2/Ardentryst-%s.png"
YIN = "basic-rpg-item-icons-remix/x/**/64x64/%s.png"
HOR = "random-rpg-icons-part-1/x/**/%s.png"
FLA = "armor"          # folha de peças por espaço (320 x 320, 5 x 5)
PER = "fantasy-parchment-set/%s.png"
MOD = "some-modified-assets-from-fantasy-icon-pack-by-ravenmore/%s.png"

G1, G2 = "weapon-icons-32x32px-painterly/**/icon_claw1.png", "weapon-icons-32x32px-painterly/**/icon_claw2.png"

# tom do material de cada faixa de nível: (cor, força). A cor multiplica a luminância da pintura.
TONS = {
    1: None,
    5: ("#c98a4b", 0.42),   # bronze
    9: ("#8fb0c9", 0.42),   # ferro frio
    13: ("#d9e2e6", 0.45),  # aço da Vigília
    17: ("#d1553f", 0.50),  # liga rubra
    20: ("#f2c14e", 0.55),  # Meridiano (único)
    21: ("#6f78b8", 0.48),  # aço fundo
    25: ("#5fb3a1", 0.45),  # Fundadores
}
TIERS = [1, 5, 9, 13, 17, 20, 21, 25]


def f(cell, rot=0, flip=False):
    return (cell, rot, flip)


# família -> pinturas pelas oito faixas (uma só vale para todas; a última se repete)
FAM = {
    "axe_1h": [RAV % "axe", LUD % 20, RAV % "axe2", LUD % 20, RAV % "axe2", RUP % "upg_axe", RAV % "axe", RUP % "upg_axe"],
    "axe_2h": [RAV % "axeDouble", RAV % "axeDouble2", ARD % "BronzeBattleAxe2", RAV % "axeDouble2", RAV % "axeDouble", RUP % "upg_axeDouble", RAV % "axeDouble2", RUP % "upg_axeDouble"],
    "claw": [G1, G2, G1, G2, G1, G2, G1, G2],
    "hammer_1h": [f(THI % 10, 0, False), RAV % "hammer", RAV % "hammer", RAV % "hammer", RAV % "hammer", RUP % "upg_hammer", RAV % "hammer", RUP % "upg_hammer"],
    "spear_2h": [HOR % 19, HOR % 19, HOR % 22, HOR % 22, HOR % 19, HOR % 22, HOR % 19, HOR % 22],
    "bow": [LUD % 4, RAV % "bow", LUD % 4, RAV % "bow", RAV % "bow", RUP % "upg_bow", LUD % 4, RUP % "upg_bow"],
    "sword_1h": [RAV % "sword", LUD % 15, RAV % "sword", LUD % 15, RAV % "sword", RUP % "upg_sword", LUD % 15, RUP % "upg_sword"],
    "sword_2h": [ARD % "Broadsword", ARD % "Broadsword", LUD % 1, ARD % "Broadsword", LUD % 1, LUD % 17, LUD % 16, LUD % 16],
    "javelin": [f(MOD % "bow_arrow_only", 0, False)],
    "wand": [f(STV % "1/1", 45), f(STV % "2/2", 45), f(STV % "4/1", 45), f(STV % "2/3", 45), RAV % "wand", RUP % "upg_wand", f(STV % "2/5", 45), f(STV % "8/5", 45)],
    "scepter": [f(STV % "3/1", 45), f(STV % "3/2", 45), f(STV % "7/2", 45), f(STV % "4/3", 45), f(STV % "3/3", 45), f(STV % "3/4", 45), f(STV % "5/5", 45), f(STV % "7/5", 45)],
    "staff_2h": [ARD % "StaffB", MAG % 2, MAG % 8, ARD % "StaffC", MAG % 2, MAG % 2, MAG % 6, MAG % 4],
    "heavy_armor": [KNI % 3, LUD % 24, KNI % 3, LUD % 23, KNI % 3, KNI % 4, LUD % 23, KNI % 4],
    "heavy_helm": [KNI % 1, RAV % "helmet", KNI % 1, RAV % "helmet", RAV % "helmet", KNI % 2, KNI % 1, RUP % "upg_helmet"],
    "heavy_gloves": [LUD % 25, LUD % 26, KNI % 7, LUD % 25, LUD % 25, KNI % 8, LUD % 25, KNI % 8],
    "heavy_boots": [LUD % 27, LUD % 28, KNI % 9, LUD % 27, LUD % 27, KNI % 10, LUD % 27, KNI % 10],
    "light_armor": [(FLA, 2, 1), (FLA, 2, 2), (FLA, 2, 2), (FLA, 2, 3), (FLA, 2, 2), (FLA, 2, 2), (FLA, 2, 1), (FLA, 2, 2)],
    "light_hood": [(FLA, 1, 1), (FLA, 1, 2), (FLA, 1, 2), (FLA, 1, 3), (FLA, 1, 2), (FLA, 1, 1), (FLA, 1, 1), (FLA, 1, 2)],
    "light_gloves": [(FLA, 3, 2), (FLA, 3, 0), (FLA, 3, 2), (FLA, 3, 3), (FLA, 3, 2)],
    "light_boots": [(FLA, 5, 1), (FLA, 5, 2), (FLA, 5, 2), (FLA, 5, 3), (FLA, 5, 1)],
    "robe": [MAG % 7, MAG % 1, MAG % 3, MAG % 3, MAG % 1, MAG % 1, MAG % 7, MAG % 3],
    "robe_circlet": ["cc0-headgear-icons/x/*lordneo*/64x64/crown.png"],
    "robe_gloves": [(FLA, 3, 1), (FLA, 3, 1)],
    "robe_sandals": [(FLA, 5, 0), (FLA, 5, 0)],
    "shield": [RAV % "shield", LUD % 30, LUD % 29, LUD % 31, RAV % "shield", RUP % "upg_shield", LUD % 29, RUP % "upg_shield"],
    "light_shield": ["cc0-shield", LUD % 32],
    "focus": [YIN % "gem_yellow", ARD % "Shell", YIN % "ornament_green", LUD % 11, RAV % "gemRed", YIN % "ornament_violet", LUD % 11, LUD % 12],
    "quiver": [LUD % 5, LUD % 5, LUD % 5, LUD % 6, LUD % 7, LUD % 7, LUD % 5, LUD % 6],
    "ring": [ARD % "ring1", ARD % "ring6", ARD % "ring5", LUD % 18, ARD % "ring2", LUD % 19, ARD % "ring4", ARD % "ring3"],
    "amulet": [ARD % "pendant5", ARD % "pendant", YIN % "necklace_green", ARD % "pendant3", ARD % "pendant2", YIN % "ornament_violet", YIN % "necklace_violet", YIN % "ornament_green"],
}
# famílias em que a própria pintura já traz a cor do material: tom só leve
LEVE = {"ring": 0.0, "amulet": 0.0, "focus": 0.15, "wand": 0.0, "scepter": 0.0, "staff_2h": 0.3, "robe": 0.6, "quiver": 0.3}

ITENS = {
    "ring_furrow": ARD % "ring2",
    "amulet_second_toll": ARD % "pendant",
    "axe_1h_t5_u": LUD % 20,
    "potion_hp_s": RAV % "potionRed", "potion_hp_m": LUD % 37,
    "potion_mp_s": RAV % "potionBlue", "potion_mp_m": LUD % 33,
    "mat_scrap": RAV % "tools", "mat_ember": RAV % "gemRed",
    "mat_refine": ARD % "silverpouch", "mat_refine_sup": LUD % 14, "protect_seal": PER % "parchment_2",
    "qi_warm_shell": ARD % "Shell", "qi_scorched_hide": HOR % 115, "qi_steam_gland": LUD % 35,
    "qi_eel_wire": ARD % "Tongue", "qi_heron_beak": "weapon-icons-32x32px-painterly/**/icon_dagger3.png", "qi_old_fuse": LUD % 13,
    "qi_trapped_echo": LUD % 11, "qi_conduit_silk": LUD % 10, "qi_slag_core": HOR % 63,
    "map_estrada_velha": RAV % "map",
}

SEM_FUNDO = ("random-rpg-icons",)   # pintados sobre preto: o fundo vira transparência

_folha = None


def abrir(ref):
    rot, flip = 0, False
    if isinstance(ref, tuple) and ref[0] == FLA:
        global _folha
        if _folha is None:
            _folha = Image.open(os.path.join(SRC, "armor-icons-by-equipment-slot-with-transparency/armor_0.png")).convert("RGBA")
        c, r = ref[1] - 1, ref[2]
        return _folha.crop((c * 64, r * 64, c * 64 + 64, r * 64 + 64))
    if isinstance(ref, tuple):
        ref, rot, flip = ref
    if ref == "cc0-shield":
        ref = RAV % "shieldSmall"
    hits = sorted(glob.glob(os.path.join(SRC, ref), recursive=True), key=lambda p: -Image.open(p).size[0])
    if not hits:
        raise SystemExit("falta a pintura: " + ref)
    hit = [h for h in hits if "ransparent" in h] or hits
    im = Image.open(hit[0]).convert("RGBA")
    if any(s in ref for s in SEM_FUNDO):
        im = tirar_preto(im)
    if "icon_claw" in ref:   # pintura cortada na borda do quadro: a borda se desfaz em vez de acabar reta
        a = np.asarray(im).astype(float)
        n = a.shape[0]
        y, x = np.mgrid[0:n, 0:n]
        a[..., 3] *= np.clip(np.minimum(np.minimum(x, n - 1 - x), np.minimum(y, n - 1 - y)) / 5.0, 0.0, 1.0)
        im = Image.fromarray(a.astype("uint8"), "RGBA")
    if rot:
        im = im.rotate(rot, expand=True, resample=Image.BICUBIC)
    return im


def tirar_preto(im):
    a = np.asarray(im).astype(float)
    m = a[..., :3].max(axis=2)
    k = np.clip((m - 10) / 40.0, 0, 1)
    # o miolo escuro da pintura não fura: preenche o que está cercado
    solid = Image.fromarray((k * 255).astype("uint8")).filter(ImageFilter.MaxFilter(5)).filter(ImageFilter.MinFilter(5))
    a[..., 3] = np.asarray(solid)
    return Image.fromarray(a.astype("uint8"), "RGBA")


def tom(im, t, forca_mul=1.0):
    if t is None or forca_mul <= 0:
        return im
    cor = np.array([int(t[0][i:i + 2], 16) for i in (1, 3, 5)], float) / 255
    k = min(1.0, t[1] * forca_mul)
    a = np.asarray(im).astype(float) / 255
    lum = (a[..., :3] * [0.3, 0.55, 0.15]).sum(axis=2, keepdims=True)
    lum = np.clip(lum * 1.25 + 0.04, 0, 1)
    alvo = np.where(lum < 0.5, 2 * lum * cor, 1 - 2 * (1 - lum) * (1 - cor))
    a[..., :3] = a[..., :3] * (1 - k) + np.clip(alvo, 0, 1) * k
    return Image.fromarray((np.clip(a, 0, 1) * 255).astype("uint8"), "RGBA")


def encaixar(im, px=PX, folga=6, brilho=None):
    bb = im.getchannel("A").point(lambda v: 255 if v > 20 else 0).getbbox()
    im = im.crop(bb)
    m = px - folga * 2
    k = m / max(im.size)
    im = im.resize((max(1, round(im.size[0] * k)), max(1, round(im.size[1] * k))), Image.LANCZOS)
    if k > 1.3:
        im = im.filter(ImageFilter.UnsharpMask(1.6, 90, 2))
    o = Image.new("RGBA", (px, px))
    pos = ((px - im.size[0]) // 2, (px - im.size[1]) // 2)
    s = Image.new("RGBA", (px, px))
    s.paste((70, 46, 60, 255), (pos[0] + 2, pos[1] + 3), im.getchannel("A"))
    s = s.filter(ImageFilter.GaussianBlur(3))
    s.putalpha(s.getchannel("A").point(lambda v: int(v * 0.55)))
    if brilho:
        g = Image.new("RGBA", (px, px))
        g.paste(brilho + (255,), pos, im.getchannel("A"))
        g = g.filter(ImageFilter.GaussianBlur(5))
        g.putalpha(g.getchannel("A").point(lambda v: min(255, int(v * 0.9))))
        o.alpha_composite(g)
    o.alpha_composite(s)
    o.alpha_composite(im, pos)
    return o


def salvar(im, rel):
    p = os.path.join(OUT, rel)
    os.makedirs(os.path.dirname(p), exist_ok=True)
    im.save(p, "WEBP", quality=88, method=6, exact=False)


def itens():
    defs = json.load(open(os.path.join(ROOT, "data/items.json"), encoding="utf-8"))["items"]
    for iid, d in defs.items():
        fam = d.get("family", "")
        if iid in ITENS:
            t = TONS[5] if iid == "axe_1h_t5_u" else (("#e08a4a", 0.8) if iid == "qi_warm_shell" else None)
            im = encaixar(tom(abrir(ITENS[iid]), t))
        else:
            lvl = int(iid.rsplit("_t", 1)[1])
            i = TIERS.index(lvl)
            lst = FAM[fam]
            ref = lst[min(i, len(lst) - 1)]
            im = encaixar(tom(abrir(ref), TONS[lvl], LEVE.get(fam, 1.0)), brilho=(255, 214, 110) if lvl == 20 else None)
        salvar(im, "itens/%s.webp" % iid)


CLASSE = {"breaker": "#b5563c", "bastion": "#3f8f8a", "pikeman": "#4a76b0", "warden": "#5f9a48", "dawnshield": "#d19a35",
          "windwalker": "#4aa3b5", "veilsinger": "#8465c4", "emberweaver": "#d0672f"}
HAB = {
    "deep_cut": "slice-orange-2", "momentum": "haste-fire-2", "rupture": "wind-red-2", "gravel_carapace": "rock-orange-2",
    "seismic_rift": "lighting-fire-2", "bottomless_cut": "enchant-red-3",
    "dynamic_plate": "protect-jade-2", "pull_pulse": "air-burst-jade-2", "field_reinforcement": "shielding-eerie-2",
    "locked_gear": "runes-blue-2", "living_bastille": "protect-blue-3", "bronze_toll": "air-burst-air-2",
    "long_thrust": "beam-blue-2", "split_line": "needles-blue-2", "moat_charge": "haste-sky-2", "firm_haft": "enchant-sky-2",
    "pike_wall": "ice-blue-2", "moat_wheel": "wind-blue-2",
    "trail_mark": "wild-acid-2", "passage_arrow": "needles-acid-2", "thorn_rain": "vines-acid-2", "recoil_step": "leaf-jade-2",
    "spinal_shot": "beam-acid-2", "bell_arrow": "fire-arrows-jade-2",
    "solar_cut": "enchant-orange-2", "dawn_guard": "light-air-fire-2", "oath": "protect-royal-2", "noon_blade": "beam-royal-2",
    "daybreak": "light-royal-3", "dawn_sentence": "explosion-orange-2",
    "return_throw": "fire-arrows-sky-2", "side_step": "wind-sky-2", "tailwind": "wind-grasp-sky-2", "cutting_gust": "slice-sky-2",
    "eye_of_storm": "air-burst-sky-2", "ash_whirl": "fog-air-2",
    "sustain_chant": "heal-jade-2", "shared_light": "heal-royal-2", "veil_seal": "protect-magenta-2", "clear_note": "light-magenta-2",
    "renewal_choir": "heal-sky-2", "vigil_chant": "evil-eye-eerie-2",
    "glass_spark": "fireball-red-2", "ember_ground": "fog-orange-2", "soot_circle": "runes-orange-2", "heat_veil": "shielding-fire-2",
    "furnace_heart": "explosion-red-2", "incandescent_thread": "lightning-orange-2",
}


def hexa(c):
    return tuple(int(c[i:i + 2], 16) for i in (1, 3, 5))


def moldurar(im, px=128):
    """Cantos redondos e fio de ouro (o desenho de dentro é a pintura)."""
    s = 4
    n = px * s
    mask = Image.new("L", (n, n))
    ImageDraw.Draw(mask).rounded_rectangle((2 * s, 2 * s, n - 1 - 2 * s, n - 1 - 2 * s), 20 * s, fill=255)
    ring = Image.new("L", (n, n))
    d = ImageDraw.Draw(ring)
    d.rounded_rectangle((2 * s, 2 * s, n - 1 - 2 * s, n - 1 - 2 * s), 20 * s, fill=255)
    d.rounded_rectangle((7 * s, 7 * s, n - 1 - 7 * s, n - 1 - 7 * s), 16 * s, fill=0)
    mask, ring = mask.resize((px, px), Image.LANCZOS), ring.resize((px, px), Image.LANCZOS)
    g = np.linspace(0, 1, px)[:, None, None]
    ouro = np.array(hexa("#fbe6a8"), float) * (1 - g) + np.array(hexa("#b9812f"), float) * g
    ouro = Image.fromarray(np.broadcast_to(ouro, (px, px, 3)).astype("uint8"))
    o = im.convert("RGB").resize((px, px), Image.LANCZOS)
    o.paste(ouro, (0, 0), ring)
    o = o.convert("RGBA")
    o.putalpha(mask)
    return o


def habilidades():
    defs = json.load(open(os.path.join(ROOT, "data/skills.json"), encoding="utf-8"))["skills"]
    for sid, d in defs.items():
        hits = glob.glob(os.path.join(SRC, "painterly-spell-icons-part-*/x/**/%s.png" % HAB[sid]), recursive=True)
        hits = [h for h in hits if "__MACOSX" not in h]
        if not hits:
            raise SystemExit("falta a pintura: " + HAB[sid])
        im = Image.open(hits[0]).convert("RGB").resize((128, 128), Image.LANCZOS)
        # as pinturas têm fundo preto: por baixo (tela) entra a cor clara da classe, para casar com a interface
        c = np.array(hexa(CLASSE[d["classId"]]), float)
        y, x = np.mgrid[0:128, 0:128]
        r = np.clip(np.hypot(x - 64, y - 52) / 92, 0, 1)[..., None]
        base = c * (0.80 - 0.42 * r)
        a = np.asarray(im).astype(float) * 1.05
        out = 255 - (255 - np.clip(a, 0, 255)) * (255 - base) / 255
        salvar(moldurar(Image.fromarray(np.clip(out, 0, 255).astype("uint8"))), "habilidades/%s.webp" % sid)


SELOS = {"shop": LUD % 14, "smith": THI % 9, "master": LUD % 8, "storage": YIN % "case_metal_01", "armorer": RUP % "upg_sword",
         "bag": LUD % 14, "coin": RAV % "coin", "scroll": RAV % "scroll", "map": RAV % "map", "tome": RAV % "tome", "heart": RAV % "heart",
         "letter": RAV % "envelope", "tools": RAV % "tools", "trophy": THI % 4, "shield": RUP % "upg_shield"}
ESPACOS = {"weapon": RAV % "sword", "offhand": RAV % "shield", "head": RAV % "helmet", "body": KNI % 3, "hands": LUD % 25, "feet": LUD % 27,
           "ring": LUD % 18, "amulet": ARD % "pendant5", "potion": LUD % 33, "map": RAV % "map", "quest": RAV % "scroll", "material": ARD % "silverpouch"}


def avulsos():
    for k, ref in SELOS.items():
        salvar(encaixar(abrir(ref), 96, 5), "selos/%s.webp" % k)
    for k, ref in ESPACOS.items():
        # vaga do boneco: a mesma pintura, só a silhueta sépia
        a = encaixar(abrir(ref), 96, 8)
        g = np.asarray(a).astype(float)
        lum = g[..., :3].mean(axis=2, keepdims=True) / 255
        g[..., :3] = np.array(hexa("#8a6a48")) * (0.55 + 0.75 * lum)
        g[..., 3] *= 0.42
        salvar(Image.fromarray(np.clip(g, 0, 255).astype("uint8"), "RGBA"), "espacos/%s.webp" % k)


itens()
habilidades()
avulsos()
