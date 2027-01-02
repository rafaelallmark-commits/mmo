extends RefCounted
## Aparência dos itens (D192): resolve o id de um item ("sword_1h_t13", "axe_1h_t5_u") na "skin" dele — cores,
## acabamento, enfeites e silhueta — por camadas: FAIXA (1, 5, 9, 13, 17, 21, 25) → FAMÍLIA → ID ESPECIAL.
## Tudo aqui é só do cliente: nada muda em data/items.json (estatísticas, preços, níveis, saque e lista ficam
## iguais). Quem desenha é gear.gd (Gear.weapon_skin); o mesmo dicionário serve aos ícones e às armaduras.
##
## Faixa: a maior de TIER_KEYS que não passa do nível do item (os únicos do Custódio, nível 20, têm desenho próprio
## em SPECIAL; o Anel do Sulco, nível 3, fica na faixa 1). Sem as definições (vitrine, sondas), o id basta:
## "<família>_t<N>[_sufixo]".
##
## Campos de cor: metal, metal_dark, edge (gume afiado, mais claro), wood (haste), leather (empunhadura),
## wrap (amarração), trim e trim2 (guarnições), gem (pedra; gem_glow > 0 brilha), cloth (borla, faixas),
## ember (brasa: basalto vivo e o filete âmbar dos únicos). orn: enfeites acumulados pela faixa. sil: silhueta
## (len, wid: escala da lâmina/cabeça; spikes: pontas; guard: 0 barra simples .. 4 alada; pommel: 0..3;
## rings: anéis no cabo).

const TIER_KEYS := [1, 5, 9, 13, 17, 21, 25]

