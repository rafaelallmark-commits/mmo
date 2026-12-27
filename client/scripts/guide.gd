extends Control
## Guia do jogador (D197): o que deixa claro "o que fazer agora" sem ler textos longos.
##  1. Rastreador de missão à direita: a missão seguida aberta (objetivo com contagem e distância), as outras só
##     pelo título; clicar numa missão passa a seguir essa.
##  2. Linha guia no chão e seta em volta do personagem até o objetivo ou o NPC de entrega (ou o portão do mapa onde
##     ele está).
##  3. Marcadores sobre os NPCs: "!" amarelo = tem missão para dar, "?" amarelo = missão para entregar, e um selo
##     redondo pelo papel (loja, ferreiro, mestre, depósito, armeiro), grandes e por cima de tudo, vistos de longe.
##  4. Interação de perto: "F  Falar com X" / "F  Usar X" / "F  Entrar: X"; F faz o mesmo que clicar.
##  5. Primeiros passos: uma dica curta por vez (andar, atacar, bolsa, ficha, missões, mapa, F), que some sozinha
##     quando o jogador faz aquilo ou no ×; lembrada em user://dicas.cfg.
## Tudo aqui é só do cliente; o servidor continua validando cada ação.

const Theme_ = preload("res://scripts/ui_theme.gd")
const Glyphs = preload("res://scripts/glyphs.gd")

var hud
var main

# ---------- rastreador ----------
var _panel: PanelContainer
var _list: VBoxContainer
var _tracked := ""            # id da missão seguida
var _journal_sig := 0
var _dist_label: Label
var _target := {}             # { pos: Vector3, name: String, hint: String }

# ---------- 3D ----------
var _world_id := 0
var _marks := {}              # npc id -> { q: Label3D, badge: Sprite3D, base: float }
var _arrow: MeshInstance3D
var _dots: Array = []

# ---------- interação ----------
var _prompt: PanelContainer
var _prompt_label: Label
var _near := {}               # { kind, id, pos, range, name }

# ---------- primeiros passos ----------
const TIPS := [
	["move", "Clique no chão para andar. Segure o botão para seguir o mouse."],
	["attack", "Clique num monstro para atacar. Teclas 1–6: habilidades."],
	["talk", "Perto de alguém, aperte F para falar. «!» amarelo = missão nova."],
	["bag", "I abre a bolsa. Clique num item para equipar."],
	["sheet", "C abre a ficha: atributos e pontos para distribuir."],
	["journal", "J abre o diário de missões. A linha no chão leva ao objetivo."],
	["map", "M abre o mapa."],
]
var _tip_panel: PanelContainer
var _tip_label: Label
var _tip_count: Label
var _tips_done := {}
var _tip_cur := ""
var _tip_wait := 2.0
var _tip_age := 0.0
const TIP_SECS := 14.0
var _start_pos := Vector3.INF
const TIPS_FILE := "user://dicas.cfg"

var _acc := 0.0
var _t := 0.0

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if not InputMap.has_action(&"interagir"):
		InputMap.add_action(&"interagir")
		var ev := InputEventKey.new()
		ev.physical_keycode = KEY_F
		InputMap.action_add_event(&"interagir", ev)
	_build_tracker()
	_build_prompt()
	_build_tips()
	_load_tips()

# ================= rastreador =================
func _build_tracker() -> void:
	_panel = PanelContainer.new()
	var st := Theme_.plate(0.95, 7)
	_panel.add_theme_stylebox_override("panel", st)
	_panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	# compacto, logo abaixo do minimapa redondo (D203)
	_panel.offset_left = -262
	_panel.offset_right = -12
	_panel.offset_top = 216
	_panel.offset_bottom = 216
	_panel.custom_minimum_size = Vector2(250, 0)
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_panel)
	_list = VBoxContainer.new()
	_list.add_theme_constant_override("separation", 4)
	_list.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_child(_list)
	_panel.visible = false

func _active() -> Array:
	return main.journal.get("active", [])

