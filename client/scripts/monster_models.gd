extends "res://scripts/rig.gd"
## Monstros com modelos animados de autores livres (D218), em client/assets/monsters/ (LICENCA.txt e
## docs/CREDITOS.md dizem de quem é cada um): bichos da Quaternius e do OpenGameArt, autômatos, cavaleiros e
## espectros da KayKit. Cada monstro de data/monsters.json aponta para um modelo, um tamanho, uma cor e, se for o
## caso, uma arma na mão. O material é pintado (shaders/monster_paint, monster_spirit) com contorno fino. Os
## estados que o cliente já usa (parado, andando, golpe, preparo, susto, queda) seguem a interface de rig.gd e
## tocam as animações do modelo; os bonecos da KayKit dividem as animações de dois arquivos (Rig_Large e
## Rig_Medium), carregadas uma vez. As peças paradas da prova e a Trava da Comporta também saem daqui (piece()).

const MM := preload("res://scripts/mundo_models.gd")
const DIR := "res://assets/monsters/"
const PAINT := preload("res://shaders/monster_paint.gdshader")
const SPIRIT := preload("res://shaders/monster_spirit.gdshader")
const OUTLINE := preload("res://shaders/monster_outline.gdshader")

## modelo → [arquivo, base e altura (na unidade do arquivo, parado), esqueleto KayKit ("", "large", "medium"), giro].
const MODELS := {
	"rat": ["rat", 0.0, 2.29, "", 0.0], "wolf": ["wolf", 0.0, 2.68, "", 0.0], "fox": ["fox", 0.0, 2.67, "", 0.0],
	"frog": ["frog", -0.02, 1.47, "", 0.0], "spider": ["spider", 0.0, 1.93, "", 0.0],
	"stego": ["stego", -0.11, 10.5, "", 0.0], "croc": ["croc", -0.066, 1.284, "", 0.0], "boar": ["boar", -1.035, 2.122, "", PI],
	"mole": ["mole", -0.019, 1.41, "", 0.0],
	
	"rat_patch": ["rat_patch", 0.0, 1.10, "", 0.0], "beetle_bot": ["beetle_bot", -0.065, 0.97, "", 0.0], "bee_bot": ["bee_bot", -0.42, 1.31, "", 0.0], "bat_gd": ["bat_gd", -0.35, 0.71, "", 0.0],
	"dragon": ["dragon", -0.314, 0.72, "", 0.0], "shellbug": ["shellbug", 0.0, 2.57, "", 0.0], "eel": ["eel", -0.069, 0.537, "", 0.0], "sucker": ["sucker", -0.412, 7.92, "", 0.0],
	"heron": ["heron", -0.42, 1.6, "", PI], "robo": ["robo_welder", 0.0, 0.0414, "", 0.0], "minecrab": ["minecrab", -0.037, 1.53, "", 0.0],
	"sk_golem": ["kk_skeleton_golem", 0.0, 4.23, "large", 0.0], "paladin": ["kk_paladin_with_helmet", 0.0, 2.39, "medium", 0.0],
	"eyedrone": ["eyedrone", -0.504, 0.994, "", 0.0], "quadshell": ["quadshell", 0.0, 1.326, "", 0.0],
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
	"furrow_rat": {"m": "rat_patch", "h": 0.95, "t": Color("#a884b0"), "a": 0.8, "gain": 2.9, "back": Color("#6a4a78", 0.6), "under": Color("#f6e2b8"), "accent": Color("#d88f84"), "parts": {"oeil": Color("#ffcf4a")}},
	"ember_beetle": {"m": "beetle_bot", "h": 0.62, "t": Color("#e0562c"), "a": 0.12, "gain": 1.05, "glow": Color("#ffb347"), "lit": ["Led"], "face": ["FaceMat"], "under": Color("#6a4a7a", 0.5), "back": Color("#ff8a3c", 0.45)},
	"rust_hound": {"m": "wolf", "h": 1.12, "t": Color("#a85a38"), "a": 0.95, "gain": 1.8, "back": Color("#5f3f4e", 0.8), "under": Color("#efc28a", 0.7), "focinho": 0.8, "pelo": 0.9, "parts": {"Main_Light": Color("#efcf9c"), "Eyes_Black": Color("#ffd35a"), "Nose": Color("#33232b")}},
	"ballast_lizard": {"m": "stego", "h": 1.12, "t": Color("#7fa85a"), "a": 0.85, "gain": 2.6, "under": Color("#f2e2ae", 0.9), "thin": ["Brown"], "parts": {"DarkBrown": Color("#3f8f86"), "LightBrown": Color("#f0dfa0"), "Brown": Color("#f0934a")}},
	"ash_boar": {"m": "boar", "h": 1.04, "t": Color("#8a6858"), "a": 0.8, "gain": 2.5, "under": Color("#c9a184", 0.6), "back": Color("#4a3a44", 0.85), "focinho": 0.9, "pelo": 1.0, "contraste": 0.25, "rosto": {"osso": "head", "olho": Vector3(0.105, 0.60, 0.575), "presa": Vector3(0.07, 0.42, 0.70)}},
	"cracked_foreman": {"m": "clanker", "h": 1.5, "t": Color("#c9743c"), "a": 0.55, "gain": 1.25, "met": 0.6, "accent": Color("#4f9ca0"), "under": Color("#6a4a68", 0.5), "r": ["w_axe", 1.0], "atk": "slash", "glow": Color("#ffb14a")},
	# Várzea
	"pump_toad": {"m": "frog", "h": 0.8, "t": Color("#f2b03c"), "a": 0.85, "gain": 1.6, "back": Color("#e0603a", 0.8), "under": Color("#fff0b8", 0.85), "parts": {"Yellow": Color("#fff0b0"), "Red": Color("#7a2f5c")}},
	"silt_eel": {"m": "eel", "h": 0.44, "sc": Vector3(1.05, 1.0, 0.42), "t": Color("#8a5cc8"), "a": 1.0, "gain": 5.0, "fly": 0.04, "back": Color("#b48af0", 0.6), "under": Color("#ffd98a", 0.9), "parts": {"belly": Color("#ffe09a"), "markings": Color("#ffa04a"), "eyes": Color("#fff06a"), "dark": Color("#3a1f4a")}},
	"errant_valve": {"m": "eyedrone", "h": 0.92, "t": Color("#d8a24a"), "a": 0.75, "gain": 1.7, "met": 1.0, "fly": 0.8, "under": Color("#3f7f8c", 0.75), "glow": Color("#7fe0ff")},
	"rust_heron": {"m": "heron", "h": 0.36, "t": Color("#c9764a"), "a": 0.0, "fly": 1.25, "back": Color("#7a4a5a", 0.35), "parts": {"Wings": Color("#cf7446"), "Head": Color("#f4ead2"), "Beak": Color("#f0b03a"), "Claws": Color("#e0903a")}},
	"boiling_leech": {"m": "sucker", "h": 1.0, "sc": Vector3(1.25, 1.0, 0.62), "t": Color("#e03450"), "a": 1.0, "gain": 1.5, "back": Color("#8a2460", 0.75), "under": Color("#ff9a5a", 0.6), "parts": {"belly": Color("#ff9a62"), "teeth": Color("#fff2c8"), "dark": Color("#4a1024"), "eyes": Color("#ffd04a")}},
	"master_pump": {"m": "mike", "h": 1.45, "t": Color("#d8732e"), "a": 0.7, "gain": 1.2, "met": 0.8, "accent": Color("#2f9aa0"), "under": Color("#5a3f6a", 0.5), "glow": Color("#ffb14a")},
	# Fábrica
	"digger_automaton": {"m": "stan", "h": 1.55, "t": Color("#ffd040"), "a": 0.85, "gain": 1.7, "met": 0.6, "accent": Color("#c8553a"), "under": Color("#5a5478", 0.55), "glow": Color("#ffd87a")},
	"gear_rat": {"m": "rat", "h": 0.76, "t": Color("#8fb0be"), "a": 0.9, "gain": 2.8, "met": 1.0, "back": Color("#d8903e", 0.9), "under": Color("#5a5a84", 0.6), "parts": {"Pink": Color("#f0b44a")}},
	"blind_welder": {"m": "robo", "h": 1.5, "t": Color("#58b8b0"), "a": 0.7, "gain": 1.3, "met": 0.5, "accent": Color("#58b8b0"), "back": Color("#c8f4e4", 0.35), "under": Color("#5a4a78", 0.4), "glow": Color("#8fe4ff")},
	"belt_blade": {"m": "quadshell", "h": 0.92, "t": Color("#9ac0c4"), "a": 0.5, "gain": 1.6, "met": 1.0, "back": Color("#d85a3a", 0.75), "under": Color("#4a4a70", 0.6), "glow": Color("#ff7a4a")},
	"shift_supervisor": {"m": "george", "h": 1.6, "t": Color("#4f8fc0"), "a": 0.35, "gain": 1.45, "met": 0.8, "accent": Color("#e8a03a"), "back": Color("#8fd0e0", 0.3), "under": Color("#44407a", 0.5), "glow": Color("#ffd35a")},
	# Galerias do Eco
	"echo_bat": {"m": "bat_gd", "h": 0.62, "t": Color("#f07ab8"), "a": 0.85, "gain": 1.2, "fly": 1.2, "back": Color("#ff9ac0", 0.5), "under": Color("#ffe0c8", 0.7), "accent": Color("#f08ac8")},
	"thermal_larva": {"m": "shellbug", "h": 0.8, "t": Color("#e88a30"), "a": 0.6, "gain": 1.5, "back": Color("#8a2f3c", 0.85), "under": Color("#ffe08a", 0.9), "accent": Color("#ffae3a"), "glow": Color("#ff8a2a"), "ember": 0.45, "brush": 0.4},
	"echoer": {"m": "sk_rogue", "h": 1.5, "t": Color("#3f9ad8"), "ghost": true, "glow": Color("#a8e6ff"), "gain": 1.6, "atk": "slash"},
	"gallery_guardian": {"m": "sk_golem", "h": 1.65, "t": Color("#b8894a"), "a": 0.55, "gain": 1.35, "met": 0.8, "accent": Color("#4a7fb0"), "back": Color("#f0cf8a", 0.4), "under": Color("#5a4468", 0.55), "r": ["w_sword", 1.0], "l": ["w_shield", 1.0], "atk": "slash", "glow": Color("#ffd35a")},
	"conduit_spider": {"m": "spider", "h": 0.8, "t": Color("#8fd860"), "a": 0.9, "gain": 3.4, "back": Color("#d8f07a", 0.8), "under": Color("#2f8a78", 0.6), "parts": {"Material.001": Color("#ff6a3a")}},
	"echo_mother": {"m": "necromancer", "h": 1.6, "t": Color("#7a58d0"), "ghost": true, "glow": Color("#d8b8ff"), "gain": 1.8, "atk": "cast"},
	# Comporta / Última Eclusa
	"gate_watcher": {"m": "leela", "h": 1.5, "t": Color("#5f8ae0"), "a": 0.7, "gain": 1.6, "met": 0.8, "accent": Color("#ffb84a"), "back": Color("#d0e4ff", 0.4), "under": Color("#3c4a74", 0.55), "glow": Color("#ffe07a")},
	"living_dredge": {"m": "minecrab", "h": 1.45, "t": Color("#4a9a98"), "a": 0.75, "gain": 1.7, "met": 0.8, "back": Color("#8fd8c8", 0.35), "parts": {"crab": Color("#f08a5a"), "crab.001": Color("#f08a5a"), "eyes": Color("#ffe04a")}, "keep": ["woodPlank"]},
	"pressure_slag": {"m": "golem", "h": 1.5, "t": Color("#6a4a5c"), "a": 0.95, "gain": 0.7, "glow": Color("#ff6a1c"), "hot": 1.3, "ember": 0.5, "atk": "smash"},
	"custodian_shard": {"m": "4gtn", "h": 1.55, "t": Color("#86a4ec"), "a": 0.8, "gain": 1.0, "met": 0.8, "back": Color("#e4f0ff", 0.4), "under": Color("#3f5a8a", 0.7), "accent": Color("#f0b84a"), "glow": Color("#8ff0d0"), "atk": "smash"},
	"lock_custodian": {"m": "4gtn", "h": 4.8, "t": Color("#e09a24"), "a": 0.85, "gain": 0.8, "met": 1.0, "back": Color("#ffd05a", 0.45), "under": Color("#7a3f5c", 0.75), "accent": Color("#3f9ab8"), "glow": Color("#7ff0ff"), "lev": 2.6, "atk": "slam"},
	# A Cava Primeira
	"cistern_salamander": {"m": "dragon", "h": 1.15, "sc": Vector3(1.0, 0.82, 1.12), "t": Color("#46d6cc"), "a": 1.0, "gain": 2.6, "back": Color("#8af4e0", 0.55), "under": Color("#fff0b0", 0.85), "accent": Color("#46d6cc"), "glow": Color("#38a8c0"), "ember": 0.2, "brush": 0.25},
	"bronze_bellringer": {"m": "paladin", "h": 1.65, "t": Color("#ffd05a"), "a": 0.65, "gain": 1.55, "met": 1.0, "accent": Color("#f0b040"), "back": Color("#fff0b0", 0.4), "under": Color("#3f5a8c", 0.5), "r": ["w_mace", 0.55], "l": ["bell", 0.1], "atk": "slash", "glow": Color("#ffe08a")},
	"buried_voice": {"m": "sk_mage", "h": 1.5, "t": Color("#3fb58a"), "ghost": true, "glow": Color("#b8ffd8"), "gain": 1.6, "atk": "cast"},
	"basalt_mole": {"m": "mole", "h": 0.98, "t": Color("#a8a4e4"), "a": 0.85, "gain": 2.8, "back": Color("#d0ccff", 0.55), "under": Color("#ffc8a8", 0.7), "glow": Color("#ff9a5a"), "brush": 0.3},
	"deep_sealer": {"m": "forgotten", "h": 1.65, "t": Color("#5aa0a0"), "a": 0.35, "gain": 1.25, "met": 0.5, "glow": Color("#7ff0ff"), "atk": "slam"},
	# prova de classe
	"trial_construct": {"m": "robot_one", "h": 1.5, "t": Color("#b8b0c8"), "a": 0.4, "gain": 1.2, "met": 0.6, "atk": "punch"},
	"trial_sentinel": {"m": "knight", "h": 1.6, "t": Color("#6f8fc0"), "a": 0.75, "gain": 2.4, "met": 1.0, "l": ["w_shield", 1.0], "atk": "punch"},
	"trial_archer": {"m": "robot_two", "h": 1.5, "t": Color("#b89a5a"), "a": 0.6, "gain": 1.25, "met": 0.5, "r": ["w_crossbow", 1.0], "atk": "shoot"},
	"trial_spark": {"m": "fox", "h": 0.95, "t": Color("#f07a24"), "ghost": true, "glow": Color("#ffd870"), "gain": 2.6},
	"trial_runner": {"m": "bee_bot", "h": 1.05, "t": Color("#f0b03a"), "a": 0.0, "gain": 1.05, "fly": 0.75, "glow": Color("#8fffc0"), "lit": ["Lights"], "face": ["FaceMat", "WingMat"]},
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
var _seals: Array = []
var _embers: CPUParticles3D = null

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
	# só o visual cresce (os raios e o alcance são do servidor): de longe a silhueta se lê melhor
	h *= 1.1
	if rank == "elite":
		h *= 1.45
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
	model.scale = Vector3(c.get("sc", Vector3.ONE)) * k
	model.rotation.y = float(m[4])
	root._fly = float(c.get("fly", 0.0))
	model.position.y = -float(m[1]) * k + root._fly
	_paint(model, id, c, rank, h)
	if c.has("rosto"):
		_rosto(model, c["rosto"])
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
	if rank != "normal":
		_seal(root, c, rank, h)
	return root

## Elite e chefe: um selo pintado aceso no chão, girando devagar, e brasas que sobem (peças do Particle Pack da Kenney).
static func _seal(root: Node3D, c: Dictionary, rank: String, h: float) -> void:
	var boss := rank == "boss"
	var tint: Color = c.get("glow", Color("#ffd27a"))
	var warm := tint.lerp(Color("#ffc85a"), 0.45)
	var r := h * (0.62 if boss else 0.72)
	for i in 2:
		var q := QuadMesh.new()
		q.size = Vector2.ONE * r * (2.5 if i == 0 else 1.9)
		var mi := MeshInstance3D.new()
		mi.name = "Seal%d" % i
		mi.mesh = q
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.albedo_texture = load("res://assets/fx/%s.png" % (["light_03", "magic_02"][i]))
		m.albedo_color = Color(warm.r, warm.g, warm.b, 0.24 if i == 0 else 0.8)
		m.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA
		m.distance_fade_min_distance = 60.0
		m.distance_fade_max_distance = 45.0
		mi.material_override = m
		mi.rotation.x = -PI / 2.0
		mi.position.y = 0.05 + i * 0.02
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mi)
		root._seals.append(mi)
	var p := CPUParticles3D.new()
	p.name = "Embers"
	p.amount = 22 if boss else 9
	p.lifetime = 2.2
	p.preprocess = 2.0
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	p.emission_ring_axis = Vector3.UP
	p.emission_ring_radius = r * 0.9
	p.emission_ring_inner_radius = r * 0.5
	p.emission_ring_height = 0.1
	p.direction = Vector3.UP
	p.spread = 12.0
	p.gravity = Vector3.ZERO
	p.initial_velocity_min = h * 0.18
	p.initial_velocity_max = h * 0.38
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.2
	var curve := Curve.new()
	curve.add_point(Vector2(0, 0)); curve.add_point(Vector2(0.25, 1)); curve.add_point(Vector2(1, 0))
	p.scale_amount_curve = curve
	var pq := QuadMesh.new()
	pq.size = Vector2.ONE * (0.34 if boss else 0.2)
	var pm := StandardMaterial3D.new()
	pm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	pm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	pm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	pm.albedo_texture = load("res://assets/fx/star_05.png")
	pm.albedo_color = Color(tint.r, tint.g, tint.b, 0.9)
	pq.material = pm
	p.mesh = pq
	p.visibility_range_end = 45.0
	root.add_child(p)
	root._embers = p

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
	if not ghost:
		_corpo_parado(model)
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

