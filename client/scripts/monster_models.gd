extends "res://scripts/rig.gd"
## Monstros com modelos animados de autores livres (D214), em client/assets/monsters/ (LICENCA.txt e
## docs/CREDITOS.md dizem de quem é cada um): bichos da Quaternius e do OpenGameArt, autômatos, cavaleiros e
## espectros da KayKit. Cada monstro de data/monsters.json aponta para um modelo, um tamanho, uma cor e, se for o
## caso, uma arma na mão. O material é pintado (shaders/monster_paint, monster_spirit) com contorno fino. Os
## estados que o cliente já usa (parado, andando, golpe, preparo, susto, queda) seguem a interface de rig.gd e
## tocam as animações do modelo; os bonecos da KayKit dividem as animações de dois arquivos (Rig_Large e
## Rig_Medium), carregadas uma vez. As peças paradas da prova e a Trava da Comporta também saem daqui (piece()).

const DIR := "res://assets/monsters/"
const PAINT := preload("res://shaders/monster_paint.gdshader")
const SPIRIT := preload("res://shaders/monster_spirit.gdshader")
const OUTLINE := preload("res://shaders/monster_outline.gdshader")

## modelo → [arquivo, base e altura (na unidade do arquivo, parado), esqueleto KayKit ("", "large", "medium"), giro].
const MODELS := {
	"rat": ["rat", 0.0, 2.29, "", 0.0], "wolf": ["wolf", 0.0, 2.68, "", 0.0], "fox": ["fox", 0.0, 2.67, "", 0.0],
	"frog": ["frog", -0.02, 1.47, "", 0.0], "snake": ["snake", 0.0, 3.11, "", 0.0], "spider": ["spider", 0.0, 1.93, "", 0.0],
	"stego": ["stego", -0.11, 10.5, "", 0.0], "croc": ["croc", -0.066, 1.284, "", 0.0], "boar": ["boar", -1.035, 2.122, "", PI],
	"mole": ["mole", -0.019, 1.41, "", 0.0], "roach": ["roach", 0.0, 0.427, "", 0.0], "larva": ["larva", 0.0, 0.57, "", 0.0],
	"limule": ["limule", 0.0, 1.26, "", 0.0], "dredge": ["dredge", -0.6, 11.0, "", 0.0], "bat": ["bat", -0.2, 2.2, "", PI], "eagle": ["eagle", -1.5, 3.4, "", 0.0],
	"eyedrone": ["eyedrone", -0.504, 0.994, "", 0.0], "quadshell": ["quadshell", 0.0, 1.326, "", 0.0], "trilobite": ["trilobite", 0.0, 2.389, "", 0.0],
	"george": ["mech_george", 0.0, 6.455, "", 0.0], "leela": ["mech_leela", 0.0, 5.213, "", 0.0], "mike": ["mech_mike", 0.0, 5.287, "", 0.0], "stan": ["mech_stan", 0.0, 6.412, "", 0.0],
	"clanker": ["kk_clanker", 0.0, 3.79, "large", 0.0], "4gtn": ["kk_4gtn", 0.0, 4.156, "large", 0.0], "forgotten": ["kk_4gtn_forgotten", 0.0, 4.156, "large", 0.0],
	"golem": ["kk_frostgolem", 0.0, 4.16, "large", 0.0], "knight": ["kk_blackknight", 0.0, 4.691, "large", 0.0],
	"robot_one": ["kk_robot_one", 0.0, 2.175, "medium", 0.0], "robot_two": ["kk_robot_two", 0.0, 2.405, "medium", 0.0],
	"necromancer": ["kk_necromancer", 0.0, 2.437, "medium", 0.0], "sk_rogue": ["kk_skeleton_rogue", 0.0, 2.308, "medium", 0.0], "sk_mage": ["kk_skeleton_mage", 0.0, 2.63, "medium", 0.0],
}

