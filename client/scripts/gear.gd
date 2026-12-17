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
	m.set_shader_parameter("lit_level", 0.92)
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

static func torus(inner: float, outer: float, seg := 24) -> TorusMesh:
	var key := "tor|%s|%s|%d" % [inner, outer, seg]
	if _cache.has(key):
		return _cache[key]
	var t := TorusMesh.new()
	_cache[key] = t
	t.inner_radius = inner
	t.outer_radius = outer
	t.rings = seg
	t.ring_segments = 8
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

## Lâmina extrudada no plano do gume: perfil 2D (x = para o gume, y = ao longo da arma).
static func blade(parent: Node3D, profile: PackedVector2Array, depth: float, color: Color, pos: Vector3, edge_dir := 1.0) -> MeshInstance3D:
	# o perfil é desenhado em XY; gira para que +X vire +Z (lado do gume)
	return part(parent, extrude(profile, depth), mat(color, true, Color(0, 0, 0), 0.004), pos, Vector3(1, 1, 1), Vector3(0, -90 * edge_dir, 0))

# ---------------- armas por skin (D192) ----------------
# Cada arma é montada com as partes de sempre (MeshInstance3D com o material toon de uma cor) a partir da skin do
# item (skins.gd: faixa → família → id especial) e depois ASSADA (bake): as partes viram uma malha só, com a cor
# de cada uma na cor de vértice, em até 3 superfícies (com contorno, sem contorno, que brilha). A malha assada
# fica em cache por item, refino e modo leve; cada arma na mão custa 1 MeshInstance3D (mais a corda do arco).
const Skins := preload("res://scripts/skins.gd")
const TOON_VC := preload("res://shaders/toon_vc.gdshader")
const VC_OUTLINE := 0.0045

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
static func vc_mat(kind: int, enh := 0) -> ShaderMaterial:
	var key := "%d|%d" % [kind, enh]
	if _vc_mats.has(key):
		return _vc_mats[key]
	var m := ShaderMaterial.new()
	m.shader = TOON_VC
	m.set_shader_parameter("lit_level", 0.92)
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
		m.next_pass = o
	_vc_mats[key] = m
	return m

## Liga/desliga o pulso do gume (modo leve) nos materiais já feitos.
static func set_light_mode(on: bool) -> void:
	light_mode = on
	for m in _vc_mats.values():
		if float((m as ShaderMaterial).get_shader_parameter("glow")) > 0.0:
			(m as ShaderMaterial).set_shader_parameter("pulse", 0.0 if on else 1.0)

## Une as partes (MeshInstance3D com material toon) numa ArrayMesh com cor de vértice (COLOR.a = 1 no
## gume). Partes com o metadado "keep" (a corda do arco, que o personagem esconde ao puxar) ficam à parte; com
## "micro" (rebites, gemas pequenas) somem no modo leve.
static func bake(root: Node3D, light := false) -> Dictionary:
	var acc := []
	for k in 3:
		acc.append({"v": PackedVector3Array(), "n": PackedVector3Array(), "c": PackedColorArray(), "i": PackedInt32Array()})
	var keep := []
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
		var kind := 2 if em.r + em.g + em.b > 0.01 else (0 if outlined else 1)
		# a cor vai como está (sRGB): o renderizador de compatibilidade a usa assim, igual ao albedo das partes soltas
		_append(acc[kind], mi.mesh, xf, Color(col.r, col.g, col.b, 1.0 if mi.has_meta("edge") else 0.0))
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
	return {"mesh": am, "kinds": kinds, "keep": keep}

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
static func baked_instance(b: Dictionary, enh := 0) -> Node3D:
	var w := Node3D.new()
	var mi := MeshInstance3D.new()
	mi.name = "Baked"
	mi.mesh = b["mesh"]
	var kinds: Array = b["kinds"]
	for i in kinds.size():
		mi.set_surface_override_material(i, vc_mat(int(kinds[i]), enh))
	w.add_child(mi)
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

static func _mirror_x(pts: PackedVector2Array) -> PackedVector2Array:
	var o := PackedVector2Array()
	for i in range(pts.size() - 1, -1, -1):
		o.append(Vector2(-pts[i].x, pts[i].y))
	return o

## Pedra: com brilho (gem_glow > 0 ou force) entra na superfície que brilha; sem, é vidro opaco.
static func _gem(w: Node3D, s: Dictionary, pos: Vector3, r: float, h: float, rot := Vector3.ZERO, color_key := "gem", force := 0.0) -> MeshInstance3D:
	var g := _c(s, color_key)
	var glow := maxf(float(s.get("gem_glow", 0.0)), force)
	var em := g * (0.4 + 0.6 * glow) if glow > 0.0 else Color(0, 0, 0)
	return part(w, crystal(r, h), mat(g, false, em), pos, Vector3.ONE, rot)

## Pomo pela silhueta: 0 bola escura; 1 bola de guarnição com anel; 2 + segunda gema; 3 facetado com espigão.
static func _pommel(w: Node3D, s: Dictionary, y: float, r: float) -> void:
	var p := int(_sil(s, "pommel"))
	var acc: Color = s.get("accent", _c(s, "trim"))
	match p:
		0:
			part(w, sphere(r * 0.9), mat(acc.lerp(_c(s, "metal_dark"), 0.5) if s.has("accent") else _c(s, "metal_dark")), Vector3(0, y, 0))
		1:
			part(w, sphere(r), mat(acc), Vector3(0, y, 0))
			part(w, torus(r * 0.7, r * 1.05, 12), mat(_c(s, "metal_dark")), Vector3(0, y + r * 0.55, 0))
		_:
			part(w, crystal(r * 1.15, r * 2.4) if p >= 3 else sphere(r * 1.05), mat(acc), Vector3(0, y - (r * 0.3 if p >= 3 else 0.0), 0))
			part(w, torus(r * 0.75, r * 1.12, 12), mat(_c(s, "metal_dark")), Vector3(0, y + r * 0.6, 0))
			if _has(s, "gem2"):
				for k in [-1.0, 1.0]:
					_micro(_gem(w, s, Vector3(k * r * 0.95, y, 0), r * 0.38, r * 0.7, Vector3(0, 0, 90)))
			if p >= 3:
				part(w, cyl(0.0, r * 0.45, r * 1.4, 6), mat(_c(s, "trim")), Vector3(0, y - r * 1.9, 0), Vector3.ONE, Vector3(180, 0, 0))

## Amarras de corda (faixa 1) e colarinho (faixa 5+; na 5, com o filete de pátina verde) em volta de uma haste.
static func _binding(w: Node3D, s: Dictionary, y: float, r: float, up := 1.0) -> void:
	if _has(s, "cord"):
		for i in 3:
			part(w, torus(r * 0.95, r * 1.32, 12), mat(_c(s, "wrap")), Vector3(0, y + up * i * r * 0.75, 0), Vector3(1, 1.25, 1), Vector3(3.0 * (i - 1), 0, 6.0 * (1 - i)))
	if _has(s, "collar"):
		part(w, cyl(r * 1.35, r * 1.5, r * 1.3, 12), mat(_c(s, "trim")), Vector3(0, y, 0))
		if int(s.get("tier", 1)) == 5:
			_micro(part(w, cyl(r * 1.52, r * 1.52, r * 0.35, 12), mat(_c(s, "trim2"), false), Vector3(0, y - up * r * 0.6, 0)))
		for i in maxi(0, int(_sil(s, "rings")) - 1):
			part(w, cyl(r * 1.3, r * 1.3, r * 0.45, 12), mat(_c(s, "trim")), Vector3(0, y - up * r * (1.6 + i * 1.2), 0))

## Rebites (faixa 9+): bolinhas sem contorno nos dois lados (±X) de cada ponto.
static func _rivets(w: Node3D, s: Dictionary, pts: Array, x: float, r := 0.008) -> void:
	if not _has(s, "rivets"):
		return
	for p in pts:
		for k in [-1.0, 1.0]:
			_micro(part(w, sphere(r, 6, 3), mat(_c(s, "trim") if int(s.get("tier", 1)) >= 13 else _c(s, "metal_dark").lightened(0.25), false), Vector3(k * x, (p as Vector2).y, (p as Vector2).x)))

## Brasão (faixa 25): escudinho de ouro com a gema clara, nos dois lados (±X) do ponto.
static func _crest(w: Node3D, s: Dictionary, pos: Vector3, size: float) -> void:
	if not _has(s, "crest"):
		return
	var sh := PackedVector2Array([Vector2(-0.5, 0.5), Vector2(0.5, 0.5), Vector2(0.45, -0.1), Vector2(0.0, -0.6), Vector2(-0.45, -0.1)])
	for k in [-1.0, 1.0]:
		part(w, extrude(_scaled(sh, size, size), 0.006), mat(_c(s, "trim")), pos + Vector3(k * 0.004, 0, 0), Vector3.ONE, Vector3(0, 90, 0))
		_micro(_gem(w, s, pos + Vector3(k * 0.009, size * 0.05, 0), size * 0.18, size * 0.3, Vector3(0, 0, 90)))

## Asas (faixa 25): um par de asas de ouro abertas a partir de pos, no plano do gume (YZ).
static func _wings(w: Node3D, s: Dictionary, pos: Vector3, size: float, tilt := 0.0) -> void:
	var wing := PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.35, 0.05), Vector2(0.8, 0.3), Vector2(1.0, 0.75), Vector2(0.7, 0.55), Vector2(0.55, 0.62), Vector2(0.38, 0.4), Vector2(0.2, 0.36), Vector2(0.0, 0.2)])
	for k in [-1.0, 1.0]:
		var p := _flip(wing, size * k, size)
		part(w, extrude(p, 0.008), mat(_c(s, "trim"), true, Color(0, 0, 0), 0.004), pos, Vector3.ONE, Vector3(tilt, -90, 0))

## Gume e alma: a lâmina inteira na cor do gume (marcada como gume) e a alma, menor e mais grossa, na cor do metal
## por cima, de modo que só a borda afiada fica clara.
static func _two_tone(w: Node3D, s: Dictionary, prof: PackedVector2Array, depth: float, pos: Vector3, core_sx: float, core_sy: float, edge_dir := 1.0, core_off := Vector2.ZERO) -> void:
	_edge(blade(w, prof, depth, _c(s, "edge"), pos, edge_dir))
	blade(w, _scaled(prof, core_sx, core_sy, core_off), depth + 0.005, _c(s, "metal"), pos, edge_dir)

## Serrilha (faixa 17): troca os pontos de um trecho reto por dentes.
static func _teeth(a: Vector2, b: Vector2, n: int, depth: float, inward: Vector2) -> PackedVector2Array:
	var o := PackedVector2Array()
	for i in n:
		o.append(a.lerp(b, float(i) / n))
		o.append(a.lerp(b, (i + 0.5) / n) + inward * depth)
	return o

