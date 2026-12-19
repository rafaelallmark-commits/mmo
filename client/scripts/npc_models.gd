extends RefCounted
## NPCs com modelos animados CC0 (D206): pessoas do "Ultimate Animated Character Pack" de Quaternius
## (assets/npcs/*.glb, convertidos do FBX original com só as animações usadas). Cada NPC dos mapas ganha um
## modelo pelo id (ferreiro de avental, armeiro de armadura, barqueira, mestres com a roupa da classe...) ou,
## sem entrada, pelo papel; o resto dos moradores sorteia entre os aldeões pela semente do nome.
## build() devolve null se o arquivo faltar (ou com --npc-antigo): o mundo volta ao corpo VRM de antes.

const DIR := "res://assets/npcs/"
## Altura do modelo (pose de ligação, sem chapéu: ~3,2 m no arquivo) -> ~1,5 m, a do corpo VRM antes do x1,3 do mundo.
const MODEL_SCALE := 0.47

const BY_ID := {
	"smith_gusmao": "Worker_Male", "smith_tiela": "Worker_Female",
	"armorer_amaro": "Knight_Male", "armorer_ines": "Soldier_Female",
	"potions_resina": "OldClassy_Female", "potions_lume": "Doctor_Male_Old",
	"traveler_capital": "Suit_Male", "traveler_vau": "Pirate_Female",
	"teodoro": "Cowboy_Male", "ruy": "BlueSoldier_Male", "olga": "Soldier_Female",
	"mara": "Casual_Female", "joca": "Worker_Male", "pina": "Casual2_Female", "ilda": "Worker_Female",
}
## Mestres de classe pela classe (a roupa conversa com a classe; a arma do kit vai na mão direita).
const BY_CLASS := {
	"breaker": "Viking_Male", "bastion": "Viking_Female", "pikeman": "BlueSoldier_Female", "warden": "Elf",
	"dawnshield": "Knight_Golden_Female", "windwalker": "Ninja_Female", "veilsinger": "Witch", "emberweaver": "Wizard",
}
const BY_ROLE := {
	"smith": "Worker_Male", "armorer": "Knight_Male", "shop": "OldClassy_Female", "storage": "Casual3_Male",
	"traveler": "Suit_Male", "master": "Knight_Golden_Female",
}
const VILLAGERS := ["Casual_Female", "Casual3_Male", "Casual2_Female", "Cowboy_Male", "Worker_Female"]

## Tons de pele: o FBX traz a pele quase preta (cor de difusão escura vezes a cor de vértice); cada NPC ganha um tom
## pela semente do id.
const SKIN_TONES := [Color("#c89272"), Color("#b57d5a"), Color("#9a6342"), Color("#7d4f33"), Color("#d29c7a"), Color("#a86f4d")]

static var _cache := {}
static var _mats := {}

## Materiais do pacote prontos para a luz do jogo: sem a cor de vértice (que escurece tudo) nem emissão, e a
## pele no tom pedido. Um material por (original, tom), compartilhado entre os NPCs.
static func _fix_materials(root: Node, tone: Color) -> void:
	for mi in root.find_children("*", "MeshInstance3D", true, false):
		var mesh: Mesh = (mi as MeshInstance3D).mesh
		if mesh == null:
			continue
		for i in mesh.get_surface_count():
			var src := mesh.surface_get_material(i) as StandardMaterial3D
			if src == null:
				continue
			var skin := src.resource_name.begins_with("Skin")
			var key := "%d/%s" % [src.get_instance_id(), tone.to_html() if skin else ""]
			if not _mats.has(key):
				var m := src.duplicate() as StandardMaterial3D
				m.vertex_color_use_as_albedo = false
				m.emission_enabled = false
				m.roughness = 0.85
				if skin:
					m.albedo_color = tone
				_mats[key] = m
			(mi as MeshInstance3D).set_surface_override_material(i, _mats[key])

static func model_for(n: Dictionary) -> String:
	var id := str(n.get("id", ""))
	if BY_ID.has(id):
		return BY_ID[id]
	if str(n.get("role", "")) == "master" and BY_CLASS.has(str(n.get("classId", ""))):
		return BY_CLASS[str(n["classId"])]
	if BY_ROLE.has(str(n.get("role", ""))):
		return BY_ROLE[str(n["role"])]
	return VILLAGERS[absi(hash(id)) % VILLAGERS.size()]

static func _scene(model: String) -> PackedScene:
	if _cache.has(model):
		return _cache[model]
	var path := DIR + model + ".glb"
	if not ResourceLoader.exists(path):
		path = DIR + model + ".fbx"
	var ps: PackedScene = load(path) if ResourceLoader.exists(path) else null
	_cache[model] = ps
	return ps

