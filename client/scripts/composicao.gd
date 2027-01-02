extends RefCounted
## Composição dos mapas (D220): marcos, grupos densos e clareiras montados com as peças prontas de mundo_models.gd.
## Regra de colisão: o servidor não conhece estes enfeites. Por isso peça alta e larga só entra (1) dentro do raio de
## uma peça que já tem colisão, (2) em área bloqueada, (3) fora do mapa, ou (4) longe das linhas por onde se anda:
## estradas, caminhos até bandos, chefes, objetos, NPCs, portais e postos (classe Rotas). O resto é rente ao chão.

const MM := preload("res://scripts/mundo_models.gd")
const N := "natureza/"
const V := "vila/"
const A := "aderecos/"
const SUB := ["oficina_soterrada", "galerias_eco", "cava_primeira", "ultima_eclusa"]

## Linhas e círculos por onde se anda. folga(x, z) = metros livres até o mais próximo (negativo = em cima).
class Rotas:
	var segs := []
	var circ := []
	var rects := []
	var vias := []
	var w := 0.0
	var h := 0.0
	func _init(map: Dictionary) -> void:
		w = float(map.get("size", [100, 100])[0])
		h = float(map.get("size", [100, 100])[1])
		for r in map.get("roads", []) if map.get("roads", null) != null else []:
			var pts: Array = r["pts"]
			for i in pts.size() - 1:
				var a := Vector2(float(pts[i][0]), float(pts[i][1]))
				var b := Vector2(float(pts[i + 1][0]), float(pts[i + 1][1]))
				vias.append([a, b])
				segs.append([a, b, float(r["w"]) * 0.5 + 1.2])
		for s in map.get("spawns", []):
			var c := Vector2(float(s["x"]), float(s["z"]))
			circ.append([c, 11.0 if int(s["count"]) == 1 else float(s["radius"]) * 0.62])
			_liga(c, 2.4)
		for f in ["npcs", "objects"]:
			for o in map.get(f, []):
				var c := Vector2(float(o["x"]), float(o["z"]))
				circ.append([c, 3.4])
				_liga(c, 1.8)
		for p in map.get("portals", []):
			circ.append([Vector2(float(p["x"]), float(p["z"])), float(p["radius"]) + 4.0])
		var gp: Dictionary = map.get("guardPost", {})
		if not gp.is_empty():
			circ.append([Vector2(float(gp["x"]), float(gp["z"])), clampf(float(gp["safeRadius"]) * 0.9, 5.0, 11.0)])
		for hz in (map.get("hazards", {}) as Dictionary).values():
			var ar: Dictionary = hz.get("area", {})
			if ar.has("x0"):
				rects.append(Rect2(float(ar["x0"]), float(ar["z0"]), float(ar["x1"]) - float(ar["x0"]), float(ar["z1"]) - float(ar["z0"])))
		for e in (map.get("escorts", {}) as Dictionary).values():
			var ant := Vector2(float(e["start"]["x"]), float(e["start"]["z"]))
			for p in e.get("route", []):
				var q := Vector2(float(p["x"]), float(p["z"]))
				segs.append([ant, q, 3.0])
				ant = q
		for st in map.get("structures", []):
			var lado: bool = int(st["rot"]) == 90 or int(st["rot"]) == 270
			var sz := Vector2(float(st["d"]), float(st["w"])) if lado else Vector2(float(st["w"]), float(st["d"]))
			rects.append(Rect2(Vector2(float(st["x"]), float(st["z"])) - sz * 0.5, sz).grow(1.0))
		for pp in map.get("props", []):
			if pp["t"] in ["monument", "stall"]:
				circ.append([Vector2(float(pp["x"]), float(pp["z"])), float(pp["r"]) + 1.6])
		for b in map.get("blocked", []):
			rects.append(Rect2(float(b["x0"]), float(b["z0"]), float(b["x1"]) - float(b["x0"]), float(b["z1"]) - float(b["z0"])).grow(1.2))
	## Caminho reto do lugar até a estrada mais próxima.
	func _liga(c: Vector2, larg: float) -> void:
		var melhor := Vector2.ZERO
		var d := 1e9
		for v in vias:
			var ab: Vector2 = v[1] - v[0]
			var q: Vector2 = v[0] + ab * clampf((c - v[0]).dot(ab) / maxf(ab.length_squared(), 1e-6), 0.0, 1.0)
			if q.distance_to(c) < d:
				d = q.distance_to(c)
				melhor = q
		if d < 1e8:
			segs.append([c, melhor, larg])
	func folga(x: float, z: float) -> float:
		var p := Vector2(x, z)
		var m := minf(minf(x, w - x), minf(z, h - z)) + 40.0
		for s in segs:
			var ab: Vector2 = s[1] - s[0]
			var q: Vector2 = s[0] + ab * clampf((p - s[0]).dot(ab) / maxf(ab.length_squared(), 1e-6), 0.0, 1.0)
			m = minf(m, p.distance_to(q) - float(s[2]))
		for c in circ:
			m = minf(m, p.distance_to(c[0]) - float(c[1]))
		for r in rects:
			var rr: Rect2 = r
			var d := Vector2(maxf(maxf(rr.position.x - x, x - rr.end.x), 0.0), maxf(maxf(rr.position.y - z, z - rr.end.y), 0.0)).length()
			m = minf(m, d if d > 0.0 else -1.0)
		return m

## Poças rasas de cada mapa: [centro, raio, "agua" | "lava" | "luz"]. O terreno as escava; longe das linhas de andar.
const POCAS := {"brejo_bombas": [16, 2.2, 4.6, "agua"], "canais_eclusa": [9, 2.0, 4.0, "agua"], "cava_primeira": [13, 1.8, 3.6, "lava"],
	"galerias_eco": [10, 2.0, 4.2, "luz"], "estrada_velha": [3, 2.4, 4.0, "agua"], "oficina_soterrada": [4, 1.8, 3.0, "agua"]}

static func pocas(map: Dictionary) -> Array:
	var id := str(map.get("id", ""))
	if not POCAS.has(id) or not map.has("spawns"):
		return []
	var cfg: Array = POCAS[id]
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(id + "|pocas")
	var rt := Rotas.new(map)
	var out := []
	for t in 700:
		if out.size() >= int(cfg[0]):
			break
		var r := rng.randf_range(cfg[1], cfg[2])
		var c := Vector2(rng.randf_range(9.0, rt.w - 9.0), rng.randf_range(9.0, rt.h - 9.0))
		var f := rt.folga(c.x, c.y)
		if f < r + 0.6 or f > r + 16.0:
			continue
		var ok := true
		for o in out:
			if c.distance_to(o[0]) < 17.0:
				ok = false
		for p in map.get("props", []):
			if float(p["r"]) > 0.0 and c.distance_to(Vector2(float(p["x"]), float(p["z"]))) < r + float(p["r"]) + 0.4:
				ok = false
				break
		if ok:
			out.append([c, r, cfg[3]])
	return out

# ---------------- ferramentas ----------------
var sc: Node3D
var kit                       # scenery_kit.gd (passado por quem chama: evita dependência circular)
var map: Dictionary
var pal: Dictionary
var livre
var rotas: Rotas
var rng := RandomNumberGenerator.new()
var id := ""
var sub := false
var rk := {}                  # pedra do mapa
var tj := {}                  # alvenaria do mapa
var luzes := 0
var usados := []              # [centro, raio] do que já foi posto

func _init(p_sc: Node3D, p_kit, p_map: Dictionary, p_pal: Dictionary, p_livre) -> void:
	sc = p_sc
	kit = p_kit
	map = p_map
	pal = p_pal
	livre = p_livre
	id = str(map.get("id", ""))
	sub = id in SUB
	rng.seed = hash(id + "|composicao")
	rotas = Rotas.new(map)
	rk = rocha_op(pal, sub)
	tj = alvenaria_op(pal, sub)

static func rocha_op(p: Dictionary, s: bool) -> Dictionary:
	return {"pedra": p["pedra"], "musgo": p.get("musgo_f", 0.35 if s else 0.55), "musgo_cor": p["grama"][1], "altura_tom": 3.0 if s else 1.2}

static func alvenaria_op(p: Dictionary, s: bool) -> Dictionary:
	return {"pedra": p["pedra"], "musgo": p.get("musgo_f", 0.3 if s else 0.6), "musgo_cor": p["grama"][1], "altura_tom": 3.0}

## Põe uma peça: lugar, giro em graus, escala, opções, sombra, alcance, quanto afunda, inclinação.
func p(mid: String, x: float, z: float, giro := 0.0, e: Variant = 1.0, op := {}, som := true, alc := 0.0, afunda := 0.0, incl := Vector3.ZERO) -> void:
	var t: Transform3D = sc.em(Vector3(x, sc.terrain.height(x, z) - afunda, z), giro, e)
	if incl != Vector3.ZERO:
		t.basis = Basis.from_euler(incl) * t.basis
	sc.put(mid, t, op, som, alc)

func luz(x: float, y: float, z: float, cor: Color, energia := 1.6, alcance := 9.0) -> void:
	var l := OmniLight3D.new()
	l.light_color = cor
	l.light_energy = energia
	l.omni_range = alcance
	l.omni_attenuation = 1.1
	if id == "oficina_soterrada":
		# poças de luz largas e cheias: é a luz que desenha o lugar
		l.light_energy = energia * 1.9
		l.omni_range = alcance * 1.25
		l.omni_attenuation = 0.8
	l.light_specular = 0.0
	l.distance_fade_enabled = true
	l.distance_fade_begin = 46.0
	l.distance_fade_length = 14.0
	l.position = Vector3(x, sc.terrain.height(x, z) + y, z)
	sc.add_child(l)
	luzes += 1

func r(a: float, b: float) -> float:
	return rng.randf_range(a, b)

func de(l: Array) -> Variant:
	return l[rng.randi() % l.size()]

