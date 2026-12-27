extends RefCounted
## Tema da interface: livro de histórias. Painéis de pergaminho creme com fio de ouro e cantos de filigrana, tinta
## marrom, botões de papel, ouro e verde-água. As imagens (assets/ui/paineis/) são peças pintadas por artistas, montadas
## por tools/interface/montar_paineis.py; as fontes são Lora (texto) e Almendra (títulos), licença OFL. Autores e
## licenças em assets/ui/LICENCA.txt.
##
## install() põe fontes, caixas e cores no tema padrão do Godot: vale para todo Control do jogo, inclusive os que
## nenhum script configura (dicas, menus, barras de rolagem). As cores abaixo são TINTA, para ler sobre o papel; o texto
## solto por cima do mundo usa LIGHT ou glow(cor), sempre com contorno SHADE.

const BG := Color("#efe0bf")
const PANEL := Color("#f8eed7")
const BORDER := Color("#c39a56")
const AMBER := Color("#8a5510")     # títulos e destaques (tinta de ouro velho)
const NACRE := Color("#1f716c")
const TEXT := Color("#46301f")
const MUTED := Color("#75593c")
const RED := Color("#ac2f22")
const GREEN := Color("#39701f")
const HP := Color("#d8483c")
const MP := Color("#4a8fdc")
const XP := Color("#efbf4a")
const GOLD := Color("#c8913a")
const LIGHT := Color("#fff6e0")     # texto claro sobre o mundo
const SHADE := Color("#4a2f3e")     # contorno do texto claro (violeta-escuro, nunca preto)

const DIR := "res://assets/ui/"
static var _boxes := {}
static var _imgs := {}
static var _title: Font = null
static var _ready_ := false

# ---------------- imagens ----------------
static func image(name: String) -> Texture2D:
	if not _imgs.has(name):
		var p := DIR + "paineis/%s.webp" % name
		_imgs[name] = load(p) as Texture2D if ResourceLoader.exists(p) else null
	return _imgs[name]

## Caixa de nove partes: margem da textura, quanto a sombra passa para fora e a folga do conteúdo.
static func _box(name: String, tex_m: Array, expand: Array, content: Array, tint := Color.WHITE) -> StyleBox:
	var key := "%s|%s|%s" % [name, content, tint]
	if _boxes.has(key):
		return (_boxes[key] as StyleBox).duplicate()
	var t := image(name)
	if t == null:
		var f := StyleBoxFlat.new()
		f.bg_color = PANEL
		f.border_color = BORDER
		f.set_border_width_all(2)
		f.set_corner_radius_all(10)
		return f
	var s := StyleBoxTexture.new()
	s.texture = t
	s.modulate_color = tint
	for i in 4:
		s.set_texture_margin(i, float(tex_m[i]))
		s.set_expand_margin(i, float(expand[i]))
		s.set_content_margin(i, float(content[i]))
	_boxes[key] = s
	return s.duplicate()

## Painel grande: pergaminho com cantos de filigrana. Pouco opaco (alpha < 0.9) = painel leve, que fica sobre o jogo.
static func panel_style(alpha := 0.94) -> StyleBox:
	if alpha < 0.9:
		return plate(clampf(alpha + 0.25, 0.0, 1.0))
	return _box("painel", [44, 42, 45, 47], [13, 11, 14, 16], [20, 18, 20, 18])

## Plaquinha de papel sem filigrana (retrato, alvo, rastreador, chat).
static func plate(alpha := 0.9, margin := 9) -> StyleBox:
	return _box("painel_leve", [32, 30, 33, 35], [13, 11, 14, 16], [margin + 3, margin, margin + 3, margin], Color(1, 1, 1, alpha))

## Etiqueta pequena de papel (número do orbe, nome do lugar no minimapa).
static func tag_style(alpha := 1.0) -> StyleBoxFlat:
	var s := _flat(Color("#fbf1d9", alpha), Color("#c08f42"), 1, 9, 0)
	s.content_margin_left = 8
	s.content_margin_right = 8
	s.shadow_color = Color("#4a345c", 0.35)
	s.shadow_size = 3
	s.shadow_offset = Vector2(0, 1)
	return s

