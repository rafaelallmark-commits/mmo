extends PanelContainer
## Painel de mestre (D194): F10 abre e fecha. Só contas da equipe — o servidor confere o papel em cada
## pedido; quem não é da equipe recebe a recusa e o painel fecha. Travas liga/desliga (vida, mana, recarga,
## invisível), velocidade, curar, limpar, matar o alvo, nível, ouro, item com busca, ir para mapa, ir até /
## puxar jogador e criar monstros. Os selos das travas ligadas ficam num rótulo pequeno no alto da tela.

const Theme_ = preload("res://scripts/ui_theme.gd")
const TOGGLES := [["god", "god", "Vida travada"], ["mana", "mana_inf", "Mana infinita"], ["cd", "sem_recarga", "Sem recarga"], ["invis", "invisivel", "Invisível"]]

var main
var hud
var seals: Label           # selos no alto da tela (fica visível com o painel fechado)
var _toggle_btn := {}      # chave do estado -> Button
var _state := {}
var _speed: SpinBox
var _level: SpinBox
var _gold: SpinBox
var _item_search: LineEdit
var _item_list: ItemList
var _item_qty: SpinBox
var _map_opt: OptionButton
var _player: LineEdit
var _mon_opt: OptionButton
var _mon_qty: SpinBox
var _status: Label

func build(h, root: Control) -> void:
	hud = h
	main = h.main
	root.add_child(self)
	seals = Label.new()
	seals.set_anchors_preset(Control.PRESET_CENTER_TOP)
	seals.offset_top = 34
	seals.offset_left = -300
	seals.offset_right = 300
	seals.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	Theme_.on_world(seals, Color("#bfe3ff"), 5)
	seals.add_theme_font_size_override("font_size", 13)
	seals.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(seals)

func _ready() -> void:
	add_theme_stylebox_override("panel", Theme_.panel_style(0.97))
	set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	offset_left = -440.0
	offset_right = -16.0
	offset_top = -230.0
	offset_bottom = 260.0  # entre o minimapa e os orbes; dá para arrastar (D233)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	add_child(v)
	var top := HBoxContainer.new()
	v.add_child(top)
	var title := Label.new()
	title.text = "Painel de mestre"
	title.add_theme_color_override("font_color", Theme_.AMBER)
	title.add_theme_font_size_override("font_size", 18)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(title)
	var close := Button.new()
	close.text = "Fechar (F10)"
	close.focus_mode = Control.FOCUS_NONE
	close.pressed.connect(func(): visible = false)
	top.add_child(close)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(scroll)
	var body := VBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 6)
	scroll.add_child(body)

	_section(body, "Travas (liga/desliga)")
	var mb := Button.new()
	mb.text = "Modo mestre (tudo ligado / desligado)"
	mb.focus_mode = Control.FOCUS_NONE
	mb.pressed.connect(func(): _send({"cmd": "master"}))
	body.add_child(mb)
	var grid := GridContainer.new()
	grid.columns = 2
	body.add_child(grid)
	for t in TOGGLES:
		var b := Button.new()
		b.toggle_mode = true
		b.text = t[2]
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.focus_mode = Control.FOCUS_NONE
		b.toggled.connect(func(on: bool): _send({"cmd": t[1], "on": on}))
		grid.add_child(b)
		_toggle_btn[t[0]] = b
	_speed = _spin(1, 3, 0.5, 1)
	_row(body, "Velocidade ×", _speed, "Aplicar", func(): _send({"cmd": "velocidade", "value": _speed.value}))

	_section(body, "Ações rápidas")
	var acts := HBoxContainer.new()
	body.add_child(acts)
	for a in [["Curar", "curar"], ["Limpar efeitos", "limpar"], ["Matar alvo", "matar"]]:
		var b := _btn(a[0])
		var cmd: String = a[1]
		b.pressed.connect(func(): _send(_with_target({"cmd": cmd})))
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		acts.add_child(b)

	var on_btn := _btn("Quem está on-line")
	on_btn.pressed.connect(func(): _send({"cmd": "online"}))
	body.add_child(on_btn)

	_section(body, "Personagem")
	_level = _spin(1, 99, 1, 10)
	_row(body, "Nível", _level, "Definir", func(): _send({"cmd": "xp", "level": int(_level.value)}, "Nível ajustado."))
	_gold = _spin(100, 1000000, 100, 10000)
	_row(body, "Ouro", _gold, "Dar", func(): _send({"cmd": "gold", "amount": int(_gold.value)}, "Ouro entregue."))

	_section(body, "Item (busque pelo nome)")
	_item_search = LineEdit.new()
	_item_search.placeholder_text = "ex.: poção, espada, anel..."
	_item_search.text_changed.connect(func(_t): _fill_items())
	body.add_child(_item_search)
	_item_list = ItemList.new()
	_item_list.custom_minimum_size = Vector2(0, 120)
	body.add_child(_item_list)
	_item_qty = _spin(1, 999, 1, 1)
	_row(body, "Quantidade", _item_qty, "Dar item", _give_item)

	_section(body, "Viagem")
	_map_opt = OptionButton.new()
	_map_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_row(body, "Mapa", _map_opt, "Ir", func():
		if _map_opt.selected >= 0:
			_send({"cmd": "teleport", "mapId": str(_map_opt.get_item_metadata(_map_opt.selected))}))
	_player = LineEdit.new()
	_player.placeholder_text = "nome do jogador"
	_player.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var pr := HBoxContainer.new()
	body.add_child(pr)
	pr.add_child(_player)
	var go := _btn("Ir até")
	go.pressed.connect(func(): _send({"cmd": "ir_jogador", "name": _player.text.strip_edges()}))
	pr.add_child(go)
	var pull := _btn("Puxar")
	pull.pressed.connect(func(): _send({"cmd": "puxar", "name": _player.text.strip_edges()}))
	pr.add_child(pull)

	_section(body, "Monstros")
	_mon_opt = OptionButton.new()
	_mon_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_child(_mon_opt)
	_mon_qty = _spin(1, 10, 1, 1)
	_row(body, "Quantos", _mon_qty, "Criar perto", func():
		if _mon_opt.selected >= 0:
			_send({"cmd": "monstro", "id": str(_mon_opt.get_item_metadata(_mon_opt.selected)), "qty": int(_mon_qty.value)}))

	_status = Label.new()
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.add_theme_color_override("font_color", Theme_.MUTED)
	v.add_child(_status)
	visible = false

