## Cenário com modelos prontos (D200): troca árvores, pedras, arbustos, troncos, casas e muralhas
## feitos de caixas e cilindros por peças CC0 dos kits da Kenney (nature, fantasy-town, castle,
## graveyard). Só o visual: posições e raios de colisão continuam os de data/maps.json (o servidor
## decide colisão); cada peça só precisa caber no mesmo lugar.
extends RefCounted

const Kit := preload("res://scripts/kit_models.gd")

const UNDERGROUND := ["oficina_soterrada", "galerias_eco", "cava_primeira", "ultima_eclusa"]

## Modelos por tipo de peça: [ids], tamanho-alvo em metros (com s = 1) e o eixo medido.
const TYPES := {
	"tree_round": {"ids": ["nature/tree_oak", "nature/tree_default", "nature/tree_detailed", "nature/tree_fat"], "size": 4.8, "axis": "y", "sway": 0.012},
	"tree_pine": {"ids": ["nature/tree_pineRoundA", "nature/tree_pineTallA", "nature/tree_pineDefaultA", "nature/tree_pineRoundC"], "size": 6.2, "axis": "y", "sway": 0.008},
	"tree_birch": {"ids": ["nature/tree_default_fall", "nature/tree_simple_dark", "nature/tree_thin_dark"], "size": 5.2, "axis": "y", "sway": 0.012},
	"tree_willow": {"ids": ["nature/tree_thin_dark", "nature/tree_default_dark", "nature/tree_oak_dark"], "size": 4.8, "axis": "y", "sway": 0.015},
	"tree_dead": {"ids": ["graveyard/pine-crooked", "graveyard/pine-fall-crooked"], "size": 3.8, "axis": "y", "sway": 0.0},
	"bush": {"ids": ["nature/plant_bushDetailed", "nature/plant_bush", "nature/plant_bushLarge"], "size": 1.15, "axis": "y", "sway": 0.02},
	"rock_l": {"ids": ["nature/rock_largeA", "nature/rock_largeC", "nature/rock_largeE", "nature/rock_tallA"], "size": 2.6, "axis": "xz"},
	"rock_m": {"ids": ["nature/rock_largeC", "nature/rock_tallE", "nature/rock_largeA"], "size": 1.5, "axis": "xz"},
	"rock_s": {"ids": ["nature/rock_smallA", "nature/rock_smallC"], "size": 0.6, "axis": "xz"},
	"stump": {"ids": ["nature/stump_old", "nature/stump_round"], "size": 0.75, "axis": "y"},
	"log": {"ids": ["nature/log_large", "nature/log_stack"], "size": 2.3, "axis": "xz"},
	"reeds": {"ids": ["nature/plant_flatTall", "nature/grass_leafsLarge"], "size": 1.2, "axis": "y", "sway": 0.06},
	"mushroom": {"ids": ["nature/mushroom_redGroup", "nature/mushroom_tanGroup"], "size": 0.5, "axis": "y"},
	"pillar": {"ids": ["nature/statue_column", "nature/statue_columnDamaged", "nature/statue_obelisk"], "size": 2.7, "axis": "y"},
	"stall": {"ids": ["town/stall-red", "town/stall-green", "town/stall"], "size": 2.6, "axis": "xz"}, # D204: bancas do mercado
	"rubble": {"ids": ["graveyard/rocks-tall", "nature/stone_tallC"], "size": 1.4, "axis": "xz"},
}

## Trocas por mapa: embaixo da terra as pedras são de rocha nua; no Brejo, árvores escuras.
const MAP_IDS := {
	"under": {"rock_l": ["nature/stone_largeA", "nature/stone_largeC", "nature/stone_tallA"], "rock_m": ["nature/stone_tallC", "nature/stone_largeC"], "rock_s": ["nature/stone_smallA"], "tree_dead": ["graveyard/trunk"]},
	"brejo_bombas": {"tree_round": ["nature/tree_oak_dark", "nature/tree_default_dark"], "bush": ["nature/plant_bushLarge", "nature/plant_bushDetailed"]},
	"canais_eclusa": {"tree_round": ["nature/tree_oak_dark"]},
}

