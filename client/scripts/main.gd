extends Node
## Navegação do cliente (docs/07-navegacao.md):
## Título → Entrar → Personagens ⇄ Criação → Carregando → (Abertura, só personagem novo) → Mundo
## (+ menu de pausa e opções).
## Guarda o estado recebido do servidor (definições, ficha, diário, grupo).
## Argumentos (após "--"): --server=ws://host:7777 --account=x --password=y --autotest --navshots=pasta --sceneshots=pasta
##   --sem-abertura (nunca toca a abertura) · --abertura=pasta (força a abertura e grava capturas nela) ...

const WorldScript = preload("res://scripts/world.gd")
const HudScript = preload("res://scripts/hud.gd")
const MenuScene = preload("res://scripts/menu_scene.gd")
const Theme_ = preload("res://scripts/ui_theme.gd")
const BuildInfo = preload("res://scripts/build_info.gd")
const Credits = preload("res://scripts/credits.gd")

const SETTINGS_PATH := "user://opcoes.cfg"
const TIPS := [
	"Passe o mouse num item: o que estiver em vermelho você ainda não tem.",
	"Monstros acima do seu nível dão mais XP — e batem mais forte.",
	"Em grupo, cura, proteção e controle também rendem XP.",
	"Caiu? Você volta ao posto de guarda com metade da vida. Nada se perde.",
	"Cães de Ferrugem chamam os vizinhos quando você bate em um.",
	"O mestre da sua classe ensina a ler os requisitos dos itens.",
]

var _kicked_reason := ""  # motivo da última expulsão (mostrado no lugar do aviso genérico de queda)
var _transfer := {}         # várias zonas: transferência em curso { url, token, mapId }
var _after_login_note := "" # aviso mostrado na lista de personagens depois de refazer o login
var defs := {}
var ch := {}
var account := ""
var password := ""
var char_id := -1
var server_url := "ws://127.0.0.1:7777"
var args := {}
var in_world := false
var reconnecting := false
var map_id := "estrada_velha"
var journal := {}
var party = null
var chars_cache := []
var classes_cache := []
# "server": último servidor digitado na tela Entrar ("" = o padrão da release; ver _remember_server)
# "screen_shake": força do tremor da tela (0–1); "reduce_flash": a vinheta de dano vira uma tinta fixa (D189)
var settings := {"camera_sensitivity": 1.0, "show_names": true, "ui_scale": 1.0, "server": "", "screen_shake": 0.7, "reduce_flash": false, "camera_follow": true}
var snap_cache := {}   # entidades conhecidas (snapshots por diferença do servidor)
const PROTOCOL := 3    # versão do protocolo que este cliente fala (o servidor manda no "hello")
var server_hello := {}
var _hello_waiters: Array = []
var accounts_url := ""  # serviço de contas (teste público); vazio = deduzido do endereço do servidor
var state := "title"

var ui: CanvasLayer
var screen: Control
var status_label: Label
var world: Node3D
var hud: CanvasLayer
var menu_scene: Node3D
var pause_menu: Control
var options_panel: Control
var loading: Control
var autotest = null

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		var s: String = a.trim_prefix("--")
		var kv := s.split("=", true, 1)
		args[kv[0]] = kv[1] if kv.size() > 1 else "true"
	if args.has("licenses"):
		# --licenses=arquivo: grava o arquivo de licenças de terceiros que vai em cada pacote (release.yml) e sai
		get_tree().quit(0 if Credits.write_file(str(args["licenses"]), BuildInfo.version()) == OK else 1)
		return
	accounts_url = args.get("accounts", accounts_url)
	account = args.get("account", "")
	password = args.get("password", "")
	ritmo = preload("res://scripts/ritmo.gd").new()
	ritmo.main = self
	add_child(ritmo)
	_load_settings()
	# campo "Servidor": --server; senão o último que o jogador digitou (opções); senão o padrão que a release
	# grava (cinzas/servidor_padrao); senão o servidor local
	server_url = str(settings.get("server", ""))
	if server_url == "":
		server_url = BuildInfo.default_server()
	server_url = args.get("server", server_url)
	Net.connected.connect(_on_connected)
	Net.disconnected.connect(_on_disconnected)
	Net.message.connect(_on_message)
	ui = CanvasLayer.new()
	ui.layer = 10
	add_child(ui)
	if args.has("lightprobe"):
		var lp = preload("res://scripts/light_probe.gd").new()
		add_child(lp)
		lp.start()
		return
	if args.has("npcsheet"):
		# vitrine dos NPCs dos mapas (npc_sheet.gd)
		var ns = preload("res://scripts/npc_sheet.gd").new()
		add_child(ns)
		ns.start(args["npcsheet"])
		return
	if args.has("gallery"):
		var g = preload("res://scripts/gallery.gd").new()
		add_child(g)
		g.start(args["gallery"])
		return
	if args.has("monstros"):
		# vitrine dos monstros (D205): todos de data/monsters.json, o chefe em escala e os estados do corpo
		var mg = preload("res://scripts/monster_gallery.gd").new()
		add_child(mg)
		mg.start(args["monstros"])
		return
	if args.has("iconsheet"):
		# folha de contato dos ícones dos itens (D192, etapa 3): todos do zero, com o tempo de cada um
		var isheet = preload("res://scripts/icon_sheet.gd").new()
		add_child(isheet)
		isheet.start(args["iconsheet"])
		return
	if args.has("poseprobe"):
		var pp = preload("res://scripts/pose_probe.gd").new()
		add_child(pp)
		pp.start(args["poseprobe"], args.get("only", ""), int(args.get("focus", "-1")), int(args.get("group", "0")))
		return
	if args.has("animprobe"):
		# golpes e habilidades congelados em vários instantes (anim_probe.gd); --check só confere os números;
		# --states troca os golpes pelos estados do corpo (passada, empunhadura, tônico, queda, levantar, brasas);
		# --monsters mostra a queda de cada família de monstro
		var ap = preload("res://scripts/anim_probe.gd").new()
		add_child(ap)
		ap.start(args["animprobe"], args.get("set", ""), args.get("only", ""), args.has("check"), args.has("states"), args.has("monsters"))
		return
	if args.has("skillshots"):
		# fotos das habilidades no meio do golpe, de perto, com o corpo e o efeito juntos (skill_shots.gd)
		var ss = preload("res://scripts/skill_shots.gd").new()
		add_child(ss)
		ss.start(args["skillshots"])
		return
	if args.has("sceneshots"):
		autotest = preload("res://scripts/autotest.gd").new()
		add_child(autotest)
		autotest.start_scene(self)
		return
	if args.has("autotest") and not args.has("navshots"):
		autotest = preload("res://scripts/autotest.gd").new()
		add_child(autotest)
		autotest.start(self)
		return
	_ensure_menu_scene()
	show_title()
	if args.has("navshots"):
		autotest = preload("res://scripts/autotest.gd").new()
		add_child(autotest)
		autotest.start_nav(self)
	elif args.has("uishots"):
		var us = preload("res://scripts/ui_shots.gd").new()  # vitrine da interface: uma captura por painel
		add_child(us)
		us.start(self)
	elif args.has("contastest"):
		autotest = preload("res://scripts/autotest.gd").new()
		add_child(autotest)
		autotest.start_accounts(self)

# ---------------- opções ----------------
func _load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS_PATH) == OK:
		for k in settings.keys():
			settings[k] = cfg.get_value("opcoes", k, settings[k])
		# opções gravadas antes da tela cheia de fábrica: aquele "janela" não foi escolha de ninguém
		var antigo := not cfg.has_section_key("graficos", "quality")
		for k in gfx.keys():
			if not (antigo and k == "fullscreen"):
				gfx[k] = cfg.get_value("graficos", k, gfx[k])
	_apply_settings()

func _save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.load(SETTINGS_PATH)  # preserva o que não é desta tela
	for k in settings.keys():
		cfg.set_value("opcoes", k, settings[k])
	for k in gfx.keys():
		cfg.set_value("graficos", k, gfx[k])
	cfg.save(SETTINGS_PATH)
	_apply_settings()

func _apply_settings() -> void:
	if not is_inside_tree():
		return
	# a interface acompanha a janela pelo stretch canvas_items (project.godot, base 1280×720, D190); a escala das
	# opções multiplica essa
	get_tree().root.content_scale_factor = clampf(float(settings["ui_scale"]), UI_SCALE_MIN, UI_SCALE_MAX)
	_apply_graphics()

# ---------------- opções gráficas (computadores modestos) ----------------
# shadows: sombra do sol · fps_cap: 0 = sem limite, 30 ou 60 · fullscreen · light_mode: sem sombras,
# resolução 3D a 80% e só personagens a até 30 m animados · quality: "normal" (nativa, MSAA 4x) ou "alta" (cena
# desenhada a 150% e reduzida, sombras de 8192)
var gfx := {"shadows": true, "fps_cap": 0, "fullscreen": true, "light_mode": false, "quality": "normal"}
const ARGS_DE_JOGADOR := ["server", "account", "password", "accounts", "abertura", "sem-abertura"]

## Fotos, testes e vitrines guardam o tamanho pedido na linha de comando.
func _janela_fixa() -> bool:
	for k in args.keys():
		if not k in ARGS_DE_JOGADOR:
			return true
	return DisplayServer.get_name() == "headless"

## F11 ou Alt+Enter: entra e sai da tela cheia, e a escolha fica gravada.
func _tela_cheia_por_tecla(event: InputEvent) -> bool:
	if not (event is InputEventKey and event.pressed and not event.echo) or _janela_fixa():
		return false
	if event.keycode != KEY_F11 and not (event.keycode == KEY_ENTER and event.alt_pressed):
		return false
	gfx["fullscreen"] = not bool(gfx["fullscreen"])
	_save_settings()
	return true

func _input(event: InputEvent) -> void:
	if _tela_cheia_por_tecla(event):
		get_viewport().set_input_as_handled()

## Fração da resolução da janela em que a cena 3D é desenhada (a interface é sempre nativa).
func _escala_3d() -> float:
	if bool(gfx["light_mode"]):
		return 0.8
	var alt := maxf(1.0, float(DisplayServer.window_get_size().y)) if DisplayServer.get_name() != "headless" else 1080.0
	if str(gfx["quality"]) == "alta":
		return clampf(3240.0 / alt, 1.0, 1.5)
	if _janela_fixa() and not args.has("escala-jogo"):
		return 1.0   # fotos e testes: a janela pedida, inteira
	# D227: tela Retina ou 4K tem pontos demais para a cena inteira. Ela é desenhada em até 1080 linhas (menos ainda se
	# faltar placa: ritmo.gd) e ampliada com nitidez; textos e painéis seguem na resolução da tela.
	return clampf(LINHAS_3D / alt, 0.4, 1.0) * (ritmo.fator() if ritmo else 1.0)

const LINHAS_3D := 1080.0
var ritmo = null   # ritmo.gd

## O ajuste automático só vale na qualidade normal, com a janela de quem joga.
func ritmo_vale() -> bool:
	return not bool(gfx["light_mode"]) and str(gfx["quality"]) != "alta" and not _janela_fixa()

func aplica_escala_3d() -> void:
	var vp := get_viewport()
	var e := _escala_3d()
	var modo := Viewport.SCALING_3D_MODE_BILINEAR
	if e < 0.999 and RenderingServer.get_current_rendering_method() == "forward_plus":
		modo = Viewport.SCALING_3D_MODE_METALFX_SPATIAL if RenderingServer.get_current_rendering_driver_name() == "metal" else Viewport.SCALING_3D_MODE_FSR
	vp.scaling_3d_mode = modo
	vp.scaling_3d_scale = e
	vp.mesh_lod_threshold = 2.0   # D227: a versão simplificada de cada malha entra um pouco antes

var _gfx_fullscreen_applied = null
const VrmChar := preload("res://scripts/vrm_character.gd")
const Skins := preload("res://scripts/skins.gd")
const Gear := preload("res://scripts/gear.gd")
const Icons := preload("res://scripts/icons.gd")
const Glyphs := preload("res://scripts/glyphs.gd")

func _apply_graphics() -> void:
	Engine.max_fps = int(gfx["fps_cap"])
	var light := bool(gfx["light_mode"])
	VrmChar.anim_max_dist = 30.0 if light else 0.0
	Gear.set_light_mode(light)   # armas assadas sem microdetalhes e sem o pulso do refino (D192)
	aplica_escala_3d()
	if not get_window().size_changed.is_connected(_janela_mudou):
		get_window().size_changed.connect(_janela_mudou)
	RenderingServer.directional_shadow_atlas_set_size(8192 if str(gfx["quality"]) == "alta" and not light else 4096, true)
	var fs := bool(gfx["fullscreen"])
	if _gfx_fullscreen_applied != fs and not _janela_fixa():
		# fora da tela cheia a janela fica maximizada, com a barra do sistema à mão
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if fs else DisplayServer.WINDOW_MODE_MAXIMIZED)
	_gfx_fullscreen_applied = fs
	if world:
		world.apply_graphics(gfx)

func _janela_mudou() -> void:
	aplica_escala_3d()