func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey) or not event.pressed or event.echo:
		return
	if (event as InputEventKey).physical_keycode != KEY_F10:
		return
	if main and main.typing():
		return
	get_viewport().set_input_as_handled()
	if visible:
		visible = false
	else:
		open()

func open() -> void:
	# pergunta o estado: a recusa (conta fora da equipe) fecha o painel
	Net.request("gm", {"cmd": "gm_state"}, func(r):
		if not r.get("ok", false):
			visible = false
			hud.error(str(r.get("reason", "Painel de mestre só para a equipe.")))
			return
		_fill_lists()
		_apply_state(r.get("gm", {}))
		visible = true)

func _fill_lists() -> void:
	var defs: Dictionary = main.defs if main else {}
	if _map_opt.item_count == 0:
		var maps: Dictionary = defs.get("maps", {})
		var ids := maps.keys()
		ids.sort()
		for id in ids:
			_map_opt.add_item("%s (%s)" % [str(maps[id].get("name", id)), id])
			_map_opt.set_item_metadata(_map_opt.item_count - 1, id)
	if _mon_opt.item_count == 0:
		var mons: Dictionary = defs.get("monsters", {})
		var mids := mons.keys()
		mids.sort_custom(func(a, b): return int(mons[a].get("level", 0)) < int(mons[b].get("level", 0)))
		for id in mids:
			_mon_opt.add_item("Nv %d · %s" % [int(mons[id].get("level", 0)), str(mons[id].get("name", id))])
			_mon_opt.set_item_metadata(_mon_opt.item_count - 1, id)
	_fill_items()

func _fill_items() -> void:
	_item_list.clear()
	var items: Dictionary = main.defs.get("items", {}) if main else {}
	var q := _item_search.text.strip_edges().to_lower()
	var n := 0
	for id in items:
		var nm := str(items[id].get("name", id))
		if q != "" and nm.to_lower().find(q) < 0 and str(id).find(q) < 0:
			continue
		_item_list.add_item("%s  ·  %s" % [nm, id])
		_item_list.set_item_metadata(_item_list.item_count - 1, id)
		n += 1
		if n >= 60:
			break

func _give_item() -> void:
	var sel := _item_list.get_selected_items()
	if sel.is_empty():
		hud.error("Escolha um item na lista.")
		return
	_send({"cmd": "give", "defId": str(_item_list.get_item_metadata(sel[0])), "qty": int(_item_qty.value)}, "Item entregue.")

func _with_target(p: Dictionary) -> Dictionary:
	if main and main.world and str(main.world.get("selected")) != "":
		p["target"] = str(main.world.get("selected"))
	return p

func _send(payload: Dictionary, ok_text := "") -> void:
	Net.request("gm", payload, func(r):
		if not r.get("ok", false):
			hud.error(str(r.get("reason", "Recusado.")))
			_status.text = str(r.get("reason", ""))
			if r.has("gm") or _state.size():
				_apply_state(_state)  # desfaz o botão que mudou sem efeito
			return
		var txt := str(r.get("message", ok_text))
		if txt != "":
			hud.system(txt)
			_status.text = txt
		if r.has("gm"):
			_apply_state(r["gm"]))

## Estado das travas: botões e selos no alto da tela.
func _apply_state(st: Dictionary) -> void:
	_state = st
	var parts: Array[String] = []
	for t in TOGGLES:
		var on := bool(st.get(t[0], false))
		_toggle_btn[t[0]].set_pressed_no_signal(on)
		if on:
			parts.append(t[2])
	var sp := float(st.get("speed", 1))
	if sp > 1.0:
		parts.append("Velocidade ×%s" % str(sp))
	_speed.set_value_no_signal(sp)
	seals.text = "" if parts.is_empty() else "MESTRE · " + " · ".join(parts)

func _section(parent: Control, text: String) -> void:
	var l := Label.new()
	l.text = text
	l.add_theme_color_override("font_color", Theme_.NACRE)
	l.add_theme_font_size_override("font_size", 14)
	parent.add_child(l)

func _btn(text: String) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	return b

func _spin(lo: float, hi: float, step: float, val: float) -> SpinBox:
	var s := SpinBox.new()
	s.min_value = lo
	s.max_value = hi
	s.step = step
	s.value = val
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return s

func _row(parent: Control, label: String, field: Control, btn_text: String, cb: Callable) -> void:
	var h := HBoxContainer.new()
	parent.add_child(h)
	var l := Label.new()
	l.text = label
	l.custom_minimum_size = Vector2(90, 0)
	h.add_child(l)
	h.add_child(field)
	var b := _btn(btn_text)
	b.pressed.connect(cb)
	h.add_child(b)