## Monta a arma (partes soltas, sem assar) a partir da skin. Origem no punho, +Y para a ponta, +Z para o gume.
static func build_weapon(s: Dictionary) -> Node3D:
	var w := Node3D.new()
	var style := str(s.get("style", ""))
	match style:
		"sun_sword": _u_sun_sword(w, s)
		"oath_blade": _u_oath_blade(w, s)
		"split_axe": _u_split_axe(w, s)
		"lock_axe": _u_lock_axe(w, s)
		"gate_hammer": _u_gate_hammer(w, s)
		"gate_claw": _u_gate_claw(w, s)
		"chamber_pike": _u_chamber_pike(w, s)
		"bell_bow": _u_bell_bow(w, s)
		"wind_javelin": _u_wind_javelin(w, s)
		"spark_wand": _u_spark_wand(w, s)
		"answer_scepter": _u_answer_scepter(w, s)
		"red_chamber_staff": _u_red_chamber_staff(w, s)
		"quarry_axe": _u_quarry_axe(w, s)
		"mute_bell_scepter": _u_mute_bell_scepter(w, s)
	if style != "":
		return w
	match str(s.get("family", "")):
		"axe_1h", "axe_2h":
			_axe(w, s)
		"hammer_1h":
			_hammer(w, s)
		"claw":
			_claw(w, s)
		"spear_2h":
			_spear(w, s)
		"bow":
			_bow(w, s)
		"sword_1h", "sword_2h":
			_sword(w, s)
		"javelin":
			_javelin(w, s)
		"wand":
			_wand(w, s)
		"scepter":
			_scepter(w, s)
		"staff_2h":
			_staff(w, s)
	return w

# ---------------- famílias (faixa por faixa) ----------------
static func _axe_profile(R: float, H: float, n: float, heavy: bool, serr: bool) -> PackedVector2Array:
	var p := PackedVector2Array()
	if heavy:
		# barba angulosa: o chifre de baixo desce mais que o de cima
		p.append_array([Vector2(0.0, -n), Vector2(0.28 * R, -0.62 * H), Vector2(0.55 * R, -1.28 * H), Vector2(1.04 * R, -0.82 * H),
			Vector2(1.06 * R, 0.4 * H), Vector2(0.82 * R, 0.98 * H), Vector2(0.3 * R, 0.62 * H), Vector2(0.0, n)])
		return p
	p.append_array([Vector2(0.0, -n), Vector2(0.32 * R, -0.7 * H)])
	var N := 10
	for i in N + 1:
		var a := lerpf(-1.25, 1.25, float(i) / N)
		var q := Vector2(0.55 * R + 0.45 * R * cos(a), H * sin(a) / sin(1.25))
		if serr and i % 2 == 1 and i > 1 and i < N - 1:
			q -= Vector2(cos(a), sin(a)) * 0.016
		p.append(q)
	p.append_array([Vector2(0.32 * R, 0.7 * H), Vector2(0.0, n)])
	return p

static func _axe(w: Node3D, s: Dictionary) -> void:
	var two := str(s["family"]) == "axe_2h"
	var big := 1.3 if two else 1.0
	var L := _sil(s, "len")
	var Wd := _sil(s, "wid")
	var heavy := _has(s, "heavy")
	part(w, cyl(0.02 * big, 0.024 * big, 0.78 * big, 10), mat(_c(s, "wood")), Vector3(0, 0.26 * big, 0))
	grip(w, 0.022 * big, -0.1 * big, 0.12 * big, 4, _c(s, "leather"), _c(s, "wrap"))
	_pommel(w, s, -0.13 * big, 0.03 * big)
	var hy := 0.58 * big
	var prof := _axe_profile(0.185 * big * L, 0.13 * big * Wd, 0.05 * big, heavy, _has(s, "serrated"))
	var sides := [1.0, -1.0] if two else [1.0]
	for k in sides:
		_two_tone(w, s, prof, 0.018 * big, Vector3(0, hy, 0.015 * big * k), 0.72, 0.74, k)
		if _has(s, "engraved"):
			# filete gravado ao longo das costas da lâmina
			var arc := PackedVector2Array([Vector2(0.03, -0.05 * Wd), Vector2(0.09 * L, -0.07 * Wd), Vector2(0.1 * L, 0.07 * Wd), Vector2(0.03, 0.05 * Wd)])
			blade(w, _scaled(arc, big, big), 0.026 * big, _c(s, "trim2"), Vector3(0, hy, 0.015 * big * k), k)
	var sock := Vector3(0.05, 0.12, 0.05) * big * (1.25 if heavy else 1.0)
	part(w, box(sock), mat(_c(s, "metal_dark")), Vector3(0, hy, 0))
	_rivets(w, s, [Vector2(0.0, hy - 0.035 * big), Vector2(0.0, hy + 0.035 * big)], sock.x * 0.5 + 0.002)
	if _has(s, "gem2"):
		for k in [-1.0, 1.0]:
			_micro(_gem(w, s, Vector3(k * (sock.x * 0.5 + 0.004), hy, 0), 0.011 * big, 0.022 * big, Vector3(0, 0, 90)))
	if not two:
		# esporão de trás: mais longo (e duplo) nas faixas altas
		var spk := int(_sil(s, "spikes"))
		var ln := 0.09 * (1.0 + 0.3 * spk)
		var spike := PackedVector2Array([Vector2(0.0, -0.025), Vector2(ln, 0.0), Vector2(0.0, 0.025)])
		if spk >= 2:
			for dy in [-0.03, 0.03]:
				_edge(blade(w, spike, 0.014, _c(s, "metal_dark"), Vector3(0, 0.58 + dy, -0.02), -1.0))
		else:
			_edge(blade(w, spike, 0.014, _c(s, "metal_dark"), Vector3(0, 0.58, -0.02), -1.0))
	var cone_h := 0.08 * big * (1.0 + 0.35 * _sil(s, "spikes"))
	part(w, cyl(0.0, 0.03 * big, cone_h, 6), mat(_c(s, "metal_dark")), Vector3(0, hy + sock.y * 0.5 + cone_h * 0.5, 0))
	_binding(w, s, hy - sock.y * 0.5 - 0.02 * big, 0.022 * big, -1.0)
	if _has(s, "winged"):
		_wings(w, s, Vector3(0, hy + 0.03 * big, -0.01 if two else -0.03), 0.11 * big, 0.0)
	_crest(w, s, Vector3(sock.x * 0.5 + 0.004, hy, 0), 0.05 * big)

static func _hammer(w: Node3D, s: Dictionary) -> void:
	var L := _sil(s, "len")
	var Wd := _sil(s, "wid")
	var heavy := _has(s, "heavy")
	var spk := int(_sil(s, "spikes"))
	part(w, cyl(0.02, 0.024, 0.66, 10), mat(_c(s, "wood")), Vector3(0, 0.22, 0))
	grip(w, 0.022, -0.1, 0.12, 4, _c(s, "leather"), _c(s, "wrap"))
	_pommel(w, s, -0.13, 0.028)
	var hy := 0.55
	var hw := 0.11 * Wd
	var hl := 0.26 * L
	part(w, box(Vector3(hw, hw, hl)), mat(_c(s, "metal_dark")), Vector3(0, hy, 0))
	# faces de bater (a de trás vira picareta com 2+ pontas)
	var faces := [1.0] if spk >= 2 else [-1.0, 1.0]
	for z in faces:
		_edge(part(w, cyl(0.072 * Wd, 0.072 * Wd, 0.04, 8), mat(_c(s, "metal")), Vector3(0, hy, z * hl * 0.5), Vector3.ONE, Vector3(90, 0, 0)))
		if heavy:
			part(w, cyl(0.06 * Wd, 0.08 * Wd, 0.03, 8), mat(_c(s, "metal_dark")), Vector3(0, hy, z * (hl * 0.5 - 0.03)), Vector3.ONE, Vector3(90, 0, 0))
	if spk >= 2:
		var pick := PackedVector2Array([Vector2(0.0, -0.035 * Wd), Vector2(0.13 * L, -0.006), Vector2(0.15 * L, 0.0), Vector2(0.0, 0.035 * Wd)])
		_edge(blade(w, pick, 0.03, _c(s, "metal"), Vector3(0, hy, -hl * 0.5 + 0.01), -1.0))
	part(w, box(Vector3(hw + 0.015, 0.03, hl * 0.7)), mat(s.get("accent", _c(s, "trim"))), Vector3(0, hy, 0))
	if heavy:
		# flanges: aletas dos dois lados da cabeça
		for k in [-1.0, 1.0]:
			part(w, box(Vector3(0.026, hw * 0.75, hl * 0.55)), mat(_c(s, "metal")), Vector3(k * (hw * 0.5 + 0.012), hy, 0))
	var top_h := 0.07 * (1.0 + 0.45 * spk)
	_edge(part(w, cyl(0.0, 0.025, top_h, 6), mat(_c(s, "metal")), Vector3(0, hy + hw * 0.5 + top_h * 0.5, 0)))
	_rivets(w, s, [Vector2(-hl * 0.3, hy + hw * 0.3), Vector2(hl * 0.3, hy + hw * 0.3), Vector2(-hl * 0.3, hy - hw * 0.3), Vector2(hl * 0.3, hy - hw * 0.3)], hw * 0.5 + 0.002)
	if _has(s, "gem2"):
		for k in [-1.0, 1.0]:
			_micro(_gem(w, s, Vector3(k * (hw * 0.5 + 0.012), hy, 0), 0.014, 0.028, Vector3(0, 0, 90)))
	_binding(w, s, hy - hw * 0.5 - 0.02, 0.022, -1.0)
	if _has(s, "winged"):
		_wings(w, s, Vector3(0, hy + hw * 0.3, 0), 0.1, 0.0)
	_crest(w, s, Vector3(hw * 0.5 + 0.012, hy - hw * 0.05, hl * 0.25), 0.045)