func _graphics_options(v: VBoxContainer) -> void:
	var t := Label.new()
	t.text = "Gráficos"
	Theme_.as_title(t, 21)
	v.add_child(t)
	var light := CheckBox.new()
	light.text = "Modo leve (computadores modestos: sem sombras, menos detalhes)"
	light.button_pressed = bool(gfx["light_mode"])
	light.toggled.connect(func(on): gfx["light_mode"] = on)
	v.add_child(light)
	var sh := CheckBox.new()
	sh.text = "Sombras"
	sh.button_pressed = bool(gfx["shadows"])
	sh.toggled.connect(func(on): gfx["shadows"] = on)
	v.add_child(sh)
	var fs := CheckBox.new()
	fs.text = "Tela cheia (F11)"
	fs.button_pressed = bool(gfx["fullscreen"])
	fs.toggled.connect(func(on): gfx["fullscreen"] = on)
	v.add_child(fs)
	var al := CheckBox.new()
	al.text = "Qualidade alta (imagem mais nítida, para placas de vídeo fortes)"
	al.button_pressed = str(gfx["quality"]) == "alta"
	al.toggled.connect(func(on): gfx["quality"] = "alta" if on else "normal")
	v.add_child(al)
	var h := HBoxContainer.new()
	v.add_child(h)
	var l := Label.new()
	l.text = "Quadros por segundo"
	h.add_child(l)
	var ob := OptionButton.new()
	var caps := [0, 60, 30]
	for c in caps:
		ob.add_item("sem limite" if c == 0 else "até %d" % c)
	ob.selected = max(0, caps.find(int(gfx["fps_cap"])))
	ob.item_selected.connect(func(i): gfx["fps_cap"] = caps[i])
	h.add_child(ob)

# ---------------- utilidades de tela ----------------
func _ensure_menu_scene() -> void:
	if menu_scene == null:
		menu_scene = MenuScene.new()
		add_child(menu_scene)

func _clear_screen() -> void:
	if screen:
		screen.queue_free()
		screen = null
	status_label = null

## Tela de menu: fundo 3D visível, painel com título do jogo e subtítulo.
func _menu_panel(subtitle: String, align := "center", width := 420.0) -> VBoxContainer:
	_clear_screen()
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	screen = root
	ui.add_child(root)
	var shade := ColorRect.new()
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.color = Theme_.veil(0.12)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(shade)
	var holder: Container
	if align == "center":
		holder = CenterContainer.new()
		holder.set_anchors_preset(Control.PRESET_FULL_RECT)
	else:
		holder = MarginContainer.new()
		holder.set_anchors_preset(Control.PRESET_LEFT_WIDE if align == "left" else Control.PRESET_RIGHT_WIDE)
		holder.add_theme_constant_override("margin_left", 40)
		holder.add_theme_constant_override("margin_right", 40)
		holder.add_theme_constant_override("margin_top", 40)
		holder.add_theme_constant_override("margin_bottom", 40)
		if align == "right":
			holder.offset_left = -width - 80
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(holder)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", Theme_.panel_style(0.96))
	holder.add_child(panel)
	var box := VBoxContainer.new()
	box.custom_minimum_size = Vector2(width, 0)
	box.add_theme_constant_override("separation", 10)
	panel.add_child(box)
	var t := Label.new()
	t.text = "CINZAS DO MERIDIANO"
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	Theme_.as_title(t, 32)
	box.add_child(t)
	var sub := Label.new()
	sub.text = subtitle
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_color_override("font_color", Theme_.MUTED)
	sub.add_theme_font_size_override("font_size", 17)
	box.add_child(sub)
	box.add_child(_ornament(300.0))
	return box

func _button(box: Container, text: String, cb: Callable, primary := false) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, 38)
	b.add_theme_stylebox_override("normal", Theme_.button_style(primary, false))
	b.add_theme_stylebox_override("hover", Theme_.button_style(primary, true))
	b.add_theme_stylebox_override("pressed", Theme_.button_style(primary, true))
	# foco do teclado com contorno âmbar próprio, diferente do realce do mouse (D190)
	b.add_theme_stylebox_override("focus", Theme_.focus_style())
	if primary:
		b.add_theme_color_override("font_color", Color("#4a2a08"))
		b.add_theme_font_size_override("font_size", 17)
	b.pressed.connect(cb)
	box.add_child(b)
	return b

## Botão Voltar (ou Cancelar) de uma tela fora do mundo: o Esc aperta este botão (_unhandled_input, D183).
func _back_button(box: Container, text: String, cb: Callable, primary := false) -> Button:
	var b := _button(box, text, cb, primary)
	if screen:
		screen.set_meta("esc_back", b)
	return b

func _field(box: VBoxContainer, label: String, value: String, secret := false) -> LineEdit:
	var l := Label.new()
	l.text = label
	box.add_child(l)
	var e := LineEdit.new()
	e.text = value
	e.secret = secret
	# o campo focado engoliria o Esc (só soltaria o foco): com foco inicial nos campos (D190), o Esc continua
	# fazendo o que o Voltar da tela faz (D183)
	e.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventKey and ev.pressed and not ev.echo and (ev as InputEventKey).keycode == KEY_ESCAPE \
				and screen and screen.has_meta("esc_back") and loading == null:
			e.accept_event()
			var back = screen.get_meta("esc_back")
			if is_instance_valid(back) and (back as Button).is_visible_in_tree():
				(back as Button).pressed.emit())
	box.add_child(e)
	return e

func _status(box: VBoxContainer) -> void:
	status_label = Label.new()
	status_label.autowrap_mode = TextServer.AUTOWRAP_WORD
	status_label.add_theme_color_override("font_color", Theme_.MUTED)
	box.add_child(status_label)

func set_status(text: String, bad := false) -> void:
	if status_label:
		status_label.text = text
		status_label.visible = true  # as telas de personagem a escondem enquanto está vazia
		status_label.add_theme_color_override("font_color", Theme_.RED if bad else Theme_.MUTED)
	if bad:
		Sfx.ui("ui_error")

# ---------------- TÍTULO ----------------
func show_title() -> void:
	state = "title"
	_ensure_menu_scene()
	menu_scene.set_view("title")
	Sfx.set_mood("title")   # abertura: o primeiro e o segundo toque dos sinos
	_clear_screen()
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	screen = root
	ui.add_child(root)
	# coluna centrada na vertical, acima do rodapé; com pouca altura (interface ampliada nas opções) o título
	# encolhe para os quatro botões caberem
	var compact := get_viewport().get_visible_rect().size.y < 560.0
	var area := MarginContainer.new()
	area.set_anchors_preset(Control.PRESET_FULL_RECT)
	area.add_theme_constant_override("margin_left", 70)
	area.add_theme_constant_override("margin_top", 16)
	area.add_theme_constant_override("margin_bottom", 58)
	area.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(area)
	var col := VBoxContainer.new()
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_theme_constant_override("separation", 8 if compact else 12)
	area.add_child(col)
	var t := Label.new()
	t.text = "CINZAS DO\nMERIDIANO"
	Theme_.as_title(t, 50 if compact else 72)
	Theme_.on_world(t, Color("#fff1cf"), 16)
	t.add_theme_constant_override("line_spacing", -14)
	t.add_theme_color_override("font_shadow_color", Color("#3b2a52", 0.55))
	t.add_theme_constant_override("shadow_offset_y", 5)
	t.add_theme_constant_override("shadow_outline_size", 18)
	col.add_child(t)
	var sub := Label.new()
	sub.text = "Os sinos voltaram a tocar debaixo da terra."
	Theme_.on_world(sub, Color("#fff2dc"), 7)
	sub.add_theme_font_size_override("font_size", 19)
	col.add_child(sub)
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 4 if compact else 18)
	col.add_child(gap)
	var btns := VBoxContainer.new()
	btns.custom_minimum_size = Vector2(240, 0)
	btns.add_theme_constant_override("separation", 8)
	col.add_child(btns)
	_button(btns, "Jogar", show_login, true).grab_focus.call_deferred()  # foco inicial (D190)
	_button(btns, "Opções", show_options)
	_button(btns, "Créditos e licenças", show_credits)
	_button(btns, "Sair", func(): get_tree().quit())
	# rodapé, no canto inferior esquerdo: a versão inteira do cliente (a mesma que vai no /bug) e o protocolo,
	# e embaixo o crédito dos modelos. Uma coluna só: com a interface ampliada as duas linhas não se cruzam.
	var foot := VBoxContainer.new()
	foot.add_theme_constant_override("separation", 2)
	root.add_child(foot)
	var ver := Label.new()
	ver.name = "VersionLabel"
	ver.text = "Teste público · versão %s · protocolo %d" % [BuildInfo.version(), PROTOCOL]
	ver.add_theme_font_size_override("font_size", 13)
	Theme_.on_world(ver, Theme_.LIGHT, 5)
	foot.add_child(ver)
	var cred := Label.new()
	cred.text = "Personagens e animações: Quaternius e Kay Lousberg (CC0)"
	cred.add_theme_font_size_override("font_size", 12)
	Theme_.on_world(cred, Theme_.LIGHT, 5)
	foot.add_child(cred)
	foot.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT, Control.PRESET_MODE_MINSIZE, 18)
	foot.grow_vertical = Control.GROW_DIRECTION_BEGIN

## Créditos e licenças (D151): créditos do jogo e dos modelos, licença do Godot Engine, componentes de
## terceiros e os textos das licenças (o mesmo conteúdo do LICENCAS-TERCEIROS.txt dos pacotes).
func show_credits() -> void:
	state = "credits"
	_ensure_menu_scene()
	menu_scene.set_view("title")
	var box := _menu_panel("Créditos e licenças", "center", 760)
	var tabs := TabContainer.new()
	tabs.name = "CreditsTabs"
	# cabe na tela também com a interface ampliada (escala até 1,5 nas opções; o retângulo visível já vem
	# dividido pela escala)
	var avail := get_viewport().get_visible_rect().size
	tabs.custom_minimum_size = Vector2(minf(760.0, avail.x - 80.0), clampf(avail.y - 270.0, 200.0, 430.0))
	box.custom_minimum_size.x = tabs.custom_minimum_size.x
	box.add_child(tabs)
	var pages := [
		["Créditos", Credits.game_text(BuildInfo.version())],
		["Godot Engine", Credits.engine_text()],
		["Terceiros", Credits.components_text()],
		["Licenças", Credits.licenses_text()],
	]
	for i in pages.size():
		var rt := RichTextLabel.new()
		rt.bbcode_enabled = false
		rt.text = pages[i][1]
		rt.selection_enabled = true
		rt.scroll_active = true
		rt.add_theme_color_override("default_color", Theme_.TEXT)
		rt.add_theme_font_size_override("normal_font_size", 14)
		tabs.add_child(rt)
		tabs.set_tab_title(i, pages[i][0])
	_back_button(box, "Voltar", show_title, true)

# ---------------- ENTRAR ----------------
var _pending_register := false

func show_login() -> void:
	state = "login"
	_ensure_menu_scene()
	menu_scene.set_view("login")
	var box := _menu_panel("Entrar")
	var e_url := _field(box, "Servidor", server_url)
	var e_acc := _field(box, "Conta", account)
	var e_pass := _field(box, "Senha", password, true)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	box.add_child(row)
	var b1 := _button(row, "Entrar", func():
		server_url = e_url.text.strip_edges(); account = e_acc.text.strip_edges(); password = e_pass.text
		connect_and_login(false), true)
	b1.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var b2 := _button(row, "Criar conta", func():
		server_url = e_url.text.strip_edges(); account = e_acc.text.strip_edges(); password = e_pass.text
		connect_and_login(true))
	b2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	# serviço de contas: confirmar o e-mail a qualquer momento (não só logo depois do cadastro)
	var row2 := HBoxContainer.new()
	row2.add_theme_constant_override("separation", 8)
	box.add_child(row2)
	var b3 := _button(row2, "Confirmar e-mail", func():
		server_url = e_url.text.strip_edges(); account = e_acc.text.strip_edges()
		show_verify_accounts("", account))
	b3.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var b4 := _button(row2, "Esqueci a senha", func():
		server_url = e_url.text.strip_edges()
		show_forgot_accounts())
	b4.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_back_button(box, "Voltar", func():
		Net.close()
		show_title())
	_status(box)
	e_pass.text_submitted.connect(func(_t): b1.pressed.emit())
	# foco inicial (D190): na Conta, ou na Senha quando a conta já vem preenchida; Enter na Conta passa para a Senha
	e_acc.text_submitted.connect(func(_t): e_pass.grab_focus())
	(e_pass if e_acc.text != "" else e_acc).grab_focus.call_deferred()

## Guarda nas opções o servidor usado na tela Entrar (D150): na próxima vez o campo já vem com ele. O padrão
## da release fica guardado como "" para que uma versão nova com outro SERVIDOR_PADRAO valha para quem nunca
## mudou o campo; um --server da linha de comando vale só para aquela execução e não é guardado.
func _remember_server() -> void:
	if args.has("server") and server_url == str(args["server"]):
		return
	var keep := "" if server_url == BuildInfo.default_server() else server_url
	if str(settings.get("server", "")) != keep:
		settings["server"] = keep
		_save_settings()