func anel(c: Vector2, raio: float) -> Vector2:
	var a := rng.randf() * TAU
	return c + Vector2(cos(a), sin(a)) * raio * sqrt(rng.randf_range(0.12, 1.0))

func arvore(tipo: String, x: float, z: float, k := 1.0) -> void:
	var info: Dictionary = kit.TIPOS[tipo]
	var mid: String = N + str(de(info["ids"]))
	kit._arvore(sc, mid, Vector3(x, sc.terrain.height(x, z) - 0.12, z), rng.randf() * 360.0, k * float(info["tam"]) * r(0.9, 1.2) / MM.caixa(mid).size.y, kit._op_arvore(info, pal, rng.randi() % 8), info, true)

## Miudezas de pé de grupo: samambaias, cogumelos, trevos, flores e pedrinhas. Tudo abaixo do joelho.
func miudezas(c: Vector2, raio: float, n: int) -> void:
	for k in n:
		var q := anel(c, raio)
		if livre.relva(q.x, q.y) < 0.4:
			continue
		var g := rng.randf() * 360.0
		if sub:
			var cor: Color = de(pal["cristais"])
			match rng.randi() % 5:
				0, 1: p(N + "Mushroom_Common", q.x, q.y, g, r(0.8, 1.9), kit._luminoso(cor), false, 60.0)
				2: p("rochas/cascalho_%d" % de([1, 2, 4, 5]), q.x, q.y, g, r(0.4, 0.75), rk, false, 60.0, 0.04)
				3: p(N + "Fern_1", q.x, q.y, g, r(0.12, 0.24), {"planta": pal["planta"]}, false, 60.0)
				4: p(N + "Fern_1", q.x, q.y, g, r(0.14, 0.22), {"planta": pal["planta"]}, false, 60.0)
			continue
		match rng.randi() % 7:
			0, 1: p(N + "Fern_1", q.x, q.y, g, r(0.16, 0.32), {"balanco": 0.03}, false, 65.0)
			2: p(N + "Mushroom_Common", q.x, q.y, g, r(0.8, 1.5), {}, false, 50.0)
			3: p(N + "Clover_2", q.x, q.y, g, r(0.5, 0.85), {}, false, 50.0)
			4: p(N + "Plant_1", q.x, q.y, g, r(0.6, 1.0), {}, false, 50.0)
			5: p(N + str(de(["Flower_3_Group", "Flower_4_Single", "Clover_1"])), q.x, q.y, g, r(0.35, 0.6), {}, false, 50.0)
			6: p("rochas/pintada_%d" % de([1, 3, 5]), q.x, q.y, g, r(0.18, 0.4), rk, false, 70.0, 0.08)

## Árvore seca tombada, meio enterrada, com orelhas-de-pau: tronco caído ou raiz grossa.
func tronco(x: float, z: float, giro: float, tam: float) -> void:
	var mid := N + "DeadTree_%d" % (rng.randi() % 4 + 1)
	var cx := MM.caixa(mid)
	var e := tam / cx.size.y
	var b := Basis(Vector3.UP, deg_to_rad(giro)) * Basis(Vector3.RIGHT, 1.47) * Basis.from_scale(Vector3(e * 1.5, e, e * 1.5))
	sc.put(mid, Transform3D(b, Vector3(x, sc.terrain.height(x, z) + 0.12, z)), {"casca": pal["casca"], "musgo": 0.7, "musgo_cor": pal["grama"][1]}, true, 90.0)
	var d := Vector2(sin(deg_to_rad(giro)), cos(deg_to_rad(giro)))
	for k in 3:
		var q := Vector2(x, z) + d * (0.5 + k * 0.6)
		p(N + "Mushroom_Laetiporus", q.x, q.y, giro + 80.0, r(0.35, 0.6), kit._luminoso(de(pal["cristais"])) if sub else {}, false, 50.0, -0.3)

func juncos(c: Vector2, raio: float, n: int, alto := 1.0) -> void:
	for k in n:
		var q := anel(c, raio)
		var g := rng.randf() * 360.0
		if k % 4 == 0:
			p("hexa/waterplant_" + str(de(["B", "C", "A"])), q.x, q.y, g, r(0.55, 0.95) * alto, {"tinta": Color(0.86, 1.05, 0.72)}, false, 75.0, 0.05)
		else:
			p(N + ("Grass_Wispy_Tall" if k % 2 else "Grass_Common_Tall"), q.x, q.y, g, Vector3(0.9, r(0.8, 1.35) * alto, 0.9), {"relva": 1, "tinta": (pal["grama"][2] if k % 3 else pal["arbusto"][2]) * 1.05}, false, 70.0, 0.05)

func pedra(x: float, z: float, tam: float, alta := false) -> void:
	p("rochas/pintada_%d" % (2 if alta else de([1, 3, 4, 5])), x, z, rng.randf() * 360.0, tam * (0.5 if not alta else 0.33), rk, true, 0.0 if tam > 1.4 else 90.0, tam * 0.08, Vector3(r(-0.08, 0.08), 0, r(-0.08, 0.08)))

# ---------------- grupos ----------------
func g_bosque(c: Vector2, R: float) -> void:
	var tp: Array = {"brejo_bombas": ["tree_willow", "tree_willow", "tree_willow", "tree_dead"], "canais_eclusa": ["tree_willow", "tree_willow", "tree_birch", "tree_round"]}.get(id, ["tree_round", "tree_round", "tree_birch", "tree_pine"])
	var n := 3 + rng.randi() % 3
	var a0 := rng.randf() * TAU
	for k in n:
		var q := c + Vector2.from_angle(a0 + k * TAU / n + r(-0.4, 0.4)) * R * r(0.35, 0.72)
		arvore(tp[k % tp.size()], q.x, q.y, r(0.85, 1.25))
	pedra(c.x, c.y, r(1.6, 2.6), rng.randf() < 0.5)
	tronco(c.x + R * 0.3, c.y - R * 0.2, rng.randf() * 360.0, r(4.0, 5.5))
	for k in 4:
		var q := anel(c, R * 0.95)
		p(N + str(de(["Bush_Common", "Bush_Common_Flowers", "Plant_1_Big"])), q.x, q.y, rng.randf() * 360.0, r(0.5, 0.95), kit._op_arvore(kit.TIPOS["bush"], pal, k), true, 90.0)
	miudezas(c, R * 1.15, 22)

func g_pedras(c: Vector2, R: float) -> void:
	pedra(c.x, c.y, r(3.0, 4.4), true)
	for k in 5:
		var q := c + Vector2.from_angle(k * 1.3 + c.x) * r(1.2, R * 0.75)
		pedra(q.x, q.y, r(0.9, 2.2), k == 0)
	if not sub:
		var q := anel(c, R * 0.6)
		arvore("tree_pine" if id == "estrada_velha" else "tree_dead", q.x, q.y, r(0.7, 0.95))
	miudezas(c, R * 1.1, 16)

func g_juncal(c: Vector2, R: float) -> void:
	juncos(c, R, 34, 1.15)
	for k in 3:
		var q := anel(c, R * 0.9)
		pedra(q.x, q.y, r(0.6, 1.3))
	if rng.randf() < 0.6:
		tronco(c.x, c.y, rng.randf() * 360.0, r(4.0, 6.0))
	miudezas(c, R, 8)

func g_tronco(c: Vector2, R: float) -> void:
	tronco(c.x, c.y, rng.randf() * 360.0, r(6.5, 8.5))
	arvore("tree_dead", c.x + 1.8, c.y + 1.4, r(0.8, 1.1))
	p("terreno/hollow_trunk", c.x - 1.6, c.y + 1.2, rng.randf() * 360.0, 1.7, {"musgo": 0.6}, true, 90.0)
	p("terreno/stump", c.x + 0.4, c.y - 2.0, rng.randf() * 360.0, 1.8, {}, true, 90.0)
	miudezas(c, R, 20)

func g_ruina(c: Vector2, R: float) -> void:
	var g := rng.randf() * 360.0
	var eixo := Vector2.from_angle(deg_to_rad(-g))
	var lado := Vector2(-eixo.y, eixo.x)
	p("ruinas/alicerce", c.x, c.y, g, r(0.9, 1.15), tj, true, 0.0, 0.15)
	var a := c + lado * 2.6
	p("ruinas/coluna", a.x, a.y, g, r(0.9, 1.1), tj, true, 0.0, 0.1)
	a = c + lado * 2.6 + eixo * 2.6
	p("ruinas/coluna_quebrada", a.x, a.y, g + 20.0, r(0.8, 1.1), tj, true, 0.0, 0.1)
	a = c - eixo * 2.7 + lado * 1.4
	p("ruinas/fuste", a.x, a.y, g + 60.0, 1.0, tj, true, 0.0, -0.36, Vector3(1.55, 0.3, 0))
	a = c - lado * 2.6 + eixo * 1.4
	p("ruinas/mureta", a.x, a.y, g + 8.0, Vector3(0.7, 0.6, 1.0), tj, true, 0.0, 0.2)
	for k in 3:
		var q := anel(c, R * 0.8)
		p("rochas/cascalho_%d" % de([1, 2, 4, 5]), q.x, q.y, rng.randf() * 360.0, r(0.6, 1.0), rk, true, 80.0, 0.05)
	if sub:
		p("cripta/skull", c.x + 1.0, c.y + 0.6, 40.0, 0.3, {}, true, 60.0)
		p("cripta/candle_triple", c.x + 0.4, c.y - 1.2, 0.0, 0.7, {}, false, 60.0)
		luz(c.x, 1.6, c.y, Color("#ffb060"), 1.6, 8.0)
	else:
		p(N + "Bush_Common_Flowers", c.x + 1.6, c.y - 1.0, g, 0.7, kit._op_arvore(kit.TIPOS["bush"], pal, 1), true, 90.0)
	miudezas(c, R * 1.1, 16)

