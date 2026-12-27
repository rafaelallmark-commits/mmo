extends Node3D
## Vitrine dos monstros (D205): --monstros=pasta grava folhas com todos os monstros de data/monsters.json
## (12 por folha, com o nome), o chefe ao lado de um personagem (escala) e os estados de um mesmo monstro
## (parado, andando, golpe, dano, queda). Serve para conferir os modelos CC0 e o visual antigo (fallback).

const Art = preload("res://scripts/art.gd")
const Scenery = preload("res://scripts/scenery.gd")
var out_dir := ""
var cam: Camera3D
var _shots := []   # [nome, posição da câmera, alvo]
var _step := -1
var _until := 0
var _states := []  # nós da folha de estados, para disparar golpe/dano/queda

func _tag(text: String, pos: Vector3) -> void:
	var l := Label3D.new()
	l.text = text
	l.font_size = 40
	l.pixel_size = 0.0042
	l.outline_size = 8
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.position = pos
	add_child(l)

func _defs() -> Array:
	var f := FileAccess.open(ProjectSettings.globalize_path("res://").path_join("../data/monsters.json"), FileAccess.READ)
	if f == null:
		return []
	var d = JSON.parse_string(f.get_as_text())
	var out := []
	for id in d["monsters"]:
		var m: Dictionary = (d["monsters"][id] as Dictionary).duplicate()
		m["id"] = id
		out.append(m)
	return out