const TIERS := {
	# Ferro Batido: ferro cinza-escuro fosco, couro cru, linho, vidro turvo; amarras de corda
	1: {"metal": "#6e7176", "metal_dark": "#46484d", "edge": "#9a9da2", "wood": "#7a5a3a", "leather": "#b8a07a",
		"wrap": "#c9b48a", "trim": "#7d7468", "trim2": "#5a554e", "gem": "#a7b5a9", "gem_glow": 0.0, "cloth": "#d8cfb4",
		"ember": "#ffb347", "orn": ["cord"],
		"sil": {"len": 1.0, "wid": 1.0, "spikes": 0, "guard": 0, "pommel": 0, "rings": 0}},
	# Bronze de Eclusa: bronze com pátina verde nas bordas, couro de brejo oliva, lã de fuligem; colarinho
	5: {"metal": "#a07a46", "metal_dark": "#6b5232", "edge": "#7fae92", "wood": "#5e4a30", "leather": "#6b6a3a",
		"wrap": "#3e3d2a", "trim": "#b88a4a", "trim2": "#5f9a7e", "gem": "#7ac0a0", "gem_glow": 0.0, "cloth": "#3a3a3e",
		"ember": "#ffb347", "orn": ["collar"],
		"sil": {"len": 1.04, "wid": 1.08, "spikes": 0, "guard": 1, "pommel": 1, "rings": 1}},
	# Ferro Frio: ferro azulado, couro rebitado marrom, tecido de bomba índigo com latão; rebites e canaleta
	9: {"metal": "#8d9db0", "metal_dark": "#525e6e", "edge": "#c6d4e2", "wood": "#4a3a2c", "leather": "#6a4630",
		"wrap": "#2e2622", "trim": "#c9a24a", "trim2": "#3a3f6e", "gem": "#c8763a", "gem_glow": 0.0, "cloth": "#3a3f6e",
		"ember": "#ffb347", "orn": ["collar", "rivets", "fuller", "copper"],
		"sil": {"len": 1.08, "wid": 1.16, "spikes": 1, "guard": 1, "pommel": 1, "rings": 1}},
	# Aço da Vigília: aço claro com filete branco e dourado, escama de eco azul-petróleo, seda lavanda; 2ª gema,
	# guarda gravada
	13: {"metal": "#cdd5dd", "metal_dark": "#8592a0", "edge": "#f4f8fb", "wood": "#3e3a40", "leather": "#2f6b6e",
		"wrap": "#1f4a4c", "trim": "#d9a441", "trim2": "#f2ead2", "gem": "#7fd0ff", "gem_glow": 0.35, "cloth": "#b8a8e0",
		"ember": "#ffb347", "orn": ["collar", "rivets", "fuller", "copper", "gem2", "engraved"],
		"sil": {"len": 1.12, "wid": 1.25, "spikes": 1, "guard": 2, "pommel": 2, "rings": 2}},
	# Liga Rubra: aço vermelho-escuro e ouro velho, couro oxblood, brocado carmim; gume serrilhado, gema rubra
	17: {"metal": "#8a3430", "metal_dark": "#4e1c1c", "edge": "#d08a7a", "wood": "#3a2222", "leather": "#5a1e22",
		"wrap": "#2a1012", "trim": "#b08a3a", "trim2": "#e0c070", "gem": "#ff3a4a", "gem_glow": 0.6, "cloth": "#a8243a",
		"ember": "#ff6a3a", "orn": ["collar", "rivets", "fuller", "gem2", "engraved", "serrated"],
		"sil": {"len": 1.15, "wid": 1.32, "spikes": 2, "guard": 2, "pommel": 2, "rings": 2}},
	# Aço Fundo: azul-negro com detalhe turquesa, couro de toupeira, feltro de cisterna; perfil pesado e anguloso;
	# nas mágicas, basalto vivo com brasas
	21: {"metal": "#34425a", "metal_dark": "#1c2332", "edge": "#7aa2c4", "wood": "#3a3436", "leather": "#5e5248",
		"wrap": "#2a2420", "trim": "#3fd0c8", "trim2": "#24807a", "gem": "#3fe0d6", "gem_glow": 0.8, "cloth": "#4a5058",
		"ember": "#ff7a2a", "orn": ["collar", "rivets", "gem2", "engraved", "heavy"],
		"sil": {"len": 1.18, "wid": 1.5, "spikes": 2, "guard": 3, "pommel": 3, "rings": 2}},
	# Fundadores: negro e ouro ornamentado, couro marrom profundo, púrpura real; brasão, peças maiores, gema clara
	25: {"metal": "#2a2830", "metal_dark": "#141218", "edge": "#e8c868", "wood": "#2a1c16", "leather": "#3a2418",
		"wrap": "#1a100c", "trim": "#e8b84a", "trim2": "#fff0c0", "gem": "#eaf6ff", "gem_glow": 1.0, "cloth": "#5a2a78",
		"ember": "#ffd07a", "orn": ["collar", "rivets", "fuller", "gem2", "engraved", "winged", "crest"],
		"sil": {"len": 1.24, "wid": 1.42, "spikes": 3, "guard": 4, "pommel": 3, "rings": 3}},
}

## Ajustes por família (por cima da faixa): as armas mágicas usam a madeira/pedra da faixa como corpo.
const FAMILY := {
	"wand": {9: {"wood": "#2e2420"}, 21: {"wood": "#2e2a2c", "orn": ["collar", "gem2", "basalt"]}},
	"staff_2h": {9: {"wood": "#2e2420"}, 21: {"wood": "#2e2a2c", "orn": ["collar", "gem2", "basalt", "heavy"]}},
	"scepter": {21: {"wood": "#3a3436", "orn": ["collar", "gem2", "basalt", "heavy"]}},
	"bow": {5: {"wood": "#6b5232"}, 9: {"wood": "#2e2420"}},
}