static func _claw(w: Node3D, s: Dictionary) -> void:
	var L := _sil(s, "len")
	var Wd := _sil(s, "wid")
	var heavy := _has(s, "heavy")
	var g := 1.15 if heavy else 1.0
	part(w, box(Vector3(0.1, 0.1, 0.12) * g), mat(_c(s, "metal_dark")), Vector3(0, 0.02, 0.02))
	part(w, box(Vector3(0.105, 0.03, 0.125) * g), mat(s.get("accent", _c(s, "trim"))), Vector3(0, 0.06, 0.02))
	var n := 4 if int(_sil(s, "spikes")) >= 2 else 3
	for i in n:
		var hook := PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.02, 0.0), Vector2(0.05, 0.12), Vector2(0.03, 0.24), Vector2(0.0, 0.26), Vector2(0.018, 0.12)])
		if heavy:
			hook = PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.028, 0.0), Vector2(0.06, 0.1), Vector2(0.045, 0.24), Vector2(0.0, 0.27), Vector2(0.022, 0.12)])
		elif _has(s, "serrated"):
			hook = PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.02, 0.0), Vector2(0.05, 0.12), Vector2(0.03, 0.24), Vector2(0.0, 0.26), Vector2(0.012, 0.2), Vector2(0.002, 0.19), Vector2(0.016, 0.14), Vector2(0.004, 0.12), Vector2(0.018, 0.08)])
		var x := lerpf(-0.035, 0.035, float(i) / (n - 1)) * (1.15 if n == 4 else 1.0)
		var b := _edge(blade(w, _scaled(hook, Wd, L), 0.012, _c(s, "edge"), Vector3(x, 0.06, 0.05)))
		b.rotation_degrees.x = -12.0
		# alma da garra (metal da faixa) por cima do gume
		var core := blade(w, _scaled(hook, Wd * 0.55, L * 0.85), 0.016, _c(s, "metal"), Vector3(x, 0.06, 0.05))
		core.rotation_degrees.x = -12.0
	if int(_sil(s, "spikes")) >= 1:
		for k in [-1.0, 1.0]:
			part(w, cyl(0.0, 0.014, 0.04 + 0.015 * _sil(s, "spikes"), 6), mat(_c(s, "metal")), Vector3(k * 0.055 * g, 0.02, 0.02), Vector3.ONE, Vector3(0, 0, -90 * k))
	_rivets(w, s, [Vector2(-0.02, -0.01), Vector2(0.05, -0.01)], 0.051 * g)
	if _has(s, "gem2"):
		for k in [-1.0, 1.0]:
			_micro(_gem(w, s, Vector3(k * 0.052 * g, 0.035, 0.02), 0.012, 0.024, Vector3(0, 0, 90)))
	if _has(s, "cord"):
		for i in 2:
			part(w, box(Vector3(0.108, 0.012, 0.128)), mat(_c(s, "wrap")), Vector3(0, -0.005 + i * 0.03, 0.02))
	if _has(s, "winged"):
		_wings(w, s, Vector3(0, 0.0, -0.035), 0.09, 0.0)
	_crest(w, s, Vector3(0.052 * g, 0.0, 0.02), 0.04)

static func _spear(w: Node3D, s: Dictionary) -> void:
	var L := _sil(s, "len")
	var Wd := _sil(s, "wid")
	var heavy := _has(s, "heavy")
	var gd := int(_sil(s, "guard"))
	var spk := int(_sil(s, "spikes"))
	part(w, cyl(0.02, 0.022, 1.75, 10), mat(_c(s, "wood")), Vector3(0, 0.45, 0))
	grip(w, 0.022, -0.05, 0.25, 5, _c(s, "leather"), _c(s, "wrap"))
	grip(w, 0.022, 0.52, 0.74, 3, _c(s, "leather"), _c(s, "wrap"))  # onde a mão da frente pega na guarda e a de trás ao carregar
	part(w, cyl(0.034, 0.03, 0.06, 10), mat(s.get("accent", _c(s, "trim"))), Vector3(0, 1.34, 0))
	var leaf := PackedVector2Array([Vector2(-0.025, 0.0), Vector2(0.025, 0.0), Vector2(0.05, 0.1), Vector2(0.03, 0.22), Vector2(0.0, 0.32), Vector2(-0.03, 0.22), Vector2(-0.05, 0.1)])
	if heavy:
		leaf = PackedVector2Array([Vector2(-0.03, 0.0), Vector2(0.03, 0.0), Vector2(0.055, 0.06), Vector2(0.04, 0.26), Vector2(0.0, 0.34), Vector2(-0.04, 0.26), Vector2(-0.055, 0.06)])
	elif _has(s, "serrated"):
		leaf = PackedVector2Array([Vector2(-0.025, 0.0), Vector2(0.025, 0.0), Vector2(0.05, 0.1), Vector2(0.038, 0.13), Vector2(0.045, 0.16), Vector2(0.03, 0.22), Vector2(0.0, 0.32), Vector2(-0.03, 0.22), Vector2(-0.045, 0.16), Vector2(-0.038, 0.13), Vector2(-0.05, 0.1)])
	leaf = _scaled(leaf, Wd, L)
	_edge(part(w, extrude(leaf, 0.014), mat(_c(s, "edge"), true, Color(0, 0, 0), 0.004), Vector3(0, 1.37, 0)))
	part(w, extrude(_scaled(leaf, 0.55, 0.85), 0.019), mat(_c(s, "metal"), true, Color(0, 0, 0), 0.004), Vector3(0, 1.37, 0))
	if _has(s, "fuller"):
		_micro(part(w, box(Vector3(0.008, 0.18 * L, 0.022)), mat(_c(s, "metal_dark"), false), Vector3(0, 1.37 + 0.11 * L, 0)))
	# trava: barra (1), mais larga e gravada (2), lâmina lateral de alabarda (3), asas (4)
	var bar := 0.14 * (1.0 + 0.2 * maxi(0, gd - 1))
	if gd >= 1 or not _has(s, "cord"):
		part(w, box(Vector3(bar, 0.02, 0.02)), mat(_c(s, "metal_dark")), Vector3(0, 1.35, 0))
	if gd == 2 and _has(s, "engraved"):
		_micro(part(w, box(Vector3(bar * 0.8, 0.008, 0.024)), mat(_c(s, "trim2"), false), Vector3(0, 1.35, 0)))
	if gd >= 3:
		var hb := PackedVector2Array([Vector2(0.0, -0.06), Vector2(0.06, -0.09), Vector2(0.15, -0.12), Vector2(0.16, 0.05), Vector2(0.06, 0.04), Vector2(0.0, 0.03)])
		_two_tone(w, s, hb, 0.014, Vector3(0, 1.3, 0.02), 0.6, 0.7)
	if spk >= 1:
		# pontas laterais (partisana)
		var prong := PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.02, 0.0), Vector2(0.06 + 0.02 * spk, 0.05 + 0.02 * spk), Vector2(0.01, 0.025)])
		for k in [-1.0, 1.0]:
			var p := _flip(prong, k, 1.0)
			_edge(part(w, extrude(p, 0.012), mat(_c(s, "metal"), true, Color(0, 0, 0), 0.004), Vector3(0, 1.36, 0)))
	if _has(s, "winged"):
		_wings(w, s, Vector3(0, 1.33, 0), 0.1, 0.0)
	part(w, cyl(0.0, 0.03, 0.12, 6), mat(_c(s, "cloth"), false), Vector3(0, 1.27, 0), Vector3.ONE, Vector3(180, 0, 0))
	_binding(w, s, 1.3, 0.021, -1.0)
	_rivets(w, s, [Vector2(0.0, 1.34)], 0.034, 0.007)
	if _has(s, "gem2"):
		for k in [-1.0, 1.0]:
			_micro(_gem(w, s, Vector3(k * 0.035, 1.34, 0), 0.01, 0.02, Vector3(0, 0, 90)))
	if int(_sil(s, "pommel")) >= 1:
		# contrapeso no pé da haste
		part(w, cyl(0.026, 0.02, 0.05, 8), mat(_c(s, "trim")), Vector3(0, -0.41, 0))
		if int(_sil(s, "pommel")) >= 2:
			part(w, cyl(0.0, 0.02, 0.07, 6), mat(_c(s, "metal_dark")), Vector3(0, -0.47, 0), Vector3.ONE, Vector3(180, 0, 0))
	_crest(w, s, Vector3(0.036, 1.25, 0), 0.04)

static func _bow(w: Node3D, s: Dictionary) -> void:
	# arco em arco de círculo com segmentos; o punho fica no meio da madeira (origem) e a corda passa 11 cm atrás,
	# do lado do arqueiro (−Z); o tiro sai para +Z. As pontas ficam sempre em ±0,54 (a corda da mão as usa).
	var Wd := _sil(s, "wid")
	var heavy := _has(s, "heavy")
	var limbs := 9
	# da faixa 13 em diante os braços levam lâminas de metal laminadas na madeira: a cor do braço muda por faixa
	var limb_col: Color = _c(s, "wood")
	if int(s.get("tier", 1)) >= 13:
		limb_col = limb_col.lerp(_c(s, "metal"), 0.45)
	for i in limbs:
		var t := (float(i) / (limbs - 1)) * 2.0 - 1.0
		var y := t * 0.52
		var z := (1.0 - t * t) * 0.11 - 0.11
		var ang := atan2(-t * 0.22, 0.52)  # tangente do arco: dz/dt sobre dy/dt
		var r := 0.014 * (0.85 + 0.15 * Wd) * (1.0 - absf(t) * 0.25)
		part(w, cyl(r, r * 1.28, 0.13, 8), mat(limb_col), Vector3(0, y, z), Vector3.ONE, Vector3(rad_to_deg(ang), 0, 0))
		# chapas nos braços (perfil pesado) e serrilha nas costas (faixa 17)
		if heavy and absf(t) > 0.2 and absf(t) < 0.9:
			part(w, box(Vector3(0.03, 0.1, 0.012)), mat(_c(s, "metal")), Vector3(0, y, z + 0.016), Vector3.ONE, Vector3(rad_to_deg(ang), 0, 0))
		elif _has(s, "serrated") and absf(t) > 0.3 and absf(t) < 0.9:
			_edge(part(w, cyl(0.0, 0.008, 0.03, 4), mat(_c(s, "metal")), Vector3(0, y, z + 0.022), Vector3.ONE, Vector3(rad_to_deg(ang) + 70.0 * signf(t), 0, 0)))
	# anéis de amarração nos braços
	for i in int(_sil(s, "rings")) * 2:
		var t2 := (0.3 + 0.2 * (i / 2)) * (1.0 if i % 2 == 0 else -1.0)
		part(w, torus(0.012, 0.02, 10), mat(_c(s, "trim")), Vector3(0, t2 * 0.52, (1.0 - t2 * t2) * 0.11 - 0.11), Vector3.ONE, Vector3(rad_to_deg(atan2(-t2 * 0.22, 0.52)), 0, 0))
	var acc: Color = s.get("accent", _c(s, "trim"))
	for k in [-1.0, 1.0]:
		var tip := Vector3(0, k * 0.54, -0.11)
		if int(_sil(s, "pommel")) == 0:
			part(w, sphere(0.018), mat(acc if s.has("accent") else _c(s, "wrap")), tip)
		else:
			_edge(part(w, cyl(0.012, 0.02, 0.05, 8), mat(_c(s, "metal")), tip, Vector3.ONE, Vector3(0 if k > 0 else 180, 0, 0)))
		if int(_sil(s, "guard")) >= 2:
			# pontas recurvas: um gancho curto para fora (+Z)
			var curl := PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.03, 0.0), Vector2(0.065, 0.05), Vector2(0.05, 0.075), Vector2(0.02, 0.03)])
			part(w, extrude(_flip(curl, 1.0, k), 0.012), mat(_c(s, "metal_dark")), tip + Vector3(0, k * 0.015, 0), Vector3.ONE, Vector3(0, -90, 0))
		if _has(s, "winged"):
			_wings(w, s, tip + Vector3(0, -k * 0.03, 0.0), 0.07, 0.0 if k > 0 else 180.0)
	grip(w, 0.022, -0.06, 0.06, 3, _c(s, "leather"), _c(s, "wrap"))
	if _has(s, "collar"):
		for k in [-1.0, 1.0]:
			part(w, cyl(0.026, 0.026, 0.02, 10), mat(_c(s, "trim")), Vector3(0, k * 0.07, 0))
	if _has(s, "gem2"):
		_micro(_gem(w, s, Vector3(0, 0, 0.027), 0.013, 0.026, Vector3(90, 0, 0)))
	if int(_sil(s, "spikes")) >= 2:
		# lâmina no dorso do punho (para o lado do tiro)
		var fin := PackedVector2Array([Vector2(0.0, -0.08), Vector2(0.03, -0.05), Vector2(0.04, 0.0), Vector2(0.03, 0.05), Vector2(0.0, 0.08)])
		_edge(blade(w, fin, 0.01, _c(s, "edge"), Vector3(0, 0, 0.02)))
	_crest(w, s, Vector3(0.024, 0.0, 0.0), 0.04)
	var string := part(w, cyl(0.003, 0.003, 1.06, 4), mat(Color("#efe6d2"), false), Vector3(0, 0, -0.115))
	string.set_meta("keep", true)

