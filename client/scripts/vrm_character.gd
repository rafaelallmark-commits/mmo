extends Node3D
## Personagem jogável e dos outros jogadores: um visual fixo por classe (hero_body.gd), tingido pelo
## equipamento, com animações autorais CC0 (Universal Animation Library, KayKit e RPG Characters, já transferidas para
## o esqueleto em heroes/animacoes.res). Documentação: docs/07-navegacao.md §7.6.
##
## A pose sai de uma AnimationTree montada em código: locomoção (parado, guarda, andar, correr, de costas e de lado,
## no passo do chão: _phase anda com a distância percorrida), a guarda dos braços por cima da corrida, dois trilhos de
## ação que se cruzam (ataques e habilidades, moves.gd: o quadro do impacto cai no instante marcado), susto e queda.
## Por cima dela, o que depende do mundo: a cabeça que olha o alvo, a segunda mão no cabo, a corda do arco e o gole.

const HB := preload("res://scripts/hero_body.gd")
const Gear := preload("res://scripts/gear.gd")
const Moves := preload("res://scripts/moves.gd")
const Skins := preload("res://scripts/skins.gd")

## Corpos (os nomes antigos dos modelos seguem valendo para quem chama).
const MODELS := {"girl": {"body": "mulher"}, "boy": {"body": "homem"}}
const LIB_PATH := "res://assets/characters/heroes/animacoes.res"
## Altura: a cabeça (osso) fica a 1,38 m, a medida em que o mundo, as armas e a interface foram feitos.
const HEAD_Y := 1.38
## Os modelos novos já têm a cabeça na proporção do estilo.
const HEAD_K := 1.0

var class_id := ""
var model_id := "girl"
var look := {}
var weapon_family := ""
var accessories := []
var gear := {}          # o que veste (D192): {"head", "body", "hands", "feet", "offhand": defId; "oh_enh": refino}
var base_look := {}     # as cores da classe, sem o equipamento
var recipe := {}        # hero_body.gd
var recipe_fixed := {}  # NPC: a receita já pronta (npc_models.gd)
var idle_clip := ""     # NPC: outra pose parada (braços cruzados...)
var _acc_nodes := []    # anexos de osso da mão secundária (apply_gear os refaz)
var model: Node3D
var body: Node3D
var skel: Skeleton3D
var tree: AnimationTree
var bones := {}         # apelido -> {"idx": osso}
var weapon_holder: Node3D
var moving := false
var _t := 0.0
var _phase := 0.0       # cruza um múltiplo de PI quando um pé toca o chão (0: o esquerdo; world.gd _footstep)
var _amp := 0.0

const BONE := {"hips": "pelvis", "spine": "spine_01", "chest": "spine_03", "neck": "neck_01", "head": "Head",
	"l_upper_arm": "upperarm_l", "l_lower_arm": "lowerarm_l", "l_hand": "hand_l", "r_upper_arm": "upperarm_r", "r_lower_arm": "lowerarm_r", "r_hand": "hand_r",
	"l_upper_leg": "thigh_l", "l_lower_leg": "calf_l", "l_foot": "foot_l", "r_upper_leg": "thigh_r", "r_lower_leg": "calf_r", "r_foot": "foot_r"}

static func available() -> bool:
	return HB.available() and ResourceLoader.exists(LIB_PATH)

static func preload_models() -> void:
	HB.preload_models()
	if _lib == null and not _lib_asked and ResourceLoader.load_threaded_request(LIB_PATH) == OK:
		_lib_asked = true

static var _lib: AnimationLibrary = null
static var _lib_asked := false

static func library() -> AnimationLibrary:
	if _lib == null:
		if _lib_asked:
			_lib = ResourceLoader.load_threaded_get(LIB_PATH) as AnimationLibrary
		if _lib == null:
			_lib = load(LIB_PATH)
	return _lib

func setup(p_model: String, p_look: Dictionary, p_weapon: String, p_accessories: Array, weapon_node: Node3D, p_gear := {}) -> void:
	model_id = p_model
	add_to_group("vrm_chars")
	base_look = p_look.duplicate()
	look = base_look
	gear = p_gear.duplicate()
	weapon_family = p_weapon
	accessories = p_accessories
	recipe = _make_recipe()
	model = HB.build(recipe)
	model.name = "Body"
	add_child(model)
	body = model
	skel = model.find_children("*", "Skeleton3D", true, false)[0]
	for k in BONE:
		bones[k] = {"idx": skel.find_bone(BONE[k])}
	var head_y := (skel.transform * skel.get_bone_global_rest(bones["head"]["idx"])).origin.y
	model.scale = Vector3.ONE * (HEAD_Y / head_y)
	_rosto = skel.get_node_or_null("H_rosto") as MeshInstance3D
	_molas = skel.get_node_or_null("Molas") as SpringBoneSimulator3D
	_piscar_em = randf_range(0.5, 4.0)
	_measure()
	_build_tree()
	if weapon_family != "" and weapon_node != null:
		_attach_weapon(weapon_node)
	_build_accessories()
	_t = randf() * 10.0
	_idle_off = randf() * 3.0
	_pose()

## A receita do corpo: a classe com o que veste, ou um morador (sem classe) com as cores pedidas.
func _make_recipe() -> Dictionary:
	if not recipe_fixed.is_empty():
		return recipe_fixed
	if class_id != "" and HB.CLASSES.has(class_id):
		var sk := {}
		for s in ["head", "body", "hands", "feet"]:
			var g := _gear_skin(s)
			if not g.is_empty():
				sk[s] = g
		return HB.class_recipe(class_id, sk)
	return HB.villager_recipe(str(MODELS.get(model_id, MODELS["boy"])["body"]), base_look, hash(str(base_look)))

func _gear_skin(slot: String) -> Dictionary:
	var id := str(gear.get(slot, ""))
	if id == "":
		return {}
	var s: Dictionary = Skins.of(id)
	if Skins.armor_slot(str(s.get("family", ""))) != slot:
		return {}
	return s

## Troca o que o personagem veste sem refazer o modelo (D192): liga e desliga as peças do corpo, repinta e refaz a mão
## secundária. g: {"head", "body", "hands", "feet": defId; "offhand": defId; "oh_enh": refino}.
func apply_gear(g: Dictionary) -> void:
	if g == gear:
		return
	gear = g.duplicate()
	_redress()

## O modo leve mudou (main.gd _apply_graphics): refaz as peças assadas no modo atual.
func refresh_detail() -> void:
	if skel != null:
		_redress()

func _redress() -> void:
	# um efeito em curso (apagado, brasas) usa cópias dos materiais: volta aos compartilhados antes de trocar
	var had_fx := not _fx_slots.is_empty()
	if had_fx:
		_fx_restore()
	recipe = _make_recipe()
	HB.dress(model, recipe)
	_molas = skel.get_node_or_null("Molas") as SpringBoneSimulator3D
	_build_accessories()
	if had_fx:
		_fx_last = Vector3(-1.0, -1.0, 0.0)

# ---------------- mão secundária (escudo, aljava, livro) ----------------
const OFFHAND_PIECES := {"shield": "shield", "small_shield": "light_shield", "quiver": "quiver", "focus": "focus"}

func _build_accessories() -> void:
	for n in _acc_nodes:
		if is_instance_valid(n):
			(n as Node).get_parent().remove_child(n)
			(n as Node).queue_free()
	_acc_nodes.clear()
	has_shield = false
	_shield = null
	for a in OFFHAND_PIECES:
		if not a in accessories:
			continue
		var fam: String = OFFHAND_PIECES[a]
		var id := str(gear.get("offhand", ""))
		if id == "" or not Skins.is_item_id(id) or Skins.family_of(id) != fam:
			id = fam + "_t1"
		var enh := int(gear.get("oh_enh", 0))
		var s: Dictionary = Skins.with_enh(Skins.of(id), enh)
		match a:
			"shield", "small_shield":
				has_shield = true
				var r := 0.25 if a == "shield" else 0.19
				var n := Gear.piece("shield|%s|%s" % [id, r], func(): return Gear.shield_skin(s, r), enh)
				# nas costas da mão esquerda, a face para fora do braço e o alto do escudo para o polegar
				_shield = _hang("l_lower_arm", n, Basis(Vector3.UP, PI), Vector3(_fore * 0.72, 0.055, 0.0))
				_shield_rest = _shield.basis
			"quiver":
				var q := Gear.piece("quiver|" + id, func(): return Gear.quiver_skin(s), enh)
				_hang("chest", q, Basis(Vector3(0, 0, 1), deg_to_rad(-24)) * Basis(Vector3.UP, PI), Vector3(-0.05, 0.03, -0.2))
			"focus":
				var f := Gear.piece("focus|" + id, func(): return Gear.focus_skin(s), enh)
				_hang("hips", f, Basis(Vector3.UP, deg_to_rad(80)) * Basis(Vector3(0, 0, 1), deg_to_rad(8)), Vector3(0.21, -0.06, 0.05))

## Prende uma peça num osso: base e posição nos eixos do personagem na pose T (+Z frente, +X esquerda), em metros do
## personagem a partir do osso.
func _hang(key: String, n: Node3D, b: Basis, off: Vector3, acc := true) -> Node3D:
	var att := BoneAttachment3D.new()
	att.bone_name = BONE[key]
	skel.add_child(att)
	var rest := skel.get_bone_global_rest(bones[key]["idx"]).basis.orthonormalized()
	var k := 1.0 / maxf(0.001, model.scale.x)
	var h := Node3D.new()
	h.transform = Transform3D((rest.inverse() * b).scaled(Vector3.ONE * k), rest.inverse() * off * k)
	att.add_child(h)
	h.add_child(n)
	if acc:
		_acc_nodes.append(att)
	return h

## O escudo gira no braço (em volta da própria face) para ficar sempre em pé.
func _level_shield() -> void:
	var b := skel.get_bone_global_pose(bones["l_lower_arm"]["idx"]).basis * _shield_rest
	var n := b.y.normalized()
	var want := Vector3.UP - n * n.dot(Vector3.UP)
	if want.length() < 0.25:
		return
	# o alto da peça é −Z
	var top := -b.z.normalized()
	_shield.basis = _shield_rest * Basis(Vector3.UP, top.signed_angle_to(want.normalized(), n))

## As malhas do que o personagem veste (o autotest confere que uma peça nova apareceu sem refazer o personagem).
func accessory_meshes() -> Array:
	var out := []
	for mi in _worn():
		out.append((mi as MeshInstance3D).mesh)
	return out

