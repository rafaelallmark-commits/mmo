extends SceneTree
## Ferramenta de conferência do cenário (D214): monta o cenário de um mapa sem servidor, com a luz do jogo, e salva
## capturas. Uso: godot --path client --script res://scripts/mundo_probe.gd -- --mapa=estrada_velha --pasta=/tmp/x
## [--pontos=x,z,dist,pitch,yaw;...] ou --modelos=natureza/CommonTree_1,... (vitrine de modelos).
## --fechadas (com --headless): refaz scripts/malhas_fechadas.gd; rodar quando entrar ou mudar um modelo.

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
	if args.has("fechadas"):
		_fechadas()
		quit(0)
		return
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
		if args.has("planta"):
			await _planta(sc, map, we, sun, cam, pasta)
			root3.queue_free()
			await process_frame
			continue
		var pts: PackedStringArray = str(args.get("pontos", "27,53.5,20,0.72,0.6")).split(";")
		var n := 0
		var boneco: MeshInstance3D = null
		if args.has("boneco"):   # --boneco: cápsula vermelha no lugar de quem joga, para conferir o vazado
			boneco = MeshInstance3D.new()
			boneco.mesh = CapsuleMesh.new()
			boneco.material_override = StandardMaterial3D.new()
			(boneco.material_override as StandardMaterial3D).albedo_color = Color(1, 0.1, 0.1)
			root3.add_child(boneco)
		for p in pts:
			var v := p.split_floats(",")
			var foco := Vector3(v[0], sc.height(v[0], v[1]) + 1.0, v[1])
			if boneco:
				boneco.position = foco
			var dir := Vector3(cos(v[3]) * sin(v[4]), sin(v[3]), cos(v[3]) * cos(v[4]))
			cam.position = foco + dir * v[2]
			cam.look_at(foco)
			we.environment.fog_depth_begin = v[2] + 8.0
			we.environment.fog_depth_end = maxf(Scenery.look(id)["fog_end"], v[2] + 58.0)   # só nas vistas largas
			RenderingServer.global_shader_parameter_set("focus_pos", cam.position + dir * 900.0 if args.has("tela") else foco - Vector3(0, 1, 0))   # --tela: foto das telas de carregar, sem o vazado
			sc.follow(foco)
			sc.vaza(cam.position + dir * 900.0 if args.has("tela") else foco - Vector3(0, 1, 0))
			for k in 4:
				await process_frame
				_preto(id)
			root.get_texture().get_image().save_png("%s/%s_%d.png" % [pasta, id, n])
			print("draw calls ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), " triângulos ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
			n += 1
		root3.queue_free()
		await process_frame
	quit(0)

## --planta: o mapa visto de cima (câmera sem perspectiva, norte no alto, sem névoa), que o mapa grande e o minimapa usam
## de fundo (assets/ui/mapas/<mapa>.jpg, gravado por tools/interface/fotos_dos_mapas.sh).
func _planta(sc: Node3D, map: Dictionary, we: WorldEnvironment, sun: DirectionalLight3D, cam: Camera3D, pasta: String) -> void:
	var w := float(map["size"][0])
	var d := float(map["size"][1])
	var k := minf(1280.0 / maxf(w, d), 16.0)
	var sv := SubViewport.new()
	sv.size = Vector2i(roundi(w * k), roundi(d * k))
	sv.msaa_3d = Viewport.MSAA_4X
	sv.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(sv)
	we.environment.fog_enabled = false
	we.environment.volumetric_fog_enabled = false
	sun.directional_shadow_max_distance = 160.0
	cam.current = false
	for n in sc.find_children("*", "GeometryInstance3D", true, false):
		(n as GeometryInstance3D).visibility_range_end = 0.0
		if n is GPUParticles3D or n is CPUParticles3D:
			n.visible = false
	var c := Camera3D.new()
	c.projection = Camera3D.PROJECTION_ORTHOGONAL
	c.size = d
	c.far = 200.0
	sv.add_child(c)
	c.position = Vector3(w * 0.5, 90.0, d * 0.5)
	c.rotation = Vector3(-PI / 2.0, 0, 0)
	c.current = true
	RenderingServer.global_shader_parameter_set("focus_pos", Vector3(w * 0.5, 400.0, d * 0.5))
	for i in 6:
		await process_frame
	sv.get_texture().get_image().save_png("%s/%s.png" % [pasta, map["id"]])
	sv.queue_free()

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

## Superfícies em que toda peça ligada é um sólido fechado virado para fora: só essas podem esconder o avesso.
func _fechadas() -> void:
	var MM: GDScript = load("res://scripts/mundo_models.gd")
	var ids := []
	for pasta in MM.NOVAS_PASTAS + ["vila", "aderecos", "natureza", "cristais"]:
		for f in ResourceLoader.list_directory("res://assets/mundo/" + pasta):
			if f.get_extension() in ["glb", "gltf", "obj"]:
				ids.append(pasta + "/" + f.get_basename())
	for pasta in ResourceLoader.list_directory("res://assets/kenney"):
		for f in ResourceLoader.list_directory("res://assets/kenney/" + pasta):
			if f.get_extension() == "glb":
				ids.append("kenney/" + pasta.trim_suffix("/") + "/" + f.get_basename())
	ids.sort()
	var out := "extends RefCounted\n## Gerado por mundo_probe.gd --fechadas: modelo -> superfícies fechadas (avesso nunca à vista). Não editar à mão.\n\nconst FECHADAS := {\n"
	var n := 0
	for id in ids:
		var l := superficies_fechadas(MM._base(id)[0])
		if not l.is_empty():
			n += 1
			out += "\t\"%s\": %s,\n" % [id, l]
	FileAccess.open("res://scripts/malhas_fechadas.gd", FileAccess.WRITE).store_string(out + "}\n")
	print("fechadas: ", n, " de ", ids.size(), " modelos")

static func superficies_fechadas(m: ArrayMesh) -> Array:
	var passo := maxf(m.get_aabb().get_longest_axis_size() * 2e-5, 1e-6)
	var no := {}
	var pos := PackedVector3Array()
	var pai := PackedInt32Array()
	var tris := []
	var raiz := func(i: int) -> int:
		while pai[i] != i:
			pai[i] = pai[pai[i]]
			i = pai[i]
		return i
	for s in m.get_surface_count():
		var ar := m.surface_get_arrays(s)
		var vs: PackedVector3Array = ar[Mesh.ARRAY_VERTEX]
		var ix = ar[Mesh.ARRAY_INDEX]
		if ix == null or ix.is_empty():
			ix = PackedInt32Array(range(vs.size()))
		var mapa := PackedInt32Array()
		for v in vs:
			var k := Vector3i((v / passo).round())
			if not no.has(k):
				no[k] = pos.size()
				pai.append(pos.size())
				pos.append(v)
			mapa.append(no[k])
		for t in range(0, ix.size(), 3):
			var a := mapa[ix[t]]
			var b := mapa[ix[t + 1]]
			var c := mapa[ix[t + 2]]
			if a == b or b == c or a == c:
				continue
			pai[raiz.call(b)] = raiz.call(a)
			pai[raiz.call(c)] = raiz.call(a)
			tris.append([s, a, b, c])
	# cada aresta tem de ser percorrida uma vez em cada sentido; o volume dá o lado de fora (frente = horário no Godot)
	var saldo := {}
	var vol := {}
	for t in tris:
		var r: int = raiz.call(t[1])
		var o := pos[r]
		vol[r] = vol.get(r, 0.0) - (pos[t[1]] - o).dot((pos[t[2]] - o).cross(pos[t[3]] - o))
		for e in [[t[1], t[2]], [t[2], t[3]], [t[3], t[1]]]:
			var k := Vector2i(mini(e[0], e[1]), maxi(e[0], e[1]))
			saldo[k] = saldo.get(k, 0) + (1 if e[0] < e[1] else -1)
	var aberta := {}
	for k in saldo:
		if saldo[k] != 0:
			aberta[raiz.call(k.x)] = true
	var ruim := {}
	for t in tris:
		var r: int = raiz.call(t[1])
		if aberta.has(r) or vol[r] <= 1e-9:
			ruim[t[0]] = true
	return range(m.get_surface_count()).filter(func(s): return not ruim.has(s))