func connect_and_login(register: bool) -> void:
	_remember_server()
	_pending_register = register
	_kicked_reason = ""
	set_status("Conectando a %s..." % server_url)
	if Net.is_open() and Net.url == server_url:
		# a conexão de uma tentativa anterior (senha errada, e-mail a confirmar, termos novos) continua aberta,
		# e o "hello" dela vale: zerá-lo deixaria o login esperando um "hello" que não vem mais
		_after_connect()
	else:
		server_hello = {}
		_hello_waiters.clear()
		Net.close()  # aberta para outro endereço (o campo Servidor mudou): fecha antes de abrir a nova
		Net.connect_to(server_url)

func _on_connected() -> void:
	if not _transfer.is_empty():
		_send_transfer()  # chegada na outra zona (várias zonas)
		return
	# o --autotest faz o próprio login; --navshots e --contastest passam pelas telas, como o jogador
	if autotest != null and not reconnecting and not args.has("navshots") and not args.has("contastest"):
		return
	_after_connect()

func _after_connect() -> void:
	if _pending_register:
		_pending_register = false
		_when_hello(func():
			if str(server_hello.get("auth", "both")) == "token":
				show_register_accounts()
				return
			Net.request("register", {"account": account, "password": password}, func(r):
				if not r["ok"] and r.get("code", "") != "account_exists":
					set_status(r["reason"], true)
					return
				_login()))
	else:
		_login()

# ---------------- CONTA (serviço de contas do teste público) ----------------
func show_register_accounts() -> void:
	state = "login"
	var box := _menu_panel("Criar conta")
	var e_acc := _field(box, "Conta", account)
	var e_mail := _field(box, "E-mail", "")
	var e_pass := _field(box, "Senha (8 ou mais caracteres)", password, true)
	# aceite dos termos (o serviço de contas recusa o cadastro sem ele)
	var agree := CheckBox.new()
	agree.text = "Tenho 13 anos ou mais e aceito os Termos de Uso e a Política de Privacidade"
	agree.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	agree.custom_minimum_size = Vector2(360, 0)
	box.add_child(agree)
	_terms_links(box)
	_button(box, "Criar e receber o código", func():
		if not agree.button_pressed:
			set_status("Para criar a conta, marque a confirmação de idade e de aceite dos termos.", true)
			return
		account = e_acc.text.strip_edges(); password = e_pass.text
		_accounts_post("/contas", {"conta": account, "email": e_mail.text.strip_edges(), "senha": password, "aceite": true}, func(ok: bool, b: Dictionary):
			if ok:
				show_verify_accounts(str(b.get("mensagem", "")), account)
			else:
				set_status(str(b.get("erro", "Não foi possível criar a conta.")), true)), true)
	_back_button(box, "Voltar", show_login)
	_status(box)

## Links para os textos dos Termos de Uso e da Política de Privacidade (abrem no navegador).
func _terms_links(box: VBoxContainer) -> void:
	var links := HBoxContainer.new()
	links.add_theme_constant_override("separation", 12)
	box.add_child(links)
	for spec in [["Ler os Termos de Uso", "/termos"], ["Ler a Política de Privacidade", "/privacidade"]]:
		var lb := LinkButton.new()
		lb.text = spec[0]
		var path: String = spec[1]
		lb.pressed.connect(func(): OS.shell_open(_accounts_base() + path))
		links.add_child(lb)

func _note(box: Container, text: String) -> Label:
	var l := Label.new()
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(400, 0)
	box.add_child(l)
	return l

## Tela do código de confirmação. Funciona sozinha: logo depois do cadastro, pelo botão "Confirmar e-mail"
## da tela Entrar (depois de fechar o jogo, por exemplo) ou quando o login é recusado por e-mail não
## confirmado (aí a conta já vem preenchida). Pede a conta e o código; dá para pedir outro código.
func show_verify_accounts(msg := "", conta := "") -> void:
	state = "login"
	var box := _menu_panel("Confirmar e-mail")
	_note(box, msg if msg != "" else "Digite o nome da conta e o código de 6 dígitos que enviamos para o e-mail do cadastro.")
	var e_acc := _field(box, "Conta", conta if conta != "" else account)
	var e_code := _field(box, "Código", "")
	var confirm := func():
		account = e_acc.text.strip_edges()
		_accounts_post("/contas/verificar", {"conta": account, "codigo": e_code.text.strip_edges()}, func(ok: bool, b: Dictionary):
			if ok:
				show_login()
				set_status(str(b.get("mensagem", "Conta confirmada. Já dá para entrar.")))
			else:
				set_status(str(b.get("erro", "Conta ou código incorretos.")), true))
	_button(box, "Confirmar", confirm, true)
	_button(box, "Reenviar código", func():
		account = e_acc.text.strip_edges()
		if account == "":
			set_status("Digite o nome da conta para receber outro código.", true)
			return
		_accounts_post("/contas/reenviar", {"conta": account}, func(ok: bool, b: Dictionary):
			if ok:
				set_status(str(b.get("mensagem", "Pedido enviado.")))
			else:
				set_status(str(b.get("erro", "Não foi possível pedir outro código.")), true)))
	var hint := _note(box, "O código vale 30 minutos. Não chegou? Confira o lixo eletrônico e use Reenviar código (um por minuto, até 10 por dia). Trocar a senha em Esqueci a senha também confirma a conta.")
	hint.add_theme_font_size_override("font_size", 12)
	hint.add_theme_color_override("font_color", Theme_.MUTED)
	_button(box, "Esqueci a senha", show_forgot_accounts)
	_back_button(box, "Voltar", show_login)
	_status(box)
	e_code.text_submitted.connect(func(_t): confirm.call())

## Termos novos: o serviço de contas recusou a sessão porque a conta aceitou uma versão anterior dos Termos de
## Uso e da Política de Privacidade. Aceitar grava a versão e a data na conta e o login segue. Quem não quiser
## aceitar pode baixar os dados ou excluir a conta daqui mesmo.
func show_terms_accounts(version: int, msg := "") -> void:
	state = "login"
	var box := _menu_panel("Termos atualizados")
	_note(box, msg if msg != "" else "Os Termos de Uso e a Política de Privacidade mudaram (versão %d). Leia e aceite para continuar jogando." % version)
	_terms_links(box)
	var agree := CheckBox.new()
	agree.text = "Li e aceito os Termos de Uso e a Política de Privacidade (versão %d)" % version
	agree.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	agree.custom_minimum_size = Vector2(360, 0)
	box.add_child(agree)
	_button(box, "Aceitar e entrar", func():
		if not agree.button_pressed:
			set_status("Para continuar, marque o aceite dos termos.", true)
			return
		_accounts_post("/termos/aceitar", {"conta": account, "senha": password, "aceite": true}, func(ok: bool, b: Dictionary):
			if not ok:
				set_status(str(b.get("erro", "Não foi possível registrar o aceite.")), true)
				return
			connect_and_login(false)), true)
	var back := func(): show_terms_accounts(version, msg)
	_button(box, "Não aceito: baixar meus dados", func(): show_export_data(back))
	_button(box, "Não aceito: excluir a conta", func(): show_delete_account(true, back))
	_back_button(box, "Voltar", show_login)
	_status(box)

func show_forgot_accounts() -> void:
	var box := _menu_panel("Esqueci a senha")
	var e_mail := _field(box, "E-mail", "")
	_button(box, "Enviar código", func():
		_accounts_post("/senha/esqueci", {"email": e_mail.text.strip_edges()}, func(_ok: bool, b: Dictionary):
			set_status(str(b.get("mensagem", "Se o e-mail tiver conta, enviamos um código.")))), true)
	var e_code := _field(box, "Código", "")
	var e_new := _field(box, "Nova senha", "", true)
	_button(box, "Trocar a senha", func():
		_accounts_post("/senha/redefinir", {"email": e_mail.text.strip_edges(), "codigo": e_code.text.strip_edges(), "senha": e_new.text}, func(ok: bool, b: Dictionary):
			if ok:
				show_login()
				set_status("Senha trocada. Entre com a nova senha.")
			else:
				set_status(str(b.get("erro", "Não foi possível trocar a senha.")), true)))
	_back_button(box, "Voltar", show_login)
	_status(box)

## Exclusão da própria conta (privacidade), confirmada com a senha. Da tela de personagens vai pelo servidor
## de zona (que confere se nenhum personagem está no mundo); da tela de termos novos, sem sessão na zona, vai
## pelo serviço de contas (POST /contas/excluir).
func show_delete_account(via_accounts := false, back := Callable()) -> void:
	var go_back: Callable = back if back.is_valid() else func(): show_chars()
	var box := _menu_panel("Excluir conta")
	var warn := _note(box, "Isto apaga a conta %s, os personagens, os itens e o e-mail. Não dá para desfazer." % account)
	warn.add_theme_color_override("font_color", Theme_.RED)
	var e_pass := _field(box, "Senha", "", true)
	var done := func():
		account = ""; password = ""
		Net.close()
		show_title()
	_button(box, "Excluir para sempre", func():
		if via_accounts:
			_accounts_post("/contas/excluir", {"conta": account, "senha": e_pass.text}, func(ok: bool, b: Dictionary):
				if ok:
					done.call()
				else:
					set_status(str(b.get("erro", "Não foi possível excluir a conta.")), true))
			return
		set_status("Conferindo a senha...")
		Net.request("delete_account", {"password": e_pass.text}, func(r):
			if r["ok"]:
				done.call()
			else:
				set_status(r["reason"], true)))
	_back_button(box, "Cancelar", go_back)
	_status(box)

# ---------------- BAIXAR MEUS DADOS (direito de acesso da LGPD) ----------------
const EXPORT_DIR := "user://dados"
var _export_text := ""  # último JSON baixado, para salvar uma cópia em outro lugar
var _export_box: VBoxContainer = null  # caminho do arquivo e botões da tela aberta (sai com a tela)

## Pede a senha, chama POST /contas/dados no serviço de contas e grava o JSON em user://dados (mostrando o
## caminho, com um botão para abrir a pasta); dá para salvar uma cópia onde o jogador quiser (FileDialog).
func show_export_data(back := Callable()) -> void:
	var go_back: Callable = back if back.is_valid() else func(): show_chars(_selected_char)
	_export_text = ""
	var box := _menu_panel("Baixar meus dados")
	_note(box, "Você recebe um arquivo JSON com tudo o que guardamos da conta %s: os dados da conta (e-mail, aceite dos termos, suspensões), os personagens, itens, missões, clãs e os registros de segurança." % account)
	var e_pass := _field(box, "Senha", "", true)
	var result := VBoxContainer.new()  # caminho do arquivo e botões, depois de baixar
	result.add_theme_constant_override("separation", 8)
	_export_box = result
	var fetch := func():
		set_status("Baixando seus dados...")
		# a resposta usa _export_box, não a variável local: quem sai da tela antes dela chegar desistiu do download
		# (a tela já foi apagada e não há onde mostrar o caminho)
		_accounts_post("/contas/dados", {"conta": account, "senha": e_pass.text}, func(ok: bool, b: Dictionary):
			if not is_instance_valid(_export_box):
				return
			if not ok or not (b.get("dados") is Dictionary):
				set_status(str(b.get("erro", "Não foi possível baixar os dados.")), true)
				return
			_export_save(_export_box, JSON.stringify(b["dados"], "  ", false)))
	_button(box, "Baixar", fetch, true)
	box.add_child(result)
	_back_button(box, "Voltar", func():
		_export_text = ""
		go_back.call())
	_status(box)
	e_pass.text_submitted.connect(func(_t): fetch.call())

func _export_save(result: VBoxContainer, text: String) -> void:
	_export_text = text
	for c in result.get_children():
		c.queue_free()
	var stamp := Time.get_datetime_string_from_system().replace("T", "-").replace(":", "-")
	var file := "cinzas-dados-%s-%s.json" % [account.to_lower(), stamp]
	DirAccess.make_dir_recursive_absolute(EXPORT_DIR)
	var path := EXPORT_DIR.path_join(file)
	if not _write_text(path, text):
		set_status("Não foi possível gravar o arquivo em %s." % ProjectSettings.globalize_path(path), true)
		return
	var l := Label.new()
	l.text = "Arquivo salvo em:"
	result.add_child(l)
	var shown := LineEdit.new()  # só leitura, mas dá para selecionar e copiar o caminho
	shown.text = ProjectSettings.globalize_path(path)
	shown.editable = false
	result.add_child(shown)
	_button(result, "Abrir a pasta", func(): OS.shell_open(ProjectSettings.globalize_path(EXPORT_DIR)))
	_button(result, "Salvar uma cópia em outro lugar...", func(): _export_pick(file))
	set_status("Pronto: seus dados foram baixados.")