static func _sword(w: Node3D, s: Dictionary) -> void:
	var two := str(s["family"]) == "sword_2h"
	var big := 1.3 if two else 1.0
	var L := _sil(s, "len")
	var Wd := _sil(s, "wid")
	var gd := int(_sil(s, "guard"))
	var heavy := _has(s, "heavy")
	grip(w, 0.02, -0.11 * big, 0.06, 3, _c(s, "leather"), _c(s, "wrap"))
	_pommel(w, s, -0.13 * big, 0.03)
	if _has(s, "cord"):
		for i in 2:
			part(w, torus(0.019, 0.026, 10), mat(_c(s, "wrap")), Vector3(0, 0.035 - i * 0.03, 0), Vector3(1, 1.3, 1))
	if _has(s, "collar"):
		part(w, cyl(0.026, 0.024, 0.025, 10), mat(_c(s, "trim")), Vector3(0, 0.055, 0))
	var trim: Color = s.get("accent", _c(s, "trim"))
	var gy := 0.08
	match gd:
		0:
			part(w, box(Vector3(0.034, 0.026, 0.2)), mat(_c(s, "metal_dark")), Vector3(0, gy, 0))
		1:
			var guard := PackedVector2Array([Vector2(-0.13, -0.01), Vector2(-0.1, -0.025), Vector2(0.1, -0.025), Vector2(0.13, -0.01), Vector2(0.11, 0.02), Vector2(0.03, 0.02), Vector2(0.0, 0.045), Vector2(-0.03, 0.02), Vector2(-0.11, 0.02)])
			part(w, extrude(guard, 0.04), mat(trim, true, Color(0, 0, 0), 0.004), Vector3(0, gy, 0), Vector3.ONE, Vector3(0, 90, 0))
		2:
			# quillons curvos para a ponta e o filete gravado
			var guard2 := PackedVector2Array([Vector2(-0.17, 0.05), Vector2(-0.15, -0.005), Vector2(-0.1, -0.028), Vector2(0.1, -0.028), Vector2(0.15, -0.005), Vector2(0.17, 0.05), Vector2(0.135, 0.02), Vector2(0.03, 0.022), Vector2(0.0, 0.055), Vector2(-0.03, 0.022), Vector2(-0.135, 0.02)])
			part(w, extrude(guard2, 0.042), mat(trim, true, Color(0, 0, 0), 0.004), Vector3(0, gy, 0), Vector3.ONE, Vector3(0, 90, 0))
			for k in [-1.0, 1.0]:
				_micro(part(w, box(Vector3(0.004, 0.008, 0.2)), mat(_c(s, "trim2"), false), Vector3(k * 0.022, gy, 0)))
		3:
			var guard3 := PackedVector2Array([Vector2(-0.16, -0.035), Vector2(0.16, -0.035), Vector2(0.18, 0.015), Vector2(0.09, 0.045), Vector2(-0.09, 0.045), Vector2(-0.18, 0.015)])
			part(w, extrude(guard3, 0.055), mat(_c(s, "metal_dark"), true, Color(0, 0, 0), 0.004), Vector3(0, gy, 0), Vector3.ONE, Vector3(0, 90, 0))
			part(w, box(Vector3(0.06, 0.02, 0.24)), mat(trim), Vector3(0, gy + 0.008, 0))
		_:
			part(w, box(Vector3(0.042, 0.03, 0.12)), mat(trim), Vector3(0, gy, 0))
			_wings(w, s, Vector3(0, gy - 0.02, 0), 0.13, 0.0)
	_rivets(w, s, [Vector2(-0.06, gy), Vector2(0.06, gy)], 0.023 if gd < 3 else 0.03)
	var bw := 0.028 * Wd
	var bl := 0.62 * big * L
	var tip := 0.1 * big * L
	var prof: PackedVector2Array
	if heavy:
		# perfil pesado: largo, com a ponta cortada em ângulo
		prof = PackedVector2Array([Vector2(-bw * 1.05, 0.0), Vector2(bw * 1.05, 0.0), Vector2(bw * 1.12, bl * 0.9), Vector2(bw * 0.15, bl + tip * 0.7), Vector2(-bw * 1.12, bl * 0.8)])
	elif _has(s, "serrated"):
		prof = PackedVector2Array([Vector2(-bw, 0.0), Vector2(bw, 0.0)])
		prof.append_array(_teeth(Vector2(bw, 0.06), Vector2(bw * 0.97, bl * 0.45), 5, -0.012, Vector2(1, 0)))
		prof.append_array([Vector2(bw * 0.93, bl), Vector2(0.0, bl + tip), Vector2(-bw * 0.93, bl)])
		var back := _teeth(Vector2(-bw * 0.97, bl * 0.45), Vector2(-bw, 0.06), 5, -0.012, Vector2(-1, 0))
		prof.append_array(back)
	else:
		prof = PackedVector2Array([Vector2(-bw, 0.0), Vector2(bw, 0.0), Vector2(bw * 0.93, bl), Vector2(0.0, bl + tip), Vector2(-bw * 0.93, bl)])
	_edge(part(w, extrude(prof, 0.012), mat(_c(s, "edge"), true, Color(0, 0, 0), 0.004), Vector3(0, 0.1, 0), Vector3.ONE, Vector3(0, 90, 0)))
	var core := PackedVector2Array([Vector2(-bw * 0.62, 0.0), Vector2(bw * 0.62, 0.0), Vector2(bw * 0.58, bl * 0.97), Vector2(0.0, bl + tip * 0.55), Vector2(-bw * 0.58, bl * 0.97)])
	if heavy:
		core = _scaled(prof, 0.7, 0.96)
	part(w, extrude(core, 0.016), mat(_c(s, "metal"), true, Color(0, 0, 0), 0.004), Vector3(0, 0.1, 0), Vector3.ONE, Vector3(0, 90, 0))
	if _has(s, "fuller"):
		part(w, box(Vector3(0.019, 0.5 * big * L, bw * 0.34)), mat(_c(s, "metal_dark"), false), Vector3(0, 0.1 + 0.28 * big * L, 0))
	else:
		part(w, box(Vector3(0.013, 0.5 * big, 0.012)), mat(_c(s, "metal_dark"), false), Vector3(0, 0.1 + 0.28 * big, 0))
	if int(_sil(s, "spikes")) >= 1:
		# ganchos de aparar na base da lâmina (um par; dois nas faixas altas)
		for j in mini(2, int(_sil(s, "spikes"))):
			var hook := PackedVector2Array([Vector2(bw * 0.9, 0.0), Vector2(bw + 0.03, 0.012), Vector2(bw + 0.034, 0.04), Vector2(bw * 0.9, 0.028)])
			for k in [1.0, -1.0]:
				var hp := _flip(hook, k, 1.0)
				part(w, extrude(hp, 0.014), mat(_c(s, "metal_dark"), true, Color(0, 0, 0), 0.004), Vector3(0, 0.1 + 0.015 + j * 0.06, 0), Vector3.ONE, Vector3(0, 90, 0))
	# gema da guarda (vidro turvo na faixa 1), dos dois lados da guarda
	for k in [-1.0, 1.0]:
		_gem(w, s, Vector3(k * (0.024 if gd < 3 else 0.03), gy + 0.004, 0), 0.016, 0.034, Vector3(0, 0, 90))
	_crest(w, s, Vector3(0.026, gy - 0.025, 0), 0.04)