## monstro → modelo (m), altura base em metros (h), cor (t) e quanto dela entra (a). Opcionais: r/l = peça na mão
## direita/esquerda [arquivo, escala], atk = golpe, fly = altura do voo (m), gain = clareia a textura, glow = cor
## acesa, ember = brasa nas partes escuras, met = metal, ghost = espectro, parts = cor de cada material do modelo.
const MONSTERS := {
	# Estrada Velha
	"furrow_rat": {"m": "rat", "h": 0.62, "t": Color("#b07a4c"), "a": 0.85, "gain": 2.6, "parts": {"Pink": Color("#eeb09a")}},
	"ember_beetle": {"m": "roach", "h": 0.72, "t": Color("#d8552c"), "a": 0.75, "gain": 1.7, "glow": Color("#ff8a2a"), "ember": 0.35},
	"rust_hound": {"m": "wolf", "h": 1.08, "t": Color("#9a5236"), "a": 0.95, "gain": 1.7, "parts": {"Main_Light": Color("#d9ab7c"), "Eyes_Black": Color("#ffd35a"), "Nose": Color("#33232b")}},
	"ballast_lizard": {"m": "stego", "h": 1.05, "t": Color("#7fa05a"), "a": 0.85, "gain": 2.6, "thin": ["Brown"], "parts": {"DarkBrown": Color("#4f8a86"), "LightBrown": Color("#e6d9a0")}},
	"ash_boar": {"m": "boar", "h": 0.98, "t": Color("#a08a80"), "a": 0.75, "gain": 2.2},
	"cracked_foreman": {"m": "clanker", "h": 1.5, "t": Color("#b9764a"), "a": 0.4, "gain": 0.95, "met": 0.6, "r": ["w_axe", 1.0], "atk": "slash", "glow": Color("#ff9a3a")},
	# Várzea
	"pump_toad": {"m": "frog", "h": 0.78, "t": Color("#6fb36a"), "a": 0.35, "gain": 1.35, "parts": {"Yellow": Color("#f0dc8a")}},
	"silt_eel": {"m": "snake", "h": 0.98, "t": Color("#5f9c94"), "a": 0.4, "gain": 1.1},
	"errant_valve": {"m": "eyedrone", "h": 0.85, "t": Color("#d8a24a"), "a": 0.8, "gain": 1.6, "met": 1.0, "fly": 0.8, "glow": Color("#7fe0ff")},
	"rust_heron": {"m": "eagle", "h": 0.95, "t": Color("#c9764a"), "a": 0.0, "fly": 1.0, "parts": {"Wings": Color("#c06a44"), "Head": Color("#f0e2c4"), "Beak": Color("#e8a83a"), "Claws": Color("#d8963a")}},
	"boiling_leech": {"m": "limule", "h": 0.42, "t": Color("#b8283c"), "a": 0.95, "gain": 1.0, "met": 0.8, "glow": Color("#ff6a3a")},
	"master_pump": {"m": "mike", "h": 1.45, "t": Color("#d0793a"), "a": 0.6, "gain": 1.3, "met": 0.8, "glow": Color("#ffb14a")},
	# Fábrica
	"digger_automaton": {"m": "stan", "h": 1.5, "t": Color("#dca63e"), "a": 0.65, "gain": 1.3, "met": 0.6, "glow": Color("#ffd87a")},
	"gear_rat": {"m": "rat", "h": 0.7, "t": Color("#8fa6b4"), "a": 0.9, "gain": 2.8, "met": 1.0, "parts": {"Pink": Color("#e0a648")}},
	"blind_welder": {"m": "robot_two", "h": 1.45, "t": Color("#8f8fa8"), "a": 0.5, "gain": 1.25, "met": 0.6, "atk": "cast", "glow": Color("#7ad8ff")},
	"belt_blade": {"m": "quadshell", "h": 0.85, "t": Color("#8fb0b8"), "a": 0.65, "gain": 1.5, "met": 1.0, "glow": Color("#ff7a4a")},
	"shift_supervisor": {"m": "george", "h": 1.6, "t": Color("#4f86a8"), "a": 0.55, "gain": 1.3, "met": 0.8, "glow": Color("#ffd35a")},
	# Galerias do Eco
	"echo_bat": {"m": "bat", "h": 0.42, "t": Color("#8a6cb8"), "a": 0.85, "gain": 3.6, "fly": 1.25},
	"thermal_larva": {"m": "larva", "h": 0.72, "t": Color("#f0a040"), "a": 0.75, "gain": 1.6, "glow": Color("#ff8a2a"), "ember": 0.6},
	"echoer": {"m": "sk_rogue", "h": 1.5, "t": Color("#3f9ad8"), "ghost": true, "glow": Color("#a8e6ff"), "gain": 1.6, "atk": "slash"},
	"gallery_guardian": {"m": "knight", "h": 1.6, "t": Color("#b8894a"), "a": 0.75, "gain": 2.4, "met": 1.0, "r": ["w_sword", 1.0], "l": ["w_shield", 1.0], "atk": "slash"},
	"conduit_spider": {"m": "spider", "h": 0.72, "t": Color("#6a62a0"), "a": 0.9, "gain": 3.0, "parts": {"Material.001": Color("#f0a83a")}},
	"echo_mother": {"m": "necromancer", "h": 1.6, "t": Color("#7a58d0"), "ghost": true, "glow": Color("#d8b8ff"), "gain": 1.8, "atk": "cast"},
	# Comporta / Última Eclusa
	"gate_watcher": {"m": "leela", "h": 1.45, "t": Color("#5f9a8a"), "a": 0.6, "gain": 1.3, "met": 0.8, "glow": Color("#ffe07a")},
	"living_dredge": {"m": "dredge", "h": 1.95, "t": Color("#4a8f8c"), "a": 0.0, "met": 1.0, "parts": {"Orange plastic": Color("#4f9c94"), "Metal grid": Color("#d8a04a"), "Black rubber": Color("#5b5170")}},
	"pressure_slag": {"m": "golem", "h": 1.5, "t": Color("#6a4a5c"), "a": 0.95, "gain": 0.7, "glow": Color("#ff6a1c"), "hot": 1.3, "ember": 0.5, "atk": "smash"},
	"custodian_shard": {"m": "4gtn", "h": 1.55, "t": Color("#6fae98"), "a": 0.9, "gain": 0.75, "met": 0.8, "glow": Color("#8ff0d0"), "atk": "smash"},
	"lock_custodian": {"m": "4gtn", "h": 4.6, "t": Color("#d99a34"), "a": 0.92, "gain": 0.72, "met": 1.0, "glow": Color("#ffb83a"), "atk": "slam"},
	# A Cava Primeira
	"cistern_salamander": {"m": "croc", "h": 0.5, "t": Color("#e8743a"), "a": 0.8, "gain": 1.8, "glow": Color("#ff9a3a")},
	"bronze_bellringer": {"m": "clanker", "h": 1.6, "t": Color("#d8953a"), "a": 0.85, "gain": 1.25, "met": 1.0, "r": ["w_mace", 1.0], "l": ["bell", 0.16], "atk": "slash", "glow": Color("#ffe08a")},
	"buried_voice": {"m": "sk_mage", "h": 1.5, "t": Color("#3fb58a"), "ghost": true, "glow": Color("#b8ffd8"), "gain": 1.6, "atk": "cast"},
	"basalt_mole": {"m": "mole", "h": 0.95, "t": Color("#6f6a8c"), "a": 0.8, "gain": 1.8, "glow": Color("#ff9a5a")},
	"deep_sealer": {"m": "forgotten", "h": 1.65, "t": Color("#5aa0a0"), "a": 0.35, "gain": 1.25, "met": 0.5, "glow": Color("#7ff0ff"), "atk": "slam"},
	# prova de classe
	"trial_construct": {"m": "robot_one", "h": 1.5, "t": Color("#b8b0c8"), "a": 0.4, "gain": 1.2, "met": 0.6, "atk": "punch"},
	"trial_sentinel": {"m": "knight", "h": 1.6, "t": Color("#6f8fc0"), "a": 0.75, "gain": 2.4, "met": 1.0, "l": ["w_shield", 1.0], "atk": "punch"},
	"trial_archer": {"m": "robot_two", "h": 1.5, "t": Color("#b89a5a"), "a": 0.6, "gain": 1.25, "met": 0.5, "r": ["w_crossbow", 1.0], "atk": "shoot"},
	"trial_spark": {"m": "fox", "h": 0.95, "t": Color("#f07a24"), "ghost": true, "glow": Color("#ffd870"), "gain": 2.6},
	"trial_runner": {"m": "leela", "h": 1.35, "t": Color("#4fb0b0"), "a": 0.65, "gain": 1.35, "met": 0.6},
}

