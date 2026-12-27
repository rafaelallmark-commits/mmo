extends Node3D
## Fotos das habilidades no meio do golpe (--skillshots=pasta): cada classe com a arma dela usa 3 habilidades
## típicas num palco simples (quem usa, um alvo a 4 m e um aliado ao lado); o corpo toca o movimento de verdade
## (vrm_character.play_skill) e skill_fx.gd desenha o efeito, e a foto sai no instante do golpe, de perto (~9 m),
## em 1280 x 720. Sem servidor. Uso (precisa de tela; sem placa, sob Xvfb):
##   xvfb-run -a -s "-screen 0 1280x720x24" godot --path client --resolution 1280x720 -- --skillshots=/pasta

const Art = preload("res://scripts/art.gd")
const Scenery = preload("res://scripts/scenery.gd")
const Moves = preload("res://scripts/moves.gd")
const SkillFx := preload("res://scripts/skill_fx.gd")
const Gear := preload("res://scripts/gear.gd")

class MockMain extends Node:
	var defs := {}
	var settings := {"reduce_flash": false, "screen_shake": 0.0}

class MockWorld extends Node3D:
	var entities := {}
	var main: MockMain

## [classe, arma, mão secundária, habilidades]
const SHOTS := [
	["breaker", "axe_2h", "?", ["deep_cut", "rupture", "seismic_rift"]],
	["bastion", "hammer_1h", "shield", ["locked_gear", "bronze_toll", "living_bastille"]],
	["pikeman", "spear_2h", "?", ["long_thrust", "pike_wall", "moat_wheel"]],
	["warden", "bow", "quiver", ["spinal_shot", "passage_arrow", "thorn_rain"]],
	["dawnshield", "sword_1h", "shield", ["solar_cut", "noon_blade", "daybreak"]],
	["windwalker", "javelin", "light_shield", ["return_throw", "cutting_gust", "eye_of_storm"]],
	["veilsinger", "scepter", "?", ["clear_note", "shared_light", "sustain_chant"]],
	["emberweaver", "staff_2h", "?", ["glass_spark", "soot_circle", "incandescent_thread", "furnace_heart"]],
]

var out_dir := ""
var only := ""
var w: MockWorld
var fx: Node3D
var cam: Camera3D
var skills := {}

func start(dir: String) -> void:
	out_dir = dir
	Engine.time_scale = 0.12   # sem placa são poucos quadros por segundo: devagar, a foto pega o instante certo
	DirAccess.make_dir_recursive_absolute(out_dir)
	seed(403)
	var f := FileAccess.open(ProjectSettings.globalize_path("res://").path_join("../data/skills.json"), FileAccess.READ)
	skills = JSON.parse_string(f.get_as_text())["skills"]
	var main := MockMain.new()
	main.defs["skills"] = skills
	add_child(main)
	w = MockWorld.new()
	w.main = main
	add_child(w)
	# --skillshots-escuro: o mesmo palco embaixo da terra (Galerias do Eco, chão escuro, sol fraco)
	var dark := "--skillshots-escuro" in OS.get_cmdline_user_args()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--skillclass="):
			only = a.get_slice("=", 1)
	var env := WorldEnvironment.new()
	env.environment = Scenery.environment("galerias_eco" if dark else "pedrambar")
	env.environment.fog_enabled = false
	w.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, -35, 0)
	sun.light_color = Color("#fff4e6")
	if dark:
		sun.light_energy = 0.35
	sun.shadow_enabled = true
	w.add_child(sun)
	Art.publish_sun(sun)
	var g := PlaneMesh.new()
	g.size = Vector2(80, 80)
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color("#2a2622") if dark else Color("#6f7d55")
	var gi := MeshInstance3D.new()
	gi.mesh = g
	gi.material_override = gm
	w.add_child(gi)
	cam = Camera3D.new()
	cam.fov = 42
	w.add_child(cam)
	cam.current = true
	fx = SkillFx.new()
	fx.world = w
	w.add_child(fx)
	_run.call_deferred()