## Motivo "meridiano" dos únicos do Custódio: metal branco-dourado, filete âmbar que brilha, disco solar ou
## engrenagem de eclusa. Cada arma única tem construtor próprio (Gear._unique_*), escolhido por "style".
const MERIDIAN := {"metal": "#efe6d0", "metal_dark": "#b8a682", "edge": "#fffaf0", "wood": "#e8dcc0", "leather": "#7a5a3a",
	"wrap": "#4a3424", "trim": "#e2b450", "trim2": "#fff2c8", "gem": "#ffb347", "gem_glow": 1.0, "cloth": "#f4ecd8",
	"ember": "#ffb347", "orn": ["collar", "gem2", "engraved", "meridian"],
	"sil": {"len": 1.14, "wid": 1.2, "spikes": 1, "guard": 2, "pommel": 2, "rings": 2}}

const SPECIAL := {
	"sword_1h_t20": {"style": "sun_sword"},         # Espada do Meio-Dia Eterno: disco solar na guarda
	"sword_2h_t20": {"style": "oath_blade"},        # Montante do Juramento Antigo: lâmina larga com runas
	"axe_1h_t20": {"style": "split_axe"},           # Machado do Meridiano Partido: lâmina partida, fenda âmbar
	"axe_2h_t20": {"style": "lock_axe"},            # Grande Machado da Última Eclusa: folhas de comporta e engrenagem
	"hammer_1h_t20": {"style": "gate_hammer"},      # Martelo da Comporta Selada: bloco de comporta com engrenagens
	"claw_t20": {"style": "gate_claw"},             # Garra do Custódio: garras de comporta
	"spear_2h_t20": {"style": "chamber_pike"},      # Pique da Câmara Fechada: câmara anelada com cristal
	"bow_t20": {"style": "bell_bow"},               # Arco do Último Sinal: sinos nas pontas
	"javelin_t20": {"style": "wind_javelin"},       # Azagaia do Vento Contrário: asas voltadas para trás
	"wand_t20": {"style": "spark_wand"},            # Varinha da Faísca Primeira: disco solar com faísca
	"scepter_t20": {"style": "answer_scepter"},     # Cetro da Resposta: disco com dentes de engrenagem
	"staff_2h_t20": {"style": "red_chamber_staff", "gem": "#ff3a3a"},  # Cajado da Câmara Rubra: cristal rubro no anel
	# incomum e raro com detalhe próprio (por cima da faixa)
	"axe_1h_t5_u": {"style": "quarry_axe", "trim2": "#4fe08a", "ember": "#4fe08a"},  # lâmina lascada, veio verde
	"scepter_t17": {"style": "mute_bell_scepter", "gem": "#5aa2ff", "gem_glow": 0.8},  # sino mudo, gema azul
}

## Armaduras (etapa 2): família → [tipo, parte do corpo]. O tipo decide as peças (pesada: elmo, peitoral, ombreiras,
## saia de lâminas, manoplas e grevas; leve: capuz caído, alça e ombreira de couro, braçadeiras e botas de couro;
## mágica: diadema, mantelete e saia de pano, faixas nas mãos e sandálias) e a cor que tinge a roupa do modelo.
const ARMOR := {
	"heavy_armor": ["heavy", "body"], "heavy_helm": ["heavy", "head"], "heavy_gloves": ["heavy", "hands"], "heavy_boots": ["heavy", "feet"],
	"light_armor": ["light", "body"], "light_hood": ["light", "head"], "light_gloves": ["light", "hands"], "light_boots": ["light", "feet"],
	"robe": ["robe", "body"], "robe_circlet": ["robe", "head"], "robe_gloves": ["robe", "hands"], "robe_sandals": ["robe", "feet"],
}
const OFFHAND := ["shield", "light_shield", "focus", "quiver"]

