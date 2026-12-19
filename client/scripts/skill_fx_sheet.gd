extends SceneTree
## Folha de contato dos efeitos das habilidades (D198): dispara as 48 habilidades com skill_fx.gd num palco simples
## (chão escuro, quem usa e um alvo a 5 m) e salva uma tomada de cada no auge do efeito, numa grade 8 x 6 (uma
## coluna por classe). Também serve de checagem: qualquer SCRIPT ERROR de um dos efeitos aparece aqui.
## Uso (precisa de tela; sem placa, sob Xvfb):
##   xvfb-run -a godot --path client -s res://scripts/skill_fx_sheet.gd -- --out=/pasta/saida [--calmo] [--leve]

const SkillFx := preload("res://scripts/skill_fx.gd")
const Gear := preload("res://scripts/gear.gd")

class MockMain extends Node:
	var defs := {}
	var settings := {"reduce_flash": false}

class MockWorld extends Node3D:
	var entities := {}
	var main: MockMain

const ORDER := ["breaker", "bastion", "pikeman", "warden", "dawnshield", "windwalker", "veilsinger", "emberweaver"]
const CELL := Vector2i(320, 200)

var out_dir := "user://skill_fx"
var fx: Node3D
var w: MockWorld
var cam: Camera3D
var vp: SubViewport

func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out_dir = a.substr(6)
	if "--leve" in OS.get_cmdline_user_args():
		Gear.set_light_mode(true)
	DirAccess.make_dir_recursive_absolute(out_dir)
	vp = SubViewport.new()
	vp.size = CELL
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.msaa_3d = Viewport.MSAA_4X
	root.add_child(vp)
	var main := MockMain.new()
	var f := FileAccess.open(ProjectSettings.globalize_path("res://").path_join("../data/skills.json"), FileAccess.READ)
	main.defs["skills"] = JSON.parse_string(f.get_as_text())["skills"]
	main.settings["reduce_flash"] = "--calmo" in OS.get_cmdline_user_args()
	w = MockWorld.new()
	w.main = main
	root.add_child(main)
	vp.add_child(w)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.09, 0.1, 0.12)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.5, 0.5, 0.55)
	w.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-1.0, 0.6, 0)
	w.add_child(sun)
	var ground := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(60, 60)
	ground.mesh = pm
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color(0.24, 0.26, 0.22)
	ground.material_override = gm
	w.add_child(ground)
	for id in ["a", "b", "c"]:
		var n := Node3D.new()
		var body := MeshInstance3D.new()
		body.mesh = Gear.cyl(0.3, 0.35, 1.7, 10)
		body.position = Vector3(0, 0.85, 0)
		var bm := StandardMaterial3D.new()
		bm.albedo_color = Color(0.55, 0.5, 0.45) if id != "b" else Color(0.6, 0.3, 0.3)
		body.material_override = bm
		n.add_child(body)
		w.add_child(n)
		w.entities[id] = {"node": n, "yaw": 0.0}
	w.entities["a"]["node"].position = Vector3(0, 0, 0)
	w.entities["b"]["node"].position = Vector3(0, 0, 5)
	w.entities["c"]["node"].position = Vector3(2.5, 0, 1.5)
	cam = Camera3D.new()
	w.add_child(cam)
	cam.look_at_from_position(Vector3(10, 7.5, -3), Vector3(0, 0.6, 3.5), Vector3.UP)
	cam.fov = 50
	cam.current = true
	fx = SkillFx.new()
	fx.world = w
	w.add_child(fx)
	_run.call_deferred()

func _wait(secs: float) -> void:
	await create_timer(secs).timeout

func _run() -> void:
	var skills: Dictionary = w.main.defs["skills"]
	var sheet := Image.create(CELL.x * 8, CELL.y * 6, false, Image.FORMAT_RGB8)
	var col := 0
	for cls in ORDER:
		var row := 0
		for sid in skills:
			var s: Dictionary = skills[sid]
			if s.get("classId", "") != cls:
				continue
			var m := {"eid": "a", "skill": sid}
			match str(s.get("target", "")):
				"enemy":
					m["target"] = "b"
				"ally", "ally_dead":
					m["target"] = "c"
				"ground":
					m["x"] = 0.0
					m["z"] = 7.0
			var eff: Dictionary = s.get("effect", {})
			if not SkillFx.SKILL_FX.has(sid):
				push_error("[skillfx] habilidade sem efeito na tabela: %s" % sid)
			var rng = s.get("range", 3.0)
			var reach: float = 3.0 if str(rng) == "weapon" else float(rng)
			var point = Vector3(0, 0, 7) if m.has("x") else null
			var tgt = w.entities[m["target"]]["node"].position if m.has("target") else null
			fx.on_cast(m, s, Vector3.ZERO, tgt, point, 0.0, minf(reach, 9.0))
			await _wait(0.2 + (0.25 if str(eff.get("kind", "")) in ["spell", "ground_aoe", "debuff"] else 0.0) + (2.0 if eff.get("kind", "") == "delayed_aoe" else 0.0))
			if m.has("target") and str(s.get("target", "")) == "enemy":
				fx.on_skill_hit({"src": "a", "dst": "b", "skill": sid, "crit": row % 2 == 0})
			await _wait(0.12)
			await process_frame
			await RenderingServer.frame_post_draw
			var img := vp.get_texture().get_image()
			img.convert(Image.FORMAT_RGB8)
			if img.get_size() != CELL:
				img.resize(CELL.x, CELL.y)
			sheet.blit_rect(img, Rect2i(Vector2i.ZERO, CELL), Vector2i(col * CELL.x, row * CELL.y))
			print("[skillfx] %s %s -> %s" % [cls, sid, SkillFx.SKILL_FX.get(sid, "?")])
			await _wait(1.6)   # o resíduo some antes da próxima
			row += 1
		col += 1
	var path := out_dir.path_join("folha_habilidades%s.png" % ("_calmo" if w.main.settings["reduce_flash"] else ""))
	sheet.save_png(path)
	print("[skillfx] folha salva em ", path)
	quit(0)
