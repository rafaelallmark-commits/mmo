extends RefCounted
## Desenho comum do minimapa e do mapa grande (D196). Tudo em coordenadas do mundo (x, z; norte para cima,
## z = 0 no alto) convertidas por uma escala s (pixels por metro) e um deslocamento off: tela = off + (x, z) * s.
## As funções só desenham; quem chama decide o recorte, o zoom e a ordem.

const Theme_ = preload("res://scripts/ui_theme.gd")
const C_BG := Color("#efe0bf")
const C_GROUND := Color("#c7d79a")
const C_GROUND_CAVE := Color("#d9cbd8")
const CAVES := ["oficina_soterrada", "galerias_eco", "cava_primeira", "ultima_eclusa"]
const C_GROUND_CITY := Color("#ead9ae")
const C_EDGE := Color("#6b4a2e")
const C_ROAD := Color("#fbeec6")
const C_ROAD_EDGE := Color("#b98f52")
const C_WATER := Color("#86c5d6")
const C_DRY := Color("#cfb48a")
const C_RUIN := Color("#b8aaa8")
const C_HOUSE := Color("#d59668")
const C_POST := Color("#2f9c8e")
const C_PORTAL := Color("#e08a2a")
const C_PARTY := Color("#3f86d0")
const C_PLAYER := Color("#fffaf0")
const C_ME := Color("#ffcf3a")
const C_MON := Color("#d8432f")
const C_ELITE := Color("#e8782a")
const C_BOSS := Color("#a24ad0")
const C_GOAL := Color("#ffc72e")
const C_MARK := Color("#5fae3a")
const C_TEXT := Color("#46301f")

## Ícone de cada função de NPC: [letra, cor do disco, nome na legenda].
const ROLE := {
	"quest": ["!", Color("#ffd23a"), "missão"],
	"shop": ["$", Color("#6fd06a"), "loja"],
	"smith": ["F", Color("#ff8f4a"), "ferreiro"],
	"armorer": ["A", Color("#c9a0ff"), "armeiro"],
	"master": ["M", Color("#7fd8ff"), "mestre de classe"],
	"storage": ["B", Color("#d8c39a"), "baú"],
}

static func is_water(name: String) -> bool:
	for k in ["Lagoa", "água", "Água", "Cisterna", "Canal", "Rio", "Poço", "Eclusa"]:
		if k in name:
			return true
	return false

static func P(off: Vector2, s: float, x, z) -> Vector2:
	return off + Vector2(float(x), float(z)) * s

## O mapa visto de cima, fotografado do próprio cenário (tools/interface/fotos_dos_mapas.sh). Com mipmaps feitos aqui,
## porque os .import não vão para o repositório; sem a foto (ou sem vídeo) valem os blocos de cor.
static var _photos := {}

## Só a foto do mapa atual fica na memória (D226); o mapa do mundo recarrega as outras se forem abertas.
static func soltar(menos: String) -> void:
	for id in _photos.keys():
		if id != menos:
			_photos.erase(id)

static func photo(id: String) -> Texture2D:
	if not _photos.has(id):
		_photos[id] = null
		var path := "res://assets/ui/mapas/%s.jpg" % id
		if DisplayServer.get_name() != "headless" and ResourceLoader.exists(path):
			var img: Image = (load(path) as Texture2D).get_image()
			if img != null:
				if img.is_compressed():
					img.decompress()
				img.generate_mipmaps()
				_photos[id] = ImageTexture.create_from_image(img)
	return _photos[id]