## Guarda em cada vértice o lugar e a normal do corpo parado (CUSTOM0/1, na altura do bicho = 1): a pincelada do
## shader segue o corpo em vez de escorregar nele, e os modelos sem UV ganham desenho de superfície.
static var _parados := {}
static func _corpo_parado(model: Node3D) -> void:
	var pecas := model.find_children("*", "MeshInstance3D", true, false).filter(func(x): return x.mesh is ArrayMesh and x.mesh.get_blend_shape_count() == 0)
	var feitas := pecas.all(func(x): return _parados.has(x.mesh))
	if feitas:
		for mi in pecas:
			mi.mesh = _parados[mi.mesh]
		return
	var pos := []
	var caixa := AABB()
	var primeira := true
	for mi in pecas:
		var xf := Transform3D(Basis(Vector3.UP, model.rotation.y), Vector3.ZERO) * _ate(mi, model)
		var sk := mi.get_node_or_null(mi.skeleton) as Skeleton3D
		if sk and mi.skin and mi.skin.get_bind_count() > 0:
			var osso: int = mi.skin.get_bind_bone(0)
			if osso < 0:
				osso = sk.find_bone(mi.skin.get_bind_name(0))
			if osso >= 0:
				xf = Transform3D(Basis(Vector3.UP, model.rotation.y), Vector3.ZERO) * _ate(sk, model) * sk.get_bone_global_rest(osso) * mi.skin.get_bind_pose(0)
		pos.append(xf)
		var b: AABB = xf * mi.mesh.get_aabb()
		caixa = b if primeira else caixa.merge(b)
		primeira = false
	var h := maxf(caixa.size.y, 1e-6)
	var meio := Vector3(caixa.get_center().x, caixa.position.y, caixa.get_center().z)
	for i in pecas.size():
		var velha: ArrayMesh = pecas[i].mesh
		if not _parados.has(velha):
			var nova := ArrayMesh.new()
			var xf: Transform3D = pos[i]
			var gira := xf.basis.orthonormalized()
			for s in velha.get_surface_count():
				var a := velha.surface_get_arrays(s)
				var vs: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
				var ns: PackedVector3Array = a[Mesh.ARRAY_NORMAL] if a[Mesh.ARRAY_NORMAL] != null else PackedVector3Array()
				var c0 := PackedFloat32Array()
				var c1 := PackedFloat32Array()
				for v in vs.size():
					var p := (xf * vs[v] - Vector3(caixa.get_center().x, caixa.position.y, caixa.get_center().z)) / h
					var q := gira * ns[v] if v < ns.size() else Vector3.UP
					c0.append_array([p.x, p.y, p.z])
					c1.append_array([q.x, q.y, q.z])
				a[Mesh.ARRAY_CUSTOM0] = c0
				a[Mesh.ARRAY_CUSTOM1] = c1
				var fl: int = (Mesh.ARRAY_CUSTOM_RGB_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT) | (Mesh.ARRAY_CUSTOM_RGB_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT)
				fl |= velha.surface_get_format(s) & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS
				nova.add_surface_from_arrays(velha.surface_get_primitive_type(s), a, [], {}, fl)
				nova.surface_set_material(s, velha.surface_get_material(s))
				nova.surface_set_name(s, velha.surface_get_name(s))
			nova.set_meta("caixa", [meio, h])
			_parados[velha] = nova
			_parados[nova] = nova
		pecas[i].mesh = _parados[velha]