static func ids_for(t: String, map_id: String) -> Array:
	var over: Dictionary = MAP_IDS.get("under" if map_id in UNDERGROUND else map_id, {})
	if over.has(t):
		return over[t]
	return TYPES[t]["ids"] if TYPES.has(t) else []

## Cores do mapa sobre o kit: folhas e grama na paleta do mapa (o verde-água do kit destoava).
static func recolor_for(pal: Dictionary, variant: int, t: String) -> Dictionary:
	var leafs: Array = pal["leaves"]
	var leaf: Color = leafs[variant % leafs.size()]
	var rc := {"grass": pal["blade_tip"].lerp(pal["grass_b"], 0.35)}
	if t == "tree_pine":
		rc["leafsDark"] = Color("#3f6a44")
	elif t in ["tree_birch"] and variant % 2 == 0:
		rc["leafsFall"] = Color("#d8b04a")
	else:
		rc["leafs"] = leaf
	return rc

## Monta as peças de `map.props` que têm modelo; devolve true para as que foram trocadas.
static func build_props(sc: Node3D, map: Dictionary, pal: Dictionary) -> Dictionary:
	var map_id: String = map.get("id", "")
	var done := {}
	var groups := {} # chave -> [malha, [transforms], sombra]
	var extras := {} # flores e lápides em volta
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(map_id + "|kit")
	var i := 0
	for p in map.get("props", []):
		i += 1
		var t: String = p["t"]
		if not TYPES.has(t):
			continue
		var ids := ids_for(t, map_id)
		if ids.is_empty():
			continue
		var info: Dictionary = TYPES[t]
		var id: String = ids[(i * 7 + int(float(p["x"]))) % ids.size()]
		var rc := recolor_for(pal, i % 3, t)
		var tint := Color.WHITE
		if map_id in UNDERGROUND:
			tint = Color(0.82, 0.8, 0.84) if map_id == "galerias_eco" else Color(0.92, 0.82, 0.76)
		var sat := 1.0
		if id.begins_with("graveyard"):
			# pinheiros tortos e pedras do cemitério: quase sem cor, tom cinza-musgo (lugar sombrio)
			sat = 0.25
			tint = tint * Color(0.75, 0.8, 0.7)
		var m := Kit.mesh(id, rc, tint, float(info.get("sway", 0.0)), 0.012, sat)
		var aabb := m.get_aabb()
		var base := maxf(aabb.size.x, aabb.size.z) if info["axis"] == "xz" else aabb.size.y
		var s := float(p["s"]) * float(info["size"]) / maxf(base, 0.01)
		s *= rng.randf_range(0.9, 1.1)
		var x := float(p["x"])
		var z := float(p["z"])
		var y: float = sc.terrain.height(x, z)
		if t.begins_with("rock") or t == "rubble":
			y -= 0.06 * s
		var basis := Basis(Vector3.UP, deg_to_rad(float(p["rot"])) + rng.randf_range(-0.3, 0.3)).scaled(Vector3.ONE * s)
		var gk := "%s|%d" % [id, m.get_instance_id()]
		if not groups.has(gk):
			groups[gk] = [m, [], not t in ["rock_s", "mushroom", "reeds"]]
		groups[gk][1].append(Transform3D(basis, Vector3(x, y, z)))
		done[i] = true
		# flores e capim em volta das árvores (fora das estradas por tabela) nos mapas abertos
		if not map_id in UNDERGROUND and t.begins_with("tree") and t != "tree_dead":
			for k in rng.randi_range(1, 3):
				var a := rng.randf() * TAU
				var r := rng.randf_range(1.2, 2.6)
				var fx := x + cos(a) * r
				var fz := z + sin(a) * r
				if sc.terrain.road_dist(fx, fz) < 1.5:
					continue
				var fid: String = ["nature/flower_redA", "nature/flower_yellowA", "nature/flower_purpleA", "nature/grass_leafsLarge"][rng.randi() % (2 if map_id == "brejo_bombas" else 4) + (2 if map_id == "brejo_bombas" else 0)]
				if not extras.has(fid):
					extras[fid] = []
				extras[fid].append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(2.2, 3.2)), Vector3(fx, sc.terrain.height(fx, fz), fz)))
		# lápides e lanternas junto das árvores mortas do Brejo e dos Canais (os lugares sombrios)
		if t == "tree_dead" and map_id in ["brejo_bombas", "canais_eclusa"] and i % 3 == 0:
			var gid: String = ["graveyard/gravestone-cross", "graveyard/gravestone-round", "graveyard/gravestone-broken"][i % 3]
			var gx := x + 1.4
			if not extras.has(gid):
				extras[gid] = []
			extras[gid].append(Transform3D(Basis(Vector3.UP, rng.randf_range(-0.4, 0.4)).scaled(Vector3.ONE * 1.8), Vector3(gx, sc.terrain.height(gx, z), z)))
	for g in groups.values():
		sc._multimesh(g[0], null, g[1], g[2])
	for fid in extras.keys():
		var rc2 := {"grass": pal["blade_tip"]}
		sc._multimesh(Kit.mesh(fid, rc2, Color(0.8, 0.82, 0.78) if fid.begins_with("graveyard") else Color.WHITE, 0.04, 0.0 if fid.begins_with("nature") else 0.012, 0.3 if fid.begins_with("graveyard") else 1.0), null, extras[fid], false, 60.0)
	return done