func _worn() -> Array:
	var out := []
	for node in skel.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		if mi.mesh == null or not mi.visible or (weapon_mesh != null and weapon_mesh.is_ancestor_of(mi)) or (_flask != null and _flask.is_ancestor_of(mi)):
			continue
		var nm := String(mi.name)
		if nm in ["H_corpo", "H_rosto", "H_cabelo"]:
			continue
		out.append(mi)
	return out

## Chamadas de desenho do que veste (superfícies + contornos), para a medição de desempenho.
func accessory_draws() -> int:
	var d := 0
	for node in _worn():
		var mi := node as MeshInstance3D
		for i in mi.mesh.get_surface_count():
			var m: Material = mi.material_override if mi.material_override != null else mi.get_surface_override_material(i)
			d += 2 if m != null and m.next_pass != null else 1
	return d

# ---------------- estado ----------------
var speed := 0.0
var accel := 0.0
var turn := 0.0
var move_dir := Vector2(0.0, 1.0)
var _mdir := Vector2(0.0, 1.0)
var _back := false
var combat := false
var has_shield := false
var _shield: Node3D
var _shield_rest := Basis()
var npc_variant := 0
var debug_freeze := false
var _speed_s := 0.0
var _run := 0.0
var _combat_w := 0.0
var _hurt := -1.0
var _hurt_head := false
var _look_pos := Vector3.ZERO
var _look_w := 0.0
var _look_yaw := 0.0
var _look_pitch := 0.0
## Telas de seleção e de criação: a câmera para onde o rosto se volta (null no jogo).
var olhar_camera: Camera3D = null
var _idle_off := 0.0
var _two_w := 0.0
var _carry_w := 0.0
var _lean_f := 0.0
var _lean_s := 0.0
var grip_node: Node3D
var weapon_mesh: Node3D
var arrow_node: Node3D
var grip := {}
var _string_pt := Vector3.INF      # ponto da corda puxada (mundo); INF = corda em repouso
var string_parts := []             # corda do arco em dois segmentos (durante o disparo)
var string_rest: Node3D
var _tips := []
var _upper := 0.25                 # braço e antebraço (metros do personagem)
var _fore := 0.24
var _palm := 0.08

var _act := {}
var _act_t := 0.0
var _act_holding := false
var _act_hold_until := 0.0
var _act_skill := ""
var _basic_last := -1
var _act_basic := false   # o movimento em curso é o ataque básico que play_attack começou (contact_in)
var _stop_until := 0      # pausa no impacto (D189): até este instante (ms, tempo real) a ação quase não anda
var _rng := RandomNumberGenerator.new()

## Os dois trilhos de ação: um entra enquanto o outro sai (o de saída segue tocando a cauda do golpe).
const IN_LEN := 0.09
const OUT_LEN := 0.22
var _slots := [{"w": 0.0, "to": 0.0, "legs": 1.0, "ct": 0.0, "rate": 1.0}, {"w": 0.0, "to": 0.0, "legs": 1.0, "ct": 0.0, "rate": 1.0}]
var _slot := 0

# estados do corpo inteiro (D186): _dp vai de 0 (em pé) a 2 (deitado)
var _down := false
var _down_dead := true
var _dp := 0.0
var _dp_keys: Array = []
var _dp_t := 0.0
var _rising := false
var _fall_side := 1.0
var _fade_w := 0.0         # cor apagada do caído (0..1)
var _dropped: Node3D       # a arma caída ao lado do corpo
var _drop_t := -1.0
var _drop_from := Transform3D()
var _drop_to := Transform3D()
var _pick_t := -1.0        # a arma voltando do chão para a mão no começo do levantar
var _pick_from := Transform3D()

var _vanish_t := -1.0
var _vanish_len := 0.3
var _hidden := false
var _form_t := -1.0
var _form_len := 0.4
var _fx_dbg := Vector3(-1.0, 0.0, 1.0)   # sonda: [apagado, desfazer, sentido] fixos (x < 0 = não fixado)

const DRINK_LEN := 1.2
var _drink_t := -1.0
var _drink_kind := "hp"
var _flask: Node3D

## Empunhadura por família: mão da arma; "two": trecho do cabo (m, no eixo da arma) onde a segunda mão pega; "tilt":
## quanto a ponta foge do polegar para o lado dos dedos (rad); "slide": quanto a mão sobe no cabo ao andar (m).
const GRIPS := {
	"": {"hand": "r"}, "sword_1h": {"hand": "r", "tilt": 0.12}, "axe_1h": {"hand": "r", "tilt": 0.12}, "hammer_1h": {"hand": "r", "tilt": 0.12}, "claw": {"hand": "r", "tilt": 1.5},
	"sword_2h": {"hand": "r", "two": [-0.12, -0.04], "tilt": 0.05}, "axe_2h": {"hand": "r", "two": [-0.3, -0.12], "tilt": 0.05, "slide": 0.12},
	"spear_2h": {"hand": "r", "two": [-0.5, -0.2], "tilt": 0.05}, "staff_2h": {"hand": "r", "two": [-0.5, -0.2], "tilt": 0.05},
	"bow": {"hand": "r"}, "javelin": {"hand": "r", "tilt": 0.05}, "wand": {"hand": "r", "tilt": 0.7}, "scepter": {"hand": "r", "tilt": 0.12},
}
## Animações paradas por categoria: relaxado, guarda e a guarda que os braços levam correndo ("" = braços livres).
const STANCES := {
	"one": ["idle", "guard_one", ""], "claw": ["idle", "guard_one", ""], "javelin": ["idle", "guard_one", ""], "wand": ["idle", "guard_cast", ""],
	"two": ["idle", "guard_two", "guard_two"], "spear": ["idle", "guard_two", "guard_two"], "staff": ["staff_idle", "staff_guard", ""], "bow": ["bow_idle", "bow_guard", ""],
}
## Passadas: [animação, instante em que o pé esquerdo toca o chão (0..1)].
const GAIT := {"walk": 0.95, "jog": 0.017, "sprint": 0.17, "staff_run": 0.68, "strafe_l": 0.18, "strafe_r": 0.18}
## Quanto da corrida entra na passada conforme a velocidade (m/s do personagem). A corrida pura cobre RUN_CYCLE metros
## por ciclo: devagar demais para as velocidades do jogo pareceria câmera lenta, então a caminhada encurta a passada e a
## cadência fica perto de um ciclo por segundo, com o pé de apoio parado no chão.
const RUN_W := [[1.25, 0.0], [2.0, 0.25], [2.8, 0.45], [3.85, 0.7], [4.8, 0.9], [5.4, 1.0]]
const WALK_CYCLE := 1.15
const RUN_CYCLE := 5.04
const STAFF_CYCLE := 4.39
const SIDE_CYCLE := 3.2
const SIDE_AMP := 0.7      # de lado (só devagar): a passada lateral misturada com a pose parada

## Metros por ciclo (dois passos) na velocidade vm, para armas sem cajado.
static func stride_cycle(vm: float) -> float:
	return lerpf(WALK_CYCLE, RUN_CYCLE, _run_of(vm))

static func _run_of(v: float) -> float:
	for i in range(1, RUN_W.size()):
		if v <= float(RUN_W[i][0]):
			var a: Array = RUN_W[i - 1]
			return lerpf(float(a[1]), float(RUN_W[i][1]), clampf((v - float(a[0])) / (float(RUN_W[i][0]) - float(a[0])), 0.0, 1.0))
	return 1.0

func _run_target() -> float:
	var w := _run_of(_speed_s)
	return minf(1.0, w * 1.15) if weapon_family == "staff_2h" else w

func _side_w() -> float:
	return clampf((absf(_mdir.x) - 0.6) / 0.3, 0.0, 1.0)

## Metros por ciclo da mistura de passadas em uso.
func cycle_now() -> float:
	return lerpf(lerpf(WALK_CYCLE, STAFF_CYCLE if weapon_family == "staff_2h" else RUN_CYCLE, _run), SIDE_CYCLE * SIDE_AMP, _side_w())

func _measure() -> void:
	var g := func(k: String) -> Vector3: return skel.get_bone_global_rest(bones[k]["idx"]).origin
	var s := model.scale.x
	_upper = g.call("l_upper_arm").distance_to(g.call("l_lower_arm")) * s
	_fore = g.call("l_lower_arm").distance_to(g.call("l_hand")) * s
	_palm = g.call("r_hand").distance_to(skel.get_bone_global_rest(skel.find_bone("middle_01_r")).origin) * s

# ---------------- a árvore de animação ----------------
## Ossos de baixo (pernas e quadril) e de cima, para as misturas parciais.
const LOWER := ["root", "pelvis", "thigh_l", "calf_l", "foot_l", "ball_l", "thigh_r", "calf_r", "foot_r", "ball_r"]

func _stance() -> Array:
	if has_shield:
		return ["idle", "guard_shield", ""]
	if idle_clip != "" and weapon_family == "":
		return [idle_clip, "guard_one", ""]
	return STANCES[Moves.category(weapon_family)] if weapon_family != "" else ["idle", "guard_one", ""]

func _build_tree() -> void:
	tree = AnimationTree.new()
	tree.name = "Anim"
	tree.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	tree.deterministic = true
	model.add_child(tree)
	tree.root_node = NodePath("..")
	tree.add_animation_library("", library())
	var bt := AnimationNodeBlendTree.new()
	var st := _stance()
	var anim := func(id: String, clip: String) -> void:
		var a := AnimationNodeAnimation.new()
		a.animation = clip if library().has_animation(clip) else "idle"
		bt.add_node("a_" + id, a)
		bt.add_node(id, AnimationNodeTimeSeek.new())
		bt.connect_node(id, 0, "a_" + id)
	for p in [["idle", st[0]], ["guard", st[1]], ["walk", "walk"], ["run", "staff_run" if weapon_family == "staff_2h" else "jog"], ["side", "strafe_l"], ["carry", st[2] if st[2] != "" else st[1]],
			["low0", "sword_a"], ["up0", "sword_a"], ["low1", "sword_a"], ["up1", "sword_a"], ["hurt", "hit_chest"], ["fall", "death"]]:
		anim.call(p[0], p[1])
	var base := "Armature/Skeleton3D:"
	var mix := func(id: String, a: String, b: String, part := "") -> void:
		var n := AnimationNodeBlend2.new()
		if part != "":
			n.filter_enabled = true
			for i in skel.get_bone_count():
				var nm := skel.get_bone_name(i)
				if (nm in LOWER) == (part == "low"):
					n.set_filter_path(NodePath(base + nm), true)
		bt.add_node(id, n)
		bt.connect_node(id, 0, a)
		bt.connect_node(id, 1, b)
	mix.call("m_stand", "idle", "guard")
	mix.call("m_gait", "walk", "run")
	mix.call("m_side", "m_gait", "side")
	mix.call("m_move", "m_stand", "m_side")
	mix.call("m_carry", "m_move", "carry", "up")
	mix.call("m_low0", "m_carry", "low0", "low")
	mix.call("m_up0", "m_low0", "up0", "up")
	mix.call("m_low1", "m_up0", "low1", "low")
	mix.call("m_up1", "m_low1", "up1", "up")
	mix.call("m_hurt", "m_up1", "hurt", "up")
	mix.call("m_fall", "m_hurt", "fall")
	bt.connect_node("output", 0, "m_fall")
	tree.tree_root = bt
	tree.active = true