func _rebuild_tracker() -> void:
	for c in _list.get_children():
		c.queue_free()
	_dist_label = null
	var act := _active()
	var ids := act.map(func(q): return str(q["id"]))
	if _tracked == "" or not ids.has(_tracked):
		_tracked = ""
		for q in act:   # primeiro a que está pronta para entregar; senão a primeira principal
			if q.get("ready", false):
				_tracked = str(q["id"])
				break
		if _tracked == "" and not act.is_empty():
			_tracked = str(act[0]["id"])
			for q in act:
				if not q.get("side", false):
					_tracked = str(q["id"])
					break
	_panel.visible = not act.is_empty()
	if act.is_empty():
		return
	var head := Label.new()
	head.text = "MISSÕES  ·  J diário"
	head.add_theme_font_size_override("font_size", 11)
	head.add_theme_color_override("font_color", Theme_.MUTED)
	_list.add_child(head)
	var shown := 0
	for q in act:
		shown += 1
		if shown > 4:
			break
		var on := str(q["id"]) == _tracked
		var row := Button.new()
		row.flat = true
		row.focus_mode = Control.FOCUS_NONE
		row.alignment = HORIZONTAL_ALIGNMENT_LEFT
		row.text = ("▶ " if on else "   ") + str(q["title"]) + ("  ✔" if q.get("ready", false) else "")
		row.tooltip_text = "Seguindo esta missão." if on else "Clique para seguir esta missão."
		row.clip_text = true
		row.custom_minimum_size = Vector2(238, 0)
		row.add_theme_font_size_override("font_size", 13 if on else 11)
		row.add_theme_color_override("font_color", Theme_.AMBER if on else Theme_.TEXT)
		row.add_theme_color_override("font_hover_color", Color("#b0660f"))
		var qid := str(q["id"])
		row.pressed.connect(func():
			_tracked = qid
			Sfx.ui("ui_open", -8.0)
			_journal_sig = 0)
		_list.add_child(row)
		if not on:
			continue
		if q.get("ready", false):
			_line("Fale com %s para entregar." % q.get("turnInName", ""), Theme_.GREEN, 13)
		else:
			for o in q.get("objectives", []):
				var need := int(o.get("need", 1))
				var txt := str(o.get("text", ""))
				if need > 1:
					txt += "  %d/%d" % [int(o.get("cur", 0)), need]
				_line(("✔ " if o.get("done", false) else "• ") + txt, Theme_.GREEN if o.get("done", false) else Theme_.TEXT, 12)
		_dist_label = _line("", Theme_.NACRE, 12)

func _line(text: String, col: Color, fs: int) -> Label:
	var l := Label.new()
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(238, 0)
	l.add_theme_font_size_override("font_size", fs)
	l.add_theme_color_override("font_color", col)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_list.add_child(l)
	return l

## Onde fica o objetivo atual da missão seguida neste mapa: o NPC, o bando mais perto, o objeto ou o portão do mapa
## onde ele está. Vazio quando não há lugar para apontar (o tutorial tem a própria marca no chão).
func _compute_target() -> Dictionary:
	var w = main.world
	if w == null or _tracked == "":
		return {}
	var q := {}
	for a in _active():
		if str(a["id"]) == _tracked:
			q = a
	if q.is_empty():
		return {}
	if q.get("ready", false):
		return _npc_target(str(q.get("turnIn", "")), str(q.get("turnInName", "")))
	var goals: Array = main.defs.get("quests", {}).get(_tracked, {}).get("goals", [])
	var objs: Array = q.get("objectives", [])
	for i in objs.size():
		if objs[i].get("done", false) or i >= goals.size():
			continue
		var g: Dictionary = goals[i]
		match str(g.get("type", "")):
			"talk", "choice":
				var ids = g.get("npc", "")
				var first: String = str(ids[0]) if ids is Array and not ids.is_empty() else str(ids)
				return _npc_target(first, "")
			"kill", "questDrop", "collect":
				if g.has("monster"):
					return _monster_target(str(g["monster"]))
			"interact":
				return _object_target(g.get("objects", []))
			"enterMap":
				return _portal_to(str(g.get("map", "")), "")
		return {}
	return {}

func _npc_target(id: String, name_hint: String) -> Dictionary:
	if id.begins_with("@master"):
		id = "master_%s" % main.ch.get("classId", "")
	var w = main.world
	if w.npc_nodes.has(id):
		var nd: Dictionary = w.npc_nodes[id]
		return {"pos": nd["pos"], "name": str(nd["data"].get("name", name_hint))}
	# está em outro mapa: o portão para lá
	for mid in main.defs.get("maps", {}).keys():
		for n in main.defs["maps"][mid].get("npcs", []):
			if str(n.get("id", "")) == id:
				return _portal_to(str(mid), str(n.get("name", name_hint)))
	return {}

