#!/usr/bin/env python3
"""Monta client/assets/audio a partir de gravações e músicas de autor, já baixadas em pastas locais.
Só corta silêncio, junta tomadas, iguala o volume e converte para ogg: nada é sintetizado.
Fontes e licenças: client/assets/audio/LICENCA.txt.
Uso: python3 -I tools/audio/montar_sons.py PASTA_DAS_FONTES client/assets/audio [musica|ambiente|sfx]"""
import glob, os, re, subprocess, sys
import numpy as np

SR = 44100
SRC, OUT = sys.argv[1], sys.argv[2]
ONLY = sys.argv[3] if len(sys.argv) > 3 else ""
K, KI, KR = "sfx_kenney_impact-sounds", "sfx_kenney_interface-sounds", "sfx_kenney_rpg-audio"
INDEX = {}
for root in ("efeitos_ui_som", "interface_audio"):
    for d, _, fs in os.walk(os.path.join(SRC, root)):
        if "MACOSX" in d:
            continue
        for f in fs:
            if f.lower().endswith((".ogg", ".wav", ".mp3", ".aif")) and not f.startswith("._"):
                INDEX.setdefault(os.path.join(d, f), None)


def find(key):
    """'pasta|arquivo': o único arquivo com esse nome cuja pasta contém o pedaço dado."""
    folder, name = key.split("|")
    hits = sorted(p for p in INDEX if os.path.basename(p) == name and folder in os.path.dirname(p))
    if not hits:
        raise SystemExit("fonte ausente: " + key)
    return hits[0]


def read(path, ch=1):
    raw = subprocess.run(["ffmpeg", "-v", "error", "-i", path, "-ac", str(ch), "-ar", str(SR), "-f", "f32le", "-"],
                         capture_output=True, stdin=subprocess.DEVNULL, check=True).stdout
    return np.frombuffer(raw, dtype=np.float32).reshape(-1, ch).astype(np.float64)


def write(path, x, q):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-f", "f32le", "-ar", str(SR), "-ac", str(x.shape[1]), "-i", "-",
                    "-map_metadata", "-1", "-c:a", "libvorbis", "-q:a", str(q), path], input=x.astype(np.float32).tobytes(), check=True)


def trim(x, db=-42.0):
    a = np.abs(x).max(axis=1)
    on = np.nonzero(a > a.max() * 10 ** (db / 20))[0]
    return x[max(0, on[0] - 60):on[-1] + 1]


def fade(x, fin, fout):
    x = x.copy()
    a, b = min(len(x), int(fin * SR)), min(len(x), int(fout * SR))
    if a:
        x[:a] *= np.linspace(0, 1, a)[:, None]
    if b:
        x[-b:] *= (np.linspace(1, 0, b) ** 1.5)[:, None]
    return x


def speed(x, k):
    """Toca mais rápido e agudo (k > 1) ou mais lento e grave, como uma fita."""
    n = int(len(x) / k)
    at = np.arange(n) * k
    return np.stack([np.interp(at, np.arange(len(x)), x[:, c]) for c in range(x.shape[1])], axis=1)


def level(x, target=-15.0):
    """Mesmo volume percebido: o trecho de 80 ms mais forte (graves pesam menos) vai a `target` dB, pico até -1 dB."""
    lo = np.empty_like(x)
    a = np.exp(-2 * np.pi * 180 / SR)
    k = a ** np.arange(int(SR * 0.03))
    for c in range(x.shape[1]):
        lo[:, c] = np.convolve(x[:, c], k * (1 - a))[:len(x)]
    p = ((x - 0.75 * lo) ** 2).mean(axis=1)
    w = int(SR * 0.08)
    e = np.convolve(np.pad(p, (0, w)), np.ones(w) / w).max()
    y = x * 10 ** (target / 20) / np.sqrt(e + 1e-12)
    pk = np.abs(y).max()
    lim = 10 ** (-1 / 20)
    if pk > lim:                      # limitador suave: segura só os picos
        y = np.where(np.abs(y) > 0.6, np.sign(y) * (0.6 + (lim - 0.6) * np.tanh((np.abs(y) - 0.6) / (lim - 0.6))), y)
    return y


