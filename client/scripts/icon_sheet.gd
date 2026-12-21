extends Node
## Folha de contato dos ícones (D192, etapa 3): --iconsheet=pasta faz os ícones dos 262 itens do zero (sem o cache em
## disco), mede o tempo (total, montagem por ícone e leitura) e salva folhas com as células da interface (borda da
## raridade, selo do refino): icones_armas, icones_armaduras, icones_outros e icones_celulas. Sai com 0 (1 se faltar
## algum ícone).

const Icons := preload("res://scripts/icons.gd")
const Skins := preload("res://scripts/skins.gd")
const Theme_ := preload("res://scripts/ui_theme.gd")

const COLS := ["t1", "t5", "t9", "t13", "t17", "t20", "t21", "t25"]
const WEAPONS := ["sword_1h", "sword_2h", "axe_1h", "axe_2h", "hammer_1h", "claw", "spear_2h", "staff_2h", "bow", "javelin", "wand", "scepter"]
const ARMORS := ["heavy_helm", "heavy_armor", "heavy_gloves", "heavy_boots", "light_hood", "light_armor", "light_gloves", "light_boots", "robe_circlet", "robe", "robe_gloves", "robe_sandals"]
const OFFHANDS := ["shield", "light_shield", "focus", "quiver", "ring", "amulet"]
const EXTRA := {"axe_1h": "axe_1h_t5_u", "ring": "ring_furrow", "amulet": "amulet_second_toll"}
const CELL := 68

var out_dir := ""
var defs := {}
var _t0 := 0
var _phase := "wait"
var _pages := []
var _ids := []

func start(dir: String) -> void:
	out_dir = dir
	DirAccess.make_dir_recursive_absolute(out_dir)
	var f := FileAccess.open(ProjectSettings.globalize_path("res://").path_join("../data/items.json"), FileAccess.READ)
	defs = JSON.parse_string(f.get_as_text())
	Skins.set_items(defs["items"])
	RenderingServer.set_default_clear_color(Color("#1b1714"))
	Engine.max_fps = 0
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	OS.low_processor_usage_mode = false
	Icons.reset(true)
	Icons.use_disk = false
	Icons.per_frame = 8
	_ids = defs["items"].keys()
	_build_pages()
	print("[iconsheet] %d itens; fazendo os ícones..." % _ids.size())
	_t0 = Time.get_ticks_msec()
	for id in _ids:
		Icons.texture(str(id))
	_phase = "icons"

func _process(_dt: float) -> void:
	match _phase:
		"icons":
			if Icons.pending() > 0:
				return
			var ms := Time.get_ticks_msec() - _t0
			var st: Dictionary = Icons.stats
			var n := int(st["rendered"])
			print("[iconsheet] %d ícones em %d ms (%.1f ms por ícone, parede); montagem: média %.2f ms, máx %.2f ms; leitura máx %.2f ms; trabalho por quadro máx %.2f ms" % [
				n, ms, float(ms) / maxf(1.0, n), float(st["build_ms_total"]) / maxf(1.0, n), float(st["build_ms_max"]), float(st["read_ms_max"]), float(st["frame_ms_max"])])
			var missing := []
			for id in _ids:
				if not Icons.is_ready(str(id)):
					missing.append(id)
			if not missing.is_empty() or n != _ids.size():
				print("[iconsheet] FALTOU: %s" % str(missing))
			_phase = "draw"
			_frames = 0
		"draw":
			_frames += 1
			if _frames < 3:
				return
			for p in _pages:
				var vp: SubViewport = p[0]
				var img := vp.get_texture().get_image()
				img.save_png(out_dir.path_join(p[1] + ".png"))
				print("[iconsheet] salvou %s.png (%dx%d)" % [p[1], img.get_width(), img.get_height()])
			_phase = "done"
			get_tree().quit(0 if Icons.stats["rendered"] == _ids.size() else 1)

var _frames := 0

func _page(name: String, size: Vector2i) -> Control:
	var vp := SubViewport.new()
	vp.size = size
	vp.transparent_bg = false
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(vp)
	var bg := ColorRect.new()
	bg.color = Theme_.BG
	bg.size = Vector2(size)
	vp.add_child(bg)
	var root := Control.new()
	root.size = Vector2(size)
	vp.add_child(root)
	_pages.append([vp, name])
	return root

func _label(parent: Control, text: String, pos: Vector2, sz := 13, col := Theme_.TEXT, w := 0.0) -> Label:
	var l := Label.new()
	l.text = text
	l.position = pos
	l.add_theme_font_size_override("font_size", sz)
	l.add_theme_color_override("font_color", col)
	if w > 0.0:
		l.custom_minimum_size = Vector2(w, 0)
		l.size = Vector2(w, 0)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(l)
	return l

func _cell(parent: Control, id: String, pos: Vector2, enh := 0, qty := 1, px := CELL, missing := false) -> void:
	var c := Icons.cell(id, defs, enh, qty, px, missing)
	c.position = pos
	c.size = Vector2(px, px)
	parent.add_child(c)