static func _javelin(w: Node3D, s: Dictionary) -> void:
	var L := _sil(s, "len")
	var Wd := _sil(s, "wid")
	var heavy := _has(s, "heavy")
	part(w, cyl(0.014, 0.016, 1.15, 8), mat(_c(s, "wood")), Vector3(0, 0.32, 0))
	grip(w, 0.016, 0.22, 0.42, 3, _c(s, "leather"), _c(s, "wrap"))  # ponto de equilíbrio, onde a mão segura
	var head := PackedVector2Array([Vector2(-0.018, 0.0), Vector2(0.018, 0.0), Vector2(0.04, 0.05), Vector2(0.016, 0.06), Vector2(0.0, 0.2), Vector2(-0.016, 0.06), Vector2(-0.04, 0.05)])
	if heavy:
		head = PackedVector2Array([Vector2(-0.02, 0.0), Vector2(0.02, 0.0), Vector2(0.045, 0.03), Vector2(0.03, 0.14), Vector2(0.0, 0.22), Vector2(-0.03, 0.14), Vector2(-0.045, 0.03)])
	elif int(_sil(s, "spikes")) >= 1:
		# farpas
		head = PackedVector2Array([Vector2(-0.018, 0.0), Vector2(0.018, 0.0), Vector2(0.05, 0.02), Vector2(0.02, 0.06), Vector2(0.036, 0.09), Vector2(0.012, 0.1), Vector2(0.0, 0.21), Vector2(-0.012, 0.1), Vector2(-0.036, 0.09), Vector2(-0.02, 0.06), Vector2(-0.05, 0.02)])
	head = _scaled(head, Wd, L)
	_edge(part(w, extrude(head, 0.01), mat(_c(s, "edge"), true, Color(0, 0, 0), 0.004), Vector3(0, 0.89, 0)))
	part(w, extrude(_scaled(head, 0.5, 0.8), 0.015), mat(_c(s, "metal"), true, Color(0, 0, 0), 0.004), Vector3(0, 0.89, 0))
	_binding(w, s, 0.875, 0.015, -1.0)
	var fl: Color = _c(s, "cloth") if int(s.get("tier", 1)) >= 5 else Color("#e8e2d6")
	for k in [-1, 1]:
		part(w, box(Vector3(0.0, 0.07, 0.04)), mat(fl), Vector3(0.0, -0.18, 0.0), Vector3(1, 1, 1), Vector3(0, 45 * k, 0))
	if int(_sil(s, "rings")) >= 2:
		part(w, box(Vector3(0.0, 0.05, 0.034)), mat(_c(s, "trim")), Vector3(0.0, -0.12, 0.0), Vector3(1, 1, 1), Vector3(0, 0, 0))
		part(w, box(Vector3(0.0, 0.05, 0.034)), mat(_c(s, "trim")), Vector3(0.0, -0.12, 0.0), Vector3(1, 1, 1), Vector3(0, 90, 0))
	if _has(s, "gem2"):
		_micro(_gem(w, s, Vector3(0.0, 0.32, 0.018), 0.01, 0.02, Vector3(90, 0, 0)))
	if _has(s, "winged"):
		_wings(w, s, Vector3(0, 0.86, 0), 0.07, 0.0)

## Varinha, cetro e cajado: a pedra do topo sempre brilha um pouco (são as armas da magia).
static func _wand(w: Node3D, s: Dictionary) -> void:
	var L := _sil(s, "len")
	var top := -0.07 + 0.38 * L
	part(w, cyl(0.014, 0.02, 0.38 * L, 8), mat(_c(s, "wood")), Vector3(0, -0.07 + 0.19 * L, 0))
	grip(w, 0.02, -0.06, 0.06, 2, _c(s, "leather"), _c(s, "wrap"))
	if _has(s, "copper"):
		for i in 3:
			part(w, torus(0.014, 0.022, 10), mat(Color("#c8763a")), Vector3(0, 0.1 + i * 0.05 * L, 0), Vector3.ONE, Vector3(18, 0, 0 if i % 2 == 0 else 25))
	_binding(w, s, 0.075, 0.017)
	var ring := _edge(part(w, torus(0.03, 0.04), mat(_c(s, "trim")), Vector3(0, top - 0.06, 0), Vector3.ONE, Vector3(90, 0, 0)))
	ring.scale = Vector3.ONE * (0.9 + 0.1 * _sil(s, "wid"))
	var spk := int(_sil(s, "spikes"))
	for i in spk:
		var a := TAU * i / maxf(1, spk)
		part(w, cyl(0.0, 0.008, 0.06, 5), mat(_c(s, "trim")), Vector3(cos(a) * 0.03, top - 0.03, sin(a) * 0.03), Vector3.ONE, Vector3(-20 * sin(a), 0, 20 * cos(a)))
	if _has(s, "basalt"):
		for i in 3:
			var a2 := TAU * i / 3.0
			part(w, crystal(0.022, 0.05), mat(Color("#2e2a2c")), Vector3(cos(a2) * 0.028, top - 0.025, sin(a2) * 0.028), Vector3.ONE, Vector3(25 * sin(a2), 0, -25 * cos(a2)))
		_gem(w, s, Vector3(0, top - 0.02, 0), 0.03, 0.09, Vector3.ZERO, "ember", 1.0)
	else:
		_gem(w, s, Vector3(0, top - 0.02, 0), 0.035, 0.11, Vector3.ZERO, "gem", 0.6)
	if _has(s, "gem2"):
		_micro(_gem(w, s, Vector3(0, 0.07, 0.022), 0.009, 0.018, Vector3(90, 0, 0)))
	if _has(s, "winged"):
		_wings(w, s, Vector3(0, top - 0.07, 0), 0.07, 0.0)
	_crest(w, s, Vector3(0.02, 0.1, 0), 0.03)

static func _scepter(w: Node3D, s: Dictionary) -> void:
	var L := _sil(s, "len")
	var Wd := _sil(s, "wid")
	var hy := 0.36 * L
	part(w, cyl(0.016, 0.02, 0.46 * L, 8), mat(_c(s, "wood").lerp(Color("#e8dcc0"), 0.5)), Vector3(0, -0.07 + 0.23 * L, 0))
	grip(w, 0.021, -0.07, 0.06, 2, _c(s, "leather"), _c(s, "wrap"))
	_binding(w, s, 0.08, 0.018)
	var acc: Color = s.get("accent", _c(s, "trim"))
	var dirs := [[1.0, 0.0], [-1.0, 0.0]]
	if int(_sil(s, "spikes")) >= 1:
		dirs.append_array([[1.0, 90.0], [-1.0, 90.0]])
	for d in dirs:
		var wing := PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.09, 0.04), Vector2(0.12, 0.12), Vector2(0.07, 0.09), Vector2(0.02, 0.06)])
		if _has(s, "heavy"):
			wing = PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.1, 0.02), Vector2(0.12, 0.1), Vector2(0.06, 0.12), Vector2(0.02, 0.07)])
		part(w, extrude(_scaled(wing, Wd, Wd), 0.01), mat(acc, true, Color(0, 0, 0), 0.004), Vector3(0, hy, 0), Vector3(d[0], 1, 1), Vector3(0, d[1], 0))
	if _has(s, "basalt"):
		for i in 4:
			var a2 := TAU * i / 4.0
			part(w, crystal(0.02, 0.045), mat(Color("#2e2a2c")), Vector3(cos(a2) * 0.03, hy + 0.05, sin(a2) * 0.03))
	_edge(part(w, torus(0.035, 0.045), mat(_c(s, "trim")), Vector3(0, hy + 0.06, 0)))
	_gem(w, s, Vector3(0, hy + 0.09, 0), 0.04 * (0.9 + 0.1 * Wd), 0.1, Vector3.ZERO, "ember" if _has(s, "basalt") else "gem", 0.6)
	if _has(s, "gem2"):
		for k in [-1.0, 1.0]:
			_micro(_gem(w, s, Vector3(k * 0.02, 0.1, 0), 0.009, 0.018, Vector3(0, 0, 90)))
	if _has(s, "winged"):
		_wings(w, s, Vector3(0, hy + 0.02, 0), 0.09, 0.0)
	_crest(w, s, Vector3(0.022, 0.15, 0), 0.035)

static func _staff(w: Node3D, s: Dictionary) -> void:
	var L := _sil(s, "len")
	var Wd := _sil(s, "wid")
	var heavy := _has(s, "heavy")
	var top := 1.24 + 0.1 * (L - 1.0) * 2.0
	part(w, cyl(0.022, 0.028, 1.55 + (top - 1.24), 8), mat(_c(s, "wood")), Vector3(0, 0.38 + (top - 1.24) * 0.5, 0))
	grip(w, 0.026, 0.42, 0.78, 4, _c(s, "leather"), _c(s, "wrap"))  # altura das mãos: apoiado, em guarda e carregando
	var ring_y := [0.55, 0.8, 1.05, 0.3, 0.18, 1.12]
	for i in 3 + int(_sil(s, "rings")):
		part(w, cyl(0.03, 0.03, 0.025, 8), mat(_c(s, "trim")), Vector3(0, ring_y[i], 0))
	if _has(s, "copper"):
		for i in 3:
			part(w, torus(0.024, 0.034, 10), mat(Color("#c8763a")), Vector3(0, top - 0.42 + i * 0.07, 0), Vector3.ONE, Vector3(15, 0, 0 if i % 2 == 0 else 22))
	var rr := 0.075 * (0.9 + 0.2 * Wd)
	_edge(part(w, torus(rr * 0.93, rr * 1.13), mat(_c(s, "trim")), Vector3(0, top, 0), Vector3.ONE, Vector3(90, 0, 0)))
	var dirs := [[1.0, 0.0], [-1.0, 0.0]]
	if int(_sil(s, "spikes")) >= 2:
		dirs.append_array([[1.0, 90.0], [-1.0, 90.0]])
	for d in dirs:
		var prong := PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.03, 0.0), Vector2(0.09, 0.12), Vector2(0.06, 0.22), Vector2(0.04, 0.12)])
		if heavy:
			prong = PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.04, 0.0), Vector2(0.11, 0.1), Vector2(0.08, 0.24), Vector2(0.05, 0.11)])
		part(w, extrude(_scaled(prong, Wd, 1.0), 0.015), mat(_c(s, "trim") if not _has(s, "basalt") else Color("#2e2a2c"), true, Color(0, 0, 0), 0.004), Vector3(0, top - 0.12, 0), Vector3(d[0], 1, 1), Vector3(0, d[1], 0))
	if _has(s, "basalt"):
		for i in 5:
			var a2 := TAU * i / 5.0
			part(w, crystal(0.03, 0.07), mat(Color("#2e2a2c")), Vector3(cos(a2) * 0.045, top - 0.05, sin(a2) * 0.045), Vector3.ONE, Vector3(20 * sin(a2), 0, -20 * cos(a2)))
		_gem(w, s, Vector3(0, top + 0.02, 0), 0.055, 0.16, Vector3.ZERO, "ember", 1.0)
	else:
		_gem(w, s, Vector3(0, top + 0.02, 0), 0.06 * (0.9 + 0.1 * Wd), 0.18, Vector3.ZERO, "gem", 0.6)
	_binding(w, s, top - 0.13, 0.024, -1.0)
	if _has(s, "gem2"):
		for k in [-1.0, 1.0]:
			_micro(_gem(w, s, Vector3(k * 0.028, top - 0.2, 0), 0.011, 0.022, Vector3(0, 0, 90)))
	if _has(s, "winged"):
		_wings(w, s, Vector3(0, top - 0.06, 0), 0.13, 0.0)
		# halo do sol nascente atrás da pedra
		part(w, torus(rr * 1.35, rr * 1.48, 24), mat(_c(s, "trim2")), Vector3(0, top + 0.02, -0.01), Vector3.ONE, Vector3(90, 0, 0))
	if int(_sil(s, "pommel")) >= 1:
		part(w, cyl(0.03, 0.024, 0.05, 8), mat(_c(s, "trim")), Vector3(0, -0.37, 0))
	_crest(w, s, Vector3(0.03, top - 0.3, 0), 0.045)