func _seek(id: String, t: float) -> void:
	tree.set("parameters/%s/seek_request" % id, t)

func _mix(id: String, w: float) -> void:
	tree.set("parameters/%s/blend_amount" % id, clampf(w, 0.0, 1.0))

func _clip(id: String, clip: String) -> void:
	var n := (tree.tree_root as AnimationNodeBlendTree).get_node("a_" + id) as AnimationNodeAnimation
	if n.animation != StringName(clip) and library().has_animation(clip):
		n.animation = clip

func _len(clip: String) -> float:
	return library().get_animation(clip).length if library().has_animation(clip) else 1.0

# ---------------- arma ----------------
## Base da arma na mão, na pose T: a ponta para o lado do polegar (+Z) e o gume para os nós dos dedos. No arco o braço
## de cima vai para o polegar e o tiro (+Z da arma) sai na direção dos dedos.
func _grip_basis(fam: String, side: String) -> Basis:
	var sgn := 1.0 if side == "l" else -1.0
	var b: Basis
	if fam == "bow":
		b = Basis(Vector3(0, sgn, 0), Vector3(0, 0, 1), Vector3(sgn, 0, 0))
	else:
		b = Basis(Vector3(sgn, 0, 0), Vector3(0, 0, 1), Vector3(0, -sgn, 0))
	return (Basis(Vector3.UP, float(GRIPS.get(fam, {}).get("tilt", 0.0)) * sgn) * b).orthonormalized()

func _attach_weapon(w: Node3D) -> void:
	grip = GRIPS.get(weapon_family, GRIPS[""])
	var side: String = grip["hand"]
	var sgn := 1.0 if side == "l" else -1.0
	grip_node = Node3D.new()
	weapon_holder = _hang(side + "_hand", grip_node, _grip_basis(weapon_family, side), Vector3(_palm * 0.92 * sgn, -_palm * 0.34, 0.012), false)
	grip_node.add_child(w)
	weapon_mesh = w
	if weapon_family == "bow":
		# flecha na corda durante o disparo: vai da mão da corda até o punho do arco (eixo −Z)
		arrow_node = Node3D.new()
		add_child(arrow_node)
		var a := Gear.piece("flecha", func(): return _arrow_parts())
		a.rotation_degrees = Vector3(-90, 0, 0)
		arrow_node.add_child(a)
		arrow_node.visible = false
		for i in 2:
			var seg := Gear.part(self, Gear.cyl(0.004, 0.004, 1.0, 4), Gear.mat(Color("#efe6d2"), false), Vector3.ZERO)
			seg.visible = false
			string_parts.append(seg)
	_find_string()

static func _arrow_parts() -> Node3D:
	var n := Node3D.new()
	Gear.authored(n, "arrow", Skins.of("bow_t1"))
	# o pacote guarda a ponta embaixo: a flecha sai com ela para a frente
	n.get_child(0).get_parent().rotation = Vector3.ZERO
	return n

func _find_string() -> void:
	string_rest = null
	if weapon_family != "bow" or weapon_mesh == null:
		return
	var best := 0.0
	for ch in weapon_mesh.get_children():
		if ch is MeshInstance3D and (ch as MeshInstance3D).mesh is CylinderMesh:
			string_rest = ch
			var h: float = ((ch as MeshInstance3D).mesh as CylinderMesh).height * 0.5
			best = h
	if string_rest != null:
		_tips = [Vector3(0, best, string_rest.position.z), Vector3(0, -best, string_rest.position.z)]

## Troca só a malha da arma, sem refazer o personagem (D192): outro item da mesma família ou outro refino. A
## empunhadura é a da família, então a mão, a pose e os golpes seguem iguais. Arma caída: a nova também fica
## escondida até levantar (a do chão segue a de antes).
func swap_weapon(w: Node3D) -> void:
	if grip_node == null or weapon_mesh == null or w == null:
		if w != null:
			w.free()
		return
	var vis := weapon_mesh.visible
	grip_node.remove_child(weapon_mesh)
	weapon_mesh.queue_free()
	grip_node.add_child(w)
	weapon_mesh = w
	w.visible = vis
	_find_string()
	_fx_refresh()

# ---------------- controle externo ----------------
func set_moving(m: bool) -> void:
	moving = m
	speed = 3.6 if m else 0.0

func set_motion(p_speed: float, p_accel: float, p_turn: float) -> void:
	speed = p_speed
	accel = p_accel
	turn = p_turn
	moving = p_speed > 0.15

## Em combate (com alvo): postura de guarda.
func set_combat(c: bool) -> void:
	combat = c

## Para onde anda em relação a para onde olha (x: esquerda, y: frente; D186): andando devagar virado para o alvo, a
## passada vai de costas ou de lado (as pernas balançam na direção do movimento, com passos mais curtos).
func set_move_dir(local: Vector2) -> void:
	if local.length() > 0.01:
		move_dir = local.normalized()

## Olhar para um ponto do mundo (peso 0 = olhar livre).
func set_look_target(pos: Vector3, weight: float) -> void:
	_look_pos = pos
	_look_w = weight

## Ataque básico (evento hit sem habilidade): uma das variações da família da arma, nunca a mesma duas vezes
## seguidas; no crítico, o mesmo golpe com o floreio maior (Moves.critical). Durante uma investida ou um salto (o
## servidor leva o corpo pelo chão), o golpe básico que sai logo depois não corta o movimento: a investida já golpeia
## ao chegar, e sem a trava o salto de posição do snapshot seguinte viraria teleporte (world.gd _check_jump; D187).
func play_attack(crit := false) -> void:
	if act_locked():
		return
	var cat := Moves.category(weapon_family)
	var n := Moves.basic_count(cat)
	var v := _rng.randi_range(0, n - 1)
	if v == _basic_last:
		v = (v + 1 + _rng.randi_range(0, n - 2)) % n
	_basic_last = v
	var m := Moves.basic(cat, v)
	if crit:
		m = Moves.critical(m, cat)
	_start_action(m)
	_act_basic = true

## Segundos até a arma do ataque básico em curso chegar (D189). 0 se o golpe não começou (play_attack recusado numa
## investida ou num salto) ou se não há movimento em curso.
func contact_in() -> float:
	if _act.is_empty() or not _act_basic:
		return 0.0
	return maxf(0.0, float(_act["hit"]) * float(_act["dur"]) - _act_t) if float(_act["hit"]) >= 0.0 else 0.0

## Pausa no impacto (D189): por secs (tempo real) o golpe e o susto andam a 5 %; a postura, os passos e o seguimento
## continuam. Não renova uma pausa ativa (golpes seguidos não travam o corpo).
func hit_stop(secs: float) -> void:
	var now := Time.get_ticks_msec()
	if now < _stop_until:
		return
	_stop_until = now + int(secs * 1000.0)

func _stop_k() -> float:
	return 0.05 if Time.get_ticks_msec() < _stop_until else 1.0

## Habilidade sem dados (quem chama não sabe o tipo): o disparo mágico.
func play_cast() -> void:
	play_skill("spell", {})

## Habilidade (evento cast): o movimento do tipo da habilidade (Moves.skill), na empunhadura da arma. Se é a
## conjuração com tempo que está segurando, só solta.
func play_skill(kind: String, opts := {}) -> void:
	if _act_holding and not _act.is_empty() and str(opts.get("skill", "")) == _act_skill:
		release_cast()
		return
	_start_action(_skill_motion(kind, opts))

## Conjuração com tempo (cast_start): o movimento vai até o instante "hold" e segura ali até a habilidade sair
## (cast), ser cancelada (cast_cancel) ou o tempo passar com folga (o fim não chega a quem não é o dono quando a
## habilidade falha no fim). Movimento sem "hold" espera o cast para tocar inteiro.
func begin_cast(kind: String, opts: Dictionary, secs: float) -> void:
	var m := _skill_motion(kind, opts)
	if not m.has("hold"):
		return
	_start_action(m)
	_act_skill = str(opts.get("skill", ""))
	_act_holding = true
	_act_hold_until = _t + secs + 0.8

## A conjuração segurada saiu: o movimento segue do ponto em que segurava.
func release_cast() -> void:
	_act_holding = false

## Conjuração interrompida: solta na hora (mistura curta de volta à postura).
func cancel_cast() -> void:
	_act_holding = false
	_end_action()

## Durante um salto ou investida o corpo não vira para onde desliza (o servidor o leva de lado ou para trás).
func face_locked() -> bool:
	return (not _act.is_empty() and bool(_act.get("lock", false))) or is_down()

## Em salto ou investida (o movimento leva o corpo pelo chão): o salto de posição é dele, não um teleporte.
func act_locked() -> bool:
	return not _act.is_empty() and bool(_act.get("lock", false))

## Duração do movimento em curso (s), para quem precisa virar o personagem para o alvo enquanto ele dura.
func action_seconds() -> float:
	return float(_act.get("dur", 0.0)) if not _act.is_empty() else 0.0

## Segundos até o disparo do movimento em curso (corda solta, azagaia fora da mão, foco disparando), para o
## projétil do ataque básico sair na hora certa.
func release_in() -> float:
	if _act.is_empty():
		return 0.0
	var r := -1.0
	if _act.has("arrow"):
		r = float(_act["arrow"][1])
	elif _act.has("throw"):
		r = float(_act["throw"][0])
	elif _act.has("release"):
		r = float(_act["release"])
	if r < 0.0:
		return 0.0
	return maxf(0.0, r * float(_act["dur"]) - _act_t)

## Segundos até o golpe da habilidade em curso chegar (efeitos de skill_fx.gd): o disparo marcado (corda, azagaia,
## foco) ou, nos golpes corpo a corpo, o instante do impacto. 0 sem movimento.
func strike_in() -> float:
	if _act.is_empty():
		return 0.0
	if _act.has("arrow") or _act.has("throw") or _act.has("release"):
		return release_in()   # à distância: o disparo marcado manda, mesmo já passado
	return maxf(0.0, float(_act["hit"]) * float(_act["dur"]) - _act_t) if float(_act["hit"]) >= 0.0 else 0.0

