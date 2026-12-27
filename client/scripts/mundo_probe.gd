extends SceneTree
## Ferramenta de conferência do cenário (D214): monta o cenário de um mapa sem servidor, com a luz do jogo, e salva
## capturas. Uso: godot --path client --script res://scripts/mundo_probe.gd -- --mapa=estrada_velha --pasta=/tmp/x
## [--pontos=x,z,dist,pitch,yaw;...] ou --modelos=natureza/CommonTree_1,... (vitrine de modelos).

func _initialize() -> void:
	_run()

func _run() -> void:
	await process_frame
	var args := {}
	for a in OS.get_cmdline_user_args():
		var kv: PackedStringArray = a.trim_prefix("--").split("=", true, 1)
		args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	var Scenery: GDScript = load("res://scripts/scenery.gd")
	var Art: GDScript = load("res://scripts/art.gd")
	var maps: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(ProjectSettings.globalize_path("res://").path_join("../data/maps.json")))["maps"]
	var pasta: String = args.get("pasta", "/tmp")
	if args.has("menu"):
		var ms = load("res://scripts/menu_scene.gd").new()
		root.add_child(ms)
		for v in ["title", "login", "chars"]:
			ms.set_view(v)
			ms.camera.position = ms.VIEWS[v][0]
			for k in 10:
				await process_frame
				_preto(v)
			root.get_texture().get_image().save_png("%s/menu_%s.png" % [pasta, v])
		quit(0)
		return
	for id in str(args.get("mapa", "estrada_velha")).split(","):
		var map: Dictionary = maps[id]
		map["id"] = id
		var root3 := Node3D.new()
		root.add_child(root3)
		var we := WorldEnvironment.new()
		we.environment = Scenery.environment(id)
		root3.add_child(we)
		var sun := DirectionalLight3D.new()
		Scenery.setup_sun(sun, id)
		root3.add_child(sun)
		Art.publish_sun(sun, Scenery.char_ambient(id))
		var cam := Camera3D.new()
		cam.far = 600.0
		cam.fov = 45.0
		root3.add_child(cam)
		cam.current = true
		var t0 := Time.get_ticks_msec()
		var sc = Scenery.new()
		root3.add_child(sc)
		if args.has("modelos"):
			await _vitrine(sc, str(args["modelos"]).split(","), cam, pasta)
			quit(0)
			return
		sc.build(map)
		print("montagem de ", id, ": ", Time.get_ticks_msec() - t0, " ms")
		var pts: PackedStringArray = str(args.get("pontos", "27,53.5,20,0.72,0.6")).split(";")
		var n := 0
		for p in pts:
			var v := p.split_floats(",")
			var foco := Vector3(v[0], sc.height(v[0], v[1]) + 1.0, v[1])
			var dir := Vector3(cos(v[3]) * sin(v[4]), sin(v[3]), cos(v[3]) * cos(v[4]))
			cam.position = foco + dir * v[2]
			cam.look_at(foco)
			we.environment.fog_depth_begin = v[2] + 8.0
			we.environment.fog_depth_end = maxf(Scenery.look(id)["fog_end"], v[2] + 58.0)   # só nas vistas largas
			RenderingServer.global_shader_parameter_set("focus_pos", foco - Vector3(0, 1, 0))
			sc.follow(foco)
			for k in 4:
				await process_frame
				_preto(id)
			root.get_texture().get_image().save_png("%s/%s_%d.png" % [pasta, id, n])
			print("draw calls ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), " triângulos ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
			n += 1
		root3.queue_free()
		await process_frame
	quit(0)

## Avisa quando aparece um ponto preto puro no quadro: nesta paleta só um NaN dá isso.
func _preto(onde: String) -> void:
	var img := root.get_texture().get_image()
	img.convert(Image.FORMAT_RGB8)
	var d := img.get_data()
	var i := 0
	while i < d.size():
		if d[i] == 0 and d[i + 1] == 0 and d[i + 2] == 0:
			print("draw NaN em ", onde, " ", Vector2i((i / 3) % img.get_width(), (i / 3) / img.get_width()))
			return
		i += 3

func _vitrine(sc: Node3D, ids: PackedStringArray, cam: Camera3D, pasta: String) -> void:
	var MM: GDScript = load("res://scripts/mundo_models.gd")
	var chao := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(200, 200)
	chao.mesh = pm
	sc.add_child(chao)
	if ids[0].ends_with("/*"):
		var dir := ids[0].trim_suffix("/*")
		ids = PackedStringArray()
		for f in ResourceLoader.list_directory("res://assets/mundo/" + dir):
			if f.get_extension() in ["glb", "gltf"]:
				ids.append(dir + "/" + f.get_basename())
		print(ids)
	var col := int(ceil(sqrt(ids.size() * 1.8)))
	for i in ids.size():
		var mi := MeshInstance3D.new()
		mi.mesh = MM.mesh(ids[i])
		var b := mi.mesh.get_aabb()
		var s := 3.4 / maxf(maxf(b.size.x, b.size.y), b.size.z)
		mi.scale = Vector3.ONE * s
		mi.position = Vector3((i % col) * 4.0, -b.position.y * s, (i / col) * 4.6)
		sc.add_child(mi)
	RenderingServer.global_shader_parameter_set("focus_pos", Vector3(0, -100, 0))
	var c := Vector3((col - 1) * 2.0, 1.0, (ceil(ids.size() / float(col)) - 1) * 2.3)
	cam.position = c + Vector3(0, 0.62, 0.78) * col * 4.9
	cam.look_at(c)
	for k in 4:
		await process_frame
	root.get_texture().get_image().save_png(pasta + "/vitrine_%s.png" % ids[0].get_slice("/", 0))
