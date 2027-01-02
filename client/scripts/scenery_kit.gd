extends RefCounted
## Montagem do cenário com os modelos prontos de mundo_models.gd (D214): árvores, pedras e peças de data/maps.json,
## canteiros, casas e muralhas com o kit de vila, fontes, ruínas, casa das bombas, arena, acampamento, portais e o
## bosque de fundo. Só o visual: posições e raios de colisão continuam os de data/maps.json (o servidor decide);
## cada peça só precisa caber no mesmo lugar. Tudo passa por sc.put(), que junta em MultiMesh por célula.

const MM := preload("res://scripts/mundo_models.gd")
const Gear := preload("res://scripts/gear.gd")

const N := "natureza/"
const V := "vila/"
const A := "aderecos/"
const K := "kenney/"

## Personagens têm ~2,2 m (escala 1,3): os adereços dos kits (feitos para 1,8 m) crescem junto.
const GENTE := 1.25

## Tipo de peça -> modelos, tamanho em metros (com s = 1), eixo medido e balanço ao vento.
const TIPOS := {
	"tree_round": {"ids": ["CommonTree_1", "CommonTree_2", "CommonTree_5", "CommonTree_4", "CommonTree_3"], "tam": 7.0, "larg": 1.32, "eixo": "y", "vento": 0.022, "cor": "copas"},
	"tree_birch": {"ids": ["CommonTree_3", "CommonTree_4", "CommonTree_2"], "tam": 7.2, "larg": 1.25, "eixo": "y", "vento": 0.024, "cor": "betula", "casca": Color(1.55, 1.5, 1.45)},
	"tree_pine": {"ids": ["Pine_1", "Pine_2", "Pine_4", "Pine_5", "Pine_3"], "tam": 8.8, "eixo": "y", "vento": 0.014, "cor": "pinho"},
	"tree_willow": {"ids": ["TwistedTree_1", "TwistedTree_2", "TwistedTree_3", "TwistedTree_5"], "tam": 7.8, "larg": 1.15, "eixo": "y", "vento": 0.026, "cor": "salgueiro"},
	"tree_dead": {"ids": ["DeadTree_1", "DeadTree_2", "DeadTree_3", "DeadTree_4"], "tam": 6.4, "eixo": "y", "vento": 0.0},
	"bush": {"ids": ["Bush_Common", "Bush_Common_Flowers", "Bush_Common", "Fern_1", "Plant_1_Big"], "tam": 1.9, "eixo": "xz", "vento": 0.03, "cor": "arbusto"},
	"rock_l": {"ids": ["Rock_Medium_1", "Rock_Medium_3", "Rock_Medium_2"], "tam": 2.9, "eixo": "xz"},
	"rock_m": {"ids": ["Rock_Medium_2", "Rock_Medium_1", "Rock_Medium_3"], "tam": 1.7, "eixo": "xz"},
	"rock_s": {"ids": ["Rock_Medium_2", "Pebble_Round_1", "Pebble_Round_3"], "tam": 0.6, "eixo": "xz"},
	"mushroom": {"ids": ["Mushroom_Common", "Mushroom_Common", "Mushroom_Laetiporus"], "tam": 0.75, "eixo": "xz"},
}

const SUB := ["oficina_soterrada", "galerias_eco", "cava_primeira", "ultima_eclusa"]

## Onde cabe relva, flor ou enfeite: fora das estradas, da água, das casas e das peças com colisão. Mede o terreno
## uma vez numa grade de 1 m (alturas e margens) para não repetir a conta a cada tufo.
class Livre:
	var t
	var x0 := -24
	var z0 := -24
	var nx := 0
	var nz := 0
	var alt := PackedFloat32Array()
	var livre := PackedFloat32Array()
	var rects: Array = []
	func _init(sc: Node3D, map: Dictionary) -> void:
		t = sc.terrain
		nx = int(t.w) + 49
		nz = int(t.h) + 49
		alt.resize(nx * nz)
		livre.resize(nx * nz)
		for j in nz:
			for i in nx:
				var x := float(i + x0)
				var z := float(j + z0)
				var fora: float = t.outside_dist(x, z)
				alt[j * nx + i] = t.height(x, z)
				var v := 1.0 - smoothstep(0.12, 0.42, t.road_mask(x, z))
				var cm: Array = t.carve_mask(x, z)
				v *= 1.0 - smoothstep(0.02, 0.2, float(cm[0]))
				if fora > 12.0:
					v = 0.0
				livre[j * nx + i] = v
		var cheio := []
		for st in map.get("structures", []):
			var lado: bool = int(st["rot"]) == 90 or int(st["rot"]) == 270
			var hw: float = (float(st["d"]) if lado else float(st["w"])) / 2.0 + 0.35
			var hd: float = (float(st["w"]) if lado else float(st["d"])) / 2.0 + 0.35
			cheio.append([float(st["x"]) - hw, float(st["z"]) - hd, float(st["x"]) + hw, float(st["z"]) + hd])
		for b in map.get("blocked", []):
			if not "Ruínas" in str(b.get("name", "")):
				cheio.append([float(b["x0"]), float(b["z0"]), float(b["x1"]), float(b["z1"])])
		for r in cheio:
			for j in range(maxi(0, int(ceil(float(r[1]))) - z0), mini(nz, int(floor(float(r[3]))) - z0 + 1)):
				for i in range(maxi(0, int(ceil(float(r[0]))) - x0), mini(nx, int(floor(float(r[2]))) - x0 + 1)):
					livre[j * nx + i] = 0.0
		for p in map.get("props", []):
			if float(p["r"]) > 0.6 or p["t"] == "monument":
				var i := int(round(float(p["x"]))) - x0
				var j := int(round(float(p["z"]))) - z0
				var q := int(ceil(float(p["r"]) - 0.6)) + (2 if p["t"] == "monument" else 0)
				for a in range(-q, q + 1):
					for b in range(-q, q + 1):
						if i + a >= 0 and i + a < nx and j + b >= 0 and j + b < nz:
							livre[(j + b) * nx + i + a] = 0.0
	## Tira a relva de um círculo (base de pedra, piso de ruína).
	func tapa(c: Vector2, r: float) -> void:
		for j in range(maxi(0, int(c.y - r) - z0), mini(nz, int(c.y + r) - z0 + 2)):
			for i in range(maxi(0, int(c.x - r) - x0), mini(nx, int(c.x + r) - x0 + 2)):
				if Vector2(i + x0, j + z0).distance_to(c) < r:
					livre[j * nx + i] = 0.0
	func _bil(g: PackedFloat32Array, x: float, z: float) -> float:
		var fx := clampf(x - x0, 0.0, nx - 1.001)
		var fz := clampf(z - z0, 0.0, nz - 1.001)
		var i := int(fx)
		var j := int(fz)
		fx -= i
		fz -= j
		var k := j * nx + i
		return lerpf(lerpf(g[k], g[k + 1], fx), lerpf(g[k + nx], g[k + nx + 1], fx), fz)
	func altura(x: float, z: float) -> float:
		return _bil(alt, x, z)
	func relva(x: float, z: float) -> float:
		var v := _bil(livre, x, z)
		return v if v > 0.25 else 0.0

static func _luminoso(c: Color) -> Dictionary:
	return {"tinta": c.lightened(0.1) * Color(0.75, 0.75, 0.75), "emissao": c * 0.35}

static func _escolhe(l: Array, i: int) -> Variant:
	return l[posmod(i, l.size())]

static func _op_arvore(info: Dictionary, pal: Dictionary, i: int) -> Dictionary:
	var op := {"balanco": info["vento"]}
	if info.has("cor"):
		var c: Array = pal[info["cor"]]
		op["folha"] = _escolhe(c, i) if c[0] is Array else c
	if info.has("casca"):
		op["casca"] = info["casca"]
	elif pal["casca"] != Color.WHITE:
		op["casca"] = pal["casca"]
	return op

