extends RefCounted
## Armas e peças de equipamento em estilo anime: perfis 2D extrudados (lâminas, pontas,
## guardas), metais com tom de aço/ouro, empunhaduras enroladas e cristais que brilham.
## Convenção das armas: origem no punho, +Y aponta para a ponta, +Z é o lado do gume.

const TOON := preload("res://shaders/toon.gdshader")
const OUTLINE := preload("res://shaders/outline.gdshader")

const STEEL := Color("#a9b2bd")
const STEEL_DARK := Color("#6c7480")
const GOLD := Color("#d9a441")
const WOOD := Color("#6b4a2e")
const LEATHER := Color("#4a3428")
const WRAP := Color("#2e2420")

static var _cache := {}
static var _arrays := {}   # ArrayMesh de extrude() -> listas da superfície

static func mat(color: Color, outline := true, emission := Color(0, 0, 0), thickness := 0.006) -> ShaderMaterial:
	var key := "%s|%s|%s|%s" % [color.to_html(), outline, emission.to_html(), thickness]
	if _cache.has(key):
		return _cache[key]
	var m := ShaderMaterial.new()
	m.shader = TOON
	m.set_shader_parameter("albedo", color)
	m.set_shader_parameter("emission", emission)
	m.set_shader_parameter("lit_level", 1.08)
	if outline:
		var o := ShaderMaterial.new()
		o.shader = OUTLINE
		o.set_shader_parameter("thickness", thickness)
		m.next_pass = o
	_cache[key] = m
	return m

