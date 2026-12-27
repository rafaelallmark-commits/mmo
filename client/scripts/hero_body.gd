extends RefCounted
## Corpos dos personagens e dos moradores: um visual autoral fixo por classe (e por morador), montado fora do jogo por
## tools/personagens/montar_herois.py a partir de modelos VRoid e de armaduras com licença aberta (LICENCA.txt ao lado
## dos arquivos). O jogador nunca escolhe cabelo, rosto ou roupa de VRoid: o equipamento só acrescenta peças nossas ou
## abertas (diadema, capa, arma, escudo) e tinge os panos e metais. build() instancia o modelo, dress() liga as peças e
## aplica os materiais, que são compartilhados entre personagens iguais.
##
## Receita (dicionário): "modelo" (arquivo de DIR), "partes" (peças opcionais ligadas), "tinta" ({"a","b","c": Color com
## a força no alfa}), "tinta_capa", "tinta_tiara", "cabelo" (Color; alfa 0 = o do modelo), "pele" (cor multiplicada),
## "cabeca" (moradores: outro arquivo de onde vêm o rosto e o cabelo) e "barba".

const DIR := "res://assets/characters/herois/"
const TOON_FACE := preload("res://shaders/toon_face.gdshader")
const TOON_HAIR := preload("res://shaders/toon_hair.gdshader")
const FACE_LINES := preload("res://shaders/face_lines.gdshader")
const TOON_TEX_2S := preload("res://shaders/toon_tex_2s.gdshader")
const Skins := preload("res://scripts/skins.gd")
const OUTLINE := preload("res://shaders/outline.gdshader")
const Dados := preload("res://scripts/herois_dados.gd")

## Cada classe: o modelo, o tipo de armadura do ofício, as peças que são sempre dela e o que cada região de tinta é
## ("pano", "pano2", "metal", "couro"), para a cor do equipamento cair no lugar certo.
const CLASSES := {
	"breaker": {"kind": "heavy", "regioes": {"a": "pano", "b": "metal"}},
	"bastion": {"kind": "heavy", "regioes": {"a": "pano", "b": "metal", "c": "couro"}},
	"pikeman": {"kind": "heavy", "regioes": {"a": "pano", "b": "pano2", "c": "metal"}},
	"warden": {"kind": "light", "regioes": {"a": "pano", "b": "pano2", "c": "couro"}},
	"dawnshield": {"kind": "heavy", "regioes": {"a": "pano2", "b": "pano", "c": "metal"}},
	"windwalker": {"kind": "light", "regioes": {"a": "pano", "b": "pano2", "c": "couro"}},
	"veilsinger": {"kind": "robe", "regioes": {"a": "pano", "b": "pano2"}},
	"emberweaver": {"kind": "robe", "regioes": {"a": "pano", "b": "pano2"}},
}
## Quanto da cor do equipamento entra na roupa: a classe continua reconhecível em qualquer faixa.
const FORCA := {"pano": 0.2, "pano2": 0.25, "metal": 0.6, "couro": 0.5}
## A partir desta faixa a peça de corpo acrescenta a capa.
const FAIXA_CAPA := 13