## Cartão rebaixado no papel (linhas da ficha, objetivos).
static func inset_style(strong := true) -> StyleBoxFlat:
	return _flat(Color("#fffaf0", 0.75) if strong else Color("#e6d5b0", 0.45), Color("#cfa964") if strong else Color("#cdb68c"), 1, 9, 6)

## Véu violeta suave atrás das janelas (pausa, opções, queda): escurece o mundo sem apagar a cor.
static func veil(alpha := 0.45) -> Color:
	return Color(0.23, 0.17, 0.33, alpha)

static func bar_style(c: Color) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = c
	s.set_corner_radius_all(4)
	s.border_color = c.lightened(0.35)
	s.border_width_top = 2
	s.border_blend = true
	s.anti_aliasing = true
	return s

static func bar_bg() -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = Color("#cdb48a")
	s.border_color = Color("#a87a38")
	s.set_border_width_all(1)
	s.set_corner_radius_all(5)
	return s

static func button_style(primary: bool, hover: bool) -> StyleBox:
	var n := "botao_ouro" if primary else "botao"
	return _button_box(n + ("_foco" if hover else ""), [12, 6, 12, 7])

static func _button_box(n: String, content: Array) -> StyleBox:
	return _box(n, [18, 16, 19, 21], [6, 4, 7, 9], content)

## Foco do teclado (D190): só o contorno de ouro por cima do botão, sem fundo — diferente do realce do mouse.
static func focus_style() -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.draw_center = false
	s.border_color = Color("#2f9c8e")
	s.set_border_width_all(2)
	s.set_corner_radius_all(12)
	s.set_expand_margin_all(2)
	return s

## Moldura da célula de item (D192, etapa 3): papel rebaixado e borda na cor da raridade; o comum fica discreto, o único
## ganha brilho (a borda de dentro é um fio à parte, Icons.cell). state: normal, hover, pressed, disabled.
static func item_slot_style(col: Color, rarity: String, state := "normal") -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = Color("#ead9b4")
	match rarity:
		"uncommon", "rare", "unique":
			s.bg_color = Color("#f3e6c8").lerp(col, 0.22)
	if state == "hover":
		s.bg_color = s.bg_color.lightened(0.35)
	if state == "pressed":
		s.bg_color = s.bg_color.darkened(0.08)
	if state == "disabled":
		s.bg_color.a = 0.6
	s.border_color = Color("#c4a676") if rarity == "common" else col.darkened(0.12)
	if state == "hover":
		s.border_color = Color("#d79a34")
	s.set_border_width_all(2)
	s.set_corner_radius_all(8)
	s.set_content_margin_all(0)
	if rarity == "unique":
		s.shadow_color = Color(col, 0.6 if state != "hover" else 0.85)
		s.shadow_size = 5
	elif rarity == "rare" or rarity == "uncommon":
		s.shadow_color = Color(col, 0.3)
		s.shadow_size = 2
	return s

# ---------------- telas de personagem (seleção e criação) ----------------
const BRONZE := Color("#a8753a")

## Moldura externa: o pergaminho com filigrana (o miolo é frame_inner_style, sem desenho, só a folga).
static func frame_style() -> StyleBox:
	return _box("painel", [44, 42, 45, 47], [13, 11, 14, 16], [6, 6, 6, 6])

static func frame_inner_style() -> StyleBox:
	var s := StyleBoxEmpty.new()
	s.set_content_margin_all(14)
	return s

## Cartão de escolha (classe ou personagem): o escolhido fica no papel dourado.
static func card_style(_accent: Color, selected: bool, hover: bool) -> StyleBox:
	var n := "botao"
	if selected:
		n = "botao_ouro_foco"
	elif hover:
		n = "botao_foco"
	return _button_box(n, [18, 5, 10, 7])

## Botão grande dourado (Jogar, Criar personagem).
static func big_button_style(hover: bool) -> StyleBox:
	return _button_box("botao_ouro_foco" if hover else "botao_ouro", [14, 9, 14, 11])

