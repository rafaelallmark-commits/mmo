extends RefCounted
## Corpos dos personagens e dos moradores: Universal Base Characters e Modular Character Outfits de Quaternius (CC0),
## montados num GLB por corpo (tools/personagens/montar_corpos.py) com a cabeça, as mãos, os cabelos e todas as peças
## das roupas no mesmo esqueleto. build() instancia o corpo, deixa só as peças pedidas e pinta cada uma com a luz de
## toon_tex.gdshader; os materiais são compartilhados entre personagens iguais.
##
## Receita (dicionário): "body" ("homem"/"mulher"), "parts" (nomes de PARTS), "hair" (nome de HAIR ou ""), "beard",
## "skin" (cor multiplicada na textura clara), "dark" (usa a textura de pele escura), "hair_color", e por roupa as cores
## das três regiões da textura: "ranger" e "peasant" = [pano, segundo pano, couro, metal/linho].

const DIR := "res://assets/characters/heroes/"
const TOON_TEX := preload("res://shaders/toon_tex.gdshader")
const TOON_TEX_2S := preload("res://shaders/toon_tex_2s.gdshader")
const Skins := preload("res://scripts/skins.gd")
const OUTLINE := preload("res://shaders/outline.gdshader")

## Nome curto da peça -> nome da malha (sem o "M_"; a comparação ignora maiúsculas e o plural do arquivo feminino).
const PARTS := {
	"r_body": "Ranger_Body", "r_belts": "Ranger_Body_Belts", "r_arms": "Ranger_Arms", "r_bracers": "Ranger_Arms_Bracer",
	"r_legs": "Ranger_Legs", "r_boots": "Ranger_Feet_Boots", "r_knees": "Ranger_Feet_KneePads", "r_hood": "Ranger_Head_Hood",
	"r_pauldron": "Ranger_Acc_Pauldron", "p_body": "Peasant_Body", "p_arms": "Peasant_Arms", "p_legs": "Peasant_Legs", "p_feet": "Peasant_Feet",
	"r_pauldron_r": "Ranger_Acc_PauldronR", "k_hat": "Kit_Hat", "k_helm": "Kit_Helmet", "k_cape": "Kit_Cape", "k_robe": "Kit_Robe", "k_skirt": "Kit_Skirt",
}
## Peça -> grupo de cores da receita (cada uma pode ter o seu; sem ele, usa o da roupa).
const PALETTES := {"Kit_Hat": "hat", "Kit_Helmet": "helm", "Kit_Cape": "cape", "Kit_Robe": "robe", "Kit_Skirt": "robe", "Ranger_Head_Hood": "hood",
	"Ranger_Acc_Pauldron": "plate", "Ranger_Acc_Pauldrons": "plate", "Ranger_Acc_PauldronR": "plate", "Ranger_Arms_Bracer": "bracers", "Ranger_Feet_Boots": "boots",
	"Ranger_Feet_KneePads": "boots", "Ranger_Feet_Kneepads": "boots", "Peasant_Feet": "boots"}
const HAIR := {"long": "Hair_Long", "buns": "Hair_Buns", "buzz_f": "Hair_BuzzedFemale", "buzz": "Hair_Buzzed", "parted": "Hair_SimpleParted"}