const ATTACK_LEN := 0.55   # golpe (s): a mordida/patada de cada modelo é tocada neste tempo
static var _mats := {}
static var _libs := {}     # "large"/"medium" → AnimationLibrary dividida

var ap: AnimationPlayer = null
var anim := {}             # estado → nome da animação
var _cur := ""
var _base_y := 0.0
var _death_len := 0.7
var _fly := 0.0

static func _inst(file: String) -> Node3D:
	var path := DIR + file + ".glb"
	if not ResourceLoader.exists(path):
		return null
	var ps = load(path)
	return (ps as PackedScene).instantiate() if ps is PackedScene else null

## Monta o monstro com o modelo dele, ou null (sem mapeamento ou arquivo faltando: art.gd usa o visual antigo).
static func build(def: Dictionary) -> Node3D:
	var id: String = def.get("id", "")
	if not MONSTERS.has(id):
		return null
	var c: Dictionary = MONSTERS[id]
	var m: Array = MODELS[c["m"]]
	var model := _inst(m[0])
	if model == null:
		return null
	var rank: String = def.get("rank", "normal")
	var fam: String = def.get("family", "beast")
	var h: float = float(c["h"]) * (1.0 + float(def.get("level", 1)) * 0.012)
	if rank == "elite":
		h *= 1.42
	elif rank == "boss":
		h = float(c["h"])
	var root = load("res://scripts/monster_models.gd").new()
	root.name = "Monster"
	var body := Node3D.new()
	body.name = "Body"
	root.add_child(body)
	root.body = body
	root.family = "beetle" if id == "ember_beetle" else fam
	root.size = h
	body.add_child(model)
	var k := h / float(m[2])
	model.scale = Vector3.ONE * k
	model.rotation.y = float(m[4])
	root._fly = float(c.get("fly", 0.0))
	model.position.y = -float(m[1]) * k + root._fly
	_paint(model, id, c, rank, h)
	for side in ["r", "l"]:
		if c.has(side):
			_hold(model, side, c, id, rank, h)
	var top: float = h + root._fly
	root.set_meta("top", top * 0.92)
	root.set_meta("label_y", maxf(1.5, top * 1.08 + 0.4))
	var aps := model.find_children("*", "AnimationPlayer", true, false)
	if m[3] != "":
		root.ap = AnimationPlayer.new()
		model.add_child(root.ap)
		root.ap.add_animation_library("", _shared(m[3]))
	elif not aps.is_empty():
		root.ap = aps[0]
	root._map_anims(str(c.get("atk", "attack")))
	return root

