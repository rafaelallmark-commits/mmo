extends RefCounted
## Desenhos procedurais pequenos (D197): ícones das habilidades na barra (pelo tipo do efeito e do dano) e os
## selos dos NPCs no mundo (loja, ferreiro, mestre, depósito, armeiro). Nada vem de arquivo de arte: cada imagem
## é desenhada pixel a pixel uma vez (64 × 64) e guardada em cache.

const SIZE := 64
static var _cache := {}

## Cor do disco da habilidade: pelo tipo de dano; sem dano, pelo efeito (cura verde, proteção azul, reforço âmbar).
static func _skill_color(s: Dictionary) -> Color:
	var e: Dictionary = s.get("effect", {})
	match str(e.get("damageType", "")):
		"phys":
			return Color("#a4492a")
		"magic":
			return Color("#6a4fc2")
		"sacred":
			return Color("#c99a2e")
	var k := str(e.get("kind", ""))
	if k in ["heal", "party_heal", "resurrect"]:
		return Color("#3f9a4a")
	if k in ["shield_self", "shield_ally", "guard_ally"]:
		return Color("#2f6fa8")
	if k == "debuff" or k == "taunt_area":
		return Color("#8a3a6a")
	return Color("#b57d2a")

## Ícone da habilidade (textura permanente por id).
static func skill_texture(skill_id: String, s: Dictionary) -> ImageTexture:
	var key := "skill:" + skill_id
	if _cache.has(key):
		return _cache[key]
	var img := Image.create(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var base := _skill_color(s)
	_rect_round(img, base.darkened(0.55), 0)
	_rect_round(img, base, 3)
	_disc(img, Vector2(32, 24), 26.0, Color(base.lightened(0.25), 0.35))  # brilho de cima
	var w := Color("#fff4dc")
	var k := str(s.get("effect", {}).get("kind", ""))
	match k:
		"strike":
			_blade(img, w)
		"cone_strike":
			_poly(img, [Vector2(14, 50), Vector2(52, 14), Vector2(56, 36)], w)
			_poly(img, [Vector2(14, 50), Vector2(28, 10), Vector2(52, 14)], Color(w, 0.6))
		"line_strike":
			_line(img, Vector2(10, 52), Vector2(48, 14), 4.0, w)
			_poly(img, [Vector2(54, 8), Vector2(38, 14), Vector2(48, 24)], w)
		"aoe_strike", "aoe_spell", "ground_aoe", "delayed_aoe", "aura_damage":
			_star(img, Vector2(32, 32), 24.0, 10.0, 8, w)
			_disc(img, Vector2(32, 32), 7.0, base)
		"spell":
			_disc(img, Vector2(32, 32), 15.0, w)
			_disc(img, Vector2(32, 32), 9.0, base.lightened(0.4))
			_star(img, Vector2(46, 18), 8.0, 3.0, 4, w)
		"party_buff", "buff_self":
			_chevron(img, 40, w)
			_chevron(img, 26, Color(w, 0.7))
		"shield_self", "shield_ally", "guard_ally":
			_poly(img, [Vector2(14, 14), Vector2(50, 14), Vector2(48, 36), Vector2(32, 54), Vector2(16, 36)], w)
			_poly(img, [Vector2(32, 18), Vector2(46, 18), Vector2(44, 35), Vector2(32, 48)], Color(base, 0.5))
		"heal", "party_heal", "resurrect":
			_rect(img, Rect2i(26, 12, 12, 40), w)
			_rect(img, Rect2i(12, 26, 40, 12), w)
		"dash", "charge":
			_poly(img, [Vector2(12, 14), Vector2(30, 32), Vector2(12, 50), Vector2(20, 32)], w)
			_poly(img, [Vector2(30, 14), Vector2(52, 32), Vector2(30, 50), Vector2(38, 32)], w)
		"pull":
			_line(img, Vector2(54, 32), Vector2(16, 32), 4.0, w)
			_poly(img, [Vector2(10, 32), Vector2(24, 20), Vector2(24, 44)], w)
		"taunt_area":
			_star(img, Vector2(32, 32), 25.0, 14.0, 10, Color(w, 0.5))
			_rect(img, Rect2i(28, 14, 8, 24), w)
			_rect(img, Rect2i(28, 42, 8, 8), w)
		"debuff":
			_poly(img, [Vector2(12, 22), Vector2(32, 44), Vector2(52, 22), Vector2(44, 18), Vector2(32, 32), Vector2(20, 18)], w)
		_:
			_disc(img, Vector2(32, 32), 12.0, w)
	var t := ImageTexture.create_from_image(img)
	_cache[key] = t
	return t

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