def take(layers, cap=None):
    """Uma tomada: 'fonte' ou lista de [fonte, atraso s, ganho dB, velocidade]."""
    if isinstance(layers, str):
        layers = [[layers, 0.0, 0.0, 1.0]]
    parts = []
    for key, at, db, k in layers:
        x = level(trim(read(find(key))))
        if k != 1.0:
            x = speed(x, k)
        parts.append((int(at * SR), x * 10 ** (db / 20)))
    y = np.zeros((max(a + len(x) for a, x in parts), 1))
    for a, x in parts:
        y[a:a + len(x)] += x
    if cap and len(y) > cap * SR:
        y = fade(y[:int(cap * SR)], 0, cap * 0.45)
    return fade(level(y), 0.001, 0.02)


def many(folder, names):
    return [folder + "|" + n for n in names]


R, S8 = "rpg-sound-pack", "80-cc0-rpg-sfx"
FL = "fantasy-sound-effects-library"
MV = "Monster-Sounds-Volume-2"
# nome: (tomadas, duração máxima em s)
SFX = {
    "footstep_dirt": (many(FL, ["Footstep_Dirt_0%d.wav" % i for i in (0, 1, 2, 4, 6, 8)]), 0.5),
    "footstep_grass": (many("footsteps/grass", ["%d.ogg" % i for i in range(6)]), 0.5),
    "footstep_mud": (many(FL, ["Footstep_Water_0%d.wav" % i for i in (0, 1, 3, 5, 6)]), 0.6),
    "footstep_stone": (many(K, ["footstep_concrete_00%d.ogg" % i for i in range(5)]), 0.4),
    "footstep_metal": (many("footsteps/metal", ["%d.ogg" % i for i in range(5)]), 0.6),
    "swing_light": (["battle|swing.wav", "battle|swing2.wav", "battle|swing3.wav", "swishes|swish-10.wav", "swishes|swish-12.wav"], None),
    "swing_heavy": (["battle_sound_effects|swish_2.wav", "battle_sound_effects|swish_3.wav", "battle_sound_effects|swish_4.wav", "swishes|swish-7.wav", "swishes|swish-9.wav"], None),
    "hit_blade": ([[["%s|blade_0%d.ogg" % (S8, i), 0, 0, 1], ["%s|impactPunch_medium_00%d.ogg" % (K, i), 0.02, -3, 1]] for i in (1, 2, 3)]
                  + [[["%s|knifeSlice.ogg" % KR, 0, 0, 1], ["%s|impactSoft_heavy_001.ogg" % K, 0.01, -2, 1]], [["%s|knifeSlice2.ogg" % KR, 0, 0, 1], ["%s|impactSoft_heavy_002.ogg" % K, 0.01, -2, 1]]], 0.5),
    "hit_blunt": (many(K, ["impactPunch_heavy_00%d.ogg" % i for i in range(5)]), 0.5),
    "hit_flesh": ([[["beetle|bite-small%s.wav" % n, 0, -2, 0.9], ["%s|impactSoft_heavy_00%d.ogg" % (K, i), 0.03, -1, 1]] for i, n in enumerate(("", "2", "3"))], 0.5),
    "hit_metal": (many(K, ["impactPlate_heavy_000.ogg", "impactPlate_heavy_002.ogg", "impactMetal_heavy_000.ogg", "impactMetal_heavy_002.ogg", "impactMetal_heavy_004.ogg"]), 0.8),
    "bow_release": (["battle_sound_effects|Bow.wav", [["battle_sound_effects|Bow.wav", 0, 0, 1.12]]], None),
    "arrow_hit": ([[["%s|impactPlank_medium_00%d.ogg" % (K, i), 0, 0, 1.15], ["%s|impactPunch_medium_00%d.ogg" % (K, i), 0, -4, 1]] for i in (0, 1, 3, 4)], 0.4),
    "javelin_throw": ([[["battle_sound_effects|swish_4.wav", 0, 0, 0.85]], [["battle_sound_effects|swish_2.wav", 0, 0, 0.8]]], None),
    "spell_cast": (["battle|magic1.wav", FL + "|Spell_00.wav", "magic-spell-sfx|magical_6_0.ogg"], 1.6),
    "spell_cast_fire": (many(S8, ["spell_fire_01.ogg", "spell_fire_03.ogg", "spell_fire_04.ogg"]), 1.5),
    "spell_cast_holy": (["magic-spell-sfx|magical_2.ogg", "magic-spell-sfx|magical_4.ogg"], 1.8),
    "spell_cast_wind": (["magic-sfx-sample|Wind effects 5.wav", "wind|Wind3.ogg"], 1.6),
    "spell_cast_earth": (many(S8, ["stones_01.ogg", "stones_03.ogg"]), 1.1),
    "spell_fire": ([[["magic-sfx-sample|Fire impact 1.wav", 0, 0, 1], [S8 + "|spell_fire_06.ogg", 0, -5, 1]],
                    [["magic-sfx-sample|Fire impact 1.wav", 0, 0, 1.18], [S8 + "|spell_fire_05.ogg", 0, -5, 1]]], 2.2),
    "spell_burst_holy": (["magic-spell-sfx|magical_3.ogg", [["magic-spell-sfx|magical_7_0.ogg", 0, -2, 1], [K + "|impactBell_heavy_003.ogg", 0, -5, 1.4]]], 1.8),
    "spell_burst_wind": ([[["magic-sfx-sample|Wind effects 5.wav", 0, 0, 1.2], [K + "|impactPunch_heavy_001.ogg", 0.1, -5, 0.9]], [["wind|Wind3.ogg", 0, 0, 1.2], [K + "|impactPunch_heavy_003.ogg", 0.1, -5, 0.9]]], 1.5),
    "spell_burst_earth": ([[[S8 + "|stones_02.ogg", 0, 0, 0.85], [K + "|impactPunch_heavy_002.ogg", 0.05, -1, 0.7]], [[S8 + "|stones_04.ogg", 0, 0, 0.8], [K + "|impactPunch_heavy_004.ogg", 0, -1, 0.7]]], 1.2),
    "spell_impact": (many(S8, ["spell_01.ogg", "spell_02.ogg"]) + [[["battle|magic1.wav", 0, 0, 1.3]]], 0.8),
    "spell_impact_glass": (many(K, ["impactGlass_medium_000.ogg", "impactGlass_medium_002.ogg", "impactGlass_medium_004.ogg"]), 0.7),
    "heal_chime": (["magic-sfx-sample|Healing Full.wav"], 2.8),
    "shield_up": ([[["magic-spell-sfx|magical_7_0.ogg", 0, 0, 1], [K + "|impactPlate_medium_000.ogg", 0, -5, 0.9]]], 1.5),
    "buff": (["magic-spell-sfx|magical_5.ogg", "magic-spell-sfx|magical_1_0.ogg"], 1.6),
    "debuff": (["level-up-power-up-coin|Downer01.aif"], 1.4),
    "voice_beast_hurt": (["gutteral|mnstr%d.wav" % i for i in (3, 7, 10, 12)], None),
    "voice_beast_die": (["gutteral|mnstr%d.wav" % i for i in (5, 9, 14)], None),
    "voice_rodent_hurt": ([[["%s|%s.wav" % (MV, n), 0, 0, 1.45]] for n in ("Monster-4", "Monster-7", "monster-10", "monster-18")], None),
    "voice_rodent_die": ([[["%s|%s.wav" % (MV, n), 0, 0, 1.35]] for n in ("Monster-1", "Monster-6")], None),
    "voice_insect_hurt": (many(S8, ["creature_misc_04.ogg", "creature_misc_07.ogg", "creature_misc_08.ogg"]), None),
    "voice_insect_die": ([S8 + "|creature_misc_03.ogg", S8 + "|creature_slime_03.ogg"], None),
    "voice_reptile_hurt": (many(MV, ["Monster-3.wav", "Monster-5.wav", "monster-12.wav", "monster-17.wav"]), None),
    "voice_reptile_die": (many(MV, ["Monster-2.wav", "monster-11.wav"]), None),
    "voice_slime_hurt": (["slime|slime%d.wav" % i for i in (1, 5, 6, 10)], None),
    "voice_slime_die": (["slime|slime8.wav", S8 + "|creature_slime_01.ogg", S8 + "|creature_slime_02.ogg"], None),
    "voice_spirit_hurt": (["shade|shade%d.wav" % i for i in (1, 3, 4, 14)], None),
    "voice_spirit_die": (["shade|shade%d.wav" % i for i in (7, 11, 13)], None),
    "machine_die": ([[[FL + "|Trap_01.wav", 0, 0, 0.9], [K + "|impactPlate_heavy_004.ogg", 0.05, 0, 0.8]], [[FL + "|Trap_02.wav", 0, 0, 0.85], [K + "|impactMetal_heavy_003.ogg", 0.05, 0, 0.8]]], 1.5),
    "boss_roar": ([FL + "|Dragon_Growl_01.wav"], 4.2),
    "player_hurt": ([[[K + "|impactPunch_medium_000.ogg", 0, 0, 0.9], ["inventory|cloth-heavy.wav", 0, -3, 1]], [[K + "|impactPunch_medium_002.ogg", 0, 0, 0.9], ["inventory|armor-light.wav", 0, -5, 1]],
                     [[K + "|impactPunch_medium_004.ogg", 0, 0, 0.9], ["inventory|cloth.wav", 0, -3, 1]]], 0.6),
    "player_die": ([FL + "|Jingle_Lose_00.wav"], 5.0),
    "level_up": ([FL + "|Jingle_Achievement_00.wav"], None),
    "quest_done": ([FL + "|Jingle_Win_00.wav"], 5.0),
    "loot_coins": ([KR + "|handleCoins.ogg", KR + "|handleCoins2.ogg", "inventory|coin.wav", S8 + "|item_coins_01.ogg"], None),
    "loot_item": (["inventory|cloth.wav", KR + "|handleSmallLeather.ogg", KR + "|handleSmallLeather2.ogg"], 0.6),
    "potion": ([[["inventory|bottle.wav", 0, 0, 1], ["inventory|bubble3.wav", 0.3, -2, 1]]], None),
    "ui_click": ([FL + "|Menu_Select_00.wav"], None),
    "ui_open": (many(KR, ["bookFlip1.ogg", "bookFlip2.ogg", "bookFlip3.ogg"]), 0.7),
    "ui_close": ([KR + "|bookClose.ogg"], 0.6),
    "ui_error": (["interface|interface4.wav"], None),
    "refine_ok": ([[[K + "|impactMetal_heavy_001.ogg", 0, 0, 1], [K + "|impactMetal_heavy_003.ogg", 0.32, 0, 1.05], [S8 + "|item_gem_04.ogg", 0.62, -1, 1], ["magic-spell-sfx|magical_7_0.ogg", 0.62, -4, 1]]], None),
    "refine_fail": ([[[K + "|impactMetal_heavy_001.ogg", 0, 0, 1], [K + "|impactGlass_heavy_001.ogg", 0.32, 0, 0.8], [K + "|impactPlate_heavy_001.ogg", 0.34, -2, 0.8]]], None),
    "portal": ([[["magic-spell-sfx|magical_3.ogg", 0, 0, 0.8], ["wind|Wind3.ogg", 0, -8, 1]]], 2.4),
    "bell_warn_1": ([[[K + "|impactBell_heavy_000.ogg", 0, 0, 0.6], [K + "|impactBell_heavy_002.ogg", 0, -5, 0.4]]], None),
    "bell_warn_2": ([[[K + "|impactBell_heavy_000.ogg", 0, 0, 0.85], [K + "|impactBell_heavy_001.ogg", 0.34, 0, 0.9]]], None),
    "gate_rumble": ([[[FL + "|Spell_02.wav", 0, 0, 1], [S8 + "|stones_03.ogg", 0.4, -6, 0.7], [KR + "|creak2.ogg", 0.2, -6, 0.6]]], 3.2),
    "alarm_pulse": (["30-cc0-sfx-loops|alarm_01.ogg"], 1.2),
    "steam_vent": ([[["30-cc0-sfx-loops|noise_01.ogg", 0, 0, 1.3]], [["30-cc0-sfx-loops|water_boiling.ogg", 0, 0, 1]]], 1.4),
}
# faixa: (fonte, duração máxima, LUFS)
MUSIC = {
    "titulo": ("fantasy-orchestral-theme|FantasyOrchestralTheme_1.mp3", None),
    "cidade_ambar": ("town-theme-rpg|TownTheme.mp3", None),
    "cidade_feira": ("medieval-market-day|Market_Day.mp3", None),
    "cidade_nacar": ("medieval-the-old-tower-inn|The_Old_Tower_Inn.mp3", None),
    "estrada": ("medieval-exploration|Exploration.wav", None),
    "alaude": ("medieval-the-bards-tale|The_Bards_Tale.mp3", None),
    "caverna": ("crystal-cave-song18|song18_0.mp3", None),
    "calabouco": ("dungeon-ambience|dungeon002_0.ogg", 160),
    "combate": ("battle-theme-a|battleThemeA.mp3", None),
    "combate_2": ("medieval-battle|battle_8.mp3", None),
    "chefe": ("boss-battle-music|", None),
}
# ambiente: camadas [fonte, ganho dB] repetidas com emenda suave até a duração
AMBIENT = {
    "campo": ([["forest-ambience|Forest_Ambience.mp3", 0]], 42),
    "brejo": ([["swamp-environment-audio|swamp.ogg", 0]], 70),
    "gruta": ([[FL + "|Ambience_Cave_00.wav", 0]], 52),
    "oficina": ([[FL + "|Ambience_Cave_00.wav", 0], ["30-cc0-sfx-loops|machine_08.ogg", -7], ["30-cc0-sfx-loops|pump_01.ogg", -12]], 40),
    "canal": ([[FL + "|Ambience_Cave_00.wav", -4], ["30-cc0-sfx-loops|water_flowing.ogg", -4]], 40),
    "vento": ([["wind|Wind.ogg", 0], [FL + "|Ambience_Cave_00.wav", -3]], 40),
}