## Animações dos bonecos da KayKit: juntas numa biblioteca só por esqueleto, carregada uma vez.
static func _shared(rig: String) -> AnimationLibrary:
	if _libs.has(rig):
		return _libs[rig]
	var lib := AnimationLibrary.new()
	for part in ["general", "movementbasic", "combatmelee"] + (["combatranged"] if rig == "medium" else []):
		var n := _inst("kk_anim_%s_%s" % [rig, part])
		if n == null:
			continue
		for p in n.find_children("*", "AnimationPlayer", true, false):
			for a in (p as AnimationPlayer).get_animation_list():
				if not lib.has_animation(a):
					lib.add_animation(a, (p as AnimationPlayer).get_animation(a))
		n.free()
	_libs[rig] = lib
	return lib

## Peça na mão: presa ao osso handslot.r / handslot.l do boneco.
static func _hold(model: Node3D, side: String, c: Dictionary, id: String, rank: String, h: float) -> void:
	var w := _inst(c[side][0])
	var sks := model.find_children("*", "Skeleton3D", true, false)
	if w == null or sks.is_empty():
		return
	var sk: Skeleton3D = sks[0]
	var bi := sk.find_bone("handslot." + side)
	if bi < 0:
		bi = sk.find_bone("handslot_" + side)
	if bi < 0:
		w.free()
		return
	var at := BoneAttachment3D.new()
	sk.add_child(at)
	at.bone_name = sk.get_bone_name(bi)
	at.add_child(w)
	w.scale = Vector3.ONE * float(c[side][1])
	if c[side][0] == "bell":
		_center(w)
		w.position.y = -0.35
	_paint(w, id + "|" + str(c[side][0]), c, rank, h)

## Material pintado de cada superfície (um por monstro e material, dividido entre as cópias), com o contorno.
static func _paint(model: Node3D, id: String, c: Dictionary, rank: String, h: float) -> void:
	var ghost: bool = c.get("ghost", false)
	for n in model.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.mesh == null:
			continue
		if ghost:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for i in mi.mesh.get_surface_count():
			var src = mi.mesh.surface_get_material(i)
			var nm: String = src.resource_name if src != null else ""
			var ck := "%s|%s|%s" % [id, nm, rank]
			if not _mats.has(ck):
				_mats[ck] = _material(src as BaseMaterial3D, nm, c, rank, ghost, h)
			mi.set_surface_override_material(i, _mats[ck])