# ---------------- peças de data/maps.json ----------------
static func props(sc: Node3D, map: Dictionary, pal: Dictionary) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(str(map.get("id", "")) + "|pecas")
	var sub: bool = map.get("id", "") in SUB
	var i := 0
	for p in map.get("props", []):
		i += 1
		var t: String = p["t"]
		var x := float(p["x"])
		var z := float(p["z"])
		var s := float(p["s"])
		var giro := float(p["rot"])
		var pos := Vector3(x, sc.terrain.height(x, z), z)
		if TIPOS.has(t):
			var info: Dictionary = TIPOS[t]
			var id: String = N + str(_escolhe(info["ids"], i * 7 + int(x)))
			if sub and t == "bush":
				id = N + "Fern_1"
			var op := {}
			if t.begins_with("tree") or t == "bush":
				op = _op_arvore(info, pal, i / 2 + int(z / 23.0))
			elif t.begins_with("rock"):
				op = {"pedra": pal["pedra"]}
				if sub:
					op["musgo"] = 0.55
					op["musgo_cor"] = pal["grama"][1]
			elif t == "mushroom" and sub:
				op = _luminoso(pal["cristais"][i % (pal["cristais"] as Array).size()])
			if t in ["rock_l", "rock_m"] and (sub or i % 3 != 0):
				_rochedo(sc, pal, t, i, pos, giro, s, sub, op)
				continue
			var cx := MM.caixa(id)
			var base := maxf(cx.size.x, cx.size.z) if info["eixo"] == "xz" else cx.size.y
			var e := s * float(info["tam"]) / maxf(base, 0.01) * rng.randf_range(0.92, 1.1)
			if t.begins_with("rock"):
				pos.y -= 0.05 * float(info["tam"]) * s
			if t.begins_with("tree"):
				_arvore(sc, id, pos, giro, e, op, info, true)
			else:
				sc.put(id, sc.em(pos, giro, e), op, not t in ["rock_s", "mushroom"], 0.0 if t == "rock_l" else 80.0)
			if t.begins_with("tree") and not sub:
				_pe_de_arvore(sc, rng, x, z, t, pal)
			continue
		match t:
			"stump":
				sc.put("terreno/stump", sc.em(pos, giro, s * 1.7), {"musgo": 0.4}, true, 80.0)
			"log":
				if i % 3 == 0:
					sc.put("terreno/hollow_trunk", sc.em(pos, giro, s * 1.6), {"musgo": 0.5}, true, 90.0)
				else:
					var lid := N + "DeadTree_%d" % (i % 4 + 1)
					var e := s * 3.6 / MM.caixa(lid).size.y
					var b := Basis(Vector3.UP, deg_to_rad(giro)) * Basis(Vector3.RIGHT, 1.47) * Basis.from_scale(Vector3(e * 1.5, e, e * 1.5))
					sc.put(lid, Transform3D(b, pos + Vector3(0, 0.1, 0)), {"casca": pal["casca"], "musgo": 0.7, "musgo_cor": pal["grama"][1]}, true, 90.0)
				sc.put(N + "Mushroom_Laetiporus", sc.em(pos + Vector3(0.2, 0.25 * s, 0.25), giro, 0.4), _luminoso(pal["cristais"][0]) if sub else {}, false, 45.0)
			"reeds":
				for k in 5:
					var a := k * 2.4 + giro
					var q := pos + Vector3(cos(a), 0, sin(a)) * (0.12 + 0.13 * k)
					q.y = sc.terrain.height(q.x, q.z) - 0.05
					sc.put(N + ("Grass_Wispy_Tall" if k % 2 else "Grass_Common_Tall"), sc.em(q, rad_to_deg(a), Vector3(0.75, s * (0.75 + 0.12 * (k % 3)), 0.75)), {"relva": 1, "tinta": (pal["grama"][2] if k % 2 else pal["arbusto"][2]) * 1.05}, false, 70.0)
				if i % 2 == 0:
					sc.put(N + "Plant_1", sc.em(pos + Vector3(0.5, 0, 0.3), giro, 0.8 * s), {}, false, 60.0)
			"crystal":
				_cristal(sc, pal, i, pos, giro, s)
			"pillar":
				_pilar(sc, pal, i, pos, giro, s)
			"gear":
				# sucata de oficina: peças de ferro do kit, deitadas onde antes havia engrenagens de código
				var gid: String = _escolhe([A + "Chain_Coil", K + "town/wheel", A + "Bucket_Metal", A + "Anvil", A + "Cage_Small", K + "town/wheel"], i)
				if gid.begins_with(K):
					var w := MM.caixa(gid)
					var gm := s * 1.5 / maxf(maxf(w.size.x, w.size.y), w.size.z)
					var b := Basis(Vector3.UP, deg_to_rad(giro)) * Basis(Vector3.RIGHT if w.size.x > w.size.z else Vector3.BACK, 1.35) * Basis.from_scale(Vector3.ONE * gm)
					var centro := b * w.get_center()
					sc.put(gid, Transform3D(b, pos + Vector3(0, 0.22, 0) - Vector3(centro.x, centro.y, centro.z)), {"cores": {"*": Color("#c08a5c")}, "tri": "T_Trim_Furniture.jpg", "tri_esc": 0.5}, true, 70.0)
				else:
					sc.put(gid, sc.em(pos, giro, s * GENTE * 1.15), {"tinta": Color(1.15, 0.98, 0.9)}, true, 70.0)
			"rubble":
				for k in 7:
					var a := k * 2.399 + giro
					var d := 0.16 + 0.13 * k
					var q := pos + Vector3(cos(a) * d, 0.10 + (0.22 if k < 2 else 0.0), sin(a) * d) * s
					var b := Basis.from_euler(Vector3(0.5 * sin(a * 3.0), a, 0.5 * cos(a * 2.0))) * Basis.from_scale(Vector3.ONE * s * (2.1 - 0.12 * k))
					sc.put(V + "Prop_Brick%d" % (k % 4 + 1), Transform3D(b, q), {"tinta": pal["pedra"]}, k < 4, 60.0)
			"crate":
				sc.put(_escolhe([A + "Crate_Wooden", V + "Prop_Crate", A + "Crate_Metal"], i), sc.em(pos, giro, s * 0.98), {}, true, 90.0)
				if i % 2 == 0:
					sc.put(A + str(_escolhe(["FarmCrate_Apple", "Bag", "FarmCrate_Carrot"], i / 2)), sc.em(pos + Vector3(0, 1.05 * s, 0), giro + 25.0, s * 0.95), {}, false, 50.0)
			"barrel":
				sc.put(A + ("Barrel_Apples" if i % 3 == 0 else "Barrel"), sc.em(pos, giro, s * 1.28), {}, true, 90.0)
			"stall":
				_banca(sc, i, pos, giro, s)
			"monument":
				pass # estruturas()

## Árvore com a copa em duas camadas (a segunda girada e um pouco menor), larga e fechada como numa ilustração.
static func _arvore(sc: Node3D, id: String, pos: Vector3, giro: float, e: float, op: Dictionary, info: Dictionary, sombra: bool) -> void:
	var l: float = info.get("larg", 1.0)
	sc.put(id, sc.em(pos, giro, Vector3(e * l, e, e * l)), op, sombra)
	if info.has("larg"):
		var o2 := op.duplicate()
		o2["so_folha"] = 1
		var c := MM.caixa(id).get_center() * Vector3(1, 0, 1)
		var b := Basis(Vector3.UP, deg_to_rad(giro + 115.0)) * Basis.from_scale(Vector3(e * l * 0.96, e * 0.97, e * l * 0.96))
		var b1 := Basis(Vector3.UP, deg_to_rad(giro)) * Basis.from_scale(Vector3(e * l, e, e * l))
		sc.put(id, Transform3D(b, pos + b1 * c - b * c), o2, false)

static func _madeira(pal: Dictionary, esc: float) -> Dictionary:
	var c: Color = pal["casca"]
	var cor := Color("#a8765a")
	return {"cores": {"inner": Color("#f0cc94"), "*": Color(cor.r * c.r, cor.g * c.g, cor.b * c.b)}, "tri": "Bark_NormalTree.jpg", "tri_esc": esc, "musgo": 0.5, "musgo_cor": pal["grama"][1]}

static func _pe_de_arvore(sc: Node3D, rng: RandomNumberGenerator, x: float, z: float, t: String, pal: Dictionary) -> void:
	# samambaia, trevo ou flores no pé, sempre fora da estrada
	for k in rng.randi_range(1, 3):
		var a := rng.randf() * TAU
		var r := rng.randf_range(0.7, 1.9)
		var q := Vector3(x + cos(a) * r, 0, z + sin(a) * r)
		if sc.terrain.road_dist(q.x, q.z) < 0.8 or float(sc.terrain.carve_mask(q.x, q.z)[0]) > 0.05:
			continue
		q.y = sc.terrain.height(q.x, q.z) - 0.02
		var g := rng.randf() * 360.0
		match rng.randi() % 5:
			0: sc.put(N + "Fern_1", sc.em(q, g, rng.randf_range(0.16, 0.26)), {"balanco": 0.03}, false, 60.0)
			1: sc.put(N + "Clover_2", sc.em(q, g, rng.randf_range(0.5, 0.75)), {}, false, 45.0)
			2: sc.put(N + "Plant_1", sc.em(q, g, rng.randf_range(0.6, 0.9)), {}, false, 45.0)
			3: sc.put(N + "Mushroom_Common", sc.em(q, g, rng.randf_range(0.7, 1.1)), {}, false, 45.0)
			4: sc.put(N + ("Flower_3_Group" if t == "tree_birch" else "Flower_4_Single"), sc.em(q, g, rng.randf_range(0.32, 0.45)), {}, false, 45.0)

static func _cristal(sc: Node3D, pal: Dictionary, i: int, pos: Vector3, giro: float, s: float, cor := Color.BLACK) -> void:
	var c: Color = _escolhe(pal["cristais"], i) if cor == Color.BLACK else cor
	var id: String = "cristais/crystal_%d" % int(_escolhe([2, 4, 18, 19, 14], i * 3 + int(pos.x)))
	var cx := MM.caixa(id)
	var e := s * 1.9 / maxf(cx.size.y, maxf(cx.size.x, cx.size.z) * 0.8)
	sc.put(id, sc.em(pos - Vector3(0, cx.position.y * e + 0.12, 0), giro, e), {"cores": {"*": c.lightened(0.1)}, "emissao": c * 0.34, "altura_tom": 1.8}, true, 0.0)
	if i % 3 == 0:
		sc.put(N + "Rock_Medium_2", sc.em(pos + Vector3(0.55, -0.12, 0.3) * s, giro, 0.28 * s), {"pedra": pal["pedra"]}, false, 60.0)
	if i % 4 == 0:
		# luz do cristal no chão em volta (poucas, sem sombra, e só perto da câmera)
		var l := OmniLight3D.new()
		l.light_color = c
		l.light_energy = 1.1
		l.omni_range = 5.5
		l.omni_attenuation = 1.4
		l.distance_fade_enabled = true
		l.distance_fade_begin = 34.0
		l.distance_fade_length = 10.0
		l.position = pos + Vector3(0, 1.3 * s, 0)
		sc.add_child(l)

static func _pilar(sc: Node3D, pal: Dictionary, i: int, pos: Vector3, giro: float, s: float) -> void:
	var id: String = _escolhe(["ruinas/coluna", "ruinas/coluna_quebrada", "ruinas/coluna", "masmorra/pillar", "ruinas/coluna_quebrada"], i)
	var cx := MM.caixa(id)
	sc.put(id, sc.em(pos - Vector3(0, 0.08, 0), giro, minf(s * 4.6 / 5.0, s * 1.5 / maxf(cx.size.x, cx.size.z))), {"pedra": pal["pedra"], "musgo": pal.get("musgo_f", 0.6), "musgo_cor": pal["grama"][1], "altura_tom": 3.0}, true, 0.0)
	if i % 2 == 0:
		sc.put("rochas/cascalho_%d" % int(_escolhe([1, 2, 4, 5], i)), sc.em(pos + Vector3(0.9, -0.03, 0.5) * s, giro + 40.0, 0.45 * s), {"pedra": pal["pedra"]}, false, 60.0)

## Pedra com colisão: rochedo pintado, com lascas no pé; nas cavernas também estalagmites e colunas de rocha. A base
## cabe no raio que o servidor usa (0,9 a 1,3 m nas grandes, 0,45 a 0,66 nas médias).
static func _rochedo(sc: Node3D, pal: Dictionary, t: String, i: int, pos: Vector3, giro: float, s: float, sub: bool, op: Dictionary) -> void:
	var o := op.duplicate()
	o["musgo"] = pal.get("musgo_f", 0.35 if sub else 0.55)
	o["musgo_cor"] = pal["grama"][1]
	var grande := t == "rock_l"
	var larg := s * (2.6 if grande else 1.35)
	var id := "rochas/pintada_%d" % int(_escolhe([1, 2, 3, 4, 5], i))
	var alto := 1.0
	if sub:
		id = _escolhe(["rochas/pontas_%d" % (i % 6 + 1), "rochas/pintada_2", "rochas/penhasco_%d" % (i % 3 + 1)] if grande else ["rochas/ponta_%d" % (i % 8 + 1), "rochas/pintada_%d" % (i % 5 + 1), "rochas/ponta_%d" % (i % 7 + 2)], i / 2)
		alto = 1.15 if grande else 1.3
	var cx := MM.caixa(id)
	var e := larg / maxf(cx.size.x, cx.size.z)
	var c := cx.get_center() * e
	var b := Basis(Vector3.UP, deg_to_rad(giro))
	sc.put(id, Transform3D(b * Basis.from_scale(Vector3(e, e * alto, e)), pos - b * Vector3(c.x, 0, c.z) - Vector3(0, 0.12 * s, 0)), o, true, 0.0 if grande else 90.0)
	if grande:
		for k in 2:
			var a := giro + k * 2.2
			sc.put("rochas/pintada_%d" % (1 + (i + k) % 5), sc.em(pos + Vector3(cos(a), -0.08, sin(a)) * 1.15 * s, giro + k * 90.0, 0.28 * s), o, false, 70.0)

