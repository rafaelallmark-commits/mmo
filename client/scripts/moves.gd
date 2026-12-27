extends RefCounted
## Golpes e movimentos das habilidades (docs/07-navegacao.md §7.6): qual animação autoral toca (biblioteca CC0 em
## assets/characters/heroes/animacoes.res) e em que instante o golpe chega. Quem toca é vrm_character.gd.
##
## Campos de um movimento: "name"; "dur" (s); "hit" (0..1: o golpe chega; −1 = sem instante marcado); "arrow"
## [nocar, soltar] (flecha na corda), "throw" [soltar, volta] (a azagaia sai da mão), "release" (o foco dispara);
## "hold" (conjuração com tempo: segura neste instante até a habilidade sair); "lock" (o corpo não vira para onde
## desliza) e "force_legs" (as pernas são da ação mesmo deslizando: investida, salto); "guard" (entra em guarda);
## "face"; "clip" [animação, começo, golpe, fim] em segundos da animação: o trecho [começo, golpe] é ajustado ao tempo
## até o golpe e [golpe, fim] ao resto, então o quadro do impacto cai sempre no instante que o servidor e os efeitos usam.

## Família da arma → categoria de empunhadura dos movimentos.
static func category(fam: String) -> String:
	match fam:
		"axe_2h", "sword_2h":
			return "two"
		"spear_2h":
			return "spear"
		"staff_2h":
			return "staff"
		"wand", "scepter":
			return "wand"
		"bow":
			return "bow"
		"javelin":
			return "javelin"
		"claw":
			return "claw"
	return "one"  # espada, machado e martelo de uma mão, mãos vazias

static func _m(name: String, dur: float, hit: float, clip: Array, extra := {}) -> Dictionary:
	var m := {"name": name, "dur": dur, "hit": hit, "clip": clip, "guard": true}
	m.merge(extra, true)
	return m

## O instante (0..1) em que o quadro do golpe da animação deve cair: o disparo, se há um; senão o golpe.
static func anchor(m: Dictionary) -> float:
	if m.has("arrow"):
		return float(m["arrow"][1])
	if m.has("throw"):
		return float(m["throw"][0])
	if m.has("release"):
		return float(m["release"])
	return float(m.get("hit", -1.0))

## Segundo da animação no instante u (0..1) do movimento.
static func clip_time(m: Dictionary, u: float) -> float:
	var c: Array = m["clip"]
	var s := anchor(m)
	if s <= 0.0 or s >= 1.0:
		return lerpf(float(c[1]), float(c[3]), u)
	if u <= s:
		return lerpf(float(c[1]), float(c[2]), u / s)
	return lerpf(float(c[2]), float(c[3]), (u - s) / (1.0 - s))