## Cada classe: corpo, cabelo, tipo de armadura de quando não veste nada ("heavy", "light", "robe") e o que é sempre dela.
const CLASSES := {
	"breaker": {"body": "homem", "hair": "buzz", "beard": true, "skin": Color(1.0, 0.93, 0.88), "kind": "heavy", "hair_color": Color("#9a4a24"),
		"a": Color("#b5502a"), "b": Color("#d9b070"), "c": Color("#7a4526"), "metal": Color(1.0, 0.86, 0.68)},
	"bastion": {"body": "homem", "hair": "parted", "beard": true, "skin": Color(1.0, 0.97, 0.94), "kind": "heavy", "hair_color": Color("#c79a52"),
		"a": Color("#b07a2e"), "b": Color("#6b5a48"), "c": Color("#8a6030"), "metal": Color(1.0, 0.82, 0.5)},
	"pikeman": {"body": "homem", "hair": "parted", "beard": false, "dark": true, "skin": Color(1.0, 0.98, 0.95), "kind": "heavy", "hair_color": Color("#3a2c30"),
		"a": Color("#4a6a94"), "b": Color("#8f949e"), "c": Color("#5d6478"), "metal": Color(0.86, 0.94, 1.08), "extra": ["k_cape"], "cape": Color("#a3353a")},
	"warden": {"body": "homem", "hair": "parted", "beard": false, "skin": Color(1.0, 0.95, 0.9), "kind": "light", "hair_color": Color("#a05a30"),
		"a": Color("#5c8a3a"), "b": Color("#cdb98a"), "c": Color("#80522e"), "metal": Color(1.0, 1.0, 0.9), "extra": ["k_cape"], "cape": Color("#3f6b3c")},
	"dawnshield": {"body": "mulher", "hair": "buns", "skin": Color(1.05, 1.0, 0.96), "kind": "heavy", "hair_color": Color("#e8b850"),
		"a": Color("#e6d6ae"), "b": Color("#c9a45c"), "c": Color("#c08a38"), "metal": Color(1.12, 0.92, 0.56), "extra": ["k_cape"], "cape": Color("#d9a83c")},
	"windwalker": {"body": "mulher", "hair": "buzz_f", "dark": true, "skin": Color(1.05, 1.0, 0.95), "kind": "light", "hair_color": Color("#e8e4ea"),
		"a": Color("#3f9ea6"), "b": Color("#dcd6c4"), "c": Color("#7a5a48"), "metal": Color(0.9, 1.05, 1.05), "extra": ["k_skirt"], "skirt": Color("#2f8790")},
	"veilsinger": {"body": "mulher", "hair": "long", "skin": Color(1.08, 1.02, 1.02), "kind": "robe", "hair_color": Color("#6a4a96"),
		"a": Color("#a68fd6"), "b": Color("#e6ddee"), "c": Color("#7a5a9a"), "metal": Color(1.1, 1.0, 1.1), "extra": ["k_cape"], "cape": Color("#ded4ea")},
	"emberweaver": {"body": "homem", "hair": "", "beard": true, "skin": Color(1.0, 0.95, 0.9), "kind": "robe", "hair_color": Color("#d9782e"),
		"a": Color("#b23a2e"), "b": Color("#e8c890"), "c": Color("#7a3a26"), "metal": Color(1.15, 0.9, 0.5), "extra": ["k_hat"], "hat": Color("#a83028")},
}