static func _material(src: BaseMaterial3D, nm: String, c: Dictionary, rank: String, ghost: bool, h: float) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = SPIRIT if ghost else PAINT
	var tex: Texture2D = src.albedo_texture if src != null else null
	var col: Color = src.albedo_color if src != null else Color.WHITE
	var parts: Dictionary = c.get("parts", {})
	var own := parts.has(nm)
	mat.set_shader_parameter("albedo_tex", tex)
	mat.set_shader_parameter("base", parts[nm] if own else col)
	mat.set_shader_parameter("tint", c["t"])
	mat.set_shader_parameter("gain", 1.0 if own else float(c.get("gain", 1.0)))
	if c.has("glow"):
		mat.set_shader_parameter("glow", c["glow"])
	if ghost:
		mat.set_shader_parameter("fade_h", h * 0.45)
		mat.set_shader_parameter("smoke_tex", load("res://assets/fx/smoke_07.png"))
		return mat
	mat.set_shader_parameter("recolor", 0.0 if own else float(c.get("a", 0.5)))
	mat.set_shader_parameter("metal", float(c.get("met", 0.0)))
	mat.set_shader_parameter("hot", float(c.get("hot", 0.0)))
	mat.set_shader_parameter("ember", 0.0 if own else float(c.get("ember", 0.0)))
	if src != null and src.emission_enabled and (src.emission_texture != null or nm.to_lower().contains("glow")):
		mat.set_shader_parameter("glow_tex", src.emission_texture if src.emission_texture != null else _white())
		mat.set_shader_parameter("glow_level", 1.6)
	if rank != "normal":
		# elite e chefe: borda dourada mais forte
		mat.set_shader_parameter("rim", Color("#ffd27a"))
		mat.set_shader_parameter("rim_level", 0.85)
	if nm in (c.get("thin", []) as Array):
		# lâminas de uma face só (as placas do lagarto): dos dois lados e sem contorno
		if _two_sided == null:
			_two_sided = Shader.new()
			_two_sided.code = PAINT.code.replace("cull_back", "cull_disabled")
		mat.shader = _two_sided
		return mat
	var o := ShaderMaterial.new()
	o.shader = OUTLINE
	if rank != "normal":
		o.set_shader_parameter("line", Color("#5a3510"))
		o.set_shader_parameter("width", 2.1)
	mat.next_pass = o
	return mat

static var _two_sided: Shader = null
static var _white_tex: Texture2D = null
static func _white() -> Texture2D:
	if _white_tex == null:
		var im := Image.create(2, 2, false, Image.FORMAT_RGB8)
		im.fill(Color.WHITE)
		_white_tex = ImageTexture.create_from_image(im)
	return _white_tex

## Peças paradas (prova de classe e a Trava da Comporta), com modelos prontos. Metadados: "armor"/"cracks" no
## pilar (com e sem blindagem) e "glow" no sino aceso, como world.gd espera. null = sem modelo.
static func piece(kind: String) -> Node3D:
	var root := Node3D.new()
	var ok := false
	match kind:
		"pillar":
			var armor := _part(root, "p_pillar_decorated", "armor", Color("#d0a050"), 1.0, {"met": 1.0, "a": 0.5, "gain": 1.3})
			var bare := _part(root, "p_pillar", "bare", Color("#c86a4a"), 1.0, {"a": 0.6, "gain": 1.3, "ember": 0.7, "glow": Color("#ff7a2a")})
			ok = armor != null and bare != null
			if ok:
				bare.visible = false
				root.set_meta("armor", armor)
				root.set_meta("cracks", bare)
		"dummy":
			ok = _part(root, "p_dummy_base", "dummy", Color("#e0b060"), 0.95, {"a": 0.45, "gain": 1.1}) != null
		"target":
			ok = _part(root, "p_target_stand_b", "target", Color("#e0b060"), 1.0, {"a": 0.25, "gain": 1.1}) != null
		"bell":
			var base := _part(root, "p_pillar", "bell_base", Color("#b8a890"), 0.3, {"a": 0.5, "gain": 1.2})
			var bell := _part(root, "bell", "bell", Color("#dc9c3e"), 0.24, {"a": 1.0, "met": 1.0, "gain": 0.55})
			ok = base != null and bell != null
			if ok:
				bell.position.y = 1.2 + 2.342 * 0.24
				var glow := Node3D.new()
				glow.name = "Glow"
				root.add_child(glow)
				var halo := MeshInstance3D.new()
				var q := QuadMesh.new()
				q.size = Vector2.ONE * 2.6
				halo.mesh = q
				var hm := StandardMaterial3D.new()
				hm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
				hm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				hm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
				hm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
				hm.albedo_texture = load("res://assets/fx/light_02.png")
				hm.albedo_color = Color(1.0, 0.7, 0.28, 0.55)
				halo.material_override = hm
				halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				halo.position.y = 1.75
				glow.add_child(halo)
				var li := OmniLight3D.new()
				li.light_color = Color("#ffc860")
				li.omni_range = 4.0
				li.position = Vector3(0, 2.0, 0.9)
				glow.add_child(li)
				root.set_meta("glow", glow)
		"gate_lock":
			ok = _part(root, "p_wall_gated", "gate_lock", Color("#d8a04a"), 0.6, {"a": 0.55, "met": 0.8, "gain": 1.3}, "elite") != null
			root.set_meta("top", 2.3)
			root.set_meta("label_y", 2.9)
	if not ok:
		root.free()
		return null
	return root