## Uma grade de famílias (linhas) × faixas (colunas), com a especial da família na última coluna.
func _grid(name: String, title: String, fams: Array) -> void:
	var lw := 240.0
	var gap := 10.0
	var w := int(lw + (COLS.size() + 1) * (CELL + gap) + 20)
	var h := int(60 + fams.size() * (CELL + gap) + 10)
	var root := _page(name, Vector2i(w, h))
	_label(root, title, Vector2(10, 6), 18, Theme_.AMBER)
	for j in COLS.size() + 1:
		var t := "única" if j < COLS.size() and COLS[j] == "t20" else ("faixa " + str(COLS[j]).substr(1) if j < COLS.size() else "especial")
		_label(root, t, Vector2(lw + j * (CELL + gap), 34), 12, Theme_.MUTED, CELL)
	for i in fams.size():
		var fam: String = fams[i]
		var y := 56 + i * (CELL + gap)
		_label(root, str(defs["families"].get(fam, fam)), Vector2(10, y + CELL * 0.5 - 18), 13, Theme_.TEXT, lw - 16)
		for j in COLS.size():
			var id := "%s_%s" % [fam, COLS[j]]
			if defs["items"].has(id):
				_cell(root, id, Vector2(lw + j * (CELL + gap), y))
		if EXTRA.has(fam):
			_cell(root, EXTRA[fam], Vector2(lw + COLS.size() * (CELL + gap), y))

func _build_pages() -> void:
	_grid("icones_armas", "Armas: faixas 1 a 25, únicas do Custódio (nível 20) e a especial", WEAPONS)
	_grid("icones_armaduras", "Armaduras: pesada, leve e mágica (cabeça, corpo, mãos, pés)", ARMORS)
	_grid("icones_maos_joias", "Mão secundária e joias", OFFHANDS)
	# tônicos, materiais, itens de missão e mapa: com o nome embaixo
	var misc := []
	for id in defs["items"].keys():
		var k := str(defs["items"][id].get("kind", ""))
		if k in ["consumable", "material", "map"]:
			misc.append(id)
	var per_row := 7
	var cw := 120.0
	var rows := ceili(misc.size() / float(per_row))
	var root := _page("icones_outros", Vector2i(int(20 + per_row * cw), 50 + rows * (CELL + 48)))
	_label(root, "Tônicos, materiais, itens de missão e mapa", Vector2(10, 6), 18, Theme_.AMBER)
	for i in misc.size():
		var x := 10 + (i % per_row) * cw
		var y := 44 + (i / per_row) * (CELL + 48)
		_cell(root, misc[i], Vector2(x + (cw - CELL) * 0.5, y), 0, 5 if str(misc[i]).begins_with("potion") or str(misc[i]).begins_with("mat_") else 1)
		_label(root, str(defs["items"][misc[i]]["name"]), Vector2(x, y + CELL + 2), 11, Theme_.MUTED, cw - 6)
	# células da interface: tamanhos do jogo (bolsa 52, boneco 56), refino, quantidade, requisitos e raridades
	var r2 := _page("icones_celulas", Vector2i(760, 330))
	_label(r2, "Células da interface: raridade (comum, incomum, raro, único), refino +N, quantidade e requisitos", Vector2(10, 6), 14, Theme_.AMBER)
	var sample := [["sword_1h_t9", 0], ["sword_1h_t9", 3], ["sword_1h_t9", 6], ["axe_1h_t5_u", 0], ["scepter_t17", 2], ["staff_2h_t20", 5], ["heavy_armor_t20", 0], ["ring_furrow", 0], ["amulet_second_toll", 0], ["light_hood_t25", 4]]
	for i in sample.size():
		_cell(r2, sample[i][0], Vector2(10 + i * 72, 40), int(sample[i][1]), 1, 52)
		_cell(r2, sample[i][0], Vector2(10 + i * 72, 110), int(sample[i][1]), 1, 64)
	_cell(r2, "potion_hp_s", Vector2(10, 200), 0, 12, 52)
	_cell(r2, "mat_refine", Vector2(82, 200), 0, 3, 52)
	_cell(r2, "bow_t25", Vector2(154, 200), 0, 1, 52, true)
	_cell(r2, "qi_slag_core", Vector2(226, 200), 0, 1, 52)
	_label(r2, "52 px (bolsa) e 64 px; tônico ×12, pó ×3, arco sem requisito (!), item de missão", Vector2(300, 216), 12, Theme_.MUTED)
	# silhuetas provisórias
	var kinds := ["weapon", "offhand", "head", "body", "hands", "feet", "ring", "amulet", "potion", "material", "quest", "map"]
	for i in kinds.size():
		var tr := TextureRect.new()
		tr.texture = ImageTexture.create_from_image(Icons.silhouette(kinds[i]))
		tr.position = Vector2(10 + i * 60, 266)
		tr.size = Vector2(52, 52)
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		var bg := Panel.new()
		bg.add_theme_stylebox_override("panel", Theme_.item_slot_style(Color("#5a4a36"), "common"))
		bg.position = tr.position
		bg.size = tr.size
		r2.add_child(bg)
		r2.add_child(tr)