## A receita de um personagem de classe. skins: o que veste, por parte ("head", "body", "hands", "feet": dicionário de
## Skins.of); w(faixa): quanto a cor do item puxa a da classe (Skins.TINT). Sem item numa parte, o visual da classe.
static func class_recipe(class_id: String, skins := {}, base := {}) -> Dictionary:
	var k: Dictionary = CLASSES.get(class_id, CLASSES["breaker"]).duplicate()
	k.merge(base, true)
	var r := {"body": k["body"], "hair": k["hair"], "beard": k.get("beard", false), "skin": k["skin"], "dark": k.get("dark", false), "hair_color": k["hair_color"]}
	var parts: Array = (k.get("extra", []) as Array).duplicate()
	var bs: Dictionary = skins.get("body", {})
	var hs: Dictionary = skins.get("head", {})
	var gs: Dictionary = skins.get("hands", {})
	var fs: Dictionary = skins.get("feet", {})
	var a: Color = k["a"]
	var b: Color = k["b"]
	var c: Color = k["c"]
	var metal: Color = k["metal"]
	var kind := _kind(bs, str(k["kind"]))
	var tier := int(bs.get("tier", 1))
	var w := float(Skins.TINT.get(tier, 0.6)) * 0.8 if not bs.is_empty() else 0.0
	if not bs.is_empty():
		a = a.lerp(Skins.body_tint(bs), w)
		b = b.lerp(bs.get("cloth", b), w * 0.6)
		c = c.lerp(bs["leather"], w)
		metal = _metal(bs, metal, w)
	if kind == "robe":
		parts.append_array(["p_body", "k_robe"])
		parts.append_array(["p_arms"] if k["body"] == "mulher" else ["r_arms", "r_bracers"])
	else:
		parts.append_array(["r_body", "r_belts", "r_arms", "r_legs"])
		if kind == "heavy":
			# cota: a túnica acolchoada fica da cor do metal, com ombreiras dos dois lados
			parts.append_array(["r_pauldron", "r_pauldron_r"])
			c = c.lerp(Color(0.56, 0.57, 0.62) * metal, 0.45)
		elif tier >= 9:
			parts.append("r_pauldron")
	var hands_kind := _kind(gs, kind)
	if hands_kind != "robe" and kind != "robe":
		parts.append("r_bracers")
	var feet_kind := _kind(fs, kind)
	if feet_kind == "robe" and kind != "robe":
		parts.append("p_feet")
	else:
		parts.append("r_boots")
		if feet_kind == "heavy":
			parts.append("r_knees")
	if not hs.is_empty():
		match _kind(hs, kind):
			"heavy":
				parts.append("k_helm")
				r["hair"] = ""
			"light":
				parts.append("r_hood")
				r["hair"] = ""
	elif class_id == "warden":
		parts.append("r_hood")
		r["hair"] = ""
	if "k_hat" in parts:
		r["hair"] = ""
	r["parts"] = parts
	r["ranger"] = [a, b, c, metal]
	r["peasant"] = [a, b, c, metal]
	r["plate"] = [a, b, c, metal * 1.05]
	r["robe"] = [(k.get("skirt", a) as Color).lerp(a, w), b, c, metal]
	var cape: Color = k.get("cape", a)
	r["cape"] = [cape.lerp((bs.get("cloth", cape) as Color), w * 0.7), b, c, metal]
	var hat: Color = k.get("hat", a)
	r["hat"] = [hat.lerp(hs.get("cloth", hat), _w(hs)), b, c, metal]
	r["helm"] = [a, b, c, _metal(hs, metal, maxf(0.35, _w(hs)))]
	r["hood"] = [a.lerp(hs.get("cloth", a), _w(hs) * 0.7), b, c.lerp(hs.get("leather", c), _w(hs)), metal]
	r["bracers"] = [a, b, c.lerp(gs.get("leather", c), _w(gs)), _metal(gs, metal, _w(gs))]
	r["boots"] = [a, b, c.lerp(fs.get("leather", c), _w(fs)).darkened(0.12), _metal(fs, metal, _w(fs))]
	# conjunto completo do Custódio: a capa do conjunto em quem não tem uma
	var full := str(bs.get("set", ""))
	if full != "" and str(hs.get("set", "")) == full and str(gs.get("set", "")) == full and str(fs.get("set", "")) == full:
		if not "k_cape" in parts:
			parts.append("k_cape")
		r["cape"] = [bs.get("cloth", cape), bs.get("trim", b), c, metal]
	return r

const HAIR_COLORS := [Color("#5a3a28"), Color("#8a5430"), Color("#c99a52"), Color("#3a2c30"), Color("#a8a4a8"), Color("#a04a2a"), Color("#e0c078"), Color("#6a4a3a")]