# ---------------- ataque básico ----------------
const BASIC := {
	"one": [["diagonal", 0.5, 0.47, ["sword_a", 0.0, 0.235, 0.43]], ["horizontal", 0.5, 0.47, ["sword_b", 0.0, 0.26, 0.5]], ["de_cima", 0.5, 0.47, ["sword_attack", 0.18, 0.42, 0.95]]],
	"claw": [["soco", 0.45, 0.46, ["punch_cross", 0.0, 0.24, 0.5]], ["gancho", 0.48, 0.46, ["hook", 0.0, 0.26, 0.47]], ["garra_de_cima", 0.5, 0.47, ["one_diag", 0.14, 0.44, 0.8]]],
	"two": [["diagonal", 0.55, 0.5, ["two_slice", 0.06, 0.44, 0.8]], ["horizontal", 0.55, 0.5, ["sword_b", 0.0, 0.26, 0.52]], ["de_cima", 0.55, 0.5, ["two_chop", 0.36, 0.82, 1.15]]],
	"spear": [["estocada", 0.5, 0.5, ["two_stab", 0.1, 0.48, 0.8]], ["varrida", 0.55, 0.5, ["two_slice", 0.06, 0.44, 0.8]],
		["de_cima", 0.55, 0.5, ["two_chop", 0.36, 0.82, 1.15]], ["diagonal", 0.55, 0.5, ["two_stab", 0.1, 0.48, 0.8]]],
	"staff": [["empurra", 0.55, 0.52, ["staff_attack", 0.08, 0.43, 0.74], {"release": 0.48}], ["varrida", 0.55, 0.5, ["two_slice", 0.06, 0.44, 0.8], {"release": 0.46}],
		["de_cima", 0.55, 0.5, ["staff_spell1", 0.22, 0.58, 1.05], {"release": 0.46}]],
	"wand": [["estalo", 0.5, 0.5, ["cast_shoot", 0.0, 0.29, 0.6], {"release": 0.46}], ["reves", 0.5, 0.5, ["one_horiz", 0.05, 0.27, 0.75], {"release": 0.46}],
		["de_cima", 0.5, 0.5, ["one_diag", 0.14, 0.44, 0.8], {"release": 0.46}]],
	"bow": [["completo", 0.55, 0.5, ["bow_full", 0.6, 1.27, 1.75], {"arrow": [0.12, 0.42]}], ["rapido", 0.45, 0.48, ["bow_full", 0.8, 1.27, 1.7], {"arrow": [0.1, 0.4]}],
		["inclinado", 0.55, 0.52, ["bow_full", 0.6, 1.27, 1.75], {"arrow": [0.12, 0.44]}]],
	"javelin": [["por_cima", 0.55, 0.5, ["kk_throw", 0.36, 0.73, 1.05], {"throw": [0.52, 0.95]}], ["lateral", 0.55, 0.5, ["throw", 0.1, 0.41, 0.85], {"throw": [0.5, 0.95]}],
		["pulinho", 0.6, 0.38, ["kk_throw", 0.3, 0.73, 1.05], {"throw": [0.51, 0.95]}]],
}
## Golpe crítico: a animação mais pesada da categoria (as do arco e da azagaia puxam mais fundo).
const CRIT := {
	"one": ["sword_c", 0.15, 0.68, 1.15], "claw": ["punch_cross", 0.0, 0.24, 0.7], "two": ["jump_chop", 0.36, 0.8, 1.15], "spear": ["jump_chop", 0.36, 0.8, 1.15],
	"staff": ["staff_spell2", 0.3, 0.88, 1.35], "wand": ["cast_raise", 0.0, 0.35, 0.9], "bow": ["bow_full", 0.3, 1.27, 1.8], "javelin": ["kk_throw", 0.1, 0.73, 1.15],
}

static func basic_count(cat: String) -> int:
	return 4 if cat == "spear" else 3

static func basic(cat: String, variant: int) -> Dictionary:
	var lst: Array = BASIC.get(cat, BASIC["one"])
	var b: Array = lst[variant % lst.size()]
	return _m(b[0], b[1], b[2], b[3], b[4] if b.size() > 4 else {})

## Crítico: o mesmo golpe mais longo, com o preparo grande (os tempos seguem os do golpe comum).
static func critical(m: Dictionary, cat: String) -> Dictionary:
	var out := m.duplicate(true)
	out["clip"] = CRIT.get(cat, CRIT["one"])
	out["name"] = str(m["name"]) + "_critico"
	if cat == "bow":
		out["dur"] = minf(0.8, float(m["dur"]) * 1.3)
		return out
	var a := 0.34
	out["dur"] = minf(0.8, float(m["dur"]) * 1.45)
	out["hit"] = a + (1.0 - a) * float(m["hit"])
	if m.has("throw"):
		out["throw"] = [a + (1.0 - a) * float(m["throw"][0]), a + (1.0 - a) * float(m["throw"][1])]
	if m.has("release"):
		out["release"] = a + (1.0 - a) * float(m["release"])
	return out