func g_cogumelos(c: Vector2, R: float) -> void:
	# bosque de cogumelos gigantes, acesos por baixo
	var cor: Color = de(pal["cristais"])
	for k in 5:
		var q := c + Vector2.from_angle(k * 2.4 + c.y) * (0.6 + R * 0.17 * k)
		p(N + "Mushroom_Common", q.x, q.y, rng.randf() * 360.0, r(3.4, 5.4) * (1.35 if k == 0 else 1.0), {"tinta": cor.lerp(Color.WHITE, 0.35) * Color(1.05, 1.05, 1.05), "emissao": cor * 0.42}, true, 0.0, 0.1)
	luz(c.x, 2.2, c.y, cor, 2.6, 11.0)
	miudezas(c, R * 1.2, 26)

func g_cristais(c: Vector2, R: float) -> void:
	var cor: Color = de(pal["cristais"])
	for k in 5:
		var q := c + Vector2.from_angle(k * 2.4 + c.y) * R * 0.17 * k
		kit._cristal(sc, pal, 4 * (rng.randi() % 9) + 1, Vector3(q.x, sc.terrain.height(q.x, q.y), q.y), rng.randf() * 360.0, r(2.3, 3.2) if k == 0 else r(1.0, 1.8), cor)
	p("rochas/laje_%d" % de([1, 5]), c.x - 1.2, c.y - 1.0, rng.randf() * 360.0, 0.55, rk, true, 0.0, 0.5)
	luz(c.x, 1.8, c.y, cor, 3.0, 12.0)
	miudezas(c, R * 1.1, 14)

func g_pontas(c: Vector2, R: float) -> void:
	# mata de estalagmites em volta de um rochedo alto
	p("rochas/penhasco_%d" % de([1, 2, 3]), c.x, c.y, rng.randf() * 360.0, r(0.7, 1.05), rk, true, 0.0, 0.4)
	for k in 4:
		var q := c + Vector2.from_angle(k * 1.57 + c.x) * R * r(0.45, 0.72)
		p("rochas/pontas_%d" % (rng.randi() % 6 + 1), q.x, q.y, rng.randf() * 360.0, r(0.6, 1.1), rk, true, 0.0, 0.2)
	for k in 3:
		var q := anel(c, R)
		p("rochas/cascalho_%d" % de([1, 2, 4, 5]), q.x, q.y, rng.randf() * 360.0, r(0.7, 1.1), rk, true, 80.0, 0.05)
	var cor: Color = de(pal["cristais"])
	kit._cristal(sc, pal, 1, Vector3(c.x + 1.8, sc.terrain.height(c.x + 1.8, c.y + 1.4), c.y + 1.4), 30.0, r(0.8, 1.3), cor)
	luz(c.x + 1.6, 1.4, c.y + 1.4, cor, 2.4, 10.0)
	miudezas(c, R * 1.1, 14)

func g_mina(c: Vector2, R: float) -> void:
	# boca de galeria abandonada: escoras em fila, trilho, vagonete e lampião
	var g := rng.randf() * 360.0
	var d := Vector2(sin(deg_to_rad(g)), cos(deg_to_rad(g)))
	var l := Vector2(d.y, -d.x)
	for k in 3:
		var q := c + d * (k * 2.6 - 2.6)
		p("mina/escora_%02d" % de([11, 12, 14]), q.x, q.y, g, 1.0, {}, true, 0.0, 0.05, Vector3(0, 0, r(-0.04, 0.04)))
		p("mina/trilho", q.x, q.y, g, 1.32, {}, false, 70.0, 0.62, Vector3.ZERO)
	p("mina/vagonete", c.x, c.y, g, 0.95, {}, true, 0.0, -0.12)
	p("rochas/cascalho_2", c.x, c.y, g, 0.42, rk, false, 70.0, -0.95)
	p("mina/lampiao", c.x + d.x * 2.6, c.y + d.y * 2.6, g, 0.7, {}, false, 80.0, -2.6)
	luz(c.x + d.x * 2.6, 2.4, c.y + d.y * 2.6, Color("#ffbe6c"), 2.6, 10.0)
	var q2 := c + l * 3.0
	p("rochas/laje_%d" % de([1, 3, 5]), q2.x, q2.y, g, 0.7, rk, true, 0.0, 0.5)
	q2 = c - l * 3.0
	p("masmorra/" + str(de(["crates_stacked", "barrel_small_stack", "keg"])), q2.x, q2.y, g + 90.0, 0.8, {}, true, 90.0)
	q2 = c - l * 2.8 + d * 2.2
	p(A + "Crate_Metal", q2.x, q2.y, g + 20.0, 1.1, {}, true, 80.0)
	miudezas(c, R, 10)

func g_sucata(c: Vector2, R: float) -> void:
	var g := rng.randf() * 360.0
	p("cidade/toldo", c.x, c.y, g, 1.0, {"pano": Color("#d08c5c")}, true)
	var t: Transform3D = sc.em(Vector3(c.x, sc.terrain.height(c.x, c.y), c.y), g)
	for it in [["Workbench", 0.0, -0.5, 0.0, 1.25], ["Anvil", 1.3, 0.9, 30.0, 1.4], ["Barrel_Holder", -1.4, -0.6, 90.0, 1.2], ["Chain_Coil", -1.0, 1.1, 0.0, 1.4], ["Crate_Metal", 2.6, -0.4, 15.0, 1.1], ["Cage_Small", 2.6, -0.4, 40.0, 1.3], ["Bucket_Metal", 0.6, 1.5, 0.0, 1.3]]:
		var y := 1.2 if it[0] == "Cage_Small" else 0.0
		sc.put(A + str(it[0]), t * sc.em(Vector3(it[1], y, it[2]), it[3], it[4]), {}, true, 85.0)
	p("hexa/wheelbarrow", c.x - R * 0.55, c.y + 1.0, g + 60.0, 0.55, {}, true, 85.0)
	p("mina/lampiao2", c.x, c.y, g, 0.6, {}, false, 80.0, -2.5)
	luz(c.x, 2.4, c.y, Color("#ffbe6c"), 2.4, 9.0)
	miudezas(c, R, 8)

func g_parada(c: Vector2, R: float) -> void:
	# parada de viajante: toldo, carroça, mantimentos e fogueira apagada
	var g := rng.randf() * 360.0
	p("cidade/" + str(de(["tenda", "toldo"])), c.x, c.y, g, 0.95, {"pano": de([Color("#e8a070"), Color("#8cb8b4"), Color("#e8c880")])}, true)
	var t: Transform3D = sc.em(Vector3(c.x, sc.terrain.height(c.x, c.y), c.y), g)
	sc.put(V + "Prop_Wagon", t * sc.em(Vector3(3.6, 0, 0.6), 70.0, 1.0), {}, true)
	for it in [["Barrel", -1.5, 0.4, 0.0, 1.25], ["Crate_Wooden", -0.6, -0.8, 10.0, 1.0], ["Bag", 0.5, -0.6, 40.0, 1.3], ["FarmCrate_Apple", 1.4, -0.3, 20.0, 1.2], ["Bench", 0.0, 2.2, 0.0, 1.0]]:
		sc.put(A + str(it[0]), t * sc.em(Vector3(it[1], 0, it[2]), it[3], it[4]), {}, true, 85.0)
	miudezas(c, R, 12)

# cidades
func g_feira(c: Vector2, R: float) -> void:
	var g: float = de([0.0, 90.0, 180.0, 270.0]) + r(-12.0, 12.0)
	p("cidade/" + str(de(["barraca", "toldo", "barraca"])), c.x, c.y, g, 0.85, {"pano": de([Color("#e8845c"), Color("#7cb8c0"), Color("#ecc868"), Color("#c48cc0")])})
	var t: Transform3D = sc.em(Vector3(c.x, sc.terrain.height(c.x, c.y), c.y), g)
	var i := 0
	for it in [["FarmCrate_Apple", -0.8, 1.7], ["FarmCrate_Carrot", 0.2, 1.8], ["Bag", 1.2, 1.6], ["Barrel_Apples", 1.9, 0.6], ["Vase_4", -1.9, 0.7], ["Crate_Wooden", -1.8, -0.5]]:
		i += 1
		sc.put(A + str(it[0]), t * sc.em(Vector3(it[1], 0, it[2]), i * 40.0, 1.15), {}, true, 80.0)

func g_canteiro(c: Vector2, R: float) -> void:
	var fl: String = de(["Flower_3_Group", "Flower_3_Single", "Flower_4_Single"])
	for k in 12:
		var q := c + Vector2.from_angle(k * TAU / 12.0) * 1.7
		p("rochas/pintada_%d" % (k % 5 + 1), q.x, q.y, k * 77.0, 0.24, rk, true, 80.0, 0.06)
	for k in 16:
		var q := anel(c, 1.45)
		p(N + fl, q.x, q.y, rng.randf() * 360.0, r(0.36, 0.55), {}, false, 80.0)
	arvore("tree_birch", c.x, c.y, r(0.55, 0.7))
	p(A + "Bench", c.x, c.y + 2.3, 0.0, 1.0, {}, true, 80.0)

func g_jardim(c: Vector2, R: float) -> void:
	arvore(de(["tree_round", "tree_birch"]), c.x, c.y, r(0.8, 1.0))
	for k in 5:
		var q := c + Vector2.from_angle(k * 1.3 + c.x) * r(1.4, R * 0.85)
		p(N + str(de(["Bush_Common_Flowers", "Bush_Common"])), q.x, q.y, rng.randf() * 360.0, r(0.45, 0.8), kit._op_arvore(kit.TIPOS["bush"], pal, k), true, 90.0)
	pedra(c.x + 1.2, c.y - 1.0, r(0.8, 1.4))
	miudezas(c, R * 1.2, 18)

