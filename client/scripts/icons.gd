extends RefCounted
## Ícones dos itens: pinturas de artistas (assets/ui/itens/<defId>.webp, montadas por tools/interface/montar_icones.py a
## partir de pacotes livres; autores e licenças em assets/ui/LICENCA.txt), uma por item, com o tom do material da faixa
## de nível. Nada é desenhado pelo jogo.
##
## Uso: Icons.texture(defId) devolve a textura na hora. O refino não muda o ícone (o selo "+N" é desenhado no canto pela
## célula, cell()). model() continua aqui: é a malha do item, usada no saque caído no chão (world.gd).

const Gear := preload("res://scripts/gear.gd")
const Skins := preload("res://scripts/skins.gd")
const Theme_ := preload("res://scripts/ui_theme.gd")
const DIR := "res://assets/ui/"
const WEAPONS := ["sword_1h", "sword_2h", "axe_1h", "axe_2h", "hammer_1h", "claw", "spear_2h", "staff_2h", "bow", "javelin", "wand", "scepter"]

static var _tex := {}        # caminho -> Texture2D
## Medições (vitrine --iconsheet e autoteste da bolsa): texturas lidas e o maior tempo de uma leitura.
static var stats := {"rendered": 0, "loaded": 0, "build_ms_max": 0.0, "build_ms_total": 0.0, "frame_ms_max": 0.0, "read_ms_max": 0.0}

# ---------------- API ----------------

static func _load(path: String) -> Texture2D:
	if _tex.has(path):
		return _tex[path]
	var t0 := Time.get_ticks_usec()
	var t: Texture2D = null
	if ResourceLoader.exists(path):
		# com mipmaps (a importação padrão não os faz): a pintura de 112 px desce limpa para 28, 44 ou 52 px
		var img := (load(path) as Texture2D).get_image()
		if img.is_compressed():
			img.decompress()
		img.generate_mipmaps()
		t = ImageTexture.create_from_image(img)
	_tex[path] = t
	var ms := (Time.get_ticks_usec() - t0) / 1000.0
	stats["read_ms_max"] = maxf(float(stats["read_ms_max"]), ms)
	return t

## A pintura do item; sem arquivo próprio (item novo em data/items.json), a silhueta do tipo.
static func texture(def_id: String) -> Texture2D:
	var path := DIR + "itens/%s.webp" % def_id
	var first := not _tex.has(path)
	var t := _load(path)
	if t == null:
		return silhouette(kind_of(def_id))
	if first:
		stats["rendered"] = int(stats["rendered"]) + 1
		stats["loaded"] = int(stats["loaded"]) + 1
	return t

static func is_ready(def_id: String) -> bool:
	return _tex.get(DIR + "itens/%s.webp" % def_id, null) != null

static func pending() -> int:
	return 0

## Aquecimento (tela Carregando): lê antes os ícones dos itens do personagem.
static func warm(ids: Array) -> void:
	for id in ids:
		if str(id) != "":
			texture(str(id))

## Esquece tudo da memória (a vitrine e o autoteste medem a primeira vez).
static func reset(_disk := false) -> void:
	_tex.clear()
	for k in stats.keys():
		stats[k] = 0 if stats[k] is int else 0.0

## Pintura avulsa da interface (moeda, bolsa, baú...): assets/ui/selos/<nome>.webp.
static func seal(name: String) -> Texture2D:
	return _load(DIR + "selos/%s.webp" % name)

## Tipo do item para a silhueta e para o enquadramento.
static func kind_of(def_id: String) -> String:
	var d: Dictionary = Skins.items.get(def_id, {})
	var fam := str(d.get("family", Skins.family_of(def_id)))
	var slot = d.get("slot", null)
	if Skins.ARMOR.has(fam):
		return Skins.armor_slot(fam)
	if fam in Skins.OFFHAND:
		return "offhand"
	if fam in ["ring", "amulet", "potion", "map", "quest"]:
		return fam
	if fam == "material":
		return "material"
	if str(d.get("kind", "")) == "weapon" or slot == "weapon" or fam in WEAPONS:
		return "weapon"
	return "material"

## Vaga vazia do boneco: a pintura do tipo em sépia translúcido.
static func silhouette(kind: String) -> Texture2D:
	var t := _load(DIR + "espacos/%s.webp" % kind)
	return t if t != null else _load(DIR + "espacos/material.webp")