# ---------------- cores ----------------
## A mesma cor como tinta: escurece até ler bem sobre o pergaminho (raridades, avisos, chat).
static func ink(c: Color) -> Color:
	var o := Color(c, 1.0)
	for i in 24:
		if o.get_luminance() <= 0.30 and _lum(o) <= 0.125:
			break
		o = Color.from_hsv(o.h, minf(1.0, o.s * 1.05 + (0.02 if o.s > 0.06 else 0.0)), o.v * 0.93)
	return o

static func _lum(c: Color) -> float:
	var l := c.srgb_to_linear()
	return 0.2126 * l.r + 0.7152 * l.g + 0.0722 * l.b

## A mesma cor clara, para texto solto por cima do mundo (com contorno SHADE).
static func glow(c: Color) -> Color:
	var o := c
	for i in 20:
		if _lum(o) >= 0.5:
			break
		o = o.lerp(Color(1.0, 0.97, 0.88), 0.14)
	return o

## Troca as cores [color=#rrggbb] de um BBCode por tinta.
static func ink_bb(t: String) -> String:
	var out := ""
	var i := 0
	while true:
		var a := t.find("[color=#", i)
		if a < 0:
			return out + t.substr(i)
		var b := t.find("]", a)
		if b < 0:
			return out + t.substr(i)
		var hex := t.substr(a + 7, b - a - 7)
		out += t.substr(i, a - i) + "[color=#%s]" % (ink(Color(hex)).to_html(false) if Color.html_is_valid(hex) else hex.trim_prefix("#"))
		i = b + 1
	return out

# ---------------- fontes e tema ----------------
## Fonte dos títulos (Almendra).
static func title_font() -> Font:
	if _title == null:
		install()
	return _title

## Título: Almendra no tamanho pedido.
static func as_title(l: Control, size: int, col := AMBER) -> void:
	l.add_theme_font_override("font", title_font())
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)

## Texto solto por cima do mundo: claro, com contorno.
static func on_world(l: Control, col := LIGHT, outline := 5) -> void:
	l.add_theme_color_override("font_color", glow(col))
	l.add_theme_color_override("font_outline_color", SHADE)
	l.add_theme_constant_override("outline_size", outline)

static func _weight(base: FontFile, w: int, spacing := 0) -> FontVariation:
	var v := FontVariation.new()
	v.base_font = base
	v.variation_opentype = {"wght": w}
	v.spacing_glyph = spacing
	return v