## A receita de um personagem de classe. skins: o que veste, por parte ("head", "body", "hands", "feet": dicionário de
## Skins.of). Sem item, o visual da classe como foi pintado. base: ajustes (mestres).
static func class_recipe(class_id: String, skins := {}, base := {}) -> Dictionary:
	var id := class_id if CLASSES.has(class_id) else "breaker"
	var k: Dictionary = CLASSES[id]
	var r := {"modelo": id, "partes": [], "tinta": {}}
	var bs: Dictionary = skins.get("body", {})
	var hs: Dictionary = skins.get("head", {})
	var gs: Dictionary = skins.get("hands", {})
	if not bs.is_empty():
		var w := float(Skins.TINT.get(int(bs.get("tier", 1)), 0.6))
		var cores := {"pano": Skins.body_tint(bs), "pano2": (bs["cloth"] as Color).lerp(bs["trim"], 0.35), "metal": bs["metal"], "couro": bs["leather"]}
		for g in k["regioes"]:
			var c: Color = cores[k["regioes"][g]]
			r["tinta"][g] = Color(c.r, c.g, c.b, w * float(FORCA[k["regioes"][g]]))
		if int(bs.get("tier", 1)) >= FAIXA_CAPA:
			r["partes"].append("capa")
			r["tinta_capa"] = Color(bs["cloth"], 0.2)
	# o metal também segue as luvas (manoplas), um pouco
	if not gs.is_empty() and k["regioes"].values().has("metal"):
		var g2: String = k["regioes"].find_key("metal")
		var m: Color = gs["metal"]
		var t: Color = r["tinta"].get(g2, Color(m, 0.0))
		var wg := float(Skins.TINT.get(int(gs.get("tier", 1)), 0.6)) * 0.25
		r["tinta"][g2] = Color(t.lerp(m, 0.3), minf(0.7, t.a + wg))
	if not hs.is_empty():
		r["partes"].append("tiara")
		var hk := Skins.armor_kind(str(hs.get("family", "")))
		r["tinta_tiara"] = Color(hs["metal"] if hk == "heavy" else (hs["leather"] if hk == "light" else hs["trim"]), 0.75)
	r.merge(base, true)
	return r

## Moradores: um corpo, uma cabeça, a cor do cabelo e das roupas, sorteados pela semente entre os de NPC_CORPOS. As cores
## vêm de look ("outfit", "trim") ou do sorteio.
const CORPOS := {"mulher": ["aldea", "dama", "viajante", "aldea"], "homem": ["campones", "fidalgo", "campones", "casaca"]}
const CABECAS := {"mulher": ["cab_lia", "cab_rosa", "cab_nina", "cab_clara", "cab_iris"], "homem": ["cab_tomas", "cab_davi", "cab_leo", "cab_nuno", "cab_velho", "cab_barbado"]}
const CABELOS := [Color("#5a3a28"), Color("#8a5430"), Color("#c99a52"), Color("#3a2c30"), Color("#a8a4a8"), Color("#a04a2a"), Color("#e0c078"), Color("#6a4a3a")]
const PANOS := [Color("#b8604a"), Color("#6f8f4e"), Color("#4f7f9a"), Color("#c99a48"), Color("#8a6a9a"), Color("#c07a86"), Color("#5a8f86"), Color("#a8785a")]

const CALCAS := [Color("#5a4634"), Color("#46506a"), Color("#6a5a3e"), Color("#44523e"), Color("#74503a"), Color("#4a4048")]

static func villager_recipe(sex: String, look := {}, seed := 0) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var fem := "mulher" if sex == "mulher" else "homem"
	var corpos: Array = CORPOS[fem]
	var cabs: Array = CABECAS[fem]
	var a: Color = look.get("outfit", PANOS[rng.randi() % PANOS.size()])
	var b: Color = PANOS[rng.randi() % PANOS.size()].lerp(Color("#e2d3b0"), 0.45)
	if not fem == "mulher":
		b = CALCAS[rng.randi() % CALCAS.size()]
	var hc: Color = look.get("hair", CABELOS[rng.randi() % CABELOS.size()])
	var tom := pele(rng.randf() * 0.85)
	return {"modelo": corpos[rng.randi() % corpos.size()], "cabeca": cabs[rng.randi() % cabs.size()], "partes": [],
		"tinta": {"a": Color(a.darkened(0.2), 0.85), "b": Color(b.darkened(0.2), 0.7), "c": pele_corpo(tom)}, "cabelo": Color(hc, 0.9), "pele": tom}

## Tom de pele (multiplica a pintura do rosto): 0 claro, 1 escuro.
static func pele(t: float) -> Color:
	return Color(1, 1, 1).lerp(Color(0.62, 0.43, 0.33), clampf(t, 0.0, 1.0))

## A tinta das mãos e dos braços do corpo que combina com o rosto.
static func pele_corpo(tom: Color) -> Color:
	return Color(0.98 * tom.r, 0.83 * tom.g, 0.74 * tom.b, 1.0)

