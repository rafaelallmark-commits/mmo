extends Node
## Vitrine da interface: --uishots=pasta entra no mundo (servidor --dev), enche a bolsa e grava uma captura de cada painel:
## HUD, bolsa, ficha, dica, diário, conversa, loja, ferreiro, depósito, mapa grande, grupo, menus e os avisos.
## --uifilter=a,b grava só os nomes que contêm um dos pedaços.

const ITEMS := ["heavy_armor_t25", "heavy_helm_t13", "heavy_gloves_t20", "shield_t21", "ring_t13", "amulet_t20", "ring_furrow", "sword_2h_t25",
	"bow_t20", "staff_2h_t13", "wand_t21", "axe_1h_t17", "light_hood_t17", "robe_t20", "robe_circlet_t25", "light_boots_t13", "focus_t13",
	"potion_hp_m", "mat_refine", "protect_seal", "claw_t9", "mat_ember", "qi_trapped_echo"]
var main
var dir := ""
var _filter: PackedStringArray

func start(m) -> void:
	main = m
	dir = str(main.args["uishots"])
	_filter = str(main.args.get("uifilter", "")).split(",", false)
	DirAccess.make_dir_recursive_absolute(dir)
	_run.call_deferred()

func _req(op: String, d := {}) -> Dictionary:
	var box := [null]
	Net.request(op, d, func(r): box[0] = r)
	var until := Time.get_ticks_msec() + 20000
	while box[0] == null and Time.get_ticks_msec() < until:
		await get_tree().process_frame
	return box[0] if box[0] != null else {"ok": false, "reason": "sem resposta"}

func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame

func _wants(name: String) -> bool:
	if _filter.is_empty():
		return true
	for f in _filter:
		if name.contains(f):
			return true
	return false

func _shot(name: String, frames := 4) -> void:
	if not _wants(name):
		return
	await _frames(frames)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [dir, name])
	print("[uishots] ", name)