static func install() -> void:
	if _ready_:
		return
	_ready_ = true
	var th := ThemeDB.get_default_theme()
	var old := ThemeDB.fallback_font
	var lora := load(DIR + "fontes/Lora-Variavel.ttf") as FontFile
	var alm := load(DIR + "fontes/Almendra-Bold.ttf") as FontFile
	if lora == null or alm == null:
		_title = old
		return
	# o que as fontes não têm (✔, ↑, ●) vem da fonte de reserva do motor
	lora.fallbacks = [old]
	alm.fallbacks = [lora, old]
	var body := _weight(lora, 560)
	var bold := _weight(lora, 700)
	_title = alm
	ThemeDB.fallback_font = body
	th.default_font = body
	for t in ["Label", "Button", "LineEdit", "RichTextLabel", "ProgressBar", "CheckBox", "CheckButton", "OptionButton", "PopupMenu", "TabContainer", "TabBar", "TooltipLabel", "TextEdit", "MenuButton", "LinkButton", "ItemList", "Tree", "SpinBox"]:
		if th.has_font("font", t):
			th.set_font("font", t, body)
	th.set_font("normal_font", "RichTextLabel", body)
	th.set_font("bold_font", "RichTextLabel", bold)
	th.set_font("bold_italics_font", "RichTextLabel", bold)
	th.set_font("italics_font", "RichTextLabel", body)
	# texto
	th.set_color("font_color", "Label", TEXT)
	th.set_color("default_color", "RichTextLabel", TEXT)
	th.set_color("selection_color", "RichTextLabel", Color("#e9b95a", 0.6))
	for t in ["Button", "OptionButton", "CheckBox", "CheckButton", "MenuButton"]:
		th.set_color("font_color", t, TEXT)
		th.set_color("font_hover_color", t, Color("#7a4708"))
		th.set_color("font_pressed_color", t, Color("#5a3408"))
		th.set_color("font_hover_pressed_color", t, Color("#7a4708"))
		th.set_color("font_focus_color", t, TEXT)
		th.set_color("font_disabled_color", t, Color("#8a7355", 0.75))
	for t in ["Button", "OptionButton", "MenuButton"]:
		th.set_stylebox("normal", t, button_style(false, false))
		th.set_stylebox("hover", t, button_style(false, true))
		th.set_stylebox("pressed", t, _button_box("botao_aperta", [12, 7, 12, 6]))
		th.set_stylebox("hover_pressed", t, _button_box("botao_aperta", [12, 7, 12, 6]))
		var dis := _box("botao", [18, 16, 19, 21], [6, 4, 7, 9], [12, 6, 12, 7], Color(1, 0.98, 0.94, 0.55))
		th.set_stylebox("disabled", t, dis)
		th.set_stylebox("focus", t, focus_style())
	for t in ["CheckBox", "CheckButton"]:
		for st in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
			var e := StyleBoxEmpty.new()
			e.set_content_margin_all(4)
			th.set_stylebox(st, t, e)
		th.set_stylebox("focus", t, focus_style())
	th.set_icon("checked", "CheckBox", _check(true))
	th.set_icon("unchecked", "CheckBox", _check(false))
	# painéis, campos e dicas
	th.set_stylebox("panel", "PanelContainer", panel_style())
	th.set_stylebox("panel", "Panel", panel_style())
	th.set_stylebox("panel", "PopupPanel", plate(1.0))
	for t in ["ItemList", "Tree"]:
		th.set_stylebox("panel", t, inset_style())
		th.set_stylebox("focus", t, focus_style())
		th.set_color("font_color", t, TEXT)
		th.set_color("font_hovered_color", t, Color("#7a4708"))
		th.set_color("font_selected_color", t, Color("#5a3408"))
		var sel := StyleBoxFlat.new()
		sel.bg_color = Color("#f0c76a", 0.75)
		sel.set_corner_radius_all(6)
		for st in ["selected", "selected_focus", "hovered", "hovered_selected", "hovered_selected_focus"]:
			th.set_stylebox(st, t, sel)
	th.set_stylebox("panel", "PopupMenu", plate(1.0, 8))
	th.set_stylebox("panel", "TooltipPanel", plate(1.0, 8))
	th.set_stylebox("panel", "AcceptDialog", _flat(BG, BORDER, 0, 0, 10))
	th.set_stylebox("hover", "PopupMenu", _flat(Color("#f1cf85"), Color("#c8913a"), 1, 6, 4))
	th.set_color("font_color", "PopupMenu", TEXT)
	th.set_color("font_hover_color", "PopupMenu", Color("#5a3408"))
	th.set_color("font_disabled_color", "PopupMenu", MUTED)
	th.set_color("font_color", "TooltipLabel", TEXT)
	th.set_color("font_shadow_color", "TooltipLabel", Color(0, 0, 0, 0))
	var field := _flat(Color("#fffaec"), Color("#c3a068"), 1, 7, 7)
	th.set_stylebox("normal", "LineEdit", field)
	th.set_stylebox("read_only", "LineEdit", _flat(Color("#eadcbb"), Color("#c3a068"), 1, 7, 7))
	var ff := _flat(Color("#fffdf5"), Color("#2f9c8e"), 2, 7, 7)
	th.set_stylebox("focus", "LineEdit", ff)
	th.set_stylebox("normal", "TextEdit", field)
	th.set_stylebox("focus", "TextEdit", ff)
	for t in ["LineEdit", "TextEdit"]:
		th.set_color("font_color", t, TEXT)
		th.set_color("font_placeholder_color", t, Color("#8a7355"))
		th.set_color("caret_color", t, Color("#8a5510"))
		th.set_color("selection_color", t, Color("#e9b95a", 0.6))
		th.set_color("font_selected_color", t, TEXT)
		th.set_color("font_readonly_color", t, MUTED)
	# barras
	th.set_stylebox("background", "ProgressBar", bar_bg())
	th.set_stylebox("fill", "ProgressBar", bar_style(GOLD))
	th.set_color("font_color", "ProgressBar", TEXT)
	for t in ["VScrollBar", "HScrollBar"]:
		var tr := _flat(Color("#dcc596", 0.7), Color(0, 0, 0, 0), 0, 4, 4)
		th.set_stylebox("scroll", t, tr)
		th.set_stylebox("scroll_focus", t, tr)
		th.set_stylebox("grabber", t, _flat(Color("#c49a55"), Color("#a3742f"), 1, 4, 4))
		th.set_stylebox("grabber_highlight", t, _flat(Color("#dcb060"), Color("#a3742f"), 1, 4, 4))
		th.set_stylebox("grabber_pressed", t, _flat(Color("#a97a34"), Color("#8a5f24"), 1, 4, 4))
	for t in ["HSlider", "VSlider"]:
		th.set_stylebox("slider", t, _flat(Color("#d9c08f"), Color("#b08a4c"), 1, 4, 4))
		th.set_stylebox("grabber_area", t, _flat(Color("#e3ab45"), Color("#b08a4c"), 1, 4, 4))
		th.set_stylebox("grabber_area_highlight", t, _flat(Color("#f0c060"), Color("#b08a4c"), 1, 4, 4))
		th.set_icon("grabber", t, _knob(Color("#fff4d2")))
		th.set_icon("grabber_highlight", t, _knob(Color("#ffe19a")))
	# abas e linhas
	th.set_stylebox("panel", "TabContainer", _flat(Color("#fbf3df", 0.75), Color("#cda968"), 1, 8, 10))
	for t in ["TabContainer", "TabBar"]:
		th.set_stylebox("tab_selected", t, _flat(Color("#f4d692"), Color("#c8913a"), 1, 8, 8))
		th.set_stylebox("tab_unselected", t, _flat(Color("#ead9b4"), Color("#cdb283"), 1, 8, 8))
		th.set_stylebox("tab_hovered", t, _flat(Color("#f7e7c0"), Color("#c8913a"), 1, 8, 8))
		th.set_color("font_selected_color", t, TEXT)
		th.set_color("font_unselected_color", t, MUTED)
		th.set_color("font_hovered_color", t, TEXT)
	var line := StyleBoxLine.new()
	line.color = Color("#c8a05a", 0.7)
	line.thickness = 1
	th.set_stylebox("separator", "HSeparator", line)
	var vl := line.duplicate() as StyleBoxLine
	vl.vertical = true
	th.set_stylebox("separator", "VSeparator", vl)