## Alcance de cada arma ao longo do eixo (y do modelo): onde começa e onde acaba o gume, para o rastro.
const WEAPON_SPAN := {
	"axe_1h": [0.35, 0.66], "axe_2h": [0.5, 0.92], "hammer_1h": [0.35, 0.7], "sword_1h": [0.12, 0.85],
	"sword_2h": [0.2, 1.28], "spear_2h": [0.6, 1.13], "javelin": [0.5, 0.8], "wand": [0.1, 0.4],
	"scepter": [0.3, 0.62], "staff_2h": [0.45, 0.85], "claw": [0.05, 0.33],
}

## Base e ponta do gume da arma agora (mundo), para o rastro do golpe; [] sem arma de corte ou longe da câmera.
func weapon_edge() -> Array:
	if not WEAPON_SPAN.has(weapon_family) or not is_inside_tree():
		return []
	var cam := get_viewport().get_camera_3d()
	if cam != null and (cam.global_position.distance_to(global_position) > 25.0 or not cam.is_position_in_frustum(global_position + Vector3(0, 1.0, 0))):
		return []
	var sp: Array = WEAPON_SPAN[weapon_family]
	var a := _weapon_point_w(float(sp[0]))
	var b := _weapon_point_w(float(sp[1]))
	if a.is_empty() or b.is_empty():
		return []
	return [a[0], b[0]]

func _skill_motion(kind: String, opts: Dictionary) -> Dictionary:
	var o := opts.duplicate()
	o["shield"] = has_shield
	return Moves.skill(kind, Moves.category(weapon_family), o)

func _start_action(m: Dictionary) -> void:
	_slot = 1 - _slot
	_slots[1 - _slot]["to"] = 0.0
	_act = m
	_act_t = 0.0
	var s: Dictionary = _slots[_slot]
	s["w"] = 0.0
	s["to"] = 1.0
	s["legs"] = 1.0 if _amp < 0.3 or bool(m.get("force_legs", false)) else 0.0
	s["ct"] = float(m["clip"][1])
	_clip("low%d" % _slot, str(m["clip"][0]))
	_clip("up%d" % _slot, str(m["clip"][0]))
	_act_holding = false
	_act_skill = ""
	_act_basic = false

## Fim do movimento: o trilho segue a cauda do golpe enquanto volta à postura.
func _end_action() -> void:
	if _act.is_empty():
		return
	var c: Array = _act["clip"]
	var s := Moves.anchor(_act)
	var left := (1.0 - (s if s > 0.0 and s < 1.0 else 0.0)) * float(_act["dur"])
	_slots[_slot]["rate"] = clampf((float(c[3]) - (float(c[2]) if s > 0.0 and s < 1.0 else float(c[1]))) / maxf(left, 0.05), 0.0, 1.6)
	_slots[_slot]["to"] = 0.0
	_act = {}

func play_hurt() -> void:
	if is_down():
		return
	_hurt = 0.0
	_hurt_head = not _hurt_head
	_clip("hurt", "hit_head" if _hurt_head else "hit_chest")

# ---------------- rosto e molas ----------------
var _rosto: MeshInstance3D
var _molas: SpringBoneSimulator3D
var _cara := {}            # forma -> peso atual
var _pedidos := {}         # forma pedida por express -> [peso, até quando (_t)]
var _piscar_em := 2.0
var _piscar_t := -1.0
var _pos_antes := Vector3.INF
## Distância (m) até onde cabelo, saia e capa balançam e o rosto se mexe.
const MOLAS_MAX := 16.0

## Expressão por um tempo: "feliz", "bravo", "triste", "boca" (aberta) ou "pisca".
func express(p_name: String, weight: float, seconds: float) -> void:
	_pedidos[p_name] = [clampf(weight, 0.0, 1.0), _t + seconds]

## Piscar, a expressão do momento (esforço no golpe, dor, desmaio) e o liga-desliga das molas por distância.
func _rosto_advance(delta: float) -> void:
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	var perto := cam != null and cam.global_position.distance_to(global_position) < MOLAS_MAX * maxf(1.0, 40.0 / maxf(cam.fov, 1.0) * 0.6)
	if _molas != null:
		if _molas.active != perto:
			_molas.active = perto
			if perto:
				_molas.reset()
		elif perto and _pos_antes != Vector3.INF and _pos_antes.distance_to(global_position) > 2.5:
			_molas.reset()   # teleporte: o pano não é arrastado pelo mapa
	_pos_antes = global_position if is_inside_tree() else Vector3.INF
	if _rosto == null or not perto:
		return
	var alvo := {}
	for k in _pedidos.keys():
		if _t > float(_pedidos[k][1]):
			_pedidos.erase(k)
		else:
			alvo[k] = float(_pedidos[k][0])
	if _down:
		alvo["pisca"] = 1.0
	elif _hurt >= 0.0:
		alvo["triste"] = 0.8
		alvo["pisca"] = 0.6
	elif not _act.is_empty() and bool(_act.get("guard", true)):
		alvo["bravo"] = 0.8
		var u := _act_u()
		alvo["boca"] = 0.55 * smoothstep(0.2, 0.4, u) * (1.0 - smoothstep(0.55, 0.8, u))
	elif combat:
		alvo["bravo"] = 0.45
	_piscar_em -= delta
	if _piscar_em <= 0.0:
		_piscar_em = randf_range(2.2, 5.5)
		_piscar_t = 0.0
	if _piscar_t >= 0.0:
		_piscar_t += delta
		alvo["pisca"] = maxf(float(alvo.get("pisca", 0.0)), 1.0 - absf(_piscar_t / 0.08 - 1.0))
		if _piscar_t > 0.16:
			_piscar_t = -1.0
	for k in ["pisca", "feliz", "bravo", "triste", "boca"]:
		var v := float(_cara.get(k, 0.0))
		var n: float = lerpf(v, float(alvo.get(k, 0.0)), 1.0 if k == "pisca" else clampf(delta * 12.0, 0.0, 1.0))
		if absf(n - v) > 0.002 or (n != v and n in [0.0, 1.0]):
			var i := _rosto.find_blend_shape_by_name(k)
			if i >= 0:
				_rosto.set_blend_shape_value(i, n)
			_cara[k] = n

# ---------------- estados do corpo inteiro (D186) ----------------
## Caído (morto, ou derrubado como o Caio) ou de pé. A queda e o levantar são animações
## autorais; a arma escapa da mão, cai deitada ao lado e volta à mão ao levantar. instant: já no estado, sem a queda (quem aparece na tela já caído).
## dead: a cor bem apagada (derrubado: um pouco).
func set_down(down: bool, dead := true, instant := false) -> void:
	_down_dead = dead
	if down == _down:
		return
	_down = down
	_rising = not down
	if down:
		# golpe ou gole em curso (cai no meio dele, o que é comum): a ação mistura de volta à postura e o frasco desce
		_end_action()
		_act_holding = false
		if not instant and _drink_t >= 0.0:
			_drink_t = maxf(_drink_t, DRINK_LEN * 0.8)
		else:
			_drink_t = -1.0
			if _flask:
				_flask.scale = Vector3.ZERO
		_fall_side = -1.0 if grip.get("hand", "r") == "l" else 1.0
		if instant:
			_dp = 2.0
			_dp_keys = []
			_drop_weapon(true)
			_fade_w = 1.0 if dead else 0.5
		else:
			_dp_keys = _fall_keys(_dp)
			_dp_t = 0.0
	else:
		_pick_t = -1.0
		if instant:
			_dp = 0.0
			_dp_keys = []
			_remove_dropped()
			_fade_w = 0.0
		else:
			_dp_keys = _rise_keys(_dp)
			_dp_t = 0.0

## Caído ou ainda caindo/levantando (o corpo não vira para onde desliza nem para o alvo).
func is_down() -> bool:
	return _down or _dp > 0.01

## Segundos até o corpo terminar de se levantar (0 = de pé).
func rise_seconds() -> float:
	if _down or _dp_keys.is_empty():
		return 0.0
	return maxf(0.0, float(_dp_keys[_dp_keys.size() - 1][0]) - _dp_t)

## Desfaz o corpo em brasas (teleporte, renascer longe, saída do mapa); no fim fica invisível até appear().
func vanish(secs := 0.3) -> void:
	_vanish_t = 0.0
	_vanish_len = maxf(0.05, secs)
	_form_t = -1.0
	# o gole acaba aqui: o frasco some junto (senão volta na mão ao formar no lugar novo; D187)
	_drink_t = -1.0
	if _flask:
		_flask.scale = Vector3.ZERO

## Forma o corpo em brasas, dos pés para cima (chegada ao mapa, fim do teleporte). crouched: forma agachado e
## então se levanta (renascer no posto, depois da queda do grupo no calabouço).
func appear(secs := 0.4, crouched := false) -> void:
	_vanish_t = -1.0
	_hidden = false
	if model:
		model.visible = true
	_form_t = 0.0
	_form_len = maxf(0.05, secs)
	if crouched:
		_remove_dropped()
		_pick_t = -1.0
		_fade_w = 0.0   # corpo novo: sem a cor apagada de quem caiu
		_dp = 1.0
		_dp_t = 0.0
		_dp_keys = [] if _down else _rise_keys(1.0)

## Bebe um tônico (evento drink): a mão livre leva o frasco à boca sem largar a arma (vermelho: vida; azul: mana),
## a cabeça vai para trás no gole e o frasco some no fim.
func play_drink(kind: String) -> void:
	if is_down() or _hidden or skel == null:
		return
	_drink_kind = kind
	_ensure_flask()
	_drink_t = 0.0

## Segundos até o fim do gole (a faísca da cor sobe nessa hora; world.gd).
func drink_spark_in() -> float:
	return maxf(0.0, DRINK_LEN * 0.74 - _drink_t) if _drink_t >= 0.0 else 0.0

## Curvas de _dp no tempo: [instante (s), _dp, curva até ele]. A animação de queda (death) toca por _dp.
const FALL_CLIP := 1.75     # trecho da animação de queda que é usado (o resto é o corpo já parado no chão)
static func _fall_keys(d0: float) -> Array:
	var ks := [[0.0, d0, ""]]
	var t := 0.0
	if d0 < 1.0:
		t += 0.34 * (1.0 - d0)
		ks.append([t, 1.0, "lin"])
	ks.append([t + 0.52 * clampf(2.0 - maxf(d0, 1.0), 0.05, 1.0), 2.0, "lin"])
	return ks