# ---------------- únicas do Custódio e peças com detalhe próprio ----------------
## Disco solar: miolo de ouro, aro claro e raios; no plano YZ (de frente para ±X).
static func _sun_disc(w: Node3D, s: Dictionary, pos: Vector3, r: float, rays := 8) -> void:
	part(w, cyl(r, r, 0.012, 16), mat(_c(s, "trim")), pos, Vector3.ONE, Vector3(0, 0, 90))
	part(w, torus(r * 0.82, r * 1.02, 20), mat(_c(s, "metal")), pos, Vector3.ONE, Vector3(0, 0, 90))
	for i in rays:
		var a := TAU * i / rays
		part(w, cyl(0.0, r * 0.18, r * 0.55, 4), mat(_c(s, "trim")), pos + Vector3(0, cos(a), sin(a)) * r * 1.22, Vector3(0.35, 1, 1), Vector3(rad_to_deg(a), 0, 0))
	_gem(w, s, pos, r * 0.38, r * 0.5, Vector3(0, 0, 90), "ember", 1.0)

## Engrenagem de eclusa (plano YZ).
static func _gear_wheel(w: Node3D, s: Dictionary, pos: Vector3, r: float, teeth := 8, color_key := "trim") -> void:
	part(w, cyl(r, r, 0.018, 14), mat(_c(s, color_key)), pos, Vector3.ONE, Vector3(0, 0, 90))
	for i in teeth:
		var a := TAU * i / teeth
		part(w, box(Vector3(0.018, r * 0.3, r * 0.28)), mat(_c(s, color_key)), pos + Vector3(0, cos(a), sin(a)) * r * 1.08, Vector3.ONE, Vector3(rad_to_deg(a), 0, 0))
	part(w, cyl(r * 0.3, r * 0.3, 0.026, 8), mat(_c(s, "metal_dark")), pos, Vector3.ONE, Vector3(0, 0, 90))

## Filete âmbar que brilha (linha fina no plano do gume).
static func _amber_line(w: Node3D, s: Dictionary, a: Vector3, b: Vector3, thick := 0.006, width := 0.008) -> void:
	var mid := (a + b) * 0.5
	var d := b - a
	var mi := part(w, box(Vector3(thick, d.length(), width)), mat(_c(s, "ember"), false, _c(s, "ember")), mid)
	mi.rotation = Vector3(atan2(d.z, d.y), 0, 0)

static func _u_sun_sword(w: Node3D, s: Dictionary) -> void:
	grip(w, 0.02, -0.11, 0.06, 3, _c(s, "leather"), _c(s, "trim"))
	_pommel(w, s, -0.13, 0.032)
	var bw := 0.032
	var bl := 0.7
	var prof := PackedVector2Array([Vector2(-bw, 0.0), Vector2(bw, 0.0), Vector2(bw * 1.1, bl * 0.5), Vector2(bw * 0.9, bl), Vector2(0.0, bl + 0.12), Vector2(-bw * 0.9, bl), Vector2(-bw * 1.1, bl * 0.5)])
	_edge(part(w, extrude(prof, 0.012), mat(_c(s, "edge"), true, Color(0, 0, 0), 0.004), Vector3(0, 0.1, 0), Vector3.ONE, Vector3(0, 90, 0)))
	part(w, extrude(_scaled(prof, 0.6, 0.95), 0.016), mat(_c(s, "metal"), true, Color(0, 0, 0), 0.004), Vector3(0, 0.1, 0), Vector3.ONE, Vector3(0, 90, 0))
	for k in [-1.0, 1.0]:
		_amber_line(w, s, Vector3(k * 0.009, 0.16, 0), Vector3(k * 0.009, 0.72, 0))
	# guarda: o disco solar entre dois braços curvos
	var arm := PackedVector2Array([Vector2(0.0, -0.02), Vector2(0.15, 0.0), Vector2(0.19, 0.06), Vector2(0.14, 0.025), Vector2(0.0, 0.02)])
	for k in [-1.0, 1.0]:
		var p := _flip(arm, k, 1.0)
		part(w, extrude(p, 0.03), mat(_c(s, "trim")), Vector3(0, 0.08, 0), Vector3.ONE, Vector3(0, 90, 0))
	_sun_disc(w, s, Vector3(0, 0.09, 0), 0.05, 10)

static func _u_oath_blade(w: Node3D, s: Dictionary) -> void:
	grip(w, 0.022, -0.16, 0.06, 4, _c(s, "leather"), _c(s, "trim"))
	_pommel(w, s, -0.18, 0.036)
	var bw := 0.05
	var bl := 0.88
	var prof := PackedVector2Array([Vector2(-bw, 0.0), Vector2(bw, 0.0), Vector2(bw, bl * 0.85), Vector2(bw * 0.4, bl + 0.04), Vector2(0.0, bl + 0.1), Vector2(-bw * 0.4, bl + 0.04), Vector2(-bw, bl * 0.85)])
	_edge(part(w, extrude(prof, 0.014), mat(_c(s, "edge"), true, Color(0, 0, 0), 0.004), Vector3(0, 0.1, 0), Vector3.ONE, Vector3(0, 90, 0)))
	part(w, extrude(_scaled(prof, 0.68, 0.94), 0.019), mat(_c(s, "metal"), true, Color(0, 0, 0), 0.004), Vector3(0, 0.1, 0), Vector3.ONE, Vector3(0, 90, 0))
	# runas âmbar ao longo da lâmina, nos dois lados
	for i in 7:
		var y := 0.2 + i * 0.1
		for k in [-1.0, 1.0]:
			var r := part(w, box(Vector3(0.004, 0.035, 0.014 if i % 2 == 0 else 0.022)), mat(_c(s, "ember"), false, _c(s, "ember")), Vector3(k * 0.0105, y, 0.0))
			r.rotation_degrees.x = 25.0 if i % 3 == 0 else (-20.0 if i % 3 == 1 else 0.0)
	var guard := PackedVector2Array([Vector2(-0.2, -0.01), Vector2(-0.16, -0.035), Vector2(0.16, -0.035), Vector2(0.2, -0.01), Vector2(0.22, 0.04), Vector2(0.15, 0.025), Vector2(0.0, 0.05), Vector2(-0.15, 0.025), Vector2(-0.22, 0.04)])
	part(w, extrude(guard, 0.05), mat(_c(s, "trim")), Vector3(0, 0.08, 0), Vector3.ONE, Vector3(0, 90, 0))
	_sun_disc(w, s, Vector3(0, 0.08, 0), 0.04, 8)

static func _u_split_axe(w: Node3D, s: Dictionary) -> void:
	part(w, cyl(0.02, 0.024, 0.78, 10), mat(_c(s, "wood")), Vector3(0, 0.26, 0))
	grip(w, 0.022, -0.1, 0.12, 4, _c(s, "leather"), _c(s, "trim"))
	_pommel(w, s, -0.13, 0.03)
	var prof := _axe_profile(0.21, 0.15, 0.05, false, false)
	# a lâmina partida em duas, com a fenda âmbar no meio
	var top := PackedVector2Array()
	var bot := PackedVector2Array()
	for p in prof:
		if p.y >= 0.0:
			top.append(p + Vector2(0, 0.012))
		if p.y <= 0.0:
			bot.append(p - Vector2(0, 0.012))
	top.insert(0, Vector2(0.0, 0.012))
	top.insert(1, Vector2(0.2, 0.012))
	bot.append(Vector2(0.2, -0.012))
	bot.append(Vector2(0.0, -0.012))
	for half in [top, bot]:
		_edge(blade(w, half, 0.018, _c(s, "edge"), Vector3(0, 0.58, 0.015)))
		blade(w, _scaled(half, 0.72, 0.8), 0.023, _c(s, "metal"), Vector3(0, 0.58, 0.015))
	var mi := blade(w, PackedVector2Array([Vector2(0.0, -0.012), Vector2(0.2, -0.004), Vector2(0.2, 0.004), Vector2(0.0, 0.012)]), 0.012, _c(s, "ember"), Vector3(0, 0.58, 0.015))
	mi.material_override = mat(_c(s, "ember"), false, _c(s, "ember"))
	part(w, box(Vector3(0.055, 0.13, 0.055)), mat(_c(s, "metal_dark")), Vector3(0, 0.58, 0))
	_sun_disc(w, s, Vector3(0, 0.58, -0.05), 0.045, 8)
	part(w, cyl(0.0, 0.03, 0.1, 6), mat(_c(s, "trim")), Vector3(0, 0.695, 0))
	_binding(w, s, 0.495, 0.022, -1.0)

static func _u_lock_axe(w: Node3D, s: Dictionary) -> void:
	var big := 1.3
	part(w, cyl(0.02 * big, 0.024 * big, 0.78 * big, 10), mat(_c(s, "wood")), Vector3(0, 0.26 * big, 0))
	grip(w, 0.022 * big, -0.1 * big, 0.12 * big, 4, _c(s, "leather"), _c(s, "trim"))
	_pommel(w, s, -0.13 * big, 0.03 * big)
	var hy := 0.58 * big
	# folhas de comporta: lâminas retas, largas, com as travessas da eclusa
	var leaf := PackedVector2Array([Vector2(0.0, -0.06), Vector2(0.07, -0.1), Vector2(0.24, -0.2), Vector2(0.26, 0.2), Vector2(0.07, 0.1), Vector2(0.0, 0.06)])
	for k in [1.0, -1.0]:
		_two_tone(w, s, leaf, 0.02, Vector3(0, hy, 0.02 * k), 0.78, 0.8, k)
		for yy in [-0.07, 0.0, 0.07]:
			var bar := PackedVector2Array([Vector2(0.05, yy - 0.008), Vector2(0.2, yy - 0.01), Vector2(0.2, yy + 0.01), Vector2(0.05, yy + 0.008)])
			blade(w, bar, 0.03, _c(s, "trim"), Vector3(0, hy, 0.02 * k), k)
		var line := PackedVector2Array([Vector2(0.22, -0.17), Vector2(0.235, -0.17), Vector2(0.235, 0.17), Vector2(0.22, 0.17)])
		var am := blade(w, line, 0.031, _c(s, "ember"), Vector3(0, hy, 0.02 * k), k)
		am.material_override = mat(_c(s, "ember"), false, _c(s, "ember"))
	part(w, box(Vector3(0.07, 0.16, 0.07)), mat(_c(s, "metal_dark")), Vector3(0, hy, 0))
	_gear_wheel(w, s, Vector3(0.04, hy, 0), 0.05, 10)
	_gear_wheel(w, s, Vector3(-0.04, hy, 0), 0.05, 10)
	part(w, cyl(0.0, 0.035, 0.12, 6), mat(_c(s, "trim")), Vector3(0, hy + 0.14, 0))
	_binding(w, s, hy - 0.1, 0.028, -1.0)

