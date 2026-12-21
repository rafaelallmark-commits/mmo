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

# ---------------- molduras das telas de personagem (seleção e criação) ----------------
const GOLD := Color("#d9b26a")
const BRONZE := Color("#8a6436")

## Moldura externa: fundo de fuligem quase opaco, borda de bronze de 2 px e sombra larga.
static func frame_style() -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = Color("#120e0b", 0.9)
	s.border_color = BRONZE
	s.set_border_width_all(2)
	s.set_corner_radius_all(3)
	s.set_content_margin_all(4)
	s.shadow_color = Color(0, 0, 0, 0.6)
	s.shadow_size = 12
	return s

## Fio dourado de dentro da moldura (a segunda linha da borda dupla).
static func frame_inner_style() -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = Color("#1e1712", 0.55)
	s.border_color = Color(GOLD, 0.35)
	s.set_border_width_all(1)
	s.set_corner_radius_all(2)
	s.set_content_margin_all(12)
	return s

## Cartão de escolha (classe ou personagem): faixa de cor à esquerda; o escolhido ganha borda dourada e brilho.
static func card_style(_accent: Color, selected: bool, hover: bool) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	var base := Color("#2a2119") if not selected else Color("#4a321d")
	s.bg_color = base.lightened(0.08) if hover else base
	s.border_color = GOLD if selected else (Color(GOLD, 0.6) if hover else Color("#4d3d2b"))
	s.set_border_width_all(1)
	s.border_width_left = 5
	s.set_corner_radius_all(3)
	s.content_margin_left = 14
	s.content_margin_right = 8
	s.content_margin_top = 5
	s.content_margin_bottom = 5
	if selected:
		s.shadow_color = Color(GOLD, 0.35)
		s.shadow_size = 6
	else:
		s.shadow_color = Color(0, 0, 0, 0.4)
		s.shadow_size = 2
	return s

## Botão grande dourado (Jogar, Criar personagem).
static func big_button_style(hover: bool) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = Color("#9c4a22").lightened(0.12 if hover else 0.0)
	s.border_color = Color("#ffd58a") if hover else GOLD
	s.set_border_width_all(2)
	s.set_corner_radius_all(4)
	s.set_content_margin_all(10)
	s.shadow_color = Color("#ff9a3a", 0.45 if hover else 0.25)
	s.shadow_size = 8
	return s