static func _rise_keys(d0: float) -> Array:
	var ks := [[0.0, d0, ""]]
	var t := 0.0
	if d0 > 1.0:
		t += 0.55 * (d0 - 1.0)
		ks.append([t, 1.0, "io"])
	t += 0.55 * clampf(minf(d0, 1.0), 0.05, 1.0)
	ks.append([t, 0.0, "io"])
	return ks

static func _keys_eval(ks: Array, t: float) -> float:
	if ks.is_empty():
		return 0.0
	if t <= float(ks[0][0]):
		return float(ks[0][1])
	for i in range(1, ks.size()):
		var t1 := float(ks[i][0])
		if t <= t1:
			var t0 := float(ks[i - 1][0])
			var u := clampf((t - t0) / maxf(t1 - t0, 1e-4), 0.0, 1.0)
			match str(ks[i][2]):
				"in":
					u = u * u
				"out":
					u = 1.0 - (1.0 - u) * (1.0 - u)
				"io":
					u = u * u * (3.0 - 2.0 * u)
			return lerpf(float(ks[i - 1][1]), float(ks[i][1]), u)
	return float(ks[ks.size() - 1][1])

## Avança queda/levantar, desfazer/formar, arma caindo/voltando, bebida e cor (a cada quadro, mesmo fora da tela).
func _body_advance(delta: float) -> void:
	var dissolve := 0.0
	var up := 1.0
	if _vanish_t >= 0.0:
		_vanish_t += delta
		dissolve = clampf(_vanish_t / _vanish_len, 0.0, 1.0)
		if _vanish_t >= _vanish_len:
			_vanish_t = -1.0
			_hidden = true
			model.visible = false
			_remove_dropped()   # a arma caída se desfaz junto com o corpo
	elif _hidden:
		dissolve = 1.0
	elif _form_t >= 0.0:
		_form_t += delta
		dissolve = 1.0 - clampf(_form_t / _form_len, 0.0, 1.0)
		up = -1.0
		if _form_t >= _form_len:
			_form_t = -1.0
			dissolve = 0.0
	# queda e levantar; o levantar espera o corpo terminar de se formar
	var busy := _hidden or _vanish_t >= 0.0 or _form_t >= 0.0
	if not _dp_keys.is_empty() and not busy:
		_dp_t += delta
		_dp = _keys_eval(_dp_keys, _dp_t)
		if _dp_t >= float(_dp_keys[_dp_keys.size() - 1][0]):
			_dp = float(_dp_keys[_dp_keys.size() - 1][1])
			_dp_keys = []
	if _down and _dp > 0.5:
		_drop_weapon(false)   # a mão solta a arma quando o corpo cede
	if not _down and _dropped != null and _pick_t < 0.0 and not busy and _drop_t < 0.0:
		_pick_t = 0.0
		_pick_from = _dropped.transform
	_drop_advance(delta)
	if _drink_t >= 0.0:
		_drink_t += delta
		if _drink_t >= DRINK_LEN:
			_drink_t = -1.0
			if _flask:
				_flask.scale = Vector3.ZERO
	var fade_to := (1.0 if _down_dead else 0.5) if _down else 0.0
	_fade_w = move_toward(_fade_w, fade_to, delta * (1.1 if _down else 2.2))
	_fx_set(_fade_w, dissolve, up)

# ---------------- a arma caída ----------------
## A arma escapa da mão: uma cópia dela cai e fica deitada no chão ao lado do corpo (do lado da mão da arma, ao
## longo do corpo), e a da mão some até o levantar.
func _drop_weapon(instant: bool) -> void:
	if weapon_mesh == null or _dropped != null or not weapon_mesh.visible or not is_inside_tree():
		return
	# a cópia sai com os materiais compartilhados (o efeito em curso volta a pegar tudo no quadro seguinte)
	_fx_refresh()
	var gt := weapon_mesh.global_transform
	var d := weapon_mesh.duplicate() as Node3D
	add_child(d)
	d.global_transform = gt
	_dropped = d
	weapon_mesh.visible = false
	if arrow_node:
		arrow_node.visible = false
	_drop_from = d.transform
	_drop_to = _drop_rest(_drop_from.basis.get_scale())
	if instant:
		d.transform = _drop_to
		_drop_t = -1.0
	else:
		_drop_t = 0.0

## Onde a arma fica no chão (espaço do personagem): deitada (a face larga para cima, encostada no chão), ao longo do
## corpo, do lado da mão da arma e com o meio dela ao lado do quadril.
func _drop_rest(sc: Vector3) -> Transform3D:
	var box := _weapon_box()
	var side := -_fall_side
	var axis := Vector3(side * 0.28, 0.0, 1.0).normalized()
	var b := _wbasis(axis, Vector3(1.0, 0.0, 0.0).rotated(Vector3.UP, atan2(axis.x, axis.z)))
	var mid := (box.position.y + box.size.y * 0.5) * sc.y
	var p := Vector3(side * 0.42, -box.position.x * sc.x + 0.004, 0.05) - axis * mid
	return Transform3D(Basis(b.x * sc.x, b.y * sc.y, b.z * sc.z), p)

## Caixa da arma no espaço do modelo dela (y = eixo, para a ponta), pelas caixas das malhas.
func _weapon_box() -> AABB:
	var out := AABB()
	var first := true
	if weapon_mesh == null:
		return out
	for mi in weapon_mesh.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if m.mesh == null:
			continue
		var xf := Transform3D.IDENTITY
		var n: Node = m
		while n != null and n != weapon_mesh:
			if n is Node3D:
				xf = (n as Node3D).transform * xf
			n = n.get_parent()
		var box: AABB = xf * m.get_aabb()
		out = box if first else out.merge(box)
		first = false
	return out

## Cai acelerando até o chão (e assenta); ao levantar, sobe do chão para a mão e volta a ser a arma da mão.
func _drop_advance(delta: float) -> void:
	if _dropped == null:
		return
	if _drop_t >= 0.0:
		_drop_t += delta
		var u := clampf(_drop_t / 0.32, 0.0, 1.0)
		var p: Vector3 = _drop_from.origin.lerp(_drop_to.origin, u)
		p.y = lerpf(_drop_from.origin.y, _drop_to.origin.y, u * u)
		if _drop_t > 0.32:
			p.y += 0.035 * sin(clampf((_drop_t - 0.32) / 0.12, 0.0, 1.0) * PI)
		var q := _drop_from.basis.get_rotation_quaternion().slerp(_drop_to.basis.get_rotation_quaternion(), smoothstep(0.0, 1.0, u))
		var sc := _drop_from.basis.get_scale()
		_dropped.transform = Transform3D(Basis(q).scaled(sc), p)
		if _drop_t >= 0.44:
			_drop_t = -1.0
			_dropped.transform = _drop_to
	elif _pick_t >= 0.0 and weapon_mesh != null:
		_pick_t += delta
		var u2 := smoothstep(0.0, 1.0, clampf(_pick_t / 0.3, 0.0, 1.0))
		var hand: Transform3D = global_transform.affine_inverse() * weapon_mesh.global_transform
		var q2 := _pick_from.basis.get_rotation_quaternion().slerp(hand.basis.get_rotation_quaternion(), u2)
		_dropped.transform = Transform3D(Basis(q2).scaled(_pick_from.basis.get_scale()), _pick_from.origin.lerp(hand.origin, u2))
		if _pick_t >= 0.3:
			_remove_dropped()

func _remove_dropped() -> void:
	_drop_t = -1.0
	_pick_t = -1.0
	if _dropped != null:
		_dropped.queue_free()
		_dropped = null
		_fx_refresh()
	if weapon_mesh:
		weapon_mesh.visible = true

static func _wbasis(axis: Vector3, edge: Vector3) -> Basis:
	var y := axis.normalized()
	var x := (edge - y * edge.dot(y)).normalized()
	return Basis(x, y, x.cross(y))

# ---------------- o frasco do tônico ----------------
## Mão da bebida: a contrária à da arma.
func _drink_side() -> String:
	return "r" if grip.get("hand", "r") == "l" else "l"

func _ensure_flask() -> void:
	var side := _drink_side()
	if _flask == null:
		var sgn := 1.0 if side == "l" else -1.0
		_flask = Node3D.new()
		_hang(side + "_hand", _flask, _grip_basis("", side), Vector3(_palm * 0.92 * sgn, -_palm * 0.34, 0.012), false)
	for ch in _flask.get_children():
		_flask.remove_child(ch)
		ch.queue_free()
	var s := Skins.of("wand_t1").duplicate()
	s["gem"] = Color("#e0303a") if _drink_kind != "mp" else Color("#3a6ae6")
	s["gem_glow"] = 0.5
	_flask.add_child(Gear.piece("frasco|" + _drink_kind, func():
		var n := Node3D.new()
		Gear.authored(n, "flask", s)
		return n))
	_flask.scale = Vector3.ZERO
	_fx_refresh()

# ---------------- efeitos de cor do corpo: apagado e brasas (D186) ----------------
## Variante de cada shader do corpo com os efeitos (fx_body.gdshaderinc). O renderizador de compatibilidade não tem
## uniformes por instância e os materiais são compartilhados entre personagens: enquanto um efeito dura, este
## personagem usa cópias com a variante; no fim volta aos compartilhados.
const FX_SHADERS := {
	"res://shaders/toon_tex.gdshader": preload("res://shaders/toon_tex_fx.gdshader"),
	"res://shaders/toon_tex_2s.gdshader": preload("res://shaders/toon_tex_2s_fx.gdshader"),
	"res://shaders/toon_face.gdshader": preload("res://shaders/toon_face_fx.gdshader"),
	"res://shaders/toon_hair.gdshader": preload("res://shaders/toon_hair_fx.gdshader"),
	"res://shaders/face_lines.gdshader": preload("res://shaders/face_lines_fx.gdshader"),
	"res://shaders/toon.gdshader": preload("res://shaders/toon_fx.gdshader"),
	"res://shaders/toon_vc.gdshader": preload("res://shaders/toon_vc_fx.gdshader"),
	"res://shaders/toon_vc_spin.gdshader": preload("res://shaders/toon_vc_spin_fx.gdshader"),
	"res://shaders/outline.gdshader": preload("res://shaders/outline_fx.gdshader"),
	"res://shaders/outline_self.gdshader": preload("res://shaders/outline_self_fx.gdshader"),
}
const EMBER := Color(1.0, 0.62, 0.25)
var _fx_slots := []    # [MeshInstance3D, superfície (−1 = material_override), material compartilhado]
var _fx_copies := []   # cópias em uso
var _fx_alpha := {}    # cópia de StandardMaterial3D (brilho dos olhos) -> alfa original
var _fx_last := Vector3(-1.0, -1.0, 0.0)