func g_poco(c: Vector2, _R: float) -> void:
	p("cidade/poco", c.x, c.y, rng.randf() * 360.0, 0.9)
	p(A + "Bucket_Wooden_1", c.x + 1.6, c.y + 0.8, 20.0, 1.3, {}, true, 80.0)
	p("hexa/wheelbarrow", c.x - 1.8, c.y + 1.0, 60.0, 0.5, {}, true, 80.0)

func g_barcos(c: Vector2, _R: float) -> void:
	p("agua/barco", c.x, c.y, 35.0, 0.85, {}, true, 0.0, -0.05, Vector3(0, 0, 0.16))
	p(A + "Barrel", c.x + 2.0, c.y - 0.8, 0.0, 1.25, {}, true, 80.0)
	p("terreno/bridge_log_post_support", c.x - 2.0, c.y + 1.2, 0.0, 1.6, {}, true, 80.0)
	p(A + "Chain_Coil", c.x - 1.6, c.y + 1.6, 0.0, 1.3, {}, true, 80.0)

# ---------------- marcos ----------------
func m_circulo(c: Vector2, _R: float) -> void:
	p("ruinas/circulo", c.x, c.y, rng.randf() * 360.0, 1.15, tj, true, 0.0, 0.35)
	if sub:
		kit._cristal(sc, pal, 1, Vector3(c.x, sc.terrain.height(c.x, c.y) + 0.35, c.y), 0.0, 2.4, pal["cristais"][0])
		luz(c.x, 2.4, c.y, pal["cristais"][0], 3.4, 14.0)
	else:
		p("ruinas/estatua", c.x, c.y, rng.randf() * 360.0, 1.0, tj, true, 0.0, -0.3)
	miudezas(c, 8.0, 26)

func m_templo(c: Vector2, _R: float) -> void:
	p("ruinas/templo2", c.x, c.y, rng.randf() * 360.0, 1.1, tj, true, 0.0, 0.25)
	luz(c.x, 3.0, c.y, pal["cristais"][0] if sub else Color("#ffd890"), 3.0 if sub else 1.0, 13.0)
	kit._cristal(sc, pal, 1, Vector3(c.x, sc.terrain.height(c.x, c.y) + 2.0, c.y), 0.0, 1.1, pal["cristais"][0])
	_ruina_solta(c, 7.5)

func m_anfiteatro(c: Vector2, _R: float) -> void:
	p("ruinas/templo1", c.x, c.y, rng.randf() * 360.0, 1.1, tj, true, 0.0, 0.3)
	luz(c.x, 2.4, c.y, pal["cristais"][0] if sub else Color("#ffd890"), 2.6 if sub else 0.8, 13.0)
	_ruina_solta(c, 8.5)

func m_catedral(c: Vector2, _R: float) -> void:
	p("ruinas/catedral", c.x, c.y, de([0.0, 90.0, 200.0]), 0.85, tj, true, 0.0, 0.2)
	luz(c.x, 3.0, c.y, pal["cristais"][0] if sub else Color("#ffd890"), 3.4 if sub else 1.0, 16.0)
	_ruina_solta(c, 10.0)

func m_arco(c: Vector2, _R: float) -> void:
	p("ruinas/arco", c.x, c.y, rng.randf() * 360.0, 1.15, tj, true, 0.0, 0.2)
	if sub:
		luz(c.x, 3.0, c.y, pal["cristais"][0], 2.8, 13.0)
	_ruina_solta(c, 6.5)

func m_colosso(c: Vector2, _R: float) -> void:
	p("ruinas/farol", c.x, c.y, rng.randf() * 360.0, 1.25, tj, true, 0.0, 0.1)
	luz(c.x + 0.6, 7.0, c.y, Color("#ffc878"), 3.0, 15.0)
	_ruina_solta(c, 6.0)

## Forja da Oficina: a casa do ferreiro em brasa, com cadinhos acesos, bigornas e lampiões em volta.
func m_forja(c: Vector2, _R: float) -> void:
	var g := rng.randf() * 360.0
	p("hexa/forja", c.x, c.y, g, 1.15, {"tinta": Color(1.12, 1.0, 0.95)}, true, 0.0, 0.05)
	var t: Transform3D = sc.em(Vector3(c.x, sc.terrain.height(c.x, c.y), c.y), g)
	for it in [["Cauldron", 4.6, 2.2, 0.0, 1.9], ["Cauldron", 5.2, -1.2, 0.0, 1.5], ["Anvil", 2.8, 4.6, 30.0, 1.7], ["Workbench", -3.6, 4.4, 180.0, 1.3], ["Crate_Metal", -4.8, 1.0, 15.0, 1.3], ["Chain_Coil", -4.6, 2.6, 0.0, 1.6], ["Barrel_Holder", 0.4, 5.2, 0.0, 1.3], ["Shield_Wooden", -3.4, 5.4, 60.0, 1.2]]:
		sc.put(A + str(it[0]), t * sc.em(Vector3(it[1], 0, it[2]), it[3], it[4]), {}, true, 90.0)
	for k in [[4.6, 2.2, 1.9], [5.2, -1.2, 1.5]]:
		var cx := MM.caixa(A + "Cauldron")
		var b: Vector3 = t * Vector3(k[0], cx.end.y * float(k[2]) * 0.86, k[1])
		_lamina(_disco(cx.size.x * float(k[2]) * 0.36), b.x, b.y, b.z, sc.mat_lava())
	luz(c.x + 0.4, 5.4, c.y + 0.4, Color("#ffb45c"), 3.4, 15.0)
	var f := t * Vector3(4.8, 0, 1.4)
	luz(f.x, 2.6, f.z, Color("#ff8a3c"), 4.2, 12.0)
	miudezas(c, 7.0, 10)

## Roda-d'água seca da Oficina: a engrenagem grande em pé entre escoras, com a menor encostada.
func m_roda(c: Vector2, _R: float) -> void:
	var g := rng.randf() * 360.0
	var t: Transform3D = sc.em(Vector3(c.x, sc.terrain.height(c.x, c.y), c.y), g)
	var cor := {"tinta": Color(1.25, 1.05, 0.85)}
	sc.put("hexa/roda", t * sc.em(Vector3(0, 3.6, 0), 0.0, 1.55), cor, true)
	sc.put("hexa/roda", t * Transform3D(Basis.from_euler(Vector3(0.0, 0.5, 0.0)) * Basis.from_euler(Vector3(-0.32, 0, 0)) * Basis.from_scale(Vector3.ONE * 0.85), Vector3(4.0, 1.9, 2.0)), cor, true)
	for l in [-1.0, 1.0]:
		sc.put("mina/escora_%02d" % de([11, 12, 14]), t * sc.em(Vector3(0, -0.05, float(l) * 2.3), 0.0, 1.35), {}, true)
		sc.put("masmorra/pillar", t * sc.em(Vector3(float(l) * 5.0, -0.3, -2.4), 0.0, 1.0), {"pedra": pal["pedra"]}, true)
		var v := t * Vector3(float(l) * 3.4, 0, 3.4)
		p("cripta/lantern_standing", v.x, v.z, g, 0.9, {"emissao": Color(0.14, 0.08, 0.03)}, true, 90.0)
		luz(v.x, 1.6, v.z, Color("#ffbe6c"), 2.8, 10.0)
	for it in [["Crate_Metal", -3.0, 2.2, 20.0, 1.3], ["Barrel", -4.0, 1.0, 0.0, 1.4], ["Chain_Coil", 1.6, 3.6, 0.0, 1.7], ["Bucket_Metal", 0.2, 3.4, 0.0, 1.5]]:
		sc.put(A + str(it[0]), t * sc.em(Vector3(it[1], 0, it[2]), it[3], it[4]), {}, true, 90.0)
	kit._cristal(sc, pal, 1, t * Vector3(-4.8, 0, -4.4), 30.0, 1.8, pal["cristais"][1])
	var cr := t * Vector3(-4.4, 0, -3.6)
	luz(cr.x, 1.8, cr.z, pal["cristais"][1], 3.0, 11.0)
	miudezas(c, 6.5, 14)

## Boca de mina com o monte de pedra, trilho saindo e veio de cristal aceso.
func m_mina(c: Vector2, _R: float) -> void:
	var g := rng.randf() * 360.0
	p("hexa/mina", c.x, c.y, g, 1.2, {"tinta": Color(1.08, 1.0, 1.0)}, true, 0.0, 0.1)
	var t: Transform3D = sc.em(Vector3(c.x, sc.terrain.height(c.x, c.y), c.y), g)
	for k in 3:
		kit._cristal(sc, pal, 1, t * Vector3(-4.6 + k * 0.9, 0, 3.4 + k * 1.1), k * 80.0, 2.0 - k * 0.5, pal["cristais"][1])
	var q := t * Vector3(-4.0, 0, 4.4)
	luz(q.x, 2.0, q.z, pal["cristais"][1], 3.2, 12.0)
	q = t * Vector3(3.6, 0, 5.0)
	p("mina/vagonete", q.x, q.z, g + 70.0, 1.0, {}, true, 0.0, -0.1)
	luz(q.x, 2.8, q.z, Color("#ffbe6c"), 3.2, 12.0)
	miudezas(c, 6.8, 12)

func _ruina_solta(c: Vector2, raio: float) -> void:
	for k in 7:
		var q := c + Vector2.from_angle(k * 0.9 + c.x) * raio * r(0.8, 1.05)
		match k % 4:
			0: p("ruinas/coluna_quebrada", q.x, q.y, rng.randf() * 360.0, r(0.7, 1.0), tj, true, 0.0, 0.2)
			1: p("ruinas/fuste", q.x, q.y, rng.randf() * 360.0, r(0.7, 1.0), tj, true, 90.0, -0.3, Vector3(1.55, 0.4 * k, 0))
			2: p("rochas/cascalho_%d" % de([1, 2, 4, 5]), q.x, q.y, rng.randf() * 360.0, 1.0, rk, true, 80.0, 0.05)
			3: pedra(q.x, q.y, r(1.0, 2.2))
	miudezas(c, raio * 1.15, 26)