func _monster_target(mon: String) -> Dictionary:
	var w = main.world
	var me: Vector3 = w.my_pos()
	var best := {}
	var bd := INF
	for sp in main.map_def().get("spawns", []):
		if str(sp.get("monster", "")) != mon:
			continue
		var p: Vector3 = w._gpos(float(sp["x"]), float(sp["z"]))
		var d := Vector2(p.x - me.x, p.z - me.z).length()
		if d < bd:
			bd = d
			best = {"pos": p, "name": str(main.defs.get("monsters", {}).get(mon, {}).get("name", mon))}
	if not best.is_empty():
		return best
	for mid in main.defs.get("maps", {}).keys():
		for sp in main.defs["maps"][mid].get("spawns", []):
			if str(sp.get("monster", "")) == mon:
				var t := _portal_to(str(mid), str(main.defs.get("monsters", {}).get(mon, {}).get("name", mon)))
				if not t.is_empty():
					return t
	return {}

func _object_target(ids: Array) -> Dictionary:
	var w = main.world
	var me: Vector3 = w.my_pos()
	var best := {}
	var bd := INF
	for id in ids:
		if w.object_nodes.has(id):
			var o: Dictionary = w.object_nodes[id]
			var p: Vector3 = o["pos"]
			var d := Vector2(p.x - me.x, p.z - me.z).length()
			if d < bd:
				bd = d
				best = {"pos": p, "name": str(o["data"].get("name", ""))}
	return best

## Portão deste mapa que leva ao mapa "mid" (um salto só).
func _portal_to(mid: String, what: String) -> Dictionary:
	var w = main.world
	for pid in w.portal_nodes.keys():
		var pd: Dictionary = w.portal_nodes[pid]
		if str(pd["data"].get("to", "")) == mid:
			var mname := str(main.defs.get("maps", {}).get(mid, {}).get("name", mid))
			return {"pos": pd["pos"], "name": ("%s (em %s)" % [what, mname]) if what != "" else mname, "via": str(pd["data"].get("name", ""))}
	return {}

# ================= 3D: linha guia e marcadores =================
func _ensure_world() -> bool:
	var w = main.world
	if w == null or not is_instance_valid(w) or not main.in_world:
		return false
	if w.get_instance_id() != _world_id:
		_world_id = w.get_instance_id()
		_marks.clear()
		_dots.clear()
		_build_guide_line(w)
		for id in w.npc_nodes.keys():
			_make_mark(w, str(id))
	return true

func _unshaded(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.no_depth_test = false
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m

func _build_guide_line(w: Node3D) -> void:
	# seta: um triângulo achatado deitado, a 1,6 m do personagem, apontando para o objetivo
	var am := ArrayMesh.new()
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3(0, 0, 0.55), Vector3(-0.38, 0, -0.25), Vector3(0, 0, -0.08), Vector3(0, 0, 0.55), Vector3(0, 0, -0.08), Vector3(0.38, 0, -0.25)])
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	_arrow = MeshInstance3D.new()
	_arrow.mesh = am
	_arrow.material_override = _unshaded(Color(1.0, 0.86, 0.35, 0.95))
	_arrow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_arrow.visible = false
	w.add_child(_arrow)
	var disc := CylinderMesh.new()
	disc.top_radius = 0.16
	disc.bottom_radius = 0.16
	disc.height = 0.02
	disc.radial_segments = 10
	disc.rings = 1
	for i in 14:
		var d := MeshInstance3D.new()
		d.mesh = disc
		d.material_override = _unshaded(Color(1.0, 0.86, 0.35, 0.8))
		d.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		d.visible = false
		w.add_child(d)
		_dots.append(d)