func _run() -> void:
	main.account = main.args.get("account", "vitrineui")
	main.password = main.args.get("password", "vitrine12345")
	main.show_login()
	main.connect_and_login(true)
	while main.state != "chars":
		await get_tree().process_frame
	if main.chars_cache.is_empty():
		for c in [["Liora", str(main.args.get("class", "dawnshield"))], ["Bento", "breaker"]]:
			var made := await _req("create_char", {"name": c[0], "classId": c[1]})
			if not made.get("ok", false):  # nome já usado neste servidor
				await _req("create_char", {"name": c[0] + ["bel", "dan", "mir", "nor", "sel", "tar"].pick_random() + ["a", "e", "i", "o"].pick_random(), "classId": c[1]})
		main.chars_cache = (await _req("list_chars"))["chars"]
	if main.chars_cache.is_empty():
		print("[uishots] FALHA: sem personagem")
		get_tree().quit(1)
		return
	main.show_chars(int(main.chars_cache[0]["id"]))
	await _shot("10_selecao", 8)
	main.show_create()
	await _shot("11_criacao", 8)
	main.show_chars(int(main.chars_cache[0]["id"]))
	main.enter_world(main._selected_char)
	await _shot("12_carregando", 1)
	while not main.in_world or main.world == null:
		await get_tree().process_frame
	await _req("gm", {"cmd": "god"})
	await _req("gm", {"cmd": "xp", "level": 25})
	await _req("gm", {"cmd": "gold", "amount": 5000})
	if main.ch.get("items", []).size() < 20:
		for id in ITEMS:
			await _req("gm", {"cmd": "give", "defId": id, "qty": 7})
	main.set_char((await _req("char"))["char"])
	for q in main.journal.get("available", []):
		await _req("quest_accept", {"quest": q["id"], "npc": q.get("npc", "")})
	var hud = main.hud
	await _shot("20_hud", 25)
	hud.inv_panel.visible = true
	hud._refresh_inventory()
	for it in main.ch["items"]:
		if it["defId"] == "sword_2h_t25":
			hud.show_item_tip(it, main.equipped_in("weapon"))
	await _shot("21_bolsa", 14)
	hud.inv_panel.visible = false
	hud.sheet_panel.visible = true
	hud._refresh_sheet()
	await _frames(3)
	var grid = hud.sheet_box.find_child("SkillGrid", true, false)
	if grid and _wants("22_ficha"):
		(hud.sheet_panel.get_child(0) as ScrollContainer).scroll_vertical = 330
		hud.skill_tip.show_for(grid.get_child(1), main.class_skills()[1], "")
	await _shot("22_ficha")
	hud.sheet_panel.visible = false
	hud.journal_panel.visible = true
	hud.refresh_quests()
	await _shot("23_diario")
	hud.journal_panel.visible = false
	hud.toggle_map()
	hud.map_panel.marker = Vector2(60.0, 28.0)
	hud.map_panel.marker_map = main.map_id
	await _shot("24_mapa", 6)
	hud.map_panel.marker_map = ""
	hud.map_panel.visible = false
	hud.skill_tip.show_for(hud.hot_buttons[0], main.class_skills()[0], "Tecla 1.")
	hud.system("Você encontrou o Posto da Ponte.")
	hud.error("Longe demais do alvo.")
	hud.on_debuff({"id": "stun", "ms": 60000, "name": "Atordoado", "text": "você não age por um instante"})
	hud.chat_line("[color=#9fd3d1][lb]Grupo] [b]Bento:[/b] segura o portão, já chego[/color]")
	hud.chat_line("[color=#d7a8ff][lb]Mara → Liora] boa sorte na Eclusa[/color]")
	hud.hp_bar.value = hud.hp_bar.max_value * 0.55
	hud.mp_bar.value = hud.mp_bar.max_value * 0.35
	await _shot("25_dica_e_avisos", 6)
	hud.skill_tip.hide_tip()
	main.party = {"leader": int(main.ch["id"]), "members": [
		{"charId": int(main.ch["id"]), "name": main.ch["name"], "level": 25, "online": true, "mapId": main.map_id, "hp": 400, "mhp": 500, "mp": 80, "mmp": 120},
		{"charId": 99, "name": "Bento", "level": 24, "online": true, "mapId": main.map_id, "hp": 210, "mhp": 480, "mp": 30, "mmp": 60, "x": 20, "z": 40}]}
	hud.refresh_party()
	hud.show_invite("Caio", 7)
	hud.show_channel("Recalibrando o medidor", 60000.0)
	await _shot("26_grupo_convite", 5)
	main.party = null
	hud.refresh_party()
	hud.invite_panel.visible = false
	hud.channel_box.visible = false
	hud.show_trial({"title": "O Muro que Anda", "objective": "Segure as três filas até o sino.", "hint": "Use a guarda antes da investida.", "skillName": "Juramento", "skill": "oath"})
	hud.update_trial({"left": 74000, "text": "Fila 2 de 3", "sub": "", "frac": 0.6, "bar": "Muro", "alert": "Investida chegando!"})
	await _shot("27_prova", 5)
	hud.hide_trial()
	hud.show_boss({"state": "fight", "phase": 1, "hp": 700, "mhp": 1000, "protected": true})
	await _shot("27b_chefe", 5)
	hud.clear_boss()
	main.toggle_pause_menu()
	await _shot("28_pausa")
	main.show_options()
	await _shot("29_opcoes")
	main.close_options()
	main.close_pause_menu()
	hud.show_death()
	await _shot("30_queda")
	hud.death_overlay.visible = false
	for gm in hud.find_children("*", "PanelContainer", true, false):
		if gm.get("_mon_opt") != null:
			gm.visible = true
			await _shot("31_mestre")
			await _arrasta(gm)
			gm.visible = false
	if ["32", "33", "34", "35", "36", "37", "38", "loja", "ferreiro", "armeiro", "deposito", "cidade", "mestre_classe"].any(func(k): return _filter.is_empty() or str(main.args.get("uifilter", "")).contains(k)):
		await _city()
	print("[uishots] OK")
	get_tree().quit(0)