func start(dir: String) -> void:
	out_dir = dir
	DirAccess.make_dir_recursive_absolute(dir)
	var env := WorldEnvironment.new()
	env.environment = Scenery.environment("estrada_velha")
	env.environment.fog_enabled = false
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-46, -38, 0)
	sun.light_color = Color("#fff1d8")
	sun.shadow_enabled = true
	add_child(sun)
	Art.publish_sun(sun)
	var g := PlaneMesh.new()
	g.size = Vector2(4000, 4000)
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color("#86a35c")
	var gi := MeshInstance3D.new()
	gi.mesh = g
	gi.material_override = gm
	add_child(gi)
	var defs := _defs()
	var per := 12
	for p in ceili(defs.size() / float(per)):
		var z0 := -80.0 * p
		for k in per:
			var i := p * per + k
			if i >= defs.size():
				break
			var m: Node3D = Art.monster(defs[i])
			var x := -7.0 + (k % 6) * 2.8
			var z := z0 - (k / 6) * 40.0
			m.position = Vector3(x, 0, z)
			m.rotation.y = 0.5
			add_child(m)
			_tag("%s (%d%s)" % [defs[i]["name"], int(defs[i]["level"]), "" if defs[i]["rank"] == "normal" else " " + str(defs[i]["rank"])], Vector3(x, 0.05, z + 1.5))
		# de perto (uma fileira por foto) para julgar cada um; as duas fotos de cada folha se encostam
		for r in 2:
			_shots.append(["monstros_%d%s" % [p + 1, "ab"[r]], Vector3(0, 2.6, z0 - r * 40.0 + 12.4), Vector3(0, 0.9, z0 - r * 40.0)])
	# chefe e elites ao lado de um personagem (~1,7 m)
	var boss_row := ["lock_custodian", "custodian_shard", "deep_sealer", "echo_mother", "furrow_rat"]
	var bx := 200.0
	var pc := Art.character("breaker", "axe_1h")
	pc.position = Vector3(bx - 2.0, 0, 0)
	add_child(pc)
	_tag("personagem", Vector3(bx - 2.0, 0.15, 1.2))
	var xo := 0.5
	for id in boss_row:
		for d in defs:
			if d["id"] == id:
				var m: Node3D = Art.monster(d)
				var w := 4.5 if id == "lock_custodian" else 2.4
				xo += w * 0.5
				m.position = Vector3(bx + xo, 0, 0)
				xo += w * 0.5
				add_child(m)
				_tag(str(d["name"]), Vector3(bx + xo - w * 0.5, 0.15, 1.6))
	_shots.append(["chefe_escala", Vector3(bx + 5.0, 3.2, 17.5), Vector3(bx + 5.0, 2.0, 0)])
	# de perto, na altura da câmera do jogo: elites, chefe e os bichos mais pedidos, três por foto
	var trios := [["cracked_foreman", "master_pump", "shift_supervisor"], ["echo_mother", "custodian_shard", "deep_sealer"], ["lock_custodian"],
		["furrow_rat", "ember_beetle", "silt_eel"], ["rust_heron", "boiling_leech", "pump_toad"], ["thermal_larva", "echo_bat", "conduit_spider"],
		["cistern_salamander", "basalt_mole", "living_dredge"], ["blind_welder", "bronze_bellringer", "gallery_guardian"], ["trial_runner", "gear_rat", "ash_boar"], ["ash_boar", "rust_hound", "furrow_rat"]]
	for t in trios.size():
		var ox := 700.0 + t * 60.0
		var big: bool = trios[t].size() == 1
		var elite: bool = t < 2
		for j in trios[t].size():
			for d in defs:
				if d["id"] == trios[t][j]:
					var m: Node3D = Art.monster(d)
					m.position = Vector3(ox + (0.0 if big else (j - 1) * (3.4 if elite else 2.3)), 0, 0)
					m.rotation.y = 0.35
					add_child(m)
					_tag(str(d["name"]), m.position + Vector3(0, 0.05, 3.0 if big else 1.5))
		var far := 2.0 if big else (1.35 if elite else 0.8)
		_shots.append(["perto_%d" % (t + 1), Vector3(ox, 3.6 * far, 6.4 * far), Vector3(ox, 2.3 if big else (1.1 if elite else 0.55), 0)])
	# estados de um mesmo monstro: parado, andando, golpe, dano, queda
	var sx := 400.0
	for id in ["rust_hound", "cracked_foreman", "echo_bat", "pressure_slag"]:
		var dd: Dictionary = {}
		for d in defs:
			if d["id"] == id:
				dd = d
		var row := []
		for j in 5:
			var m: Node3D = Art.monster(dd)
			m.position = Vector3(sx - 6.4 + j * 3.2, 0, -3.6 * _states.size())
			add_child(m)
			row.append(m)
			if _states.is_empty():
				_tag(["parado", "andando", "golpe", "dano", "queda"][j], Vector3(m.position.x, 0.1, m.position.z + 1.4))
		_states.append(row)
	_shots.append(["estados", Vector3(sx, 7.0, 10.0), Vector3(sx, 0.4, -4.4)])
	# --only=a,b: só as fotos cujo nome contém um dos trechos (conferência rápida)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--only="):
			var quer := a.trim_prefix("--only=").split(",")
			_shots = _shots.filter(func(s): return Array(quer).any(func(q): return str(s[0]).contains(q)))
	cam = Camera3D.new()
	cam.fov = 43.0
	add_child(cam)
	cam.make_current()
	_until = Time.get_ticks_msec() + 1500

func _process(_d: float) -> void:
	if Time.get_ticks_msec() < _until:
		return
	if _step >= 0:
		get_viewport().get_texture().get_image().save_png("%s/%s.png" % [out_dir, _shots[_step][0]])
		print("[monstros] ", _shots[_step][0])
	_step += 1
	if _step >= _shots.size():
		get_tree().quit(0)
		return
	cam.position = _shots[_step][1]
	cam.look_at(_shots[_step][2])
	var wait := 600
	if _shots[_step][0] == "estados":
		# tempo quase parado: cada cópia avança até o meio do seu movimento e fica ali para a foto
		Engine.time_scale = 0.02
		for row in _states:
			row[1].set_motion(2.0, 0.0, 0.0)
			row[2].play_attack()
			row[3].play_hurt()
			for j in [1, 2, 3]:
				row[j]._process(0.001)
				if row[j].ap != null:
					for q in 6:
						row[j].ap.advance(0.045 if j != 3 else 0.03)
			row[4].debug_death(1.0)
		wait = 300
	_until = Time.get_ticks_msec() + wait