func _make_mark(w: Node3D, id: String) -> void:
	var nd: Dictionary = w.npc_nodes[id]
	var base: Vector3 = nd["pos"]
	var role := str(nd["data"].get("role", ""))
	var badge: Sprite3D = null
	if role in ["master", "smith", "shop", "storage", "armorer"]:
		badge = Sprite3D.new()
		badge.texture = Glyphs.role_texture(role)
		badge.pixel_size = 0.0085
		badge.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		badge.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		badge.no_depth_test = true
		badge.render_priority = 2
		badge.position = base + Vector3(0, 3.75, 0)
		w.add_child(badge)
	var q := Label3D.new()
	q.font_size = 150
	q.pixel_size = 0.008
	q.outline_size = 24
	q.outline_modulate = Theme_.SHADE
	q.modulate = Color("#ffd23a")
	q.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	q.no_depth_test = true
	q.render_priority = 3
	q.position = base + Vector3(0, 4.5 if badge else 3.9, 0)
	q.visible = false
	w.add_child(q)
	_marks[id] = {"q": q, "badge": badge, "y": q.position.y, "badge_y": base.y + 3.75, "node": nd["node"]}

func _refresh_marks() -> void:
	var give := {}
	var turn := {}
	for q in main.journal.get("available", []):
		give[str(q.get("npc", ""))] = true
	for q in _active():
		if q.get("ready", false):
			turn[str(q.get("turnIn", ""))] = true
	for id in _marks.keys():
		var mk: Dictionary = _marks[id]
		var lab: Label3D = mk["q"]
		var shown: bool = (mk["node"] as Node3D).visible
		lab.text = "?" if turn.has(id) else ("!" if give.has(id) else "")
		lab.visible = shown and lab.text != ""
		if mk["badge"] != null:
			(mk["badge"] as Sprite3D).visible = shown

func _tick_3d(delta: float) -> void:
	_t += delta
	for id in _marks.keys():
		var lab: Label3D = _marks[id]["q"]
		# o rótulo do NPC cresce com a distância (D215): o emblema e o sinal da missão sobem junto para não cobri-lo
		var up := 0.0
		var nl = main.world.npc_nodes.get(id, {}).get("label")
		if nl is Node3D:
			up = ((nl as Node3D).scale.x - 1.0) * 0.9
		if _marks[id]["badge"] != null:
			(_marks[id]["badge"] as Node3D).position.y = float(_marks[id]["badge_y"]) + up
		if lab.visible:
			lab.position.y = float(_marks[id]["y"]) + up + sin(_t * 3.0) * 0.12
	var w = main.world
	var show_line: bool = not _target.is_empty() and not w.me().is_empty()
	var me: Vector3 = w.my_pos() if show_line else Vector3.ZERO
	var dist := 0.0
	if show_line:
		var tp: Vector3 = _target["pos"]
		var flat := Vector2(tp.x - me.x, tp.z - me.z)
		dist = flat.length()
		show_line = dist > 3.5
		if show_line:
			var dir := Vector3(flat.x, 0, flat.y) / dist
			_arrow.visible = true
			_arrow.position = me + dir * 1.7 + Vector3(0, 0.15, 0)
			_arrow.rotation.y = atan2(dir.x, dir.z)
			var a := 0.75 + 0.25 * sin(_t * 5.0)
			(_arrow.material_override as StandardMaterial3D).albedo_color.a = a
			var span := minf(dist - 1.5, 26.0)
			for i in _dots.size():
				var dot: MeshInstance3D = _dots[i]
				# os pontos andam em direção ao objetivo (o desenho "corre" para lá)
				var s := 3.0 + fmod(float(i) * 1.8 + _t * 2.2, span - 2.0 if span > 4.0 else 2.0)
				if s >= span:
					dot.visible = false
					continue
				var p := me + dir * s
				dot.position = Vector3(p.x, w.ground_y(p.x, p.z) + 0.06, p.z)
				var fade := clampf(1.0 - s / span, 0.15, 1.0)
				(dot.material_override as StandardMaterial3D).albedo_color.a = 0.85 * fade
				dot.visible = true
	if not show_line:
		_arrow.visible = false
		for d in _dots:
			(d as MeshInstance3D).visible = false
	if _dist_label:
		if _target.is_empty():
			_dist_label.text = ""
		elif _target.has("via"):
			_dist_label.text = "➜ %s · pelo %s · %d m" % [_target["name"], _target["via"], int(dist)]
		else:
			_dist_label.text = "➜ %s · %d m" % [_target["name"], int(dist)] if dist > 3.5 else "➜ %s · aqui" % _target["name"]