func _export_pick(file: String) -> void:
	var dlg := FileDialog.new()
	dlg.title = "Salvar uma cópia dos meus dados"
	dlg.file_mode = FileDialog.FILE_MODE_SAVE_FILE
	dlg.access = FileDialog.ACCESS_FILESYSTEM
	dlg.use_native_dialog = true
	dlg.filters = PackedStringArray(["*.json ; Arquivo JSON"])
	var docs := OS.get_system_dir(OS.SYSTEM_DIR_DOCUMENTS)
	if docs != "":
		dlg.current_dir = docs
	dlg.current_file = file
	dlg.file_selected.connect(func(p: String):
		dlg.queue_free()
		if _write_text(p, _export_text):
			set_status("Cópia salva em %s." % p)
		else:
			set_status("Não foi possível gravar em %s." % p, true))
	dlg.canceled.connect(dlg.queue_free)
	ui.add_child(dlg)
	dlg.popup_centered_ratio(0.6)

func _write_text(path: String, text: String) -> bool:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(text)
	f.close()
	return true
## Exclusão de um personagem (a conta continua). Confirmação dupla: digitar o nome do personagem (aqui, no
## cliente) e a senha da conta (conferida no servidor, com limite de tentativas).
func show_delete_char(cid: int) -> void:
	var c: Dictionary = {}
	for x in chars_cache:
		if int(x["id"]) == cid:
			c = x
	if c.is_empty():
		show_chars()
		return
	var char_name: String = str(c["name"])
	var box := _menu_panel("Excluir personagem")
	var warn := Label.new()
	warn.text = "Isto apaga %s: itens, ouro, missões e o lugar no clã (se for o líder, a liderança passa para quem tem o maior cargo). As peças guardadas no depósito da conta continuam lá. Não dá para desfazer." % char_name
	warn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	warn.add_theme_color_override("font_color", Theme_.RED)
	box.add_child(warn)
	var e_name := _field(box, "Digite o nome do personagem (%s)" % char_name, "")
	var e_pass := _field(box, "Senha da conta", "", true)
	_button(box, "Excluir personagem para sempre", func():
		if e_name.text.strip_edges() != char_name:
			set_status("O nome digitado não confere com %s." % char_name, true)
			return
		if e_pass.text == "":
			set_status("Digite a senha da conta.", true)
			return
		set_status("Conferindo a senha...")
		Net.request("delete_char", {"charId": cid, "password": e_pass.text}, func(r):
			if not r["ok"]:
				set_status(str(r["reason"]), true)
				return
			chars_cache = r.get("chars", [])
			if r.has("classes"):
				classes_cache = r["classes"]
			if char_id == cid:
				char_id = -1
			show_chars()
			set_status("%s foi excluído." % char_name)))
	_back_button(box, "Cancelar", func(): show_chars(cid))
	_status(box)

## Espera o "hello" do servidor (versão e modo de login) antes de seguir.
func _when_hello(cb: Callable) -> void:
	if not server_hello.is_empty():
		cb.call()
	else:
		_hello_waiters.append(cb)

func _login() -> void:
	_when_hello(func():
		if str(server_hello.get("auth", "both")) == "token":
			_login_with_accounts()
		else:
			Net.request("login", {"account": account, "password": password, "delta": true}, _on_login))

## Teste público: conta e senha vão ao serviço de contas, que devolve um token de uso único para a zona.
func _login_with_accounts() -> void:
	set_status("Entrando pelo serviço de contas...")
	_accounts_post("/sessoes", {"conta": account, "senha": password}, func(ok: bool, body: Dictionary):
		if not ok:
			if not _accounts_login_blocked(body):
				_login_failed(str(body.get("erro", "Não foi possível entrar.")))
			return
		Net.request("login_token", {"token": body["token"], "delta": true}, _on_login))

## Login recusado pelo serviço de contas com um caminho a seguir: e-mail não confirmado abre a tela do código
## (com a conta preenchida e a explicação); termos novos abrem a tela de aceite. Se a recusa vier ao
## reconectar de dentro do mundo, sai do mundo antes, mantendo aberta a conexão nova da reconexão (ainda sem
## login): a próxima tentativa a reaproveita, e o fim dela não aparece na tela como "Sem conexão". Devolve
## false para as outras recusas (senha, suspensão).
func _accounts_login_blocked(body: Dictionary) -> bool:
	var code := str(body.get("codigo", ""))
	if code != "confirmar" and code != "termos":
		return false
	if state == "world" or in_world or reconnecting:
		leave_world(true, true)
	if code == "confirmar":
		show_verify_accounts(str(body.get("erro", "Confirme seu e-mail antes de entrar: digite o código que enviamos para o e-mail do cadastro (ou peça outro).")), account)
	else:
		show_terms_accounts(int(body.get("versao", 0)), str(body.get("erro", "")))
	return true

## Serviço de contas: --accounts ou, sem ele, deduzido do campo Servidor. wss://HOST (teste público, atrás do
## proxy) → https://HOST/contas, com a porta quando houver (wss://HOST:8443 → https://HOST:8443/contas, D183);
## ws://HOST[:PORTA] (desenvolvimento) → http://HOST:7780, a porta padrão do serviço de contas.
func _accounts_base() -> String:
	if accounts_url != "":
		return accounts_url.trim_suffix("/")
	var u := server_url.strip_edges()
	var sep := u.find("://")
	var authority := (u.substr(sep + 3) if sep >= 0 else u).get_slice("/", 0).get_slice("?", 0).get_slice("#", 0)
	var host := authority
	var port := ""
	if authority.begins_with("["):
		# IPv6 entre colchetes: [::1]:7777
		var close := authority.find("]")
		if close > 0:
			host = authority.substr(0, close + 1)
			port = authority.substr(close + 1).trim_prefix(":")
	elif authority.contains(":"):
		host = authority.get_slice(":", 0)
		port = authority.get_slice(":", 1)
	# o esquema em qualquer caixa ("Wss://", como um app de mensagens deixa): o WebSocket do Godot o aceita assim (D179)
	if u.to_lower().begins_with("wss://"):
		return "https://%s%s/contas" % [host, (":" + port) if port.is_valid_int() else ""]
	return "http://%s:7780" % host

## Prazo de 30 s: bem acima do prazo do envio de e-mail no servidor (SMTP_TIMEOUT_MS, 10 s em server/src/mailer.js),
## para o cadastro com o SMTP preso chegar como 202 (tela do código) e não como "Serviço de contas indisponível" (D178).
func _accounts_post(path: String, body: Dictionary, cb: Callable) -> void:
	var http := HTTPRequest.new()
	add_child(http)
	http.timeout = 30.0
	http.request_completed.connect(func(result: int, code: int, _h: PackedStringArray, raw: PackedByteArray):
		http.queue_free()
		var data = JSON.parse_string(raw.get_string_from_utf8()) if raw.size() > 0 else null
		var d: Dictionary = data if data is Dictionary else {}
		if result != HTTPRequest.RESULT_SUCCESS:
			d = {"erro": "Serviço de contas indisponível (%s)." % _accounts_base()}
		cb.call(result == HTTPRequest.RESULT_SUCCESS and code >= 200 and code < 300 and d.get("ok", false), d))
	var err := http.request(_accounts_base() + path, ["Content-Type: application/json"], HTTPClient.METHOD_POST, JSON.stringify(body))
	if err != OK:
		http.queue_free()
		cb.call(false, {"erro": "Não foi possível falar com o serviço de contas."})

## Login recusado. Reconectando de dentro do mundo (conta suspensa, por exemplo), o motivo vai para o
## aviso de conexão, que tem também a saída para o título; fora do mundo, para a linha de status.
func _login_failed(reason: String) -> void:
	if reconnecting and state == "world" and hud:
		reconnecting = false
		hud.show_disconnect(reason)
		Sfx.ui("ui_error")
	else:
		set_status(reason, true)

func _on_login(r: Dictionary) -> void:
	if not r["ok"]:
		# servidor com login por senha e conta do serviço de contas ainda sem e-mail confirmado
		if str(r.get("code", "")) == "unverified" and not (reconnecting and state == "world"):
			show_verify_accounts("Confirme seu e-mail antes de entrar: digite o código que enviamos para o e-mail do cadastro (ou peça outro).", account)
			return
		_login_failed(str(r["reason"]))
		return
	chars_cache = r["chars"]
	classes_cache = r["classes"]
	if reconnecting and char_id >= 0 and state == "world":
		enter_world(char_id)
	else:
		reconnecting = false
		show_chars()
		if _after_login_note != "":
			set_status(_after_login_note, true)
			_after_login_note = ""

# ---------------- PERSONAGENS ----------------
var _selected_char := -1

func show_chars(select_id := -1) -> void:
	state = "chars"
	VrmChar.preload_models()  # os dois modelos em segundo plano, antes do mundo (D190)
	_ensure_menu_scene()
	menu_scene.set_view("chars")
	_char_screen("Personagens de %s" % account)
	if select_id < 0 and not chars_cache.is_empty():
		select_id = int(chars_cache[0]["id"])
	_selected_char = select_id
	# ---- coluna da esquerda: os personagens da conta, em cartões
	var left := _frame_box(Control.PRESET_LEFT_WIDE, 330.0)
	_frame_header(left, "Seus personagens", "%d de 4 vagas usadas" % chars_cache.size())
	var sel: Dictionary = {}
	if chars_cache.is_empty():
		var l := _col_note(left, "Nenhum personagem ainda.\nCrie um voluntário das caravanas.")
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		menu_scene.clear_character() # (o último acabou de ser excluído: a prévia dele sai)
	for c in chars_cache:
		var cid := int(c["id"])
		var cls_name: String = defs.get("classes", {}).get(c["classId"], {}).get("name", c["classId"])
		var b := _card(left, "%s\n%s · nível %d" % [c["name"], cls_name, int(c["level"])], _origin_color(c["classId"]), cid == select_id, func(): show_chars(cid), Glyphs.class_texture(str(c["classId"])))
		b.custom_minimum_size = Vector2(0, 58)
		if cid == select_id:
			sel = c
			menu_scene.show_character(c["classId"], _kit_weapon(c["classId"]), _kit_gear(c["classId"]))
	var fill := Control.new()
	fill.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left.add_child(fill)
	if chars_cache.size() < 4:
		_button(left, "Criar novo personagem", show_create)
	# ---- coluna da direita: a ficha do escolhido e as opções da conta
	var right := _frame_box(Control.PRESET_RIGHT_WIDE, 330.0)
	if sel.is_empty():
		_frame_header(right, "Conta", account)
	else:
		var cls: Dictionary = defs.get("classes", {}).get(sel["classId"], {})
		var od: Dictionary = defs.get("origins", {}).get(cls.get("origin", ""), {})
		_frame_header(right, str(sel["name"]), "%s · nível %d" % [cls.get("name", sel["classId"]), int(sel["level"])])
		var where := _col_note(right, "Está em: %s" % defs.get("maps", {}).get(sel.get("mapId", ""), {}).get("name", "?"))
		where.add_theme_color_override("font_color", Theme_.TEXT)
		var orl := _col_note(right, "Origem: %s — %s" % [od.get("name", ""), od.get("city", "")])
		orl.add_theme_color_override("font_color", _origin_color(sel["classId"]))
		var rs := _col_note(right, str(cls.get("resumo", cls.get("role", ""))))
		rs.add_theme_font_size_override("font_size", 14)
	var fill2 := Control.new()
	fill2.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.add_child(fill2)
	_button(right, "Baixar meus dados", func(): show_export_data())
	if _selected_char >= 0:
		var sid := _selected_char
		_button(right, "Excluir personagem", func(): show_delete_char(sid))
	_button(right, "Excluir conta", func(): show_delete_account())
	# ---- faixa de baixo, no centro: Jogar e Voltar
	var bottom := _bottom_bar(440.0)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	bottom.add_child(row)
	if _selected_char >= 0:
		var play := _big_button(row, "Jogar", func(): enter_world(_selected_char))
		play.grab_focus.call_deferred()  # D190
	var back := _back_button(row, "Voltar", func():
		Net.close()
		show_login())
	back.custom_minimum_size = Vector2(120, 46)
	_status(bottom)
	status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status_label.visible = false