static func _flat(bg: Color, border: Color, bw: int, r: int, m: int) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(bw)
	s.set_corner_radius_all(r)
	s.set_content_margin_all(m)
	return s

## Botão do controle deslizante e caixinha de marcar: o próprio aro pintado da esfera, reduzido, com miolo de papel.
static func _knob(c: Color) -> Texture2D:
	return _disc_icon(18, c, "")

static func _check(on: bool) -> Texture2D:
	return _disc_icon(22, Color("#fffaec"), "gem" if on else "")

static func _disc_icon(px: int, c: Color, mark: String) -> Texture2D:
	var ring := image("aro")
	if ring == null:
		return null
	var big := 88
	var o := Image.create(big, big, false, Image.FORMAT_RGBA8)
	for y in big:
		for x in big:
			var d := Vector2(x + 0.5 - big / 2.0, y + 0.5 - big / 2.0).length()
			if d < big * 0.45:
				var q := c
				if mark != "" and d < big * 0.27:
					q = Color("#2f9c8e").lightened(clampf(0.5 - float(x + y) / float(big) * 0.4, 0.0, 0.5))
				o.set_pixel(x, y, q)
	var r := ring.get_image()
	if r.is_compressed():
		r.decompress()
	r.convert(Image.FORMAT_RGBA8)
	r.clear_mipmaps()
	r.resize(big, big, Image.INTERPOLATE_LANCZOS)
	o.blend_rect(r, Rect2i(0, 0, big, big), Vector2i.ZERO)
	o.resize(px, px, Image.INTERPOLATE_LANCZOS)
	return ImageTexture.create_from_image(o)