static func part(parent: Node3D, mesh: Mesh, m: Material, pos: Vector3, scl := Vector3.ONE, rot := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = m
	mi.position = pos
	mi.scale = scl
	mi.rotation_degrees = rot
	parent.add_child(mi)
	return mi

## As malhas primitivas ficam em cache pelos parâmetros (compartilhadas; ninguém as altera depois): as armas
## assadas (D192) jogam fora as partes, e uma primitiva solta liberada no headless dá erro no servidor falso.
static func cyl(top: float, bottom: float, h: float, seg := 12) -> CylinderMesh:
	var key := "cyl|%s|%s|%s|%d" % [top, bottom, h, seg]
	if _cache.has(key):
		return _cache[key]
	var c := CylinderMesh.new()
	_cache[key] = c
	c.top_radius = top
	c.bottom_radius = bottom
	c.height = h
	c.radial_segments = seg
	c.rings = 1
	return c

static func sphere(r: float, seg := 12, rings := 6) -> SphereMesh:
	var key := "sph|%s|%d|%d" % [r, seg, rings]
	if _cache.has(key):
		return _cache[key]
	var s := SphereMesh.new()
	_cache[key] = s
	s.radius = r
	s.height = r * 2.0
	s.radial_segments = seg
	s.rings = rings
	return s

static func box(size: Vector3) -> BoxMesh:
	var key := "box|%s" % size
	if _cache.has(key):
		return _cache[key]
	var b := BoxMesh.new()
	_cache[key] = b
	b.size = size
	return b

static func torus(inner: float, outer: float, seg := 24, rs := 8) -> TorusMesh:
	var key := "tor|%s|%s|%d|%d" % [inner, outer, seg, rs]
	if _cache.has(key):
		return _cache[key]
	var t := TorusMesh.new()
	_cache[key] = t
	t.inner_radius = inner
	t.outer_radius = outer
	t.rings = seg
	t.ring_segments = rs
	return t

## Cristal (octaedro alongado).
static func crystal(r: float, h: float) -> SphereMesh:
	var key := "cry|%s|%s" % [r, h]
	if _cache.has(key):
		return _cache[key]
	var s := SphereMesh.new()
	_cache[key] = s
	s.radius = r
	s.height = h
	s.radial_segments = 4
	s.rings = 2
	return s

## Extruda um polígono 2D (plano XY, ordem anti-horária) com espessura depth no eixo Z.
## Faces planas, frente em +Z. (O Godot usa ordem horária como face da frente.)
static func extrude(points: PackedVector2Array, depth: float) -> ArrayMesh:
	var key := "ext|%s|%s" % [str(points), depth]
	if _cache.has(key):
		return _cache[key]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var hz := depth / 2.0
	var tris := Geometry2D.triangulate_polygon(points)
	# frente (+Z): inverte para ordem horária vista de +Z
	for i in range(0, tris.size(), 3):
		for k in [0, 2, 1]:
			var p: Vector2 = points[tris[i + k]]
			st.set_normal(Vector3(0, 0, 1))
			st.add_vertex(Vector3(p.x, p.y, hz))
	# trás (-Z)
	for i in range(0, tris.size(), 3):
		for k in [0, 1, 2]:
			var p: Vector2 = points[tris[i + k]]
			st.set_normal(Vector3(0, 0, -1))
			st.add_vertex(Vector3(p.x, p.y, -hz))
	# laterais
	var n := points.size()
	for i in n:
		var a: Vector2 = points[i]
		var b: Vector2 = points[(i + 1) % n]
		var e := b - a
		var nrm := Vector3(e.y, -e.x, 0).normalized()
		var va := Vector3(a.x, a.y, hz)
		var vb := Vector3(b.x, b.y, hz)
		var vc := Vector3(b.x, b.y, -hz)
		var vd := Vector3(a.x, a.y, -hz)
		for v in [va, vb, vc, va, vc, vd]:
			st.set_normal(nrm)
			st.add_vertex(v)
	# as listas ficam guardadas para o assado (Gear.bake): no headless a malha não devolve as listas
	var arr := st.commit_to_arrays()
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	_cache[key] = m
	_arrays[m] = arr
	return m

## Empunhadura enrolada (anéis escuros) ao longo de +Y.
static func grip(parent: Node3D, r: float, from_y: float, to_y: float, rings := 4, leather := LEATHER, wrap := WRAP) -> void:
	part(parent, cyl(r * 1.05, r * 1.05, to_y - from_y, 10), mat(leather), Vector3(0, (from_y + to_y) / 2.0, 0))
	for i in rings:
		var y := lerpf(from_y, to_y, (i + 0.5) / rings)
		part(parent, cyl(r * 1.22, r * 1.22, (to_y - from_y) / rings * 0.35, 10), mat(wrap, false), Vector3(0, y, 0))

# ---------------- armas por skin (D192) ----------------
# Cada arma é montada com as partes de sempre (MeshInstance3D com o material toon de uma cor) a partir da skin do
# item (skins.gd: faixa → família → id especial) e depois ASSADA (bake): as partes viram uma malha só, com a cor
# de cada uma na cor de vértice, em até 3 superfícies (com contorno, sem contorno, que brilha). A malha assada
# fica em cache por item, refino e modo leve; cada arma na mão custa 1 MeshInstance3D (mais a corda do arco).
const Skins := preload("res://scripts/skins.gd")
const TOON_VC := preload("res://shaders/toon_vc.gdshader")
const TOON_VC_SPIN := preload("res://shaders/toon_vc_spin.gdshader")
const VC_OUTLINE := 0.0026   # traço fino e só na silhueta, como o dos personagens (recuo)

## Modo leve (main.gd _apply_graphics): o assado pula os microdetalhes e o gume do refino não pulsa.
static var light_mode := false
static var _baked := {}
static var _vc_mats := {}

## Atalho de antes: a arma comum de faixa 1 da família (accent: cor do pomo, a guarnição da classe).
static func weapon(family: String, accent := GOLD) -> Node3D:
	if family == "":
		return Node3D.new()
	var s: Dictionary = Skins.of(family + "_t1").duplicate()
	s["accent"] = accent
	return _weapon_from(s, 0, "%s_t1|%s" % [family, accent.to_html()])

## A arma de um item (id de data/items.json) com o refino (enh 0..6). Aceita também o nome de uma família (faixa 1).
static func weapon_skin(def_id: String, enh := 0) -> Node3D:
	if def_id == "":
		return Node3D.new()
	if not Skins.is_item_id(def_id):
		def_id += "_t1"
	return _weapon_from(Skins.with_enh(Skins.of(def_id), enh), enh, def_id)

static func _weapon_from(s: Dictionary, enh: int, key: String) -> Node3D:
	var k := "%s|%d|%s" % [key, enh, light_mode]
	if not _baked.has(k):
		var raw := build_weapon(s)
		_baked[k] = bake(raw, light_mode)
		raw.free()
	return baked_instance(_baked[k], enh)

## Material das peças assadas: kind 0 com contorno, 1 sem contorno, 2 brilha (cristais). O refino dá a borda na
## cor do refino (+1..+3, mais forte a cada nível) e o brilho do gume (+4..+6).
static func vc_mat(kind: int, enh := 0, spin := false) -> ShaderMaterial:
	var key := "%d|%d|%s" % [kind, enh, spin]
	if _vc_mats.has(key):
		return _vc_mats[key]
	var m := ShaderMaterial.new()
	m.shader = TOON_VC_SPIN if spin else TOON_VC
	m.set_shader_parameter("lit_level", 1.08)
	if kind == 2:
		m.set_shader_parameter("emit_gain", 1.1)
	if enh > 0:
		m.set_shader_parameter("rim_color", Skins.REFINE)
		m.set_shader_parameter("rim_strength", 0.5 + 0.13 * mini(enh, 3))
	if enh >= 4 and kind != 2:
		m.set_shader_parameter("glow_color", Skins.REFINE_GLOW)
		m.set_shader_parameter("glow", 0.3 + 0.25 * (enh - 4))
		m.set_shader_parameter("pulse", 0.0 if light_mode else 1.0)
	if kind == 0:
		var o := ShaderMaterial.new()
		o.shader = OUTLINE
		o.set_shader_parameter("thickness", VC_OUTLINE)
		o.set_shader_parameter("recuo", 0.02)
		m.next_pass = o
	_vc_mats[key] = m
	return m

## Liga/desliga o pulso do gume (modo leve) nos materiais já feitos.
static func set_light_mode(on: bool) -> void:
	light_mode = on
	for m in _vc_mats.values():
		# "glow" só existe nos materiais do gume aceso (+4..+6); nos outros vem nulo
		var g = (m as ShaderMaterial).get_shader_parameter("glow")
		if g != null and float(g) > 0.0:
			(m as ShaderMaterial).set_shader_parameter("pulse", 0.0 if on else 1.0)

## Une as partes (MeshInstance3D com material toon) numa ArrayMesh com cor de vértice (COLOR.a = 1 no
## gume). Partes com o metadado "keep" (a corda do arco, que o personagem esconde ao puxar) ficam à parte; com
## "micro" (rebites, gemas pequenas) somem no modo leve.
static func bake(root: Node3D, light := false, single := false) -> Dictionary:
	var acc := []
	for k in 3:
		acc.append({"v": PackedVector3Array(), "n": PackedVector3Array(), "c": PackedColorArray(), "i": PackedInt32Array()})
	var keep := []
	var paint := []
	for node in root.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		if mi.mesh == null or not mi.visible:
			continue
		var xf := Transform3D.IDENTITY
		var n: Node = mi
		while n != null and n != root:
			if n is Node3D:
				xf = (n as Node3D).transform * xf
			n = n.get_parent()
		if mi.has_meta("painted"):
			paint.append([mi.mesh, xf] + (mi.get_meta("painted") as Array))
			continue
		if mi.has_meta("keep"):
			keep.append([mi.mesh, mi.material_override, xf])
			continue
		if light and mi.has_meta("micro"):
			continue
		var m := mi.material_override as ShaderMaterial
		var col := Color(0.8, 0.8, 0.8)
		var em := Color(0, 0, 0)
		var outlined := true
		if m != null:
			col = m.get_shader_parameter("albedo")
			em = m.get_shader_parameter("emission")
			outlined = m.next_pass != null
		var glows := em.r + em.g + em.b > 0.01
		var kind := 2 if glows else (0 if outlined else 1)
		var a := 1.0 if mi.has_meta("edge") else 0.0
		if single:
			# armaduras (D192, etapa 2): tudo numa superfície com contorno; o que brilha vai marcado em COLOR.a = 0,5
			kind = 0
			if glows:
				a = 0.5
		# a cor vai como está (sRGB): o renderizador de compatibilidade a usa assim, igual ao albedo das partes soltas
		_append(acc[kind], mi.mesh, xf, Color(col.r, col.g, col.b, a))
	var am := ArrayMesh.new()
	var kinds := []
	for k in 3:
		var a: Dictionary = acc[k]
		if (a["v"] as PackedVector3Array).is_empty():
			continue
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = a["v"]
		arr[Mesh.ARRAY_NORMAL] = a["n"]
		arr[Mesh.ARRAY_COLOR] = a["c"]
		arr[Mesh.ARRAY_INDEX] = a["i"]
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		kinds.append(k)
	return {"mesh": am, "kinds": kinds, "keep": keep, "paint": paint}

static func _append(a: Dictionary, mesh: Mesh, xf: Transform3D, c: Color) -> void:
	var nb := xf.basis.inverse().transposed()
	var flip := xf.basis.determinant() < 0.0
	# PrimitiveMesh: as listas vêm do gerador (no servidor de renderização falso do headless, get_surface_count falha)
	var lists := []
	if mesh is PrimitiveMesh:
		lists.append((mesh as PrimitiveMesh).get_mesh_arrays())
	elif _arrays.has(mesh):
		lists.append(_arrays[mesh])
	else:
		for si in (mesh as ArrayMesh).get_surface_count():
			lists.append(mesh.surface_get_arrays(si))
	for arr in lists:
		var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var ns = arr[Mesh.ARRAY_NORMAL]
		var base: int = (a["v"] as PackedVector3Array).size()
		var v: PackedVector3Array = a["v"]
		var nn: PackedVector3Array = a["n"]
		var cc: PackedColorArray = a["c"]
		for i in vs.size():
			v.append(xf * vs[i])
			nn.append((nb * (ns[i] as Vector3)).normalized() if ns != null and i < (ns as PackedVector3Array).size() else Vector3.UP)
			cc.append(c)
		var ii: PackedInt32Array = a["i"]
		var idx = arr[Mesh.ARRAY_INDEX]
		var cnt: int = (idx as PackedInt32Array).size() if idx != null else vs.size()
		for t in range(0, cnt - 2, 3):
			var i0: int = idx[t] if idx != null else t
			var i1: int = idx[t + 1] if idx != null else t + 1
			var i2: int = idx[t + 2] if idx != null else t + 2
			if flip:
				ii.append_array([base + i0, base + i2, base + i1])
			else:
				ii.append_array([base + i0, base + i1, base + i2])
		a["v"] = v
		a["n"] = nn
		a["c"] = cc
		a["i"] = ii

## Um nó com a malha assada (e as partes à parte), com os materiais do refino.
static func baked_instance(b: Dictionary, enh := 0, spin := false) -> Node3D:
	var w := Node3D.new()
	var mi := MeshInstance3D.new()
	mi.name = "Baked"
	mi.mesh = b["mesh"]
	var kinds: Array = b["kinds"]
	for i in kinds.size():
		mi.set_surface_override_material(i, vc_mat(int(kinds[i]), enh, spin))
	var paint: Array = b.get("paint", [])
	if kinds.is_empty() and not paint.is_empty():
		mi.free()
	else:
		w.add_child(mi)
	for i in paint.size():
		var p := MeshInstance3D.new()
		p.name = "Pintada%d" % i
		p.mesh = paint[i][0]
		p.transform = paint[i][1]
		p.material_override = painted_mat(paint[i][2], paint[i][3], enh)
		w.add_child(p)
	for k in b["keep"]:
		var m2 := MeshInstance3D.new()
		m2.mesh = k[0]
		m2.material_override = k[1]
		m2.transform = k[2]
		w.add_child(m2)
	return w

## Marca a parte como gume (brilha com o refino +4..+6).
static func _edge(mi: MeshInstance3D) -> MeshInstance3D:
	mi.set_meta("edge", true)
	return mi

## Marca a parte como microdetalhe (some no modo leve).
static func _micro(mi: MeshInstance3D) -> MeshInstance3D:
	mi.set_meta("micro", true)
	return mi

static func _c(s: Dictionary, k: String) -> Color:
	return s[k] if s.has(k) else Color(0.7, 0.7, 0.7)

static func _sil(s: Dictionary, k: String) -> float:
	return float((s.get("sil", {}) as Dictionary).get(k, 0.0))

static func _has(s: Dictionary, orn: String) -> bool:
	return (s.get("orn", []) as Array).has(orn)

static func _scaled(pts: PackedVector2Array, sx: float, sy: float, off := Vector2.ZERO) -> PackedVector2Array:
	var o := PackedVector2Array()
	for p in pts:
		o.append(Vector2(p.x * sx, p.y * sy) + off)
	return o

## Escala o perfil e, se espelhar (um eixo negativo), inverte a ordem para a frente continuar em +Z.
static func _flip(pts: PackedVector2Array, sx: float, sy: float) -> PackedVector2Array:
	var o := _scaled(pts, sx, sy)
	if sx * sy < 0.0:
		o.reverse()
	return o

## Pedra: com brilho (gem_glow > 0 ou force) entra na superfície que brilha; sem, é vidro opaco.
static func _gem(w: Node3D, s: Dictionary, pos: Vector3, r: float, h: float, rot := Vector3.ZERO, color_key := "gem", force := 0.0) -> MeshInstance3D:
	var g := _c(s, color_key)
	var glow := maxf(float(s.get("gem_glow", 0.0)), force)
	var em := g * (0.4 + 0.6 * glow) if glow > 0.0 else Color(0, 0, 0)
	return part(w, crystal(r, h), mat(g, false, em), pos, Vector3.ONE, rot)

## Monta a arma (partes soltas, sem assar) a partir da skin. Origem no punho, +Y para a ponta, +Z para o gume.
## Malhas de armas, escudos, aljava e livro (CC0, tools/personagens/montar_armas.gd): nome -> ArrayMesh com uma
## superfície por região de cor.
const ARMORY_PATH := "res://assets/characters/weapons/armas.res"
static var _armory := {}

static func armory(nm: String) -> ArrayMesh:
	if _armory.is_empty():
		var lib: MeshLibrary = load(ARMORY_PATH)
		for id in lib.get_item_list():
			_armory[lib.get_item_name(id)] = lib.get_item_mesh(id)
	return _armory.get(nm)

## Modelo de cada família por faixa (armas pintadas à mão; a silhueta muda com a faixa e a tinta é a da skin). Malhas em
## weapons/pintadas/armas.glb e texturas ao lado, feitas por tools/personagens/montar_armas_pintadas.py.
const WEAPON_MODEL := {
	"sword_1h": {1: "espada_a", 5: "espada_b", 9: "espada_a", 13: "espada_b", 17: "espada_c", 20: "espada_d", 21: "espada_c", 25: "espada_d"},
	"sword_2h": {1: "montante_a", 5: "montante_a", 9: "montante_b", 13: "montante_b", 17: "montante_b", 20: "montante_c", 21: "montante_c", 25: "montante_c"},
	"axe_1h": {1: "machado_a", 5: "machado_a", 9: "machado_b", 13: "machado_b", 17: "machado_c", 20: "machado_c", 21: "machado_c", 25: "machado_c"},
	"axe_2h": {1: "machadao_s", 5: "machadao_s", 9: "machadao_s", 13: "machadao_a", 17: "machadao_b", 20: "machadao_c", 21: "machadao_c", 25: "machadao_c"},
	"hammer_1h": {1: "martelo_a", 5: "martelo_a", 9: "martelo_c", 13: "martelo_b", 17: "martelo_c", 20: "martelo_b", 21: "martelo_c", 25: "martelo_b"},
	"spear_2h": {1: "lanca_a", 5: "lanca_a", 9: "lanca_b", 13: "lanca_a", 17: "lanca_c", 20: "lanca_c", 21: "lanca_c", 25: "lanca_c"},
	"javelin": {1: "lanca_b", 5: "lanca_b", 9: "lanca_d", 13: "lanca_b", 17: "lanca_d", 20: "lanca_a", 21: "lanca_a", 25: "lanca_a"},
	"bow": {1: "arco_b", 5: "arco_b", 9: "arco_c", 13: "arco_c", 17: "arco_a", 20: "arco_a", 21: "arco_c", 25: "arco_a"},
	"wand": {1: "varinha_a", 5: "varinha_a", 9: "varinha_b", 13: "varinha_a", 17: "varinha_b", 20: "varinha_b", 21: "varinha_b", 25: "varinha_b"},
	"scepter": {1: "cetro_a", 17: "cetro_b", 20: "cetro_a", 21: "cetro_b", 25: "cetro_b"},
	"staff_2h": {1: "cajado_a", 5: "cajado_a", 9: "cajado_c", 13: "cajado_c", 17: "cajado_c", 20: "cajado_b", 21: "cajado_d", 25: "cajado_d"},
	"claw": {1: "garra_a", 5: "adaga_a", 9: "garra_a", 13: "adaga_a", 17: "garra_a", 20: "adaga_a", 21: "adaga_b", 25: "adaga_b"},
	"shield": {1: "escudo_a", 5: "escudo_a", 9: "escudo_a", 13: "escudo_a", 17: "escudo_b", 20: "escudo_a", 21: "escudo_b", 25: "escudo_b"},
	"light_shield": {1: "broquel_a", 5: "broquel_a", 9: "broquel_b", 13: "broquel_b", 17: "broquel_c", 20: "broquel_b", 21: "broquel_c", 25: "broquel_c"},
	"quiver": {1: "aljava_b", 13: "aljava_b", 17: "aljava_b", 20: "aljava_b", 21: "aljava_b", 25: "aljava_b"}, "focus": {1: "livro_a"},
}
const PAINTED_DIR := "res://assets/characters/weapons/pintadas/"
const ArmasDados := preload("res://scripts/armas_dados.gd")
const TOON_TEX := preload("res://shaders/toon_tex_2s.gdshader")
# peças feitas do mesmo modelo dividem a textura
const PAINTED_TEX := {"cetro_a": "cajado_b", "cetro_b": "cajado_d", "varinha_a": "cajado_a", "varinha_b": "cajado_c", "machadao_s": "machado_b"}
# força da tinta da faixa no metal pintado (0 = a pintura como veio); as peças únicas ficam com a pintura
const PAINTED_DYE := {1: 0.0, 5: 0.5, 9: 0.3, 13: 0.35, 17: 0.4, 20: 0.0, 21: 0.42, 25: 0.5}
static var _painted := {}

static func painted(nm: String) -> Mesh:
	if _painted.is_empty():
		var root: Node = (load(PAINTED_DIR + "armas.glb") as PackedScene).instantiate()
		for mi in root.find_children("*", "MeshInstance3D", true, false):
			_painted[String(mi.name)] = (mi as MeshInstance3D).mesh
		root.free()
	return _painted.get(nm)

## Material de uma arma pintada: a textura, a tinta da faixa no metal e na guarnição, o contorno e o refino.
static func painted_mat(nm: String, s: Dictionary, enh := 0) -> ShaderMaterial:
	var tier := _tier(s)
	var key := "p|%s|%d|%s|%d" % [nm, tier, str(s.get("set", "")), enh]
	if _vc_mats.has(key):
		return _vc_mats[key]
	var tx: String = PAINTED_TEX.get(nm, nm)
	var lum: Array = ArmasDados.ARMAS[nm]
	var m := ShaderMaterial.new()
	m.shader = TOON_TEX
	m.set_shader_parameter("albedo_tex", load(PAINTED_DIR + tx + ".res"))
	m.set_shader_parameter("region_tex", load(PAINTED_DIR + tx + "_regioes.res"))
	m.set_shader_parameter("lit_level", 1.08)
	var k: float = PAINTED_DYE.get(tier, 0.0)
	m.set_shader_parameter("dye_on", k > 0.0)
	m.set_shader_parameter("region_ref", Vector3(maxf(float(lum[0]), 0.05), maxf(float(lum[1]), 0.05), 1.0))
	var a := _c(s, "metal").lerp(_c(s, "edge"), 0.3)
	a.a = k
	var b := _c(s, "trim")
	b.a = 0.0 if nm.begins_with("cajado") or nm.begins_with("cetro") else k * 0.8
	m.set_shader_parameter("region_a", a)
	m.set_shader_parameter("region_b", b)
	m.set_shader_parameter("region_c", Color(0, 0, 0, 0))
	if enh > 0:
		m.set_shader_parameter("rim_color", Skins.REFINE)
		m.set_shader_parameter("rim_strength", 0.5 + 0.13 * mini(enh, 3))
	if enh >= 4:
		m.set_shader_parameter("glow_color", Skins.REFINE_GLOW)
		m.set_shader_parameter("glow", 0.3 + 0.25 * (enh - 4))
		m.set_shader_parameter("pulse", 0.0 if light_mode else 1.0)
	var o := ShaderMaterial.new()
	o.shader = OUTLINE
	o.set_shader_parameter("thickness", VC_OUTLINE)
	o.set_shader_parameter("recuo", 0.02)
	m.next_pass = o
	_vc_mats[key] = m
	return m

## Põe uma arma pintada entre as partes soltas (bake a leva inteira, com a própria textura).
static func add_painted(parent: Node3D, nm: String, s: Dictionary, xf := Transform3D.IDENTITY) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = painted(nm)
	mi.transform = xf
	mi.set_meta("painted", [nm, s])
	parent.add_child(mi)

static func model_name(s: Dictionary) -> String:
	var m: Dictionary = WEAPON_MODEL.get(str(s.get("family", "")), {})
	return str(m.get(_tier(s), m.get(1, "")))

## Uma malha do arsenal com as cores da skin; swap troca regiões ("string" = pano, por exemplo).
static func authored(parent: Node3D, nm: String, s: Dictionary, xf := Transform3D.IDENTITY, swap := {}) -> void:
	var src := armory(nm)
	if src == null:
		return
	for i in src.get_surface_count():
		var reg := src.surface_get_name(i)
		reg = str(swap.get(reg, reg))
		var key := "arm|%s|%d" % [nm, i]
		if not _cache.has(key):
			var one := ArrayMesh.new()
			one.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, src.surface_get_arrays(i))
			_cache[key] = one
		var c := _c(s, reg)
		if reg == "metal" and nm != "bow_d":
			c = c.lightened(0.06)
		var glow := float(s.get("gem_glow", 0.0)) if reg == "gem" else 0.0
		var mi := part(parent, _cache[key], mat(c, glow <= 0.0, c * glow * 0.7) if glow > 0.0 else mat(c), Vector3.ZERO)
		mi.transform = xf
		if reg == "edge":
			_edge(mi)