# ---------- peças das telas de personagem (D-telas: moldura dupla de bronze e ouro, prévia 3D no centro) ----------
## Fundo da tela de personagens: escurece as bordas (a prévia no centro fica em destaque) e põe o nome do jogo no
## alto. O primeiro rótulo é o nome do jogo e o segundo o subtítulo, como em _menu_panel (o autotest lê o subtítulo).
func _char_screen(subtitle: String) -> void:
	_clear_screen()
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	screen = root
	ui.add_child(root)
	for side in [0, 1, 2]:  # esquerda, direita, baixo
		var g := Gradient.new()
		g.set_color(0, Theme_.veil(0.42))
		g.set_color(1, Theme_.veil(0.0))
		var gt := GradientTexture2D.new()
		gt.gradient = g
		gt.width = 64
		gt.height = 64
		if side == 1:
			gt.fill_from = Vector2(1, 0)
			gt.fill_to = Vector2(0, 0)
		elif side == 2:
			gt.fill_from = Vector2(0, 1)
			gt.fill_to = Vector2(0, 0)
		var tr := TextureRect.new()
		tr.texture = gt
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_SCALE
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if side == 0:
			tr.set_anchors_preset(Control.PRESET_LEFT_WIDE)
			tr.offset_right = 520
		elif side == 1:
			tr.set_anchors_preset(Control.PRESET_RIGHT_WIDE)
			tr.offset_left = -520
		else:
			tr.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
			tr.offset_top = -200
		root.add_child(tr)
	var top := Gradient.new()
	top.set_color(0, Theme_.veil(0.5))
	top.set_color(1, Theme_.veil(0.0))
	var tt := GradientTexture2D.new()
	tt.gradient = top
	tt.fill_to = Vector2(0, 1)
	var band := TextureRect.new()
	band.texture = tt
	band.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	band.stretch_mode = TextureRect.STRETCH_SCALE
	band.mouse_filter = Control.MOUSE_FILTER_IGNORE
	band.set_anchors_preset(Control.PRESET_TOP_WIDE)
	band.offset_bottom = 120
	root.add_child(band)
	var head := VBoxContainer.new()
	head.set_anchors_preset(Control.PRESET_CENTER_TOP)
	head.offset_left = -300
	head.offset_right = 300
	head.offset_top = 14
	head.add_theme_constant_override("separation", 2)
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(head)
	var t := Label.new()
	t.text = "CINZAS DO MERIDIANO"
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	Theme_.as_title(t, 42)
	Theme_.on_world(t, Color("#fff1cf"), 12)
	head.add_child(t)
	var sub := Label.new()
	sub.text = subtitle
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	Theme_.on_world(sub, Color("#ffeccb"), 6)
	head.add_child(sub)
	head.add_child(_ornament(260.0))

## Enfeite dos títulos: os losangos de ouro pintados.
func _ornament(width: float) -> Control:
	var c := TextureRect.new()
	c.texture = Theme_.image("enfeite_linha")
	c.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	c.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	c.custom_minimum_size = Vector2(width, 26)
	c.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c

## Coluna com moldura dupla (bronze por fora, fio dourado por dentro), presa à esquerda ou à direita da tela.
func _frame_box(preset: int, width: float, top := 108.0, bottom := 24.0) -> VBoxContainer:
	var outer := PanelContainer.new()
	outer.add_theme_stylebox_override("panel", Theme_.frame_style())
	outer.set_anchors_preset(preset)
	if preset == Control.PRESET_RIGHT_WIDE:
		outer.offset_left = -width - 24
		outer.offset_right = -24
	else:
		outer.offset_left = 24
		outer.offset_right = 24 + width
	outer.offset_top = top
	outer.offset_bottom = -bottom
	screen.add_child(outer)
	var inner := PanelContainer.new()
	inner.add_theme_stylebox_override("panel", Theme_.frame_inner_style())
	outer.add_child(inner)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	inner.add_child(box)
	return box

## Cabeçalho de coluna: título dourado, linha menor e o enfeite.
func _frame_header(box: VBoxContainer, title: String, line := "") -> void:
	var t := Label.new()
	t.text = title
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	Theme_.as_title(t, 27)
	box.add_child(t)
	if line != "":
		var l := Label.new()
		l.text = line
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.add_theme_font_size_override("font_size", 13)
		l.add_theme_color_override("font_color", Theme_.MUTED)
		box.add_child(l)
	box.add_child(_ornament(240.0))

## Faixa de baixo, no centro (entre as colunas, embaixo da prévia).
func _bottom_bar(width: float) -> VBoxContainer:
	var holder := PanelContainer.new()
	holder.add_theme_stylebox_override("panel", Theme_.frame_style())
	holder.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	holder.grow_vertical = Control.GROW_DIRECTION_BEGIN
	holder.offset_left = -width / 2.0
	holder.offset_right = width / 2.0
	holder.offset_bottom = -24
	screen.add_child(holder)
	var inner := PanelContainer.new()
	inner.add_theme_stylebox_override("panel", Theme_.frame_inner_style())
	holder.add_child(inner)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	inner.add_child(box)
	return box

## Cartão de escolha: um botão de papel (dourado no escolhido) com o emblema pintado da classe à esquerda.
func _card(box: Container, text: String, accent: Color, selected: bool, cb: Callable, emblem: Texture2D = null) -> Button:
	var b := Button.new()
	b.text = text
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.custom_minimum_size = Vector2(0, 48)
	b.add_theme_stylebox_override("normal", Theme_.card_style(accent, selected, false))
	b.add_theme_stylebox_override("hover", Theme_.card_style(accent, selected, true))
	b.add_theme_stylebox_override("pressed", Theme_.card_style(accent, true, true))
	b.add_theme_stylebox_override("focus", Theme_.focus_style())
	b.add_theme_color_override("font_color", Color("#4a2a08") if selected else Theme_.TEXT)
	b.add_theme_font_size_override("font_size", 15)
	b.pressed.connect(cb)
	if emblem:
		for st in ["normal", "hover", "pressed", "focus"]:
			var sb := b.get_theme_stylebox(st)
			sb.content_margin_left = 54
		var ic := TextureRect.new()
		ic.texture = emblem
		ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ic.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		ic.set_anchors_preset(Control.PRESET_LEFT_WIDE)
		ic.offset_left = 7
		ic.offset_right = 45
		ic.offset_top = 2
		ic.offset_bottom = -4
		ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(ic)
	box.add_child(b)
	return b

## Botão grande dourado (Jogar, Criar personagem).
func _big_button(box: Container, text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, 46)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.add_theme_stylebox_override("normal", Theme_.big_button_style(false))
	b.add_theme_stylebox_override("hover", Theme_.big_button_style(true))
	b.add_theme_stylebox_override("pressed", Theme_.big_button_style(true))
	b.add_theme_stylebox_override("focus", Theme_.focus_style())
	b.add_theme_font_override("font", Theme_.title_font())
	b.add_theme_font_size_override("font_size", 25)
	b.add_theme_color_override("font_color", Color("#4a2a08"))
	b.pressed.connect(cb)
	box.add_child(b)
	return b

func _origin_color(class_id: String) -> Color:
	return Theme_.NACRE if defs.get("classes", {}).get(class_id, {}).get("origin", "") == "nacre" else Theme_.AMBER
## A arma do kit inicial da classe (o id do item: a prévia a desenha pela skin, D192).
## As peças do kit inicial da classe (mão secundária e armaduras), para a prévia (D192).
func _kit_gear(class_id: String) -> Dictionary:
	return MenuScene.Art.kit_of(class_id, defs.get("classes", {}), defs.get("items", {}))["gear"]

func _kit_weapon(class_id: String) -> String:
	var kit: Dictionary = defs.get("classes", {}).get(class_id, {}).get("startingKit", {})
	for id in kit.get("equip", []):
		var d: Dictionary = defs["items"].get(id, {})
		if d.get("slot", "") == "weapon":
			return str(id)
	return ""

# ---------------- CRIAÇÃO ----------------
var _create_class := ""

func show_create() -> void:
	state = "create"
	menu_scene.set_view("create")
	if _create_class == "" and not classes_cache.is_empty():
		_create_class = classes_cache[0]["id"]
	_build_create()

func _build_create(name_text := "") -> void:
	_char_screen("Novo voluntário das caravanas")
	# ---- coluna da esquerda: as classes, por origem
	var left := _frame_box(Control.PRESET_LEFT_WIDE, 300.0)
	_frame_header(left, "Escolha a classe")
	for origin in ["amber", "nacre"]:
		var ol := Label.new()
		var od: Dictionary = defs.get("origins", {}).get(origin, {})
		ol.text = "%s — %s" % [od.get("name", origin), od.get("city", "")]
		ol.add_theme_font_size_override("font_size", 13)
		ol.add_theme_color_override("font_color", Theme_.AMBER if origin == "amber" else Theme_.NACRE)
		left.add_child(ol)
		for c in classes_cache:
			if c["origin"] != origin:
				continue
			var cid: String = c["id"]
			var dif: String = str(defs.get("classes", {}).get(cid, {}).get("dificuldade", ""))
			var b := _card(left, str(c["name"]), Theme_.AMBER if origin == "amber" else Theme_.NACRE, cid == _create_class, func():
				_create_class = cid
				_build_create(_name_edit_text()), Glyphs.class_texture(cid))
			b.custom_minimum_size = Vector2(0, 40)
			if dif != "":
				var tag := Label.new()
				tag.text = dif
				tag.add_theme_font_size_override("font_size", 12)
				tag.add_theme_color_override("font_color", _dif_color(dif))
				tag.set_anchors_preset(Control.PRESET_RIGHT_WIDE)
				tag.offset_left = -70
				tag.offset_right = -10
				tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
				tag.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
				tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
				b.add_child(tag)
	var cls: Dictionary = defs.get("classes", {}).get(_create_class, {})
	menu_scene.show_character(_create_class, _kit_weapon(_create_class), _kit_gear(_create_class))
	# ---- coluna da direita: a ficha da classe
	var right := _frame_box(Control.PRESET_RIGHT_WIDE, 340.0)
	var od2: Dictionary = defs.get("origins", {}).get(cls.get("origin", ""), {})
	_frame_header(right, str(cls.get("name", _create_class)), "%s — %s" % [od2.get("name", ""), od2.get("city", "")])
	var role := _col_note(right, str(cls.get("role", "")))
	role.add_theme_color_override("font_color", _origin_color(_create_class))
	role.add_theme_font_size_override("font_size", 14)
	var info := _col_note(right, str(cls.get("resumo", "")))
	info.add_theme_color_override("font_color", Theme_.TEXT)
	info.add_theme_font_size_override("font_size", 14)
	var fams := []
	for f in cls.get("weaponFamilies", []):
		fams.append(defs.get("families", {}).get(f, f))
	var armor: String = {"heavy": "pesada", "light": "leve", "robe": "manto"}.get(cls.get("armorWeight", ""), str(cls.get("armorWeight", "")))
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 3)
	right.add_child(grid)
	for pair in [["Dificuldade", str(cls.get("dificuldade", "—"))], ["Armas", ", ".join(fams)], ["Armadura", armor]]:
		var k := Label.new()
		k.text = pair[0]
		k.add_theme_font_size_override("font_size", 13)
		k.add_theme_color_override("font_color", Theme_.MUTED)
		grid.add_child(k)
		var v := Label.new()
		v.text = pair[1]
		v.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		v.custom_minimum_size = Vector2(220, 0)
		v.add_theme_font_size_override("font_size", 13)
		v.add_theme_color_override("font_color", _dif_color(pair[1]) if pair[0] == "Dificuldade" else Theme_.TEXT)
		grid.add_child(v)
	# atributos iniciais em barras
	var at := Label.new()
	at.text = "Atributos iniciais"
	Theme_.as_title(at, 19)
	right.add_child(at)
	var attrs: Dictionary = defs.get("attributes", {})
	var start: Dictionary = cls.get("start", {})
	var ag := GridContainer.new()
	ag.columns = 3
	ag.add_theme_constant_override("h_separation", 8)
	ag.add_theme_constant_override("v_separation", 3)
	right.add_child(ag)
	for a in ["str", "spi", "tal", "agi", "vit"]:
		var n := Label.new()
		n.text = str(attrs.get(a, {}).get("name", a))
		n.custom_minimum_size = Vector2(80, 0)
		n.add_theme_font_size_override("font_size", 12)
		n.add_theme_color_override("font_color", Theme_.TEXT)
		ag.add_child(n)
		var pb := ProgressBar.new()
		pb.max_value = 20
		pb.value = float(start.get(a, 0))
		pb.show_percentage = false
		pb.custom_minimum_size = Vector2(180, 10)
		pb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		pb.add_theme_stylebox_override("background", Theme_.bar_bg())
		pb.add_theme_stylebox_override("fill", Theme_.bar_style(Theme_.XP))
		ag.add_child(pb)
		var nv := Label.new()
		nv.text = str(int(start.get(a, 0)))
		nv.add_theme_font_size_override("font_size", 12)
		nv.add_theme_color_override("font_color", Theme_.MUTED)
		ag.add_child(nv)
	# ---- faixa de baixo: nome e botões
	var bottom := _bottom_bar(460.0)
	var e_name := _field(bottom, "Nome do personagem", name_text if name_text != "" else args.get("name", ""))
	e_name.name = "NameEdit"
	e_name.placeholder_text = "Digite um nome"
	e_name.alignment = HORIZONTAL_ALIGNMENT_CENTER
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	bottom.add_child(row)
	_big_button(row, "Criar personagem", func():
		Net.request("create_char", {"name": e_name.text.strip_edges(), "classId": _create_class}, func(r):
			if not r["ok"]:
				set_status(r["reason"], true)
				return
			Net.request("list_chars", {}, func(r2):
				chars_cache = r2["chars"]
				show_chars(int(r["char"]["id"])))))
	var back := _back_button(row, "Voltar", func(): show_chars(_selected_char))
	back.custom_minimum_size = Vector2(120, 46)
	_status(bottom)
	status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status_label.visible = false

func _dif_color(dif: String) -> Color:
	match dif:
		"Fácil": return Theme_.GREEN
		"Média": return Color("#8a5510")
		"Difícil": return Theme_.RED
	return Theme_.TEXT
