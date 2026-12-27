extends Control
## Minimapa no canto superior direito (D196). Visto de cima com o norte para cima, centrado em você: terreno,
## estradas, água e áreas bloqueadas do mapa (data/maps.json), a sua seta girando com a direção, NPCs por função,
## portais com o nome, grupo, outros jogadores, monstros perto (vermelho; elite maior e laranja; chefe roxo), a
## estrela do objetivo da missão (ou uma seta na borda quando está fora do alcance) e o ponto marcado no mapa
## grande. Zoom com + e − (teclado ou botões). Embaixo: nome do mapa e coordenadas. Redesenha 10 vezes por segundo.

const Draw := preload("res://scripts/map_draw.gd")
const Theme_ = preload("res://scripts/ui_theme.gd")

const SIZE := 176.0
const ZOOMS := [1.0, 1.5, 2.2, 3.2, 4.5]   # pixels por metro

var main
var big          # o mapa grande (world_map.gd): o ponto marcado com o botão direito aparece aqui também
var view: Control
var info: Label
var zoom_i := 2
var _acc := 0.0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_TOP_RIGHT)
	offset_left = -SIZE - 14.0
	offset_right = -14.0
	offset_top = 10.0
	offset_bottom = 10.0 + SIZE + 26.0
	# minimapa redondo (D203): máscara circular (clip_children) e o aro de ouro pintado por cima
	var mask := Control.new()
	mask.size = Vector2(SIZE, SIZE)
	mask.clip_children = CanvasItem.CLIP_CHILDREN_ONLY
	mask.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mask.draw.connect(func(): mask.draw_circle(Vector2(SIZE, SIZE) / 2.0, SIZE / 2.0 - 3.0, Color.WHITE))
	add_child(mask)
	view = Control.new()
	view.position = Vector2.ZERO
	view.size = Vector2(SIZE, SIZE)
	view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	view.draw.connect(_draw_view)
	mask.add_child(view)
	var ring := Control.new()
	ring.size = Vector2(SIZE, SIZE)
	ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ring.draw.connect(func():
		ring.draw_texture_rect(Theme_.image("aro"), Rect2(-4, -4, SIZE + 8, SIZE + 8), false))
	add_child(ring)
	# botões de zoom e do mapa grande (o resto do minimapa deixa o clique passar para o mundo)
	var col := VBoxContainer.new()
	col.position = Vector2(-20, SIZE - 76)
	col.add_theme_constant_override("separation", 2)
	add_child(col)
	for spec in [["+", func(): zoom(1)], ["−", func(): zoom(-1)], ["M", func(): if big: big.toggle()]]:
		var b := Button.new()
		b.text = spec[0]
		b.custom_minimum_size = Vector2(22, 22)
		for st in ["normal", "hover", "pressed"]:
			b.add_theme_stylebox_override(st, _round_btn(st))
		b.focus_mode = Control.FOCUS_NONE
		b.add_theme_font_size_override("font_size", 12)
		b.pressed.connect(spec[1])
		b.tooltip_text = {"+": "Aproximar (+)", "−": "Afastar (−)", "M": "Mapa grande (M)"}[spec[0]]
		col.add_child(b)
	var info_bg := Panel.new()
	info_bg.add_theme_stylebox_override("panel", Theme_.tag_style())
	info_bg.position = Vector2(0, SIZE + 2)
	info_bg.size = Vector2(SIZE, 22)
	info_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(info_bg)
	info = Label.new()
	info.position = Vector2(0, SIZE + 2)
	info.size = Vector2(SIZE, 22)
	info.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	info.add_theme_font_size_override("font_size", 12)
	info.add_theme_color_override("font_color", Theme_.TEXT)
	info.clip_text = true
	info.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(info)

func zoom(d: int) -> void:
	zoom_i = clampi(zoom_i + d, 0, ZOOMS.size() - 1)
	view.queue_redraw()

## + e − do teclado (e do teclado numérico); não quando um campo de texto (o chat) tem o foco.
func _input(event: InputEvent) -> void:
	if not visible or not (event is InputEventKey) or not event.pressed or event.echo:
		return
	if get_viewport().gui_get_focus_owner() is LineEdit or get_viewport().gui_get_focus_owner() is TextEdit:
		return
	var k := (event as InputEventKey).physical_keycode
	if k in [KEY_EQUAL, KEY_KP_ADD]:
		zoom(1)
		get_viewport().set_input_as_handled()
	elif k in [KEY_MINUS, KEY_KP_SUBTRACT]:
		zoom(-1)
		get_viewport().set_input_as_handled()

func _process(delta: float) -> void:
	visible = main != null and main.in_world and main.world != null
	if not visible:
		return
	_acc += delta
	if _acc < 0.1:
		return
	_acc = 0.0
	var m: Dictionary = main.map_def()
	var p: Vector3 = main.world.my_pos()
	info.text = "%s  (%d, %d)" % [m.get("name", "?"), int(round(p.x)), int(round(p.z))]
	# nome comprido: a letra encolhe até caber na placa
	var f := info.get_theme_font("font")
	var corpo := 12
	while corpo > 8 and f.get_string_size(info.text, HORIZONTAL_ALIGNMENT_LEFT, -1, corpo).x > SIZE - 12.0:
		corpo -= 1
	if corpo != info.get_theme_font_size("font_size"):
		info.add_theme_font_size_override("font_size", corpo)
	view.queue_redraw()