## A arma de um item: o modelo da família e da faixa, um pouco mais larga nas faixas altas.
static func build_weapon(s: Dictionary) -> Node3D:
	var w := Node3D.new()
	var fam := str(s.get("family", ""))
	var nm := model_name(s)
	if nm == "":
		return w
	var wid := lerpf(1.0, _sil(s, "wid"), 0.25)
	match fam:
		"javelin":
			add_painted(w, nm, s, Transform3D(Basis.from_scale(Vector3(wid, 0.72, wid)), Vector3(0, -0.02, 0)))
		"bow":
			add_painted(w, nm, s)
			var t := bow_tips(s)
			var string := part(w, cyl(0.004, 0.004, (t[0] as Vector3).y - (t[1] as Vector3).y, 4), mat(Color("#efe6d2"), false), ((t[0] as Vector3) + (t[1] as Vector3)) * 0.5)
			string.set_meta("keep", true)
			string.name = "Corda"
		"spear_2h", "staff_2h", "scepter":
			add_painted(w, nm, s)
		_:
			add_painted(w, nm, s, Transform3D(Basis.from_scale(Vector3(wid, 1.0, lerpf(1.0, wid, 0.5))), Vector3.ZERO))
	return w

## Pontas do arco (onde a corda prende), no espaço da arma.
static func bow_tips(s: Dictionary) -> Array:
	var d: Array = ArmasDados.ARMAS[model_name(s)]
	var h := (float(d[2]) - float(d[3])) * 0.5   # a corda é dobrada na mão: pontas iguais dos dois lados
	return [Vector3(0, h, float(d[4])), Vector3(0, -h, float(d[4]))]

# ---------------- únicas do Custódio e peças com detalhe próprio ----------------
# ---------------- peças de equipamento (presas aos ossos pelo personagem) ----------------
## Peitoral (frente em +Z).
static func chestplate(color: Color, trim: Color) -> Node3D:
	var n := Node3D.new()
	var metal := STEEL.lerp(color, 0.2)
	part(n, sphere(0.14, 20, 10), mat(metal), Vector3(0, 0, 0.0), Vector3(1.0, 0.92, 0.42))
	part(n, sphere(0.1, 16, 8), mat(metal.lightened(0.08)), Vector3(0, 0.02, 0.012), Vector3(1.0, 0.8, 0.42))
	part(n, box(Vector3(0.016, 0.16, 0.01)), mat(trim), Vector3(0, 0.0, 0.058))
	part(n, torus(0.128, 0.142, 28), mat(trim), Vector3(0, 0.0, 0.0), Vector3(1.0, 0.92, 0.42), Vector3(90, 0, 0))
	part(n, crystal(0.02, 0.05), mat(Color("#5ab0ff"), false, Color(0.2, 0.45, 0.9)), Vector3(0, 0.05, 0.062), Vector3.ONE, Vector3(90, 0, 0))
	return n

## Saia/tabardo em volta do quadril.
static func skirt(color: Color, trim: Color, top_r: float, bottom_r: float, length: float) -> Node3D:
	var n := Node3D.new()
	part(n, cyl(top_r, bottom_r, length, 20), mat(color), Vector3(0, -length / 2.0, 0))
	part(n, cyl(bottom_r + 0.004, bottom_r + 0.004, 0.025, 20), mat(trim), Vector3(0, -length + 0.012, 0))
	part(n, cyl(top_r + 0.01, top_r + 0.01, 0.035, 20), mat(trim.darkened(0.2)), Vector3(0, 0.0, 0))
	return n

