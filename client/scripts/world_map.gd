extends Control
## Mapa grande (tecla M; D196, substitui o painel pequeno do D166). Tela cheia semitransparente com o mapa
## inteiro do lugar: terreno, estradas, água, nomes das áreas, portais com o destino e o nível, NPCs por função,
## grupo, jogadores, monstros visíveis, você (posição e direção), o objetivo da missão ativa com uma rota
## tracejada até ele e o ponto que você marca com o botão direito (aparece também no minimapa). Legenda à direita.
## Esc ou M fecham. Vale em todos os mapas e cidades; redesenha 5 vezes por segundo enquanto aberto.

const Draw := preload("res://scripts/map_draw.gd")
const Theme_ = preload("res://scripts/ui_theme.gd")

var main
var canvas: Control
var title: Label
var goal_label: Label
var marker := Vector2.ZERO
var marker_map := ""
var _acc := 0.0
var _s := 1.0
var _off := Vector2.ZERO
var _placed: Array = []

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var bg := ColorRect.new()
	bg.color = Theme_.veil(0.5)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	var paper := Panel.new()
	paper.add_theme_stylebox_override("panel", Theme_.panel_style())
	paper.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 20)
	paper.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(paper)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 42)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(margin)
	var v := VBoxContainer.new()
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_child(v)
	var top := HBoxContainer.new()
	v.add_child(top)
	title = Label.new()
	Theme_.as_title(title, 30)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(title)
	var close := Button.new()
	close.text = "Fechar (M / Esc)"
	close.focus_mode = Control.FOCUS_NONE
	close.pressed.connect(func(): visible = false)
	top.add_child(close)
	goal_label = Label.new()
	goal_label.add_theme_color_override("font_color", Theme_.AMBER)
	goal_label.add_theme_font_size_override("font_size", 14)
	v.add_child(goal_label)
	var h := HBoxContainer.new()
	h.size_flags_vertical = Control.SIZE_EXPAND_FILL
	h.add_theme_constant_override("separation", 16)
	v.add_child(h)
	canvas = Control.new()
	canvas.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	canvas.size_flags_vertical = Control.SIZE_EXPAND_FILL
	canvas.clip_contents = true
	canvas.mouse_filter = Control.MOUSE_FILTER_PASS
	canvas.draw.connect(_draw_map)
	canvas.gui_input.connect(_canvas_input)
	h.add_child(canvas)
	h.add_child(_legend())
	var help := Label.new()
	help.text = "Botão direito: marcar um ponto (aparece no minimapa; de novo no mesmo lugar apaga)  ·  + / −: zoom do minimapa  ·  M ou Esc: fechar"
	help.add_theme_font_size_override("font_size", 12)
	help.add_theme_color_override("font_color", Theme_.MUTED)
	v.add_child(help)
	visible = false

func _legend() -> Control:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", Theme_.inset_style())
	panel.custom_minimum_size = Vector2(190, 0)
	panel.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 5)
	panel.add_child(box)
	var t := Label.new()
	t.text = "Legenda"
	Theme_.as_title(t, 20)
	box.add_child(t)
	var rows := [
		["me", "Você (e a direção)"], ["goal", "Objetivo da missão"], ["mark", "Ponto marcado"],
		["portal", "Portal / saída"], ["?", "Entregar missão"],
	]
	for r in Draw.ROLE:
		rows.append(["role:" + r, _first_up(str(Draw.ROLE[r][2]))])
	rows += [["party", "Grupo"], ["player", "Outro jogador"], ["mon", "Monstro"], ["elite", "Monstro elite"], ["boss", "Chefe"],
		["road", "Estrada"], ["water", "Água"], ["block", "Área bloqueada"], ["safe", "Zona segura (posto)"]]
	for r in rows:
		var row := HBoxContainer.new()
		var icon := Control.new()
		icon.custom_minimum_size = Vector2(20, 18)
		var kind: String = r[0]
		icon.draw.connect(func(): _legend_icon(icon, kind))
		row.add_child(icon)
		var l := Label.new()
		l.text = r[1]
		l.add_theme_font_size_override("font_size", 12)
		l.add_theme_color_override("font_color", Theme_.TEXT)
		row.add_child(l)
		box.add_child(row)
	return panel

func _first_up(t: String) -> String:
	return t.left(1).to_upper() + t.substr(1)