## Centra a peça no eixo (o sino do pacote vem fora da origem).
static func _center(n: Node3D) -> void:
	var bb := AABB()
	var first := true
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var t := Transform3D.IDENTITY
		var p: Node = mi
		while p != null and p != n:
			t = (p as Node3D).transform * t
			p = p.get_parent()
		var b: AABB = t * (mi as MeshInstance3D).get_aabb()
		bb = b if first else bb.merge(b)
		first = false
	var c := bb.get_center() * n.scale
	n.position += Vector3(-c.x, 0.0, -c.z)

static func _part(root: Node3D, file: String, id: String, tint: Color, k: float, c: Dictionary, rank := "normal") -> Node3D:
	var n := _inst(file)
	if n == null:
		return null
	c["t"] = tint
	n.scale = Vector3.ONE * k
	_center(n)
	_paint(n, "piece_" + id, c, rank, 1.0)
	root.add_child(n)
	return n

func _map_anims(atk: String) -> void:
	if ap == null:
		return
	var has := func(keys: Array) -> String:
		for kk in keys:
			if ap.has_animation(kk):
				return kk
		return ""
	anim["idle"] = has.call(["idle", "walk"] if _fly < 1.0 or not ap.has_animation("walk") else ["walk"])
	anim["walk"] = has.call(["walk", "idle"])
	anim["run"] = has.call(["run"])
	anim["attack"] = has.call([atk, "attack"])
	anim["hurt"] = has.call(["hit"])
	anim["death"] = has.call(["death"])
	for st in ["idle", "walk", "run"]:
		if anim[st] != "":
			ap.get_animation(anim[st]).loop_mode = Animation.LOOP_LINEAR
	for st in ["attack", "hurt", "death"]:
		if anim[st] != "" and anim[st] != anim["idle"]:
			ap.get_animation(anim[st]).loop_mode = Animation.LOOP_NONE
	if anim["death"] != "":
		_death_len = clampf(ap.get_animation(anim["death"]).length, 0.6, 1.1)
	_play("idle")

func _play(st: String, blend := 0.15, spd := 1.0) -> void:
	if ap == null or anim.get(st, "") == "":
		return
	if _cur == st and ap.is_playing():
		ap.speed_scale = spd
		return
	_cur = st
	ap.play(anim[st], blend)
	ap.speed_scale = spd

func _ready() -> void:
	_t = randf() * TAU
	if body:
		_base_y = body.position.y
	if ap != null and anim.get("idle", "") != "":
		# cada um começa num ponto diferente do ciclo (um bando não respira junto)
		ap.seek(randf() * ap.get_animation(anim["idle"]).length, true)

func contact_in() -> float:
	if _attack < 0.0:
		return 0.0
	return maxf(0.0, 0.5 * ATTACK_LEN - _attack)

func play_hurt() -> void:
	_hurt = 0.0
	if _attack < 0.0 and _death < 0.0 and anim.get("hurt", "") != "":
		_cur = ""
		_play("hurt", 0.05, 1.6)

func death_seconds() -> float:
	return 0.7 if family == "spirit" else _death_len