static func _u_gate_hammer(w: Node3D, s: Dictionary) -> void:
	part(w, cyl(0.02, 0.024, 0.66, 10), mat(_c(s, "wood")), Vector3(0, 0.22, 0))
	grip(w, 0.022, -0.1, 0.12, 4, _c(s, "leather"), _c(s, "trim"))
	_pommel(w, s, -0.13, 0.03)
	var hy := 0.56
	# bloco da comporta selada: duas metades com a costura âmbar e engrenagens nas faces
	part(w, box(Vector3(0.13, 0.14, 0.3)), mat(_c(s, "metal")), Vector3(0, hy, 0))
	for z in [-1.0, 1.0]:
		_edge(part(w, box(Vector3(0.15, 0.16, 0.03)), mat(_c(s, "edge")), Vector3(0, hy, z * 0.15)))
		_gear_wheel(w, s, Vector3(z * 0.072, hy, 0.0), 0.05, 8)
	for k in [-1.0, 1.0]:
		var seam := part(w, box(Vector3(0.004, 0.15, 0.008)), mat(_c(s, "ember"), false, _c(s, "ember")), Vector3(k * 0.066, hy, 0))
		seam.rotation_degrees.x = 0.0
		part(w, box(Vector3(0.006, 0.02, 0.26)), mat(_c(s, "trim")), Vector3(k * 0.066, hy + 0.05, 0))
		part(w, box(Vector3(0.006, 0.02, 0.26)), mat(_c(s, "trim")), Vector3(k * 0.066, hy - 0.05, 0))
	_sun_disc(w, s, Vector3(0, hy + 0.1, 0), 0.04, 8)
	_binding(w, s, hy - 0.09, 0.022, -1.0)

static func _u_gate_claw(w: Node3D, s: Dictionary) -> void:
	part(w, box(Vector3(0.11, 0.11, 0.13)), mat(_c(s, "metal")), Vector3(0, 0.02, 0.02))
	part(w, box(Vector3(0.115, 0.03, 0.135)), mat(_c(s, "trim")), Vector3(0, 0.065, 0.02))
	# garras de comporta: placas retas com as frestas da eclusa e a ponta em bisel
	for i in 3:
		var plate := PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.035, 0.0), Vector2(0.045, 0.22), Vector2(0.02, 0.29), Vector2(0.0, 0.24)])
		var x := -0.038 + i * 0.038
		var b := _edge(blade(w, plate, 0.012, _c(s, "edge"), Vector3(x, 0.07, 0.04)))
		b.rotation_degrees.x = -8.0
		var c := blade(w, _scaled(plate, 0.6, 0.85), 0.016, _c(s, "metal"), Vector3(x, 0.07, 0.04))
		c.rotation_degrees.x = -8.0
		for j in 2:
			var slot := part(w, box(Vector3(0.018, 0.012, 0.018)), mat(_c(s, "ember"), false, _c(s, "ember")), Vector3(x, 0.07 + 0.08 + j * 0.06, 0.04 + 0.01 + (0.08 + j * 0.06) * tan(deg_to_rad(8.0))))
			slot.rotation_degrees.x = -8.0
	_gear_wheel(w, s, Vector3(0.058, 0.02, 0.02), 0.035, 8)
	_gear_wheel(w, s, Vector3(-0.058, 0.02, 0.02), 0.035, 8)

static func _u_chamber_pike(w: Node3D, s: Dictionary) -> void:
	part(w, cyl(0.02, 0.022, 1.75, 10), mat(_c(s, "wood")), Vector3(0, 0.45, 0))
	grip(w, 0.022, -0.05, 0.25, 5, _c(s, "leather"), _c(s, "trim"))
	grip(w, 0.022, 0.52, 0.74, 3, _c(s, "leather"), _c(s, "trim"))
	# câmara fechada: um anel em gaiola com o cristal âmbar dentro, abaixo da ponta longa
	for i in 4:
		var a := TAU * i / 4.0
		part(w, box(Vector3(0.008, 0.12, 0.008)), mat(_c(s, "trim")), Vector3(cos(a) * 0.045, 1.33, sin(a) * 0.045))
	part(w, torus(0.04, 0.052, 16), mat(_c(s, "trim")), Vector3(0, 1.27, 0))
	part(w, torus(0.04, 0.052, 16), mat(_c(s, "trim")), Vector3(0, 1.39, 0))
	_gem(w, s, Vector3(0, 1.33, 0), 0.03, 0.09, Vector3.ZERO, "ember", 1.0)
	var head := PackedVector2Array([Vector2(-0.024, 0.0), Vector2(0.024, 0.0), Vector2(0.034, 0.08), Vector2(0.02, 0.3), Vector2(0.0, 0.42), Vector2(-0.02, 0.3), Vector2(-0.034, 0.08)])
	_edge(part(w, extrude(head, 0.014), mat(_c(s, "edge"), true, Color(0, 0, 0), 0.004), Vector3(0, 1.4, 0)))
	part(w, extrude(_scaled(head, 0.55, 0.85), 0.019), mat(_c(s, "metal"), true, Color(0, 0, 0), 0.004), Vector3(0, 1.4, 0))
	_amber_line(w, s, Vector3(0.0105, 1.45, 0), Vector3(0.0105, 1.68, 0), 0.004, 0.006)
	_amber_line(w, s, Vector3(-0.0105, 1.45, 0), Vector3(-0.0105, 1.68, 0), 0.004, 0.006)
	part(w, cyl(0.0, 0.03, 0.12, 6), mat(_c(s, "cloth"), false), Vector3(0, 1.2, 0), Vector3.ONE, Vector3(180, 0, 0))
	part(w, cyl(0.026, 0.02, 0.05, 8), mat(_c(s, "trim")), Vector3(0, -0.41, 0))

static func _u_bell_bow(w: Node3D, s: Dictionary) -> void:
	var limbs := 9
	for i in limbs:
		var t := (float(i) / (limbs - 1)) * 2.0 - 1.0
		var y := t * 0.52
		var z := (1.0 - t * t) * 0.11 - 0.11
		var ang := atan2(-t * 0.22, 0.52)
		part(w, cyl(0.015, 0.019, 0.13, 8), mat(_c(s, "metal")), Vector3(0, y, z), Vector3.ONE, Vector3(rad_to_deg(ang), 0, 0))
		if absf(t) > 0.15 and absf(t) < 0.95:
			var am := part(w, box(Vector3(0.004, 0.1, 0.005)), mat(_c(s, "ember"), false, _c(s, "ember")), Vector3(0, y, z + 0.018), Vector3.ONE, Vector3(rad_to_deg(ang), 0, 0))
			am.scale = Vector3.ONE
	for k in [-1.0, 1.0]:
		var tip := Vector3(0, k * 0.54, -0.11)
		_edge(part(w, cyl(0.012, 0.02, 0.05, 8), mat(_c(s, "trim")), tip, Vector3.ONE, Vector3(0 if k > 0 else 180, 0, 0)))
		# sino pendurado na ponta, para fora (+Z)
		var bell := tip + Vector3(0, -k * 0.04, 0.05)
		part(w, cyl(0.004, 0.004, 0.05, 4), mat(_c(s, "trim")), tip + Vector3(0, -k * 0.01, 0.025), Vector3.ONE, Vector3(90, 0, 0))
		part(w, cyl(0.012, 0.03, 0.045, 10), mat(_c(s, "trim")), bell)
		part(w, torus(0.024, 0.032, 12), mat(_c(s, "metal")), bell - Vector3(0, 0.02, 0))
		_gem(w, s, bell - Vector3(0, 0.028, 0), 0.008, 0.016, Vector3.ZERO, "ember", 1.0)
	grip(w, 0.022, -0.06, 0.06, 3, _c(s, "leather"), _c(s, "trim"))
	_sun_disc(w, s, Vector3(0.026, 0, 0), 0.03, 8)
	var string := part(w, cyl(0.003, 0.003, 1.06, 4), mat(Color("#fff2c8"), false), Vector3(0, 0, -0.115))
	string.set_meta("keep", true)

static func _u_wind_javelin(w: Node3D, s: Dictionary) -> void:
	part(w, cyl(0.014, 0.016, 1.15, 8), mat(_c(s, "wood")), Vector3(0, 0.32, 0))
	grip(w, 0.016, 0.22, 0.42, 3, _c(s, "leather"), _c(s, "trim"))
	var head := PackedVector2Array([Vector2(-0.016, 0.0), Vector2(0.016, 0.0), Vector2(0.03, 0.06), Vector2(0.0, 0.25), Vector2(-0.03, 0.06)])
	_edge(part(w, extrude(head, 0.01), mat(_c(s, "edge"), true, Color(0, 0, 0), 0.004), Vector3(0, 0.89, 0)))
	part(w, extrude(_scaled(head, 0.5, 0.8), 0.015), mat(_c(s, "metal"), true, Color(0, 0, 0), 0.004), Vector3(0, 0.89, 0))
	_amber_line(w, s, Vector3(0.008, 0.93, 0), Vector3(0.008, 1.06, 0), 0.004, 0.005)
	_amber_line(w, s, Vector3(-0.008, 0.93, 0), Vector3(-0.008, 1.06, 0), 0.004, 0.005)
	# asas voltadas para trás (o vento contrário) logo abaixo da ponta
	var wing := PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.03, -0.02), Vector2(0.09, -0.12), Vector2(0.05, -0.08), Vector2(0.0, -0.05)])
	for k in [-1.0, 1.0]:
		var p := _flip(wing, k, 1.0)
		part(w, extrude(p, 0.008), mat(_c(s, "trim")), Vector3(0, 0.9, 0), Vector3.ONE, Vector3(0, -90, 0))
		part(w, extrude(_scaled(p, 0.8, 0.8), 0.008), mat(_c(s, "trim2")), Vector3(0, 0.9, 0), Vector3.ONE, Vector3(0, 0, 0))
	part(w, torus(0.014, 0.022, 10), mat(_c(s, "trim")), Vector3(0, 0.88, 0))
	for k in [-1, 1]:
		part(w, box(Vector3(0.0, 0.08, 0.045)), mat(_c(s, "cloth")), Vector3(0.0, -0.18, 0.0), Vector3(1, 1, 1), Vector3(0, 45 * k, 0))