func _legend_icon(ci: Control, kind: String) -> void:
	var c := Vector2(10, 9)
	match kind:
		"me": Draw.arrow(ci, c, PI, 8.0, Draw.C_ME)
		"goal": Draw.star(ci, c, 8.0, Draw.C_GOAL)
		"mark": Draw.flag(ci, c + Vector2(-4, 8), 6.5)
		"portal": Draw.diamond(ci, c, 6.0, Draw.C_PORTAL)
		"?": Draw.badge(ci, c, 6.5, "?", Draw.C_GOAL)
		"party": ci.draw_circle(c, 5.0, Draw.C_PARTY)
		"player":
			ci.draw_circle(c, 4.0, Color("#5b3f2c"))
			ci.draw_circle(c, 3.0, Draw.C_PLAYER)
		"mon": ci.draw_circle(c, 3.0, Draw.C_MON)
		"elite": ci.draw_circle(c, 4.5, Draw.C_ELITE)
		"boss": ci.draw_circle(c, 6.0, Draw.C_BOSS)
		"road": ci.draw_line(c - Vector2(8, 0), c + Vector2(8, 0), Draw.C_ROAD, 5.0)
		"water": ci.draw_rect(Rect2(c - Vector2(8, 6), Vector2(16, 12)), Draw.C_WATER)
		"block": ci.draw_rect(Rect2(c - Vector2(8, 6), Vector2(16, 12)), Draw.C_RUIN)
		"safe": ci.draw_arc(c, 7.0, 0, TAU, 24, Draw.C_POST, 2.0)
		_:
			if kind.begins_with("role:"):
				var role: Array = Draw.ROLE[kind.substr(5)]
				Draw.badge(ci, c, 6.0, role[0], role[1])

func toggle() -> void:
	if visible:
		visible = false
	else:
		open()

func open() -> void:
	visible = true
	move_to_front()
	scale = Vector2.ONE
	position = Vector2.ZERO
	size = get_parent_area_size()
	refresh()

func refresh() -> void:
	if main == null:
		return
	var m: Dictionary = main.map_def()
	var lr = m.get("levelRange", null)
	var lv := ""
	if m.get("city", false):
		lv = "  ·  cidade (zona segura)"
	elif lr is Array and lr.size() == 2:
		lv = "  ·  níveis %d–%d" % [int(lr[0]), int(lr[1])]
	title.text = "%s%s" % [m.get("name", "Mapa"), lv]
	var g := Draw.quest_goal(main)
	goal_label.text = ("★ %s — %s" % [g.get("quest", ""), g.get("label", "")]) if not g.is_empty() else "Sem objetivo de missão marcado neste mapa."
	canvas.queue_redraw()

func _process(delta: float) -> void:
	if not visible:
		return
	# sempre a tela inteira (o ajuste dos painéis da HUD não encolhe nem desloca o mapa grande)
	scale = Vector2.ONE
	position = Vector2.ZERO
	size = get_parent_area_size()
	_acc += delta
	if _acc >= 0.2:
		_acc = 0.0
		refresh()

func _canvas_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
		var w: Vector2 = (event.position - _off) / _s
		var size: Array = main.map_def().get("size", [160, 100])
		if w.x < 0 or w.y < 0 or w.x > float(size[0]) or w.y > float(size[1]):
			return
		if marker_map == main.map_id and marker.distance_to(w) * _s < 14.0:
			marker_map = ""   # clicar no mesmo ponto apaga a marca
		else:
			marker = w
			marker_map = main.map_id
		canvas.queue_redraw()
		accept_event()

# ---------------- desenho ----------------

func _label_at(p: Vector2, t: String, col: Color, fs := 12, gap := 10.0) -> void:
	var font := ThemeDB.fallback_font
	var w := font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var tries := [Vector2(0, -gap), Vector2(0, gap + fs * 0.6), Vector2(w / 2.0 + gap, 0), Vector2(-w / 2.0 - gap, 0), Vector2(0, -gap - fs * 1.2), Vector2(0, gap + fs * 1.8)]
	var best: Vector2 = tries[0]
	for o in tries:
		var c: Vector2 = p + o
		c.x = clampf(c.x, _off.x + w / 2.0 + 4.0, canvas.size.x - _off.x - w / 2.0 - 4.0)
		var r := Rect2(Vector2(c.x - w / 2.0, c.y + fs * 0.35 - fs), Vector2(w, fs * 1.3))
		if not _placed.any(func(x): return (x as Rect2).intersects(r)):
			best = o
			break
	var at: Vector2 = p + best
	at.x = clampf(at.x, _off.x + w / 2.0 + 4.0, canvas.size.x - _off.x - w / 2.0 - 4.0)
	Draw.text(canvas, at, t, col, fs)
	_placed.append(Rect2(Vector2(at.x - w / 2.0, at.y + fs * 0.35 - fs), Vector2(w, fs * 1.3)))