func _dummy(id: String, pos: Vector3, c: Color) -> void:
	var n := Node3D.new()
	var body := MeshInstance3D.new()
	body.mesh = Gear.cyl(0.32, 0.38, 1.7, 12)
	body.position = Vector3(0, 0.85, 0)
	var bm := StandardMaterial3D.new()
	bm.albedo_color = c
	body.material_override = bm
	n.add_child(body)
	w.add_child(n)
	n.position = pos
	w.entities[id] = {"node": n, "yaw": PI}

func _wait(secs: float) -> void:
	await get_tree().create_timer(secs).timeout

func _run() -> void:
	_dummy("b", Vector3(0, 0, 4.0), Color(0.62, 0.32, 0.3))
	_dummy("c", Vector3(2.2, 0, 1.2), Color(0.4, 0.52, 0.62))
	for shot in SHOTS:
		# --skillclass=emberweaver,bastion: só essas classes
		if only != "" and not shot[0] in only.split(","):
			continue
		var cls: String = shot[0]
		var ch: Node3D = Art.character(cls, shot[1], false, Color.WHITE, 0, shot[2])
		w.add_child(ch)
		ch.position = Vector3.ZERO
		ch.rotation.y = 0.0
		w.entities["a"] = {"node": ch, "yaw": 0.0}
		if ch.has_method("set_combat"):
			ch.set_combat(true)
		await _wait(0.6)
		for sid in shot[3]:
			await _shot(cls, sid, ch)
		w.entities.erase("a")
		ch.queue_free()
		await _wait(0.2)
	print("[skillshots] OK")
	get_tree().quit(0)

func _shot(cls: String, sid: String, ch: Node3D) -> void:
	var s: Dictionary = skills.get(sid, {})
	var eff: Dictionary = s.get("effect", {})
	var m := {"eid": "a", "skill": sid}
	var tgt = null
	var point = null
	# alvo na distância de verdade: corpo a corpo a 1,8 m (o golpe cai no corpo), à distância a 4 m
	var rng0 = s.get("range", 3.0)
	var melee := str(rng0) == "weapon" or float(rng0) <= 3.0
	w.entities["b"]["node"].position = Vector3(0, 0, 1.8 if melee else 4.0)
	match str(s.get("target", "")):
		"enemy":
			m["target"] = "b"
			tgt = w.entities["b"]["node"].position
		"ally", "ally_dead":
			m["target"] = "c"
			tgt = w.entities["c"]["node"].position
		"ground":
			m["x"] = 0.0
			m["z"] = 6.0
			point = Vector3(0, 0, 6)
	var rng = s.get("range", 3.0)
	var reach: float = 3.0 if str(rng) == "weapon" else minf(float(rng), 9.0)
	if ch.has_method("play_skill"):
		ch.play_skill(str(eff.get("kind", "")), Moves.skill_opts(sid, skills))
	var hit_in := 0.12
	if ch.has_method("strike_in"):
		hit_in = float(ch.strike_in())
	elif ch.has_method("release_in"):
		hit_in = float(ch.release_in())
	hit_in = clampf(hit_in, 0.08, 0.6)
	fx.on_cast(m, s, Vector3.ZERO, tgt, point, 0.0, reach)
	if str(s.get("target", "")) == "enemy":
		fx.on_skill_hit({"src": "a", "dst": "b", "skill": sid, "crit": false})
	var travel := 0.0
	var aim = tgt if tgt != null else point
	if aim != null and str(eff.get("kind", "")) in ["spell", "ground_aoe", "debuff"]:
		travel = clampf(Vector3.ZERO.distance_to(aim) / 32.0, 0.12, 0.45) * 0.6
	# câmera de perto, 3/4 pela frente e pelo lado da arma
	cam.look_at_from_position(Vector3(-6.0, 7.2, 11.0), Vector3(0, 0.6, 1.6), Vector3.UP)
	await _wait(hit_in + travel + 0.06)
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var path := out_dir.path_join("%s_%s.png" % [cls, sid])
	img.save_png(path)
	print("[skillshots] ", path)
	# segundo quadro logo depois do golpe: o rastro do gume e a poeira já correram
	await _wait(0.16)
	await RenderingServer.frame_post_draw
	var img2 := get_viewport().get_texture().get_image()
	img2.save_png(out_dir.path_join("%s_%s_b.png" % [cls, sid]))
	Engine.time_scale = 1.0
	await _wait(1.8)
	Engine.time_scale = 0.12