static func _banca(sc: Node3D, i: int, pos: Vector3, giro: float, s: float) -> void:
	var base: Transform3D = sc.em(pos, giro, s * 1.3)
	var pano: Color = _escolhe([Color(1.15, 0.9, 0.8), Color(0.9, 1.1, 1.1), Color(1.15, 1.05, 0.8)], i)
	sc.put(A + ("Stall_Cart_Empty" if i % 3 == 2 else "Stall_Empty"), base, {"pano": pano})
	# mercadoria no balcão e no pé
	var bens: Array = _escolhe([["FarmCrate_Apple", "FarmCrate_Carrot"], ["Vase_4", "Vase_2"], ["FarmCrate_Carrot", "FarmCrate_Apple"]], i)
	sc.put(A + str(bens[0]), base * Transform3D(Basis(), Vector3(-0.42, 0.98, 0.05)), {}, false, 60.0)
	sc.put(A + str(bens[1]), base * Transform3D(Basis(), Vector3(0.42, 0.98, 0.05)), {}, false, 60.0)
	sc.put(A + "Bag", base * Transform3D(Basis(Vector3.UP, 0.6), Vector3(1.15, 0, 0.35)), {}, true, 60.0)
	sc.put(A + "Barrel_Apples", base * Transform3D(Basis(), Vector3(-1.2, 0, 0.3)), {}, true, 60.0)

# ---------------- canteiros ----------------
## Flores em manchas (não espalhadas uma a uma), trevo, samambaias e pedrinhas na margem da estrada.
static func canteiros(sc: Node3D, map: Dictionary, pal: Dictionary, livre: Livre) -> void:
	var id: String = map.get("id", "")
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(id + "|canteiros")
	var w: float = sc.terrain.w
	var h: float = sc.terrain.h
	var area := w * h
	var sub: bool = pal["caverna"] > 0.0
	if id in ["arena_prova", "ultima_eclusa"]:
		return
	var n := int(area / (150.0 if not sub else 260.0))
	for c in n:
		var cx := rng.randf_range(-4.0, w + 4.0)
		var cz := rng.randf_range(-4.0, h + 4.0)
		var tipo := rng.randi() % 6
		# mancha densa no meio e rala na borda; uma em cada quatro é um campo largo
		var campo := c % 4 == 0 and not sub
		var raio := rng.randf_range(3.2, 5.5) if campo else rng.randf_range(1.2, 2.4)
		for k in (rng.randi_range(34, 60) if campo else rng.randi_range(8, 16)):
			var a := rng.randf() * TAU
			var r := rng.randf() * raio
			var x := cx + cos(a) * r
			var z := cz + sin(a) * r
			var v := livre.relva(x, z)
			if v < 0.5:
				continue
			var q := Vector3(x, livre.altura(x, z) - 0.02, z)
			var g := rng.randf() * 360.0
			if sub:
				var cor: Color = pal["cristais"][c % (pal["cristais"] as Array).size()]
				if tipo == 5:
					if k < 4:
						_cristal(sc, pal, 4 * c + 1 + (k & 1) * 4, q, g, rng.randf_range(0.25, 0.7))
				elif tipo < 3:
					sc.put(N + "Mushroom_Common", sc.em(q, g, rng.randf_range(0.8, 1.7)), _luminoso(cor), false, 55.0)
				else:
					sc.put(N + "Fern_1", sc.em(q, g, rng.randf_range(0.10, 0.2)), {"planta": pal["planta"]}, false, 55.0)
				continue
			match tipo:
				0: sc.put(N + "Flower_3_Single", sc.em(q, g, rng.randf_range(0.30, 0.44)), {}, false, 50.0)
				1: sc.put(N + "Flower_4_Single", sc.em(q, g, rng.randf_range(0.28, 0.40)), {}, false, 50.0)
				2: sc.put(N + "Clover_1", sc.em(q, g, rng.randf_range(0.45, 0.75)), {}, false, 45.0)
				3: sc.put(N + ("Flower_3_Group" if k % 3 == 0 else "Clover_2"), sc.em(q, g, rng.randf_range(0.32, 0.5)), {}, false, 50.0)
				4: sc.put(N + "Plant_7_Big", sc.em(q, g, rng.randf_range(0.6, 0.95)), {"planta": Color(1.7, 1.45, 1.75), "flor": Color(1.9, 1.6, 1.9)}, false, 45.0)
				5:
					if k < 2:
						sc.put(N + "Fern_1", sc.em(q, g, rng.randf_range(0.15, 0.28)), {"balanco": 0.03}, false, 60.0)
	if id == "arena_prova":
		return
	# pedrinhas e lajes na beira das estradas
	for r in sc.terrain.roads:
		var pts: Array = r["pts"]
		for j in pts.size() - 1:
			var a: Vector2 = pts[j]
			var b: Vector2 = pts[j + 1]
			var len := a.distance_to(b)
			var dir := (b - a) / maxf(len, 0.01)
			var lado := Vector2(-dir.y, dir.x)
			var d := 0.0
			while d < len:
				d += rng.randf_range(1.4, 5.0)
				var q := a + dir * d + lado * (float(r["w"]) * 0.5 + rng.randf_range(-0.35, 0.45)) * (1.0 if rng.randf() < 0.5 else -1.0)
				if sc.terrain.outside_dist(q.x, q.y) > 0.0 or sc.terrain.road_dist(q.x, q.y) < -0.6:
					continue
				var pid: String = _escolhe(["Pebble_Round_1", "Pebble_Round_2", "Pebble_Round_1", "Pebble_Round_3", "Pebble_Square_3"], rng.randi())
				sc.put(N + pid, sc.em(Vector3(q.x, sc.terrain.height(q.x, q.y) - 0.01, q.y), rng.randf() * 360.0, rng.randf_range(0.55, 1.3)), {"tinta": pal["pedra"] * Color(0.86, 0.82, 0.86)}, false, 45.0)

## Vitórias-régias, juncos e pedras em volta de uma água.
static func margem(sc: Node3D, r: Rect2, pal: Dictionary, sub: bool) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(str(r))
	var per := 2.0 * (r.size.x + r.size.y)
	var d := 0.0
	while d < per:
		d += rng.randf_range(0.8, 2.4)
		var u := d
		var q := Vector2.ZERO
		if u < r.size.x: q = r.position + Vector2(u, 0)
		elif u < r.size.x + r.size.y: q = r.position + Vector2(r.size.x, u - r.size.x)
		elif u < 2.0 * r.size.x + r.size.y: q = r.end - Vector2(u - r.size.x - r.size.y, 0)
		else: q = Vector2(r.position.x, r.end.y - (u - 2.0 * r.size.x - r.size.y))
		q += (r.get_center() - q).normalized() * rng.randf_range(0.2, 1.8)
		if sc.terrain.road_dist(q.x, q.y) < 0.6 or sc.terrain.outside_dist(q.x, q.y) > 0.0:
			continue
		var y: float = sc.terrain.height(q.x, q.y)
		if y < -0.75:
			continue
		if rng.randf() < 0.3 or sub:
			sc.put(N + str(_escolhe(["Rock_Medium_1", "Rock_Medium_2", "Rock_Medium_3"], rng.randi())), sc.em(Vector3(q.x, y - 0.1, q.y), rng.randf() * 360.0, rng.randf_range(0.18, 0.42)), {"pedra": pal["pedra"]}, true, 80.0)
		else:
			sc.put(N + ("Grass_Wispy_Tall" if rng.randf() < 0.5 else "Grass_Common_Tall"), sc.em(Vector3(q.x, y - 0.05, q.y), rng.randf() * 360.0, Vector3(0.8, rng.randf_range(0.6, 1.0), 0.8)), {"relva": 1, "tinta": (pal["grama"][2] if rng.randf() < 0.5 else pal["arbusto"][2]) * 1.05}, false, 60.0)

# ---------------- estruturas ----------------
static func estruturas(sc: Node3D, map: Dictionary, pal: Dictionary) -> void:
	for b in map.get("blocked", []):
		var nm: String = b.get("name", "")
		var r := Rect2(float(b["x0"]), float(b["z0"]), float(b["x1"]) - float(b["x0"]), float(b["z1"]) - float(b["z0"]))
		if "Ruínas" in nm:
			ruinas(sc, r, pal)
		elif "Casa das Bombas" in nm:
			casa_das_bombas(sc, r, pal)
		elif "Esteira" in nm:
			esteira(sc, r, pal)
	for s in map.get("structures", []):
		if s["type"] == "house":
			casa(sc, s, map, pal)
	for p in map.get("props", []):
		if p["t"] == "monument":
			monumento(sc, p, pal)
	if map.get("city", false):
		muralha(sc, map, pal)
		postes(sc, map)
		if map.get("capital", false):
			capital(sc, map, pal)
	if map.get("id", "") == "arena_prova":
		arena(sc, pal)
	if map.get("id", "") == "oficina_soterrada":
		trilhos(sc)

## Estilos das casas: telha, reboco, porta, pano e andares.
const CASAS := [
	{"telha": Color(1.12, 1.0, 0.94), "sat": 0.92, "reboco": Color(1.10, 1.04, 0.96), "porta": "Door_2_Round", "andares": 2, "pano": Color(1.5, 0.75, 0.6)},
	{"telha": Color(0.72, 1.12, 1.52), "sat": 0.34, "reboco": Color(1.06, 1.06, 1.08), "porta": "Door_4_Round", "andares": 1, "pano": Color(0.6, 1.1, 1.25)},
	{"telha": Color(1.42, 1.22, 0.72), "sat": 0.62, "reboco": Color(1.12, 1.02, 0.88), "porta": "Door_8_Round", "andares": 2, "pano": Color(1.5, 1.25, 0.55)},
]
const CASAS_NACAR := [
	{"telha": Color(0.66, 1.05, 1.62), "sat": 0.30, "reboco": Color(1.12, 1.12, 1.16), "porta": "Door_4_Round", "andares": 2, "pano": Color(0.65, 1.0, 1.4)},
	{"telha": Color(0.62, 1.24, 1.30), "sat": 0.30, "reboco": Color(1.12, 1.10, 1.10), "porta": "Door_2_Round", "andares": 1, "pano": Color(0.6, 1.25, 1.2)},
	{"telha": Color(1.12, 0.98, 1.28), "sat": 0.42, "reboco": Color(1.14, 1.08, 1.12), "porta": "Door_8_Round", "andares": 2, "pano": Color(1.3, 0.9, 1.4)},
]