## Casa montada com as paredes do fantasy-town-kit na mesma caixa (w × d) da casa antiga:
## térreo de pedra com porta e janelas, andar de madeira nas casas de estilo par, telhado de
## duas águas colorido por estilo, chaminé, lanterna na porta e carroça ou banca ao lado.
static func house(sc: Node3D, s: Dictionary) -> void:
	var root := Node3D.new()
	var hx := float(s["x"])
	var hz := float(s["z"])
	root.position = Vector3(hx, sc.terrain.height(hx, hz), hz)
	root.rotation_degrees.y = float(s["rot"])
	sc.add_child(root)
	var w := float(s["w"])
	var d := float(s["d"])
	var style := int(s.get("style", 0))
	var nx := maxi(2, roundi(w / 2.0))
	var nz := maxi(2, roundi(d / 2.0))
	var cw := w / nx
	var cd := d / nz
	var fh := 2.4 # altura de um andar
	var floors := 2 if style % 2 == 0 else 1
	# telhado do kit é vermelho: estilo 0 fica vermelho-telha, 1 ardósia azulada, 2 palha parda
	# D204: tons sóbrios (telha queimada, ardósia cinza, palha) em vez de vermelho e azul vivos
	var roof_c: Color = [Color(0.74, 0.6, 0.54), Color(0.56, 0.58, 0.62), Color(0.86, 0.7, 0.48)][style % 3]
	var roof_sat: float = [0.4, 0.0, 0.2][style % 3]
	var stone := ["town/wall", "town/wall-window-shutters", "town/wall-window-glass"]
	var wood := ["town/wall-wood", "town/wall-wood-window-shutters"]
	var pieces := {} # id -> [transforms]
	for f in floors:
		var y := f * fh
		var set_ids: Array = stone if f == 0 else wood
		# cada face: lista de células e o ângulo que leva a face +X do módulo para fora
		var faces := []
		for ix in nx:
			faces.append([Vector2(-w / 2.0 + (ix + 0.5) * cw, d / 2.0 - cd / 2.0), -PI / 2.0, ix, "front"])
			faces.append([Vector2(-w / 2.0 + (ix + 0.5) * cw, -d / 2.0 + cd / 2.0), PI / 2.0, ix, "back"])
		for iz in nz:
			faces.append([Vector2(w / 2.0 - cw / 2.0, -d / 2.0 + (iz + 0.5) * cd), 0.0, iz, "side"])
			faces.append([Vector2(-w / 2.0 + cw / 2.0, -d / 2.0 + (iz + 0.5) * cd), PI, iz, "side"])
		for fc in faces:
			var c: Vector2 = fc[0]
			var ang: float = fc[1]
			var idx: int = fc[2]
			var id: String = set_ids[(idx + style) % set_ids.size()]
			if f == 0 and fc[3] == "front" and idx == nx / 2:
				id = "town/wall-door"
			var horiz := absf(sin(ang)) > 0.5 # face da frente/fundo: o módulo gira 90°
			var b: Basis
			if horiz:
				b = Basis(Vector3.UP, ang) * Basis.from_scale(Vector3(cd, fh, cw))
			else:
				b = Basis(Vector3.UP, ang) * Basis.from_scale(Vector3(cw, fh, cd))
			if not pieces.has(id):
				pieces[id] = []
			pieces[id].append(Transform3D(b, Vector3(c.x, y, c.y)))
	# miolo (as paredes do kit só têm a casca de uma face)
	var core := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(w - 0.4, fh * floors - 0.1, d - 0.4)
	core.mesh = bm
	core.position = Vector3(0, (fh * floors) / 2.0, 0)
	core.material_override = sc.lit(Color("#7a6a5a"), false)
	root.add_child(core)
	for id in pieces.keys():
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = Kit.mesh(id, {}, Color(0.96, 0.9, 0.82), 0.0, 0.0, 0.45)
		mm.instance_count = pieces[id].size()
		for k in pieces[id].size():
			mm.set_instance_transform(k, pieces[id][k])
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		root.add_child(mmi)
	# telhado: uma peça de duas águas esticada sobre a casa toda (cumeeira ao longo do lado maior)
	var roof := MeshInstance3D.new()
	roof.mesh = Kit.mesh("town/roof-high-gable", {}, roof_c, 0.0, 0.01, roof_sat)
	roof.position = Vector3(0, fh * floors, 0)
	if w >= d:
		roof.rotation.y = PI / 2.0
		roof.scale = Vector3((d + 0.8) / 1.1, 2.0, (w + 0.6) / 1.14)
	else:
		roof.scale = Vector3((w + 0.8) / 1.1, 2.0, (d + 0.6) / 1.14)
	root.add_child(roof)
	for k in [-1.0, 1.0]: # oitões nas pontas
		var gab := MeshInstance3D.new()
		gab.mesh = Kit.mesh("town/roof-high-gable-end", {}, roof_c, 0.0, 0.01, roof_sat)
		gab.position = Vector3(0, fh * floors, 0)
		gab.scale = roof.scale
		gab.rotation.y = roof.rotation.y + (0.0 if k > 0 else PI)
		var along := Vector3(1, 0, 0) if w >= d else Vector3(0, 0, 1)
		gab.position += along * k * ((w if w >= d else d) / 2.0)
		gab.visible = false # o kit fecha a ponta com a própria peça "gable"; deixado para ajuste
		root.add_child(gab)
	var chim := MeshInstance3D.new()
	chim.mesh = Kit.mesh("town/chimney", {}, Color.WHITE, 0.0, 0.01)
	chim.position = Vector3(w / 4.0 - 0.3, fh * floors, -d / 4.0)
	chim.scale = Vector3.ONE * 2.2
	root.add_child(chim)
	_piece(root, "town/lantern", Vector3(cw * 0.5 + 0.6, 0, d / 2.0 + 0.5), 0.0, 1.5)
	if style % 2 == 0:
		_piece(root, "town/cart", Vector3(w / 2.0 + 1.3, 0, d / 2.0 - 0.8), 0.3, 2.0)
	else:
		_piece(root, ["town/stall-red", "town/stall-green"][style % 2], Vector3(-w / 2.0 - 1.4, 0, d / 2.0 - 1.0), PI / 2.0, 2.2)
	_piece(root, "town/banner-red" if style % 2 == 0 else "town/banner-green", Vector3(-w / 2.0 + 0.2, fh * 0.6, d / 2.0 + 0.1), -PI / 2.0, 1.6)

