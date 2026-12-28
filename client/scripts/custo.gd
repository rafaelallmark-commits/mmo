extends Node
## Medidor de custo do quadro (--sceneshots=pasta --custo=mapa:x:z,...): em cada ponto liga e desliga cada efeito e
## anota ms por quadro, tempo da placa e do processador no desenho, chamadas e triângulos (cena e sombra). D227.

var main
var QUENTE := 4
var AMOSTRAS := 7
var _cam := ""

func _espera(n: int) -> void:
	for i in n:
		await get_tree().process_frame

func start(m) -> void:
	main = m
	Engine.max_fps = 0
	if main.args.has("quadros"):   # placa de verdade: mais quadros por medida
		QUENTE = 40
		AMOSTRAS = int(main.args["quadros"])
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	Net.request("gm", {"cmd": "god"})
	for p in str(main.args["custo"]).split(","):
		var q: PackedStringArray = p.split(":")
		Net.request("gm", {"cmd": "teleport", "mapId": q[0], "x": float(q[1]), "z": float(q[2])})
		await get_tree().create_timer(2.5).timeout
		while not main.in_world or main.world == null or main.world.me().is_empty() or get_tree().has_group("tela_carregando"):
			await get_tree().process_frame
		if q.size() > 4:   # mapa:x:z:distância:inclinação da câmera
			main.world.cam_dist = float(q[3])
			main.world.cam_pitch = float(q[4])
		await get_tree().create_timer(3.0).timeout
		_cam = "" if q.size() < 5 else "_" + q[3]
		await _ponto(q[0])
	print("[custo] OK")
	get_tree().quit(0)

func _ponto(nome: String) -> void:
	var w = main.world
	print("[custo] == %s: %d entidades, 3D a %.0f%%, janela %s" % [nome, w.entities.size(), get_viewport().scaling_3d_scale * 100.0, get_window().size])
	var env: Environment = w.world_env
	var sol: DirectionalLight3D = w.sun_light
	var vp := get_viewport()
	var ssil := env.ssil_enabled
	var msaa := vp.msaa_3d
	var escala := vp.scaling_3d_scale
	# mundo congelado: a mesma imagem em todas as variantes e nas medições de outra versão
	if not main.args.has("vivo"):
		for eid in w.entities:
			if eid != str(main.ch.get("eid", "")):
				w.entities[eid]["node"].visible = false
		Net.hold = true
		w.process_mode = Node.PROCESS_MODE_DISABLED
		main.ui.visible = false
		Engine.time_scale = 0.0   # o vento dos shaders também para
	var so := str(main.args.get("variantes", ""))
	var V := {
		"completo": [func(): pass, func(): pass],
		"sem ssil": [func(): env.ssil_enabled = false, func(): env.ssil_enabled = ssil],
		"sem ssao": [func(): env.ssao_enabled = false, func(): env.ssao_enabled = true],
		"sem glow": [func(): env.glow_enabled = false, func(): env.glow_enabled = true],
		"sem msaa": [func(): vp.msaa_3d = Viewport.MSAA_DISABLED, func(): vp.msaa_3d = msaa],
		"sem sombra": [func(): sol.shadow_enabled = false, func(): sol.shadow_enabled = true],
		"filtro leve": [func(): RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_LOW), func(): RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM)],
		"sem ruido novo": [func(): _ruido(w, true), func(): _ruido(w, false)],
		"lod 1": [func(): vp.mesh_lod_threshold = 1.0, func(): vp.mesh_lod_threshold = 2.0],
		"sombra antiga": [func(): _sombra_antiga(w, true), func(): _sombra_antiga(w, false)],
		# a versão de antes numa tela Retina de 1506 linhas, e a nova na mesma tela (1080 linhas) e no último degrau
		"antes retina": [func(): _antes(w, true, 1506.0), func(): _antes(w, false, 0.0)],
		"depois retina": [func(): vp.scaling_3d_scale = 1080.0 / vp.size.y, func(): vp.scaling_3d_scale = escala],
		"depois minimo": [func(): vp.scaling_3d_scale = 670.0 / vp.size.y, func(): vp.scaling_3d_scale = escala],
		"veu em tudo": [func(): w.scenery.veu_em_tudo(true), func(): w.scenery.veu_em_tudo(false)],   # como antes: discard e segundo passe no mapa inteiro
		# D228: o que valia antes de cada corte de pontos e de memória da placa
		"ceu sempre": [func(): env.background_mode = env.get_meta("fundo", env.background_mode), func(): w._poupa_fundo()],
		"chao inteiro": [func(): _ruido(w, true, "CHAO_INTEIRO"), func(): _ruido(w, false)],
		"relva em blocos": [func(): _relva_blocos(w, true), func(): _relva_blocos(w, false)],
		"antes D228": [func(): _d228(w, true), func(): _d228(w, false)],
		"msaa 2x": [func(): vp.msaa_3d = Viewport.MSAA_2X, func(): vp.msaa_3d = msaa],
		# só os cortes da D228, na mesma resolução de "depois retina"
		"retina sem cortes": [func(): _cortes(w, false); vp.scaling_3d_scale = 1080.0 / vp.size.y, func(): _cortes(w, true); vp.scaling_3d_scale = escala],
		"sem relva": [func(): _relva(w, false), func(): _relva(w, true)],
	}
	for k in V:
		if so != "" and not k.replace(" ", "_") in so.split(","):
			continue
		V[k][0].call()
		await _mede(k)
		if main.args.has("fotos"):
			get_viewport().get_texture().get_image().save_png("%s/%s_%s_%s.png" % [main.args["sceneshots"], main.args["fotos"], nome + _cam, k.replace(" ", "_")])
		V[k][1].call()
	_andando(w)
	if not main.args.has("vivo"):
		w.process_mode = Node.PROCESS_MODE_INHERIT
		main.ui.visible = true
		Engine.time_scale = 1.0
		Net.hold = false