## Casa modular na mesma caixa (w × d) de data/maps.json: térreo de pedra ou reboco, andar de madeira e reboco,
## telhado de telhas com oitão, chaminé, janelas com venezianas, lampião, heras e vasos de flor.
static func casa(sc: Node3D, s: Dictionary, map: Dictionary, pal: Dictionary) -> void:
	var hx := float(s["x"])
	var hz := float(s["z"])
	var raiz: Transform3D = sc.em(Vector3(hx, sc.terrain.height(hx, hz) - 0.05, hz), float(s["rot"]))
	var w := float(s["w"])
	var d := float(s["d"])
	var est := int(s.get("style", 0))
	var nacar: bool = map.get("id", "") == "vau_de_nacar"
	var cs: Dictionary = (CASAS_NACAR if nacar else CASAS)[est % 3]
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%s|%s|casa" % [hx, hz])
	var op := {"reboco": cs["reboco"], "variacao": 0.0}
	var andares: int = cs["andares"]
	var fh := 2.75
	var ey := fh / 3.0
	var nx := maxi(2, roundi(w / 2.0))
	var nz := maxi(2, roundi(d / 2.0))
	var porta := nx / 2 if rng.randf() < 0.6 else 0
	for f in andares:
		var y := f * fh
		var tj := "Wall_UnevenBrick_" if (f == 0 and est % 3 != 1) else "Wall_Plaster_"
		for face in 4:
			var cel := nx if face % 2 == 0 else nz
			var compr := w if face % 2 == 0 else d
			var fora := (d if face % 2 == 0 else w) / 2.0
			var giro := face * PI / 2.0
			var cw := compr / cel
			for c in cel:
				var u := -compr / 2.0 + (c + 0.5) * cw
				var t := raiz * Transform3D(Basis(Vector3.UP, giro), Vector3.ZERO) * Transform3D(Basis.from_scale(Vector3(cw / 2.0, ey, 1.0)), Vector3(u, y, fora - 0.1))
				var sorte := rng.randf()
				if f == 0 and face == 0 and c == porta:
					sc.put(V + tj + "Door_Round", t, op)
					sc.put(V + "DoorFrame_Round_Brick", t, op)
					sc.put(V + str(cs["porta"]), t * Transform3D(Basis(), Vector3(-0.55, 0, -0.05)), op)
				elif sorte < (0.72 if face == 0 else 0.42):
					sc.put(V + tj + "Window_Wide_Round", t, op)
					sc.put(V + "Window_Wide_Round1", t, op)
					if sorte < 0.5:
						sc.put(V + "WindowShutters_Wide_Round_Open", t, {"tinta": cs["pano"].lerp(Color.WHITE, 0.35)})
					if face == 0 and f == 0:
						sc.put(N + "Bush_Common_Flowers", t * sc.em(Vector3(0, -0.05, 0.42), rng.randf() * 360.0, 0.34), _op_arvore(TIPOS["bush"], pal, est), false, 60.0)
				elif f == 1 and sorte > 0.8:
					sc.put(V + "Wall_Plaster_WoodGrid", t, op)
				else:
					sc.put(V + tj + "Straight", t, op)
					if sorte > 0.78 and face != 0:
						sc.put(V + str(_escolhe(["Prop_Vine1", "Prop_Vine2", "Prop_Vine4"], c + est)), t * Transform3D(Basis(), Vector3(0, 2.3, 0.12)), {}, false, 70.0)
			# canto
			var ct := raiz * Transform3D(Basis(Vector3.UP, giro), Vector3.ZERO) * Transform3D(Basis.from_scale(Vector3(1.0, ey, 1.0)), Vector3(compr / 2.0 - 0.02, y, fora - 0.02))
			if f == 0 and est % 3 != 1:
				sc.put(V + "Corner_Exterior_Brick", ct * Transform3D(Basis(Vector3.UP, PI / 2.0), Vector3(-0.08, 0, -0.08)), op)
			else:
				sc.put(V + "Corner_Exterior_Wood", ct * Transform3D(Basis.from_scale(Vector3(1.6, 1, 1.6)), Vector3(-0.06, 0, -0.06)), op)
	telhado(sc, raiz, w, d, fh * andares, cs, op, est, rng)
	# frente: lampião, banco ou carroça e vasos, colados na casa
	var px := -w / 2.0 + (porta + 0.5) * w / nx
	sc.put(A + "Lantern_Wall", raiz * sc.em(Vector3(px + 1.05, 1.35, d / 2.0), 0.0, 0.8), {"emissao": Color(0.10, 0.07, 0.03)}, false, 70.0)
	sc.put(A + str(_escolhe(["Vase_2", "Vase_4"], est)), raiz * sc.em(Vector3(px - 1.15, 0, d / 2.0 + 0.35), 0.0, 1.3), {}, true, 70.0)
	sc.put(N + "Flower_4_Single", raiz * sc.em(Vector3(px - 1.15, 0.5, d / 2.0 + 0.35), 0.0, 0.32), {}, false, 60.0)
	match est % 3:
		0: sc.put(V + "Prop_Wagon", raiz * sc.em(Vector3(w / 2.0 + 0.95, 0, 0.6), 0.0, 0.8), {}, true, 90.0)
		1:
			sc.put(A + "Barrel", raiz * sc.em(Vector3(w / 2.0 + 0.45, 0, d / 2.0 - 0.6), 0.0, 1.25), {}, true, 90.0)
			sc.put(A + "Crate_Wooden", raiz * sc.em(Vector3(w / 2.0 + 0.55, 0, d / 2.0 - 1.7), 12.0, 0.8), {}, true, 90.0)
		2: sc.put(A + "Bench", raiz * sc.em(Vector3(px + (1.9 if px < 0.1 else -2.6), 0, d / 2.0 + 0.4), 0.0, 0.85), {}, true, 90.0)

static func telhado(sc: Node3D, raiz: Transform3D, w: float, d: float, y: float, cs: Dictionary, op: Dictionary, est: int, rng: RandomNumberGenerator) -> void:
	var top := {"telha": cs["telha"], "telha_sat": cs["sat"], "variacao": 0.0}
	top.merge(op)
	var vao := minf(w, d)
	var compr := maxf(w, d)
	var mod := "Roof_RoundTiles_4x6" if compr / vao < 1.7 else "Roof_RoundTiles_4x8"
	var mc := 6.0 if mod.ends_with("6") else 8.0
	var ex := vao / 4.0
	var ey := ex * 0.80
	var g := raiz * Transform3D(Basis(Vector3.UP, PI / 2.0 if w >= d else 0.0), Vector3(0, y + 0.05, 0))
	sc.put(V + mod, g * Transform3D(Basis.from_scale(Vector3(ex, ey, compr / mc)), Vector3.ZERO), top)
	for k in [1.0, -1.0]:
		sc.put(V + "Roof_Front_Brick4", g * Transform3D(Basis(Vector3.UP, 0.0 if k > 0 else PI), Vector3(0, 0, k * (compr / 2.0 - 0.05))) * Transform3D(Basis.from_scale(Vector3(ex, ey, 0.8)), Vector3.ZERO), op)
	if cs.get("chamine", true):
		sc.put(V + ("Prop_Chimney" if est % 2 == 0 else "Prop_Chimney2"), g * Transform3D(Basis.from_scale(Vector3(0.95, 0.95, 0.95)), Vector3(vao * 0.22, vao * 0.24, -compr * 0.22)), op)
	if est % 3 != 2:
		for k in ([0.0] if compr < 6.5 else [-1.3, 1.3]):
			sc.put(V + "Roof_Dormer_RoundTile", g * Transform3D(Basis.from_scale(Vector3(0.9, 0.85, 0.85)), Vector3(vao * 0.12, vao * 0.10, float(k) + compr * 0.10)), top)

## Pedra talhada das peças da Kenney (muralha com ameias, torres, fonte), com a alvenaria pintada do kit de vila.
static func _alvenaria(cor: Color, tx := "T_Brick.jpg", esc := 0.34) -> Dictionary:
	return {"cores": {"*": cor}, "tri": tx, "tri_esc": esc, "musgo": 0.35, "variacao": 0.02, "altura_tom": 3.0}

static func _pedra_cidade(map: Dictionary) -> Color:
	return Color("#d4d4e4") if map.get("id", "") == "vau_de_nacar" else Color("#f0d8b0")

static func _telha_torre(map: Dictionary) -> Dictionary:
	if map.get("id", "") == "vau_de_nacar":
		return {"telha": Color(0.66, 1.05, 1.62), "telha_sat": 0.30}
	return {"telha": Color(1.12, 1.0, 0.94), "telha_sat": 0.92}

static func _passagens(sc: Node3D, map: Dictionary) -> Array:
	var gaps := []
	for r in sc.terrain.roads:
		for q in [r["pts"][0], r["pts"][r["pts"].size() - 1]]:
			gaps.append(q)
	for pt in map.get("portals", []):
		gaps.append(Vector2(float(pt["x"]), float(pt["z"])))
	return gaps

## Pano de muro com o kit de masmorra: alvenaria, contraforte e parapeito. t: centro do pé do pano, frente em z.
static func pano_de_muro(sc: Node3D, t: Transform3D, larg: float, alt: float, op: Dictionary, k: int, ameia := true) -> void:
	sc.put("masmorra/" + ("wall_cracked" if k % 7 == 3 else "wall"), t * Transform3D(Basis.from_scale(Vector3((larg + 0.04) / 4.6, alt / 4.6, 1.15)), Vector3.ZERO), op)
	if ameia:
		sc.put("masmorra/" + ("barrier_column" if k % 2 else "barrier"), t * Transform3D(Basis.from_scale(Vector3((larg + 0.04) / 4.6, 0.62, 2.1)), Vector3(0, alt - 0.05, 0)), op)

static func op_muro(map: Dictionary, pal: Dictionary) -> Dictionary:
	var cor := Color(0.98, 1.0, 1.12) if map.get("id", "") == "vau_de_nacar" else Color(1.34, 1.14, 0.86)
	return {"pedra": cor, "musgo": 0.35, "musgo_cor": pal["grama"][1], "altura_tom": 3.0}

## Torre com o kit de vila: alvenaria redonda de cantos, seteiras, cornija de madeira e telhado de telhas.
static func _torre(sc: Node3D, map: Dictionary, x: float, z: float, larg: float, alt: float) -> void:
	var base: Transform3D = sc.em(Vector3(x, sc.terrain.height(x, z) - 0.15, z))
	var op := {"variacao": 0.0, "altura_tom": 3.0, "reboco": Color(1.12, 1.1, 1.12) if map.get("id", "") == "vau_de_nacar" else Color(1.12, 1.02, 0.88)}
	var andares := maxi(1, roundi(alt / 2.9))
	var fh := alt / andares
	var m := larg / 2.0
	for f in andares:
		for lado in 4:
			var g := Transform3D(Basis(Vector3.UP, lado * PI / 2.0), Vector3.ZERO)
			var pe := base * g * Transform3D(Basis.from_scale(Vector3(m, fh / 3.0, 1.0)), Vector3(0, f * fh, m - 0.1))
			if f == andares - 1:
				sc.put(V + "Wall_UnevenBrick_Window_Thin_Round", pe, op)
				sc.put(V + "Window_Thin_Round1", pe, {})
			else:
				sc.put(V + "Wall_UnevenBrick_Straight", pe, op)
			sc.put(V + "Corner_Exterior_Brick", base * g * Transform3D(Basis.from_scale(Vector3(1.35, fh / 3.0, 1.35)) * Basis(Vector3.UP, PI / 2.0), Vector3(m - 0.12, f * fh, m - 0.12)), op)
	sc.put(V + "Roof_Tower_RoundTiles", base * Transform3D(Basis.from_scale(Vector3.ONE * larg / 4.1), Vector3(0, alt, 0)), _telha_torre(map))