def lufs(path):
    r = subprocess.run(["ffmpeg", "-nostats", "-i", path, "-af", "ebur128", "-f", "null", "-"], capture_output=True, text=True, stdin=subprocess.DEVNULL).stderr
    return float(re.findall(r"I:\s+(-?[\d.]+) LUFS", r)[-1])


def kweight(x):
    """Peso K (ITU-R BS.1770) no espectro: grave conta menos, brilho conta um pouco mais."""
    n = len(x)
    z = np.exp(-2j * np.pi * np.fft.rfftfreq(n, 1 / SR) / SR)
    def bq(b, a):
        return (b[0] + b[1] * z + b[2] * z * z) / (1 + a[0] * z + a[1] * z * z)
    h = bq((1.5308412300503478, -2.6509799951547297, 1.1690790799215869), (-1.6636551132560204, 0.7125954280732254)) \
        * bq((1.0, -2.0, 1.0), (-1.9891696736297957, 0.9891990357870394))
    return np.fft.irfft(np.fft.rfft(x, axis=0) * h[:, None], n, axis=0)


def loud(x, secs=0.2):
    """Volume percebido de um efeito curto, em LUFS: a janela de 200 ms mais forte, com peso K."""
    w = int(SR * secs)
    y = np.pad(x, ((w, w), (0, 0)))
    e = np.concatenate([[0], np.cumsum((kweight(y) ** 2).sum(axis=1))])
    return -0.691 + 10 * np.log10((e[w:] - e[:-w]).max() / w + 1e-12)