## Arrasta a janela do mestre pelo título, como um jogador: ela anda junto, não sai da tela, e um botão não a arrasta.
func _arrasta(w: Control) -> void:
	if not _wants("40_janela_arrastada"):
		return
	for caso in [[Vector2(120, 30), Vector2(-300, 40), true], [Vector2(120, 30), Vector2(-3000, -3000), true], [w.size - Vector2(90, 560), Vector2(200, 60), false]]:
		var antes := w.position
		var p: Vector2 = w.global_position + caso[0] if caso[2] else (w.find_children("*", "Button", true, false)[0] as Control).get_global_rect().get_center()
		var ate: Vector2 = p + caso[1]
		_mouse(p, false, Vector2.ZERO)
		await _frames(3)
		_botao(p, true)
		await _frames(2)
		_mouse(ate, true, ate - p)
		await _frames(2)
		_botao(ate, false)
		await _frames(3)
		var tela := w.get_viewport_rect().size
		var andou := not w.position.is_equal_approx(antes)
		var dentro := w.position.x >= 7.0 and w.position.y >= 7.0 and w.position.x + w.size.x * w.scale.x <= tela.x and w.position.y + w.size.y * w.scale.y <= tela.y
		print("[uishots] janela %s: de %s para %s, tamanho %s, tela %s %s" % ["pelo título" if caso[2] else "pelo botão", antes, w.position, w.size, tela, "ok" if andou == caso[2] and dentro else "FALHA"])
		await _shot("40_janela_arrastada%s" % ("" if caso[2] else "_botao"))

func _tela(p: Vector2) -> Vector2:
	return get_viewport().get_final_transform() * p

func _mouse(p: Vector2, apertado: bool, rel: Vector2) -> void:
	var e := InputEventMouseMotion.new()
	e.position = _tela(p)
	e.global_position = e.position
	e.relative = rel
	e.button_mask = MOUSE_BUTTON_MASK_LEFT if apertado else 0
	Input.parse_input_event(e)

func _botao(p: Vector2, apertado: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.position = _tela(p)
	e.global_position = e.position
	e.pressed = apertado
	e.button_mask = MOUSE_BUTTON_MASK_LEFT if apertado else 0
	Input.parse_input_event(e)

func _city() -> void:
	await _req("gm", {"cmd": "teleport", "mapId": "pedrambar", "x": 22.0, "z": 45.0})
	while main.map_id != "pedrambar" or main.world == null:
		await get_tree().process_frame
	await _frames(12)
	var hud = main.hud
	await _shot("32_cidade", 14)
	for spec in [["potions_resina", 22.0, 46.0, "33_loja"], ["armorer_amaro", 16.0, 46.5, "34_armeiro"], ["smith_gusmao", 13.0, 45.5, "35_ferreiro"],
			["storage_ambar", 40.0, 44.0, "36_deposito"], ["master_breaker", 14.0, 16.0, "37_mestre_classe"]]:
		await _req("gm", {"cmd": "teleport", "x": spec[1], "z": spec[2]})
		await _frames(3)
		var r := await _req("talk", {"npc": spec[0]})
		if not r.get("ok", false):
			print("[uishots] falha ", spec[3], " ", r)
			continue
		hud.show_npc(r)
		await _shot(spec[3], 8)
		hud.npc_panel.visible = false
	await _req("gm", {"cmd": "teleport", "mapId": "estrada_velha", "x": 40.0, "z": 50.0})
	while main.map_id != "estrada_velha" or main.world == null:
		await get_tree().process_frame
	await _frames(12)
	hud.toggle_map()
	await _shot("38_mapa_estrada", 6)
	hud.map_panel.visible = false