## Muralha com parapeito, torres nos cantos e nas passagens; mais alta na capital.
static func muralha(sc: Node3D, map: Dictionary, pal: Dictionary) -> void:
	var w: float = sc.terrain.w
	var h: float = sc.terrain.h
	var cap: bool = map.get("capital", false)
	var gaps := _passagens(sc, map)
	var ins := 0.4
	var alt := 3.9 if cap else 2.5
	var lados := [[Vector2(ins, ins), Vector2(w - ins, ins)], [Vector2(w - ins, ins), Vector2(w - ins, h - ins)], [Vector2(w - ins, h - ins), Vector2(ins, h - ins)], [Vector2(ins, h - ins), Vector2(ins, ins)]]
	var op := op_muro(map, pal)
	for sd in lados:
		var a: Vector2 = sd[0]
		var b: Vector2 = sd[1]
		var len := a.distance_to(b)
		var dir := (b - a) / len
		var n := int(len / 3.6)
		var seg := len / n
		for k in n:
			var c := a + dir * (k + 0.5) * seg
			var perto := false
			for g in gaps:
				if c.distance_to(g) < 5.0:
					perto = true
			if perto:
				continue
			var y: float = sc.terrain.height(c.x, c.y)
			pano_de_muro(sc, Transform3D(Basis(Vector3.UP, atan2(-dir.y, dir.x)), Vector3(c.x, y - 0.15, c.y)), seg, alt, op, k + int(a.x))
			var dentro := (Vector2(w, h) * 0.5 - c).normalized()
			if (k * 7 + int(a.x)) % 5 < 2:
				var gi := 0.0
				if absf(dir.x) > 0.5: gi = 0.0 if dentro.y > 0 else 180.0
				else: gi = 90.0 if dentro.x > 0 else -90.0
				var off := Vector3(sin(deg_to_rad(gi)), 0, cos(deg_to_rad(gi)))
				sc.put(V + str(_escolhe(["Prop_Vine1", "Prop_Vine5", "Prop_Vine2"], k)), sc.em(Vector3(c.x, y + alt * 0.72, c.y) + off * 0.72, gi, 1.15), {"hera": Color(0.4, 0.62, 0.24)}, false, 80.0)
				sc.put(N + "Bush_Common_Flowers", sc.em(Vector3(c.x, y - 0.05, c.y) + off * 1.15, k * 60.0, 0.5), _op_arvore(TIPOS["bush"], pal, k), true, 80.0)
	for c in [Vector2(ins, ins), Vector2(w - ins, ins), Vector2(ins, h - ins), Vector2(w - ins, h - ins)]:
		_torre(sc, map, c.x, c.y, 4.6 if cap else 3.4, 6.4 if cap else 4.2)
	for g in gaps:
		var gp: Vector2 = g
		if gp.x > 1.5 and gp.x < w - 1.5 and gp.y > 1.5 and gp.y < h - 1.5:
			continue
		var ao := Vector2(0, 1) if (gp.x <= 1.5 or gp.x >= w - 1.5) else Vector2(1, 0)
		for k in [-1.0, 1.0]:
			var tp: Vector2 = Vector2(clampf(gp.x, ins, w - ins), clampf(gp.y, ins, h - ins)) + ao * float(k) * 5.4
			_torre(sc, map, tp.x, tp.y, 3.2 if cap else 2.6, 6.0 if cap else 3.8)
	if cap:
		for sd in lados:
			for f in [0.25, 0.75]:
				var tp: Vector2 = (sd[0] as Vector2).lerp(sd[1], f)
				var livre := true
				for g in gaps:
					if tp.distance_to(g) < 7.5:
						livre = false
				if livre:
					_torre(sc, map, tp.x, tp.y, 3.0, 5.4)

## Postes com lampião pela margem das ruas.
static func postes(sc: Node3D, map: Dictionary) -> void:
	for r in sc.terrain.roads:
		var pts: Array = r["pts"]
		var acc := 0
		for k in range(1, pts.size()):
			var a: Vector2 = pts[k - 1]
			var b: Vector2 = pts[k]
			var seg := a.distance_to(b)
			var dir := (b - a) / maxf(seg, 0.01)
			var nrm := Vector2(-dir.y, dir.x)
			var t := 0.0
			while t < seg:
				acc += 1
				if acc % 3 == 0:
					var lado := 1.0 if acc % 2 == 0 else -1.0
					var q := a + dir * t + nrm * lado * (float(r["w"]) / 2.0 + 0.9)
					if q.x > 3 and q.y > 3 and q.x < sc.terrain.w - 3 and q.y < sc.terrain.h - 3 and sc.terrain.road_dist(q.x, q.y) > 0.3:
						poste(sc, Vector3(q.x, sc.terrain.height(q.x, q.y), q.y), rad_to_deg(atan2(-nrm.x * lado, -nrm.y * lado)))
				t += 4.0

static func poste(sc: Node3D, pos: Vector3, giro: float, luz := false) -> void:
	var t: Transform3D = sc.em(pos, giro)
	sc.put(V + "Corner_Exterior_Wood", t * Transform3D(Basis.from_scale(Vector3(1.25, 1.05, 1.25)), Vector3.ZERO), {}, true, 90.0)
	sc.put(A + "Lantern_Wall", t * Transform3D(Basis.from_scale(Vector3.ONE * 0.95), Vector3(0, 1.9, 0.1)), {"emissao": Color(0.12, 0.08, 0.03)}, true, 90.0)
	if luz:
		var l := OmniLight3D.new()
		l.light_color = Color("#ffc878")
		l.light_energy = 0.9
		l.omni_range = 6.0
		l.position = t * Vector3(0, 2.6, 1.0)
		sc.add_child(l)

## Capital: portões nas saídas das ruas e estandartes na face de dentro da muralha.
static func capital(sc: Node3D, map: Dictionary, pal: Dictionary) -> void:
	var w: float = sc.terrain.w
	var h: float = sc.terrain.h
	for r in sc.terrain.roads:
		for q in [r["pts"][0], r["pts"][r["pts"].size() - 1]]:
			var gp: Vector2 = q
			if gp.x > 1.5 and gp.x < w - 1.5 and gp.y > 1.5 and gp.y < h - 1.5:
				continue
			var gx := clampf(gp.x, 0.5, w - 0.5)
			var gz := clampf(gp.y, 0.5, h - 0.5)
			var deitado := gp.y <= 1.5 or gp.y >= h - 1.5
			var g := 0.0 if deitado else 90.0
			var larg := float(r["w"]) + 1.6
			var gy: float = sc.terrain.height(gx, gz) - 0.1
			# folha de madeira do portão dentro de um arco de pedra, entre dois panos de muralha
			var fl: AABB = MM.caixa(V + "DoorFrame_Round_Brick")
			for l in [-1.0, 1.0]:
				# as duas folhas abertas para dentro, encostadas no arco
				sc.put(V + "Door_8_Round", sc.em(Vector3(gx, gy, gz), g) * Transform3D(Basis(Vector3.UP, float(l) * 1.25) * Basis.from_scale(Vector3(larg / 2.3, 1.75, 1.6)), Vector3(float(l) * larg * 0.48, 0, 0.3)), {}, true)
			for l in [0.0, 180.0]:
				sc.put(V + "DoorFrame_Round_Brick", sc.em(Vector3(gx, gy, gz), g + l, Vector3((larg + 1.4) / fl.size.x, 4.9 / fl.size.y, 3.2)), {"tinta": Color(1.05, 0.98, 0.88)})
	var k := 0
	for lado in [[Vector2(0, 1.35), Vector2(1, 0), 0.0], [Vector2(0, h - 1.35), Vector2(1, 0), 180.0], [Vector2(1.35, 0), Vector2(0, 1), 90.0], [Vector2(w - 1.35, 0), Vector2(0, 1), -90.0]]:
		var t := 6.0
		while t < 56.0:
			var p: Vector2 = lado[0] + (lado[1] as Vector2) * t
			t += 6.0
			if sc.terrain.road_dist(p.x, p.y) < 3.0:
				continue
			k += 1
			var y: float = sc.terrain.height(p.x, p.y)
			sc.put(A + ("Banner_1_Cloth" if k % 2 else "Banner_2_Cloth"), sc.em(Vector3(p.x, y + 3.5, p.y), float(lado[2]), 1.25), {"pano": Color(1.1, 0.9, 0.8)}, false)