const MARCOS := {
	"estrada_velha": [["m_arco", 8.0], ["m_circulo", 8.0]],
	"brejo_bombas": [["m_catedral", 11.5], ["m_circulo", 8.0], ["m_arco", 8.0], ["m_colosso", 6.5]],
	"canais_eclusa": [["m_arco", 8.0], ["m_anfiteatro", 9.0], ["m_colosso", 6.5], ["m_catedral", 11.5]],
	"oficina_soterrada": [["m_forja", 7.5], ["m_roda", 7.0], ["m_forja", 7.5], ["m_mina", 7.0], ["m_roda", 7.0], ["m_catedral", 11.5], ["m_colosso", 6.5], ["m_arco", 8.0], ["m_anfiteatro", 9.0]],
	"galerias_eco": [["m_catedral", 11.5], ["m_circulo", 8.0], ["m_templo", 8.0], ["m_arco", 8.0], ["m_circulo", 8.0]],
	"cava_primeira": [["m_catedral", 11.5], ["m_colosso", 6.5], ["m_templo", 8.0], ["m_arco", 8.0], ["m_anfiteatro", 9.0], ["m_circulo", 8.0]],
}
## grupo -> [raio, peso]
const GRUPOS := {
	"estrada_velha": [["g_bosque", 5.5, 6], ["g_pedras", 4.0, 3], ["g_tronco", 4.0, 2], ["g_ruina", 4.5, 1], ["g_parada", 4.5, 1]],
	"brejo_bombas": [["g_bosque", 5.5, 7], ["g_juncal", 4.0, 5], ["g_tronco", 4.0, 3], ["g_ruina", 4.5, 2], ["g_pedras", 4.0, 1]],
	"canais_eclusa": [["g_bosque", 5.0, 5], ["g_ruina", 4.5, 4], ["g_juncal", 4.0, 3], ["g_pedras", 4.0, 2], ["g_parada", 4.5, 1], ["g_tronco", 4.0, 1]],
	"oficina_soterrada": [["g_mina", 5.0, 6], ["g_sucata", 4.5, 4], ["g_pontas", 5.0, 3], ["g_ruina", 4.5, 2], ["g_cristais", 3.6, 2]],
	"galerias_eco": [["g_cogumelos", 4.5, 6], ["g_cristais", 3.8, 5], ["g_pontas", 5.0, 3], ["g_ruina", 4.5, 2]],
	"pedrambar": [["g_feira", 2.6, 4], ["g_canteiro", 2.2, 4], ["g_poco", 2.6, 1], ["g_jardim", 3.0, 2]],
	"vau_de_nacar": [["g_feira", 2.6, 3], ["g_canteiro", 2.2, 5], ["g_poco", 2.6, 1], ["g_jardim", 3.4, 5], ["g_barcos", 3.2, 1]],
	"cava_primeira": [["g_pontas", 5.0, 7], ["g_ruina", 4.5, 3], ["g_cristais", 3.6, 3], ["g_tronco", 4.0, 1]],
}

## Marcos primeiro, perto (mas fora) dos caminhos para serem vistos; depois os grupos, com clareiras entre eles.
func povoa() -> void:
	for c in sc.terrain.pocas:
		usados.append([c[0], float(c[1]) + 1.0])
	for m in MARCOS.get(id, []):
		var R: float = m[1]
		for t in 500:
			var c := Vector2(rng.randf_range(R, rotas.w - R), rng.randf_range(R, rotas.h - R))
			var f := rotas.folga(c.x, c.y)
			if f < R or f > R + 5.0 or not _cabe(usados, c, R, 34.0 if t < 300 else 20.0, "m"):
				continue
			usados.append([c, R, "m"])
			livre.tapa(c, R * 0.62)
			call(str(m[0]), c, R)
			break
	var saco := []
	for g in GRUPOS.get(id, []):
		for k in int(g[2]):
			saco.append(g)
	if saco.is_empty():
		return
	var alvo := int(rotas.w * rotas.h / ((170.0 if id == "oficina_soterrada" else 240.0) if sub else (90.0 if map.get("city", false) else 215.0)))
	var feitos := 0
	for t in alvo * 26:
		if feitos >= alvo:
			break
		var g: Array = saco[rng.randi() % saco.size()]
		var R: float = g[1] * r(0.85, 1.1)
		var c := Vector2(rng.randf_range(2.0, rotas.w - 2.0), rng.randf_range(2.0, rotas.h - 2.0))
		# clareiras: onde o ruído largo é baixo não entra grupo
		if sc.terrain.noise.get_noise_2d(c.x * 0.8 + 900.0, c.y * 0.8) < -0.12:
			continue
		if rotas.folga(c.x, c.y) < R or not _cabe(usados, c, R, 2.5, ""):
			continue
		usados.append([c, R])
		feitos += 1
		if str(g[0]) != "g_juncal":
			livre.tapa(c, 0.8)
		call(str(g[0]), c, R)

func _cabe(usados: Array, c: Vector2, R: float, dist: float, tipo: String) -> bool:
	for u in usados:
		var d := c.distance_to(u[0])
		if d < R + float(u[1]) + (dist if tipo == "" or u.size() > 2 else 1.0):
			return false
	return true

# ---------------- campos ----------------
## Vegetação rasteira em manchas largas nas áreas abertas (inclusive onde os bandos andam): só o que fica abaixo do
## joelho e se atravessa sem estranhar. Uma espécie por mancha, densa no meio, com intervalos limpos.
func campos() -> void:
	var n := int(rotas.w * rotas.h / (210.0 if not sub else 260.0))
	for k in n:
		var c := Vector2(rng.randf_range(2.0, rotas.w - 2.0), rng.randf_range(2.0, rotas.h - 2.0))
		if sc.terrain.noise.get_noise_2d(c.x * 1.3 - 400.0, c.y * 1.3) < -0.05 or livre.relva(c.x, c.y) < 0.6:
			continue
		var R := r(1.6, 3.8)
		var tipo := rng.randi() % 7
		var cor: Color = de(pal["cristais"])
		for m in int(R * R * 2.6) + 4:
			var q := c + Vector2.from_angle(rng.randf() * TAU) * rng.randf() * R
			if livre.relva(q.x, q.y) < 0.5:
				continue
			var g := rng.randf() * 360.0
			if sub:
				match tipo:
					0, 1, 2: p(N + "Mushroom_Common", q.x, q.y, g, r(0.6, 1.5), kit._luminoso(cor), false, 60.0)
					3: p("rochas/cascalho_%d" % de([1, 2, 4, 5]), q.x, q.y, g, r(0.3, 0.6), rk, false, 60.0, 0.05)
					4: p(N + "Fern_1", q.x, q.y, g, r(0.12, 0.24), {"planta": pal["planta"]}, false, 60.0)
					_: p(N + "Grass_Wispy_Tall", q.x, q.y, g, Vector3(0.8, r(0.45, 0.8), 0.8), {"relva": 1, "tinta": pal["grama"][2]}, false, 60.0, 0.05)
				continue
			match tipo:
				0, 1: p(N + "Fern_1", q.x, q.y, g, r(0.14, 0.26), {"balanco": 0.03}, false, 65.0)
				2, 3: p(N + ("Grass_Wispy_Tall" if m % 2 else "Grass_Common_Tall"), q.x, q.y, g, Vector3(0.8, r(0.45, 0.8), 0.8), {"relva": 1, "tinta": pal["grama"][2 if m % 3 else 3] * 1.05}, false, 70.0, 0.05)
				4: p(N + ("Flower_3_Group" if m % 2 else "Flower_3_Single"), q.x, q.y, g, r(0.34, 0.5), {}, false, 65.0)
				5: p(N + "Flower_4_Single", q.x, q.y, g, r(0.34, 0.5), {}, false, 65.0)
				6: p(N + ("Mushroom_Common" if m % 3 == 0 else "Clover_1"), q.x, q.y, g, r(0.6, 1.1), {}, false, 55.0)

# ---------------- vazios ----------------
const VAZIOS := {
	# touceiras fora das linhas de andar (peso por tipo) e tapetes baixos por onde se anda
	"estrada_velha": [["flores", "flores", "arbustos", "pedras", "tronco", "ruina", "arbustos"], ["flor", "flor", "trevo", "samambaia", "capim"]],
	"brejo_bombas": [["juncal", "juncal", "juncal", "pedras", "tronco", "arbustos", "flores", "ruina"], ["capim", "capim", "samambaia", "cogumelo", "flor"]],
	"canais_eclusa": [["ruina", "ruina", "juncal", "juncal", "flores", "arbustos", "pedras", "tronco"], ["capim", "flor", "flor", "trevo", "samambaia"]],
}

