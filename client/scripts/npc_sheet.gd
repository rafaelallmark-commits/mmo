extends Node3D
## Vitrine dos NPCs (D206): --npcsheet=pasta monta lado a lado cada NPC de data/maps.json (um por id), como o
## mundo monta (NpcModels.build, com a arma da classe nos mestres; reserva VRM com --npc-antigo) e salva
## "npcs_moradores" (quem não é mestre), "npcs_mestres" e "npcs_perto" (três de perto, um acenando).

const Art = preload("res://scripts/art.gd")
const NpcModels = preload("res://scripts/npc_models.gd")
const CLASS_WEAPON := {"breaker": "axe_1h", "bastion": "hammer_1h", "pikeman": "spear_2h", "warden": "bow", "dawnshield": "sword_1h", "windwalker": "javelin", "veilsinger": "scepter", "emberweaver": "staff_2h"}
var out_dir := ""
var cam: Camera3D
var _shots := []   # [nome, posição da câmera, alvo, fov]
var _i := 0
var _t := 0.0
var _wavers := []

func start(dir: String) -> void:
	out_dir = dir
	DirAccess.make_dir_recursive_absolute(dir)
	var env := WorldEnvironment.new()
	env.environment = Art.environment("estrada_velha")
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-40, -30, 0)
	sun.light_energy = 1.05
	sun.shadow_enabled = true
	add_child(sun)
	Art.publish_sun(sun)
	var g := PlaneMesh.new()
	g.size = Vector2(80, 80)
	Art.part(self, g, Art.ground(Color("#857549"), Color("#677a44")), Vector3.ZERO)
	var txt := FileAccess.get_file_as_string(ProjectSettings.globalize_path("res://").path_join("../data/maps.json"))
	var data = JSON.parse_string(txt)
	var maps: Array = data.values() if data is Dictionary and not data.has("npcs") else ([data] if data is Dictionary else data)
	if data is Dictionary and data.has("maps"):
		maps = data["maps"].values() if data["maps"] is Dictionary else data["maps"]
	var seen := {}
	var folk := []
	var masters := []
	for m in maps:
		if not (m is Dictionary):
			continue
		for n in m.get("npcs", []):
			if seen.has(n["id"]):
				continue
			seen[n["id"]] = true
			(masters if n.get("role", "") == "master" else folk).append(n)
	_row(folk, 0.0)
	_row(masters, -20.0)
	cam = Camera3D.new()
	cam.fov = 40
	add_child(cam)
	_shots = [["npcs_moradores", Vector3(0.4, 3.2, 12.0), Vector3(0.4, 0.9, -1.3), 45.0],
		["npcs_mestres", Vector3(0, 2.4, -9.0), Vector3(0, 1.0, -20.0), 45.0],
		["npcs_perto", Vector3(-4.8, 1.8, 4.2), Vector3(-4.8, 1.2, 0), 40.0]]
	_aim()

func _row(list: Array, z: float) -> void:
	for i in list.size():
		var n: Dictionary = list[i]
		var npc: Node3D = null
		if n.get("role", "") == "master":
			var fam: String = CLASS_WEAPON.get(str(n.get("classId", "")), "")
			npc = NpcModels.build(n, Art.weapon_node(fam) if fam != "" else null)
			if npc == null:
				npc = Art.character(str(n.get("classId", "")), fam)
		else:
			npc = NpcModels.build(n)
			if npc == null:
				npc = Art.character("", "", true, Color.from_hsv(float(hash(n["id"]) % 360) / 360.0, 0.35, 0.75), hash(n["id"]))
		npc.scale = Vector3.ONE * 1.3
		# até 9 por fileira; a de trás desencontrada, meio passo para o lado
		var per := 9
		var r := i / per
		var cnt := mini(per, list.size() - r * per)
		npc.position = Vector3((i % per - (cnt - 1) * 0.5) * 1.6 + r * 0.8, 0, z - r * 2.6)
		add_child(npc)
		if i == 1 and z == 0.0:
			_wavers.append(npc)
		var l := Label3D.new()
		l.text = str(n["name"]).get_slice(",", 0)
		l.font_size = 40
		l.pixel_size = 0.004
		l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		l.position = npc.position + Vector3(0, 2.75, 0)
		add_child(l)

func _aim() -> void:
	var s: Array = _shots[_i]
	cam.fov = s[3]
	cam.look_at_from_position(s[1], s[2])
	_t = 0.0
	if s[0] == "npcs_perto":
		for w in _wavers:
			if w.has_method("greet"):
				w.greet()

func _process(delta: float) -> void:
	if out_dir == "" or _i >= _shots.size():
		return
	_t += delta
	# espera a animação andar um pouco (no "perto", o aceno pela metade)
	if _t < (0.9 if _shots[_i][0] == "npcs_perto" else 1.5):
		return
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [out_dir, _shots[_i][0]])
	print("[npcsheet] ", _shots[_i][0])
	_i += 1
	if _i >= _shots.size():
		get_tree().quit()
	else:
		_aim()