## Morador: corpo, roupa e cabelo sorteados pela semente; as cores vêm de look ("outfit", "trim") ou do sorteio.
static func villager_recipe(sex: String, look := {}, seed := 0) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var fem := sex == "mulher"
	var a: Color = look.get("outfit", Color.from_hsv(rng.randf(), 0.42, 0.72))
	var b: Color = (look.get("trim", Color("#d8c49a")) as Color).lerp(Color("#e2d3b0"), 0.55)
	var c := Color("#7a5236").lerp(Color("#5c4634"), rng.randf())
	var r := {"body": sex, "skin": Color(1.0, 0.98, 0.95).lerp(Color(1.04, 0.94, 0.86), rng.randf()), "dark": rng.randf() < 0.35,
		"hair": (["long", "buns", "buzz_f", "long", "parted"] if fem else ["parted", "buzz", "parted", "long", ""])[rng.randi() % 5],
		"beard": not fem and rng.randf() < 0.5, "hair_color": look.get("hair", HAIR_COLORS[rng.randi() % HAIR_COLORS.size()]),
		"parts": ["p_body", "p_arms", "p_legs", "p_feet"], "peasant": [a, b, c, Color(1, 0.95, 0.85)], "ranger": [a, b, c, Color(1, 0.95, 0.85)]}
	if fem and rng.randf() < 0.6:
		r["parts"].append("k_skirt" if rng.randf() < 0.4 else "k_robe")
		r["robe"] = [a.lerp(b, 0.15), b, c, Color.WHITE]
	return r

static func _kind(s: Dictionary, fallback: String) -> String:
	return Skins.armor_kind(str(s.get("family", ""))) if not s.is_empty() else fallback

static func _w(s: Dictionary) -> float:
	return float(Skins.TINT.get(int(s.get("tier", 1)), 0.6)) if not s.is_empty() else 0.0

## O metal da textura é cinza-claro: vira a cor do metal do item como tinta multiplicada (clareada, para não apagar).
static func _metal(s: Dictionary, base: Color, w: float) -> Color:
	if s.is_empty():
		return base
	var m: Color = (s["metal"] as Color).lightened(0.12)
	return base.lerp(Color(m.r * 1.5, m.g * 1.5, m.b * 1.5), w)

static var _scenes := {}
static var _requested := {}
static var _mats := {}
static var _tex := {}

static func available() -> bool:
	return ResourceLoader.exists(DIR + "homem.glb") and ResourceLoader.exists(DIR + "mulher.glb")

## Pede os corpos em segundo plano (ao abrir a tela de personagens), para não travar um quadro no meio do jogo.
static func preload_models() -> void:
	for b in ["homem", "mulher"]:
		var path: String = DIR + b + ".glb"
		if _scenes.has(path) or _requested.has(path) or not ResourceLoader.exists(path):
			continue
		if ResourceLoader.load_threaded_request(path) == OK:
			_requested[path] = true

static func scene(body: String) -> PackedScene:
	var path := DIR + body + ".glb"
	if not _scenes.has(path):
		var ps: PackedScene = null
		if _requested.has(path):
			_requested.erase(path)
			ps = ResourceLoader.load_threaded_get(path) as PackedScene
		_scenes[path] = ps if ps != null else load(path)
	return _scenes[path]

static func tex(name: String) -> Texture2D:
	if not _tex.has(name):
		_tex[name] = load(DIR + name)
	return _tex[name]

static func _same(mesh_name: String, want: String) -> bool:
	return mesh_name.trim_prefix("M_").to_lower().trim_suffix("s") == want.to_lower().trim_suffix("s")

static func build(r: Dictionary) -> Node3D:
	var root: Node3D = scene(str(r.get("body", "homem"))).instantiate()
	dress(root, r)
	return root