# ---------------- a célula da interface ----------------

## Célula quadrada de um item: o ícone, a borda na cor da raridade (único: borda dupla com brilho), o selo "+N" do
## refino no canto de cima e a quantidade embaixo. É um Button (clique e botão direito como antes).
static func cell(def_id: String, defs: Dictionary, enh := 0, qty := 1, px := 52, missing := false) -> Button:
	var d: Dictionary = defs.get("items", {}).get(def_id, {})
	var rarity := str(d.get("rarity", "common"))
	var col := Color(defs.get("rarities", {}).get(rarity, {}).get("color", "#d9d4c7"))
	var b := Button.new()
	b.custom_minimum_size = Vector2(px, px)
	b.focus_mode = Control.FOCUS_NONE
	b.clip_contents = false
	for st in ["normal", "hover", "pressed", "disabled"]:
		b.add_theme_stylebox_override(st, Theme_.item_slot_style(col, rarity, st))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	var tr := TextureRect.new()
	tr.name = "Icon"
	tr.texture = texture(def_id) if def_id != "" else null
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.set_anchors_preset(Control.PRESET_FULL_RECT)
	tr.offset_left = 3
	tr.offset_top = 3
	tr.offset_right = -3
	tr.offset_bottom = -3
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if missing:
		tr.modulate = Color(1.0, 0.8, 0.78)
	tr.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	b.add_child(tr)
	if rarity == "unique":
		# borda dupla: o fio de dentro
		var inner := Panel.new()
		var sb := StyleBoxFlat.new()
		sb.draw_center = false
		sb.border_color = Color(col, 0.75)
		sb.set_border_width_all(1)
		sb.set_corner_radius_all(2)
		inner.add_theme_stylebox_override("panel", sb)
		inner.set_anchors_preset(Control.PRESET_FULL_RECT)
		inner.offset_left = 4
		inner.offset_top = 4
		inner.offset_right = -4
		inner.offset_bottom = -4
		inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(inner)
	if enh > 0:
		var l := Label.new()
		l.name = "Enh"
		l.text = "+%d" % enh
		l.add_theme_font_size_override("font_size", 11 if px < 60 else 13)
		l.add_theme_color_override("font_color", Color("#b6fff2") if enh >= 4 else Color("#fff0c0"))
		l.add_theme_color_override("font_outline_color", Theme_.SHADE)
		l.add_theme_constant_override("outline_size", 0)
		var bg := StyleBoxFlat.new()
		bg.bg_color = Color("#2f7d78") if enh >= 4 else Color("#96601c")
		bg.set_corner_radius_all(5)
		bg.content_margin_left = 2
		bg.content_margin_right = 2
		bg.content_margin_top = 0
		bg.content_margin_bottom = 0
		l.add_theme_stylebox_override("normal", bg)
		l.position = Vector2(2, 1)
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(l)
	if qty > 1:
		var q := Label.new()
		q.name = "Qty"
		q.text = str(qty)
		q.add_theme_font_size_override("font_size", 11)
		q.add_theme_color_override("font_color", Theme_.LIGHT)
		q.add_theme_color_override("font_outline_color", Theme_.SHADE)
		q.add_theme_constant_override("outline_size", 4)
		q.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		q.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
		q.grow_horizontal = Control.GROW_DIRECTION_BEGIN
		q.grow_vertical = Control.GROW_DIRECTION_BEGIN
		q.offset_right = -3
		q.offset_bottom = 0
		q.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(q)
	if missing:
		var m := Label.new()
		m.text = "!"
		m.add_theme_font_size_override("font_size", 13)
		m.add_theme_color_override("font_color", Color("#ff9a86"))
		m.add_theme_color_override("font_outline_color", Theme_.SHADE)
		m.add_theme_constant_override("outline_size", 4)
		m.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
		m.grow_vertical = Control.GROW_DIRECTION_BEGIN
		m.offset_left = 4
		m.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(m)
	return b

## Ícone pequeno num botão de texto (loja, ferreiro, depósito, troca): o mesmo ícone, até 28 px.
static func on_button(b: Button, def_id: String, px := 28) -> void:
	b.icon = texture(def_id)
	b.expand_icon = false
	b.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	b.add_theme_constant_override("icon_max_width", px)