# ================= interação com F =================
func _build_prompt() -> void:
	_prompt = PanelContainer.new()
	var st := Theme_.plate(1.0, 8)
	_prompt.add_theme_stylebox_override("panel", st)
	# acima da barra central (D203): nada no meio da tela
	_prompt.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_prompt.offset_left = -150
	_prompt.offset_right = 150
	_prompt.offset_top = -112
	_prompt.offset_bottom = -112
	_prompt.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_prompt.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_prompt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_prompt.visible = false
	add_child(_prompt)
	_prompt_label = Label.new()
	_prompt_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt_label.add_theme_font_size_override("font_size", 14)
	_prompt_label.add_theme_color_override("font_color", Theme_.TEXT)
	_prompt.add_child(_prompt_label)

func _find_near() -> Dictionary:
	var w = main.world
	if w.me().is_empty() or main.ch.get("dead", false):
		return {}
	var me: Vector3 = w.my_pos()
	var best := {}
	var bd := INF
	for id in w.npc_nodes.keys():
		var nd: Dictionary = w.npc_nodes[id]
		if not (nd["node"] as Node3D).visible:
			continue
		var d := Vector2((nd["pos"] as Vector3).x - me.x, (nd["pos"] as Vector3).z - me.z).length()
		if d < 4.2 and d < bd:
			bd = d
			best = {"kind": "npc", "id": id, "pos": nd["pos"], "range": 4.5, "verb": "Falar com", "name": str(nd["data"].get("name", ""))}
	for id in w.object_nodes.keys():
		var o: Dictionary = w.object_nodes[id]
		if not (o["node"] as Node3D).visible:
			continue
		var d := Vector2((o["pos"] as Vector3).x - me.x, (o["pos"] as Vector3).z - me.z).length()
		if d < 2.6 and d < bd:
			bd = d
			best = {"kind": "object", "id": id, "pos": o["pos"], "range": 2.8, "verb": "Usar", "name": str(o["data"].get("name", ""))}
	for id in w.portal_nodes.keys():
		var p: Dictionary = w.portal_nodes[id]
		var d := Vector2((p["pos"] as Vector3).x - me.x, (p["pos"] as Vector3).z - me.z).length()
		var r := float(p["data"].get("radius", 3.0)) + 1.5
		if d < r and d < bd:
			bd = d
			best = {"kind": "portal", "id": id, "pos": p["pos"], "range": r + 1.0, "verb": "Entrar:", "name": str(p["data"].get("name", ""))}
	return best

func _tick_prompt() -> void:
	var blocked: bool = hud.npc_panel.visible or main.menu_open() or main.typing()
	_near = {} if blocked else _find_near()
	_prompt.visible = not _near.is_empty()
	if _prompt.visible:
		_prompt_label.text = "[F]  %s %s" % [_near["verb"], _near["name"]]

func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey) or not event.pressed or event.echo:
		return
	if not event.is_action_pressed(&"interagir") or main.typing() or main.menu_open() or not main.in_world:
		return
	if _near.is_empty() or main.world == null:
		return
	main.world.pending_action = {"kind": _near["kind"], "id": _near["id"], "pos": _near["pos"], "range": _near["range"]}
	_tip_done("talk")
	get_viewport().set_input_as_handled()