## NPC do mapa pelo dicionário de data/maps.json; weapon = nó da arma do kit (mestres) ou null.
static func build(n: Dictionary, weapon: Node3D = null) -> Node3D:
	if "--npc-antigo" in OS.get_cmdline_user_args():
		if weapon != null:
			weapon.free()
		return null
	var ps := _scene(model_for(n))
	if ps == null:
		if weapon != null:
			weapon.free()
		return null
	var body := NpcBody.new()
	var seed := absi(hash(str(n.get("id", ""))))
	var model: Node3D = ps.instantiate()
	_fix_materials(model, SKIN_TONES[seed % SKIN_TONES.size()])
	body.setup(model, weapon, seed)
	return body

## Corpo de NPC: o modelo com AnimationPlayer e a mesma interface que o mundo chama nos corpos VRM
## (set_motion, set_look_target, play_hurt, play_attack, play_death, set_down) mais greet() ao conversar.
class NpcBody extends Node3D:
	var anim: AnimationPlayer
	var _names := {}       # "Idle" -> "CharacterArmature|Idle"
	var _base := "Idle"    # ciclo atual (parado ou andando)
	var _one_shot := false # animação de uma vez tocando (acenar, apanhar)
	var _down := false

	func setup(model: Node3D, weapon: Node3D, seed: int) -> void:
		name = "NpcBody"
		model.scale = Vector3.ONE * MODEL_SCALE
		add_child(model)
		var aps := model.find_children("*", "AnimationPlayer", true, false)
		if aps.is_empty():
			return
		anim = aps[0]
		for a in anim.get_animation_list():
			var short: String = a.get_slice("|", 1) if "|" in a else a
			_names[short] = a
			if short in ["Idle", "Walk"]:
				anim.get_animation(a).loop_mode = Animation.LOOP_LINEAR
		anim.animation_finished.connect(_on_finished)
		_play("Idle", 0.0)
		# cada um respira num ritmo: não ficam todos sincronizados
		if anim.current_animation != "":
			anim.seek(float(seed % 1000) / 1000.0 * anim.current_animation_length, true)
			anim.speed_scale = 0.9 + float(seed % 7) * 0.03
		if weapon != null:
			var sk: Skeleton3D = model.find_children("*", "Skeleton3D", true, false)[0] if not model.find_children("*", "Skeleton3D", true, false).is_empty() else null
			var bone := ""
			if sk != null:
				bone = "Fist.R" if sk.find_bone("Fist.R") >= 0 else ("Fist_R" if sk.find_bone("Fist_R") >= 0 else "")
			if bone == "":
				weapon.free()
			else:
				var att := BoneAttachment3D.new()
				att.bone_name = bone
				sk.add_child(att)
				# o osso vive na escala do arquivo (x100 do esqueleto e x0,47 do modelo): a arma volta ao tamanho do mundo
				var holder := Node3D.new()
				var k := 1.0 / maxf(0.001, sk.transform.basis.get_scale().x * _parent_scale(sk, model) * MODEL_SCALE)
				holder.scale = Vector3.ONE * k
				# o eixo Y do osso desce do pulso para o punho; a arma do jogo tem o cabo em -Y e a ponta em +Y:
				# virada, a ponta sobe da mão (e não arrasta no chão)
				holder.rotation_degrees = Vector3(180, 0, 0)
				holder.position = Vector3(0, 0.06 * k, 0)
				att.add_child(holder)
				holder.add_child(weapon)

	static func _parent_scale(from: Node, to: Node) -> float:
		var s := 1.0
		var c := from.get_parent()
		while c != null and c != to:
			if c is Node3D:
				s *= (c as Node3D).scale.x
			c = c.get_parent()
		return s

	func _play(short: String, blend := 0.25) -> bool:
		if anim == null or not _names.has(short):
			return false
		anim.play(_names[short], blend)
		return true

	func _on_finished(_a: StringName) -> void:
		if _down:
			return
		_one_shot = false
		_play(_base, 0.3)

	func set_motion(p_speed: float, _accel: float, _turn: float) -> void:
		var want := "Walk" if p_speed > 0.4 else "Idle"
		if want != _base:
			_base = want
			if not _one_shot and not _down:
				_play(_base)

	func set_look_target(_pos: Vector3, _weight: float) -> void:
		pass

	## Ao abrir a conversa: aceno (a comemoração do pacote) e volta a ficar parado.
	func greet() -> void:
		if _down or anim == null:
			return
		if _play("Victory", 0.2):
			_one_shot = true

	func play_hurt() -> void:
		if not _down and _play("RecieveHit", 0.1):
			_one_shot = true

	func play_attack(_crit := false) -> void:
		if not _down and _play("Punch", 0.1):
			_one_shot = true

	func play_death() -> void:
		_down = true
		_play("Defeat", 0.15)

	func set_down(lying: bool, _dead: bool) -> void:
		if lying and not _down:
			play_death()
		elif not lying and _down:
			_down = false
			_one_shot = false
			_play(_base, 0.3)