func _name_edit_text() -> String:
	if screen == null:
		return ""
	var e = screen.find_child("NameEdit", true, false)
	return e.text if e else ""

# ---------------- CARREGANDO ----------------
# Com foto do lugar (assets/ui/telas/<mapa>.jpg, do próprio cenário, tools/interface/fotos_dos_mapas.sh), a tela mostra a
# paisagem inteira e o nome numa faixa de pergaminho embaixo; sem foto, a página de pergaminho de sempre.
func show_loading(map_name: String, map_id := "") -> void:
	hide_loading()
	loading = ColorRect.new()
	loading.add_to_group("tela_carregando")   # o passeio de capturas espera ela sumir
	loading.color = Theme_.BG
	loading.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui.add_child(loading)
	var path := "res://assets/ui/telas/%s.jpg" % map_id
	var photo: Texture2D = load(path) if map_id != "" and ResourceLoader.exists(path) else null
	var page: Control = PanelContainer.new() if photo != null else Panel.new()
	page.add_theme_stylebox_override("panel", Theme_.panel_style())
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6 if photo != null else 14)
	if photo != null:
		var pic := TextureRect.new()
		pic.texture = photo
		pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		pic.set_anchors_preset(Control.PRESET_FULL_RECT)
		pic.pivot_offset_ratio = Vector2(0.5, 0.5)
		pic.scale = Vector2.ONE * 1.05
		loading.add_child(pic)
		create_tween().tween_property(pic, "scale", Vector2.ONE, 6.0)   # a paisagem respira enquanto carrega
		page.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE, 28)
		page.grow_horizontal = Control.GROW_DIRECTION_BOTH
		page.grow_vertical = Control.GROW_DIRECTION_BEGIN
		page.custom_minimum_size.x = 640
		loading.add_child(page)
		page.add_child(v)
	else:
		page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 26)
		loading.add_child(page)
		var c := CenterContainer.new()
		c.set_anchors_preset(Control.PRESET_FULL_RECT)
		loading.add_child(c)
		c.add_child(v)
	var t := Label.new()
	t.text = map_name
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	Theme_.as_title(t, 40 if photo != null else 58)
	v.add_child(t)
	v.add_child(_ornament(420.0))
	var tip := Label.new()
	tip.text = TIPS[randi() % TIPS.size()]
	tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tip.add_theme_color_override("font_color", Theme_.MUTED)
	v.add_child(tip)
	var bar := ProgressBar.new()
	bar.custom_minimum_size = Vector2(420, 8)
	bar.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	bar.show_percentage = false
	bar.add_theme_stylebox_override("fill", Theme_.bar_style(Theme_.XP))
	bar.add_theme_stylebox_override("background", Theme_.bar_bg())
	v.add_child(bar)
	var tw := create_tween()
	tw.tween_property(bar, "value", 100.0, 0.6)

func hide_loading(delay := 0.0) -> void:
	if loading == null:
		return
	var l := loading
	loading = null
	if delay <= 0.0:
		l.queue_free()
	else:
		var tw := create_tween()
		tw.tween_interval(delay)
		tw.tween_property(l, "modulate:a", 0.0, 0.3)
		tw.tween_callback(l.queue_free)

# ---------------- MUNDO ----------------
func enter_world(cid: int) -> void:
	# conexão já fechada (servidor reiniciado, outra conexão na conta, queda): o pedido não sairia e a tela
	# Carregando ficaria sobre tudo, sem resposta (D180)
	if not Net.is_open():
		set_status("Sem conexão com o servidor. Use Voltar e entre de novo.", true)
		return
	char_id = cid
	var row: Dictionary = {}
	for c in chars_cache:
		if int(c["id"]) == cid:
			row = c
	show_loading(defs.get("maps", {}).get(row.get("mapId", "estrada_velha"), {}).get("name", "Cinzas do Meridiano"), str(row.get("mapId", "estrada_velha")))
	Net.request("enter", {"charId": cid}, func(r):
		if not r["ok"]:
			hide_loading()
			if state == "world" and hud:
				# reconexão recusada (ex.: área de outra zona fora do ar): o motivo fica no aviso de conexão
				hud.show_disconnect(str(r["reason"]))
			else:
				set_status(r["reason"], true)
			return
		if r.get("transfer") is Dictionary:
			# várias zonas: o mapa salvo é de outra zona; a conexão segue para lá
			_follow_transfer(r["transfer"])
			return
		_enter_ok(r))

## Chegada ao mundo (resposta do "enter" ou do "login_transfer"): mundo novo, ficha, snapshot, saques e
## diário. A interface (chat, painéis) e as opções continuam as mesmas.
func _enter_ok(r: Dictionary) -> void:
	reconnecting = false
	_kicked_reason = ""
	state = "world"
	_clear_screen()
	if menu_scene:
		menu_scene.queue_free()
		menu_scene = null
	map_id = r["char"].get("mapId", "estrada_velha")
	_rebuild_world()
	Sfx.set_zone(map_id)
	if hud == null:
		hud = HudScript.new()
		hud.main = self
		add_child(hud)
	hud.visible = true
	hud.social.reset()  # troca, duelo e convites da conexão anterior já acabaram no servidor
	set_char(r["char"])
	snap_cache = {}
	world.apply_snapshot(r["snapshot"])
	for l in r["loot"]:
		world.add_loot(l)
	journal = r.get("journal", {})
	hud.refresh_quests()
	hud.hide_disconnect()
	if r.get("restoredFromDeath", false):
		hud.system("Você voltou ao posto de guarda depois de cair.")
	hud.system("Local: %s." % map_def().get("name", "?"))
	in_world = true
	# aquecimento dos ícones (D192, etapa 3): os itens do personagem entram na fila ainda com a tela Carregando
	var ids := []
	for it in r["char"].get("items", []):
		ids.append(str(it.get("defId", "")))
	Icons.warm(ids)
	hide_loading(0.5)
	_maybe_play_intro(r["char"])

# ---------------- abertura (uma vez por personagem novo) ----------------
const IntroScript = preload("res://scripts/intro.gd")
var intro: Node3D = null

## Personagem que nunca jogou (nível 1, 0 XP, na Estrada Velha) e que ainda não viu a abertura neste
## computador: ~40 s na ponte antes do Posto da Ponte (docs/02-campanha.md). O personagem já está no
## mundo, dentro da área segura do posto; a interface e os cliques no mundo esperam a cena acabar.
func _maybe_play_intro(c: Dictionary) -> void:
	# --abertura=pasta: força a abertura (mesmo no autoteste) e grava capturas nela, para conferência
	var forced := args.has("abertura")
	if intro or args.has("sem-abertura") or (not forced and (args.has("autotest") or args.has("navshots") or args.has("sceneshots") or args.has("uishots"))):
		return
	if int(c.get("level", 1)) != 1 or int(c.get("xp", 0)) != 0 or str(c.get("mapId", map_id)) != "estrada_velha":
		return
	var cfg := ConfigFile.new()
	cfg.load(SETTINGS_PATH)
	var key := str(c.get("id", ""))
	if key == "" or (bool(cfg.get_value("abertura", key, false)) and not forced):
		return
	cfg.set_value("abertura", key, true)
	cfg.save(SETTINGS_PATH)
	var weapon := ""
	for it in c.get("items", []):
		if it.get("loc", "") == "equip" and it.get("slot", "") == "weapon" and defs["items"].has(it.get("defId", "")):
			weapon = str(it["defId"])   # o item (skin da faixa; D192)
	intro = IntroScript.new()
	intro.setup(str(c.get("classId", "")), weapon)
	if forced and not (str(args["abertura"]) in ["", "true"]):
		intro.shots_dir = str(args["abertura"])
	add_child(intro)
	if hud:
		hud.visible = false
		hud.process_mode = Node.PROCESS_MODE_DISABLED
	if world:
		# o mapa fica atrás, escondido e parado (terreno, luz e personagens), até a cena acabar
		world.process_mode = Node.PROCESS_MODE_DISABLED
		world.visible = false
	intro.finished.connect(_end_intro)

func _end_intro() -> void:
	if intro:
		intro.queue_free()
		intro = null
	if world:
		world.process_mode = Node.PROCESS_MODE_INHERIT
		world.visible = true
		if world.camera:
			world.camera.current = true
		world.publish_light()  # a abertura publicou a luz dela
	if hud:
		hud.process_mode = Node.PROCESS_MODE_INHERIT
		hud.visible = in_world

## Várias zonas: o personagem vai para um mapa de outra zona (resposta do "enter" ou mensagem "transfer"
## ao cruzar um portal). Tela Carregando, conexão nova no endereço recebido e "login_transfer"; a chegada
## segue pelo mesmo caminho do "enter".
func _follow_transfer(tr: Dictionary) -> void:
	_transfer = tr.duplicate()
	in_world = false
	_kicked_reason = ""
	var dest: String = defs.get("maps", {}).get(str(tr.get("mapId", "")), {}).get("name", "Cinzas do Meridiano")
	show_loading(dest, str(tr.get("mapId", "")))
	Sfx.ui("portal")
	server_hello = {}
	_hello_waiters.clear()
	Net.close()
	Net.connect_to(str(tr.get("url", "")))
	var token := str(tr.get("token", ""))
	get_tree().create_timer(20.0).timeout.connect(func():
		if not _transfer.is_empty() and str(_transfer.get("token", "")) == token:
			_transfer_failed("a outra área não respondeu."))

func _send_transfer() -> void:
	var token := str(_transfer.get("token", ""))
	_when_hello(func():
		if str(_transfer.get("token", "")) != token:
			return
		Net.request("login_transfer", {"token": token, "delta": true}, func(r):
			if str(_transfer.get("token", "")) != token:
				return
			_transfer = {}
			if not r["ok"]:
				_transfer_failed(str(r.get("reason", "transferência recusada.")))
				return
			_enter_ok(r)))

## A transferência falhou: volta para a lista de personagens (login refeito pelo servidor de entrada)
## mostrando o motivo.
func _transfer_failed(reason: String) -> void:
	_transfer = {}
	var msg := "Não foi possível entrar na outra área: %s" % reason
	if autotest != null and autotest.has_method("transfer_failed"):
		autotest.transfer_failed(msg)
		return
	_after_login_note = msg
	leave_world(false)

## Snapshot por diferença → estado completo: "full" recomeça o conjunto, cada entrada traz os grupos
## de campos que mudaram, "gone" lista quem saiu do raio de interesse. "_u" marca quem foi
## atualizado neste snapshot (os demais não recebem amostra nova de movimento).
func _merge_snap(m: Dictionary) -> Dictionary:
	if int(m.get("full", 0)) == 1:
		snap_cache = {}
	var now := float(m.get("now", 0))
	var updated := {}
	for d in m.get("ents", []):
		var eid: String = d["id"]
		var e: Dictionary = snap_cache.get(eid, {})
		for k in d.keys():
			e[k] = d[k]
		if d.has("x"):
			# base da previsão por velocidade (o servidor faz a mesma conta para decidir quando corrigir)
			e["_px"] = float(d["x"])
			e["_pz"] = float(d["z"])
			e["_pt"] = now
		snap_cache[eid] = e
		updated[eid] = true
	for eid in m.get("gone", []):
		snap_cache.erase(eid)
	var ents := []
	for eid in snap_cache.keys():
		var e: Dictionary = snap_cache[eid]
		var moving: bool = float(e.get("vx", 0.0)) != 0.0 or float(e.get("vz", 0.0)) != 0.0
		if not updated.has(eid) and moving and e.has("_pt"):
			var dts: float = (now - float(e["_pt"])) / 1000.0
			e["x"] = float(e["_px"]) + float(e["vx"]) * dts
			e["z"] = float(e["_pz"]) + float(e["vz"]) * dts
		e["_u"] = updated.has(eid) or moving
		ents.append(e)
	return {"t": "snap", "now": m.get("now", 0), "map": m.get("map", ""), "ents": ents}

func map_def() -> Dictionary:
	return defs.get("maps", {}).get(map_id, defs.get("map", {}))

func _rebuild_world() -> void:
	if world != null:
		world.queue_free()
	world = WorldScript.new()
	world.main = self
	add_child(world)

## Solta o mapa antigo e o que ele deixou guardado (malhas, materiais e texturas do cenário) ANTES de montar o novo, e
## espera a placa terminar os quadros que ainda o usavam. Montar um com o outro ainda vivo somava os dois na memória de
## vídeo, e ela só crescia a cada mapa visitado (D226). false = saiu do mundo ou trocou de conexão no meio.
func _release_world() -> bool:
	Net.hold = true
	in_world = false
	if world != null:
		world.queue_free()
		world = null
	var soltou := false
	for i in RELEASE_FRAMES:
		await get_tree().process_frame
		if state != "world" or world != null:
			Net.hold = false
			return false
		if not soltou:
			soltou = true   # o mundo antigo já saiu no fim do quadro anterior
			Mundo.soltar()
			MapDraw.soltar(map_id)
	Net.hold = false
	in_world = true
	return true