## Conjuntos do Custódio (nível 20): Meridiano (pesado: branco-dourado, veio âmbar, disco solar, crista no elmo),
## Vento Antigo (leve: creme e azul-céu, penas no ombro, brilho turquesa) e Tecido do Meridiano (mágico: branco com
## barra de runas douradas que brilham). As mãos secundárias únicas seguem o conjunto da sua classe.
const SET_OF := {"heavy": "meridian", "light": "wind", "robe": "weave", "shield": "meridian", "light_shield": "wind", "quiver": "wind", "focus": "weave"}
const SETS := {
	"meridian": {"metal": "#efe6d0", "metal_dark": "#b8a682", "edge": "#fffaf0", "wood": "#e8dcc0", "leather": "#9a7a52",
		"wrap": "#4a3424", "trim": "#e2b450", "trim2": "#fff2c8", "gem": "#ffb347", "gem_glow": 1.0, "cloth": "#f4ecd8",
		"ember": "#ffb347", "orn": ["collar", "gem2", "engraved", "meridian"],
		"sil": {"len": 1.14, "wid": 1.2, "spikes": 1, "guard": 2, "pommel": 2, "rings": 2}},
	"wind": {"metal": "#e9e0c8", "metal_dark": "#9fb4c6", "edge": "#ffffff", "wood": "#d8c8a0", "leather": "#eadcbc",
		"wrap": "#5f86a8", "trim": "#7cc4f0", "trim2": "#fff6dc", "gem": "#3fe0d6", "gem_glow": 1.0, "cloth": "#8cc8ee",
		"ember": "#3fe0d6", "orn": ["collar", "gem2", "engraved", "feathers"],
		"sil": {"len": 1.14, "wid": 1.2, "spikes": 1, "guard": 2, "pommel": 2, "rings": 2}},
	"weave": {"metal": "#f2e6c8", "metal_dark": "#c0a878", "edge": "#fffaf0", "wood": "#e8dcc0", "leather": "#e8dcc8",
		"wrap": "#b8a07a", "trim": "#e2b450", "trim2": "#fff2c8", "gem": "#ffb347", "gem_glow": 1.0, "cloth": "#f8f4ec",
		"ember": "#ffcf6a", "orn": ["collar", "gem2", "engraved", "runes"],
		"sil": {"len": 1.14, "wid": 1.2, "spikes": 1, "guard": 2, "pommel": 2, "rings": 2}},
}

## Quanto a roupa do modelo (outfit e pants) puxa para a cor da peça do corpo, por faixa: na faixa 1 a roupa é a da
## classe (o kit inicial parece com o visual de sempre); nas altas, a da armadura, com o detalhe da classe por cima.
const TINT := {1: 0.0, 5: 0.45, 9: 0.55, 13: 0.62, 17: 0.68, 20: 0.8, 21: 0.68, 25: 0.74}

## Tipo de armadura ("heavy", "light", "robe") e parte do corpo de uma família; vazio se não for armadura.
static func armor_kind(fam: String) -> String:
	return str(ARMOR[fam][0]) if ARMOR.has(fam) else ""

static func armor_slot(fam: String) -> String:
	return str(ARMOR[fam][1]) if ARMOR.has(fam) else ""

## Conjunto do Custódio de uma família de armadura ou mão secundária no nível 20 (vazio se não for).
static func set_for(fam: String, level: int) -> String:
	if level != 20:
		return ""
	if SET_OF.has(fam):
		return SET_OF[fam]
	return str(SET_OF.get(armor_kind(fam), ""))

## Cor que tinge a roupa do modelo para a peça do corpo (pesada: o pano sob a armadura; leve: o couro; mágica: o pano).
static func body_tint(s: Dictionary) -> Color:
	var k := armor_kind(str(s.get("family", "")))
	if k == "light":
		return s["leather"]
	if k == "heavy" and str(s.get("set", "")) == "":
		return (s["cloth"] as Color).lerp(s["metal_dark"], 0.35)
	return s["cloth"]

## Cor do refino (a mesma do "(+N)" da descrição do item): borda (rim) de +1 a +3 e brilho no gume de +4 a +6.
const REFINE := Color("#9fd3d1")
const REFINE_GLOW := Color("#7fe8e0")