## Chão, estradas, casas e áreas bloqueadas (água em azul, leitos secos em marrom, ruínas em cinza).
static func terrain(ci: CanvasItem, m: Dictionary, off: Vector2, s: float) -> void:
	var size: Array = m.get("size", [160, 100])
	var full := Rect2(off, Vector2(float(size[0]), float(size[1])) * s)
	var pic := photo(str(m.get("id", "")))
	if pic != null:
		ci.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		ci.draw_texture_rect(pic, full, false)
		ci.draw_rect(full, Color(1.0, 0.95, 0.82, 0.16))   # véu de pergaminho: marcas e nomes ficam na frente
		for b in m.get("blocked", []):
			var br := Rect2(P(off, s, b["x0"], b["z0"]), Vector2(float(b["x1"]) - float(b["x0"]), float(b["z1"]) - float(b["z0"])) * s)
			var bc := C_WATER if is_water(str(b.get("name", ""))) else C_RUIN
			ci.draw_rect(br, Color(bc, 0.22))
			ci.draw_rect(br, Color(C_EDGE, 0.55), false, 1.0)
		_post(ci, m, off, s)
		ci.draw_rect(full, C_EDGE, false, 2.0)
		return
	ci.draw_rect(full, C_GROUND_CITY if m.get("city", false) else (C_GROUND_CAVE if str(m.get("id", "")) in CAVES else C_GROUND))
	# leve textura: uma grade fraca a cada 20 m ajuda a medir distância
	var step := 20.0
	var gcol := Color(0.42, 0.30, 0.18, 0.09)
	var gx := step
	while gx < float(size[0]):
		ci.draw_line(P(off, s, gx, 0), P(off, s, gx, size[1]), gcol, 1.0)
		gx += step
	var gz := step
	while gz < float(size[1]):
		ci.draw_line(P(off, s, 0, gz), P(off, s, size[0], gz), gcol, 1.0)
		gz += step
	for b in m.get("blocked", []):
		var nm := str(b.get("name", ""))
		var r := Rect2(P(off, s, b["x0"], b["z0"]), Vector2(float(b["x1"]) - float(b["x0"]), float(b["z1"]) - float(b["z0"])) * s)
		var col := C_WATER if is_water(nm) else (C_DRY if "Leito" in nm else C_RUIN)
		ci.draw_rect(r, col)
		ci.draw_rect(r, col.darkened(0.45), false, 1.0)
	for rd in m.get("roads", []):
		var pts := PackedVector2Array()
		for q in rd.get("pts", []):
			pts.append(P(off, s, q[0], q[1]))
		if pts.size() >= 2:
			var w := maxf(2.0, float(rd.get("w", 3)) * s)
			ci.draw_polyline(pts, C_ROAD_EDGE, w + 2.0, true)
			ci.draw_polyline(pts, C_ROAD, w, true)
	for st in m.get("structures", []):
		var side: bool = int(st.get("rot", 0)) in [90, 270]
		var hw := (float(st["d"]) if side else float(st["w"])) / 2.0
		var hd := (float(st["w"]) if side else float(st["d"])) / 2.0
		var rr := Rect2(P(off, s, float(st["x"]) - hw, float(st["z"]) - hd), Vector2(hw * 2.0, hd * 2.0) * s)
		ci.draw_rect(rr, C_HOUSE)
		ci.draw_rect(rr, C_EDGE, false, 1.0)
	_post(ci, m, off, s)
	ci.draw_rect(full, C_EDGE, false, 2.0)

## Zona segura do posto de guarda.
static func _post(ci: CanvasItem, m: Dictionary, off: Vector2, s: float) -> void:
	var gp: Dictionary = m.get("guardPost", {})
	if not gp.is_empty():
		var sr := float(gp.get("safeRadius", 0))
		if sr > 0.0 and sr < 30.0:
			var c := P(off, s, gp["x"], gp["z"])
			ci.draw_circle(c, sr * s, Color(C_POST, 0.12))
			ci.draw_arc(c, sr * s, 0.0, TAU, 40, Color(C_POST, 0.9), 2.0, true)

static func diamond(ci: CanvasItem, c: Vector2, r: float, col: Color) -> void:
	var pts := PackedVector2Array([c + Vector2(0, -r), c + Vector2(r, 0), c + Vector2(0, r), c + Vector2(-r, 0)])
	ci.draw_colored_polygon(pts, col)
	pts.append(pts[0])
	ci.draw_polyline(pts, C_EDGE, 1.2, true)