# ---------------- monumentos ----------------
static func monumento(sc: Node3D, p: Dictionary, pal: Dictionary) -> void:
	var x := float(p["x"])
	var z := float(p["z"])
	var root := Node3D.new()
	root.position = Vector3(x, sc.terrain.height(x, z), z)
	root.rotation_degrees.y = float(p.get("rot", 0))
	sc.add_child(root)
	var relogio: bool = p.get("style", "balance") == "clock"
	sc.put("cidade/fonte_redonda" if relogio else "cidade/fonte", sc.em(root.position - Vector3(0, 0.05, 0), 0.0, 1.0), {"pedra": Color(1.02, 1.04, 1.16) if relogio else Color(1.2, 1.04, 0.84)})
	for k in 10:
		var a := k * TAU / 10.0
		var q := root.position + Vector3(cos(a), 0, sin(a)) * 2.75
		sc.put(N + "Bush_Common_Flowers", sc.em(q, k * 47.0, 0.38), _op_arvore(TIPOS["bush"], pal, k), false, 80.0)
	if relogio:
		# torre do relógio: paredes do kit de vila em volta de um quadrado de 2,4 m e telhado de torre
		for f in 2:
			for lado in 4:
				var g := lado * PI / 2.0
				var t: Transform3D = sc.em(root.position, root.rotation_degrees.y) * Transform3D(Basis(Vector3.UP, g), Vector3.ZERO) * Transform3D(Basis.from_scale(Vector3(1.2, 1.1, 1.0)), Vector3(0, 0.4 + f * 3.3, 1.1))
				sc.put(V + ("Wall_UnevenBrick_Window_Thin_Round" if f == 0 else "Wall_Plaster_Straight"), t, {"reboco": Color(1.14, 1.12, 1.14)})
				if f == 0:
					sc.put(V + "Window_Thin_Round1", t, {})
				sc.put(V + "Corner_Exterior_Wood", sc.em(root.position, root.rotation_degrees.y) * Transform3D(Basis(Vector3.UP, g) * Basis.from_scale(Vector3(1.6, 1.1, 1.6)), Vector3.ZERO) * Transform3D(Basis(), Vector3(1.16 / 1.6, 0.4 / 1.1 + f * 3.0, 1.16 / 1.6)), {})
		sc.put(V + "Roof_Tower_RoundTiles", sc.em(root.position + Vector3(0, 7.3, 0), root.rotation_degrees.y, 0.62), {"telha": Color(0.66, 1.05, 1.62), "telha_sat": 0.3})
		var mostr: Material = sc.tinta(Color("#fff6e0"), "", 0.3, Color(0.12, 0.10, 0.06))
		var ouro: Material = sc.tinta(Color("#e8b84c"), "", 0.3, Color(0.12, 0.08, 0.02))
		for k in 4:
			var a := k * PI / 2.0
			var n := Vector3(sin(a), 0, cos(a))
			sc._part(root, Gear.cyl(0.92, 0.92, 0.10, 28), ouro, n * 1.24 + Vector3(0, 5.5, 0)).rotation = Vector3(PI / 2.0, a, 0)
			sc._part(root, Gear.cyl(0.80, 0.80, 0.14, 28), mostr, n * 1.24 + Vector3(0, 5.5, 0)).rotation = Vector3(PI / 2.0, a, 0)
			sc._part(root, Gear.box(Vector3(0.08, 0.56, 0.04)), ouro, n * 1.34 + Vector3(0, 5.7, 0)).rotation = Vector3(0, a, 0.35)
			sc._part(root, Gear.box(Vector3(0.07, 0.42, 0.04)), ouro, n * 1.35 + Vector3(0, 5.5, 0)).rotation = Vector3(0, a, -1.6)
	else:
		# a balança que dá nome à praça, montada com peças do kit em tom de bronze: coluna, travessão, correntes e pratos
		var br := {"tinta": Color(1.22, 0.94, 0.55), "emissao": Color(0.05, 0.03, 0.0)}
		var pau := V + "Corner_Exterior_Wood"
		var cp := MM.caixa(pau)
		var base: Transform3D = sc.em(root.position + Vector3(0, 4.0, 0), root.rotation_degrees.y)
		sc.put("masmorra/column", base * Transform3D(Basis.from_scale(Vector3(0.7, 2.5 / MM.caixa("masmorra/column").size.y, 0.7)), Vector3.ZERO), br)
		var tomba := Basis(Vector3.BACK, 0.10)
		sc.put(pau, base * Transform3D(tomba * Basis(Vector3.BACK, PI / 2.0) * Basis.from_scale(Vector3(1.5, 4.6 / cp.size.y, 1.5)), Vector3(0, 2.45, 0) + tomba * Vector3(2.3, 0, 0)), br)
		for k in [-1.0, 1.0]:
			var pt := Vector3(0, 2.45, 0) + tomba * Vector3(2.05 * k, 0, 0)
			for c in 3:
				var a := c * TAU / 3.0
				var pe := pt + Vector3(cos(a) * 0.62, -1.45, sin(a) * 0.62)
				var eixo := (pt - pe).normalized()
				sc.put(pau, base * Transform3D(Basis(Quaternion(Vector3.UP, eixo)) * Basis.from_scale(Vector3(0.28, pt.distance_to(pe) / cp.size.y, 0.28)), pe), br, false)
			sc.put(A + "Cauldron", base * Transform3D(Basis.from_scale(Vector3(1.55, 0.42, 1.55)), pt + Vector3(0, -1.7, 0)), {"tinta": Color(1.9, 1.3, 0.7)})
	for k in 6:
		# bancos e vasos de flor em volta da praça, virados para a água
		var a := (k + 0.5) * TAU / 6.0
		var q := root.position + Vector3(cos(a), 0, sin(a)) * 3.5
		if k % 2 == 0:
			sc.put(A + "Vase_4", sc.em(q, 0.0, 1.5), {}, true, 80.0)
			sc.put(N + "Flower_4_Single", sc.em(q + Vector3(0, 0.6, 0), k * 50.0, 0.42), {}, false, 70.0)

# ---------------- lugares ----------------
## Ruína da estação antiga: paredes de pedra do kit com alturas quebradas, arco, colunas, entulho, hera e o sino.
static func ruinas(sc: Node3D, r: Rect2, pal: Dictionary) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(str(r) + "ruina")
	var c := r.get_center()
	var y: float = sc.terrain.height(c.x, c.y)
	var pc: Color = pal["pedra"]
	var op := {"tinta": pc, "musgo": 0.6, "musgo_cor": pal["grama"][1], "altura_tom": 2.5}
	var kc := {"pedra": pc, "musgo": pal.get("musgo_f", 0.7), "musgo_cor": pal["grama"][1], "altura_tom": 3.0}
	for face in 4:
		var compr := r.size.x if face % 2 == 0 else r.size.y
		var fora := (r.size.y if face % 2 == 0 else r.size.x) / 2.0
		var n := maxi(2, int(compr / 3.2))
		var cw := compr / n
		for k in n:
			if rng.randf() < 0.14:
				continue
			var t: Transform3D = sc.em(Vector3(c.x, y - 0.1, c.y), face * 90.0) * Transform3D(Basis(), Vector3(-compr / 2.0 + (k + 0.5) * cw, 0, fora - 0.4))
			var alt := rng.randf_range(2.2, 4.4) if rng.randf() > 0.3 else rng.randf_range(0.7, 1.3)
			sc.put("masmorra/" + str(_escolhe(["wall_broken", "wall_cracked", "wall", "wall_broken", "wall_arched"], k + face)) if alt > 1.4 else "ruinas/mureta", t * (Transform3D(Basis.from_scale(Vector3(cw * 1.02 / 4.6, alt / 4.6, 0.8)), Vector3.ZERO) if alt > 1.4 else Transform3D(Basis.from_scale(Vector3(cw / 7.0, 0.45, 1.0)), Vector3.ZERO)), kc)
			if rng.randf() < 0.5:
				sc.put(V + str(_escolhe(["Prop_Vine1", "Prop_Vine2", "Prop_Vine5"], k)), t * Transform3D(Basis.from_scale(Vector3.ONE * 0.9), Vector3(0, minf(alt, 2.4) * 0.85, 0.42)), {}, false, 80.0)
			if rng.randf() < 0.55:
				var q := t * Vector3(rng.randf_range(-0.6, 0.6), 0.15, rng.randf_range(-1.6, -0.7))
				sc.put(V + "Prop_Brick%d" % (rng.randi() % 4 + 1), sc.em(q, rng.randf() * 360.0, rng.randf_range(1.4, 2.6)), {"tinta": pc}, true, 60.0)
	# arco de pedra no meio e colunas caídas
	sc.put(V + "DoorFrame_Round_Brick", sc.em(Vector3(c.x, y - 0.1, c.y), 0.0, Vector3(2.0, 1.75, 2.6)), op)
	for k in [-1.0, 1.0]:
		sc.put("ruinas/coluna" + ("" if k > 0 else "_quebrada"), sc.em(Vector3(c.x + k * 2.3, y - 0.1, c.y), 0.0, 1.0), kc)
	for k in 6:
		var q := Vector3(rng.randf_range(r.position.x + 1.0, r.end.x - 1.0), y, rng.randf_range(r.position.y + 1.0, r.end.y - 1.0))
		sc.put(N + "Rock_Medium_%d" % (k % 3 + 1), sc.em(q - Vector3(0, 0.1, 0), rng.randf() * 360.0, rng.randf_range(0.2, 0.42)), {"pedra": pc}, true, 90.0)
		if not pal["caverna"] > 0.0:
			sc.put(N + str(_escolhe(["Fern_1", "Bush_Common", "Flower_3_Group"], k)), sc.em(q + Vector3(0.9, 0, 0.6), rng.randf() * 360.0, [0.25, 0.55, 0.4][k % 3]), _op_arvore(TIPOS["bush"], pal, k), false, 80.0)
	# o sino rachado (mistério dos sinos): caldeirão do kit emborcado, em bronze
	var b := Basis.from_euler(Vector3(0.25, 0.4, PI - 0.55)) * Basis.from_scale(Vector3(1.5, 1.7, 1.5))
	sc.put(A + "Cauldron", Transform3D(b, Vector3(c.x - 1.0, y + 1.25, c.y + minf(3.0, r.size.y * 0.3))), {"tinta": Color(1.6, 1.15, 0.62)}, true, 0.0)

static func casa_das_bombas(sc: Node3D, r: Rect2, pal: Dictionary) -> void:
	var c := r.get_center()
	# galpão com o kit de vila na caixa inteira, comporta de água ao lado e canos (barris) na margem
	casa(sc, {"x": c.x, "z": c.y, "w": r.size.x, "d": r.size.y, "rot": 180, "style": 1}, {"id": "vau_de_nacar"}, pal)
	var y: float = sc.terrain.height(c.x, c.y)
	var wm := MM.caixa(K + "town/wheel")
	var e := 4.2 / maxf(wm.size.y, wm.size.x)
	var op := {"cores": {"*": Color("#b07c54")}, "tri": "T_Trim_Furniture.jpg", "tri_esc": 0.4}
	var gira := PI / 2.0 if wm.size.z < wm.size.x else 0.0
	var b := Basis(Vector3.UP, gira) * Basis.from_scale(Vector3.ONE * e)
	sc.put(K + "town/wheel", Transform3D(b, Vector3(r.end.x + 0.55, y + 1.7, c.y) - b * wm.get_center()), op)
	for k in 3:
		sc.put(A + "Barrel_Holder", sc.em(Vector3(r.position.x - 1.0, y, c.y - 2.0 + k * 1.9), 90.0, 1.4), {}, true)
	fumaca(sc, Vector3(c.x - r.size.x * 0.22, y + 9.2, c.y - 0.8))

static func fumaca(sc: Node3D, pos: Vector3) -> void:
	var f := CPUParticles3D.new()
	f.amount = 14
	f.lifetime = 5.0
	f.preprocess = 5.0
	f.direction = Vector3(0.3, 1, 0.1)
	f.spread = 10.0
	f.gravity = Vector3(0.25, 0.3, 0)
	f.initial_velocity_min = 0.4
	f.initial_velocity_max = 0.7
	f.scale_amount_min = 0.7
	f.scale_amount_max = 1.2
	var cv := Curve.new()
	cv.add_point(Vector2(0, 0.35))
	cv.add_point(Vector2(1, 1.0))
	f.scale_amount_curve = cv
	var q := QuadMesh.new()
	q.size = Vector2(2.6, 2.6)
	f.mesh = q
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 0.0))
	g.add_point(0.2, Color(1, 1, 1, 0.5))
	g.set_color(g.get_point_count() - 1, Color(1, 1, 1, 0.0))
	f.color_ramp = g
	f.material_override = sc._particle_mat(Color(0.96, 0.95, 1.0, 0.8), sc.fumo("smoke_08"), 4.0)
	f.position = pos
	sc.add_child(f)

## Esteira da oficina: plataforma de tábuas sobre vigas, com caixas de minério, barris e trilho de ferro.
static func esteira(sc: Node3D, r: Rect2, pal: Dictionary) -> void:
	var c := r.get_center()
	var y: float = sc.terrain.height(c.x, c.y)
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	var z := r.position.y + 1.0
	var k := 0
	while z < r.end.y:
		k += 1
		for ix in 4:
			var x := r.position.x + 1.0 + ix * 2.0
			sc.put(V + "Floor_WoodDark", sc.em(Vector3(x, y + 0.95, z), 90.0 if (ix + k) % 2 else 0.0), {}, true)
			if ix in [0, 3]:
				sc.put(V + "Corner_Exterior_Wood", sc.em(Vector3(x + (-0.85 if ix == 0 else 0.85), y - 0.3, z), 0.0, Vector3(1.8, 0.42, 1.8)), {}, true)
				sc.put(V + "Prop_WoodenFence_Extension1", sc.em(Vector3(x + (-0.9 if ix == 0 else 0.9), y + 0.95, z), 90.0, Vector3(1, 0.7, 1)), {}, true)
		if k % 2 == 0:
			var q := Vector3(c.x + rng.randf_range(-2.2, 2.2), y + 0.97, z)
			var g := rng.randf() * 360.0
			match k / 2 % 4:
				0:
					sc.put(A + "Crate_Metal", sc.em(q, g, 1.3), {})
				1:
					sc.put(N + "Rock_Medium_2", sc.em(q, g, 0.45), {"pedra": Color(1.2, 0.9, 1.2)})
					_cristal(sc, pal, 1, q + Vector3(0.7, 0.1, 0.2), g, 0.55)
				2:
					sc.put(A + "Barrel", sc.em(q, g, 1.3), {})
					sc.put(A + "Chain_Coil", sc.em(q + Vector3(1.3, 0, 0), g, 1.2), {})
				3:
					sc.put(A + "Workbench", sc.em(q, 90.0, 1.2), {})
		z += 2.0