## Olhos acesos e presas no osso da cabeça, para o bicho sem rosto na textura. Medidas na altura do bicho = 1.
static func _rosto(model: Node3D, r: Dictionary) -> void:
	var sks := model.find_children("*", "Skeleton3D", true, false)
	var pecas := model.find_children("*", "MeshInstance3D", true, false).filter(func(x): return x.mesh != null and x.mesh.has_meta("caixa"))
	if sks.is_empty() or pecas.is_empty():
		return
	var sk: Skeleton3D = sks[0]
	var cx: Array = pecas[0].mesh.get_meta("caixa")
	var osso := sk.find_bone(r["osso"])
	if osso < 0:
		return
	var liga := BoneAttachment3D.new()
	sk.add_child(liga)
	liga.bone_name = r["osso"]
	var volta := (Transform3D(Basis(Vector3.UP, model.rotation.y), Vector3.ZERO) * _ate(sk, model) * sk.get_bone_global_rest(osso)).affine_inverse()
	var para := volta * Transform3D(Basis.from_scale(Vector3.ONE * float(cx[1])), cx[0])
	for lado in [-1.0, 1.0]:
		var o: Vector3 = r["olho"]
		_peca_rosto(liga, para * Transform3D(Basis.from_scale(Vector3.ONE * 0.046), Vector3(o.x * lado, o.y, o.z)), SphereMesh.new(), Color("#2a1418"), 0.0)
		_peca_rosto(liga, para * Transform3D(Basis.from_scale(Vector3.ONE * 0.034), Vector3((o.x + 0.012) * lado, o.y + 0.004, o.z + 0.008)), SphereMesh.new(), Color("#ffb43a"), 1.0)
		var p: Vector3 = r["presa"]
		var de := Vector3(p.x * lado, p.y, p.z)
		for k in 2:
			var ate := de + (Vector3(0.045 * lado, 0.045, 0.03) if k == 0 else Vector3(0.008 * lado, 0.075, -0.004))
			var cone := CylinderMesh.new()
			cone.height = 1.0
			cone.bottom_radius = 0.022 if k == 0 else 0.016
			cone.top_radius = 0.016 if k == 0 else 0.002
			cone.radial_segments = 10
			var d := ate - de
			_peca_rosto(liga, para * Transform3D(Basis(Quaternion(Vector3.UP, d.normalized())) * Basis.from_scale(Vector3(1, d.length(), 1)), (de + ate) * 0.5), cone, Color("#f4e6c4"), 0.0)
			de = ate