# ---------------- arquivos ----------------
static var _scenes := {}
static var _requested := {}
static var _mats := {}
static var _tex := {}

static func available() -> bool:
	return ResourceLoader.exists(DIR + "bastion.glb") and ResourceLoader.exists(DIR + "bastion_corpo.res")

## Pede os modelos das classes em segundo plano (ao abrir a tela de personagens), para não travar um quadro no jogo.
static func preload_models() -> void:
	for b in CLASSES:
		for path in [DIR + b + ".glb", DIR + b + "_corpo.res"]:
			if _scenes.has(path) or _requested.has(path) or not ResourceLoader.exists(path):
				continue
			if ResourceLoader.load_threaded_request(path) == OK:
				_requested[path] = true

static func _load(path: String) -> Resource:
	if not _scenes.has(path):
		var r: Resource = null
		if _requested.has(path):
			_requested.erase(path)
			r = ResourceLoader.load_threaded_get(path)
		_scenes[path] = r if r != null else load(path)
	return _scenes[path]

static func scene(model: String) -> PackedScene:
	return _load(DIR + model + ".glb") as PackedScene

static func tex(name: String) -> Texture2D:
	return _load(DIR + name + ".res") as Texture2D

# ---------------- montagem ----------------
static func build(r: Dictionary) -> Node3D:
	var root: Node3D = scene(str(r["modelo"])).instantiate()
	var skel: Skeleton3D = root.find_children("*", "Skeleton3D", true, false)[0]
	if str(r.get("cabeca", "")) != "":
		_trocar_cabeca(skel, str(r["cabeca"]))
	dress(root, r)
	_molas(skel, r)
	return root

## Moradores: tira o rosto e o cabelo do corpo e põe os de outro modelo. Os ossos do jogo têm os mesmos eixos em todos;
## os do cabelo (molas) entram no esqueleto presos ao osso da cabeça.
static func _trocar_cabeca(skel: Skeleton3D, model: String) -> void:
	for mi in skel.find_children("H_*", "MeshInstance3D", true, false):
		var g := String(mi.name).trim_prefix("H_")
		if g.begins_with("rosto") or g.begins_with("cabelo"):
			mi.get_parent().remove_child(mi)
			mi.free()
	var src: Node3D = scene(model).instantiate()
	var s2: Skeleton3D = src.find_children("*", "Skeleton3D", true, false)[0]
	for i in s2.get_bone_count():
		var nm := s2.get_bone_name(i)
		if skel.find_bone(nm) < 0 and nm.begins_with("S"):
			var n := skel.add_bone(nm)
			skel.set_bone_parent(n, skel.find_bone(s2.get_bone_name(s2.get_bone_parent(i))))
			skel.set_bone_rest(n, s2.get_bone_rest(i))
			skel.reset_bone_pose(n)
	for mi in s2.find_children("H_*", "MeshInstance3D", true, false):
		var g := String(mi.name).trim_prefix("H_")
		if g.begins_with("rosto") or g.begins_with("cabelo"):
			mi.owner = null
			mi.get_parent().remove_child(mi)
			skel.add_child(mi)
			mi.skeleton = NodePath("..")
			mi.set_meta("de", model)
	src.free()