def true_peak(x):
    n = len(x)
    f = np.fft.rfft(x, axis=0)
    return np.abs(np.fft.irfft(np.concatenate([f, np.zeros((n * 2 + 1 - len(f), x.shape[1]))]), n * 4, axis=0) * 4).max()


ALVO, TETO = -15.0, 10 ** (-1.5 / 20)   # LUFS da janela de 200 ms; teto do pico verdadeiro (dBTP)


def finish(path, x, q):
    """Todas as tomadas no mesmo volume percebido e sem estourar: limitador macio, pico verdadeiro conferido no ogg pronto."""
    for _ in range(3):
        x = x * 10 ** ((ALVO - loud(x)) / 20)
        if true_peak(x) > TETO:
            k = TETO * 0.62
            x = np.where(np.abs(x) > k, np.sign(x) * (k + (TETO - k) * np.tanh((np.abs(x) - k) / (TETO - k))), x)
    for _ in range(4):
        write(path, x, q)
        pk = true_peak(read(path, x.shape[1]))
        if pk <= 10 ** (-1.0 / 20):
            break
        x = x * 10 ** (-1.2 / 20) / pk


def rms(x):
    return np.sqrt((x ** 2).mean() + 1e-12)


def master(path, x, alvo, q):
    """Música e ambiente: LUFS integrado do trecho pronto (não da fonte) no alvo, pico até -1 dBTP."""
    x = x * 0.5 / max(np.abs(x).max(), 1e-9)
    write(path, x, q)
    x = x * 10 ** ((alvo - lufs(path)) / 20)
    k = TETO * 0.7
    if np.abs(x).max() > TETO:
        x = np.where(np.abs(x) > k, np.sign(x) * (k + (TETO - k) * np.tanh((np.abs(x) - k) / (TETO - k))), x)
    write(path, x, q)