static func star(ci: CanvasItem, c: Vector2, r: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for i in 10:
		var a := -PI / 2.0 + i * PI / 5.0
		pts.append(c + Vector2(cos(a), sin(a)) * (r if i % 2 == 0 else r * 0.45))
	ci.draw_colored_polygon(pts, col)
	pts.append(pts[0])
	ci.draw_polyline(pts, C_EDGE, 1.5, true)

## Seta do jogador apontando para onde ele olha (yaw do personagem: frente = (sin, cos) no plano XZ).
static func arrow(ci: CanvasItem, c: Vector2, yaw: float, r: float, col: Color) -> void:
	var dir := Vector2(sin(yaw), cos(yaw))
	var side := Vector2(-dir.y, dir.x)
	var tri := PackedVector2Array([c + dir * r, c - dir * r * 0.55 + side * r * 0.6, c - dir * r * 0.25, c - dir * r * 0.55 - side * r * 0.6])
	ci.draw_colored_polygon(tri, col)
	tri.append(tri[0])
	ci.draw_polyline(tri, C_EDGE, 1.5, true)

static func flag(ci: CanvasItem, c: Vector2, r: float) -> void:
	var top := c + Vector2(0, -r * 2.2)
	ci.draw_line(c, top, C_EDGE, maxf(1.5, r * 0.3), true)
	var cloth := PackedVector2Array([top, top + Vector2(r * 1.7, r * 0.6), top + Vector2(0, r * 1.2)])
	ci.draw_colored_polygon(cloth, C_MARK)
	cloth.append(top)
	ci.draw_polyline(cloth, C_EDGE, 1.2, true)

## Disco com uma letra (NPC por função, "?" de entrega).
static func badge(ci: CanvasItem, c: Vector2, r: float, letter: String, col: Color) -> void:
	ci.draw_circle(c, r + 1.2, C_EDGE)
	ci.draw_circle(c, r, col)
	var font := ThemeDB.fallback_font
	var fs := int(maxf(8.0, r * 1.6))
	var w := font.get_string_size(letter, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	ci.draw_string(font, c + Vector2(-w / 2.0, fs * 0.36), letter, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, C_EDGE)

static func text(ci: CanvasItem, at: Vector2, t: String, col: Color, fs := 12, center := true) -> void:
	var font := ThemeDB.fallback_font
	var w := font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var pos := at - Vector2(w / 2.0 if center else 0.0, -fs * 0.35)
	ci.draw_string_outline(font, pos, t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 4, Color("#fff6e0", 0.95))
	ci.draw_string(font, pos, t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Theme_.ink(col))

static func dashed(ci: CanvasItem, a: Vector2, b: Vector2, col: Color, w := 2.0, dash := 8.0) -> void:
	var L := a.distance_to(b)
	if L < 1.0:
		return
	var d := (b - a) / L
	var t := 0.0
	while t < L:
		ci.draw_line(a + d * t, a + d * minf(t + dash, L), col, w, true)
		t += dash * 1.8

# ---------------- dados do lugar ----------------

## Entidades vivas para o mapa: [{pos: Vector2, kind: "mon"|"player", rank, id}] (sem o próprio personagem).
static func live_entities(main) -> Array:
	var out := []
	if main.world == null:
		return out
	var my_eid: String = str(main.ch.get("eid", ""))
	for eid in main.world.entities:
		if eid == my_eid:
			continue
		var e: Dictionary = main.world.entities[eid]
		var d: Dictionary = e.get("data", {})
		var n: Node3D = e.get("node")
		if n == null or not is_instance_valid(n):
			continue
		var k := str(d.get("k", ""))
		if k == "m":
			if int(d.get("hp", 1)) <= 0:
				continue
			var mdef: Dictionary = main.defs.get("monsters", {}).get(str(d.get("def", "")), {})
			if mdef.get("model", "") in ["pillar", "dummy", "target", "bell"]:
				continue
			out.append({"pos": Vector2(n.position.x, n.position.z), "kind": "mon", "rank": str(mdef.get("rank", "normal")), "id": eid})
		elif k == "p":
			out.append({"pos": Vector2(n.position.x, n.position.z), "kind": "player", "id": eid, "name": str(d.get("n", ""))})
	return out

## Membros do grupo neste mapa: [{pos, name}] (posição do painel do grupo).
static func party_here(main) -> Array:
	var out := []
	if main.party == null:
		return out
	var me_id := int(main.ch.get("id", -1))
	for mem in main.party.get("members", []):
		if int(mem.get("charId", -1)) == me_id or not mem.get("online", false) or str(mem.get("mapId", "")) != main.map_id or not mem.has("x"):
			continue
		out.append({"pos": Vector2(float(mem["x"]), float(mem["z"])), "name": str(mem.get("name", ""))})
	return out

## NPCs que recebem uma entrega pronta (mostram "?").
static func turn_in_npcs(main) -> Dictionary:
	var out := {}
	for q in main.journal.get("active", []):
		if q.get("ready", false):
			out[str(q.get("turnIn", ""))] = true
	return out

## Objetivo da missão ativa neste mapa: {pos: Vector2, label, far: bool}. O servidor manda o ponto (goal, D196);
## se ele é em outro mapa, aponta o portal do caminho até lá (busca em largura pelos portais).
static func quest_goal(main) -> Dictionary:
	for q in main.journal.get("active", []):
		var g = q.get("goal", null)
		if not (g is Dictionary):
			continue
		var title := str(q.get("title", ""))
		if str(g.get("map", "")) == main.map_id:
			return {"pos": Vector2(float(g["x"]), float(g["z"])), "label": str(g.get("label", title)), "quest": title}
		var hop = _first_portal(main, str(g.get("map", "")))
		if hop != null:
			var dest: Dictionary = main.defs.get("maps", {}).get(str(g["map"]), {})
			return {"pos": Vector2(float(hop["x"]), float(hop["z"])), "label": "%s → %s" % [str(g.get("label", title)), dest.get("name", "")], "quest": title}
	return {}

static func _first_portal(main, target: String):
	var maps: Dictionary = main.defs.get("maps", {})
	var start: String = main.map_id
	var first := {}   # mapa -> portal do mapa atual que começa o caminho
	var queue := [start]
	var seen := {start: true}
	while not queue.is_empty():
		var cur: String = queue.pop_front()
		for p in maps.get(cur, {}).get("portals", []):
			var to := str(p.get("to", ""))
			if seen.has(to):
				continue
			seen[to] = true
			first[to] = p if cur == start else first[cur]
			if to == target:
				return first[to]
			queue.append(to)
	return null
