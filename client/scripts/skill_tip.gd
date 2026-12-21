extends PanelContainer
## Dica das habilidades (D215): painel próprio, no estilo da interface, que aparece ao passar o mouse sobre uma
## habilidade (barra de atalhos, janela de habilidades da ficha). Mostra o ícone, o nome, uma explicação simples
## (descricao_simples em data/skills.json), mana, recarga e alcance, e os detalhes com os números.

const Glyphs = preload("res://scripts/glyphs.gd")
const Theme_ = preload("res://scripts/ui_theme.gd")
const WIDTH := 320.0

var main
var _icon: TextureRect
var _name: Label
var _sub: Label
var _simple: Label
var _stats: RichTextLabel
var _detail: Label
var _extra: Label
var _anchor: Control
var skill_id := ""

func _init() -> void:
	var st := StyleBoxFlat.new()
	st.bg_color = Color("#1d1814", 0.97)
	st.border_color = Color("#b58a4a")
	st.set_border_width_all(2)
	st.set_corner_radius_all(6)
	st.set_content_margin_all(12)
	st.shadow_color = Color(0, 0, 0, 0.55)
	st.shadow_size = 8
	add_theme_stylebox_override("panel", st)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	custom_minimum_size = Vector2(WIDTH, 0)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(v)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	v.add_child(h)
	_icon = TextureRect.new()
	_icon.custom_minimum_size = Vector2(48, 48)
	_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	h.add_child(_icon)
	var hv := VBoxContainer.new()
	hv.add_theme_constant_override("separation", 0)
	hv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hv.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_child(hv)
	_name = Label.new()
	_name.add_theme_font_size_override("font_size", 17)
	_name.add_theme_color_override("font_color", Color("#ffd58a"))
	hv.add_child(_name)
	_sub = Label.new()
	_sub.add_theme_font_size_override("font_size", 12)
	_sub.add_theme_color_override("font_color", Theme_.MUTED)
	hv.add_child(_sub)
	var sep := HSeparator.new()
	v.add_child(sep)
	_simple = _wrap_label(14, Theme_.TEXT)
	v.add_child(_simple)
	_stats = RichTextLabel.new()
	_stats.bbcode_enabled = true
	_stats.fit_content = true
	_stats.scroll_active = false
	_stats.custom_minimum_size = Vector2(WIDTH - 24, 0)
	_stats.add_theme_font_size_override("normal_font_size", 13)
	_stats.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(_stats)
	_detail = _wrap_label(11, Color("#8f8675"))
	v.add_child(_detail)
	_extra = _wrap_label(12, Color("#ff8a70"))
	v.add_child(_extra)

func _wrap_label(fs: int, col: Color) -> Label:
	var l := Label.new()
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(WIDTH - 24, 0)
	l.add_theme_font_size_override("font_size", fs)
	l.add_theme_color_override("font_color", col)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

## Liga a dica a um controle. "sid" é um Callable que devolve o id da habilidade (ou "" para não mostrar nada), assim
## a mesma ligação serve à barra, cujos espaços mudam de habilidade.
func attach(ctrl: Control, sid: Callable, extra := Callable()) -> void:
	ctrl.mouse_entered.connect(func():
		var id: String = sid.call()
		if id != "":
			show_for(ctrl, id, extra.call() if extra.is_valid() else ""))
	ctrl.mouse_exited.connect(func():
		if _anchor == ctrl:
			hide_tip())

func _process(_d: float) -> void:
	if visible and (_anchor == null or not is_instance_valid(_anchor) or not _anchor.is_visible_in_tree()):
		hide_tip()

func hide_tip() -> void:
	visible = false
	_anchor = null
	skill_id = ""

func show_for(ctrl: Control, id: String, extra := "") -> void:
	var s: Dictionary = main.defs.get("skills", {}).get(id, {})
	if s.is_empty():
		return
	skill_id = id
	_anchor = ctrl
	_icon.texture = Glyphs.skill_texture(id, s)
	_name.text = str(s.get("name", ""))
	var rank := int(main.ch.get("skills", {}).get(id, 0))
	var cls := str(main.defs.get("classes", {}).get(str(s.get("classId", "")), {}).get("name", ""))
	_sub.text = "%s · %s" % [cls, ("grau %d" % rank) if rank > 0 else ("libera no nível %d" % int(s.get("unlockLevel", 1)))]
	_simple.text = str(s.get("descricao_simples", s.get("description", "")))
	var mp := int(s.get("mp", 0)) + int(s.get("mpPerRank", 0)) * maxi(0, rank - 1)
	_stats.text = "[color=#7fb4ff]Mana[/color] %d    [color=#e3a548]Recarga[/color] %s    [color=#9fd3d1]Alcance[/color] %s" % [mp, secs(int(s.get("cooldownMs", 0))), range_text(s)]
	if rank > 0 and main.hud and main.hud.has_method("mastery_text"):
		extra = (main.hud.mastery_text(id) + ("\n" + extra if extra != "" else "")).strip_edges()
	_detail.text = "Detalhes: " + str(s.get("description", ""))
	_extra.text = extra
	_extra.visible = extra != ""
	visible = true
	get_parent().move_child(self, -1)
	size = Vector2(WIDTH, 0)
	reset_size()
	_place.call_deferred()

func _place() -> void:
	if not visible or _anchor == null or not is_instance_valid(_anchor):
		return
	reset_size()
	var r := _anchor.get_global_rect()
	var vp := get_viewport_rect().size
	var pos := Vector2(r.end.x + 10, r.position.y)
	if pos.x + size.x > vp.x - 8:
		pos.x = r.position.x - size.x - 10
	if r.position.y > vp.y * 0.7:  # barra de atalhos: a dica sobe
		pos = Vector2(r.get_center().x - size.x / 2.0, r.position.y - size.y - 10)
	pos.x = clampf(pos.x, 8, vp.x - size.x - 8)
	pos.y = clampf(pos.y, 8, vp.y - size.y - 8)
	global_position = pos

static func secs(ms: int) -> String:
	var s := float(ms) / 1000.0
	return (str(int(s)) if is_equal_approx(s, roundf(s)) else ("%.1f" % s).replace(".", ",")) + " s"

static func range_text(s: Dictionary) -> String:
	var r = s.get("range", 0)
	if str(r) == "weapon":
		return "da arma"
	var t := str(s.get("target", ""))
	if float(r) <= 0.0:
		return "em você"
	var m := str(r).replace(".", ",") + " m"
	if t == "area_self" or t == "party_area":
		return "%s ao redor" % m
	return m