static func _piece(parent: Node3D, id: String, pos: Vector3, rot_y: float, scl: float) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = Kit.mesh(id, {}, Color.WHITE, 0.0, 0.01, 0.7)
	mi.position = pos
	mi.rotation.y = rot_y
	mi.scale = Vector3.ONE * scl
	parent.add_child(mi)
	return mi

## Fonte redonda em volta do monumento da praça.
static func fountain(sc: Node3D, p: Dictionary) -> void:
	var x := float(p["x"])
	var z := float(p["z"])
	var root := Node3D.new()
	root.position = Vector3(x, sc.terrain.height(x, z) - 0.05, z)
	sc.add_child(root)
	_piece(root, "town/fountain-round-detail", Vector3.ZERO, 0.0, 3.0)

## Postes com lanterna ao longo das ruas das cidades (pela margem, fora do leito da rua).
static func street_lamps(sc: Node3D, map: Dictionary) -> void:
	var xs := []
	for r in sc.terrain.roads:
		var pts: Array = r["pts"]
		var acc := 0.0
		for k in range(1, pts.size()):
			var a: Vector2 = pts[k - 1]
			var b: Vector2 = pts[k]
			var seg := a.distance_to(b)
			var dir := (b - a) / maxf(seg, 0.01)
			var nrm := Vector2(-dir.y, dir.x)
			var t := 0.0
			while t < seg:
				acc += 1
				if int(acc) % 3 == 0:
					var side := 1.0 if int(acc) % 2 == 0 else -1.0
					var q := a + dir * t + nrm * side * (float(r["w"]) / 2.0 + 0.9)
					if q.x > 3 and q.y > 3 and q.x < sc.terrain.w - 3 and q.y < sc.terrain.h - 3 and sc.terrain.road_dist(q.x, q.y) > 0.3: # D204: nada de poste no meio de outra rua ou da praça
						xs.append(Transform3D(Basis(Vector3.UP, atan2(nrm.x * side, nrm.y * side)).scaled(Vector3.ONE * 1.7), Vector3(q.x, sc.terrain.height(q.x, q.y), q.y)))
				t += 4.0
	sc._multimesh(Kit.mesh("town/lantern", {}, Color.WHITE, 0.0, 0.01), null, xs, true, 90.0)