func _draw_view() -> void:
	if main == null or main.world == null:
		return
	var m: Dictionary = main.map_def()
	var area := view.size
	var s: float = ZOOMS[zoom_i]
	var me3: Vector3 = main.world.my_pos()
	var me := Vector2(me3.x, me3.z)
	var center := area / 2.0
	var off := center - me * s
	view.draw_rect(Rect2(Vector2.ZERO, area), Draw.C_BG)
	Draw.terrain(view, m, off, s)
	var inner := Rect2(Vector2(10, 10), area - Vector2(20, 20))
	# portais: losango e o destino
	for pt in m.get("portals", []):
		var pc := Draw.P(off, s, pt["x"], pt["z"])
		var dest: Dictionary = main.defs.get("maps", {}).get(pt.get("to", ""), {})
		if _in(pc):
			Draw.diamond(view, pc, 6.0, Draw.C_PORTAL)
			var nome := str(dest.get("name", pt.get("to", "")))
			var at := pc + Vector2(0, -11)
			# o nome escorrega para dentro do aro em vez de sair cortado
			var meia := ThemeDB.fallback_font.get_string_size(nome, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x / 2.0 + 6.0
			var corda := sqrt(maxf(0.0, pow(area.x / 2.0 - 10.0, 2.0) - (at.y - center.y) * (at.y - center.y)))
			at.x = clampf(at.x, center.x - maxf(0.0, corda - meia), center.x + maxf(0.0, corda - meia))
			Draw.text(view, at, nome, Draw.C_PORTAL, 10)
		else:
			_edge_marker(center, pc, inner, Draw.C_PORTAL, false)
	# NPCs por função
	var ready := Draw.turn_in_npcs(main)
	for n in m.get("npcs", []):
		var nc := Draw.P(off, s, n["x"], n["z"])
		if not _in(nc):
			continue
		var role: Array = Draw.ROLE.get(str(n.get("role", "")), ["•", Draw.C_PLAYER, ""])
		if ready.has(str(n.get("id", ""))):
			Draw.badge(view, nc, 6.5, "?", Draw.C_GOAL)
		else:
			Draw.badge(view, nc, 5.5, role[0], role[1])
	# monstros e outros jogadores
	for e in Draw.live_entities(main):
		var ec: Vector2 = center + (e["pos"] - me) * s
		if not _in(ec):
			continue
		if e["kind"] == "mon":
			match e["rank"]:
				"boss":
					view.draw_circle(ec, 6.0, Draw.C_EDGE)
					view.draw_circle(ec, 5.0, Draw.C_BOSS)
				"elite":
					view.draw_circle(ec, 4.6, Draw.C_EDGE)
					view.draw_circle(ec, 3.8, Draw.C_ELITE)
				_:
					view.draw_circle(ec, 3.0, Draw.C_EDGE)
					view.draw_circle(ec, 2.2, Draw.C_MON)
		else:
			view.draw_circle(ec, 2.6, Draw.C_PLAYER)
	for pm in Draw.party_here(main):
		var pc2: Vector2 = center + (pm["pos"] - me) * s
		if _in(pc2):
			view.draw_circle(pc2, 4.6, Draw.C_EDGE)
			view.draw_circle(pc2, 3.8, Draw.C_PARTY)
		else:
			_edge_marker(center, pc2, inner, Draw.C_PARTY, false)
	# ponto marcado no mapa grande
	if big != null and big.marker_map == main.map_id:
		var mc: Vector2 = center + (big.marker - me) * s
		if _in(mc):
			Draw.flag(view, mc, 6.0)
		else:
			_edge_marker(center, mc, inner, Draw.C_MARK, false)
	# objetivo da missão: estrela, ou seta na borda
	var g := Draw.quest_goal(main)
	if not g.is_empty():
		var gc: Vector2 = center + (g["pos"] - me) * s
		if _in(gc):
			var pulse := 1.0 + 0.12 * sin(Time.get_ticks_msec() / 180.0)
			Draw.star(view, gc, 8.0 * pulse, Draw.C_GOAL)
		else:
			_edge_marker(center, gc, inner, Draw.C_GOAL, true)
	# você, por cima de tudo
	Draw.arrow(view, center, float(main.world.me().get("yaw", 0.0)), 9.0, Draw.C_ME)
	# rosa dos ventos: o norte
	Draw.text(view, Vector2(area.x / 2.0, 20), "N", Theme_.AMBER, 11)

## Seta na borda do minimapa apontando para algo fora do alcance (o objetivo vai como estrela pequena).
func _edge_marker(center: Vector2, target: Vector2, inner: Rect2, col: Color, is_goal: bool) -> void:
	var d := target - center
	if d.length() < 1.0:
		return
	d = d.normalized()
	# até onde o raio sai do retângulo interno
	var p := center + d * (inner.size.x / 2.0 - 4.0)
	var side := Vector2(-d.y, d.x)
	var r := 8.0 if is_goal else 5.0
	var tri := PackedVector2Array([p + d * r * 0.2, p - d * r * 1.2 + side * r * 0.7, p - d * r * 1.2 - side * r * 0.7])
	view.draw_colored_polygon(tri, col)
	tri.append(tri[0])
	view.draw_polyline(tri, Draw.C_EDGE, 1.2, true)
	if is_goal:
		Draw.star(view, p - d * r * 2.2, 5.0, col)

## Dentro do círculo visível (menos a moldura).
func _in(p: Vector2) -> bool:
	return p.distance_to(view.size / 2.0) <= view.size.x / 2.0 - 12.0

func _round_btn(st: String) -> StyleBoxFlat:
	var sb := Theme_.tag_style()
	sb.bg_color = {"normal": Color("#fbf1d9"), "hover": Color("#ffe6a8"), "pressed": Color("#e3cb98")}[st]
	sb.set_corner_radius_all(11)
	sb.content_margin_left = 0
	sb.content_margin_right = 0
	return sb