func _draw_map() -> void:
	if main == null or main.world == null:
		return
	var m: Dictionary = main.map_def()
	var size: Array = m.get("size", [160, 100])
	var w := float(size[0])
	var h := float(size[1])
	var area := canvas.size
	_s = minf((area.x - 20.0) / w, (area.y - 20.0) / h)
	_off = (area - Vector2(w, h) * _s) / 2.0
	_placed.clear()
	Draw.terrain(canvas, m, _off, _s)
	var labels := []   # [prioridade, ponto, texto, cor, tamanho]
	# nomes das áreas (bloqueios grandes), em cinza claro
	for b in m.get("blocked", []):
		var r := Rect2(Draw.P(_off, _s, b["x0"], b["z0"]), Vector2(float(b["x1"]) - float(b["x0"]), float(b["z1"]) - float(b["z0"])) * _s)
		if r.size.x > 50.0 or r.size.y > 50.0:
			labels.append([6, r.get_center(), str(b.get("name", "")), Theme_.MUTED, 12])
	var gp: Dictionary = m.get("guardPost", {})
	if not gp.is_empty():
		var gc := Draw.P(_off, _s, gp["x"], gp["z"])
		canvas.draw_circle(gc, 4.0, Draw.C_POST)
		labels.append([3, gc, str(gp.get("name", "Posto")), Draw.C_POST, 14])
	for pt in m.get("portals", []):
		var pc := Draw.P(_off, _s, pt["x"], pt["z"])
		Draw.diamond(canvas, pc, 8.0, Draw.C_PORTAL)
		var dest: Dictionary = main.defs.get("maps", {}).get(pt.get("to", ""), {})
		var lvl := int(pt.get("minLevel", 1))
		labels.append([2, pc, "→ %s%s" % [dest.get("name", pt.get("to", "?")), (" (nível %d)" % lvl) if lvl > 1 else ""], Draw.C_PORTAL, 13])
	var ready := Draw.turn_in_npcs(main)
	for n in m.get("npcs", []):
		var nc := Draw.P(_off, _s, n["x"], n["z"])
		var role: Array = Draw.ROLE.get(str(n.get("role", "")), ["•", Draw.C_PLAYER, ""])
		if ready.has(str(n.get("id", ""))):
			Draw.badge(canvas, nc, 8.0, "?", Draw.C_GOAL)
		else:
			Draw.badge(canvas, nc, 7.0, role[0], role[1])
		labels.append([4, nc, str(n.get("name", "")).get_slice(",", 0), Color(role[1]), 12])
	for e in Draw.live_entities(main):
		var ec := Draw.P(_off, _s, e["pos"].x, e["pos"].y)
		if e["kind"] == "mon":
			var r2 := 6.0 if e["rank"] == "boss" else (4.5 if e["rank"] == "elite" else 3.0)
			var col := Draw.C_BOSS if e["rank"] == "boss" else (Draw.C_ELITE if e["rank"] == "elite" else Draw.C_MON)
			canvas.draw_circle(ec, r2 + 1.0, Draw.C_EDGE)
			canvas.draw_circle(ec, r2, col)
		else:
			canvas.draw_circle(ec, 3.0, Draw.C_PLAYER)
	for pm in Draw.party_here(main):
		var pc2 := Draw.P(_off, _s, pm["pos"].x, pm["pos"].y)
		canvas.draw_circle(pc2, 6.0, Draw.C_EDGE)
		canvas.draw_circle(pc2, 5.0, Draw.C_PARTY)
		labels.append([1, pc2, pm["name"], Draw.C_PARTY, 13])
	var me3: Vector3 = main.world.my_pos()
	var mec := Draw.P(_off, _s, me3.x, me3.z)
	if marker_map == main.map_id:
		var mk := Draw.P(_off, _s, marker.x, marker.y)
		Draw.dashed(canvas, mec, mk, Color(Draw.C_MARK, 0.7), 2.0, 6.0)
		Draw.flag(canvas, mk, 8.0)
		labels.append([1, mk - Vector2(0, 12), "marca (%d m)" % int(Vector2(me3.x, me3.z).distance_to(marker)), Draw.C_MARK, 12])
	var g := Draw.quest_goal(main)
	if not g.is_empty():
		var gc2 := Draw.P(_off, _s, g["pos"].x, g["pos"].y)
		Draw.dashed(canvas, mec, gc2, Color(Draw.C_GOAL, 0.9), 3.0, 10.0)
		var pulse := 1.0 + 0.12 * sin(Time.get_ticks_msec() / 180.0)
		Draw.star(canvas, gc2, 12.0 * pulse, Draw.C_GOAL)
		labels.append([0, gc2, "★ %s (%d m)" % [g["label"], int(Vector2(me3.x, me3.z).distance_to(g["pos"]))], Draw.C_GOAL, 14])
	Draw.arrow(canvas, mec, float(main.world.me().get("yaw", 0.0)), 13.0, Draw.C_ME)
	labels.append([0, mec, "você", Draw.C_ME, 14])
	labels.sort_custom(func(a, b): return int(a[0]) < int(b[0]))
	for l in labels:
		_label_at(l[1], l[2], l[3], l[4], 15.0 if int(l[0]) == 0 else 11.0)
	Draw.text(canvas, Vector2(_off.x + 14.0, _off.y + 14.0), "N ↑", Theme_.AMBER, 14)