## Enche os trechos de relva que ficaram vazios: uma malha larga com sorteio, um grupo cheio por ponto e folga limpa
## entre eles. Fora das linhas de andar entram moitas, pedras, troncos e pedaços de ruína; sobre elas, só o que fica
## abaixo do joelho. A arena do chefe e as áreas de perigo ficam limpas, para as marcas no chão aparecerem.
func vazios() -> void:
	if id == "oficina_soterrada":
		_lampioes()
	if not VAZIOS.has(id):
		return
	var limpos := []
	for s in map.get("spawns", []):
		if int(s["count"]) == 1:
			limpos.append([Vector2(float(s["x"]), float(s["z"])), 12.0])
	for f in ["npcs", "objects", "portals"]:
		for o in map.get(f, []):
			limpos.append([Vector2(float(o["x"]), float(o["z"])), 3.2])
	var perigos := []
	for hz in (map.get("hazards", {}) as Dictionary).values():
		var ar: Dictionary = hz.get("area", {})
		if ar.has("x0"):
			perigos.append(Rect2(float(ar["x0"]), float(ar["z0"]), float(ar["x1"]) - float(ar["x0"]), float(ar["z1"]) - float(ar["z0"])).grow(1.0))
	var passo := 6.6
	for j in int(rotas.h / passo):
		for i in int(rotas.w / passo):
			var c := Vector2((i + r(0.15, 0.85)) * passo, (j + r(0.15, 0.85)) * passo)
			var sorte := rng.randf()
			if sorte > 0.74 or livre.relva(c.x, c.y) < 0.7 or sc.terrain.road_dist(c.x, c.y) < 1.8:
				continue
			var ok := true
			for u in usados:
				if c.distance_to(u[0]) < float(u[1]) + 0.8:
					ok = false
					break
			for u in limpos:
				if c.distance_to(u[0]) < float(u[1]):
					ok = false
			for q in perigos:
				if (q as Rect2).has_point(c):
					ok = false
			if not ok:
				continue
			var f := rotas.folga(c.x, c.y)
			if f > 2.4:
				_touceira(str(de(VAZIOS[id][0])), c, minf(2.6, f))
			else:
				_tapete(str(de(VAZIOS[id][1])), c, r(1.5, 2.5))

func _touceira(tipo: String, c: Vector2, R: float) -> void:
	var g := rng.randf() * 360.0
	var moita: Dictionary = kit._op_arvore(kit.TIPOS["bush"], pal, 0)
	match tipo:
		"juncal":
			juncos(c, R, 24, 1.1)
			pedra(c.x + 0.6, c.y - 0.5, r(0.9, 1.4))
			_tapete("flor", c + Vector2(R * 0.7, 0.3), 1.0)
		"flores":
			p(N + "Bush_Common_Flowers", c.x, c.y, g, r(0.6, 0.85), moita, true, 90.0)
			p(N + "Bush_Common_Flowers", c.x + 1.2, c.y - 0.7, g + 90.0, r(0.4, 0.55), moita, true, 90.0)
			_tapete("flor", c, R)
		"arbustos":
			for k in 4:
				var q := c + Vector2.from_angle(k * 1.7 + g) * R * r(0.2, 0.7)
				p(N + ("Bush_Common" if k < 3 else "Plant_1_Big"), q.x, q.y, g + k * 70.0, r(0.5, 0.95), moita, true, 90.0)
			_tapete("samambaia", c, R)
		"pedras":
			pedra(c.x, c.y, r(1.5, 2.3))
			pedra(c.x + 1.2, c.y + 0.6, r(0.8, 1.2))
			pedra(c.x - 0.7, c.y + 1.2, r(0.6, 0.9))
			_tapete("samambaia", c, R)
			_tapete("trevo", c + Vector2(0.8, -0.8), 1.4)
		"tronco":
			p("terreno/hollow_trunk", c.x, c.y, g, 1.6, {"musgo": 0.6}, true, 90.0)
			p("terreno/stump", c.x + 1.5, c.y + 0.9, g + 50.0, 1.5, {}, true, 90.0)
			_tapete("cogumelo", c, R)
			_tapete("samambaia", c, R)
		"ruina":
			p("ruinas/fuste", c.x, c.y, g, 0.85, tj, true, 90.0, -0.3, Vector3(1.55, 0.3, 0))
			p("ruinas/pilar_baixo", c.x + 1.3, c.y - 0.9, g, 0.9, tj, true, 90.0, 0.15)
			p("rochas/cascalho_%d" % de([1, 2, 4]), c.x - 0.8, c.y + 1.0, g, 0.7, rk, true, 90.0, 0.05)
			p(N + "Bush_Common", c.x - 1.3, c.y - 0.6, g, 0.5, moita, true, 90.0)
			_tapete("flor", c + Vector2(0.6, 0.8), R * 0.8)

## Tapete de uma espécie só, denso no meio, sempre abaixo do joelho.
func _tapete(tipo: String, c: Vector2, R: float) -> void:
	var fl: String = de(["Flower_3_Group", "Flower_4_Single", "Flower_3_Single"])
	var ang := rng.randf() * PI
	for k in int(R * R * 3.4) + 5:
		var q := Vector2.from_angle(rng.randf() * TAU) * rng.randf() * R
		q = c + Vector2(q.x * 1.35, q.y * 0.75).rotated(ang)
		if livre.relva(q.x, q.y) < 0.5:
			continue
		var g := rng.randf() * 360.0
		match tipo:
			"flor": p(N + fl, q.x, q.y, g, r(0.38, 0.56), {}, false, 65.0)
			"trevo": p(N + ("Clover_1" if k % 2 else "Clover_2"), q.x, q.y, g, r(0.6, 1.0), {}, false, 65.0)
			"samambaia": 
				if k % 2 == 0:
					p(N + "Fern_1", q.x, q.y, g, r(0.15, 0.27), {"balanco": 0.03}, false, 65.0)
			"cogumelo": 
				if k % 2 == 0:
					p(N + "Mushroom_Common", q.x, q.y, g, r(0.9, 1.6), {}, false, 65.0)
			"capim": p(N + ("Grass_Wispy_Tall" if k % 2 else "Grass_Common_Tall"), q.x, q.y, g, Vector3(0.85, r(0.45, 0.75), 0.85), {"relva": 1, "tinta": pal["arbusto"][2] * 1.05}, false, 70.0, 0.05)

## Oficina: lampiões de chão com caixote e barril em pontos espaçados, cada um com a sua poça de luz.
func _lampioes() -> void:
	var passo := 17.0
	for j in int(rotas.h / passo):
		for i in int(rotas.w / passo):
			var c := Vector2((i + r(0.2, 0.8)) * passo, (j + r(0.2, 0.8)) * passo)
			var f := rotas.folga(c.x, c.y)
			if livre.relva(c.x, c.y) < 0.7 or sc.terrain.road_dist(c.x, c.y) < 1.5 or perto_de_chefe(c):
				continue
			var ok := true
			for u in usados:
				if c.distance_to(u[0]) < float(u[1]) + 1.0:
					ok = false
					break
			if not ok:
				continue
			var g := rng.randf() * 360.0
			if f < 1.2:
				# onde os bandos andam, só o lampião de chão, abaixo do joelho
				p("cripta/lantern_standing", c.x, c.y, g, 0.62, {"emissao": Color(0.12, 0.07, 0.02)}, true, 80.0)
				luz(c.x, 1.1, c.y, Color("#ffb860") if (i + j) % 2 else pal["cristais"][1], 2.2, 9.0)
			elif (i + j) % 3 == 0:
				kit._cristal(sc, pal, 1, Vector3(c.x, sc.terrain.height(c.x, c.y), c.y), g, r(1.0, 1.7), pal["cristais"][1])
				kit._cristal(sc, pal, 1, Vector3(c.x + 0.9, sc.terrain.height(c.x + 0.9, c.y), c.y + 0.5), g + 70.0, r(0.5, 0.9), pal["cristais"][1])
				luz(c.x, 1.7, c.y, pal["cristais"][1], 3.0, 11.0)
			else:
				p("cripta/post_lantern", c.x, c.y, g, 0.9, {}, true, 90.0, 0.1)
				p(A + "Crate_Metal", c.x + 0.9, c.y + 0.3, g + 20.0, 1.0, {}, true, 80.0)
				p(A + "Barrel", c.x - 0.7, c.y + 0.8, g, 1.2, {}, true, 80.0)
				luz(c.x, 2.4, c.y, Color("#ffb860"), 3.2, 12.0)
			miudezas(c, 2.4, 9)

func perto_de_chefe(c: Vector2) -> bool:
	for s in map.get("spawns", []):
		if int(s["count"]) == 1 and c.distance_to(Vector2(float(s["x"]), float(s["z"]))) < 12.0:
			return true
	return false

## Onde a trilha se desfaz: lajes soltas que somem na relva e touceiras baixas dos dois lados.
func pontas() -> void:
	for e in sc.terrain.pontas:
		var a: Vector2 = e[0]
		var d: Vector2 = e[1]
		var l := Vector2(-d.y, d.x)
		for k in 7:
			var q := a + d * (k * 1.25 - 5.0) + l * r(-0.5, 0.5) * (1.0 + k * 0.12)
			if sc.terrain.outside_dist(q.x, q.y) > 0.0 or livre.relva(q.x, q.y) <= 0.0 and k > 4:
				continue
			p(N + str(de(["Pebble_Round_1", "Pebble_Round_2", "Pebble_Square_3"])), q.x, q.y, rng.randf() * 360.0, r(2.0, 2.9) * (1.0 - k * 0.07), {"tinta": pal["pedra"] * Color(0.95, 0.90, 0.90)}, false, 80.0, 0.03)
		for s in [-1.0, 1.0]:
			for k in 2:
				var c := a - d * (1.0 + k * 3.6) + l * float(s) * (1.7 + k * 0.7)
				if sub:
					miudezas(c, 1.0, 7)
				else:
					_tapete("capim" if k else "flor", c, 1.0)

# ---------------- à beira do caminho ----------------
## Enfeites baixos em touceiras na margem das estradas, com intervalos vazios entre elas.
func beira() -> void:
	for v in rotas.vias:
		var a: Vector2 = v[0]
		var b: Vector2 = v[1]
		var L := a.distance_to(b)
		var d := (b - a) / maxf(L, 0.01)
		var l := Vector2(-d.y, d.x)
		var u := r(2.0, 6.0)
		while u < L:
			var s := 1.0 if rng.randf() < 0.5 else -1.0
			var c := a + d * u + l * s * r(4.0, 5.2)
			u += r(5.0, 12.0)
			if sc.terrain.outside_dist(c.x, c.y) > 0.0 or sc.terrain.road_dist(c.x, c.y) < 0.9:
				continue
			miudezas(c, r(1.2, 1.9), 7)
			if sub and rng.randf() < (0.55 if id == "oficina_soterrada" else 0.3):
				# vela ou lampião de mineiro no chão: o caminho se lê de longe
				p("cripta/lantern_standing", c.x, c.y, rng.randf() * 360.0, 0.62, {"emissao": Color(0.10, 0.06, 0.02)}, true, 80.0)
				luz(c.x, 0.9, c.y, Color("#ffb868"), 1.7, 6.5)