## Cinto com fivela e bolsinha.
static func belt(color: Color, trim: Color, r: float) -> Node3D:
	var n := Node3D.new()
	part(n, cyl(r, r, 0.035, 20), mat(color), Vector3.ZERO)
	part(n, box(Vector3(0.05, 0.04, 0.015)), mat(trim), Vector3(0, 0, r))
	part(n, box(Vector3(0.07, 0.08, 0.05)), mat(color.darkened(0.2)), Vector3(r * 0.85, -0.03, r * 0.3), Vector3.ONE, Vector3(0, -30, 0))
	return n

## Capa (presa às costas, cai para baixo).
static func cape(color: Color, trim: Color) -> Node3D:
	var n := Node3D.new()
	var shape := PackedVector2Array([Vector2(-0.15, 0.0), Vector2(0.15, 0.0), Vector2(0.24, -0.72), Vector2(0.08, -0.78), Vector2(0.0, -0.74), Vector2(-0.08, -0.78), Vector2(-0.24, -0.72)])
	part(n, extrude(shape, 0.012), mat(color, true, Color(0, 0, 0), 0.004), Vector3(0, 0, 0), Vector3.ONE, Vector3(-9, 0, 0))
	part(n, cyl(0.022, 0.022, 0.32, 10), mat(trim), Vector3(0, 0.0, 0.0), Vector3.ONE, Vector3(0, 0, 90))
	for k in [-1.0, 1.0]:
		part(n, sphere(0.025), mat(GOLD), Vector3(k * 0.16, 0.0, 0.01))
	return n

## Cachecol/lenço no pescoço com ponta caindo.
static func scarf(color: Color) -> Node3D:
	var n := Node3D.new()
	part(n, torus(0.06, 0.085, 20), mat(color), Vector3.ZERO, Vector3(1.0, 1.4, 1.0))
	var tail := PackedVector2Array([Vector2(-0.03, 0.0), Vector2(0.03, 0.0), Vector2(0.04, -0.22), Vector2(0.0, -0.25), Vector2(-0.035, -0.21)])
	part(n, extrude(tail, 0.015), mat(color.darkened(0.1)), Vector3(0.05, -0.02, -0.06), Vector3.ONE, Vector3(15, 30, 10))
	return n

## Curva de escala das faíscas, brasas e explosões (D190): cheia até 40% da vida e depois encolhe até sumir, em vez
## de cada partícula desaparecer de uma vez no fim da vida. Uma só para o jogo inteiro (as partículas só a leem).
static var _shrink: Curve = null

static func shrink_curve() -> Curve:
	if _shrink == null:
		_shrink = Curve.new()
		_shrink.add_point(Vector2(0.0, 1.0))
		_shrink.add_point(Vector2(0.4, 1.0))
		_shrink.add_point(Vector2(1.0, 0.0))
	return _shrink

# ---------------- armaduras e mão secundária por skin (D192, etapa 2) ----------------
# Cada peça é montada com as partes de sempre a partir da skin do item (skins.gd: faixa → família → conjunto do
# Custódio) e ASSADA como as armas: uma malha com cor de vértice por peça (Gear.piece), em cache pela chave da peça.
# As peças da classe sem item (o visual de sempre) também passam por aqui, com a chave pelas cores.
# Enfeites por faixa: 1 amarras de corda; 5 colarinho/aro de bronze com pátina; 9 rebites; 13 filete gravado, 2ª gema
# e crista baixa; 17 placas rubras, espigões e pluma; 21 perfil pesado e anguloso; 25 asas, brasão e gema clara.

## A peça assada (cache por chave, refino e modo leve). build: Callable que devolve as partes soltas (Node3D).
static func piece(key: String, build: Callable, enh := 0, spin := false) -> Node3D:
	var k := "pc|%s|%d|%s" % [key, enh, light_mode]
	if not _baked.has(k):
		var raw: Node3D = build.call()
		# o foco gira pelo shader: sem contorno (a casca não giraria junto), então fica nas superfícies de sempre
		_baked[k] = bake(raw, light_mode, not spin)
		raw.free()
	return baked_instance(_baked[k], enh, spin)

## Meia esfera (cúpula de y = 0 até y = r).
static func hemi(r: float, seg := 16) -> SphereMesh:
	var key := "hemi|%s|%d" % [r, seg]
	if _cache.has(key):
		return _cache[key]
	var s := SphereMesh.new()
	_cache[key] = s
	s.radius = r
	s.height = r
	s.is_hemisphere = true
	s.radial_segments = seg
	s.rings = 5
	return s

static func _tier(s: Dictionary) -> int:
	return int(s.get("tier", 1))

static func _setid(s: Dictionary) -> String:
	return str(s.get("set", ""))

## Brilho (emissão) de uma cor: as partes com emissão vão para a superfície que brilha.
static func _glow(c: Color, k := 0.8) -> Color:
	return c * k

## Filete âmbar/turquesa que brilha (conjuntos do Custódio e brasas da faixa 21): uma caixa fina sem contorno.
static func _ember_bar(n: Node3D, s: Dictionary, pos: Vector3, size: Vector3, rot := Vector3.ZERO) -> void:
	var e := _c(s, "ember")
	part(n, box(size), mat(e, false, _glow(e, 0.9)), pos, Vector3.ONE, rot)

## Rebites (faixa 9+) numa lista de pontos.
static func _studs(n: Node3D, s: Dictionary, pts: Array, r := 0.008) -> void:
	if not _has(s, "rivets"):
		return
	var c := _c(s, "trim") if _tier(s) >= 13 else _c(s, "metal_dark").lightened(0.3)
	for p in pts:
		_micro(part(n, sphere(r, 6, 3), mat(c, false), p))

## Pena (conjunto do Vento Antigo): folha extrudada no plano YZ, apontando para +Y.
static func _feather(n: Node3D, s: Dictionary, pos: Vector3, size: float, rot := Vector3.ZERO) -> void:
	var f := PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.18, 0.25), Vector2(0.2, 0.6), Vector2(0.08, 1.0), Vector2(-0.06, 0.7), Vector2(-0.12, 0.3)])
	part(n, extrude(_scaled(f, size, size), 0.006), mat(_c(s, "cloth"), true, Color(0, 0, 0), 0.003), pos, Vector3.ONE, rot)
	part(n, box(Vector3(0.004, size * 0.85, 0.008)), mat(_c(s, "trim2"), false), pos + Vector3(0, size * 0.42, 0.004), Vector3.ONE, rot)

## Pluma (faixa 17 e 25): crina na cor do pano, de frente para trás no alto de um elmo.
static func _plume(n: Node3D, s: Dictionary, pos: Vector3, size: float) -> void:
	part(n, box(Vector3(0.02, 0.03, size * 1.1)), mat(_c(s, "trim")), pos + Vector3(0, 0.0, -size * 0.1))
	part(n, sphere(0.05, 12, 6), mat(_c(s, "cloth")), pos + Vector3(0, size * 0.28, -size * 0.25), Vector3(0.38, size * 9.0, size * 26.0), Vector3(-12, 0, 0))

## Disco solar com raios (conjuntos do Meridiano), de frente (+Z).
static func _sun_front(n: Node3D, s: Dictionary, pos: Vector3, r: float) -> void:
	part(n, cyl(r, r, 0.008, 11), mat(_c(s, "trim")), pos, Vector3.ONE, Vector3(90, 0, 0))
	part(n, cyl(r * 0.5, r * 0.5, 0.012, 12), mat(_c(s, "ember"), false, _glow(_c(s, "ember"), 1.0)), pos + Vector3(0, 0, 0.003), Vector3.ONE, Vector3(90, 0, 0))
	for i in 8:
		var a := TAU * i / 8.0
		part(n, box(Vector3(r * 0.22, r * 0.55, 0.006)), mat(_c(s, "trim2")), pos + Vector3(cos(a), sin(a), 0) * r * 1.2, Vector3.ONE, Vector3(0, 0, rad_to_deg(a) - 90.0))

## Escudinho (brasão, faixa 25), de frente (+Z).
static func _crest_front(n: Node3D, s: Dictionary, pos: Vector3, size: float) -> void:
	var sh := PackedVector2Array([Vector2(-0.5, 0.5), Vector2(0.5, 0.5), Vector2(0.45, -0.1), Vector2(0.0, -0.6), Vector2(-0.45, -0.1)])
	part(n, extrude(_scaled(sh, size, size), 0.008), mat(_c(s, "trim")), pos, Vector3.ONE, Vector3(0, 180, 0))
	_micro(part(n, crystal(size * 0.18, size * 0.32), mat(_c(s, "gem"), false, _glow(_c(s, "gem"), 0.7)), pos + Vector3(0, size * 0.05, 0.008), Vector3.ONE, Vector3(90, 0, 0)))

