extends "res://scripts/rig.gd"
## Monstros com modelos 3D animados CC0 da Quaternius (D205): "Animated Monster Pack" e "Cute Animated
## Monsters" (OpenGameArt), em client/assets/monsters/. Cada monstro de data/monsters.json aponta para um
## modelo, uma cor (multiplica a textura/cor do modelo) e uma altura; a altura cresce com o nível e é maior em
## elite e chefe. Os estados que o cliente já usa (parado, andando, golpe, preparo, susto, queda) seguem a mesma
## interface de rig.gd e tocam as animações do modelo pelo AnimationPlayer. Sem modelo (ou arquivo faltando),
## art.gd monta o visual antigo por primitivas.

const DIR := "res://assets/monsters/"

## modelo → [arquivo, textura ("" = cores do próprio modelo), altura base (m), voa]
const MODELS := {
	"panda": ["Panda.fbx", "Panda_Texture.png", 0.75, false],
	"bee": ["Bee.fbx", "Bee_Texture.png", 0.7, true],
	"deer": ["Deer.fbx", "Deer_Texture.png", 0.95, false],
	"ydragon": ["YellowDragon.fbx", "YellowDragon_Texture.png", 0.85, true],
	"cthulhu": ["Cthulhu.fbx", "Cthulhu_Texture.png", 0.95, true],
	"crab": ["Crab.fbx", "Crab_Texture.png", 0.7, false],
	"yeti": ["Yeti.fbx", "Yeti_Texture.png", 1.25, false],
	"ghost": ["Ghost.fbx", "Ghost_Texture.png", 1.1, false],
	"demon": ["Demon.fbx", "Demon_Texture.png", 1.0, false],
	"skull": ["Skull.fbx", "Skull_Texture.png", 0.9, false],
	"cyclops": ["Cyclops.fbx", "Cyclops_Texture.png", 1.2, false],
	"alien": ["Alien.fbx", "Alien_Texture.png", 1.0, false],
	"alien_tall": ["Alien_Tall.fbx", "Alien_Tall_Texture.png", 1.3, false],
	"cbat": ["Bat.fbx", "Bat_Texture.png", 0.8, true],
	"bat": ["Lp_Bat.fbx", "", 0.9, true],
	"dragon": ["Lp_Dragon.fbx", "", 1.6, true],
	"skeleton": ["Lp_Skeleton.fbx", "", 1.55, false],
	"slime": ["Lp_Slime.fbx", "", 0.55, false],
}

## monstro → [modelo, cor]. Fora daqui (peças da prova, a Trava da Comporta): visual antigo.
const MONSTERS := {
	"furrow_rat": ["panda", Color("#9a7458")],
	"ember_beetle": ["bee", Color("#ff8a4a")],
	"rust_hound": ["deer", Color("#d07a4a")],
	"ballast_lizard": ["ydragon", Color("#9ab08a")],
	"ash_boar": ["panda", Color("#7a6e66")],
	"cracked_foreman": ["cyclops", Color("#a09890")],
	"pump_toad": ["slime", Color("#ffffff")],
	"silt_eel": ["cthulhu", Color("#c8c090")],
	"errant_valve": ["alien", Color("#e0c080")],
	"rust_heron": ["cbat", Color("#d0a080")],
	"boiling_leech": ["slime", Color("#ff5038")],
	"master_pump": ["alien_tall", Color("#e8b890")],
	"digger_automaton": ["cyclops", Color("#d8a850")],
	"gear_rat": ["panda", Color("#8a98a8")],
	"blind_welder": ["skeleton", Color("#a0a0a8")],
	"belt_blade": ["crab", Color("#b0bcc8")],
	"shift_supervisor": ["alien_tall", Color("#a0b0c8")],
	"echo_bat": ["bat", Color("#ffffff")],
	"thermal_larva": ["slime", Color("#ffb050")],
	"echoer": ["ghost", Color("#c8e4ff")],
	"gallery_guardian": ["yeti", Color("#b8b0a0")],
	"conduit_spider": ["crab", Color("#7a7a90")],
	"echo_mother": ["ghost", Color("#a888ff")],
	"gate_watcher": ["cyclops", Color("#c08848")],
	"living_dredge": ["cthulhu", Color("#e0b088")],
	"pressure_slag": ["demon", Color("#ffb080")],
	"custodian_shard": ["dragon", Color("#9a8060")],
	"lock_custodian": ["dragon", Color("#b07a40")],
	"cistern_salamander": ["ydragon", Color("#ff9a60")],
	"bronze_bellringer": ["alien_tall", Color("#f0d8a8")],
	"buried_voice": ["skull", Color("#d8d0c0")],
	"basalt_mole": ["yeti", Color("#8a8090")],
	"deep_sealer": ["yeti", Color("#6a8098")],
	"trial_construct": ["cyclops", Color("#a8a8b8")],
	"trial_sentinel": ["alien_tall", Color("#b8c0c8")],
	"trial_archer": ["skeleton", Color("#d8c8a8")],
	"trial_spark": ["ghost", Color("#ffe890")],
	"trial_runner": ["skeleton", Color("#a8b8c8")],
}