# ---------------- bordas ----------------
func _passa(x: float, z: float, vao: float) -> bool:
	for g in kit._passagens(sc, map):
		if (g as Vector2).distance_to(Vector2(x, z)) < vao:
			return false
	return float(sc.terrain.carve_mask(x, z)[2]) < 0.1

## Cavernas: paredão contínuo de rocha em volta do mapa, em duas fileiras, com estalagmites e cristais no pé.
func paredao() -> void:
	var w: float = rotas.w
	var h: float = rotas.h
	var per := 2.0 * (w + h)
	for fila in 2:
		var u := 0.0
		while u < per:
			u += r(3.4, 5.2) if fila == 0 else r(6.0, 9.0)
			var out := r(1.6, 3.6) if fila == 0 else r(8.0, 13.0)
			var q := _perimetro(fmod(u, per), out, w, h)
			if not _passa(q.x, q.y, 6.5 if fila == 0 else 10.0):
				continue
			var g := rng.randf() * 360.0
			var k := r(0.75, 1.25) * (1.0 if fila == 0 else 1.7)
			match rng.randi() % 6:
				0, 1: p("rochas/penhasco_%d" % de([1, 2, 3]), q.x, q.y, g, Vector3(k * 1.25, k, k * 1.25), rk, fila == 0, 0.0, 1.0)
				2: p("rochas/laje_%d" % de([1, 5]), q.x, q.y, g, Vector3(1.2, 1.5, 1.2) * k, rk, fila == 0, 0.0, 0.8)
				3: p("rochas/laje_3", q.x, q.y, g, 1.0 * k, rk, fila == 0, 0.0, 0.8)
				4: p("rochas/pontas_%d" % (rng.randi() % 6 + 1), q.x, q.y, g, 1.5 * k, rk, fila == 0, 0.0, 0.4)
				5: p("rochas/bloco_%d" % de([4, 5]), q.x, q.y, g, Vector3(1.0, 1.6, 1.0) * k, rk, fila == 0, 0.0, 0.6)
			if fila == 0 and rng.randf() < 0.22:
				var c := _perimetro(fmod(u + 2.0, per), 0.4, w, h)
				if _passa(c.x, c.y, 6.5):
					var cor: Color = de(pal["cristais"])
					kit._cristal(sc, pal, 1, Vector3(c.x, sc.terrain.height(c.x, c.y), c.y), g, r(1.0, 1.9), cor)
					if rng.randf() < 0.6:
						luz(c.x, 1.6, c.y, cor, 2.4, 10.0)

## Mapas abertos: rochedos pintados e arbustos na linha da borda, para o fim do mapa ler como barranco.
func barranco() -> void:
	var w: float = rotas.w
	var h: float = rotas.h
	var per := 2.0 * (w + h)
	var u := 0.0
	while u < per:
		u += r(6.0, 15.0)
		var c := _perimetro(fmod(u, per), 2.4, w, h)
		if not _passa(c.x, c.y, 8.0):
			continue
		pedra(c.x, c.y, r(3.0, 5.5), rng.randf() < 0.35)
		for k in 2:
			var q := _perimetro(fmod(u + r(-3.0, 3.0), per), r(0.8, 3.0), w, h)
			if _passa(q.x, q.y, 7.0):
				if k == 0:
					pedra(q.x, q.y, r(1.2, 2.4))
				else:
					p(N + "Bush_Common", q.x, q.y, rng.randf() * 360.0, r(0.7, 1.2), kit._op_arvore(kit.TIPOS["bush"], pal, k + int(u)), true, 110.0, 0.1)

static func _perimetro(u: float, out: float, w: float, h: float) -> Vector2:
	if u < w: return Vector2(u, -out)
	u -= w
	if u < h: return Vector2(w + out, u)
	u -= h
	if u < w: return Vector2(w - u, h + out)
	return Vector2(-out, h - (u - w))

