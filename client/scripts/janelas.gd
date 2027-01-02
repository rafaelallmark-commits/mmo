extends Node
## Janelas que se arrastam (D233): todo painel do grupo "janela" se move pelo mouse, segurando qualquer parte vazia dele (o
## título, a moldura, um texto); botões, campos, listas e itens continuam funcionando como sempre. A posição fica
## guardada (seção [janelas] das opções) e a janela nunca sai da tela: se não cabe, encolhe.

const GRUPO := &"janela"
const ARQUIVO := "user://opcoes.cfg"

var _pega: Control = null     # janela sendo arrastada
var _de := Vector2.ZERO       # posição dela quando o botão desceu
var _mouse := Vector2.ZERO
var _arrastou := false

## Põe o painel no grupo; com nome, a posição escolhida pelo jogador fica guardada.
static func registra(p: Control, nome := "") -> void:
	p.add_to_group(GRUPO)
	p.mouse_default_cursor_shape = Control.CURSOR_MOVE
	if nome == "":
		return
	p.set_meta("janela", nome)
	var cfg := ConfigFile.new()
	if cfg.load(ARQUIVO) == OK and cfg.has_section_key("janelas", nome):
		var v = cfg.get_value("janelas", nome)
		if v is Vector2:
			p.set_meta("movida", v)

func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			var w := _janela_em(get_viewport().gui_get_hovered_control())
			if w == null:
				return
			_pega = w
			_de = w.position
			_mouse = event.position
			_arrastou = false
		elif _pega != null:
			if _arrastou and is_instance_valid(_pega):
				_guarda(_pega)
			_pega = null
	elif event is InputEventMouseMotion and _pega != null:
		if not is_instance_valid(_pega) or not _pega.is_visible_in_tree():
			_pega = null
			return
		var d: Vector2 = event.position - _mouse
		if not _arrastou and d.length() < 4.0:
			return
		_arrastou = true
		_pega.set_meta("movida", _de + d)
		_cabe(_pega)
		_pega.set_meta("movida", _pega.position)
		get_viewport().set_input_as_handled()

func _process(_delta: float) -> void:
	for w in get_tree().get_nodes_in_group(GRUPO):
		if (w as Control).is_visible_in_tree():
			_cabe(w)

## Janela debaixo do mouse, se o ponto é uma parte vazia dela.
func _janela_em(c: Control) -> Control:
	while c != null:
		if c.is_in_group(GRUPO):
			return c
		if c is BaseButton or c is LineEdit or c is TextEdit or c is Range or c is ItemList or c is Tree or c is TabBar \
				or not c.gui_input.get_connections().is_empty():
			return null
		c = c.get_parent() as Control
	return null

## Põe a janela onde o jogador deixou (se mexeu nela) e dentro da tela, encolhendo a que não cabe.
func _cabe(w: Control) -> void:
	var tela := get_viewport().get_visible_rect().size
	if w.size.x <= 0.0 or w.size.y <= 0.0:
		return
	var k := minf(1.0, minf((tela.x - 16.0) / w.size.x, (tela.y - 16.0) / w.size.y))
	if absf(w.scale.x - k) > 0.001:
		w.scale = Vector2(k, k)
	var pos: Vector2 = w.get_meta("movida", w.position)
	pos = pos.clamp(Vector2(8, 8), (tela - w.size * k - Vector2(8, 8)).max(Vector2(8, 8)))
	if not pos.is_equal_approx(w.position):
		w.position = pos

func _guarda(w: Control) -> void:
	if not w.has_meta("janela"):
		return
	var cfg := ConfigFile.new()
	cfg.load(ARQUIVO)
	cfg.set_value("janelas", str(w.get_meta("janela")), w.position)
	cfg.save(ARQUIVO)