# ----- cabeça -----
## Elmo (pesado): casco, aro, nasal e jugulares; crista, pluma e asas nas faixas altas. Origem no meio da cabeça,
## na altura da testa; +Z para a frente.
static func helm(s: Dictionary) -> Node3D:
	var n := Node3D.new()
	var t := _tier(s)
	var st := _setid(s)
	var metal := _c(s, "metal")
	var dark := _c(s, "metal_dark")
	var trim := _c(s, "trim")
	var r := 0.138
	if _has(s, "heavy"):
		# Aço Fundo: casco facetado com tampa em ponta
		part(n, cyl(r * 0.96, r * 1.0, 0.07, 8), mat(metal), Vector3(0, 0.035, -0.004), Vector3(1.0, 1.0, 1.08))
		part(n, cyl(r * 0.28, r * 0.96, 0.085, 8), mat(metal), Vector3(0, 0.112, -0.004), Vector3(1.0, 1.0, 1.08))
		_ember_bar(n, s, Vector3(0, 0.03, r * 1.06), Vector3(0.11, 0.008, 0.006))
	else:
		part(n, hemi(r), mat(metal), Vector3(0, 0.0, -0.004), Vector3(1.0, 1.15, 1.1))
	# aro (bronze da 5 em diante; gravado na 13)
	var rim := dark if t == 1 else (trim if _has(s, "collar") else dark)
	part(n, torus(r * 0.97, r * 1.07, 17, 5), mat(rim), Vector3(0, 0.004, -0.004), Vector3(1.0, 1.6, 1.1))
	if t == 5:
		_micro(part(n, torus(r * 1.0, r * 1.08, 17, 5), mat(_c(s, "trim2"), false), Vector3(0, -0.008, -0.004), Vector3(1.0, 0.6, 1.1)))
	if _has(s, "cord"):
		part(n, torus(r * 0.99, r * 1.09, 14, 5), mat(_c(s, "wrap")), Vector3(0, 0.03, -0.004), Vector3(1.0, 1.2, 1.1))
	# nasal e jugulares
	part(n, box(Vector3(0.02, 0.06, 0.014)), mat(metal), Vector3(0, -0.022, r * 1.1), Vector3.ONE, Vector3(-6, 0, 0))
	for k in [-1.0, 1.0]:
		var cheek := PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.07, 0.0), Vector2(0.06, -0.07), Vector2(0.02, -0.1), Vector2(-0.01, -0.06)])
		part(n, extrude(cheek, 0.012), mat(metal), Vector3(k * r * 1.02, 0.0, 0.03), Vector3.ONE, Vector3(0, 90 * k, 0))
	_studs(n, s, [Vector3(r * 0.75, 0.004, r * 0.85), Vector3(-r * 0.75, 0.004, r * 0.85), Vector3(r * 1.06, 0.004, 0.0), Vector3(-r * 1.06, 0.004, 0.0)])
	# crista baixa gravada (13+), gema na testa
	if _has(s, "engraved") and st == "":
		part(n, box(Vector3(0.014, 0.02, r * 1.9)), mat(trim), Vector3(0, r * 1.06, -0.01), Vector3.ONE, Vector3.ZERO)
	if _has(s, "gem2"):
		_micro(_gem(n, s, Vector3(0, 0.036, r * 1.1), 0.012, 0.024, Vector3(90, 0, 0)))
	# pluma (17 e 25), espigões (17), asas e brasão (25)
	if t == 17 or t == 25:
		_plume(n, s, Vector3(0, r * 1.12, -0.03), 0.16 if t == 25 else 0.13)
	if _has(s, "serrated"):
		for k in [-1.0, 1.0]:
			part(n, cyl(0.0, 0.016, 0.05, 6), mat(trim), Vector3(k * r * 0.72, r * 0.72, 0.0), Vector3.ONE, Vector3(0, 0, -40 * k))
	if _has(s, "winged"):
		# asas de ouro nas laterais, abertas para trás e para cima
		var wing := PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.35, 0.05), Vector2(0.8, 0.3), Vector2(1.0, 0.75), Vector2(0.7, 0.55), Vector2(0.55, 0.62), Vector2(0.38, 0.4), Vector2(0.2, 0.36), Vector2(0.0, 0.2)])
		for k in [-1.0, 1.0]:
			part(n, extrude(_flip(wing, -0.12, 0.12), 0.008), mat(trim, true, Color(0, 0, 0), 0.003), Vector3(k * r * 1.02, r * 0.3, 0.02), Vector3.ONE, Vector3(0, -90, 0))
	if _has(s, "crest"):
		_crest_front(n, s, Vector3(0, 0.05, r * 1.12), 0.045)
	# Meridiano: crista alta dourada com filete âmbar e disco solar na testa
	if st == "meridian":
		var fin := PackedVector2Array([Vector2(-0.12, 0.0), Vector2(0.1, 0.0), Vector2(0.12, 0.05), Vector2(0.02, 0.12), Vector2(-0.1, 0.1), Vector2(-0.16, 0.04)])
		part(n, extrude(fin, 0.014), mat(trim), Vector3(0, r * 1.0, -0.01), Vector3.ONE, Vector3(0, 90, 0))
		_ember_bar(n, s, Vector3(0, r * 1.04 + 0.05, -0.01), Vector3(0.008, 0.008, 0.2))
		_sun_front(n, s, Vector3(0, 0.05, r * 1.14), 0.026)
	return n

## Capuz caído nas costas (leve): gola em volta do pescoço e o capuz dobrado atrás. Origem no pescoço.
static func hood(s: Dictionary) -> Node3D:
	var n := Node3D.new()
	var t := _tier(s)
	var lea := _c(s, "leather")
	var trim := _c(s, "trim")
	part(n, torus(0.07, 0.112, 14, 5), mat(lea), Vector3(0, -0.01, -0.005), Vector3(1.15, 1.5, 1.05))
	part(n, sphere(0.1, 14, 7), mat(lea), Vector3(0, -0.06, -0.1), Vector3(1.15, 0.85, 0.5), Vector3(-15, 0, 0))
	part(n, sphere(0.075, 12, 6), mat(lea.darkened(0.35)), Vector3(0, -0.03, -0.075), Vector3(1.0, 0.7, 0.3), Vector3(-15, 0, 0))
	if t >= 5:
		part(n, torus(0.108, 0.12, 14, 5), mat(trim if t >= 13 else _c(s, "wrap")), Vector3(0, 0.012, -0.005), Vector3(1.15, 1.2, 1.05))
	_studs(n, s, [Vector3(0.09, -0.01, 0.06), Vector3(-0.09, -0.01, 0.06)])
	if t == 13:
		# escama de eco: escamas na gola
		for i in 5:
			var a := deg_to_rad(-60 + i * 30)
			_micro(part(n, sphere(0.016, 8, 4), mat(trim.lerp(lea, 0.3)), Vector3(sin(a) * 0.12, -0.03, cos(a) * 0.1), Vector3(1.0, 0.5, 1.0)))
	if t >= 17 and _setid(s) == "":
		part(n, box(Vector3(0.05, 0.05, 0.012)), mat(_c(s, "trim2") if t == 17 else trim), Vector3(0, -0.035, 0.115))
	if _has(s, "crest"):
		_crest_front(n, s, Vector3(0, -0.035, 0.125), 0.04)
	if _setid(s) == "wind":
		for i in 3:
			_feather(n, s, Vector3(0.1, -0.05, -0.08 - i * 0.02), 0.11 - i * 0.015, Vector3(-30 + i * 12, 0, -40 + i * 15))
		_micro(_gem(n, s, Vector3(0, -0.035, 0.12), 0.016, 0.03, Vector3(90, 0, 0)))
	return n

## Diadema (mágico): aro com a gema da faixa; segunda gema (13), cristal rubro (17), basalto com brasas (21), pontas de
## coroa (25); Tecido do Meridiano: ouro com disco solar e runas que brilham. Origem no meio da cabeça.
static func circlet(s: Dictionary) -> Node3D:
	var n := Node3D.new()
	var t := _tier(s)
	var trim := _c(s, "trim")
	var band := trim if t != 21 else _c(s, "metal")
	part(n, torus(0.1, 0.109, 20, 5), mat(band, true, Color(0, 0, 0), 0.004), Vector3.ZERO, Vector3(1.0, 1.0, 1.08), Vector3(-14, 0, 0))
	if _has(s, "copper"):
		part(n, torus(0.106, 0.112, 20, 5), mat(_c(s, "gem").lerp(trim, 0.5), false), Vector3(0, -0.004, 0), Vector3(1.0, 1.0, 1.08), Vector3(-14, 0, 0))
	if t >= 5:
		var plate := PackedVector2Array([Vector2(-0.03, 0.0), Vector2(0.03, 0.0), Vector2(0.018, 0.035), Vector2(0.0, 0.05), Vector2(-0.018, 0.035)])
		part(n, extrude(plate, 0.008), mat(trim), Vector3(0, 0.004, 0.106), Vector3.ONE, Vector3(-14, 0, 0))
	_gem(n, s, Vector3(0, 0.026, 0.116), 0.016 if t < 17 else 0.02, 0.04 if t < 17 else 0.05, Vector3(76, 0, 0))
	if _has(s, "gem2"):
		for k in [-1.0, 1.0]:
			_micro(_gem(n, s, Vector3(k * 0.088, 0.012, 0.07), 0.009, 0.02, Vector3(76, 40 * k, 0)))
	if _has(s, "basalt"):
		for i in 6:
			var a := deg_to_rad(-75 + i * 30)
			_micro(part(n, sphere(0.007, 6, 3), mat(_c(s, "ember"), false, _glow(_c(s, "ember"))), Vector3(sin(a) * 0.106, 0.004 - cos(a) * 0.026, cos(a) * 0.112)))
	if t == 25:
		for i in 5:
			var a := deg_to_rad(-50 + i * 25)
			part(n, cyl(0.0, 0.012, 0.045 if i == 2 else 0.03, 6), mat(trim), Vector3(sin(a) * 0.104, 0.03 + (0.008 if i == 2 else 0.0) - cos(a) * 0.024, cos(a) * 0.112), Vector3.ONE, Vector3(-14, 0, 0))
	if _setid(s) == "weave":
		_sun_front(n, s, Vector3(0, 0.045, 0.118), 0.022)
		for i in 8:
			var a := deg_to_rad(-140 + i * 40)
			part(n, box(Vector3(0.012, 0.005, 0.004)), mat(_c(s, "ember"), false, _glow(_c(s, "ember"))), Vector3(sin(a) * 0.112, -cos(a) * 0.027, cos(a) * 0.12), Vector3.ONE, Vector3(-14, rad_to_deg(a), 0))
	return n