## Muralha da cidade com as peças do castle-kit: trechos de muro com ameias, torres hexagonais
## nos cantos e torres quadradas com bandeira nas passagens.
static func city_walls(sc: Node3D, map: Dictionary) -> void:
	var w: float = sc.terrain.w
	var h: float = sc.terrain.h
	# pedra clara: o kit vem em tijolo alaranjado; quase sem cor e no tom da cidade
	var tint := Color(1.0, 0.93, 0.82) if map.get("id", "") == "pedrambar" else Color(0.9, 0.95, 1.02)
	var gaps := []
	for r in sc.terrain.roads:
		for q in [r["pts"][0], r["pts"][r["pts"].size() - 1]]:
			gaps.append(q)
	for pt in map.get("portals", []):
		gaps.append(Vector2(float(pt["x"]), float(pt["z"])))
	var walls := []
	var inset := 0.5
	var capital: bool = map.get("capital", false)
	var wall_h := 3.6 if capital else 2.0 # D204: muralha alta na capital
	var wall_t := 1.8 if capital else 1.2
	var sides := [[Vector2(inset, inset), Vector2(w - inset, inset)], [Vector2(w - inset, inset), Vector2(w - inset, h - inset)], [Vector2(w - inset, h - inset), Vector2(inset, h - inset)], [Vector2(inset, h - inset), Vector2(inset, inset)]]
	for sd in sides:
		var a: Vector2 = sd[0]
		var b: Vector2 = sd[1]
		var len := a.distance_to(b)
		var dir := (b - a) / len
		var n := int(len / 2.2)
		var seg := len / n
		for k in n:
			var c := a + dir * (k + 0.5) * seg
			var near_gap := false
			for g in gaps:
				if c.distance_to(g) < 5.0:
					near_gap = true
					break
			if near_gap:
				continue
			var ang := atan2(-dir.y, dir.x)
			var bs := Basis(Vector3.UP, ang) * Basis.from_scale(Vector3(seg + 0.02, wall_h, wall_t))
			walls.append(Transform3D(bs, Vector3(c.x, sc.terrain.height(c.x, c.y) - 0.1, c.y)))
	sc._multimesh(Kit.mesh("castle/wall", {}, tint, 0.0, 0.008, 0.15), null, walls)
	var tbase := []
	var ttop := []
	var troof := []
	for corner in [Vector2(inset, inset), Vector2(w - inset, inset), Vector2(inset, h - inset), Vector2(w - inset, h - inset)]:
		var y: float = sc.terrain.height(corner.x, corner.y)
		var bs := Basis.from_scale(Vector3.ONE * (5.0 if capital else 3.6))
		tbase.append(Transform3D(bs, Vector3(corner.x, y - 0.1, corner.y)))
		var cs := 5.0 if capital else 3.6
		ttop.append(Transform3D(bs, Vector3(corner.x, y - 0.1 + 1.31 * cs, corner.y)))
		troof.append(Transform3D(bs, Vector3(corner.x, y - 0.1 + 1.44 * cs, corner.y)))
	var flags := []
	for g in gaps:
		var gp: Vector2 = g
		if gp.x > 1.5 and gp.x < w - 1.5 and gp.y > 1.5 and gp.y < h - 1.5:
			continue
		var along := Vector2(0, 1) if (gp.x <= 1.5 or gp.x >= w - 1.5) else Vector2(1, 0)
		for k in [-1.0, 1.0]:
			var tp: Vector2 = Vector2(clampf(gp.x, inset, w - inset), clampf(gp.y, inset, h - inset)) + along * float(k) * 5.2
			var y: float = sc.terrain.height(tp.x, tp.y)
			var ts := 4.4 if capital else 3.0
			var bs := Basis.from_scale(Vector3(ts * 0.8, ts, ts * 0.8))
			tbase.append(Transform3D(bs, Vector3(tp.x, y - 0.1, tp.y)))
			ttop.append(Transform3D(bs, Vector3(tp.x, y - 0.1 + 1.31 * ts, tp.y)))
			troof.append(Transform3D(bs, Vector3(tp.x, y - 0.1 + 1.31 * ts + 0.13 * ts, tp.y)))
			flags.append(Transform3D(Basis.from_scale(Vector3.ONE * 2.2), Vector3(tp.x, y + 1.31 * ts + 0.13 * ts + 0.8 * ts, tp.y)))
	if capital:
		# torres intermediárias a cada ~15 m ao longo dos lados (fora das passagens)
		for sd in sides:
			var a: Vector2 = sd[0]
			var b: Vector2 = sd[1]
			for f in [0.25, 0.75]:
				var tp: Vector2 = a.lerp(b, f)
				var free := true
				for g in gaps:
					if tp.distance_to(g) < 7.5:
						free = false
				if not free:
					continue
				var y: float = sc.terrain.height(tp.x, tp.y)
				var bs := Basis.from_scale(Vector3(3.4, 4.0, 3.4))
				tbase.append(Transform3D(bs, Vector3(tp.x, y - 0.1, tp.y)))
				ttop.append(Transform3D(bs, Vector3(tp.x, y - 0.1 + 1.31 * 4.0, tp.y)))
				troof.append(Transform3D(bs, Vector3(tp.x, y - 0.1 + 1.44 * 4.0, tp.y)))
	sc._multimesh(Kit.mesh("castle/tower-hexagon-base", {}, tint, 0.0, 0.006, 0.15), null, tbase)
	sc._multimesh(Kit.mesh("castle/tower-hexagon-top", {}, tint, 0.0, 0.006, 0.15), null, ttop)
	sc._multimesh(Kit.mesh("castle/tower-hexagon-roof", {}, Color(0.62, 0.6, 0.62) if map.get("id", "") == "pedrambar" else Color(0.7, 0.8, 1.0), 0.0, 0.006, 0.0 if map.get("id", "") == "pedrambar" else 0.5), null, troof)
	sc._multimesh(Kit.mesh("castle/flag", {}, Color.WHITE, 0.0, 0.0), null, flags, false)