# ================= primeiros passos =================
func _build_tips() -> void:
	_tip_panel = PanelContainer.new()
	var st := Theme_.plate(0.95, 7)
	_tip_panel.add_theme_stylebox_override("panel", st)
	# abaixo do quadro de vida e mana (o pai não ocupa a tela toda: âncora no canto, posição fixa)
	_tip_panel.set_anchors_preset(Control.PRESET_TOP_LEFT)
	# pequena, abaixo do retrato (D203); some sozinha depois de TIP_SECS
	_tip_panel.offset_left = 10
	_tip_panel.offset_top = 82
	_tip_panel.custom_minimum_size = Vector2(220, 0)
	_tip_panel.visible = false
	add_child(_tip_panel)
	var v := VBoxContainer.new()
	_tip_panel.add_child(v)
	var h := HBoxContainer.new()
	v.add_child(h)
	_tip_count = Label.new()
	_tip_count.add_theme_font_size_override("font_size", 11)
	_tip_count.add_theme_color_override("font_color", Theme_.NACRE)
	_tip_count.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(_tip_count)
	var x := Button.new()
	x.text = "×"
	x.flat = true
	x.focus_mode = Control.FOCUS_NONE
	x.tooltip_text = "Fechar esta dica"
	x.pressed.connect(func(): _tip_done(_tip_cur))
	h.add_child(x)
	var off := Button.new()
	off.text = "sem dicas"
	off.flat = true
	off.focus_mode = Control.FOCUS_NONE
	off.add_theme_font_size_override("font_size", 10)
	off.tooltip_text = "Não mostrar mais as dicas de primeiros passos"
	off.pressed.connect(func():
		for t in TIPS:
			_tips_done[t[0]] = true
		_tip_done(_tip_cur))
	h.add_child(off)
	_tip_label = Label.new()
	_tip_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_tip_label.custom_minimum_size = Vector2(220, 0)
	_tip_label.add_theme_font_size_override("font_size", 12)
	v.add_child(_tip_label)

func _load_tips() -> void:
	var cf := ConfigFile.new()
	if cf.load(TIPS_FILE) == OK:
		for k in (cf.get_section_keys("feitas") if cf.has_section("feitas") else PackedStringArray()):
			_tips_done[k] = true

func _tip_done(id: String) -> void:
	if id == "" or (_tips_done.has(id) and id != _tip_cur):
		return
	_tips_done[id] = true
	var cf := ConfigFile.new()
	for k in _tips_done.keys():
		cf.set_value("feitas", k, true)
	cf.save(TIPS_FILE)
	if id == _tip_cur:
		_tip_cur = ""
		_tip_panel.visible = false
		_tip_wait = 2.5

func _tick_tips(delta: float) -> void:
	var w = main.world
	# o que o jogador já fez fecha a dica correspondente (mesmo antes de ela aparecer)
	if not w.me().is_empty():
		var p: Vector3 = w.my_pos()
		if _start_pos == Vector3.INF:
			_start_pos = p
		elif Vector2(p.x - _start_pos.x, p.z - _start_pos.z).length() > 4.0:
			_tip_done("move")
	if str(w.selected) != "":
		_tip_done("attack")
	if hud.inv_panel.visible:
		_tip_done("bag")
	if hud.sheet_panel.visible:
		_tip_done("sheet")
	if hud.journal_panel.visible:
		_tip_done("journal")
	if hud.map_panel and hud.map_panel.visible:
		_tip_done("map")
	if hud.npc_panel.visible:
		_tip_done("talk")
	if _tip_cur == "":
		_tip_wait -= delta
		if _tip_wait > 0.0:
			return
		var n := 0
		for t in TIPS:
			n += 1
			if not _tips_done.has(t[0]):
				_tip_cur = t[0]
				_tip_label.text = t[1]
				_tip_count.text = "PRIMEIROS PASSOS  %d/%d" % [n, TIPS.size()]
				_tip_age = 0.0
				break
	# some sozinha (D203): sem cobrir a tela para sempre se o jogador não fizer a ação
	if _tip_cur != "":
		_tip_age += delta
		if _tip_age > TIP_SECS:
			_tip_done(_tip_cur)
			return
	# some quando um painel grande está aberto
	var busy: bool = hud.npc_panel.visible or hud.inv_panel.visible or hud.sheet_panel.visible or hud.journal_panel.visible or main.menu_open()
	_tip_panel.visible = _tip_cur != "" and not busy

# ================= laço =================
func _process(delta: float) -> void:
	if main == null or not _ensure_world():
		_panel.visible = false
		_prompt.visible = false
		_tip_panel.visible = false
		return
	_acc += delta
	if _acc >= 0.25:
		_acc = 0.0
		var sig := str(main.journal).hash() + _tracked.hash()
		if sig != _journal_sig:
			_journal_sig = sig
			_rebuild_tracker()
			_refresh_marks()
		_target = _compute_target()
	_tick_3d(delta)
	_tick_prompt()
	_tick_tips(delta)

## Para o hud: a missão mudou (aceitou, avançou, entregou).
func refresh() -> void:
	_journal_sig = 0
	_acc = 1.0