## Aplica apagado (0..1) e desfazer (0..1; up: 1 some pelos pés, −1 forma pelos pés) no corpo, na arma, nos
## acessórios, no frasco e na arma caída.
func _fx_set(fade: float, dissolve: float, up := 1.0) -> void:
	if _fx_dbg.x >= 0.0:
		fade = _fx_dbg.x
		dissolve = _fx_dbg.y
		up = _fx_dbg.z
	if fade <= 0.001 and dissolve <= 0.001:
		if not _fx_slots.is_empty():
			_fx_restore()
		_fx_last = Vector3(-1.0, -1.0, 0.0)
		return
	if _fx_slots.is_empty():
		_fx_capture()
	var now := Vector3(fade, dissolve, up)
	if now.is_equal_approx(_fx_last) and dissolve <= 0.001:
		return
	_fx_last = now
	var base := global_position if is_inside_tree() else Vector3.ZERO
	var height := 1.6 * maxf(0.2, scale.x)
	for m in _fx_copies:
		if m is ShaderMaterial:
			var sm := m as ShaderMaterial
			sm.set_shader_parameter("fx_fade", fade)
			sm.set_shader_parameter("fx_dissolve", dissolve)
			sm.set_shader_parameter("fx_base", base)
			sm.set_shader_parameter("fx_up", up)
			sm.set_shader_parameter("fx_height", height)
			sm.set_shader_parameter("fx_edge", EMBER)
		elif m is StandardMaterial3D:
			var c: Color = (m as StandardMaterial3D).albedo_color
			c.a = float(_fx_alpha.get(m, 1.0)) * (1.0 - smoothstep(0.15, 0.5, dissolve))
			(m as StandardMaterial3D).albedo_color = c

## Troca os materiais compartilhados por cópias com a variante dos efeitos (uma cópia por material).
func _fx_capture() -> void:
	var map := {}
	var roots: Array = [model]
	if _dropped != null:
		roots.append(_dropped)
	for r in roots:
		if r == null:
			continue
		for node in (r as Node).find_children("*", "MeshInstance3D", true, false):
			var mi := node as MeshInstance3D
			if mi.material_override != null:
				var c := _fx_copy(mi.material_override, map)
				if c != null:
					_fx_slots.append([mi, -1, mi.material_override])
					mi.material_override = c
				continue
			if mi.mesh == null:
				continue
			for i in mi.mesh.get_surface_count():
				var src := mi.get_surface_override_material(i)
				if src == null:
					continue
				var c2 := _fx_copy(src, map)
				if c2 != null:
					_fx_slots.append([mi, i, src])
					mi.set_surface_override_material(i, c2)

func _fx_copy(mat: Material, map: Dictionary) -> Material:
	if map.has(mat):
		return map[mat]
	var out: Material = null
	if mat is ShaderMaterial and (mat as ShaderMaterial).shader != null and FX_SHADERS.has((mat as ShaderMaterial).shader.resource_path):
		var src := mat as ShaderMaterial
		var sm := ShaderMaterial.new()
		sm.shader = FX_SHADERS[src.shader.resource_path]
		for u in src.shader.get_shader_uniform_list():
			var nm: String = u["name"]
			sm.set_shader_parameter(nm, src.get_shader_parameter(nm))
		sm.render_priority = src.render_priority
		if src.next_pass != null:
			var np := _fx_copy(src.next_pass, map)
			sm.next_pass = np if np != null else src.next_pass
		out = sm
	elif mat is StandardMaterial3D and (mat as StandardMaterial3D).transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
		out = mat.duplicate()
		_fx_alpha[out] = (mat as StandardMaterial3D).albedo_color.a
	if out != null:
		map[mat] = out
		_fx_copies.append(out)
	return out

## Volta aos materiais compartilhados.
func _fx_restore() -> void:
	for sl in _fx_slots:
		var mi: MeshInstance3D = sl[0]
		if not is_instance_valid(mi):
			continue
		if int(sl[1]) < 0:
			mi.material_override = sl[2]
		else:
			mi.set_surface_override_material(int(sl[1]), sl[2])
	_fx_slots.clear()
	_fx_copies.clear()
	_fx_alpha.clear()

## Malhas novas (arma caída, frasco) entram no efeito em curso.
func _fx_refresh() -> void:
	if _fx_slots.is_empty():
		return
	_fx_restore()
	_fx_last = Vector3(-1.0, -1.0, 0.0)

## Para capturas de teste: congela num estado conhecido (velocidade em m/s do mundo, fase da passada 0..1, combate,
## instante 0..1 do movimento ou −1, a variação do ataque básico e, se dado, outro movimento de Moves).
func debug_pose(p_speed: float, phase01: float, p_combat: bool, attack_t := -1.0, variant := 0, motion := {}) -> void:
	debug_freeze = true
	_down = false
	_dp = 0.0
	_dp_keys = []
	_drink_t = -1.0
	_remove_dropped()
	_fx_dbg = Vector3(-1.0, 0.0, 1.0)
	_fx_set(0.0, 0.0)
	_mdir = move_dir
	_back = _mdir.y < -0.35
	speed = p_speed
	combat = p_combat
	_speed_s = p_speed / maxf(0.2, scale.x)
	_amp = smoothstep(0.04, 0.55, _speed_s)
	_run = _run_target()
	_combat_w = 1.0 if p_combat else 0.0
	_carry_w = 1.0 if _stance()[2] != "" else 0.0
	_phase = phase01 * TAU
	_hurt = -1.0
	_act = {}
	for s in _slots:
		s["w"] = 0.0
		s["to"] = 0.0
	if attack_t >= 0.0:
		debug_motion(motion if not motion.is_empty() else Moves.basic(Moves.category(weapon_family), variant), attack_t)
		return
	_two_w = _two_target()
	_pose()

## Para capturas de teste: congela um movimento no instante t (0..1), por cima do estado deixado por debug_pose.
func debug_motion(m: Dictionary, t: float) -> void:
	debug_freeze = true
	_act = {}
	for s in _slots:
		s["w"] = 0.0
		s["to"] = 0.0
	if not m.is_empty():
		_start_action(m)
		_act_t = clampf(t, 0.0, 1.0) * float(m.get("dur", 0.5))
		_slots[_slot]["w"] = 1.0
		_slots[_slot]["ct"] = Moves.clip_time(m, clampf(t, 0.0, 1.0))
	_two_w = _two_target()
	_pose()

## Para capturas de teste (D186): congela um estado do corpo no instante u (0..1) — "queda", "caido", "levantar" (do
## chão), "levantar_agachado" (renascer no posto), "beber", "beber_mana", "desfazer", "formar" e "apagado".
func debug_state(kind: String, u: float) -> void:
	debug_freeze = true
	_act = {}
	for s in _slots:
		s["w"] = 0.0
		s["to"] = 0.0
	_drink_t = -1.0
	_remove_dropped()
	_fx_dbg = Vector3(-1.0, 0.0, 1.0)
	_down = false
	_down_dead = true
	_rising = false
	_dp = 0.0
	_dp_keys = []
	_fall_side = -1.0 if grip.get("hand", "r") == "l" else 1.0
	var fade := 0.0
	match kind:
		"queda":
			_down = true
			_dp = u * 2.0
			fade = clampf(u * 1.2, 0.0, 1.0)
		"caido":
			_down = true
			_dp = 2.0
			fade = 1.0
		"levantar", "levantar_agachado":
			_rising = true
			var ks2 := _rise_keys(2.0 if kind == "levantar" else 1.0)
			_dp = _keys_eval(ks2, u * float(ks2[ks2.size() - 1][0]))
			fade = clampf(1.0 - u * 2.0, 0.0, 1.0) if kind == "levantar" else 0.0
		"beber", "beber_mana":
			_drink_kind = "mp" if kind == "beber_mana" else "hp"
			_ensure_flask()
			_drink_t = u * DRINK_LEN
		"desfazer":
			_fx_dbg = Vector3(0.0, u, 1.0)
		"formar":
			_fx_dbg = Vector3(0.0, 1.0 - u, -1.0)
		"apagado":
			fade = 1.0
	_pose()
	if (kind == "queda" and _dp > 0.5) or kind == "caido" or (kind == "levantar" and u < 0.12):
		_drop_weapon(true)
	_fade_w = fade
	_fx_set(fade, 0.0, 1.0)

# ---------------- quadro a quadro ----------------
# Desempenho: fora do campo de visão ninguém recalcula a pose; de longe, em quadros alternados (LOD); no modo leve,
# personagens a mais de anim_max_dist metros da câmera ficam na última pose.
static var anim_max_dist := 0.0  # 0 = sem limite
var _skip := 0

func _should_pose() -> bool:
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	if cam == null:
		return true
	var head := global_position + Vector3(0, 1.0, 0)
	var d := cam.global_position.distance_to(head)
	if anim_max_dist > 0.0 and d > anim_max_dist:
		return false
	if d < 4.0:
		return true
	if not cam.is_position_in_frustum(head):
		return false
	_skip += 1
	return d < 26.0 or _skip % (2 if d < 45.0 else 4) == 0

func _process(delta: float) -> void:
	if skel == null:
		return
	_t += delta
	if debug_freeze:
		_pose()
		return
	_body_advance(delta)
	_act_advance(delta * _stop_k())
	var sc := maxf(0.2, scale.x)
	_speed_s = lerpf(_speed_s, speed / sc, clampf(delta * 10.0, 0.0, 1.0))
	_amp = lerpf(_amp, smoothstep(0.04, 0.55, _speed_s), clampf(delta * 10.0, 0.0, 1.0))
	_run = lerpf(_run, _run_target(), clampf(delta * 6.0, 0.0, 1.0))
	var fighting := not _act.is_empty() and bool(_act.get("guard", true))
	_combat_w = lerpf(_combat_w, 1.0 if combat or fighting else 0.0, clampf(delta * 5.0, 0.0, 1.0))
	_carry_w = 1.0 if _stance()[2] != "" else 0.0
	var ma := lerp_angle(atan2(_mdir.x, _mdir.y), atan2(move_dir.x, move_dir.y), clampf(delta * 6.0, 0.0, 1.0))
	_mdir = Vector2(sin(ma), cos(ma))
	# de costas, a passada de frente tocada ao contrário (o pé de apoio vem de trás para a frente)
	if _mdir.y < -0.35:
		_back = true
	elif _mdir.y > -0.15:
		_back = false
	# salto e investida: o corpo desliza com as pernas da ação; a passada não corre junto
	if _act.is_empty() or not bool(_act.get("force_legs", false)):
		var cycle := cycle_now()
		_phase += (TAU * _speed_s * delta / cycle) * (-1.0 if _back else 1.0) + absf(turn) * delta * 1.4 * (1.0 - _amp)
	_lean_f = lerpf(_lean_f, clampf(accel * 0.008, -0.1, 0.08), clampf(delta * 6.0, 0.0, 1.0))
	_lean_s = lerpf(_lean_s, clampf(-turn * speed * 0.016, -0.2, 0.2), clampf(delta * 6.0, 0.0, 1.0))
	_two_w = lerpf(_two_w, _two_target(), clampf(delta * 9.0, 0.0, 1.0))
	# olhar
	var yaw_t := 0.0
	var pitch_t := 0.0
	if _look_w > 0.01:
		var local := global_transform.affine_inverse() * _look_pos
		var yy := atan2(local.x, local.z)
		if absf(yy) < 1.9:
			yaw_t = clampf(yy, -1.0, 1.0) * _look_w
			pitch_t = clampf(atan2(local.y - 1.35, maxf(0.3, Vector2(local.x, local.z).length())), -0.45, 0.4) * _look_w
	_look_yaw = lerpf(_look_yaw, yaw_t, clampf(delta * 5.0, 0.0, 1.0))
	_look_pitch = lerpf(_look_pitch, pitch_t, clampf(delta * 5.0, 0.0, 1.0))
	if _hurt >= 0.0:
		_hurt += delta * _stop_k()
		if _hurt > 0.42:
			_hurt = -1.0
	if _should_pose():
		_pose()
	_rosto_advance(delta)