## Processador gasto por quadro para escolher as peças vazadas (scenery.vaza), andando 60 m a 6 m/s.
func _andando(w) -> void:
	var cam: Camera3D = w.camera
	var p0 := cam.global_position
	var foco: Vector3 = w.scenery._vaza_foco
	var ts := []
	for i in 600:
		var d := Vector3(sin(i * 0.0105), 0, 1.0 - cos(i * 0.0105)) * 9.5
		cam.global_position = p0 + d
		var t := Time.get_ticks_usec()
		w.scenery.vaza(foco + d)
		ts.append((Time.get_ticks_usec() - t) / 1000.0)
	cam.global_position = p0
	w.scenery.vaza(foco)
	ts.sort()
	print("[custo] vazado andando: metade abaixo de %.2f ms, p95 %.2f, pior %.2f" % [ts[300], ts[570], ts[599]])

var _guarda := {}
func _ruido(w, conta: bool, def := "RUIDO_CONTA") -> void:
	for c in w.scenery.get_children():
		var m = c.get("material_override")
		if not m is ShaderMaterial or m.shader == null or not m.shader.resource_path.get_file() in ["terrain.gdshader", "grass.gdshader"] and not _guarda.has(m):
			continue
		if conta:
			if _guarda.has(m):
				continue   # material repetido em vários blocos: já trocado
			_guarda[m] = m.shader
			var k: String = def + "|" + m.shader.resource_path
			if not _guarda.has(k):
				var s := Shader.new()
				s.code = m.shader.code.replace("shader_type spatial;", "shader_type spatial;\n#define %s\n" % def)
				_guarda[k] = s
			m.shader = _guarda[k]
		elif _guarda.has(m):
			m.shader = _guarda[m]
			_guarda.erase(m)

func _antes(w, on: bool, linhas: float) -> void:
	var vp := get_viewport()
	if on:
		_guarda["escala"] = vp.scaling_3d_scale
		vp.scaling_3d_scale = linhas / vp.size.y
	else:
		vp.scaling_3d_scale = _guarda["escala"]
	w.world_env.ssil_enabled = on
	vp.mesh_lod_threshold = 1.0 if on else 2.0
	_sombra_antiga(w, on)
	w.scenery.veu_em_tudo(on)
	if on:
		w.sun_light.directional_shadow_max_distance = 75.0
		w.world_env.background_mode = w.world_env.get_meta("fundo", w.world_env.background_mode)
	else:
		w._poupa_fundo()
	if on:
		_relva_blocos(w, true)
	RenderingServer.environment_set_ssao_quality(RenderingServer.ENV_SSAO_QUALITY_HIGH if on else RenderingServer.ENV_SSAO_QUALITY_LOW, true, 0.5, 2, 50.0, 300.0)
	_ruido(w, on)
	if not on:
		_relva_blocos(w, false)   # só depois de devolver os shaders: a relva é achada pelo shader