## Definições dos itens (main.gd as guarda ao receber "defs"; vazio = só pelo id).
static var items := {}
static var _memo := {}

static func set_items(d: Dictionary) -> void:
	items = d
	_memo.clear()

## Faixa da aparência pelo nível do item (1..25).
static func tier_of(level: int) -> int:
	var t := 1
	for k in TIER_KEYS:
		if level >= int(k):
			t = int(k)
	return t

## Família e nível de um id, pelas definições ou, sem elas, pelo padrão "<família>_t<N>[_sufixo]".
static func parse(def_id: String, defs := {}) -> Dictionary:
	var src: Dictionary = defs if not defs.is_empty() else items
	if src.has(def_id):
		var d: Dictionary = src[def_id]
		return {"family": str(d.get("family", "")), "level": int(d.get("level", 1)), "rarity": str(d.get("rarity", "common"))}
	var i := def_id.rfind("_t")
	while i > 0:
		var rest := def_id.substr(i + 2)
		var num := rest.get_slice("_", 0)
		if num.is_valid_int():
			var lvl := int(num)
			var rar := "unique" if lvl == 20 else ("uncommon" if rest.ends_with("_u") else "common")
			return {"family": def_id.substr(0, i), "level": lvl, "rarity": rar}
		i = def_id.rfind("_t", i - 1)
	return {"family": def_id, "level": 1, "rarity": "common"}

## É o id de um item (e não o nome de uma família)?
static func is_item_id(s: String) -> bool:
	return items.has(s) or s.rfind("_t") > 0

static func family_of(s: String) -> String:
	if s == "" or not is_item_id(s):
		return s
	return str(parse(s)["family"])

## A skin do item: dicionário com as cores (Color), orn (Array), sil (Dictionary), family, tier, rarity, id, style.
static func of(def_id: String, defs := {}) -> Dictionary:
	if defs.is_empty() and _memo.has(def_id):
		return _memo[def_id]
	var info := parse(def_id, defs)
	var fam: String = info["family"]
	var lvl: int = info["level"]
	var s := {}
	var set_id := set_for(fam, lvl)
	var uniq := lvl == 20 and (SPECIAL.has(def_id) or set_id != "")
	var base: Dictionary = SETS[set_id] if set_id != "" else (MERIDIAN if uniq else TIERS[tier_of(lvl)])
	for k in base.keys():
		s[k] = base[k]
	var tier := 20 if uniq else tier_of(lvl)
	var fo: Dictionary = FAMILY.get(fam, {}).get(tier, {})
	for k in fo.keys():
		s[k] = fo[k]
	var sp: Dictionary = SPECIAL.get(def_id, {})
	for k in sp.keys():
		s[k] = sp[k]
	var out := {}
	for k in s.keys():
		var v = s[k]
		out[k] = Color(v) if v is String and str(v).begins_with("#") else v
	out["orn"] = (s["orn"] as Array).duplicate()
	out["sil"] = (s["sil"] as Dictionary).duplicate()
	out["family"] = fam
	out["tier"] = tier
	out["rarity"] = info["rarity"]
	out["id"] = def_id
	out["style"] = str(sp.get("style", ""))
	out["set"] = set_id
	if defs.is_empty():
		_memo[def_id] = out
	return out

## A mesma skin com o refino: +1..+3 clareiam o metal (o resto vem do material: borda e brilho; Gear.vc_mat).
static func with_enh(s: Dictionary, enh: int) -> Dictionary:
	if enh <= 0:
		return s
	var o := s.duplicate()
	var k := 0.06 * mini(enh, 3) + 0.02 * maxi(0, enh - 3)
	for c in ["metal", "metal_dark", "edge"]:
		o[c] = (s[c] as Color).lerp(Color(1, 1, 1), k)
	o["enh"] = enh
	return o

static func has(s: Dictionary, orn: String) -> bool:
	return (s.get("orn", []) as Array).has(orn)