## Capital (D204): portões de pedra nas quatro saídas das ruas, estandartes e lanternas na face de
## dentro da muralha e um bosque do lado de fora (as árvores ficam fora da área jogável). Só visual:
## a colisão da cidade são as casas (structures) e peças com raio de data/maps.json.
static func capital_city(sc: Node3D, map: Dictionary) -> void:
	var w: float = sc.terrain.w
	var h: float = sc.terrain.h
	var tint := Color(1.0, 0.93, 0.82)
	# portões: arco do castle-kit esticado sobre a largura da rua, na linha da muralha
	var gate := Kit.mesh("castle/gate", {}, tint, 0.0, 0.008, 0.15)
	var ga := gate.get_aabb()
	var gates := []
	for r in sc.terrain.roads:
		for q in [r["pts"][0], r["pts"][r["pts"].size() - 1]]:
			var gp: Vector2 = q
			if gp.x > 1.5 and gp.x < w - 1.5 and gp.y > 1.5 and gp.y < h - 1.5:
				continue
			var gx := clampf(gp.x, 0.5, w - 0.5)
			var gz := clampf(gp.y, 0.5, h - 0.5)
			var across := gp.y <= 1.5 or gp.y >= h - 1.5 # muralha norte/sul: portão ao longo de X
			var span := float(r["w"]) + 4.0
			var sx := span / maxf(ga.size.x, 0.01)
			var b := Basis(Vector3.UP, 0.0 if across else PI / 2.0) * Basis.from_scale(Vector3(sx, 4.6 / maxf(ga.size.y, 0.01), 2.0 / maxf(ga.size.z, 0.01)))
			gates.append(Transform3D(b, Vector3(gx, sc.terrain.height(gx, gz) - 0.1, gz)))
	sc._multimesh(gate, null, gates)
	# estandartes e lanternas na face de dentro da muralha, alternados a cada 6 m
	var banners_r := []
	var banners_g := []
	var lamps := []
	var k := 0
	for side in [[Vector2(0, 1.6), Vector2(1, 0), 0.0], [Vector2(0, h - 1.6), Vector2(1, 0), PI], [Vector2(1.6, 0), Vector2(0, 1), PI / 2.0], [Vector2(w - 1.6, 0), Vector2(0, 1), -PI / 2.0]]:
		var o: Vector2 = side[0]
		var dir: Vector2 = side[1]
		var t := 6.0
		while t < 56.0:
			var p := o + dir * t
			t += 6.0
			if sc.terrain.road_dist(p.x, p.y) < 3.0:
				continue
			k += 1
			var y: float = sc.terrain.height(p.x, p.y)
			var xf := Transform3D(Basis(Vector3.UP, float(side[2]) - PI / 2.0).scaled(Vector3.ONE * 2.2), Vector3(p.x, y + 2.0, p.y))
			if k % 2 == 0:
				(banners_r if k % 4 == 0 else banners_g).append(xf)
			else:
				lamps.append(Transform3D(Basis.from_scale(Vector3.ONE * 1.9), Vector3(p.x, y + 3.75, p.y)))
	sc._multimesh(Kit.mesh("town/banner-red", {}, Color(0.85, 0.7, 0.6), 0.03, 0.0, 0.7), null, banners_r, false)
	sc._multimesh(Kit.mesh("town/banner-green", {}, Color(0.8, 0.75, 0.6), 0.03, 0.0, 0.6), null, banners_g, false)
	sc._multimesh(Kit.mesh("town/lantern", {}, Color.WHITE, 0.0, 0.01), null, lamps, false)
	# bosque do lado de fora da muralha (nada disso fica na área jogável)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("pedrambar|bosque")
	var forest := {}
	var ids := ["nature/tree_oak", "nature/tree_default", "nature/tree_pineRoundA", "nature/tree_pineTallA", "nature/tree_fat"]
	var n := 0
	while n < 170:
		var x := rng.randf_range(-26.0, w + 26.0)
		var z := rng.randf_range(-26.0, h + 26.0)
		var out := maxf(maxf(-x, x - w), maxf(-z, z - h))
		if out < 4.0:
			continue
		# deixa as estradas que saem pelos portões abertas
		if absf(z - 30.0) < 6.0 or absf(x - 30.0) < 5.0:
			continue
		n += 1
		var id: String = ids[rng.randi() % ids.size()]
		if not forest.has(id):
			forest[id] = []
		var s := rng.randf_range(2.6, 4.2)
		forest[id].append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * s), Vector3(x, sc.terrain.height(x, z) - 0.1, z)))
	for id in forest.keys():
		sc._multimesh(Kit.mesh(id, {"leafs": Color("#5f7f3e"), "leafsDark": Color("#3f6a44")}, Color(0.92, 0.95, 0.9), 0.01, 0.012, 0.8), null, forest[id])