const ATTACK_LEN := 0.55   # golpe (s): a mordida/patada de cada modelo é tocada neste tempo
static var _mats := {}

var ap: AnimationPlayer = null
var anim := {}             # estado → nome da animação
var _cur := ""
var _base_y := 0.0
var _death_len := 0.7

## Monta o monstro com modelo CC0, ou null (sem mapeamento ou arquivo faltando: art.gd usa o visual antigo).
static func build(def: Dictionary) -> Node3D:
	var id: String = def.get("id", "")
	if not MONSTERS.has(id):
		return null
	var key: String = MONSTERS[id][0]
	var m: Array = MODELS[key]
	var path: String = DIR + m[0]
	if not ResourceLoader.exists(path):
		return null
	var ps = load(path)
	if not (ps is PackedScene):
		return null
	var model: Node3D = (ps as PackedScene).instantiate()
	var rank: String = def.get("rank", "normal")
	var fam: String = def.get("family", "beast")
	var lvl := float(def.get("level", 1))
	var h: float = float(m[2]) * (1.0 + lvl * 0.02)
	if rank == "elite":
		h *= 1.45
	elif rank == "boss":
		h = 4.6
	var root = load("res://scripts/monster_models.gd").new()
	root.name = "Monster"
	var body := Node3D.new()
	body.name = "Body"
	root.add_child(body)
	root.body = body
	root.family = "beetle" if id == "ember_beetle" else fam
	root.size = h
	body.add_child(model)
	_retint(model, key, MONSTERS[id][1], m[1], fam == "machine")
	# altura e chão: caixa do modelo na pose de repouso, medida a partir do nó raiz do modelo
	var bb := _bounds(model)
	var k := h / maxf(bb.size.y, 1e-4)
	model.scale = Vector3.ONE * k
	model.position.y = -bb.position.y * k + (0.25 * h if m[3] else 0.0)
	root.set_meta("top", h * 0.92 + (0.25 * h if m[3] else 0.0))
	root.set_meta("label_y", maxf(1.8, h * 1.15 + 0.5))
	root.ap = model.find_children("*", "AnimationPlayer", true, false)[0] if not model.find_children("*", "AnimationPlayer", true, false).is_empty() else null
	root._map_anims()
	return root

## Caixa (no espaço do nó raiz do modelo) das malhas na pose de repouso.
static func _bounds(model: Node3D) -> AABB:
	var out := AABB()
	var first := true
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		var t := _chain(m, model)
		# malha com esqueleto: o vértice vai pelo osso (pose de repouso × bind), não pelo nó da malha
		var sk := m.get_node_or_null(m.skeleton) as Skeleton3D
		if m.skin != null and sk != null and m.skin.get_bind_count() > 0:
			var bone := m.skin.get_bind_bone(0)
			if bone < 0:
				bone = sk.find_bone(m.skin.get_bind_name(0))
			if bone >= 0:
				t = _chain(sk, model) * sk.get_bone_global_rest(bone) * m.skin.get_bind_pose(0)
		var b: AABB = t * m.get_aabb()
		out = b if first else out.merge(b)
		first = false
	return out

static func _chain(n: Node, top: Node) -> Transform3D:
	var t := Transform3D.IDENTITY
	while n != null and n != top:
		if n is Node3D:
			t = (n as Node3D).transform * t
		n = n.get_parent()
	return t