## Liga as peças da receita e aplica os materiais. As peças desligadas ficam no esqueleto (não custam desenho).
static func dress(root: Node3D, r: Dictionary) -> void:
	var partes: Array = r.get("partes", [])
	for node in root.find_children("H_*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		var nm := String(mi.name).trim_prefix("H_")
		var parte := nm.get_slice("_", 1) if nm.contains("_") else ""
		mi.visible = parte == "" or parte == "chapeu" or parte in partes
		if not mi.visible:
			continue
		mi.set_surface_override_material(0, material(str(mi.get_meta("de", r["modelo"])), nm.get_slice("_", 0), parte, r))
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		mi.extra_cull_margin = 0.5
	var sp := root.find_child("Molas", true, false)
	if sp != null and sp.get_meta("capa", false) != ("capa" in partes):
		var skel := sp.get_parent() as Skeleton3D
		skel.remove_child(sp)
		sp.free()
		_molas(skel, r)

static func _outline(m: ShaderMaterial, w: float, recuo: float, textura: String, tom: Color) -> void:
	var o := ShaderMaterial.new()
	o.shader = OUTLINE
	o.set_shader_parameter("recuo", recuo)
	o.set_shader_parameter("local_mix", 0.92)
	o.set_shader_parameter("local_tint", tom)
	o.set_shader_parameter("local_tex", tex(textura))
	o.set_shader_parameter("thickness", w)
	m.next_pass = o

## A tinta dos panos muda o matiz e mantém o claro-escuro da pintura (faixas claras não lavam o vermelho em rosa).
static func _mesmo_tom(c: Color, ref: float) -> Color:
	var l := c.srgb_to_linear()
	var k := pow(ref / maxf(l.r * 0.299 + l.g * 0.587 + l.b * 0.114, 0.02), 0.85)
	return Color(Color(l.r * k, l.g * k, l.b * k).linear_to_srgb(), c.a)

## grupo: "corpo", "rosto" ou "cabelo"; parte: peça opcional ("capa", "tiara", "chapeu").
static func material(model: String, grupo: String, parte: String, r: Dictionary) -> ShaderMaterial:
	var tinta := {}
	match parte:
		"capa":
			tinta = {"a": r.get("tinta_capa", Color(0, 0, 0, 0))}
		"tiara":
			tinta = {"c": r.get("tinta_tiara", Color(0, 0, 0, 0))}
		_:
			tinta = r.get("tinta", {}) if grupo == "corpo" else {}
	var pele: Color = r.get("pele", Color.WHITE) if grupo == "rosto" else Color.WHITE
	var hc: Color = r.get("cabelo", Color(0, 0, 0, 0)) if grupo == "cabelo" and parte == "" else Color(0, 0, 0, 0)
	var key := "%s|%s|%s|%s|%s" % [model, grupo, str(tinta), pele.to_html(), hc.to_html()]
	if _mats.has(key):
		return _mats[key]
	var d: Dictionary = Dados.DADOS.get(model, {})
	var m := ShaderMaterial.new()
	m.shader = TOON_FACE if grupo == "rosto" else (TOON_HAIR if grupo == "cabelo" and parte == "" else TOON_TEX_2S)
	m.set_shader_parameter("albedo_tex", tex(model + "_" + grupo))
	m.set_shader_parameter("alpha_cut", 0.4)
	match grupo:
		"rosto":
			# pele: sombra quente e clara, em faixa única; sobrancelhas e cílios voltam por cima da franja
			m.set_shader_parameter("albedo", pele)
			m.set_shader_parameter("shade_tint", Color(0.90, 0.69, 0.68))
			m.set_shader_parameter("threshold", 0.40)
			m.set_shader_parameter("softness", 0.05)
			m.set_shader_parameter("lit_level", 1.0)
			var tr := ShaderMaterial.new()
			tr.shader = FACE_LINES
			tr.set_shader_parameter("albedo_tex", tex(model + "_rosto"))
			tr.set_shader_parameter("albedo", pele)
			_outline(m, 0.0016, 0.012, model + "_rosto", pele)
			m.next_pass.next_pass = tr
		"cabelo":
			m.set_shader_parameter("softness", 0.09)
			m.set_shader_parameter("threshold", 0.36)
			if hc.a > 0.0:
				m.set_shader_parameter("recolor_on", true)
				m.set_shader_parameter("recolor", Color(hc.r, hc.g, hc.b).darkened(0.35 * smoothstep(0.55, 0.95, hc.get_luminance())))
				m.set_shader_parameter("recolor_mix", hc.a)
				m.set_shader_parameter("ref_lum", d.get("cabelo", 0.3))
			_outline(m, 0.0022, 0.045, model + "_cabelo", Color(hc, 1.0) if hc.a > 0.0 else Color.WHITE)
		_:
			m.set_shader_parameter("softness", 0.07)
			var tem := false
			for g in tinta:
				tem = tem or (tinta[g] as Color).a > 0.0
			if tem and ResourceLoader.exists(DIR + model + "_corpo_regioes.res"):
				m.set_shader_parameter("dye_on", true)
				m.set_shader_parameter("region_tex", tex(model + "_corpo_regioes"))
				m.set_shader_parameter("region_ref", d.get("ref", Vector3(0.3, 0.3, 0.3)))
				var ref: Vector3 = d.get("ref", Vector3(0.3, 0.3, 0.3))
				var panos: Dictionary = CLASSES[model]["regioes"] if CLASSES.has(model) else {}
				for g in ["a", "b", "c"]:
					var c: Color = tinta.get(g, Color(0, 0, 0, 0))
					if str(panos.get(g, "")).begins_with("pano"):
						c = _mesmo_tom(c, ref["abc".find(g)])
					m.set_shader_parameter("region_" + g, c)
			_outline(m, 0.0026, 0.012, model + "_corpo", Color.WHITE)
	_mats[key] = m
	return m

# ---------------- molas (cabelo, saia, capa, mangas) ----------------
## [rigidez, arrasto, gravidade, raio] por tipo de corrente.
const MOLAS := {"cabelo": [1.6, 0.42, 0.25, 0.018], "saia": [1.1, 0.5, 0.7, 0.03], "capa": [0.45, 0.45, 1.3, 0.11], "manga": [1.4, 0.5, 0.5, 0.02]}
## Cápsulas que as correntes não atravessam: [osso, osso seguinte, raio].
const CAPSULAS := [["thigh_l", "calf_l", 0.085], ["thigh_r", "calf_r", 0.085], ["calf_l", "foot_l", 0.065], ["calf_r", "foot_r", 0.065], ["pelvis", "spine_02", 0.115], ["spine_02", "neck_01", 0.115]]

static func _molas(skel: Skeleton3D, r: Dictionary) -> void:
	var com_capa: bool = "capa" in r.get("partes", [])
	var L := []
	var cab := str(r.get("cabeca", ""))
	for m in Dados.DADOS.get(str(r["modelo"]), {}).get("molas", []):
		if m[0] == "cabelo" and cab != "":
			continue
		if m[0] == "capa" and not com_capa and not str(r["modelo"]) in ["pikeman", "warden"]:
			continue
		L.append(m)
	if cab != "":
		for m in Dados.DADOS.get(cab, {}).get("molas", []):
			if m[0] == "cabelo":
				L.append(m)
	L = L.filter(func(m): return skel.find_bone(m[1]) >= 0 and skel.find_bone(m[2]) >= 0)
	if L.is_empty():
		return
	var s := SpringBoneSimulator3D.new()
	s.name = "Molas"
	s.set_meta("capa", com_capa)
	s.setting_count = L.size()
	for i in L.size():
		var p: Array = MOLAS[L[i][0]]
		s.set_root_bone_name(i, L[i][1])
		s.set_end_bone_name(i, L[i][2])
		s.set_extend_end_bone(i, true)
		s.set_end_bone_length(i, 0.06)
		s.set_end_bone_direction(i, SkeletonModifier3D.BONE_DIRECTION_FROM_PARENT)
		s.set_stiffness(i, p[0])
		s.set_drag(i, p[1])
		s.set_gravity(i, p[2])
		s.set_radius(i, 0.19 if L[i][0] == "capa" and CLASSES.get(r["modelo"], {}).get("kind", "") == "heavy" and r["modelo"] != "dawnshield" else p[3])
		s.set_enable_all_child_collisions(i, true)
	for c in CAPSULAS:
		var i0 := skel.find_bone(c[0])
		var i1 := skel.find_bone(c[1])
		if i0 < 0 or i1 < 0:
			continue
		var g0 := skel.get_bone_global_rest(i0)
		var v := g0.affine_inverse() * skel.get_bone_global_rest(i1).origin
		var k := SpringBoneCollisionCapsule3D.new()
		k.radius = c[2]
		k.height = v.length() + float(c[2]) * 2.0
		s.add_child(k)
		k.bone_name = c[0]
		k.position_offset = v * 0.5
		k.rotation_offset = Quaternion(Vector3.UP, v.normalized())
	skel.add_child(s)