static func trilhos(sc: Node3D) -> void:
	for r in sc.terrain.roads:
		var pts: Array = r["pts"]
		for i in pts.size() - 1:
			var a: Vector2 = pts[i]
			var b: Vector2 = pts[i + 1]
			var len := a.distance_to(b)
			var dir := (b - a) / len
			var lado := Vector2(-dir.y, dir.x)
			var g := rad_to_deg(atan2(dir.x, dir.y))
			var d := 0.4
			while d < len:
				var c := a + dir * d
				if sc.terrain.outside_dist(c.x, c.y) <= 0.0:
					sc.put(V + "Corner_Exterior_Wood", Transform3D(Basis(Vector3.UP, deg_to_rad(g)) * Basis(Vector3.BACK, PI / 2.0) * Basis.from_scale(Vector3(0.7, 0.60, 1.3)), Vector3(c.x, sc.terrain.height(c.x, c.y) + 0.04, c.y) + Basis(Vector3.UP, deg_to_rad(g)) * Vector3(0.9, 0, 0)), {}, false, 60.0)
					for k in [-0.55, 0.55]:
						var rp: Vector2 = c + lado * float(k)
						sc.put(V + "Corner_Exterior_Wood", Transform3D(Basis(Vector3.UP, deg_to_rad(g)) * Basis(Vector3.RIGHT, PI / 2.0) * Basis.from_scale(Vector3(0.35, 0.31, 0.45)), Vector3(rp.x, sc.terrain.height(rp.x, rp.y) + 0.12, rp.y) - Vector3(dir.x, 0, dir.y) * 0.45), {"tinta": Color(0.62, 0.52, 0.62)}, false, 60.0)
				d += 0.9

static func arena(sc: Node3D, pal: Dictionary) -> void:
	var w: float = sc.terrain.w
	var h: float = sc.terrain.h
	var op := {"pedra": Color(1.42, 1.12, 0.80), "altura_tom": 3.0, "musgo": 0.0}
	# coliseu: arcada embaixo, galeria de arcos recuada em cima, colunas, estandartes e estátuas nos cantos
	for face in 4:
		var compr := w if face % 2 == 0 else h
		var fora := (h if face % 2 == 0 else w) / 2.0
		var n := int(compr / 4.0)
		var cw := compr / n
		for k in n:
			var u := -compr / 2.0 + (k + 0.5) * cw
			var lado: Transform3D = sc.em(Vector3(w / 2.0, -0.1, h / 2.0), face * 90.0)
			var entrada := face == 2 and absf(u) < 2.6
			var t := lado * Transform3D(Basis(), Vector3(u, 0, fora - 0.35))
			if not entrada:
				sc.put("masmorra/" + ("wall_archedwindow_gated" if k % 2 else "wall"), t * Transform3D(Basis.from_scale(Vector3(cw * 1.01 / 4.6, 0.95, 1.2)), Vector3.ZERO), op)
			sc.put("masmorra/barrier", t * Transform3D(Basis.from_scale(Vector3(cw * 1.01 / 4.6, 0.55, 2.4)), Vector3(0, 4.3, 0)), op)
			sc.put("masmorra/stairs_wide", t * Transform3D(Basis(Vector3.UP, 0.0) * Basis.from_scale(Vector3(cw * 1.02 / MM.caixa("masmorra/stairs_wide").size.x, 0.62, 0.9)), Vector3(0, 3.0, 2.6)), op, false)
			sc.put("masmorra/wall_arched", t * Transform3D(Basis.from_scale(Vector3(cw * 1.01 / 4.6, 0.9, 1.2)), Vector3(0, 5.4, 5.2)), op)
			sc.put("ruinas/coluna", lado * Transform3D(Basis.from_scale(Vector3(0.85, 0.92, 0.85)), Vector3(u + cw * 0.5, 0, fora - 0.7)), op)
			if k % 2 == 1 and not entrada:
				sc.put(A + ("Banner_1_Cloth" if k % 4 == 1 else "Banner_2_Cloth"), t * Transform3D(Basis(Vector3.UP, PI) * Basis.from_scale(Vector3.ONE * 1.3), Vector3(cw * 0.5, 4.0, -1.0)), {"pano": Color(1.3, 0.72, 0.55)}, false)
	for c in [Vector2(2.5, 2.5), Vector2(w - 2.5, 2.5), Vector2(2.5, h - 2.5), Vector2(w - 2.5, h - 2.5)]:
		var pf: Vector2 = (Vector2(w, h) * 0.5 - c).normalized()
		sc.put("ruinas/estatua", sc.em(Vector3(c.x - pf.x * 3.4, 4.3, c.y - pf.y * 3.4), rad_to_deg(atan2(pf.x, pf.y)), 1.25), op)
		var fb := MM.caixa(K + "graveyard/fire-basket")
		var e := 1.7 / fb.size.y
		sc.put(K + "graveyard/fire-basket", sc.em(Vector3(c.x, 0, c.y), 0.0, e), {"cores": {"*": Color("#8c7080")}})
		chama(sc, Vector3(c.x, 1.55, c.y), 1.1)
		sc.put("hexa/weaponrack", sc.em(Vector3(c.x + (2.0 if c.x < w / 2 else -2.0), 0, c.y), 0.0, 1.2), {})
		sc.put(A + "Dummy", sc.em(Vector3(c.x, 0, c.y + (2.2 if c.y < h / 2 else -2.2)), 45.0, 1.25), {})
		sc.put("hexa/target", sc.em(Vector3(c.x + (3.6 if c.x < w / 2 else -3.6), 0, c.y - signf(c.y - h / 2) * -0.6), 0.0 if c.y < h / 2 else 180.0, 1.2), {})

## Fogo pintado: línguas em cartões virados para a câmera (partículas com disco macio), brasas e a luz.
static func chama(sc: Node3D, pos: Vector3, esc := 1.0, com_luz := true) -> OmniLight3D:
	for camada in [[Color(1.0, 0.45, 0.16, 0.9), 0.95, 0.0], [Color(1.0, 0.80, 0.34, 0.95), 0.62, 0.02]]:
		var f := CPUParticles3D.new()
		f.amount = 18
		f.lifetime = 0.8
		f.preprocess = 1.0
		f.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
		f.emission_sphere_radius = 0.14 * esc
		f.direction = Vector3.UP
		f.spread = 8.0
		f.gravity = Vector3(0, 1.6, 0) * esc
		f.initial_velocity_min = 0.35 * esc
		f.initial_velocity_max = 0.8 * esc
		f.scale_amount_curve = Gear.shrink_curve()
		var q := QuadMesh.new()
		q.size = Vector2(float(camada[1]), float(camada[1]) * 1.5) * esc
		f.mesh = q
		var mt: StandardMaterial3D = sc._particle_mat(camada[0], sc.fumo("flame_05"), 0.6)
		mt.blend_mode = BaseMaterial3D.BLEND_MODE_ADD if float(camada[2]) > 0.0 else BaseMaterial3D.BLEND_MODE_MIX
		f.material_override = mt
		f.position = pos + Vector3(0, float(camada[2]), 0)
		f.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		sc.add_child(f)
	if not com_luz:
		return null
	var l := OmniLight3D.new()
	l.light_color = Color("#ffb060")
	l.light_energy = 1.3
	l.omni_range = 8.0 * esc
	l.position = pos + Vector3(0, 0.6, 0)
	sc.add_child(l)
	return l

# ---------------- acampamento e portais ----------------
## Um ponto do acampamento livre de NPCs, objetos, portais, peças e estrada.
static func _livre_camp(sc: Node3D, map: Dictionary, p: Vector2, r: float) -> bool:
	for n in map.get("npcs", []) + map.get("objects", []):
		if p.distance_to(Vector2(float(n["x"]), float(n["z"]))) < r + 1.2:
			return false
	for pt in map.get("portals", []):
		if p.distance_to(Vector2(float(pt["x"]), float(pt["z"]))) < r + float(pt["radius"]) + 1.0:
			return false
	for pr in map.get("props", []):
		if float(pr["r"]) > 0.0 and p.distance_to(Vector2(float(pr["x"]), float(pr["z"]))) < r + float(pr["r"]):
			return false
	return sc.terrain.road_dist(p.x, p.y) > r * 0.5