## Cor do monstro: copia o material do modelo (uma vez por modelo+cor), põe a textura do pacote (o FBX
## não a traz junto) e multiplica pela cor; máquinas ficam um pouco metálicas.
static func _retint(model: Node3D, key: String, tint: Color, tex: String, metal: bool) -> void:
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		var mesh: Mesh = (mi as MeshInstance3D).mesh
		if mesh == null:
			continue
		for i in mesh.get_surface_count():
			var src = mesh.surface_get_material(i)
			var ck := "%s|%d|%s|%d" % [key, i, tint.to_html(), int(metal)]
			if not _mats.has(ck):
				var mat: StandardMaterial3D = (src as StandardMaterial3D).duplicate() if src is StandardMaterial3D else StandardMaterial3D.new()
				if tex != "" and ResourceLoader.exists(DIR + tex):
					mat.albedo_texture = load(DIR + tex)
				# com textura, a cor do pacote vem dela (a cor do material é só um cinza): a cor do monstro a
				# multiplica; sem textura (cores lisas), puxa a cor do modelo para a do monstro
				if mat.albedo_texture != null:
					mat.albedo_color = Color.WHITE.lerp(tint, 0.7)
				elif tint != Color.WHITE:
					var c0 := mat.albedo_color
					mat.albedo_color = c0 * tint * 1.2 if c0.get_luminance() > 0.35 else c0.lerp(tint, 0.35)
				# um pouco de luz própria (a textura/cor a 12 %): o lado na sombra não vira uma mancha escura
				mat.emission_enabled = true
				mat.emission = mat.albedo_color * 0.12
				if mat.albedo_texture != null:
					mat.emission_texture = mat.albedo_texture
					mat.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
					mat.emission = mat.albedo_color * 0.12
				mat.roughness = 0.55 if metal else 0.85
				mat.metallic = 0.35 if metal else 0.0
				mat.metallic_specular = 0.5
				_mats[ck] = mat
			(mi as MeshInstance3D).set_surface_override_material(i, _mats[ck])

func _map_anims() -> void:
	if ap == null:
		return
	var names := ap.get_animation_list()
	var pick := func(keys: Array) -> String:
		for kk in keys:
			for n in names:
				if String(n).get_slice("|", 1).to_lower() == String(kk).to_lower() or String(n).to_lower().ends_with("_" + String(kk).to_lower()):
					return n
		return ""
	anim["idle"] = pick.call(["Idle", "Flying"])
	anim["walk"] = pick.call(["Walk", "Running", "Flying"])
	anim["attack"] = pick.call(["Bite_Front", "Attack", "Bite_InPlace"])
	anim["hurt"] = pick.call(["HitRecieve", "Hit"])
	anim["death"] = pick.call(["Death"])
	for st in ["idle", "walk"]:
		if anim[st] != "":
			ap.get_animation(anim[st]).loop_mode = Animation.LOOP_LINEAR
	for st in ["attack", "hurt", "death"]:
		if anim[st] != "":
			ap.get_animation(anim[st]).loop_mode = Animation.LOOP_NONE
	if anim["death"] != "":
		_death_len = minf(1.0, ap.get_animation(anim["death"]).length)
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
			# passo acompanha a velocidade real (no tamanho do modelo), sem patinar demais
			_play("walk", 0.2, clampf(speed / (1.1 * sc), 0.6, 2.2))
		elif v > 0.15:
			_play("walk", 0.2, 1.5)
		else:
			_play("idle", 0.25, 1.0)
	# susto (sem animação própria) e preparo do golpe avisado: o corpo inteiro recua e treme
	var hurt := 0.0
	if _hurt >= 0.0 and _cur != "hurt":
		hurt = smoothstep(0.0, 0.07, _hurt) * (1.0 - smoothstep(0.07, 0.35, _hurt))
	if body:
		body.rotation.x = -0.25 * hurt
		body.rotation.z = 0.0
		body.scale = Vector3(1.0 + 0.08 * hurt, 1.0 - 0.1 * hurt, 1.0 + 0.08 * hurt)
	if _windup >= 0.0:
		_windup += delta
		var w := clampf(_windup / _windup_len, 0.0, 1.0)
		if body:
			body.rotation.x -= 0.3 * smoothstep(0.0, 0.3, w)
			body.rotation.z += sin(_t * 38.0) * 0.05 * w
		if w >= 1.0:
			_windup = -1.0
			play_attack()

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
	if family == "spirit" and body:
		var k := smoothstep(0.0, 0.7, t)
		body.scale = Vector3.ONE * maxf(0.02, 1.0 - k * k)
		body.position.y = _base_y + 0.9 * size * k
		body.rotation = Vector3(0.0, 5.0 * k, 0.0)