const RELEASE_FRAMES := 4
const Mundo := preload("res://scripts/mundo_models.gd")
const MapDraw := preload("res://scripts/map_draw.gd")

## Troca de zona (portal, prova de classe): tela Carregando + mundo novo.
func _on_zone(m: Dictionary) -> void:
	map_id = m["mapId"]
	snap_cache = {}
	# troca de mapa: avisos de outro mapa não ficam presos (morte na prova de classe volta ao mestre de
	# pé, sem evento 'respawn'; o painel do Custódio fica para trás ao sair da Eclusa; o cronômetro da
	# defesa do Joca fica para trás ao sair do Brejo)
	if hud:
		hud.clear_boss()
		hud.clear_debuffs()  # os efeitos negativos ficam na zona de onde se saiu (o servidor também os tira)
		hud.clear_defense()
		if m.get("instance", null) == null:
			hud.hide_trial()  # saiu da arena (vitória, derrota ou queda): o painel da prova não fica
		if not m["char"].get("dead", false):
			hud.hide_death()
	show_loading(map_def().get("title", map_def().get("name", map_id)), str(map_def().get("id", map_id)))
	Sfx.ui("portal")
	if not await _release_world():
		return
	_rebuild_world()
	Sfx.set_zone(map_id)
	set_char(m["char"])
	world.apply_snapshot(m["snapshot"])
	for l in m.get("loot", []):
		world.add_loot(l)
	hud.system("Local: %s." % map_def().get("title", map_def().get("name", map_id)))
	hide_loading(0.4)

## Sai do mundo e volta para Personagens (login refeito) ou para o Título. keep_conn: a conexão atual fica
## aberta (a da reconexão recusada pelo serviço de contas, que ainda não fez login).
func leave_world(to_title: bool, keep_conn := false) -> void:
	in_world = false
	state = "leaving"
	_kicked_reason = ""
	reconnecting = false
	_transfer = {}  # várias zonas: sair no meio de uma transferência desiste dela (a conexão nova é a de entrada)
	close_pause_menu()
	if intro:
		intro.queue_free()
		intro = null
	if world:
		world.queue_free()
		world = null
	if hud:
		hud.queue_free()
		hud = null
	party = null
	journal = {}
	if not keep_conn:
		Net.close()
	Sfx.set_zone("")
	Sfx.set_mood("title")
	_ensure_menu_scene()
	if to_title:
		show_title()
	else:
		_pending_register = false
		_show_returning()
		show_loading("Personagens")
		state = "login"
		Net.connect_to(server_url)
		get_tree().create_timer(0.3).timeout.connect(func(): hide_loading(0.2))

## Volta do mundo para Personagens: o login é refeito numa conexão nova. Um painel com a linha de status e o
## Voltar fica na tela enquanto isso, para a recusa (senha trocada em outro aparelho, servidor reiniciando,
## serviço de contas fora do ar) ou a queda da conexão aparecerem, com a saída para a tela Entrar (D180).
func _show_returning() -> void:
	state = "login"
	menu_scene.set_view("login")
	var box := _menu_panel("Voltando aos personagens")
	_back_button(box, "Voltar", func():
		Net.close()
		show_login())
	_status(box)
	set_status("Entrando de novo...")

func set_char(c: Dictionary) -> void:
	ch = c
	if hud:
		hud.refresh_char()
		if c.get("dead", false):
			hud.show_death()

# ---------------- menu de pausa e opções ----------------
func menu_open() -> bool:
	return pause_menu != null or options_panel != null

## Digitando num campo de texto (chat, nome do clã, ouro da troca...): as teclas são do texto, não do jogo (D189).
func typing() -> bool:
	var f := get_viewport().gui_get_focus_owner()
	return f is LineEdit or f is TextEdit or f is SpinBox

func toggle_pause_menu() -> void:
	if pause_menu:
		close_pause_menu()
		return
	Sfx.ui("ui_open")
	pause_menu = ColorRect.new()
	pause_menu.color = Theme_.veil(0.5)
	pause_menu.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui.add_child(pause_menu)
	var c := CenterContainer.new()
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	pause_menu.add_child(c)
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", Theme_.panel_style())
	c.add_child(p)
	var v := VBoxContainer.new()
	v.custom_minimum_size = Vector2(300, 0)
	v.add_theme_constant_override("separation", 8)
	p.add_child(v)
	var t := Label.new()
	t.text = "Menu"
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	Theme_.as_title(t, 30)
	v.add_child(t)
	_button(v, "Continuar", close_pause_menu, true).grab_focus.call_deferred()  # foco inicial (D190)
	_pause_options_button = _button(v, "Opções", show_options)
	_button(v, "Reportar um problema", func():
		close_pause_menu()
		if hud:
			hud.chat_input.text = "/bug "
			hud.chat_input.grab_focus()
			hud.chat_input.caret_column = 5
			hud.system("Descreva o problema depois de /bug e aperte Enter (vai junto o lugar e a hora)."))
	_button(v, "Trocar de personagem", func(): leave_world(false))
	_button(v, "Sair para o título", func(): leave_world(true))
	_button(v, "Sair do jogo", func(): get_tree().quit())
	var note := Label.new()
	note.text = "O jogo é online: o mundo continua enquanto este menu está aberto."
	note.autowrap_mode = TextServer.AUTOWRAP_WORD
	note.add_theme_font_size_override("font_size", 11)
	note.add_theme_color_override("font_color", Theme_.MUTED)
	v.add_child(note)

var _pause_options_button: Button = null  # o foco volta a ele quando as Opções abertas pela pausa fecham (D190)

func close_pause_menu() -> void:
	if pause_menu:
		pause_menu.queue_free()
		pause_menu = null
		Sfx.ui("ui_close")

func show_options() -> void:
	if options_panel:
		return
	options_panel = ColorRect.new()
	options_panel.color = Theme_.veil(0.4)
	options_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui.add_child(options_panel)
	var c := CenterContainer.new()
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	options_panel.add_child(c)
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", Theme_.panel_style())
	c.add_child(p)
	# título e "Salvar e fechar" fixos; o meio rola quando não cabe (D190: com a interface ampliada o botão
	# saía da tela e não dava mais para salvar nem desfazer a escala)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 8)
	p.add_child(col)
	var t := Label.new()
	t.text = "Opções"
	Theme_.as_title(t, 30)
	col.add_child(t)
	var sc_box := ScrollContainer.new()
	sc_box.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(sc_box)
	var v := VBoxContainer.new()
	v.custom_minimum_size = Vector2(380, 0)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 8)
	sc_box.add_child(v)
	var sens_l := Label.new()
	sens_l.text = "Sensibilidade da câmera"
	v.add_child(sens_l)
	var sens := HSlider.new()
	sens.min_value = 0.3
	sens.max_value = 2.0
	sens.step = 0.1
	sens.value = float(settings["camera_sensitivity"])
	sens.value_changed.connect(func(x): settings["camera_sensitivity"] = x)
	v.add_child(sens)
	sens.grab_focus.call_deferred()  # foco inicial (D190)
	var sc_l := Label.new()
	sc_l.text = "Escala da interface"
	v.add_child(sc_l)
	# multiplicador sobre a escala da janela (stretch canvas_items, D190); vale na hora, para o jogador ver o
	# efeito, e volta ao valor salvo se as Opções fecharem sem salvar
	_opts_scale_before = float(settings["ui_scale"])
	sc_l.text = "Escala da interface: %d%%" % roundi(_opts_scale_before * 100.0)
	var sc := HSlider.new()
	sc.min_value = UI_SCALE_MIN
	sc.max_value = UI_SCALE_MAX
	sc.step = 0.05
	sc.value = clampf(float(settings["ui_scale"]), UI_SCALE_MIN, UI_SCALE_MAX)
	sc.value_changed.connect(func(x):
		settings["ui_scale"] = x
		sc_l.text = "Escala da interface: %d%%" % roundi(x * 100.0)
		get_tree().root.content_scale_factor = x
		_fit_options.call_deferred())
	v.add_child(sc)
	var sh_l := Label.new()
	sh_l.text = "Tremor da tela: %d%%" % roundi(float(settings.get("screen_shake", 0.7)) * 100.0)
	v.add_child(sh_l)
	var sh := HSlider.new()
	sh.min_value = 0.0
	sh.max_value = 1.0
	sh.step = 0.05
	sh.value = float(settings.get("screen_shake", 0.7))
	sh.value_changed.connect(func(x):
		settings["screen_shake"] = x
		sh_l.text = "Tremor da tela: %d%%" % roundi(x * 100.0))
	v.add_child(sh)
	var flash := CheckBox.new()
	flash.text = "Reduzir clarões (dano vira uma tinta fixa)"
	flash.button_pressed = bool(settings.get("reduce_flash", false))
	flash.toggled.connect(func(on): settings["reduce_flash"] = on)
	v.add_child(flash)
	var follow := CheckBox.new()  # D201: com W, a câmera vai para trás do personagem
	follow.text = "Câmera segue o personagem (andando com W)"
	follow.button_pressed = bool(settings.get("camera_follow", true))
	follow.toggled.connect(func(on): settings["camera_follow"] = on)
	v.add_child(follow)
	var names := CheckBox.new()
	names.text = "Mostrar nomes e vida acima de todos"
	names.button_pressed = bool(settings["show_names"])
	names.toggled.connect(func(on): settings["show_names"] = on)
	v.add_child(names)
	_sound_sliders(v)
	_graphics_options(v)
	_button(col, "Salvar e fechar", func():
		_opts_scale_before = -1.0
		_save_settings()
		close_options(), true)
	options_panel.set_meta("scroll", sc_box)
	_fit_options()
	Sfx.ui("ui_open")

const UI_SCALE_MIN := 0.75
const UI_SCALE_MAX := 1.5
var _opts_scale_before := -1.0  # escala salva quando as Opções abriram (desfeita se fecharem sem salvar)

## Altura da parte que rola nas Opções: o conteúdo inteiro se couber, senão o que sobra da área visível
## (que encolhe com a escala da interface) depois do título, do botão e das margens.
func _fit_options() -> void:
	if options_panel == null or not options_panel.has_meta("scroll"):
		return
	var sc_box: ScrollContainer = options_panel.get_meta("scroll")
	var content := (sc_box.get_child(0) as Control).get_combined_minimum_size()
	var room := get_viewport().get_visible_rect().size.y - 150.0
	sc_box.custom_minimum_size = Vector2(content.x, clampf(content.y, 120.0, maxf(120.0, room)))

## Som: volume geral, da música e dos efeitos (valem na hora; salvos em user://settings.cfg).
func _sound_sliders(v: VBoxContainer) -> void:
	var t := Label.new()
	t.text = "Som"
	Theme_.as_title(t, 21)
	v.add_child(t)
	for row in [["master", "Geral"], ["music", "Música"], ["sfx", "Efeitos"]]:
		var kind: String = row[0]
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 8)
		v.add_child(h)
		var l := Label.new()
		l.text = row[1]
		l.custom_minimum_size = Vector2(70, 0)
		h.add_child(l)
		var s := HSlider.new()
		s.min_value = 0.0
		s.max_value = 1.0
		s.step = 0.05
		s.value = Sfx.get_volume(kind)
		s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(s)
		var pct := Label.new()
		pct.text = "%d%%" % roundi(s.value * 100.0)
		pct.custom_minimum_size = Vector2(44, 0)
		pct.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		pct.add_theme_color_override("font_color", Theme_.MUTED)
		h.add_child(pct)
		s.value_changed.connect(func(x: float):
			Sfx.set_volume(kind, x)
			pct.text = "%d%%" % roundi(x * 100.0))
		if kind != "music":
			# amostra do volume novo ao soltar o controle
			s.drag_ended.connect(func(_changed: bool): Sfx.ui("loot_coins"))

func close_options() -> void:
	if options_panel:
		options_panel.queue_free()
		options_panel = null
		if _opts_scale_before > 0.0 and not is_equal_approx(_opts_scale_before, float(settings["ui_scale"])):
			settings["ui_scale"] = _opts_scale_before  # fechou sem salvar: a prévia da escala se desfaz
			get_tree().root.content_scale_factor = _opts_scale_before
		_opts_scale_before = -1.0
		if pause_menu and is_instance_valid(_pause_options_button):
			_pause_options_button.grab_focus.call_deferred()
		Sfx.save_settings()
		Sfx.ui("ui_close")