func _act_advance(delta: float) -> void:
	for i in 2:
		var s: Dictionary = _slots[i]
		s["w"] = move_toward(float(s["w"]), float(s["to"]), delta / (IN_LEN if float(s["to"]) > 0.5 else OUT_LEN))
		if float(s["to"]) < 0.5 and float(s["w"]) > 0.0:
			s["ct"] = float(s["ct"]) + delta * float(s["rate"])
	if _act.is_empty():
		return
	var dur := float(_act["dur"])
	_act_t += delta
	var cur: Dictionary = _slots[_slot]
	if _act_holding:
		var h := float(_act["hold"]) * dur
		if _act_t >= h:
			_act_t = h
			if _t > _act_hold_until:
				_act_holding = false
	# andando, as pernas são da passada; parado (ou na investida), da ação
	var legs := 1.0 if _speed_s < 0.35 or bool(_act.get("force_legs", false)) else 0.0
	cur["legs"] = move_toward(float(cur["legs"]), legs, delta * 6.0)
	if _act_t >= dur:
		_end_action()
		return
	cur["ct"] = Moves.clip_time(_act, _act_u())
	if _act_holding and _act_t >= float(_act["hold"]) * dur - 1e-3:
		# segurando a conjuração: a animação respira em volta do ponto de espera
		cur["ct"] = float(cur["ct"]) - 0.13 * (0.5 - 0.5 * cos(_t * 5.0))

func _act_u() -> float:
	if _act.is_empty():
		return 1.0
	return clampf(_act_t / maxf(float(_act["dur"]), 0.05), 0.0, 1.0)

## Segunda mão no cabo: na guarda e nos golpes das armas de duas mãos.
func _two_target() -> float:
	if not grip.has("two") or _dp > 0.001:
		return 0.0
	if not _act.is_empty():
		return 0.0 if str(_act["clip"][0]) in ["cast_shoot", "cast_raise", "cast_long", "cast_summon", "cheer", "taunt"] or str(_act["clip"][0]).begins_with("staff_") else 1.0
	if weapon_family == "staff_2h":
		return 0.0
	return maxf(_combat_w, _amp * _carry_w)

## Aplica a pose do instante: os tempos e pesos na árvore e, por cima, os ajustes que dependem do mundo.
func _pose() -> void:
	if tree == null:
		return
	var u := fposmod(_phase / TAU, 1.0)
	var fallen := clampf(_dp / 0.25, 0.0, 1.0) if not _rising else clampf(_dp / 0.5, 0.0, 1.0)
	var st := _stance()
	_seek("idle", fmod(_t + _idle_off, _len(st[0])))
	_clip("guard", st[1])
	_seek("guard", fmod(_t + _idle_off, _len(st[1])))
	var gait := "staff_run" if weapon_family == "staff_2h" else "jog"
	_seek("walk", fposmod(u + float(GAIT["walk"]), 1.0) * _len("walk"))
	_seek("run", fposmod(u + float(GAIT[gait]), 1.0) * _len(gait))
	_mix("m_stand", _combat_w)
	_mix("m_gait", _run)
	var side := _side_w()
	if side > 0.0:
		var sc := "strafe_l" if _mdir.x > 0.0 else "strafe_r"
		_clip("side", sc)
		_seek("side", fposmod((-u if _back else u) + float(GAIT[sc]), 1.0) * _len(sc))
	_mix("m_side", side)
	_mix("m_move", _amp * lerpf(1.0, SIDE_AMP, side))
	_seek("carry", fmod(_t + _idle_off, _len(st[2] if st[2] != "" else st[1])))
	_mix("m_carry", _carry_w * _amp * 0.85)
	for i in 2:
		var s: Dictionary = _slots[i]
		var w := smoothstep(0.0, 1.0, float(s["w"]))
		if w > 0.0:
			var id := str(i)
			var clip := String(((tree.tree_root as AnimationNodeBlendTree).get_node("a_up" + id) as AnimationNodeAnimation).animation)
			var ct := clampf(float(s["ct"]), 0.0, _len(clip) - 0.001)
			_seek("low" + id, ct)
			_seek("up" + id, ct)
		_mix("m_low%d" % i, w * float(s["legs"]))
		_mix("m_up%d" % i, w)
	if _hurt >= 0.0:
		_seek("hurt", minf(_hurt, 0.32))
	_mix("m_hurt", (smoothstep(0.0, 0.06, _hurt) * (1.0 - smoothstep(0.2, 0.42, _hurt)) * (0.75 if _act.is_empty() else 0.4)) if _hurt >= 0.0 else 0.0)
	if fallen > 0.0:
		if _rising:
			_clip("fall", "get_up")
			_seek("fall", (1.0 - _dp * 0.5) * _len("get_up") * 0.98)
		else:
			_clip("fall", "death")
			_seek("fall", _dp * 0.5 * FALL_CLIP)
	_mix("m_fall", fallen)
	tree.advance(0.0)
	_overlay(fallen)

## Em descanso a arma não cruza o corpo nem a saia: gira na mão até a direção REST_AIM da categoria (x = para fora,
## y = para cima, z = para a frente do personagem). Em guarda, andando ou golpeando volta à empunhadura de sempre.
const REST_AIM := {"one": Vector3(0.42, -0.42, 0.8), "javelin": Vector3(0.12, 1.0, 0.08), "spear": Vector3(0.12, 1.0, 0.08)}

func _rest_weapon(up: float) -> void:
	if grip_node == null or weapon_holder == null:
		return
	grip_node.basis = Basis.IDENTITY
	var aim: Vector3 = REST_AIM.get(Moves.category(weapon_family), Vector3.ZERO) if weapon_family != "" else Vector3.ZERO
	var w := (1.0 - _combat_w) * (1.0 - _amp) * up
	for s in _slots:
		w *= 1.0 - float(s["w"])
	if aim == Vector3.ZERO or w < 0.01:
		return
	var side := str(grip["hand"])
	if side == "r":
		aim.x = -aim.x
	var g := (skel.get_bone_global_pose(bones[side + "_hand"]["idx"]).basis * weapon_holder.transform.basis).orthonormalized()
	var to := (g.inverse() * aim).normalized()
	grip_node.basis = Basis(Quaternion.IDENTITY.slerp(Quaternion(Vector3.UP, to), smoothstep(0.0, 1.0, w)))

## Queixo e olhos na horizontal: as animações de guarda baixam a cabeça e o rosto sumia da câmera do jogo. Parado ou
## andando, a cabeça volta quase toda ao prumo, um pouco erguida; nos golpes, a animação manda. Na seleção e na
## criação, o rosto acompanha a câmera.
func _nivelar_cabeca(up: float) -> void:
	var w := up * (0.7 if olhar_camera == null else 1.0)
	if not _act.is_empty():
		w *= 0.25
	if _hurt >= 0.0 or w < 0.01:
		return
	var i: int = bones["head"]["idx"]
	var rest := skel.get_bone_global_rest(i).basis.orthonormalized()
	var g := skel.get_bone_global_pose(i)
	var f := (g.basis.orthonormalized() * rest.inverse()) * Vector3(0, 0, 1)
	var yaw := atan2(f.x, f.z) * 0.6
	var pitch := 0.07
	if olhar_camera != null and is_inside_tree() and olhar_camera.is_inside_tree():
		var l := skel.global_transform.affine_inverse() * olhar_camera.global_position - g.origin
		yaw = clampf(atan2(l.x, l.z), -0.95, 0.95)
		pitch = clampf(atan2(l.y, Vector2(l.x, l.z).length()), -0.25, 0.3)
	var alvo := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, -pitch)
	var n: int = bones["neck"]["idx"]
	_set_global_rot(n, Basis(Vector3.UP, yaw * 0.45) * skel.get_bone_global_rest(n).basis.orthonormalized(), w * 0.55)
	_set_global_rot(i, alvo * rest, w)

## Ajustes por cima da animação: inclinação nas curvas, cabeça que olha o alvo, segunda mão, gole, corda e flecha.
func _overlay(fallen: float) -> void:
	var head: int = bones["head"]["idx"]
	skel.set_bone_pose_scale(head, Vector3.ONE * HEAD_K)
	var up := 1.0 - fallen
	model.rotation = Vector3(_lean_f * up, 0.0, _lean_s * up)
	model.position.y = 0.06 * fallen   # deitado, o corpo tem espessura: apoia no chão em vez de afundar nele
	_nivelar_cabeca(up)
	if up > 0.01 and (absf(_look_yaw) > 0.01 or absf(_look_pitch) > 0.01):
		for p in [["neck", 0.35], ["head", 0.5]]:
			var i: int = bones[p[0]]["idx"]
			var g := skel.get_bone_global_pose(i)
			var r := Basis(Vector3.UP, _look_yaw * p[1] * up) * Basis(g.basis.x.normalized(), -_look_pitch * p[1] * up)
			_set_global_rot(i, r * g.basis, 1.0)
	if grip_node != null and grip.has("slide"):
		grip_node.position.y = 0.0
	_rest_weapon(up)
	if _two_w > 0.01 and grip.has("two") and weapon_mesh != null and weapon_mesh.visible:
		_second_hand(_two_w * up)
	if _shield != null:
		_level_shield()
	if _flask != null:
		_pose_drink(up)
	_string_pt = Vector3.INF
	var arrow_on := false
	if not _act.is_empty() and _act.has("arrow") and weapon_mesh != null and weapon_mesh.visible:
		var u := _act_u()
		if u >= float(_act["arrow"][0]) and u < float(_act["arrow"][1]):
			arrow_on = true
			_string_pt = _hand_point("l" if grip["hand"] == "r" else "r")
	if weapon_family == "javelin" and weapon_mesh != null and _dropped == null:
		var gone := not _act.is_empty() and _act.has("throw") and _act_u() >= float(_act["throw"][0]) and _act_u() < float(_act["throw"][1])
		weapon_mesh.visible = not gone
	if not string_parts.is_empty():
		_place_string()
	if arrow_node != null:
		arrow_node.visible = arrow_on
		if arrow_on:
			_place_arrow()