static func _u_spark_wand(w: Node3D, s: Dictionary) -> void:
	part(w, cyl(0.014, 0.02, 0.42, 8), mat(_c(s, "wood")), Vector3(0, 0.14, 0))
	grip(w, 0.02, -0.06, 0.06, 2, _c(s, "leather"), _c(s, "trim"))
	for i in 2:
		part(w, torus(0.015, 0.023, 10), mat(_c(s, "trim")), Vector3(0, 0.12 + i * 0.1, 0))
	_sun_disc(w, s, Vector3(0, 0.37, 0), 0.05, 12)
	_gem(w, s, Vector3(0, 0.45, 0), 0.025, 0.08, Vector3.ZERO, "ember", 1.0)

static func _u_answer_scepter(w: Node3D, s: Dictionary) -> void:
	part(w, cyl(0.016, 0.02, 0.48, 8), mat(_c(s, "wood")), Vector3(0, 0.17, 0))
	grip(w, 0.021, -0.07, 0.06, 2, _c(s, "leather"), _c(s, "trim"))
	_gear_wheel(w, s, Vector3(0, 0.44, 0), 0.07, 12)
	part(w, torus(0.05, 0.06, 20), mat(_c(s, "metal")), Vector3(0, 0.44, 0), Vector3.ONE, Vector3(0, 0, 90))
	_gem(w, s, Vector3(0, 0.44, 0), 0.035, 0.07, Vector3(0, 0, 90), "ember", 1.0)
	part(w, cyl(0.0, 0.016, 0.06, 6), mat(_c(s, "trim")), Vector3(0, 0.54, 0))
	for k in [-1.0, 1.0]:
		var wing := PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.06, 0.02), Vector2(0.09, 0.08), Vector2(0.05, 0.06), Vector2(0.015, 0.04)])
		var p := _flip(wing, k, 1.0)
		part(w, extrude(p, 0.01), mat(_c(s, "trim2")), Vector3(0, 0.33, 0), Vector3.ONE, Vector3(0, -90, 0))

static func _u_red_chamber_staff(w: Node3D, s: Dictionary) -> void:
	part(w, cyl(0.022, 0.028, 1.6, 8), mat(_c(s, "wood")), Vector3(0, 0.4, 0))
	grip(w, 0.026, 0.42, 0.78, 4, _c(s, "leather"), _c(s, "trim"))
	for y in [0.3, 0.88, 1.0]:
		part(w, cyl(0.03, 0.03, 0.025, 8), mat(_c(s, "trim")), Vector3(0, y, 0))
	# câmara rubra: anel grande de pé, com o cristal rubro preso no meio por quatro hastes
	var top := 1.32
	part(w, torus(0.1, 0.12, 24), mat(_c(s, "trim")), Vector3(0, top, 0), Vector3.ONE, Vector3(0, 0, 90))
	part(w, torus(0.085, 0.095, 24), mat(_c(s, "metal")), Vector3(0, top, 0), Vector3.ONE, Vector3(0, 0, 90))
	for i in 4:
		var a := TAU * i / 4.0 + PI / 4.0
		part(w, box(Vector3(0.008, 0.075, 0.008)), mat(_c(s, "trim")), Vector3(0, top + cos(a) * 0.055, sin(a) * 0.055), Vector3.ONE, Vector3(rad_to_deg(a), 0, 0))
	_gem(w, s, Vector3(0, top, 0), 0.05, 0.13, Vector3.ZERO, "gem", 1.0)
	_sun_disc(w, s, Vector3(0, top - 0.15, 0), 0.035, 8)
	part(w, cyl(0.03, 0.024, 0.05, 8), mat(_c(s, "trim")), Vector3(0, -0.37, 0))

## Machado de Pedreira Lascado (incomum de faixa 5): lâmina de bronze lascada, com um veio verde que brilha fraco.
static func _u_quarry_axe(w: Node3D, s: Dictionary) -> void:
	part(w, cyl(0.02, 0.024, 0.78, 10), mat(_c(s, "wood")), Vector3(0, 0.26, 0))
	grip(w, 0.022, -0.1, 0.12, 4, _c(s, "leather"), _c(s, "wrap"))
	_pommel(w, s, -0.13, 0.03)
	var chipped := PackedVector2Array([Vector2(0.0, -0.05), Vector2(0.06, -0.095), Vector2(0.13, -0.14), Vector2(0.16, -0.09), Vector2(0.15, -0.06), Vector2(0.185, -0.03),
		Vector2(0.19, 0.02), Vector2(0.165, 0.04), Vector2(0.175, 0.07), Vector2(0.13, 0.135), Vector2(0.06, 0.09), Vector2(0.0, 0.05)])
	_two_tone(w, s, chipped, 0.02, Vector3(0, 0.58, 0.015), 0.72, 0.74)
	# veio verde: um traço quebrado do pescoço até o gume, nos dois lados
	var vein := PackedVector2Array([Vector2(0.02, -0.01), Vector2(0.08, 0.02), Vector2(0.12, -0.005), Vector2(0.165, 0.015), Vector2(0.165, 0.025), Vector2(0.12, 0.005), Vector2(0.08, 0.03), Vector2(0.02, 0.0)])
	var v := blade(w, vein, 0.03, _c(s, "trim2"), Vector3(0, 0.58, 0.015))
	v.material_override = mat(_c(s, "trim2"), false, _c(s, "trim2") * 0.7)
	part(w, box(Vector3(0.05, 0.12, 0.05)), mat(_c(s, "metal_dark")), Vector3(0, 0.58, 0))
	var spike := PackedVector2Array([Vector2(0.0, -0.025), Vector2(0.07, -0.004), Vector2(0.06, 0.012), Vector2(0.0, 0.025)])
	blade(w, spike, 0.016, _c(s, "metal_dark"), Vector3(0, 0.58, -0.02), -1.0)
	part(w, cyl(0.0, 0.03, 0.07, 5), mat(_c(s, "metal_dark")), Vector3(0, 0.675, 0))
	_binding(w, s, 0.5, 0.022, -1.0)

## Cetro do Sino Mudo (raro de faixa 17): sino sem badalo pendurado na cabeça e a gema azul.
static func _u_mute_bell_scepter(w: Node3D, s: Dictionary) -> void:
	_scepter(w, s)
	var hy := 0.36 * _sil(s, "len")
	part(w, cyl(0.003, 0.003, 0.05, 4), mat(_c(s, "trim")), Vector3(0, hy - 0.01, 0.05), Vector3.ONE, Vector3(0, 0, 0))
	part(w, cyl(0.01, 0.026, 0.04, 10), mat(_c(s, "trim2")), Vector3(0, hy - 0.055, 0.05))
	part(w, torus(0.02, 0.027, 12), mat(_c(s, "trim")), Vector3(0, hy - 0.075, 0.05))
	part(w, cyl(0.004, 0.004, 0.05, 4), mat(_c(s, "trim")), Vector3(0, hy + 0.01, 0.028), Vector3.ONE, Vector3(-55, 0, 0))

# ---------------- peças de equipamento (presas aos ossos pelo personagem) ----------------
## Ombreira em camadas (eixo +Y para cima, +X para fora do ombro).
static func pauldron(color: Color, trim: Color, side: float) -> Node3D:
	var n := Node3D.new()
	var metal := STEEL.lerp(color, 0.25)
	for i in 3:
		part(n, sphere(0.085 - i * 0.012, 16, 8), mat(metal.darkened(i * 0.12)), Vector3(side * i * 0.014, 0.02 - i * 0.028, 0), Vector3(1.1, 0.42, 1.15), Vector3(0, 0, side * -(8 + i * 8)))
	part(n, torus(0.08, 0.09, 20), mat(trim), Vector3(side * 0.005, 0.0, 0), Vector3(1.15, 1, 1.2), Vector3(0, 0, side * -10))
	part(n, sphere(0.014, 8, 4), mat(trim), Vector3(side * 0.06, 0.035, 0.0))
	return n

## Bota: cano ao redor da canela (+Y para cima) e pé (+Z para a frente).
static func boot_shaft(color: Color, trim: Color, height: float) -> Node3D:
	var n := Node3D.new()
	part(n, cyl(0.058, 0.052, height, 14), mat(color), Vector3.ZERO)
	part(n, cyl(0.064, 0.064, 0.03, 14), mat(trim), Vector3(0, height / 2.0, 0))
	part(n, cyl(0.06, 0.06, 0.02, 14), mat(color.darkened(0.3)), Vector3(0, -height * 0.15, 0))
	return n

static func boot_foot(color: Color) -> Node3D:
	var n := Node3D.new()
	part(n, box(Vector3(0.085, 0.065, 0.16)), mat(color), Vector3(0, -0.035, 0.035))
	part(n, sphere(0.045, 12, 6), mat(color), Vector3(0, -0.04, 0.11), Vector3(1.0, 0.75, 1.1))
	part(n, box(Vector3(0.09, 0.02, 0.2)), mat(color.darkened(0.45)), Vector3(0, -0.07, 0.05))
	return n

## Braçadeira ao longo do eixo do antebraço (+Y).
static func bracer(color: Color, trim: Color, length: float) -> Node3D:
	var n := Node3D.new()
	part(n, cyl(0.045, 0.04, length, 12), mat(color), Vector3.ZERO)
	for y in [-length / 2.0 + 0.01, length / 2.0 - 0.01]:
		part(n, cyl(0.048, 0.048, 0.015, 12), mat(trim), Vector3(0, y, 0))
	return n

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

## Chapéu de mago com aba caída e fivela.
static func wizard_hat(color: Color, trim: Color) -> Node3D:
	var n := Node3D.new()
	part(n, cyl(0.25, 0.27, 0.02, 32), mat(color), Vector3.ZERO)
	part(n, torus(0.24, 0.27, 32), mat(color.darkened(0.1)), Vector3(0, -0.01, 0), Vector3(1, 0.6, 1))
	part(n, cyl(0.118, 0.13, 0.05, 20), mat(trim), Vector3(0, 0.03, 0))
	part(n, box(Vector3(0.05, 0.04, 0.01)), mat(GOLD), Vector3(0, 0.03, 0.13))
	var tip := Node3D.new()
	tip.position = Vector3(0, 0.05, 0)
	tip.rotation_degrees = Vector3(-10, 0, 0)
	n.add_child(tip)
	part(tip, cyl(0.07, 0.118, 0.2, 20), mat(color), Vector3(0, 0.1, 0))
	var tip2 := Node3D.new()
	tip2.position = Vector3(0, 0.2, 0)
	tip2.rotation_degrees = Vector3(-28, 0, 0)
	tip.add_child(tip2)
	part(tip2, cyl(0.0, 0.07, 0.2, 16), mat(color), Vector3(0, 0.1, 0))
	part(tip2, sphere(0.02), mat(GOLD, false, Color(0.5, 0.35, 0.05)), Vector3(0, 0.2, 0))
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