func _process(delta: float) -> void:
	if _death >= 0.0:
		if not debug_freeze:
			_death += delta
		_pose_death()
		return
	_t += delta
	var sk := _stop_k()
	var sc := maxf(0.2, scale.x) * maxf(0.3, size)
	var v := speed / maxf(0.2, scale.x)
	if _attack >= 0.0:
		_attack += delta * sk
		if _cur != "attack" and anim.get("attack", "") != "":
			_cur = ""
			_play("attack", 0.06, ap.get_animation(anim["attack"]).length / ATTACK_LEN)
		if ap != null:
			ap.speed_scale = (ap.get_animation(anim["attack"]).length / ATTACK_LEN if anim.get("attack", "") != "" else 1.0) * sk
		if anim.get("attack", "") == "" and body:
			body.position.z = sin(clampf(_attack / ATTACK_LEN, 0.0, 1.0) * PI) * 0.18 * size
		if _attack >= ATTACK_LEN:
			_attack = -1.0
			_cur = ""
			if body:
				body.position.z = 0.0
	elif _hurt >= 0.0 and _cur == "hurt":
		_hurt += delta * sk
		if ap != null:
			ap.speed_scale = 1.6 * sk
		if _hurt > 0.45:
			_hurt = -1.0
			_cur = ""
	else:
		if _hurt >= 0.0:
			_hurt += delta * sk
			if _hurt > 0.35:
				_hurt = -1.0
		if v > 0.15 and anim.get("walk", "") != anim.get("idle", ""):
			# passo acompanha a velocidade real (no tamanho do modelo), sem patinar demais; rápido, corre
			if anim.get("run", "") != "" and v > 2.6 * maxf(0.6, size):
				_play("run", 0.2, clampf(speed / (3.2 * sc), 0.7, 1.8))
			else:
				_play("walk", 0.2, clampf(speed / (1.1 * sc), 0.6, 2.2))
		elif v > 0.15:
			_play("walk", 0.2, 1.5)
		else:
			# sem animação de parado (javali): a passada para no lugar e só o corpo respira
			_play("idle", 0.25, 0.0 if _fly <= 0.0 and anim.get("idle", "") == "walk" else 1.0)
	# susto (sem animação própria) e preparo do golpe avisado: o corpo inteiro recua e treme
	var hurt := 0.0
	if _hurt >= 0.0 and _cur != "hurt":
		hurt = smoothstep(0.0, 0.07, _hurt) * (1.0 - smoothstep(0.07, 0.35, _hurt))
	if body:
		body.rotation.x = -0.25 * hurt
		body.rotation.z = 0.0
		if _fly > 0.0:
			body.position.y = _base_y + sin(_t * 1.7) * 0.07
		body.scale = Vector3(1.0 + 0.08 * hurt, 1.0 - 0.1 * hurt + 0.012 * sin(_t * 2.2), 1.0 + 0.08 * hurt)
	if _windup >= 0.0:
		_windup += delta
		var w := clampf(_windup / _windup_len, 0.0, 1.0)
		if body:
			body.rotation.x -= 0.3 * smoothstep(0.0, 0.3, w)
			body.rotation.z += sin(_t * 38.0) * 0.05 * w
		if w >= 1.0:
			_windup = -1.0
			play_attack()

## Quem voa cai no chão enquanto morre.
## Queda: a animação de morte do modelo no tempo da queda (death_seconds); sem ela, tomba de lado.
## Espírito encolhe girando e some subindo, como antes.
func _pose_death() -> void:
	var t := _death
	if ap != null and anim.get("death", "") != "":
		if _cur != "death":
			_cur = "death"
			ap.play(anim["death"], 0.0)
		ap.speed_scale = 0.0
		var alen := ap.get_animation(anim["death"]).length
		ap.seek(clampf(t / maxf(0.1, death_seconds()), 0.0, 1.0) * alen * (0.999 if family != "spirit" else 0.6), true)
	elif body:
		var u := clampf(t / 0.42, 0.0, 1.0)
		body.rotation = Vector3(0.0, 0.0, _death_side * 1.45 * u * u)
	if _fly > 0.0 and body:
		var f := clampf(t / 0.5, 0.0, 1.0)
		body.position.y = _base_y - (_fly - 0.25 * size) * f * f
	if family == "spirit" and body:
		var k := smoothstep(0.0, 0.7, t)
		body.scale = Vector3.ONE * maxf(0.02, 1.0 - k * k)
		body.position.y = _base_y + 0.9 * size * k
		body.rotation = Vector3(0.0, 5.0 * k, 0.0)
