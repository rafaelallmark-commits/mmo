extends RefCounted
## Desenhos procedurais pequenos (D197): ícones das habilidades na barra (pelo tipo do efeito e do dano) e os
## selos dos NPCs no mundo (loja, ferreiro, mestre, depósito, armeiro). Nada vem de arquivo de arte: cada imagem
## é desenhada pixel a pixel uma vez (64 × 64) e guardada em cache.

const SIZE := 64
static var _cache := {}

## Fundo do ícone pela classe (cada classe tem a sua cor; o dano sagrado e o fogo puxam para ouro e brasa).
const CLASS_COLORS := {
	"breaker": Color("#8e3424"), "bastion": Color("#2f6a6a"), "pikeman": Color("#36557f"), "warden": Color("#3d6b34"),
	"dawnshield": Color("#a77a1e"), "windwalker": Color("#2e7f8f"), "veilsinger": Color("#5b3f9a"), "emberweaver": Color("#b0461c"),
}

## Desenho de cada habilidade (por id); quem não está aqui usa o tipo do efeito (GLYPH_BY_KIND).
const GLYPH_BY_ID := {
	"deep_cut": "sword", "momentum": "buff", "rupture": "wave", "gravel_carapace": "shield", "seismic_rift": "crack",
	"bottomless_cut": "sword", "dynamic_plate": "buff", "pull_pulse": "pull", "field_reinforcement": "shield",
	"locked_gear": "gear", "living_bastille": "taunt", "bronze_toll": "bell", "long_thrust": "spear", "split_line": "spear",
	"moat_charge": "dash", "firm_haft": "buff", "pike_wall": "wave", "moat_wheel": "whirl", "trail_mark": "target",
	"passage_arrow": "arrow", "thorn_rain": "rain", "recoil_step": "dash", "spinal_shot": "arrow", "bell_arrow": "arrow",
	"solar_cut": "sword", "dawn_guard": "sun", "oath": "shield", "noon_blade": "burst", "daybreak": "sun",
	"dawn_sentence": "sword", "return_throw": "spear", "side_step": "dash", "tailwind": "wind", "cutting_gust": "wave",
	"eye_of_storm": "whirl", "ash_whirl": "whirl", "sustain_chant": "heal", "shared_light": "heal", "veil_seal": "shield",
	"clear_note": "note", "renewal_choir": "rise", "vigil_chant": "note", "glass_spark": "spark", "ember_ground": "flame",
	"soot_circle": "ring", "heat_veil": "shield", "furnace_heart": "flame", "incandescent_thread": "bolt",
}
const GLYPH_BY_KIND := {
	"strike": "sword", "cone_strike": "wave", "line_strike": "spear", "aoe_strike": "burst", "aoe_spell": "burst",
	"ground_aoe": "rain", "delayed_aoe": "flame", "aura_damage": "whirl", "spell": "spark", "party_buff": "buff",
	"buff_self": "buff", "shield_self": "shield", "shield_ally": "shield", "guard_ally": "shield", "heal": "heal",
	"party_heal": "heal", "resurrect": "rise", "dash": "dash", "charge": "dash", "pull": "pull", "taunt_area": "taunt",
	"debuff": "target",
}

static func skill_color(s: Dictionary) -> Color:
	return CLASS_COLORS.get(str(s.get("classId", "")), Color("#6b5a3e"))

static func glyph_of(skill_id: String, s: Dictionary) -> String:
	if GLYPH_BY_ID.has(skill_id):
		return GLYPH_BY_ID[skill_id]
	return GLYPH_BY_KIND.get(str(s.get("effect", {}).get("kind", "")), "spark")