## Veste (ou troca a roupa de) um corpo já instanciado: mostra só as peças da receita e aplica os materiais. As malhas
## escondidas ficam no esqueleto (não custam desenho) e voltam quando o equipamento muda.
static func dress(root: Node3D, r: Dictionary) -> void:
	var want := {}
	for p in r.get("parts", []):
		want[PARTS[p].to_lower().trim_suffix("s")] = true
	var hair: String = HAIR.get(str(r.get("hair", "")), "")
	for node in root.find_children("M_*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		var nm := String(mi.name).trim_prefix("M_")
		var show := true
		if nm.begins_with("Ranger") or nm.begins_with("Peasant") or nm.begins_with("Kit"):
			# debaixo da veste comprida só as botas aparecem
			show = want.has(nm.to_lower().trim_suffix("s")) and not (nm.ends_with("_Legs") and want.has("kit_robe"))
		elif nm == "Hair_Beard":
			show = bool(r.get("beard", false))
		elif nm.begins_with("Hair"):
			show = nm == hair
		elif nm == "Hands":
			# as mangas do batedor e as da camponesa já trazem a luva; só a do camponês (e o braço nu) usa a mão
			show = not (want.has("ranger_arm") or (want.has("peasant_arm") and str(r.get("body", "homem")) == "mulher"))
		mi.visible = show
		if show:
			mi.set_surface_override_material(0, material(nm, r))
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
			mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED

static func _outline(m: ShaderMaterial, w: float) -> void:
	var o := ShaderMaterial.new()
	o.shader = OUTLINE
	o.set_shader_parameter("thickness", w)
	m.next_pass = o

static func material(nm: String, r: Dictionary) -> ShaderMaterial:
	var fem := str(r.get("body", "homem")) == "mulher"
	var kind := nm.get_slice("_", 0)
	var cols: Array = r.get(PALETTES.get(nm, ""), r.get(kind.to_lower(), [])) if kind in ["Ranger", "Peasant", "Kit"] else []
	var skin: Color = r.get("skin", Color.WHITE)
	var dark := bool(r.get("dark", false))
	var hc: Color = r.get("hair_color", Color("#5a3a28"))
	var key := ""
	match kind:
		"Head", "Hands":
			key = "pele|%s|%s|%s" % [fem, dark, skin.to_html()]
		"Hair", "Eyebrows":
			key = "%s|%s" % [nm, hc.to_html()]
		"Eyes":
			key = "olhos|%s" % (r.get("eyes", Color.WHITE) as Color).to_html()
		_:
			key = kind
			for c in cols:
				key += "|" + (c as Color).to_html()
	if _mats.has(key):
		return _mats[key]
	var m := ShaderMaterial.new()
	m.shader = TOON_TEX
	match kind:
		"Head", "Hands":
			m.set_shader_parameter("albedo_tex", tex("pele_%s_%s.jpg" % ["mulher" if fem else "homem", "escura" if dark else "clara"]))
			m.set_shader_parameter("albedo", skin)
			# pele: sombra quente e clara (rosto limpo, sem manchas)
			m.set_shader_parameter("shade_tint", Color(0.86, 0.68, 0.80))
			m.set_shader_parameter("threshold", 0.36)
			m.set_shader_parameter("softness", 0.09)
			_outline(m, 0.004)
		"Hair", "Eyebrows":
			m.shader = TOON_TEX_2S if kind == "Hair" else TOON_TEX
			m.set_shader_parameter("albedo_tex", tex("cabelo_1.jpg" if nm in ["Hair_Buns", "Hair_Long", "Hair_SimpleParted"] else "cabelo_2.jpg"))
			m.set_shader_parameter("recolor_on", true)
			m.set_shader_parameter("recolor", hc)
			m.set_shader_parameter("ref_lum", 0.3)
			m.set_shader_parameter("softness", 0.08)
			if kind == "Hair":
				_outline(m, 0.004)
		"Eyes":
			m.set_shader_parameter("albedo_tex", tex("olhos.png"))
			m.set_shader_parameter("shade_tint", Color(0.9, 0.86, 0.95))
			m.set_shader_parameter("rim_strength", 0.0)
			m.set_shader_parameter("pop_rim", 0.0)
		_:
			m.set_shader_parameter("albedo_tex", tex(kind.to_lower() + ("_cor.png" if kind == "Kit" else "_cor.jpg")))
			m.set_shader_parameter("region_tex", tex(kind.to_lower() + "_regioes.png"))
			m.set_shader_parameter("regions_on", true)
			if kind == "Kit":
				m.shader = TOON_TEX_2S   # capa e saia são folhas abertas
			for i in mini(cols.size(), 4):
				m.set_shader_parameter(["region_a", "region_b", "region_c", "region_rest"][i], cols[i])
			_outline(m, 0.0045)
	_mats[key] = m
	return m