# ----- corpo -----
## Peitoral (pesado), preso ao peito; frente em +Z.
static func chest_skin(s: Dictionary) -> Node3D:
	var n := Node3D.new()
	var t := _tier(s)
	var st := _setid(s)
	var metal := _c(s, "metal")
	var trim := _c(s, "trim")
	var dark := _c(s, "metal_dark")
	if _has(s, "heavy"):
		part(n, box(Vector3(0.25, 0.22, 0.07)), mat(metal), Vector3(0, -0.005, 0.0), Vector3.ONE, Vector3(-4, 0, 0))
		part(n, box(Vector3(0.2, 0.1, 0.075)), mat(metal.lightened(0.06)), Vector3(0, 0.05, 0.012), Vector3.ONE, Vector3(-4, 0, 0))
		for k in [-1.0, 1.0]:
			_ember_bar(n, s, Vector3(k * 0.06, -0.03, 0.04), Vector3(0.006, 0.12, 0.006))
	else:
		part(n, sphere(0.14, 16, 8), mat(metal), Vector3.ZERO, Vector3(1.0, 0.92, 0.42))
		part(n, sphere(0.1, 16, 8), mat(metal.lightened(0.08)), Vector3(0, 0.02, 0.012), Vector3(1.0, 0.8, 0.42))
	# gola (colarinho de bronze na 5+)
	if _has(s, "collar"):
		part(n, torus(0.075, 0.095, 14, 5), mat(trim if t >= 5 else dark), Vector3(0, 0.12, -0.02), Vector3(1.25, 1.2, 0.8))
	# filete central e borda
	part(n, box(Vector3(0.016, 0.16, 0.01)), mat(trim if t >= 13 else dark), Vector3(0, 0.0, 0.062))
	if t >= 13 and not _has(s, "heavy"):
		part(n, torus(0.128, 0.142, 20, 5), mat(trim), Vector3.ZERO, Vector3(1.0, 0.92, 0.42), Vector3(90, 0, 0))
	if _has(s, "cord"):
		for k in [-1.0, 1.0]:
			part(n, box(Vector3(0.02, 0.26, 0.012)), mat(_c(s, "leather").darkened(0.3)), Vector3(k * 0.1, 0.03, 0.02), Vector3.ONE, Vector3(-8, 0, 10 * k))
	_studs(n, s, [Vector3(0.1, 0.06, 0.045), Vector3(-0.1, 0.06, 0.045), Vector3(0.11, -0.03, 0.04), Vector3(-0.11, -0.03, 0.04), Vector3(0.0, -0.09, 0.05)])
	if _has(s, "gem2") and st == "":
		_micro(_gem(n, s, Vector3(0, 0.05, 0.064), 0.018, 0.04, Vector3(90, 0, 0)))
	if _has(s, "serrated"):
		for i in 3:
			part(n, cyl(0.0, 0.012, 0.035, 6), mat(trim), Vector3(0, 0.07 - i * 0.05, 0.07), Vector3.ONE, Vector3(90, 0, 0))
	if _has(s, "crest"):
		_crest_front(n, s, Vector3(0, 0.025, 0.07), 0.07)
	if st == "meridian":
		_sun_front(n, s, Vector3(0, 0.03, 0.068), 0.038)
		_ember_bar(n, s, Vector3(0, -0.075, 0.058), Vector3(0.18, 0.007, 0.006))
	return n

## Ombreira por skin (pesada): camadas de placas; espigão (17), facetada (21), asas (25). +X para fora do ombro.
static func pauldron_skin(s: Dictionary, side: float) -> Node3D:
	var n := Node3D.new()
	var t := _tier(s)
	var metal := _c(s, "metal")
	var trim := _c(s, "trim")
	var layers := 2 if t == 1 else 3
	for i in layers:
		var m: PrimitiveMesh = sphere(0.088 - i * 0.012, 16, 8) if not _has(s, "heavy") else cyl(0.07 - i * 0.01, 0.09 - i * 0.012, 0.05, 6)
		var scl := Vector3(1.1, 0.42, 1.15) if not _has(s, "heavy") else Vector3(1.0, 0.8, 1.0)
		part(n, m, mat(metal.darkened(i * 0.12)), Vector3(side * i * 0.014, 0.02 - i * 0.028, 0), scl, Vector3(0, 0, side * -(8 + i * 8)))
	part(n, torus(0.08, 0.091, 14, 5), mat(trim if t >= 5 else _c(s, "metal_dark")), Vector3(side * 0.005, 0.0, 0), Vector3(1.15, 1, 1.2), Vector3(0, 0, side * -10))
	_studs(n, s, [Vector3(side * 0.06, 0.035, 0.03), Vector3(side * 0.06, 0.035, -0.03)])
	if _has(s, "cord"):
		part(n, torus(0.05, 0.058, 10, 5), mat(_c(s, "wrap")), Vector3(side * 0.02, -0.03, 0), Vector3(1, 1, 1), Vector3(0, 0, 90))
	if _has(s, "serrated") or _has(s, "heavy"):
		part(n, cyl(0.0, 0.018, 0.07, 6), mat(trim if t == 17 else _c(s, "edge")), Vector3(side * 0.03, 0.06, 0), Vector3.ONE, Vector3(0, 0, side * -25))
	if _has(s, "winged"):
		var wing := PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.35, 0.05), Vector2(0.8, 0.3), Vector2(1.0, 0.75), Vector2(0.7, 0.55), Vector2(0.38, 0.4), Vector2(0.0, 0.2)])
		part(n, extrude(_flip(wing, side * 0.1, 0.1), 0.008), mat(trim, true, Color(0, 0, 0), 0.003), Vector3(side * 0.02, 0.02, -0.02), Vector3.ONE, Vector3(0, 0, 0))
	if _setid(s) == "meridian":
		_ember_bar(n, s, Vector3(side * 0.02, 0.036, 0.0), Vector3(0.008, 0.006, 0.15), Vector3(0, 0, side * -14))
		part(n, cyl(0.026, 0.026, 0.008, 12), mat(_c(s, "trim2")), Vector3(side * 0.06, 0.03, 0.0), Vector3.ONE, Vector3(0, 0, side * -60))
	if _setid(s) == "wind":
		for i in 3:
			_feather(n, s, Vector3(side * 0.07, 0.0, -0.03 + i * 0.03), 0.1, Vector3(0, 0, side * -(95 + i * 8)))
	return n

## Saia de lâminas (tassete, pesada): placas em volta do quadril. r: raio da cintura do modelo.
static func tassets(s: Dictionary, r: float) -> Node3D:
	var n := Node3D.new()
	var t := _tier(s)
	var metal := _c(s, "metal")
	var trim := _c(s, "trim")
	part(n, cyl(r + 0.012, r + 0.014, 0.035, 11), mat(_c(s, "leather").darkened(0.2)), Vector3.ZERO)
	var plates := 6
	var h := 0.13 if t < 21 else 0.15
	for i in plates:
		var a := TAU * (i + 0.5) / plates
		var pos := Vector3(sin(a) * (r + 0.03), -0.075, cos(a) * (r + 0.03))
		var plate := part(n, box(Vector3(0.085 if i % 3 != 1 else 0.075, h, 0.012)), mat(metal if i % 2 == 0 else metal.darkened(0.08)), pos)
		# de frente para fora e com a barra afastada do corpo (a placa abre para baixo)
		plate.basis = Basis(Vector3.UP, a) * Basis(Vector3.RIGHT, deg_to_rad(-12))
		if t >= 13:
			_micro(part(n, box(Vector3(0.085, 0.01, 0.014)), mat(trim, false), pos + Vector3(0, -h * 0.5 + 0.006, 0) + Vector3(sin(a), 0, cos(a)) * 0.012, Vector3.ONE, Vector3(0, rad_to_deg(a), 0)))
		if _has(s, "rivets"):
			_micro(part(n, sphere(0.007, 6, 3), mat(_c(s, "metal_dark").lightened(0.3), false), pos + Vector3(0, h * 0.3, 0) + Vector3(sin(a), 0, cos(a)) * 0.012))
	if _has(s, "crest"):
		_crest_front(n, s, Vector3(0, -0.06, r + 0.05), 0.05)
	if _setid(s) == "meridian":
		_ember_bar(n, s, Vector3(0, -0.02, r + 0.048), Vector3(0.12, 0.007, 0.006))
	return n

## Alça de couro em diagonal no peito, com fivela (leve). Origem no peito.
static func strap(s: Dictionary) -> Node3D:
	var n := Node3D.new()
	var t := _tier(s)
	var lea := _c(s, "leather").darkened(0.15)
	part(n, torus(0.16, 0.18, 20, 5), mat(lea), Vector3(0, 0.0, 0.0), Vector3(1.0, 1.0, 0.86), Vector3(0, 0, 58))
	part(n, box(Vector3(0.035, 0.03, 0.012)), mat(_c(s, "trim") if t >= 5 else _c(s, "metal_dark")), Vector3(-0.03, 0.03, 0.15), Vector3.ONE, Vector3(0, 0, 58))
	if _has(s, "rivets"):
		for i in 4:
			var y := -0.1 + i * 0.06
			_micro(part(n, sphere(0.006, 6, 3), mat(_c(s, "trim") if t >= 13 else _c(s, "metal_dark").lightened(0.3), false), Vector3(-y * 0.6, y * 0.9, 0.152)))
	if t == 17:
		part(n, box(Vector3(0.05, 0.035, 0.01)), mat(_c(s, "metal")), Vector3(0.05, -0.06, 0.148), Vector3.ONE, Vector3(0, 0, 58))
	if _has(s, "crest"):
		_crest_front(n, s, Vector3(-0.03, 0.03, 0.16), 0.045)
	if _setid(s) == "wind":
		_micro(_gem(n, s, Vector3(-0.03, 0.03, 0.16), 0.014, 0.028, Vector3(90, 0, 0)))
	return n