def tile(x, n, xf=0.35):
    """Repete com emenda cruzada até n amostras."""
    f = min(int(xf * SR), len(x) // 4)
    y = x[:n].copy()
    ramp = np.linspace(0, 1, f)[:, None]
    while len(y) < n:
        y = np.concatenate([y[:-f], y[-f:] * np.sqrt(1 - ramp) + x[:f] * np.sqrt(ramp), x[f:]])
    return y[:n]


if ONLY in ("", "sfx"):
    for name, (takes, cap) in SFX.items():
        for i, t in enumerate(takes):
            finish(os.path.join(OUT, "sfx", "%s_%d.ogg" % (name, i + 1)), take(t, cap), 4)
if ONLY in ("", "musica"):
    for name, (key, cap) in MUSIC.items():
        folder, fn = key.split("|")
        path = find(key) if fn else next(p for p in INDEX if folder in p)
        x = trim(read(path, 2), -50)
        if cap and len(x) > cap * SR:
            x = fade(x[:int(cap * SR)], 0, 6)
        master(os.path.join(OUT, "musica", name + ".ogg"), x, -18.0, 1.5)
if ONLY in ("", "ambiente"):
    for name, (layers, secs) in AMBIENT.items():
        y = 0
        for key, db in layers:
            x = trim(read(find(key), 2))
            y = y + tile(x / rms(x), secs * SR) * 10 ** (db / 20)
        master(os.path.join(OUT, "ambiente", name + ".ogg"), y / rms(y) * 0.05, -24.0, 1)