# ---------------- água, fendas e canais ----------------
func _disco(raio: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in 24:
		for q in [Vector2.ZERO, Vector2.from_angle(k * TAU / 24.0), Vector2.from_angle((k + 1) * TAU / 24.0)]:
			st.set_normal(Vector3.UP)
			st.add_vertex(Vector3(q.x * raio, 0, q.y * raio))
	return st.commit()

func _lamina(malha: Mesh, x: float, y: float, z: float, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = malha
	mi.material_override = mat
	mi.position = Vector3(x, y, z)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sc.add_child(mi)

func liquidos() -> void:
	for c in sc.terrain.pocas:
		var q: Vector2 = c[0]
		var R: float = c[1]
		var tipo: String = c[2]
		_lamina(_disco(R + 0.25), q.x, -0.20, q.y, sc.mat_lava() if tipo == "lava" else sc.mat_agua(pal["poca"] if tipo == "luz" else pal["agua"], 0.35 if tipo == "luz" else 0.0))
		if tipo == "lava":
			luz(q.x, 1.2, q.y, Color("#ff8a3c"), 3.2, 11.0)
		elif tipo == "luz":
			luz(q.x, 1.0, q.y, pal["poca"][1], 2.4, 10.0)
		var n := int(R * 4.0)
		for k in n:
			var v := q + Vector2.from_angle(k * TAU / n + r(-0.2, 0.2)) * (R + r(-0.1, 0.5))
			if sub:
				p("rochas/" + str(de(["cascalho_1", "cascalho_4", "pintada_3", "pintada_1"])), v.x, v.y, rng.randf() * 360.0, r(0.32, 0.6), rk, true, 80.0, 0.1)
			elif k % 3 == 0:
				pedra(v.x, v.y, r(0.6, 1.2))
			else:
				juncos(v, 0.7, 3)
		if tipo == "agua" and not sub:
			lirios(Rect2(q - Vector2.ONE * R * 0.7, Vector2.ONE * R * 1.4), int(R * 1.5))
	for b in map.get("blocked", []):
		var nm := str(b.get("name", ""))
		var a := Rect2(float(b["x0"]), float(b["z0"]), float(b["x1"]) - float(b["x0"]), float(b["z1"]) - float(b["z0"]))
		if "Fenda" in nm:
			_fenda(a)
		elif "Canal" in nm:
			_canal(a)
		elif "Lagoa do menu" in nm:
			continue
		elif "Lagoa" in nm or "Cisterna" in nm:
			_lagoa(a)

## Vitórias-régias em manchas (não uma a uma), algumas com flor.
func lirios(a: Rect2, n: int) -> void:
	var c := Vector2.ZERO
	for k in n:
		if k % 6 == 0:
			c = Vector2(r(a.position.x, a.end.x), r(a.position.y, a.end.y))
		var q := c + Vector2.from_angle(k * 2.4) * (0.2 + 0.34 * float(k % 6))
		if sc.terrain.height(q.x, q.y) > -0.42 or not a.has_point(q):
			continue
		var ag: float = sc.nivel_agua(q.x, q.y)
		var t: Transform3D = sc.em(Vector3(q.x, ag + 0.05, q.y), rng.randf() * 360.0, r(0.5, 0.95))
		sc.put("hexa/waterlily_" + ("A" if k % 2 else "B"), t, {"tinta": Color(0.95, 1.12, 0.78) if k % 3 else Color(0.8, 1.05, 0.95)}, false, 80.0)
		if k % 4 == 0:
			sc.put(N + "Flower_3_Single", t * sc.em(Vector3(0, -0.12, 0), 0.0, 0.5), {"flor": Color(1.7, 1.35, 1.5)}, false, 70.0)

func _barco(x: float, z: float, giro: float, dentro := true) -> void:
	var y: float = (sc.nivel_agua(x, z) - 0.12) if dentro else sc.terrain.height(x, z)
	sc.put("agua/barco", sc.em(Vector3(x, y, z), giro, 0.9), {}, true)

## Trapiche: estacas e tábuas da beira para dentro d'água (toda a peça sobre a área bloqueada).
func _trapiche(x: float, z: float, giro: float, n: int) -> void:
	var y: float = sc.nivel_agua(x, z)
	var t: Transform3D = sc.em(Vector3(x, y + 0.42, z), giro)
	for k in n:
		sc.put("vila/Floor_WoodDark", t * sc.em(Vector3(0, 0, 0.6 + k * 2.0), 90.0 if k % 2 else 0.0, 1.0), {}, true)
		for l in [-1.0, 1.0]:
			sc.put("terreno/bridge_log_post_support", t * sc.em(Vector3(l * 0.95, -1.5, 1.5 + k * 2.0), 20.0 * k, Vector3(1.4, 2.0 + 0.4 * (k % 2), 1.4)), {}, true)
	sc.put(A + "Barrel", t * sc.em(Vector3(0.6, 0.02, n * 2.0 - 0.8), 0.0, 1.15), {}, true)
	sc.put(A + "Crate_Wooden", t * sc.em(Vector3(-0.55, 0.02, n * 2.0 - 1.0), 14.0, 0.8), {}, true)
	sc.put("cripta/post_lantern", t * sc.em(Vector3(-0.9, 0.0, n * 2.0 - 0.2), 200.0, 0.72), {}, true)
	var lp := t * Vector3(-0.4, 0, n * 2.0)
	luz(lp.x, 2.2, lp.z, Color("#ffc878"), 1.8, 8.0)

func _lagoa(a: Rect2) -> void:
	var c := a.get_center()
	var agua: float = sc.nivel_agua(c.x, c.y)
	# ilha com ruína no meio: o marco da água
	if a.size.x < 16.0 or a.size.y < 16.0:
		return
	var grande := a.size.x > 30.0
	var t: Transform3D = sc.em(Vector3(c.x, agua - 0.45, c.y), 20.0, 1.15 if grande else 0.95)
	sc.put("ruinas/templo2" if not (id == "cava_primeira") else "ruinas/templo1", t, tj, true)
	luz(c.x, 4.0, c.y, pal["cristais"][0] if sub else Color("#ffd890"), 4.2 if sub else 1.4, 18.0)
	if sub:
		kit._cristal(sc, pal, 1, Vector3(c.x, agua + 1.2, c.y), 0.0, 2.2, pal["cristais"][0])
	for k in 9:
		var q := c + Vector2.from_angle(k * TAU / 9.0) * r(6.4, 7.6)
		var y := agua - 0.5
		var op := rk
		sc.put("rochas/pintada_%d" % (k % 5 + 1), sc.em(Vector3(q.x, y, q.y), rng.randf() * 360.0, r(0.5, 1.0)), op, true)
		if not sub and k % 3 == 0:
			var info: Dictionary = kit.TIPOS["tree_willow"]
			var mid: String = N + str(de(info["ids"]))
			kit._arvore(sc, mid, Vector3(q.x, agua - 0.2, q.y), 40.0 * k, 5.4 / MM.caixa(mid).size.y, kit._op_arvore(info, pal, k), info, true)
	# estalagmites ou colunas afogadas
	for k in 12 if grande else 6:
		var q := Vector2(r(a.position.x + 3.0, a.end.x - 3.0), r(a.position.y + 3.0, a.end.y - 3.0))
		if q.distance_to(c) < 9.0 or sc.terrain.height(q.x, q.y) > -0.8:
			continue
		if sub:
			sc.put("rochas/pontas_%d" % (rng.randi() % 6 + 1), sc.em(Vector3(q.x, agua - 0.6, q.y), rng.randf() * 360.0, r(0.6, 1.1)), rk, true)
		else:
			sc.put("ruinas/" + str(de(["coluna_quebrada", "fuste", "coluna"])), Transform3D(Basis.from_euler(Vector3(r(-0.2, 0.2), k, r(-0.2, 0.2))), Vector3(q.x, agua - 0.8, q.y)), tj, true)
	if not sub:
		lirios(a.grow(-1.5), int(a.get_area() / 7.0))
		_barco(a.position.x + 5.0, c.y + a.size.y * 0.22, 60.0)
		_barco(a.end.x - 5.5, c.y - a.size.y * 0.18, -35.0)
		_trapiche(c.x - a.size.x * 0.12, a.position.y + 0.9, 0.0, 2)
		for k in int((a.size.x + a.size.y) / 5.0):
			var q := _perimetro(rng.randf() * 2.0 * (a.size.x + a.size.y), -1.6, a.size.x, a.size.y) + a.position
			if rotas.w > 0.0 and sc.terrain.road_dist(q.x, q.y) > 1.0:
				juncos(q, 1.4, 7, 1.1)

## Fenda: rio de brasa (Cava) ou de luz (Galerias) no fundo, com lascas de rocha nas margens.
func _fenda(a: Rect2) -> void:
	var c := a.get_center()
	var pm := PlaneMesh.new()
	var lava := id == "cava_primeira"
	var z0 := a.position.y - (30.0 if a.position.y < 1.0 else 0.0)
	var z1 := a.end.y + (30.0 if a.end.y > rotas.h - 1.0 else 0.0)
	pm.size = Vector2(a.size.x, z1 - z0)
	pm.subdivide_depth = 40
	_lamina(pm, c.x, -2.0, (z0 + z1) / 2.0, sc.mat_lava() if lava else sc.mat_agua(pal["poca"], 0.55))
	var cor: Color = Color("#ff8438") if lava else pal["poca"][1]
	var z := a.position.y + 4.0
	while z < a.end.y:
		luz(c.x, 1.6, z, cor, 4.6 if lava else 3.4, 14.0)
		z += 11.0
	for l in [-1.0, 1.0]:
		var u := a.position.y
		while u < a.end.y:
			u += r(2.2, 4.6)
			var x := c.x + float(l) * (a.size.x * 0.5 - r(0.7, 1.5))
			match rng.randi() % 4:
				0: p("rochas/pontas_%d" % (rng.randi() % 6 + 1), x, u, rng.randf() * 360.0, r(0.45, 0.85), rk, true, 0.0, 0.3)
				1: p("rochas/bloco_%d" % de([2, 3, 5]), x, u, rng.randf() * 360.0, r(0.3, 0.5), rk, true, 0.0, 0.3)
				2: p("rochas/penhasco_%d" % de([1, 2, 3]), x, u, rng.randf() * 360.0, r(0.28, 0.5), rk, true, 0.0, 0.3)
				3: kit._cristal(sc, pal, 1, Vector3(x, sc.terrain.height(x, u), u), u * 20.0, r(0.8, 1.7), pal["cristais"][rng.randi() % 3])
	# cabeceiras da passagem: pilares da ponte antiga, sobre a fenda
	for e in [a.position.y, a.end.y]:
		if float(e) > 3.0 and float(e) < rotas.h - 3.0:
			var dz := 1.4 if float(e) == a.position.y else -1.4
			for l in [-1.0, 1.0]:
				p("masmorra/pillar", c.x + float(l) * 2.6, float(e) + dz, 0.0, 1.0, {"pedra": pal["pedra"]}, true, 0.0, 0.4)
			sc.put("cripta/fence_broken", sc.em(Vector3(c.x, -0.1, float(e) + dz), 0.0, Vector3(0.9, 0.7, 1.0)), {}, true)

## Canal revestido de pedra: muro baixo nas duas margens, comportas nas pontas, barcos, trapiches e lampiões.
func _canal(a: Rect2) -> void:
	var c := a.get_center()
	var n := int(a.size.y / 5.6)
	var seg := a.size.y / n
	for l in [-1.0, 1.0]:
		for k in n:
			var z := a.position.y + (k + 0.5) * seg
			sc.put("ruinas/mureta", sc.em(Vector3(c.x + float(l) * (a.size.x * 0.5 - 0.35), -2.36, z), 90.0 if l > 0 else 270.0, Vector3((seg + 0.12) / 7.0, 0.98, 1.0)), tj, true)
			if k % 3 == 1:
				p("ruinas/pilar_baixo", c.x + float(l) * (a.size.x * 0.5 - 0.35), z + seg * 0.5, 0.0, 0.85, tj, true, 0.0, 0.25)
			elif k % 3 == 2 and rng.randf() < 0.75:
				var q := Vector2(c.x + float(l) * (a.size.x * 0.5 - 0.9), z)
				p("cripta/post_lantern", q.x, q.y, 90.0 if l > 0 else -90.0, 0.85, {}, true, 0.0, 0.1)
				luz(q.x, 2.4, q.y, Color("#ffc878"), 1.5, 7.0)
			if rng.randf() < 0.55:
				juncos(Vector2(c.x + float(l) * (a.size.x * 0.5 - 1.6), z + r(-2, 2)), 0.9, 5, 0.9)
	for e in [a.position.y, a.end.y]:
		if float(e) < 2.0 or float(e) > rotas.h - 2.0:
			continue
		# cabeceira: comporta de ferro entre dois pilares, com o volante em cima
		var zz: float = float(e) + (0.7 if e == a.position.y else -0.7)
		sc.put("masmorra/wall_gated", sc.em(Vector3(c.x, -1.3, zz), 0.0, Vector3((a.size.x - 1.6) / 4.6, 0.8, 1.0)), {"pedra": pal["pedra"], "musgo": 0.6, "musgo_cor": pal["grama"][1]}, true)
		for l in [-1.0, 1.0]:
			sc.put("masmorra/pillar", sc.em(Vector3(c.x + float(l) * (a.size.x * 0.5 - 0.8), -0.4, zz), 0.0, 0.92), {"pedra": pal["pedra"], "musgo": 0.6, "musgo_cor": pal["grama"][1]}, true)
	var z := a.position.y + 9.0
	var k := 0
	while z < a.end.y - 6.0:
		if k % 3 == 0:
			_barco(c.x + r(-1.0, 1.0), z, r(-15, 15))
		lirios(Rect2(c.x - 2.6, z + 3.0, 5.2, 7.0), 12)
		k += 1
		z += r(11.0, 16.0)
	# a estrada que dava na água: ponte quebrada, fechada com barreira nas duas pontas
	for v in rotas.vias:
		var p0: Vector2 = v[0]
		var p1: Vector2 = v[1]
		if absf(p0.y - p1.y) > 1.0 or p0.y < a.position.y + 1.0 or p0.y > a.end.y - 1.0 or minf(p0.x, p1.x) > a.position.x or maxf(p0.x, p1.x) < a.end.x:
			continue
		for l in [-1.0, 1.0]:
			var x := c.x + float(l) * a.size.x * 0.5
			for m in 2:
				for q in 2:
					sc.put("vila/Floor_WoodDark", Transform3D(Basis.from_euler(Vector3(0, 0, float(l) * (0.04 + 0.12 * m))) , Vector3(x - float(l) * (0.5 + 1.95 * m), 0.12 - 0.18 * m, p0.y - 1.0 + 2.0 * q)), {}, true)
				for q in [-2.0, 2.0]:
					sc.put("terreno/bridge_log_post_support", Transform3D(Basis.from_euler(Vector3(r(-0.1, 0.1), 0, r(-0.12, 0.12))) * Basis.from_scale(Vector3(1.8, 3.0, 1.8)), Vector3(x - float(l) * (1.2 + 1.7 * m), -1.7, p0.y + float(q))), {}, true)
			sc.put("cripta/fence_broken", sc.em(Vector3(x - float(l) * 0.45, 0.05, p0.y), 90.0, Vector3(0.95, 0.6, 1.0)), {}, true)