## Ombreira única de couro (leve), no ombro esquerdo.
static func leather_pauldron(s: Dictionary, side: float) -> Node3D:
	var n := Node3D.new()
	var t := _tier(s)
	var lea := _c(s, "leather")
	for i in 2:
		part(n, sphere(0.08 - i * 0.012, 14, 7), mat(lea.darkened(i * 0.15)), Vector3(side * i * 0.012, 0.015 - i * 0.03, 0), Vector3(1.1, 0.4, 1.15), Vector3(0, 0, side * -(10 + i * 10)))
	if t >= 5:
		part(n, torus(0.074, 0.083, 13, 5), mat(_c(s, "trim") if t >= 13 else _c(s, "wrap")), Vector3(side * 0.004, 0.0, 0), Vector3(1.15, 1, 1.2), Vector3(0, 0, side * -12))
	_studs(n, s, [Vector3(side * 0.05, 0.03, 0.025), Vector3(side * 0.05, 0.03, -0.025)], 0.007)
	if t == 13:
		for i in 4:
			_micro(part(n, sphere(0.015, 8, 4), mat(_c(s, "trim").lerp(lea, 0.4)), Vector3(side * (0.02 + i * 0.012), 0.03 - i * 0.008, -0.03 + i * 0.02), Vector3(1.0, 0.45, 1.0)))
	if t == 17:
		part(n, sphere(0.05, 12, 6), mat(_c(s, "metal")), Vector3(side * 0.03, 0.025, 0), Vector3(1.0, 0.35, 1.0), Vector3(0, 0, side * -16))
	if _has(s, "crest") or _has(s, "winged"):
		part(n, sphere(0.05, 12, 6), mat(_c(s, "trim")), Vector3(side * 0.03, 0.028, 0), Vector3(1.0, 0.35, 1.0), Vector3(0, 0, side * -16))
	if _setid(s) == "wind":
		for i in 3:
			_feather(n, s, Vector3(side * 0.06, 0.0, -0.03 + i * 0.03), 0.11, Vector3(0, 0, side * -(95 + i * 8)))
	return n

## Mantelete (mágico): gola com capinha curta sobre os ombros e o broche da gema. Origem no peito.
static func mantle(s: Dictionary) -> Node3D:
	var n := Node3D.new()
	var t := _tier(s)
	var cloth := _c(s, "cloth")
	var trim := _c(s, "trim")
	# capinha em cúpula sobre os ombros (o pescoço fica dentro), com barra e gola
	part(n, hemi(0.16, 16), mat(cloth), Vector3(0, -0.07, -0.01), Vector3(1.3, 0.62, 0.98))
	part(n, cyl(0.163, 0.163, 0.016, 14), mat(trim if t >= 5 else cloth.darkened(0.25)), Vector3(0, -0.07, -0.01), Vector3(1.3, 1.0, 0.98))
	part(n, torus(0.075, 0.095, 14, 5), mat(trim if t >= 9 else cloth.darkened(0.2)), Vector3(0, 0.03, -0.01), Vector3(1.0, 1.4, 0.95))
	if t >= 17 and _setid(s) == "":
		part(n, cyl(0.2, 0.2, 0.01, 14), mat(_c(s, "trim2")), Vector3(0, -0.068, -0.01), Vector3(1.06, 1.0, 0.83))
	_gem(n, s, Vector3(0, 0.0, 0.135), 0.016, 0.034, Vector3(90, 0, 0))
	if _has(s, "gem2"):
		for k in [-1.0, 1.0]:
			_micro(_gem(n, s, Vector3(k * 0.07, -0.03, 0.13), 0.009, 0.02, Vector3(90, 0, 0)))
	if _has(s, "basalt"):
		for i in 7:
			var a := deg_to_rad(-90 + i * 30)
			_micro(part(n, sphere(0.007, 6, 3), mat(_c(s, "ember"), false, _glow(_c(s, "ember"))), Vector3(sin(a) * 0.212, -0.07, cos(a) * 0.16)))
	if _has(s, "crest"):
		_crest_front(n, s, Vector3(0, -0.01, 0.14), 0.05)
	if _setid(s) == "weave":
		_sun_front(n, s, Vector3(0, 0.0, 0.14), 0.024)
		for i in 9:
			var a := deg_to_rad(-120 + i * 30)
			part(n, box(Vector3(0.018, 0.006, 0.004)), mat(_c(s, "ember"), false, _glow(_c(s, "ember"))), Vector3(sin(a) * 0.21, -0.065, cos(a) * 0.16), Vector3.ONE, Vector3(0, rad_to_deg(a), 0))
	return n

## Saia de pano (mágica) ou de couro (leve) por skin, com barra; Tecido do Meridiano: barra de runas que brilham.
static func skirt_skin(s: Dictionary, top_r: float, bottom_r: float, length: float, leather := false) -> Node3D:
	var n := Node3D.new()
	var t := _tier(s)
	var c := _c(s, "leather") if leather else _c(s, "cloth")
	var trim := _c(s, "trim")
	part(n, cyl(top_r, bottom_r, length, 14), mat(c), Vector3(0, -length / 2.0, 0))
	part(n, cyl(bottom_r + 0.004, bottom_r + 0.004, 0.025, 14), mat(trim if t >= 5 else c.darkened(0.3)), Vector3(0, -length + 0.012, 0))
	part(n, cyl(top_r + 0.01, top_r + 0.01, 0.035, 14), mat(trim.darkened(0.2) if t >= 9 else c.darkened(0.35)), Vector3(0, 0.0, 0))
	if t >= 17 and _setid(s) == "":
		part(n, cyl(bottom_r * 0.97 + 0.004, bottom_r * 0.97 + 0.004, 0.012, 14), mat(_c(s, "trim2")), Vector3(0, -length + 0.045, 0))
	if _has(s, "basalt") or _setid(s) == "weave":
		var e := _c(s, "ember")
		var cnt := 12
		for i in cnt:
			var a := TAU * i / cnt
			var rr := lerpf(top_r, bottom_r, 0.9) + 0.006
			part(n, box(Vector3(0.03 if _setid(s) == "weave" else 0.012, 0.012, 0.004)), mat(e, false, _glow(e)), Vector3(sin(a) * rr, -length * 0.9, cos(a) * rr), Vector3.ONE, Vector3(0, rad_to_deg(a), 0))
	return n

## Tabardo (mágico, modelo de menino): pano na frente e atrás, do cinto para baixo.
static func tabard(s: Dictionary, r: float) -> Node3D:
	var n := Node3D.new()
	var t := _tier(s)
	var cloth := _c(s, "cloth")
	var sh := PackedVector2Array([Vector2(-0.08, 0.0), Vector2(0.08, 0.0), Vector2(0.07, -0.26), Vector2(0.0, -0.3), Vector2(-0.07, -0.26)])
	for k in [-1.0, 1.0]:
		part(n, extrude(sh, 0.01), mat(cloth, true, Color(0, 0, 0), 0.003), Vector3(0, -0.01, k * (r + 0.012)), Vector3.ONE, Vector3(k * 6.0, 0, 0))
		if t >= 5:
			part(n, box(Vector3(0.12, 0.014, 0.012)), mat(_c(s, "trim")), Vector3(0, -0.24, k * (r + 0.02)), Vector3.ONE, Vector3(k * 6.0, 0, 0))
	if _setid(s) == "weave" or _has(s, "basalt"):
		for i in 3:
			_ember_bar(n, s, Vector3(0, -0.06 - i * 0.06, r + 0.022), Vector3(0.05, 0.008, 0.004))
	elif _has(s, "gem2"):
		_micro(_gem(n, s, Vector3(0, -0.08, r + 0.024), 0.013, 0.03, Vector3(90, 0, 0)))
	if _has(s, "crest"):
		_crest_front(n, s, Vector3(0, -0.1, r + 0.024), 0.05)
	return n

# ----- mãos -----
## Manopla (pesada): braçadeira larga de metal com o punho alargado do lado da mão (+Y). len: comprimento.
static func gauntlet(s: Dictionary, len: float) -> Node3D:
	var n := Node3D.new()
	var t := _tier(s)
	var metal := _c(s, "metal")
	var trim := _c(s, "trim")
	var seg := 6 if _has(s, "heavy") else 12
	part(n, cyl(0.05, 0.044, len, seg), mat(metal), Vector3.ZERO)
	part(n, cyl(0.062, 0.05, 0.04, seg), mat(metal.lightened(0.05)), Vector3(0, len * 0.5 + 0.01, 0))
	part(n, cyl(0.064, 0.064, 0.012, seg), mat(trim if t >= 5 else _c(s, "metal_dark")), Vector3(0, len * 0.5 + 0.03, 0))
	part(n, cyl(0.052, 0.052, 0.014, seg), mat(trim if t >= 13 else _c(s, "metal_dark")), Vector3(0, -len * 0.5 + 0.007, 0))
	if _has(s, "cord"):
		for i in 2:
			part(n, torus(0.044, 0.052, 10, 5), mat(_c(s, "wrap")), Vector3(0, -len * 0.2 + i * 0.03, 0))
	_studs(n, s, [Vector3(0.05, 0.0, 0.0), Vector3(-0.05, 0.0, 0.0), Vector3(0.0, 0.0, 0.05), Vector3(0.0, 0.0, -0.05)], 0.007)
	if _has(s, "gem2") and _setid(s) == "":
		_micro(_gem(n, s, Vector3(0.0, 0.01, 0.052), 0.011, 0.022, Vector3(90, 0, 0)))
	if _has(s, "serrated") or _has(s, "heavy"):
		for i in 3:
			part(n, cyl(0.0, 0.011, 0.03, 6), mat(trim if t == 17 else _c(s, "edge")), Vector3(0.0, -len * 0.25 + i * len * 0.25, -0.055), Vector3.ONE, Vector3(-90, 0, 0))
	if _has(s, "winged"):
		var wing := PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.4, 0.1), Vector2(1.0, 0.6), Vector2(0.5, 0.5), Vector2(0.0, 0.25)])
		part(n, extrude(_scaled(wing, 0.07, 0.07), 0.006), mat(trim, true, Color(0, 0, 0), 0.003), Vector3(0, len * 0.3, -0.05), Vector3.ONE, Vector3(0, 90, 160))
	if _setid(s) == "meridian":
		_ember_bar(n, s, Vector3(0, 0.0, 0.051), Vector3(0.007, len * 0.8, 0.006))
	return n