static func _peca_rosto(pai: Node3D, xf: Transform3D, malha: Mesh, cor: Color, brilho: float) -> void:
	var m := ShaderMaterial.new()
	m.shader = PAINT
	m.set_shader_parameter("base", cor)
	m.set_shader_parameter("rim_level", 0.3)
	if brilho > 0.0:
		m.set_shader_parameter("glow", cor)
		m.set_shader_parameter("glow_tex", _white())
		m.set_shader_parameter("glow_level", brilho)
	var mi := MeshInstance3D.new()
	mi.mesh = malha
	mi.material_override = m
	mi.transform = xf
	pai.add_child(mi)

static func _ate(n: Node, raiz: Node) -> Transform3D:
	var xf := Transform3D.IDENTITY
	while n != null and n != raiz:
		if n is Node3D:
			xf = (n as Node3D).transform * xf
		n = n.get_parent()
	return xf

static func _material(src: BaseMaterial3D, nm: String, c: Dictionary, rank: String, ghost: bool, h: float) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = SPIRIT if ghost else PAINT
	var tex: Texture2D = src.albedo_texture if src != null else null
	var col: Color = src.albedo_color if src != null else Color.WHITE
	var parts: Dictionary = c.get("parts", {})
	var own := parts.has(nm)
	var keep: bool = nm in (c.get("keep", []) as Array)
	if nm in (c.get("face", []) as Array):
		# olhos e asas que o autor desenhou na textura de emissão: aqui são a cor da peça
		tex = src.emission_texture if src != null else null
		col = Color(0.95, 0.95, 0.92)
		keep = true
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
	mat.set_shader_parameter("recolor", 0.0 if own or keep else float(c.get("a", 0.5)))
	mat.set_shader_parameter("size_m", h)
	for k2 in ["under", "back", "accent", "marks"]:
		if c.has(k2) and not own and not keep:
			mat.set_shader_parameter(k2, c[k2])
	if float(c.get("brush", 0.0)) > 0.0:
		mat.set_shader_parameter("brush", float(c["brush"]))
		mat.set_shader_parameter("brush_tex", load("res://assets/fx/smoke_08.png"))
	mat.set_shader_parameter("usa_albedo", tex != null)
	mat.set_shader_parameter("contraste", float(c.get("contraste", 1.0)))
	if not keep and not (own and nm.to_lower().contains("ey")):
		var met := float(c.get("met", 0.0)) > 0.0
		mat.set_shader_parameter("pelo_tex", MM.tex("ferro.jpg" if met else str(c.get("pele", "chao_grama.jpg"))))
		mat.set_shader_parameter("pelo", float(c.get("pelo", 0.35 if met else 0.8)))
		mat.set_shader_parameter("pelo_esc", float(c.get("pelo_esc", 1.0)))
	mat.set_shader_parameter("focinho", float(c.get("focinho", 0.0)) if not own else 0.0)
	mat.set_shader_parameter("metal", float(c.get("met", 0.0)))
	mat.set_shader_parameter("hot", float(c.get("hot", 0.0)))
	mat.set_shader_parameter("ember", 0.0 if own else float(c.get("ember", 0.0)))
	if not c.has("face") and src != null and src.emission_enabled and (src.emission_texture != null or nm.to_lower().contains("glow")):
		mat.set_shader_parameter("glow_tex", src.emission_texture if src.emission_texture != null else _white())
		mat.set_shader_parameter("glow_level", float(c.get("lev", 1.8)))
	elif nm in (c.get("lit", []) as Array):
		mat.set_shader_parameter("glow_tex", _white())
		mat.set_shader_parameter("glow_level", 1.5)
	if rank != "normal":
		# elite e chefe: borda dourada mais forte
		mat.set_shader_parameter("rim", Color("#ffd27a"))
		mat.set_shader_parameter("rim_level", 0.8)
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
	if not _seals.is_empty():
		for i in _seals.size():
			_seals[i].rotation.y += delta * (0.25 if i == 0 else -0.35)
			_seals[i].visible = _death < 0.0
		_embers.emitting = _death < 0.0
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