## Ponto da pega de uma mão (mundo).
func _hand_point(side: String) -> Vector3:
	var i: int = bones[side + "_hand"]["idx"]
	var rest := skel.get_bone_global_rest(i).basis.orthonormalized()
	var sgn := 1.0 if side == "l" else -1.0
	var k := 1.0 / model.scale.x
	return skel.global_transform * (skel.get_bone_global_pose(i) * (rest.inverse() * Vector3(_palm * 0.95 * sgn, -_palm * 0.3, 0.0) * k))

## Leva a mão livre ao cabo: o ponto do trecho permitido mais perto de onde a animação já a deixa.
func _second_hand(w: float) -> void:
	var side := "l" if grip["hand"] == "r" else "r"
	var a = _weapon_point_w(float(grip["two"][0]))
	var b = _weapon_point_w(float(grip["two"][1]))
	if a.is_empty() or b.is_empty():
		return
	var h := _hand_point(side)
	var p: Vector3 = Geometry3D.get_closest_point_to_segment(h, a[0], b[0])
	# longe demais, a animação não segura o cabo nesse instante: a mão fica dela
	w *= 1.0 - smoothstep(0.32, 0.5, h.distance_to(p) / maxf(0.2, scale.x))
	if w <= 0.01:
		return
	var i: int = bones[side + "_hand"]["idx"]
	var to_s := skel.global_transform.affine_inverse()
	var wrist := skel.get_bone_global_pose(i).origin + (to_s * p - to_s * h)
	var gh := skel.get_bone_global_pose(i).basis
	_ik_two_bone(side, wrist, w)
	# o eixo da pega acompanha o cabo
	var rest := skel.get_bone_global_rest(i).basis.orthonormalized()
	var thumb := (gh.orthonormalized() * (rest.inverse() * Vector3(0, 0, 1))).normalized()
	var ax: Vector3 = (to_s.basis * (a[1] as Vector3)).normalized()
	if thumb.dot(ax) < 0.0:
		ax = -ax
	_set_global_rot(i, Basis(_arc(thumb, ax)) * gh, w)

## [ponto do cabo (mundo), eixo da arma (mundo)] a y metros da origem da arma.
func _weapon_point_w(y: float) -> Array:
	if weapon_mesh == null or not weapon_mesh.is_inside_tree():
		return []
	var i: int = bones[str(grip["hand"]) + "_hand"]["idx"]
	var t: Transform3D = skel.global_transform * skel.get_bone_global_pose(i) * weapon_holder.transform * grip_node.transform * weapon_mesh.transform
	return [t * Vector3(0, y, 0), t.basis.y.normalized()]

static func _arc(a: Vector3, b: Vector3) -> Quaternion:
	var na := a.normalized()
	var nb := b.normalized()
	if na.dot(nb) < -0.9999:
		return Quaternion(na.cross(Vector3.UP if absf(na.y) < 0.9 else Vector3.RIGHT).normalized(), PI)
	return Quaternion(na, nb)

## Giro global (espaço do esqueleto) de um osso, misturado com a pose da animação.
func _set_global_rot(idx: int, basis_g: Basis, weight: float) -> void:
	var p := skel.get_bone_parent(idx)
	var pg := skel.get_bone_global_pose(p).basis.orthonormalized().get_rotation_quaternion() if p >= 0 else Quaternion.IDENTITY
	var q := (pg.inverse() * basis_g.orthonormalized().get_rotation_quaternion()).normalized()
	skel.set_bone_pose_rotation(idx, skel.get_bone_pose_rotation(idx).slerp(q, weight) if weight < 0.999 else q)

## Dois ossos até o pulso no ponto dado (espaço do esqueleto), com o cotovelo no plano em que a animação o deixou.
func _ik_two_bone(side: String, wrist: Vector3, weight: float) -> void:
	var iu: int = bones[side + "_upper_arm"]["idx"]
	var il: int = bones[side + "_lower_arm"]["idx"]
	var ih: int = bones[side + "_hand"]["idx"]
	var gu := skel.get_bone_global_pose(iu)
	var gl := skel.get_bone_global_pose(il)
	var gh := skel.get_bone_global_pose(ih)
	var sh := gu.origin
	var l1 := sh.distance_to(gl.origin)
	var l2 := gl.origin.distance_to(gh.origin)
	var to_t := wrist - sh
	var dd := clampf(to_t.length(), 0.01, (l1 + l2) * 0.999)
	var n := to_t.normalized()
	var pole := gl.origin - (sh + gh.origin) * 0.5
	var pp := pole - n * n.dot(pole)
	if pp.length() < 1e-3:
		pp = Vector3.DOWN - n * n.dot(Vector3.DOWN)
	pp = pp.normalized()
	var a := (l1 * l1 - l2 * l2 + dd * dd) / (2.0 * dd)
	var e2 := sh + n * a + pp * sqrt(maxf(0.0, l1 * l1 - a * a))
	_set_global_rot(iu, Basis(_arc(gl.origin - sh, e2 - sh)) * gu.basis, weight)
	gl = skel.get_bone_global_pose(il)
	gh = skel.get_bone_global_pose(ih)
	_set_global_rot(il, Basis(_arc(gh.origin - gl.origin, sh + n * dd - gl.origin)) * gl.basis, weight)

# ---------------- o gole ----------------
func _drink_u() -> float:
	return clampf(_drink_t / DRINK_LEN, 0.0, 1.0) if _drink_t >= 0.0 else -1.0

func _drink_weight() -> float:
	var u := _drink_u()
	return smoothstep(0.0, 0.25, u) * (1.0 - smoothstep(0.76, 1.0, u)) if u >= 0.0 and _flask != null else 0.0

## O frasco vai à boca: o braço livre sobe por IK até o rosto e o frasco vira no meio do gole.
func _pose_drink(up: float) -> void:
	var u := _drink_u()
	if u < 0.0:
		return
	_flask.scale = Vector3.ONE * smoothstep(0.02, 0.12, u) * (1.0 - smoothstep(0.86, 0.96, u))
	var w := _drink_weight() * up
	if w <= 0.001:
		return
	var side := _drink_side()
	var sgn := 1.0 if side == "l" else -1.0
	var tip := smoothstep(0.3, 0.46, u) * (1.0 - smoothstep(0.64, 0.78, u))
	var hd := skel.get_bone_global_pose(bones["head"]["idx"])
	var ih: int = bones[side + "_hand"]["idx"]
	var hb := hd.basis.orthonormalized()
	var axis := (hb * Vector3(-0.25 * sgn, lerpf(0.75, -0.35, tip), -0.75)).normalized()
	var mouth := hd.origin + hb * Vector3(0.0, 0.035, 0.125) * HEAD_K
	var grip_p := mouth - axis * 0.1
	var fing := (hb * Vector3(-sgn, 0.1, 0.25))
	fing = (fing - axis * axis.dot(fing)).normalized()
	# eixos da mão na pose T: dedos (sgn, 0, 0), polegar +Z
	var from := Basis(Vector3(sgn, 0, 0), Vector3(0, 0, 1).cross(Vector3(sgn, 0, 0)), Vector3(0, 0, 1))
	var to := Basis(fing, axis.cross(fing), axis)
	var hand := (to * from.inverse()) * skel.get_bone_global_rest(ih).basis.orthonormalized()
	var k := 1.0 / model.scale.x
	var off := (to * from.inverse()) * (Vector3(_palm * 0.92 * sgn, -_palm * 0.34, 0.012) * k)
	_ik_two_bone(side, grip_p - off, w)
	_set_global_rot(ih, hand, w)

## Ponta do gargalo no mundo, pela pose do instante (o anexo do osso só se atualiza no quadro seguinte); para a sonda.
func flask_tip() -> Vector3:
	var att := _flask.get_parent() as Node3D
	var rel := Transform3D.IDENTITY
	while att != null and not att is BoneAttachment3D:
		rel = att.transform * rel
		att = att.get_parent() as Node3D
	var ih: int = bones[_drink_side() + "_hand"]["idx"]
	return skel.global_transform * skel.get_bone_global_pose(ih) * rel * _flask.transform * Vector3(0, 0.1, 0)

# ---------------- a corda e a flecha ----------------
## Corda do arco em dois segmentos (ponta de cima → mão → ponta de baixo) enquanto é puxada.
func _place_string() -> void:
	var drawn := _string_pt != Vector3.INF and _tips.size() == 2
	if string_rest:
		string_rest.visible = not drawn
	for sp in string_parts:
		(sp as Node3D).visible = drawn
	if not drawn:
		return
	var i: int = bones[str(grip["hand"]) + "_hand"]["idx"]
	var t: Transform3D = skel.global_transform * skel.get_bone_global_pose(i) * weapon_holder.transform * grip_node.transform * weapon_mesh.transform
	for j in 2:
		var a: Vector3 = t * (_tips[j] as Vector3)
		var d := _string_pt - a
		var ln := d.length()
		if ln < 0.01:
			continue
		var y := d / ln
		var x := y.cross(Vector3.UP if absf(y.y) < 0.95 else Vector3.RIGHT).normalized()
		(string_parts[j] as Node3D).global_transform = Transform3D(Basis(x, y * ln, x.cross(y).normalized()), a + d * 0.5)

## Põe a flecha entre a mão da corda e o punho do arco.
func _place_arrow() -> void:
	var bp := _weapon_point_w(0.03)
	if bp.is_empty() or _string_pt.distance_to(bp[0]) < 0.05:
		arrow_node.visible = false
		return
	arrow_node.global_position = _string_pt
	arrow_node.look_at(bp[0], Vector3.UP if absf((bp[0] - _string_pt).normalized().y) < 0.95 else Vector3.RIGHT)
	arrow_node.scale = Vector3.ONE