static func acampamento(sc: Node3D, map: Dictionary, pal: Dictionary) -> void:
	var gp: Dictionary = map.get("guardPost", {})
	if gp.is_empty() or float(gp["safeRadius"]) <= 0.0 or float(gp["safeRadius"]) > 30.0:
		return
	var center := Vector2(float(gp["x"]), float(gp["z"]))
	var fogo := center
	for k in 40:
		var a := k * 2.4
		var cand := center + Vector2(cos(a), sin(a)) * (4.0 + k * 0.25)
		if _livre_camp(sc, map, cand, 1.6):
			fogo = cand
			break
	var fp := Vector3(fogo.x, sc.terrain.height(fogo.x, fogo.y), fogo.y)
	var cf := MM.caixa(K + "nature/campfire_stones")
	sc.put(K + "nature/campfire_stones", sc.em(fp, 0.0, 1.6 / cf.size.x), {"cores": {"stone": Color("#b8b0c0"), "dirt": Color("#8c6a5c"), "*": Color("#a87450")}, "tri": "chao_rocha.jpg", "tri_esc": 0.8})
	sc.fire_light = chama(sc, fp + Vector3(0, 0.25, 0), 1.0)
	sc.put(A + "Cauldron", sc.em(fp + Vector3(1.35, 0, -0.5), 20.0, 0.85), {})
	for k in 2:
		var a := 0.6 + k * 2.4
		sc.put(A + "Bench", sc.em(fp + Vector3(cos(a) * 2.0, 0, sin(a) * 2.0), 90.0 - rad_to_deg(a), 0.9), {})
	var brasas := CPUParticles3D.new()
	brasas.amount = 20
	brasas.lifetime = 1.8
	brasas.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	brasas.emission_sphere_radius = 0.25
	brasas.direction = Vector3(0, 1, 0)
	brasas.spread = 20.0
	brasas.gravity = Vector3(0, 0.6, 0)
	brasas.initial_velocity_min = 0.6
	brasas.initial_velocity_max = 1.4
	brasas.scale_amount_curve = Gear.shrink_curve()  # brasas apagam encolhendo (D190)
	var bq := QuadMesh.new()
	bq.size = Vector2(0.12, 0.12)
	brasas.mesh = bq
	brasas.material_override = sc._particle_mat(Color(1.6, 1.0, 0.4, 1.0), sc._soft_disc(), 1.0)
	brasas.position = fp + Vector3(0, 0.5, 0)
	sc.add_child(brasas)
	# barraca, mantimentos, estandarte e placa em lugares livres em volta
	var spots := []
	for k in 60:
		var a := k * 2.39996 + 1.0
		var cand := center + Vector2(cos(a), sin(a)) * (5.0 + k * 0.18)
		if cand.distance_to(fogo) > 3.4 and _livre_camp(sc, map, cand, 1.8):
			var ok := true
			for s in spots:
				if (s as Vector2).distance_to(cand) < 3.6:
					ok = false
					break
			if ok:
				spots.append(cand)
		if spots.size() >= 4:
			break
	for i in spots.size():
		var sp: Vector2 = spots[i]
		var t: Transform3D = sc.em(Vector3(sp.x, sc.terrain.height(sp.x, sp.y), sp.y), rad_to_deg(atan2(fogo.x - sp.x, fogo.y - sp.y)))
		match i:
			0:
				sc.put("cidade/tenda", t * sc.em(Vector3.ZERO, 0.0, 0.8), {"pano": Color("#e8905c")})
				sc.put(A + "Bag", t * sc.em(Vector3(1.9, 0, 0.7), 40.0, 1.1), {})
			1:
				sc.put(A + "Crate_Wooden", t * sc.em(Vector3(0, 0.1, 0), 20.0, 1.0), {})
				sc.put(A + "FarmCrate_Apple", t * sc.em(Vector3(0.05, 1.22, 0), 45.0, 1.1), {}, false)
				sc.put(A + "Barrel", t * sc.em(Vector3(1.15, 0, -0.1), 0.0, 1.25), {})
				sc.put(A + "WeaponStand", t * sc.em(Vector3(-1.6, 0, 0), 0.0, 1.2), {})
			2:
				sc.put(V + "Corner_Exterior_Wood", t * Transform3D(Basis.from_scale(Vector3(1.4, 1.7, 1.4)), Vector3.ZERO), {})
				sc.put(A + "Banner_1", t * sc.em(Vector3(0.05, 3.9, 0), 0.0, 1.3), {"pano": Color(1.1, 0.9, 0.8)})
			3:
				sc.put("cripta/post", t * sc.em(Vector3.ZERO, 0.0, 0.8), {})
				for l in 2:
					sc.put(V + "Floor_WoodDark", t * Transform3D(Basis(Vector3.UP, 0.25 - 0.6 * l) * Basis(Vector3.RIGHT, PI / 2.0) * Basis.from_scale(Vector3(0.5, 1.0, 0.16)), Vector3(0.25 - 0.4 * l, 1.75 - 0.42 * l, 0.14)), {}, true, 80.0)
				sc.put(A + "Bucket_Wooden_1", t * sc.em(Vector3(0.9, 0, 0.2), 0.0, 1.3), {})
	for k in [-1.0, 1.0]:
		var lp := center + Vector2(k * 3.5, -3.0)
		if not _livre_camp(sc, map, lp, 0.8):
			lp = center + Vector2(k * 3.5, 3.0)
		poste(sc, Vector3(lp.x, sc.terrain.height(lp.x, lp.y), lp.y), 90.0 * k, true)

## Portais: arco de pedra do kit, com hera, e o véu de luz.
static func portais(sc: Node3D, map: Dictionary, pal: Dictionary) -> void:
	for pt in map.get("portals", []):
		var x := float(pt["x"])
		var z := float(pt["z"])
		var ang := atan2(sc.terrain.w / 2.0 - x, sc.terrain.h / 2.0 - z)
		var pos := Vector3(x, sc.terrain.height(x, z), z)
		var t: Transform3D = sc.em(pos, rad_to_deg(ang))
		sc.put(V + "DoorFrame_Round_Brick", t * Transform3D(Basis.from_scale(Vector3(2.5, 1.85, 3.4)), Vector3(0, -0.1, 0.1)), {"tinta": pal["pedra"], "musgo": 0.5, "musgo_cor": pal["grama"][1], "altura_tom": 2.5})
		for k in [-1.0, 1.0]:
			if not pal["caverna"] > 0.0:
				sc.put(N + "Bush_Common", t * sc.em(Vector3(k * 2.3, 0, 0.1), k * 70.0, 0.5), _op_arvore(TIPOS["bush"], pal, 1), true, 90.0)
			sc.put(V + ("Prop_Vine1" if k > 0 else "Prop_Vine2"), t * sc.em(Vector3(k * 1.75, 3.4, 0.55), 0.0, 1.1), {}, false, 90.0)
			sc.put(N + "Rock_Medium_2", t * sc.em(Vector3(k * 2.5, -0.1, -0.5), k * 50.0, 0.42), {"pedra": pal["pedra"]}, true, 90.0)
		var root := Node3D.new()
		root.transform = t
		sc.add_child(root)
		var veu := QuadMesh.new()
		veu.size = Vector2(3.0, 4.1)
		var vm := StandardMaterial3D.new()
		vm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		vm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		vm.cull_mode = BaseMaterial3D.CULL_DISABLED
		vm.albedo_color = Color(1.0, 0.86, 0.52, 0.5)
		vm.albedo_texture = _veu()
		var vmi: MeshInstance3D = sc._part(root, veu, vm, Vector3(0, 2.05, 0))
		vmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var fag := CPUParticles3D.new()
		fag.amount = 26
		fag.lifetime = 2.8
		fag.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		fag.emission_box_extents = Vector3(1.3, 0.1, 0.4)
		fag.direction = Vector3(0, 1, 0)
		fag.gravity = Vector3(0, 0.4, 0)
		fag.initial_velocity_min = 0.2
		fag.initial_velocity_max = 0.6
		fag.scale_amount_curve = Gear.shrink_curve()
		var fq := QuadMesh.new()
		fq.size = Vector2(0.14, 0.14)
		fag.mesh = fq
		fag.material_override = sc._particle_mat(Color(1.5, 1.2, 0.6, 1.0), sc._soft_disc(), 1.0)
		fag.position = Vector3(0, 0.2, 0)
		root.add_child(fag)

static func _veu() -> GradientTexture2D:
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 0.95))
	g.set_color(1, Color(1, 1, 1, 0.0))
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.62)
	t.fill_to = Vector2(1.0, 0.62)
	t.width = 64
	t.height = 64
	return t

# ---------------- arredores ----------------
## Fora da área jogável: bosque nas colinas (mapas abertos) ou paredões de pedra (embaixo da terra), para o mundo ter
## fundo. As estradas que saem e os rios ficam abertos.
static func arredores(sc: Node3D, map: Dictionary, pal: Dictionary) -> void:
	var id: String = map.get("id", "")
	if id in SUB:
		return   # paredão de rocha (composicao.gd)
	var w: float = sc.terrain.w
	var h: float = sc.terrain.h
	var sub: bool = pal["caverna"] > 0.0
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(id + "|arredores")
	var gaps := _passagens(sc, map)
	var fundo := 38.0
	var alvo := int((w + h) * 2.0 * fundo / (62.0 if not sub else 120.0))
	var tent := 0
	while alvo > 0 and tent < 6000:
		tent += 1
		var x := rng.randf_range(-fundo, w + fundo)
		var z := rng.randf_range(-fundo, h + fundo)
		var out: float = sc.terrain.outside_dist(x, z)
		# mais cheio perto da borda, rareando para o fundo
		if out < 4.5 or rng.randf() < out / fundo * 0.55:
			continue
		var ok := float(sc.terrain.carve_mask(x, z)[2]) < 0.1
		for g in gaps:
			var gv: Vector2 = g
			if sc.terrain.outside_dist(gv.x, gv.y) > 0.0 or gv.x < 3.0 or gv.y < 3.0 or gv.x > w - 3.0 or gv.y > h - 3.0:
				var pra_fora := (gv - Vector2(clampf(gv.x, 6.0, w - 6.0), clampf(gv.y, 6.0, h - 6.0))).normalized()
				var rel := Vector2(x, z) - gv
				if rel.dot(pra_fora) > -2.0 and absf(rel.dot(Vector2(-pra_fora.y, pra_fora.x))) < 5.0:
					ok = false
		if not ok:
			continue
		alvo -= 1
		var y: float = sc.terrain.height(x, z)
		var giro := rng.randf() * 360.0
		if sub:
			var e := rng.randf_range(1.4, 3.8)
			sc.put(N + "Rock_Medium_%d" % (rng.randi() % 3 + 1), sc.em(Vector3(x, y - 0.6 * e, z), giro, Vector3(e, e * rng.randf_range(0.9, 1.7), e)), {"pedra": pal["pedra"], "musgo": 0.5, "musgo_cor": pal["grama"][1]}, out < 14.0)
			if rng.randf() < 0.3 and out < 16.0:
				_cristal(sc, pal, 4 * rng.randi_range(0, 9) + 1, Vector3(x + e * 1.4, sc.terrain.height(x + e * 1.4, z), z), giro, rng.randf_range(1.3, 2.4))
			continue
		var tipo := "tree_pine"
		var sorte := rng.randf()
		if id == "brejo_bombas":
			tipo = "tree_willow" if sorte < 0.6 else ("tree_dead" if sorte < 0.72 else "tree_round")
		elif sorte < 0.52:
			tipo = "tree_round"
		elif sorte < 0.64:
			tipo = "tree_birch"
		var info: Dictionary = TIPOS[tipo]
		var mid: String = N + str(_escolhe(info["ids"], rng.randi()))
		var e2 := float(info["tam"]) * rng.randf_range(0.95, 1.55) / MM.caixa(mid).size.y
		_arvore(sc, mid, Vector3(x, y - 0.2, z), giro, e2, _op_arvore(info, pal, rng.randi() % 8), info, out < 16.0)
		if rng.randf() < 0.35 and out < 14.0:
			sc.put(N + "Bush_Common", sc.em(Vector3(x + 1.8, sc.terrain.height(x + 1.8, z) - 0.1, z), giro, rng.randf_range(0.7, 1.3)), _op_arvore(TIPOS["bush"], pal, 1), false, 110.0)
	# pedras grandes nas colinas
	if not sub:
		for k in 26:
			var a := rng.randf() * TAU
			var x := w / 2.0 + cos(a) * (w / 2.0 + rng.randf_range(6.0, 24.0)) * 1.25
			var z := h / 2.0 + sin(a) * (h / 2.0 + rng.randf_range(6.0, 24.0)) * 1.25
			if sc.terrain.outside_dist(x, z) < 5.0 or float(sc.terrain.carve_mask(x, z)[2]) > 0.1:
				continue
			var e := rng.randf_range(0.8, 2.2)
			sc.put(N + "Rock_Medium_%d" % (k % 3 + 1), sc.em(Vector3(x, sc.terrain.height(x, z) - 0.4 * e, z), rng.randf() * 360.0, e), {"pedra": pal["pedra"], "musgo": 0.3}, false)