func _unhandled_input(event: InputEvent) -> void:
	if intro:
		return  # a abertura trata o Esc (pular)
	if event is InputEventKey and event.pressed and not event.echo and (event as InputEventKey).keycode == KEY_ESCAPE:
		if options_panel:
			close_options()
		elif state == "world" and in_world:
			if hud:
				hud.clear_queued()
			if hud and hud.close_top_panel():
				pass
			elif world and world.selected != "":
				# Esc tira a seleção do alvo antes de abrir o menu: sem alvo, golpes em cone ou em linha (Ruptura,
				# Linha Partida...) saem para onde o cursor aponta. Se o personagem estava batendo nele, para também:
				# o servidor seguiria atacando (e indo atrás de) um alvo que a tela já não mostra
				var mine: Dictionary = world.me()
				if not mine.is_empty() and str(mine["data"].get("tgt", "")) == world.selected:
					Net.request("stop")
				world.selected = ""
				world.pending_cast = {}
				if hud:
					hud.refresh_target()
			else:
				toggle_pause_menu()
		elif loading == null and screen and screen.has_meta("esc_back"):
			# fora do mundo, o Esc faz o que o Voltar (ou o Cancelar) da tela faz: Personagens → Entrar
			# (desconecta), Criação, Baixar meus dados, Excluir personagem e Excluir conta → a tela de onde se veio,
			# as telas de conta → Entrar, Entrar e Créditos → Título (D183). Com a tela Carregando por cima, nada:
			# o botão embaixo dela também não dá para clicar
			var back = screen.get_meta("esc_back")
			if is_instance_valid(back) and (back as Button).is_visible_in_tree():
				(back as Button).pressed.emit()
		get_viewport().set_input_as_handled()

# ---------------- mensagens ----------------
func _on_message(m: Dictionary) -> void:
	var t: String = m.get("t", "")
	match t:
		"hello":
			server_hello = m
			if int(m.get("protocol", 0)) != PROTOCOL:
				# o aviso diz onde baixar a versão nova (D150: cinzas/pagina_download, gravada na exportação)
				var page := BuildInfo.download_page(server_url)
				var why := "Versão incompatível: este cliente (%s) fala o protocolo %d e o servidor, o %d." % [BuildInfo.version(), PROTOCOL, int(m.get("protocol", 0))]
				why += (" Baixe a versão nova em %s" % page) if page != "" else " Atualize o jogo."
				# como numa expulsão: o fechamento da conexão que vem logo depois não troca o aviso
				_kicked_reason = why
				reconnecting = false
				if state == "world" and hud:
					hud.show_disconnect(why)
					in_world = false
				else:
					set_status(why, true)
					_offer_download(page)
				Net.close()
				_hello_waiters.clear()
				if not _transfer.is_empty():
					_transfer_failed(why)
				return
			var waiting := _hello_waiters
			_hello_waiters = []
			for cb in waiting:
				(cb as Callable).call()
		"notice":
			# aviso do servidor (ex.: reinício programado); kind "staff": denúncia nova ou /bug, só para a equipe
			if hud and in_world and str(m.get("kind", "")) == "staff":
				hud.chat_line("%s[color=#8fd0ff]%s[/color]" % [HudScript.STAFF_MARK, hud.esc(m.get("text", ""))])
				hud._flash(str(m.get("text", "")), Color("#8fd0ff"))
			elif hud and in_world:
				hud.system(str(m.get("text", "")))
				hud._flash(str(m.get("text", "")), Color("#ffcf7a"))
			elif str(m.get("kind", "")) != "staff":
				set_status(str(m.get("text", "")))
		"defs":
			defs = m
			Skins.set_items(defs.get("items", {}))
		"res":
			if m.has("char") and in_world:
				set_char(m["char"])
			if m.has("journal") and in_world:
				journal = m["journal"]
				if hud:
					hud.refresh_quests()
			if not m.get("ok", true) and in_world and hud and m.get("req", "") != "pickup":
				hud.error(m.get("reason", "Recusado."))
			if m.get("req", "") == "cast" and in_world and hud:
				hud.on_cast_result(m)
		"snap":
			if world and in_world:
				world.apply_snapshot(_merge_snap(m) if m.has("d") else m)
		"channel_end":
			if hud:
				hud.end_channel(m)
		"cast_end":
			if hud:
				hud.on_cast_end(m)
			# fim da conjuração com tempo: o corpo solta a pose que segurava (na falha, na hora)
			if world and world.vfx:
				world.vfx.on_cast_end(m, ch.get("eid", ""))
		"cast_start":
			if world and world.vfx:
				world.vfx.on_cast_start(m)
		"cast_cancel":
			if world and world.vfx:
				world.vfx.on_cast_cancel(m)
		"escort":
			if hud:
				hud.on_escort(m)
		"say":
			# fala de quem você resgata no tutorial (Bento, Ligia, Caio)
			if hud:
				hud.say(m)
			if world:
				world.on_say(m)
		"hit":
			if world:
				world.on_hit(m)
		"heal":
			if world:
				world.on_heal(m)
		"death":
			if world:
				world.on_death(m["eid"])
		"loot":
			if world:
				world.on_loot_drop(m["loot"])
		"xp":
			if hud:
				hud.system("+%d XP" % int(m["gained"]))
		"char":
			set_char(m["char"])
		"level_up":
			if m["eid"] == ch.get("eid", ""):
				Sfx.ui("level_up")   # fanfarra de sinos
				if hud:
					hud.system("Nível %d! Você ganhou pontos de atributo e de habilidade (C)." % int(m["level"]))
			elif world:
				world.sound_at(m["eid"], "level_up", -8.0)
		"chat":
			if hud:
				var ch_name: String = m.get("channel", "zone")
				var from_t: String = hud.esc(m["from"])
				# marca da equipe: só o servidor manda staff (pelo papel da conta); nenhum nome ou texto a imita
				if m.get("staff", false):
					from_t = HudScript.STAFF_MARK + from_t
				var text_t: String = hud.esc(m["text"])
				if ch_name == "party":
					hud.chat_line("[color=#9fd3d1][lb]Grupo] [b]%s:[/b] %s[/color]" % [from_t, text_t])
				elif ch_name == "clan":
					hud.chat_line("[color=#e3a548][lb]%s] [b]%s:[/b] %s[/color]" % [hud.esc(m.get("tag", "Clã")), from_t, text_t])
				elif ch_name == "whisper":
					hud.chat_line("[color=#d7a8ff][lb]%s → %s] %s[/color]" % [from_t, hud.esc(m.get("to", "")), text_t])
				else:
					hud.chat_line("[b]%s:[/b] %s" % [from_t, text_t])
		"joined":
			if hud:
				hud.chat_line("[color=#9a927f]%s entrou.[/color]" % hud.esc(m["name"]))
			# quem chega ao mapa se forma em brasas quando aparecer (D186)
			if world:
				world.on_joined(m)
		"left":
			# quem sai do mapa (portal, saída do jogo) se desfaz em brasas onde estava (D186)
			if world:
				world.on_left(m)
		"drink":
			# alguém bebeu um tônico: leva o frasco à boca, da cor do tônico (D186)
			if world:
				world.on_drink(m)
		"zone":
			_on_zone(m)
		"transfer":
			# várias zonas: o portal (ou teleporte) leva a um mapa de outra zona
			_follow_transfer(m)
		"quest_update":
			Net.request("quests", {}, func(r):
				journal = r["journal"]
				if hud:
					hud.refresh_quests())
			for q in m["quests"]:
				if q.get("ready", false):
					Sfx.ui("quest_done", -6.0)   # objetivos completos: hora de entregar
				if hud:
					var done := 0
					for o in q["objectives"]:
						if o["done"]:
							done += 1
					hud.system("%s: %d/%d objetivos%s" % [q["title"], done, q["objectives"].size(), " — pronto para entregar" if q["ready"] else ""])
		"party":
			party = m["party"]
			if hud:
				hud.refresh_party()
		"party_invite":
			if hud:
				hud.show_invite(m["from"], int(m["fromId"]))
		"trade_invite", "trade", "trade_done", "trade_closed", "clan_invite", "clan_event", "duel_invite", "duel", "duel_start", "duel_end":
			if hud and hud.social:
				hud.social.on_message(m)
		"trial":
			# prova de classe (server/src/trial.js): objetivo e progresso no painel do alto da tela, marcas no chão
			match m["state"]:
				"started":
					Sfx.warn("line")
				"success":
					Sfx.ui("quest_done")
				"failed":
					Sfx.ui("refine_fail")
			if m.has("char"):
				set_char(m["char"])
			match m["state"]:
				"started":
					if world:
						world.trial_marks(m.get("marks", []))
					if hud:
						hud.show_trial(m)
				"status":
					if world and m.get("marks", null) is Array:
						world.update_trial_marks(m["marks"])
					if hud:
						hud.update_trial(m)
				_:
					if hud:
						hud.hide_trial()
						hud.system(str(m.get("message", "")))
		"system":
			if hud:
				hud.system(m["text"])
		"player_dead":
			if m["eid"] == ch.get("eid", ""):
				Sfx.ui("player_die")
				if hud:
					ch["dead"] = true
					# o aviso vem depois da queda do corpo (~1 s): ele fica no meio da tela, em cima do personagem
					hud.show_death(1.3)
			elif world:
				world.sound_at(m["eid"], "player_die", -8.0)
		"respawn":
			if hud and m["eid"] == ch.get("eid", ""):
				hud.hide_death()
				Sfx.ui("heal_chime" if m.get("revived", false) else "portal")
			# o corpo se levanta onde caiu ou se desfaz e se forma no posto, numa coluna de luz (D186)
			if world:
				world.on_respawn(m)
		"ground":
			if world:
				world.ground_effect(m)
		"cast":
			if world and world.vfx:
				world.vfx.on_cast(m)
		"buff":
			if world and world.vfx:
				world.vfx.on_buff(m)
		"shield":
			if world and world.vfx:
				world.vfx.on_shield(m)
		"warn":
			if world and world.vfx:
				world.vfx.on_warn(m)
		"warn_cancel":
			if world and world.vfx:
				world.vfx.on_warn_cancel(m)
		"mech":
			# mecânicas dos monstros: explosão, puxão, drenagem de mana, eco, investida, reforços, pressão
			if world and world.vfx:
				world.vfx.on_mech(m)
		"debuff":
			# efeito negativo (atordoado, desorientado, atolado, sanguessuga, selado): marca no personagem e,
			# se for o meu, na interface
			if world and world.vfx:
				world.vfx.on_debuff(m)
			if m.get("eid", "") == ch.get("eid", ""):
				if hud:
					hud.on_debuff(m)
				# atordoado: o servidor para o personagem; a previsão do movimento não segue andando
				if world and m.get("id", "") == "stun":
					world.halt_prediction()
		"speed":
			# a velocidade do meu personagem mudou (reforço, Desorientado, Atolado): a previsão acompanha
			if ch.has("stats"):
				ch["stats"]["moveSpeed"] = float(m.get("moveSpeed", 5.0))
			if world:
				world.set_move_speed(float(m.get("moveSpeed", 5.0)))
		"cleanse":
			if world and world.vfx:
				world.vfx.on_cleanse(m)
			if hud and m.get("eid", "") == ch.get("eid", ""):
				hud.on_cleanse(m)
		"boss":
			if world:
				world.on_boss(m)
			if hud:
				hud.show_boss(m)
		"kicked":
			# o motivo (ex.: suspensão) fica na tela; o fechamento da conexão que vem depois não o troca
			_kicked_reason = str(m.get("reason", "Desconectado."))
			if hud and state == "world":
				hud.show_disconnect(_kicked_reason)
				Sfx.ui("ui_error")
			else:
				set_status(_kicked_reason, true)  # já toca o som de erro
			in_world = false

## Versão incompatível: botão que abre no navegador a página para baixar a versão nova, logo abaixo da
## linha de status da tela atual.
func _offer_download(page: String) -> void:
	if page == "" or status_label == null or not is_instance_valid(status_label):
		return
	var box := status_label.get_parent()
	if box == null or box.has_node("DownloadLink"):
		return
	var lb := LinkButton.new()
	lb.name = "DownloadLink"
	lb.text = "Abrir a página para baixar a versão nova"
	lb.pressed.connect(func(): OS.shell_open(page))
	box.add_child(lb)

func _on_disconnected(reason: String) -> void:
	if not _transfer.is_empty():
		_transfer_failed("a conexão caiu (%s)" % reason)
		return
	# a tela Carregando (Jogar, troca de mapa, volta aos personagens) não fica presa sobre o motivo da queda (D180)
	hide_loading()
	if _kicked_reason != "":
		return
	if state == "world" and hud:
		hud.show_disconnect(reason)
		in_world = false
		Sfx.ui("ui_error")
	elif status_label:
		set_status("Sem conexão: %s" % reason, true)

func reconnect() -> void:
	reconnecting = true
	_kicked_reason = ""
	if hud:
		hud.set_disconnect_text("Reconectando...")
	Net.close()
	Net.connect_to(server_url)

# ---------------- ações de jogo (sempre pedidos ao servidor) ----------------
func my_item(defId: String, loc := "bag") -> Dictionary:
	for it in ch.get("items", []):
		if it["defId"] == defId and it["loc"] == loc:
			return it
	return {}

func equipped_in(slot: String) -> Dictionary:
	for it in ch.get("items", []):
		if it["loc"] == "equip" and it.get("slot", "") == slot:
			return it
	return {}

func class_skills() -> Array:
	return defs.get("classes", {}).get(ch.get("classId", ""), {}).get("skills", [])

## Texto que quebra linha dentro das colunas das telas de personagem (sem a largura mínima de _note).
func _col_note(box: Container, text: String) -> Label:
	var l := Label.new()
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_color_override("font_color", Theme_.MUTED)
	box.add_child(l)
	return l