## A sombra de antes: quatro faixas e cada peça visível no mapa de sombras.
func _sombra_antiga(w, on: bool) -> void:
	var sol: DirectionalLight3D = w.sun_light
	if on:
		_guarda["sombra"] = {}
		for p in ["directional_shadow_mode", "directional_shadow_split_1", "directional_shadow_max_distance", "directional_shadow_fade_start", "shadow_bias", "shadow_blur"]:
			_guarda["sombra"][p] = sol.get(p)
		w.scenery.setup_sun(sol, str(main.map_def().get("id", "")))
	else:
		for p in _guarda["sombra"]:
			sol.set(p, _guarda["sombra"][p])
	for c in w.scenery.get_children():
		if c.has_meta("faz_sombra"):
			c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if on else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		elif c is MultiMeshInstance3D and c.has_meta("so_sombra"):
			c.visible = not on

func _relva(w, on: bool) -> void:
	for c in w.scenery.get_children():
		if c is MultiMeshInstance3D and c.material_override is ShaderMaterial and (c.material_override as ShaderMaterial).shader == w.scenery.GRASS:
			c.visible = on

func _d228(w, on: bool) -> void:
	RenderingServer.environment_set_ssao_quality(RenderingServer.ENV_SSAO_QUALITY_MEDIUM if on else RenderingServer.ENV_SSAO_QUALITY_LOW, true, 0.5, 2, 50.0, 300.0)
	if on:
		_relva_blocos(w, true)
		_ruido(w, true, "CHAO_INTEIRO")
		w.world_env.background_mode = w.world_env.get_meta("fundo", w.world_env.background_mode)
	else:
		_ruido(w, false)
		_relva_blocos(w, false)
		w._poupa_fundo()

func _cortes(w, on: bool) -> void:
	_d228(w, not on)
	_sombra_antiga(w, not on)
	w.scenery.veu_em_tudo(not on)

## Relva em blocos de 20 m, com as malhas do kit e o alcance de antes.
func _relva_blocos(w, on: bool) -> void:
	_relva(w, not on)
	for n in get_tree().get_nodes_in_group("relva_blocos"):
		n.free()
	if not on:
		return
	var g := {}
	for c in w.scenery.get_children():
		if c is MultiMeshInstance3D and c.material_override is ShaderMaterial and (c.material_override as ShaderMaterial).shader == w.scenery.GRASS:
			for i in c.multimesh.instance_count:
				var t: Transform3D = c.multimesh.get_instance_transform(i)
				var k := [c.material_override, floorf((t.origin.x + 10.0) / 20.0), floorf((t.origin.z + 10.0) / 20.0)]
				if not g.has(k):
					g[k] = [w.scenery.MM.mesh(c.material_override.get_meta("kit")), []]
				g[k][1].append(t)
	for k in g:
		w.scenery._multimesh(g[k][0], k[0], g[k][1], false, 64.0)
		w.scenery.get_child(-1).add_to_group("relva_blocos")

func _mede(nome: String) -> void:
	await _espera(QUENTE)
	var rid := get_viewport().get_viewport_rid()
	var v := PackedFloat64Array()
	var gpu := 0.0
	var cpu := 0.0
	var t := Time.get_ticks_usec()
	for i in AMOSTRAS:
		await get_tree().process_frame
		var n := Time.get_ticks_usec()
		v.append((n - t) / 1000.0)
		t = n
		gpu += RenderingServer.viewport_get_measured_render_time_gpu(rid)
		cpu += RenderingServer.viewport_get_measured_render_time_cpu(rid)
	v.sort()
	var RI := func(tipo, info) -> int: return RenderingServer.viewport_get_render_info(rid, tipo, info)
	print("[custo] %-14s quadro %.1f ms (p95 %.1f) placa %.1f cpu-desenho %.1f | cena %d ch %d mil tri | sombra %d ch %d mil tri" % [nome, v[v.size() / 2], v[int(v.size() * 0.95)], gpu / AMOSTRAS, cpu / AMOSTRAS,
		RI.call(0, 2), RI.call(0, 1) / 1000, RI.call(1, 2), RI.call(1, 1) / 1000])