## Ícone da habilidade (D215): moldura de bronze com brilho, fundo na cor da classe (claro no meio, escuro nas
## bordas) e o desenho do golpe em creme com contorno escuro e sombra. Feito uma vez por habilidade e guardado.
static func skill_texture(skill_id: String, s: Dictionary) -> ImageTexture:
	var key := "skill:" + skill_id
	if _cache.has(key):
		return _cache[key]
	var img := Image.create(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var base := skill_color(s)
	# moldura: fio escuro por fora, bronze em degradê (claro em cima), fio escuro por dentro
	_rect_round(img, Color("#120c08"), 0)
	var mb := _mask(2)
	var mi := _mask(6)
	var mf := _mask(8)
	var c := Vector2(32, 26)
	for y in SIZE:
		for x in SIZE:
			var px := img.get_pixel(x, y)
			if px.a <= 0.0:
				continue
			var tt := float(y) / float(SIZE)
			var br := Color("#f3c97c").lerp(Color("#6a4218"), tt)
			if x < 12 or y < 12:
				br = br.lightened(0.08)
			px = px.lerp(Color(br, px.a), mb.get_pixel(x, y).a)
			px = px.lerp(Color("#1a110b", px.a), mi.get_pixel(x, y).a)
			var fa := mf.get_pixel(x, y).a
			if fa > 0.0:
				var d := clampf(Vector2(x + 0.5, y + 0.5).distance_to(c) / 34.0, 0.0, 1.0)
				var col := base.lightened(0.3).lerp(base.darkened(0.62), d * d * 0.9 + d * 0.1)
				if y < 24:
					col = col.lerp(Color.WHITE, 0.14 * (1.0 - float(y - 8) / 16.0))
				px = px.lerp(Color(col, px.a), fa)
			img.set_pixel(x, y, px)
	# desenho: camada à parte (alfa), depois sombra, contorno e preenchimento em degradê
	var g := Image.create(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	g.fill(Color(0, 0, 0, 0))
	_draw_glyph(g, glyph_of(skill_id, s))
	var top := Color("#fff8e6")
	var bot := Color("#f2c97a")
	if str(s.get("effect", {}).get("damageType", "")) == "sacred":
		bot = Color("#ffd75e")
	for y in range(6, SIZE - 6):
		for x in range(6, SIZE - 6):
			var fa := mf.get_pixel(x, y).a
			if fa <= 0.0:
				continue
			var ga := g.get_pixel(x, y).a
			var o := 0.0  # contorno: o maior alfa ao redor (2 px)
			var sh := 0.0
			for dy in range(-2, 3):
				for dx in range(-2, 3):
					var xx := x + dx
					var yy := y + dy
					if xx >= 0 and yy >= 0 and xx < SIZE and yy < SIZE and absi(dx) + absi(dy) <= 3:
						o = maxf(o, g.get_pixel(xx, yy).a)
			if x >= 3 and y >= 3:
				sh = g.get_pixel(x - 3, y - 3).a
			var p := img.get_pixel(x, y)
			if sh > 0.0:
				p = p.lerp(Color(0, 0, 0, 1), 0.45 * sh)
			if o > 0.0:
				p = p.lerp(Color("#1a0f08"), 0.9 * o)
			if ga > 0.0:
				var fill := top.lerp(bot, float(y - 8) / 48.0)
				p = p.lerp(Color(fill, 1.0), ga)
			img.set_pixel(x, y, img.get_pixel(x, y).lerp(p, fa))
	var t := ImageTexture.create_from_image(img)
	_cache[key] = t
	return t

static func _draw_glyph(g: Image, kind: String) -> void:
	var w := Color.WHITE
	match kind:
		"sword":
			_poly(g, [Vector2(49, 12), Vector2(52, 15), Vector2(26, 41), Vector2(22, 37)], w)
			_poly(g, [Vector2(49, 12), Vector2(53, 10), Vector2(52, 15)], w)
			_line(g, Vector2(16, 33), Vector2(30, 47), 5.0, w)
			_line(g, Vector2(22, 42), Vector2(14, 50), 4.0, w)
			_disc(g, Vector2(13, 51), 3.5, w)
		"spear":
			_line(g, Vector2(11, 53), Vector2(42, 22), 3.5, w)
			var tip := Vector2(54, 10)
			var bse := Vector2(41, 23)
			var dv := (tip - bse).normalized()
			var n := Vector2(-dv.y, dv.x)
			_poly(g, [tip, bse + dv * 5.0 + n * 6.0, bse, bse + dv * 5.0 - n * 6.0], w)
			_line(g, Vector2(36, 24), Vector2(40, 28), 3.0, w)
		"arrow":
			_line(g, Vector2(14, 50), Vector2(44, 20), 3.0, w)
			_poly(g, [Vector2(53, 11), Vector2(36, 18), Vector2(46, 28)], w)
			_poly(g, [Vector2(14, 50), Vector2(10, 40), Vector2(18, 44)], w)
			_poly(g, [Vector2(14, 50), Vector2(24, 54), Vector2(20, 46)], w)
			_poly(g, [Vector2(20, 44), Vector2(16, 34), Vector2(24, 38)], w)
			_poly(g, [Vector2(20, 44), Vector2(30, 48), Vector2(26, 40)], w)
		"shield":
			_poly(g, [Vector2(16, 14), Vector2(32, 10), Vector2(48, 14), Vector2(47, 34), Vector2(32, 54), Vector2(17, 34)], w)
			_erase_rect(g, Rect2i(31, 15, 2, 33))
			_erase_rect(g, Rect2i(19, 27, 26, 2))
		"flame":
			_disc(g, Vector2(32, 41), 13.0, w)
			_poly(g, [Vector2(19.5, 39), Vector2(30, 6), Vector2(36, 22), Vector2(44.5, 39)], w)
			_poly(g, [Vector2(38, 30), Vector2(47, 17), Vector2(45, 38)], w)
			_poly(g, [Vector2(20, 36), Vector2(16, 24), Vector2(26, 32)], w)
			_erase_disc(g, Vector2(32, 45), 6.0)
			_erase_poly(g, [Vector2(26.5, 44), Vector2(31, 28), Vector2(37.5, 44)])
		"burst":
			_star(g, Vector2(32, 32), 25.0, 10.0, 8, w)
			_star(g, Vector2(32, 32), 16.0, 9.0, 8, w)
			_erase_disc(g, Vector2(32, 32), 5.0)
		"spark":
			_star(g, Vector2(30, 34), 22.0, 6.0, 4, w)
			_star(g, Vector2(47, 16), 8.0, 2.5, 4, w)
			_disc(g, Vector2(16, 18), 2.5, w)
		"wave":
			_arc(g, Vector2(12, 52), 14.0, -PI / 2.0, 0.0, 4.0)
			_arc(g, Vector2(12, 52), 25.0, -PI / 2.0, 0.0, 4.0)
			_arc(g, Vector2(12, 52), 36.0, -PI / 2.0, 0.0, 4.0)
			_disc(g, Vector2(12, 52), 5.0, w)
		"wind":
			_line(g, Vector2(10, 22), Vector2(40, 22), 4.0, w)
			_arc(g, Vector2(40, 16), 6.0, PI / 2.0, PI * 2.2, 4.0)
			_line(g, Vector2(14, 34), Vector2(50, 34), 4.0, w)
			_arc(g, Vector2(48, 40), 6.0, -PI * 1.1, PI / 2.0 - PI, 4.0)
			_line(g, Vector2(10, 46), Vector2(34, 46), 4.0, w)
			_arc(g, Vector2(34, 52), 6.0, -PI / 2.0, PI * 0.8, 4.0)
		"whirl":
			var prev := Vector2(32, 32)
			for i in 61:
				var f := float(i) / 60.0
				var ang := f * TAU * 2.1
				var p := Vector2(32, 32) + Vector2(cos(ang), sin(ang)) * (3.0 + 20.0 * f)
				_line(g, prev, p, 2.5 + 2.5 * f, w)
				prev = p
		"buff":
			_chevron(g, 40, w)
			_chevron(g, 26, w)
			_rect(g, Rect2i(30, 48, 4, 6), w)
		"heal":
			_rect_r(g, Rect2i(25, 12, 14, 40), 3.0)
			_rect_r(g, Rect2i(12, 25, 40, 14), 3.0)
		"rise":
			_rect_r(g, Rect2i(27, 22, 10, 32), 2.0)
			_rect_r(g, Rect2i(18, 30, 28, 9), 2.0)
			_arc(g, Vector2(32, 13), 9.0, PI, TAU, 3.0)
			_disc(g, Vector2(23, 13), 1.5, w)
		"dash":
			_poly(g, [Vector2(10, 14), Vector2(28, 32), Vector2(10, 50), Vector2(18, 32)], w)
			_poly(g, [Vector2(26, 14), Vector2(44, 32), Vector2(26, 50), Vector2(34, 32)], w)
			_poly(g, [Vector2(40, 18), Vector2(54, 32), Vector2(40, 46), Vector2(46, 32)], w)
		"pull":
			_arc(g, Vector2(32, 30), 15.0, 0.0, PI, 7.0)
			_rect(g, Rect2i(14, 14, 7, 17), w)
			_rect(g, Rect2i(43, 14, 7, 17), w)
			_erase_rect(g, Rect2i(14, 17, 7, 3))
			_erase_rect(g, Rect2i(43, 17, 7, 3))
		"taunt":
			_star(g, Vector2(32, 32), 26.0, 17.0, 12, w)
			_erase_disc(g, Vector2(32, 32), 14.0)
			_rect_r(g, Rect2i(28, 19, 8, 17), 3.0)
			_disc(g, Vector2(32, 42), 4.0, w)
		"target":
			_disc(g, Vector2(32, 32), 21.0, w)
			_erase_disc(g, Vector2(32, 32), 17.0)
			_disc(g, Vector2(32, 32), 11.0, w)
			_erase_disc(g, Vector2(32, 32), 7.5)
			_disc(g, Vector2(32, 32), 3.5, w)
			_rect(g, Rect2i(31, 6, 3, 12), w)
			_rect(g, Rect2i(31, 47, 3, 12), w)
			_rect(g, Rect2i(6, 31, 12, 3), w)
			_rect(g, Rect2i(47, 31, 12, 3), w)
		"ring":
			_disc(g, Vector2(32, 32), 22.0, w)
			_erase_disc(g, Vector2(32, 32), 16.0)
			for i in 6:
				var ang := TAU * float(i) / 6.0
				_disc(g, Vector2(32, 32) + Vector2(cos(ang), sin(ang)) * 8.0, 2.5, w)
		"rain":
			for i in 3:
				var x := 16.0 + 15.0 * float(i)
				var y := 12.0 + float(i % 2) * 8.0
				_line(g, Vector2(x, y), Vector2(x, y + 22.0), 3.0, w)
				_poly(g, [Vector2(x - 6, y + 20), Vector2(x + 6, y + 20), Vector2(x, y + 30)], w)
			_rect(g, Rect2i(10, 52, 44, 3), w)
		"crack":
			var pts := [Vector2(10, 52), Vector2(22, 40), Vector2(20, 32), Vector2(32, 26), Vector2(30, 18), Vector2(42, 14), Vector2(54, 8)]
			for i in pts.size() - 1:
				_line(g, pts[i], pts[i + 1], 6.0 - float(i) * 0.6, w)
			_line(g, Vector2(22, 40), Vector2(34, 44), 3.0, w)
			_line(g, Vector2(32, 26), Vector2(42, 30), 3.0, w)
		"gear":
			_star(g, Vector2(32, 32), 22.0, 16.0, 9, w)
			_disc(g, Vector2(32, 32), 17.0, w)
			_erase_disc(g, Vector2(32, 32), 7.0)
		"bell":
			_poly(g, [Vector2(32, 10), Vector2(42, 16), Vector2(44, 36), Vector2(52, 44), Vector2(12, 44), Vector2(20, 36), Vector2(22, 16)], w)
			_disc(g, Vector2(32, 50), 5.0, w)
			_disc(g, Vector2(32, 9), 3.0, w)
		"sun":
			for i in 8:
				var ang := TAU * float(i) / 8.0
				var dv := Vector2(cos(ang), sin(ang))
				var nv := Vector2(-dv.y, dv.x)
				var cc := Vector2(32, 32)
				_poly(g, [cc + dv * 25.0, cc + dv * 14.0 + nv * 5.0, cc + dv * 14.0 - nv * 5.0], w)
			_disc(g, Vector2(32, 32), 11.0, w)
		"note":
			_disc(g, Vector2(22, 46), 7.0, w)
			_disc(g, Vector2(42, 40), 7.0, w)
			_rect(g, Rect2i(26, 14, 4, 32), w)
			_rect(g, Rect2i(46, 10, 4, 30), w)
			_poly(g, [Vector2(26, 14), Vector2(50, 8), Vector2(50, 16), Vector2(26, 22)], w)
		"bolt":
			_poly(g, [Vector2(38, 8), Vector2(18, 36), Vector2(30, 36), Vector2(24, 56), Vector2(46, 26), Vector2(34, 26), Vector2(42, 8)], w)
		_:
			_disc(g, Vector2(32, 32), 12.0, w)

## Máscara de um quadrado de cantos arredondados recuado "inset" px (alfa = cobertura).
static func _mask(inset: int) -> Image:
	var m := Image.create(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	m.fill(Color(0, 0, 0, 0))
	_rect_round(m, Color.WHITE, inset)
	return m

static func _arc(img: Image, c: Vector2, r: float, a0: float, a1: float, w: float) -> void:
	var n := maxi(8, int(absf(a1 - a0) * r))
	for i in n + 1:
		var a := lerpf(a0, a1, float(i) / float(n))
		_disc(img, c + Vector2(cos(a), sin(a)) * r, w * 0.5, Color.WHITE)

static func _rect_r(img: Image, r: Rect2i, rad: float) -> void:
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			var p := Vector2(x + 0.5, y + 0.5)
			var q := Vector2(clampf(p.x, r.position.x + rad, r.end.x - rad), clampf(p.y, r.position.y + rad, r.end.y - rad))
			var cov := clampf(rad - p.distance_to(q) + 0.5, 0.0, 1.0)
			if cov > 0.0:
				_blend(img, x, y, Color(1, 1, 1, cov))

static func _erase_rect(img: Image, r: Rect2i) -> void:
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			if x >= 0 and y >= 0 and x < SIZE and y < SIZE:
				img.set_pixel(x, y, Color(0, 0, 0, 0))

static func _erase_disc(img: Image, c: Vector2, r: float) -> void:
	for y in range(int(c.y - r - 1), int(c.y + r + 2)):
		for x in range(int(c.x - r - 1), int(c.x + r + 2)):
			if x < 0 or y < 0 or x >= SIZE or y >= SIZE:
				continue
			var cov := clampf(r - Vector2(x + 0.5, y + 0.5).distance_to(c) + 0.5, 0.0, 1.0)
			if cov > 0.0:
				var p := img.get_pixel(x, y)
				img.set_pixel(x, y, Color(p, p.a * (1.0 - cov)))

static func _erase_poly(img: Image, pts: Array) -> void:
	var pv := PackedVector2Array(pts)
	var box := Rect2(pv[0], Vector2.ZERO)
	for p in pv:
		box = box.expand(p)
	for y in range(int(box.position.y), int(box.end.y) + 1):
		for x in range(int(box.position.x), int(box.end.x) + 1):
			if x >= 0 and y >= 0 and x < SIZE and y < SIZE and Geometry2D.is_point_in_polygon(Vector2(x + 0.5, y + 0.5), pv):
				img.set_pixel(x, y, Color(0, 0, 0, 0))

## Selo redondo do papel do NPC (vê-se de longe sobre a cabeça). Vazio para quem não tem selo.
static func role_texture(role: String) -> ImageTexture:
	var key := "role:" + role
	if _cache.has(key):
		return _cache[key]
	var img := Image.create(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	_disc(img, Vector2(32, 32), 30.0, Color("#1a1210"))
	_disc(img, Vector2(32, 32), 27.0, Color("#e3a548"))
	_disc(img, Vector2(32, 32), 24.0, Color("#2b211b"))
	var w := Color("#ffe39a")
	match role:
		"master":   # estrela: mestre de classe
			_star(img, Vector2(32, 33), 18.0, 8.0, 5, w)
		"smith":    # bigorna e martelo: ferreiro (refino)
			_rect(img, Rect2i(16, 34, 32, 7), w)
			_rect(img, Rect2i(24, 41, 16, 8), w)
			_line(img, Vector2(22, 28), Vector2(40, 14), 3.0, w)
			_rect(img, Rect2i(36, 10, 10, 8), w)
		"shop":     # frasco: tônicos
			_disc(img, Vector2(32, 38), 12.0, w)
			_rect(img, Rect2i(28, 14, 8, 14), w)
			_disc(img, Vector2(32, 38), 7.0, Color("#c4413a"))
		"storage":  # baú: depósito
			_rect(img, Rect2i(16, 22, 32, 24), w)
			_rect(img, Rect2i(16, 30, 32, 3), Color("#2b211b"))
			_rect(img, Rect2i(29, 28, 6, 8), Color("#2b211b"))
		"armorer":  # escudo: armeiro
			_poly(img, [Vector2(18, 16), Vector2(46, 16), Vector2(44, 34), Vector2(32, 50), Vector2(20, 34)], w)
		_:
			_disc(img, Vector2(32, 32), 8.0, w)
	var t := ImageTexture.create_from_image(img)
	_cache[key] = t
	return t

# ---------------- primitivas ----------------
static func _blend(img: Image, x: int, y: int, c: Color) -> void:
	if x < 0 or y < 0 or x >= SIZE or y >= SIZE:
		return
	if c.a >= 0.99:
		img.set_pixel(x, y, c)
	else:
		var d := img.get_pixel(x, y)
		var a := c.a + d.a * (1.0 - c.a)
		if a <= 0.0:
			return
		img.set_pixel(x, y, Color((c.r * c.a + d.r * d.a * (1.0 - c.a)) / a, (c.g * c.a + d.g * d.a * (1.0 - c.a)) / a, (c.b * c.a + d.b * d.a * (1.0 - c.a)) / a, a))

static func _disc(img: Image, c: Vector2, r: float, col: Color) -> void:
	for y in range(int(c.y - r - 1), int(c.y + r + 2)):
		for x in range(int(c.x - r - 1), int(c.x + r + 2)):
			var d := Vector2(x + 0.5, y + 0.5).distance_to(c)
			var cov := clampf(r - d + 0.5, 0.0, 1.0)
			if cov > 0.0:
				_blend(img, x, y, Color(col, col.a * cov))

static func _rect(img: Image, r: Rect2i, col: Color) -> void:
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			_blend(img, x, y, col)

## Quadrado de cantos arredondados ocupando a imagem, recuado "inset" px.
static func _rect_round(img: Image, col: Color, inset: int) -> void:
	var rad := 10.0
	var lo := float(inset)
	var hi := float(SIZE - inset)
	for y in range(inset, SIZE - inset):
		for x in range(inset, SIZE - inset):
			var p := Vector2(x + 0.5, y + 0.5)
			var q := Vector2(clampf(p.x, lo + rad, hi - rad), clampf(p.y, lo + rad, hi - rad))
			var cov := clampf(rad - p.distance_to(q) + 0.5, 0.0, 1.0)
			if cov > 0.0:
				_blend(img, x, y, Color(col, col.a * cov))

static func _line(img: Image, a: Vector2, b: Vector2, w: float, col: Color) -> void:
	var n := int(a.distance_to(b))
	for i in n + 1:
		_disc(img, a.lerp(b, float(i) / maxf(1.0, float(n))), w * 0.5, col)

static func _poly(img: Image, pts: Array, col: Color) -> void:
	var pv := PackedVector2Array(pts)
	var box := Rect2(pv[0], Vector2.ZERO)
	for p in pv:
		box = box.expand(p)
	for y in range(int(box.position.y), int(box.end.y) + 1):
		for x in range(int(box.position.x), int(box.end.x) + 1):
			if Geometry2D.is_point_in_polygon(Vector2(x + 0.5, y + 0.5), pv):
				_blend(img, x, y, col)

static func _star(img: Image, c: Vector2, r_out: float, r_in: float, n: int, col: Color) -> void:
	var pts := []
	for i in n * 2:
		var ang := -PI / 2.0 + PI * float(i) / float(n)
		var r := r_out if i % 2 == 0 else r_in
		pts.append(c + Vector2(cos(ang), sin(ang)) * r)
	_poly(img, pts, col)

static func _chevron(img: Image, y: int, col: Color) -> void:
	_poly(img, [Vector2(12, y + 6), Vector2(32, y - 14), Vector2(52, y + 6), Vector2(44, y + 10), Vector2(32, y - 2), Vector2(20, y + 10)], col)

static func _blade(img: Image, col: Color) -> void:
	_poly(img, [Vector2(50, 10), Vector2(54, 14), Vector2(24, 44), Vector2(20, 40)], col)
	_line(img, Vector2(14, 36), Vector2(28, 50), 4.0, col)
	_line(img, Vector2(20, 44), Vector2(11, 53), 4.0, col)