## Braçadeira de couro (leve): tiras e fivela; escamas (13), placa rubra (17), penas (Vento Antigo).
static func bracer_skin(s: Dictionary, len: float) -> Node3D:
	var n := Node3D.new()
	var t := _tier(s)
	var lea := _c(s, "leather")
	part(n, cyl(0.046, 0.041, len, 12), mat(lea), Vector3.ZERO)
	for y in [-len / 2.0 + 0.012, len / 2.0 - 0.012]:
		part(n, cyl(0.049, 0.049, 0.014, 12), mat(_c(s, "trim") if t >= 9 else lea.darkened(0.35)), Vector3(0, y, 0))
	_studs(n, s, [Vector3(0.047, 0.0, 0.0), Vector3(-0.047, 0.0, 0.0), Vector3(0.0, 0.0, 0.047)], 0.006)
	if t == 13:
		for i in 3:
			_micro(part(n, sphere(0.016, 8, 4), mat(_c(s, "trim").lerp(lea, 0.4)), Vector3(0.0, -len * 0.25 + i * len * 0.25, 0.045), Vector3(1.0, 1.0, 0.4)))
	if t >= 17:
		part(n, box(Vector3(0.05, len * 0.6, 0.012)), mat(_c(s, "metal") if t != 25 else _c(s, "trim")), Vector3(0.0, 0.0, -0.047))
	if _setid(s) == "wind":
		_feather(n, s, Vector3(0.0, -len * 0.3, -0.05), 0.08, Vector3(0, 90, 0))
		_micro(_gem(n, s, Vector3(0.0, 0.0, 0.05), 0.011, 0.022, Vector3(90, 0, 0)))
	return n

## Faixas de pano finas nas mãos (mágica).
static func wraps(s: Dictionary, len: float) -> Node3D:
	var n := Node3D.new()
	var t := _tier(s)
	var cloth := _c(s, "cloth")
	part(n, cyl(0.042, 0.038, len * 0.55, 12), mat(cloth), Vector3(0, len * 0.2, 0))
	for i in 3:
		part(n, torus(0.038, 0.047, 10, 5), mat(_c(s, "trim") if t >= 5 and i == 2 else cloth.darkened(0.15)), Vector3(0, len * 0.5 - i * 0.04, 0), Vector3(1, 0.8, 1))
	if _has(s, "gem2") or _tier(s) >= 13:
		_micro(_gem(n, s, Vector3(0.0, len * 0.45, 0.046), 0.01, 0.02, Vector3(90, 0, 0)))
	if _setid(s) == "weave" or _has(s, "basalt"):
		_ember_bar(n, s, Vector3(0, len * 0.3, 0.043), Vector3(0.006, len * 0.35, 0.004))
	return n

# ----- pés -----
## Cano da bota (pés): pesada com joelheira (grevas), leve de couro com dobra, mágica (sandália: só tiras no tornozelo).
## shin: comprimento da canela (o anexo fica a 70% dela, abaixo do joelho).
static func boot_shaft_skin(s: Dictionary, kind: String, shin: float) -> Node3D:
	var n := Node3D.new()
	var t := _tier(s)
	var h := shin * 0.55
	if kind == "heavy":
		var metal := _c(s, "metal")
		var seg := 6 if _has(s, "heavy") else 14
		part(n, cyl(0.06, 0.054, h, seg), mat(metal), Vector3.ZERO)
		part(n, cyl(0.065, 0.065, 0.025, seg), mat(_c(s, "trim") if t >= 5 else _c(s, "metal_dark")), Vector3(0, h / 2.0, 0))
		# joelheira no alto da canela
		part(n, sphere(0.05, 12, 6), mat(metal.lightened(0.05)), Vector3(0, shin * 0.7 - 0.02, 0.035), Vector3(1.0, 1.0, 0.7))
		part(n, torus(0.04, 0.05, 10, 5), mat(_c(s, "trim") if t >= 13 else _c(s, "metal_dark")), Vector3(0, shin * 0.7 - 0.02, 0.05), Vector3.ONE, Vector3(90, 0, 0))
		if _has(s, "serrated") or _has(s, "heavy"):
			part(n, cyl(0.0, 0.014, 0.04, 6), mat(_c(s, "trim") if t == 17 else _c(s, "edge")), Vector3(0, shin * 0.7 - 0.02, 0.08), Vector3.ONE, Vector3(90, 0, 0))
		if _has(s, "winged"):
			_crest_front(n, s, Vector3(0, shin * 0.7 - 0.02, 0.07), 0.04)
		_studs(n, s, [Vector3(0.0, 0.0, 0.06), Vector3(0.0, -h * 0.3, 0.058)], 0.007)
		if _setid(s) == "meridian":
			_ember_bar(n, s, Vector3(0, 0.0, 0.061), Vector3(0.007, h * 0.8, 0.006))
	elif kind == "light":
		var lea := _c(s, "leather").darkened(0.2)
		part(n, cyl(0.057, 0.052, h, 14), mat(lea), Vector3.ZERO)
		part(n, cyl(0.066, 0.06, 0.04, 14), mat(lea.lightened(0.15)), Vector3(0, h / 2.0, 0))
		part(n, cyl(0.06, 0.06, 0.016, 14), mat(_c(s, "trim") if t >= 9 else lea.darkened(0.3)), Vector3(0, -h * 0.15, 0))
		_studs(n, s, [Vector3(0.0, -h * 0.15, 0.06)], 0.007)
		if t >= 17:
			part(n, box(Vector3(0.05, h * 0.6, 0.012)), mat(_c(s, "metal") if t != 25 else _c(s, "trim")), Vector3(0, 0.0, 0.058))
		if _setid(s) == "wind":
			_feather(n, s, Vector3(0.05, h * 0.3, -0.02), 0.08, Vector3(0, 0, -20))
	else:
		# sandália: tiras cruzadas no tornozelo
		var c := _c(s, "leather") if _setid(s) == "" else _c(s, "trim")
		for i in 2:
			part(n, torus(0.044, 0.052, 10, 5), mat(c), Vector3(0, -h * 0.45 + i * 0.05, 0), Vector3(1, 1, 1), Vector3(12 * (1 - 2 * i), 0, 0))
		if _setid(s) == "weave":
			_ember_bar(n, s, Vector3(0, -h * 0.35, 0.05), Vector3(0.03, 0.006, 0.004))
	return n

## Pé da bota por tipo: pesado (escarpe de placas), leve (couro com sola), mágico (sapatilha baixa).
static func boot_foot_skin(s: Dictionary, kind: String) -> Node3D:
	var n := Node3D.new()
	var t := _tier(s)
	if kind == "heavy":
		var metal := _c(s, "metal")
		part(n, box(Vector3(0.088, 0.066, 0.16)), mat(metal), Vector3(0, -0.035, 0.035))
		for i in 3:
			part(n, box(Vector3(0.09, 0.012, 0.03)), mat(metal.darkened(0.1 + 0.05 * i)), Vector3(0, -0.0 - i * 0.008, 0.08 + i * 0.026), Vector3.ONE, Vector3(-20, 0, 0))
		part(n, sphere(0.046, 12, 6), mat(metal), Vector3(0, -0.04, 0.11), Vector3(1.0, 0.75, 1.1))
		part(n, box(Vector3(0.092, 0.02, 0.2)), mat(_c(s, "metal_dark").darkened(0.4)), Vector3(0, -0.07, 0.05))
		if t >= 13:
			part(n, box(Vector3(0.094, 0.01, 0.06)), mat(_c(s, "trim")), Vector3(0, -0.005, 0.0))
	elif kind == "light":
		var lea := _c(s, "leather").darkened(0.2)
		part(n, box(Vector3(0.085, 0.065, 0.16)), mat(lea), Vector3(0, -0.035, 0.035))
		part(n, sphere(0.045, 12, 6), mat(lea), Vector3(0, -0.04, 0.11), Vector3(1.0, 0.75, 1.1))
		part(n, box(Vector3(0.09, 0.02, 0.2)), mat(lea.darkened(0.45)), Vector3(0, -0.07, 0.05))
		if t >= 9:
			part(n, box(Vector3(0.087, 0.01, 0.02)), mat(_c(s, "trim")), Vector3(0, -0.01, 0.08))
	else:
		var c := _c(s, "cloth").darkened(0.2) if _setid(s) == "" else _c(s, "cloth")
		part(n, box(Vector3(0.08, 0.04, 0.15)), mat(c), Vector3(0, -0.05, 0.04))
		part(n, sphere(0.04, 12, 6), mat(c), Vector3(0, -0.05, 0.11), Vector3(1.0, 0.6, 1.1))
		part(n, box(Vector3(0.084, 0.014, 0.19)), mat(_c(s, "leather").darkened(0.4)), Vector3(0, -0.072, 0.05))
		if t >= 9:
			_micro(_gem(n, s, Vector3(0, -0.03, 0.12), 0.009, 0.018, Vector3(90, 0, 0)))
	return n

# ----- mão secundária -----
## Escudo redondo (shield) ou broquel (light_shield) por skin. Eixo do disco em +Y (o dorso do antebraço).
static func shield_skin(s: Dictionary, r: float) -> Node3D:
	# deitado (a face para +Y) como o ícone e o braço esperam; r: meia largura
	var n := Node3D.new()
	var nm := model_name(s)
	var k := r / maxf(0.05, painted(nm).get_aabb().size.x * 0.5)
	add_painted(n, nm, s, Transform3D(Basis(Vector3.RIGHT, -PI * 0.5).scaled(Vector3.ONE * k), Vector3(0, 0.03, 0)))
	return n

## Aljava por skin: couro e anéis da faixa, flechas com a pena no pano da faixa. Eixo +Y para cima.
static func quiver_skin(s: Dictionary) -> Node3D:
	var n := Node3D.new()
	add_painted(n, model_name(s), s)
	return n

## Foco (mágico): livro de feitiços com a capa no pano da faixa.
static func focus_skin(s: Dictionary) -> Node3D:
	var n := Node3D.new()
	add_painted(n, model_name(s), s, Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3.ZERO))
	return n