# ---------------- habilidades ----------------
const NG := {"guard": false}
const LK := {"lock": true, "force_legs": true}
## Tipo da habilidade -> categoria ("*" = as outras) -> variantes [nome, dur, golpe, animação, extras]. A variante é a
## ordem entre as habilidades da classe do mesmo tipo.
const SKILLS := {
	"strike": {
		"*": [["golpe_forte", 0.75, 0.4, ["sword_attack", 0.05, 0.42, 1.1]], ["corte_ascendente", 0.7, 0.46, ["one_diag", 0.1, 0.44, 0.95]]],
		"two": [["golpe_ao_chao", 0.8, 0.42, ["jump_chop", 0.3, 0.8, 1.3]], ["corte_ascendente", 0.75, 0.48, ["two_slice", 0.0, 0.44, 1.05]]],
		"staff": [["golpe_ao_chao", 0.8, 0.42, ["two_chop", 0.3, 0.82, 1.3]], ["corte_ascendente", 0.75, 0.48, ["two_slice", 0.0, 0.44, 1.05]]],
		"spear": [["estocada_longa", 0.75, 0.4, ["two_stab", 0.05, 0.48, 1.1]]],
		"bow": [["disparo_carregado", 0.8, 0.54, ["bow_full", 0.1, 1.27, 1.85], {"hold": 0.42, "arrow": [0.1, 0.5]}], ["tiro_com_passo", 0.62, 0.42, ["bow_full", 0.7, 1.27, 1.8], {"arrow": [0.08, 0.38]}]],
		"javelin": [["arremesso_forte", 0.75, 0.42, ["kk_throw", 0.15, 0.73, 1.15], {"throw": [0.56, 0.95]}]],
	},
	"cone_strike": {
		"*": [["varrida_larga", 0.7, 0.48, ["one_horiz", 0.0, 0.27, 0.8]]], "two": [["varrida_larga", 0.75, 0.5, ["two_slice", 0.0, 0.44, 1.0]]],
		"staff": [["varrida_larga", 0.7, 0.48, ["two_slice", 0.0, 0.44, 1.0]]],
		"spear": [["muralha", 0.8, -1.0, ["block_attack", 0.0, 0.0, 1.0]]],
		"bow": [["leque", 0.7, 0.45, ["bow_full", 0.6, 1.27, 1.85], {"arrow": [0.12, 0.46]}]],
		"javelin": [["leque", 0.7, 0.45, ["throw", 0.05, 0.41, 1.0], {"throw": [0.46, 0.92]}]],
	},
	"roda": {"*": [["roda", 0.8, 1.0, ["two_spin", 0.3, 0.3, 1.9]]]},
	"line_strike": {
		"*": [["estocada", 0.65, 0.36, ["one_stab", 0.1, 0.46, 1.0]], ["estocada_dupla", 0.6, -1.0, ["sword_combo", 0.1, 0.0, 1.1]]],
		"two": [["investida_da_lamina", 0.7, 0.38, ["two_stab", 0.08, 0.48, 1.05]]],
		"staff": [["estocada", 0.65, 0.36, ["two_stab", 0.1, 0.48, 1.0]], ["estocada_dupla", 0.6, -1.0, ["two_stab", 0.1, 0.0, 0.9]]],
		"spear": [["estocada_longa", 0.75, 0.4, ["two_stab", 0.05, 0.48, 1.1]], ["estocada_dupla", 0.65, -1.0, ["two_stab", 0.1, 0.0, 0.9]]],
		"bow": [["flecha_que_atravessa", 0.7, 0.56, ["bow_full", 0.4, 1.27, 1.85], {"arrow": [0.12, 0.5]}]],
	},
	"aoe_strike": {"*": [["giro", 0.8, 0.8, ["two_spin", 0.3, 1.5, 1.95]]], "two": [["giro", 0.8, 1.0, ["two_spin", 0.3, 0.3, 1.95]]],
		"spear": [["giro_haste", 0.8, 1.0, ["two_spin", 0.3, 0.3, 1.95]]], "staff": [["giro_haste", 0.8, 1.0, ["two_spin", 0.3, 0.3, 1.95]]]},
	"charge": {"*": [["investida", 0.75, 0.4, ["sword_dash", 0.0, 0.32, 1.0], LK]], "two": [["investida", 0.75, 0.4, ["jump_chop", 0.3, 0.8, 1.25], LK]],
		"spear": [["investida", 0.75, 0.4, ["two_stab", 0.08, 0.48, 1.05], LK]], "staff": [["investida", 0.75, 0.4, ["two_stab", 0.08, 0.48, 1.05], LK]],
		"escudo": [["investida", 0.75, 0.4, ["shield_dash", 0.0, 0.4, 1.0], LK]]},
	"dash": {"*": [["passo_de_recuo", 0.55, 0.42, ["dodge_b", 0.0, 0.17, 0.4], LK]], "bow": [["passo_de_recuo", 0.55, 0.3, ["dodge_b", 0.0, 0.13, 0.4], LK]]},
	"lateral": {"*": [["passo_lateral", 0.55, 0.42, ["dodge_l", 0.0, 0.17, 0.4], LK]]},
	"pull": {"*": [["puxao", 0.72, 0.74, ["throw", 0.05, 0.75, 1.1]]]},
	"spell": {"*": [["disparo", 0.6, 0.48, ["cast_shoot", 0.0, 0.29, 0.75]], ["fio", 0.75, -1.0, ["spell_enter", 0.0, 0.0, 0.53]]],
		"staff": [["arremesso", 0.62, 0.32, ["staff_attack", 0.08, 0.43, 0.74]], ["fio", 0.75, -1.0, ["staff_spell1", 0.2, 0.0, 1.1]]]},
	"aoe_spell": {"*": [["foco_ao_chao", 0.75, 0.4, ["one_chop", 0.28, 0.66, 1.05]]], "staff": [["cajado_no_chao", 0.75, 0.4, ["staff_spell2", 0.3, 0.88, 1.35]]]},
	"ground_aoe": {"*": [["aponta_o_chao", 0.7, 0.52, ["cast_raise", 0.0, 0.35, 0.9]]], "staff": [["aponta_o_chao", 0.7, 0.52, ["staff_spell1", 0.22, 0.58, 1.05]]],
		"bow": [["chuva", 0.7, 0.56, ["bow_full", 0.4, 1.27, 1.85], {"arrow": [0.12, 0.5]}]], "javelin": [["parabola", 0.7, 0.52, ["kk_throw", 0.15, 0.73, 1.15], {"throw": [0.53, 0.95]}]]},
	"delayed_aoe": {"*": [["forja_no_alto", 0.8, 0.46, ["cast_long", 0.55, 1.45, 2.1], {"hold": 0.4}]]},
	"debuff": {"*": [["marca", 0.7, 0.8, ["cast_shoot", 0.0, 0.29, 0.55]]], "bow": [["marca", 0.7, 0.78, ["throw", 0.05, 0.41, 0.9]]]},
	"heal": {"*": [["cura", 0.8, 0.78, ["cast_raise", 0.0, 0.5, 1.1], {"guard": false, "face": "happy"}]]},
	"party_heal": {"*": [["bracos_ao_alto", 0.8, 0.8, ["cast_raise", 0.0, 0.5, 1.1], {"guard": false, "face": "happy"}]]},
	"resurrect": {"*": [["ajoelha_e_ergue", 0.8, 0.6, ["cast_summon", 1.2, 2.95, 3.7], {"guard": false, "hold": 0.4}]]},
	"buff_self": {"*": [["punho_no_peito", 0.75, 0.78, ["cheer", 0.0, 0.5, 0.9], {"guard": false, "face": "angry"}]],
		"one": [["punho_no_peito", 0.75, 0.78, ["taunt", 0.2, 0.62, 0.95], {"guard": false, "face": "angry"}]]},
	"party_buff": {"*": [["arma_ao_alto", 0.75, 0.76, ["cheer", 0.0, 0.5, 0.9], {"guard": false, "face": "happy"}]]},
	"aura_damage": {"*": [["bracos_abertos", 0.8, 0.47, ["cast_raise", 0.0, 0.35, 1.0]]]},
	"taunt_area": {"*": [["brado", 0.8, 0.86, ["taunt", 0.0, 0.62, 0.9], {"face": "angry"}]]},
	"shield_self": {"*": [["guarda_firme", 0.75, 0.78, ["sword_block", 0.0, 0.3, 0.6], NG]], "escudo": [["guarda_firme", 0.75, 0.78, ["shield_bash", 0.0, 0.08, 0.6], NG]], "spear": [["guarda_firme", 0.75, 0.78, ["block", 0.0, 0.3, 0.6], NG]],
		"two": [["cabo_atravessado", 0.75, 0.78, ["block", 0.0, 0.3, 0.6], NG]]},
	"shield_ally": {"*": [["selo_ao_aliado", 0.8, 0.82, ["cast_shoot", 0.0, 0.29, 0.6], NG]], "two": [["selo_ao_aliado", 0.8, 0.62, ["cast_shoot", 0.0, 0.29, 0.7], NG]],
		"spear": [["selo_ao_aliado", 0.8, 0.62, ["cast_shoot", 0.0, 0.29, 0.7], NG]], "staff": [["selo_ao_aliado", 0.8, 0.62, ["staff_spell1", 0.22, 0.58, 1.05], NG]]},
	"guard_ally": {"*": [["juramento", 0.8, 0.82, ["block", 0.0, 0.3, 0.6], NG]], "escudo": [["juramento", 0.8, 0.82, ["shield_bash", 0.0, 0.08, 0.6], NG]]},
}

