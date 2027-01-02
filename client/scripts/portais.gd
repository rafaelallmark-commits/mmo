extends Node
## Travessia de portais (--sceneshots=pasta --portais=N): entra andando em cada portal entre as cidades e a estrada, N voltas,
## e anota a memória a cada mapa. Serve para pegar queda ou memória que não volta na troca de mapa (D230).

const VOLTA := ["pedrambar", "estrada_velha", "vau_de_nacar", "estrada_velha"]

var main

func start(m) -> void:
	main = m
	Net.request("gm", {"cmd": "god"})
	Net.request("gm", {"cmd": "marca_equipe", "on": true})   # as letras GM sobre a cabeça, como na conta da equipe
	if main.args.has("degrau"):   # placa rápida: força a imagem ampliada (MetalFX), como numa tela Retina
		main.ritmo.degrau = int(main.args["degrau"])
		main.aplica_escala_3d()
	_anota("começo")
	for v in int(main.args["portais"]):
		for destino: String in VOLTA:
			if main.map_id != destino and not await _vai(destino):
				get_tree().quit(1)
				return
			_anota("volta %d, %s" % [v + 1, destino])
	print("[portais] OK")
	get_tree().quit(0)

func _pronto() -> bool:
	return main.in_world and main.world != null and not main.world.me().is_empty() and not get_tree().has_group("tela_carregando")

func _vai(destino: String) -> bool:
	var w = main.world
	for pid in w.portal_nodes:
		var pd: Dictionary = w.portal_nodes[pid]
		if pd["data"].get("to", "") != destino:
			continue
		var alvo: Vector3 = pd["pos"]
		var tam: Array = main.map_def()["size"]
		var centro := Vector3(float(tam[0]) * 0.5, 0, float(tam[1]) * 0.5)
		var de := alvo + (centro - alvo).limit_length(8.0)
		Net.request("gm", {"cmd": "teleport", "x": de.x, "z": de.z})
		await get_tree().create_timer(1.5).timeout
		# W apertado o caminho todo, inclusive durante a troca, com a câmera virada para o portal
		w.cam_yaw = atan2(-(alvo.x - de.x), -(alvo.z - de.z))
		Input.action_press(&"andar_frente")
		var ate := Time.get_ticks_msec() + 40000
		while main.map_id != destino:
			await get_tree().process_frame
			if Time.get_ticks_msec() > ate:
				Input.action_release(&"andar_frente")
				print("[portais] FALHOU: não chegou a ", destino)
				return false
		while not _pronto():
			await get_tree().process_frame
		await get_tree().create_timer(2.0).timeout   # W ainda apertado depois de chegar: não pode voltar pelo mesmo portal
		Input.action_release(&"andar_frente")
		if main.map_id != destino:
			print("[portais] FALHOU: voltou sozinho de ", destino)
			return false
		await get_tree().create_timer(float(main.args.get("espera", "4"))).timeout
		return true
	print("[portais] FALHOU: sem portal para ", destino)
	return false

func _anota(onde: String) -> void:
	var saida := []
	OS.execute("ps", ["-o", "rss=", "-p", str(OS.get_process_id())], saida)
	print("[portais] %s: processo %d MB, placa %d MB (texturas %d, malhas %d), motor %d MB, %d objetos, %d nós, %d recursos, %d entidades, 3D a %.0f%%" % [onde,
		int(str(saida[0]).strip_edges()) / 1024 if not saida.is_empty() else -1,
		Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0, Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / 1048576.0,
		Performance.get_monitor(Performance.RENDER_BUFFER_MEM_USED) / 1048576.0, Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0,
		Performance.get_monitor(Performance.OBJECT_COUNT), Performance.get_monitor(Performance.OBJECT_NODE_COUNT), Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT),
		main.world.entities.size() if main.world else 0, get_viewport().scaling_3d_scale * 100.0])
