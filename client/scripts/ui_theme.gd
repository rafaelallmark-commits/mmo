extends RefCounted
## Paleta da interface: cinza de fuligem com destaques âmbar e nácar.

const BG := Color("#1b1714")
const PANEL := Color("#231e1a")
const BORDER := Color("#5a4a36")
const AMBER := Color("#e3a548")
const NACRE := Color("#9fd3d1")
const TEXT := Color("#e8e1d3")
const MUTED := Color("#9a927f")
const RED := Color("#ff5a4f")
const GREEN := Color("#6fd06a")
const HP := Color("#c4413a")
const MP := Color("#3f7fd0")
const XP := Color("#d8b24a")

static func panel_style(alpha := 0.94) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = Color(PANEL, alpha)
	s.border_color = BORDER
	s.set_border_width_all(1)
	s.set_corner_radius_all(4)
	s.set_content_margin_all(12)
	return s

static func bar_style(c: Color) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = c
	s.set_corner_radius_all(2)
	return s

static func bar_bg() -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = Color("#0e0c0a")
	s.border_color = BORDER
	s.set_border_width_all(1)
	s.set_corner_radius_all(2)
	return s

static func button_style(primary: bool, hover: bool) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	var base := Color("#b5562c") if primary else Color("#3a302a")
	s.bg_color = base.lightened(0.12) if hover else base
	s.border_color = Color("#e3a548") if (primary or hover) else BORDER
	s.set_border_width_all(1)
	s.set_corner_radius_all(6)
	s.set_content_margin_all(8)
	s.shadow_color = Color(0, 0, 0, 0.35)
	s.shadow_size = 3
	return s

## Foco do teclado (D190): só o contorno âmbar de 2 px por cima do botão, sem fundo — diferente do realce do mouse.
static func focus_style() -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.draw_center = false
	s.border_color = Color("#ffcf7a")
	s.set_border_width_all(2)
	s.set_corner_radius_all(6)
	s.set_expand_margin_all(2)
	return s

## Moldura da célula de item (D192, etapa 3): fundo escuro e borda na cor da raridade; o comum fica discreto, o único
## ganha borda mais grossa e brilho (a borda de dentro é um fio à parte, Icons.cell). state: normal, hover, pressed,
## disabled.
static func item_slot_style(col: Color, rarity: String, state := "normal") -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = Color("#2a231d") if state != "hover" else Color("#3a3027")
	if state == "pressed":
		s.bg_color = Color("#45382c")
	if state == "disabled":
		s.bg_color = Color("#2a231d", 0.6)
	var a := 0.55 if rarity == "common" else 0.95
	s.border_color = Color(col, a if state != "hover" else 1.0)
	s.set_border_width_all(2 if rarity != "unique" else 2)
	s.set_corner_radius_all(4)
	s.set_content_margin_all(0)
	if rarity == "unique":
		s.shadow_color = Color(col, 0.55 if state != "hover" else 0.8)
		s.shadow_size = 5
	elif rarity == "rare" or rarity == "uncommon":
		s.shadow_color = Color(col, 0.18)
		s.shadow_size = 2
	return s