## Movimento de uma habilidade pelo tipo (effect.kind), adaptado à categoria da arma. opts: "variant" (ordem entre as
## habilidades da classe do mesmo tipo), "full" (cone de volta inteira), "lateral", "back" e "shield" (tem escudo).
static func skill(kind: String, cat: String, opts: Dictionary) -> Dictionary:
	var kd := kind
	if kind == "cone_strike" and bool(opts.get("full", false)) and cat == "spear":
		kd = "roda"
	elif kind == "dash" and bool(opts.get("lateral", false)):
		kd = "lateral"
	var by: Dictionary = SKILLS.get(kd, SKILLS["spell"])
	var lst: Array = by.get(cat, by["*"])
	if bool(opts.get("shield", false)) and by.has("escudo") and cat in ["one", "javelin", "claw", "wand"]:
		lst = by["escudo"]
	var b: Array = lst[int(opts.get("variant", 0)) % lst.size()]
	var m := _m(b[0], b[1], b[2], b[3], b[4] if b.size() > 4 else {})
	m["kind"] = kind
	return m

# ---------------- opções a partir dos dados ----------------
## Opções do movimento de uma habilidade (data/skills.json): variante pela ordem de desbloqueio entre as
## habilidades da mesma classe com o mesmo tipo, e o que muda a forma do golpe.
static func skill_opts(skill_id: String, skills: Dictionary) -> Dictionary:
	var s: Dictionary = skills.get(skill_id, {})
	var eff: Dictionary = s.get("effect", {})
	var kind := str(eff.get("kind", ""))
	var opts := {"kind": kind, "skill": skill_id, "variant": 0}
	var same := []
	for id in skills.keys():
		var other: Dictionary = skills[id]
		if str(other.get("classId", "")) == str(s.get("classId", "")) and str(other.get("effect", {}).get("kind", "")) == kind:
			same.append([int(other.get("unlockLevel", 0)), str(id)])
	same.sort()
	for i in same.size():
		if same[i][1] == skill_id:
			opts["variant"] = i
	if float(eff.get("angleDeg", 0.0)) >= 300.0:
		opts["full"] = true
	if int(eff.get("hits", 0)) > 1:
		opts["hits"] = int(eff["hits"])
	if int(eff.get("projectiles", 0)) > 0:
		opts["projectiles"] = int(eff["projectiles"])
	if bool(eff.get("lateral", false)):
		opts["lateral"] = true
	if float(eff.get("distance", 0.0)) < 0.0:
		opts["back"] = true
	if float(s.get("castMs", 0.0)) > 0.0:
		opts["cast_ms"] = float(s["castMs"])
	return opts
