extends RefCounted
## Objetos de missão, carroça da escolta e portão da Eclusa montados com peças prontas dos kits do cenário
## (mundo_models.gd, D215). Aqui só se escolhe a peça, o lugar, o tamanho e a tinta. A origem é o chão e a frente é +z.
## O único sem peça pronta é o tubo de voz, que continua em art.gd (_obj_tube).

const MM := preload("res://scripts/mundo_models.gd")
const A := "aderecos/"
const V := "vila/"
const K := "kenney/"

static func _p(root: Node3D, id: String, pos: Vector3, giro := Vector3.ZERO, esc: Variant = 1.0, op := {}) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = MM.mesh(id, op)
	mi.position = pos
	mi.rotation_degrees = giro
	mi.scale = esc if esc is Vector3 else Vector3.ONE * float(esc)
	mi.visibility_range_end = 95.0
	root.add_child(mi)
	return mi

## Tábuas em pé (o assoalho do kit de vila), com a frente em +z.
static func _tabuas(root: Node3D, centro: Vector3, larg: float, alt: float) -> void:
	for g in [90.0, -90.0]:
		_p(root, V + "Floor_WoodDark", centro + Vector3(0, 0, 0.03 * signf(g)), Vector3(g, 0, 0), Vector3(larg / 2.0, 1.0, alt / 2.0))

static func carroca() -> Node3D:
	var r := Node3D.new()
	_p(r, V + "Prop_Wagon", Vector3.ZERO)
	_p(r, A + "Barrel", Vector3(-0.3, 0.62, -0.5), Vector3.ZERO, 0.8)
	_p(r, A + "Crate_Wooden", Vector3(0.25, 0.62, 0.25), Vector3(0, 14, 0), 0.7)
	return r

static func quadro() -> Node3D:
	var r := Node3D.new()
	for sx in [-1.0, 1.0]:
		_p(r, V + "Corner_Exterior_Wood", Vector3(sx * 0.95, -0.05, 0), Vector3.ZERO, Vector3(0.9, 0.8, 0.9))
	_tabuas(r, Vector3(0, 1.45, 0), 1.8, 1.2)
	_p(r, V + "Corner_Exterior_Wood", Vector3(1.15, 2.12, 0), Vector3(0, 0, 90), Vector3(0.9, 0.77, 0.9))
	# folhas presas na tábua: o pano liso do kit, em creme
	for f in [[-0.55, 1.68, 4.0], [-0.08, 1.6, -5.0], [0.45, 1.72, 3.0], [-0.32, 1.18, -3.0], [0.22, 1.16, 6.0], [0.62, 1.3, -4.0]]:
		_p(r, A + "Scroll_1", Vector3(f[0], f[1], 0.07), Vector3(90, 0, f[2]), Vector3(1.4, 0.35, 5.5))
	_p(r, A + "Lantern_Wall", Vector3(-0.95, 1.0, 0.1), Vector3.ZERO, 0.6, {"emissao": Color(0.12, 0.08, 0.03)})
	return r

static func marco() -> Node3D:
	var r := Node3D.new()
	var ob := MM.caixa(K + "nature/statue_obelisk")
	_p(r, K + "nature/statue_obelisk", Vector3.ZERO, Vector3.ZERO, 1.7 / ob.size.y, {"cores": {"*": Color("#d8c8b8")}, "tri": "T_Brick.jpg", "tri_esc": 0.5})
	_p(r, A + "Banner_1_Cloth", Vector3(0, 1.45, ob.size.z * 0.5 * 1.7 / ob.size.y * 0.8), Vector3.ZERO, Vector3(0.6, 0.4, 0.6))
	for k in 3:
		_p(r, "natureza/Pebble_Round_%d" % (k + 1), Vector3(cos(k * 2.1) * 0.55, 0, sin(k * 2.1) * 0.55), Vector3(0, k * 70, 0), 0.8)
	return r

static func paginas() -> Node3D:
	var r := Node3D.new()
	var st := MM.caixa(K + "nature/stump_round")
	_p(r, K + "nature/stump_round", Vector3.ZERO, Vector3.ZERO, Vector3(1.0 / st.size.x, 0.62 / st.size.y, 1.0 / st.size.z), {"cores": {"*": Color("#b98a5c")}, "tri": "T_Trim_Furniture.jpg", "tri_esc": 0.6})
	_p(r, A + "Book_Stack_1", Vector3(-0.12, 0.62, 0), Vector3(0, 24, 0), 1.7)
	_p(r, A + "Scroll_1", Vector3(0.22, 0.62, 0.18), Vector3(0, -35, 0), 1.9)
	_p(r, A + "Scroll_1", Vector3(0.62, 0.02, 0.3), Vector3(0, 40, 0), 1.9)
	return r

static func fusiveis() -> Node3D:
	var r := Node3D.new()
	var c := MM.caixa(A + "Crate_Metal")
	_p(r, V + "Corner_Exterior_Wood", Vector3(0, -0.05, -0.12), Vector3.ZERO, Vector3(0.9, 0.68, 0.9))
	_p(r, A + "Crate_Metal", Vector3(0, 0.95, 0.12), Vector3.ZERO, Vector3(0.66 / c.size.x, 0.7 / c.size.y, 0.34 / c.size.z))
	_p(r, A + "SmallBottles_1", Vector3(0, 1.65, 0.12), Vector3.ZERO, 2.4, {"emissao": Color(0.05, 0.16, 0.2)})
	return r

static func cofre() -> Node3D:
	var r := Node3D.new()
	_p(r, A + "Crate_Metal", Vector3(0, 0, -0.05), Vector3.ZERO, Vector3(1.25, 0.55, 1.0))
	_p(r, A + "Chest_Wood", Vector3(0, MM.caixa(A + "Crate_Metal").end.y * 0.55, 0), Vector3.ZERO, 1.05)
	return r

static func medidor() -> Node3D:
	var r := Node3D.new()
	_p(r, A + "Barrel", Vector3(0, 0, 0), Vector3.ZERO, 1.15, {"tinta": Color(1.0, 0.86, 0.72)})
	var y := MM.caixa(A + "Barrel").end.y * 1.15
	_p(r, V + "Corner_Exterior_Wood", Vector3(0, y - 0.05, -0.05), Vector3.ZERO, Vector3(0.6, 0.22, 0.6))
	_p(r, A + "Shield_Wooden", Vector3(0, y + 0.42, 0.02), Vector3.ZERO, 1.0, {"tinta": Color(1.1, 0.9, 0.6)})
	_p(r, A + "Table_Plate", Vector3(0, y + 0.42, 0.2), Vector3(90, 0, 0), Vector3(1.35, 1.0, 1.35), {"tinta": Color(1.6, 1.5, 1.3)})
	return r

static func termometro() -> Node3D:
	var r := Node3D.new()
	_p(r, A + "BookStand", Vector3.ZERO)
	_p(r, A + "Potion_4", Vector3(0, 1.3, 0.02), Vector3.ZERO, 2.6, {"tinta": Color(1.5, 0.5, 0.4), "emissao": Color(0.35, 0.06, 0.03)})
	return r

static func valvula(grande: bool) -> Node3D:
	var r := Node3D.new()
	var k := 1.45 if grande else 1.0
	var b := MM.caixa(A + "Barrel")
	_p(r, A + "Barrel", Vector3.ZERO, Vector3.ZERO, Vector3(k, 0.95 * k, k), {"tinta": Color(0.9, 0.82, 0.86)})
	_p(r, A + "Barrel", Vector3(0.55 * k, 0.32 * k, 0), Vector3(0, 0, -90), 0.6 * k, {"tinta": Color(0.9, 0.82, 0.86)})
	var topo := b.end.y * 0.95 * k
	_p(r, V + "Corner_Exterior_Wood", Vector3(0, topo - 0.05, 0), Vector3.ZERO, Vector3(0.45, 0.14, 0.45) * k)
	# o volante: a roda do kit deitada em cima do eixo
	var w := MM.caixa(K + "town/wheel")
	var d := maxf(w.size.y, w.size.z)
	var e := 0.85 * k / d
	var mi := _p(r, K + "town/wheel", Vector3.ZERO, Vector3(0, 0, 90) if w.size.x < d * 0.6 else Vector3(90, 0, 0), e, {"cores": {"*": Color("#d8503c")}, "tri": "T_Trim_Metal.jpg", "tri_esc": 0.5})
	mi.position = Vector3(0, topo + 0.32 * k, 0) - mi.basis * w.get_center()
	return r

static func maquina() -> Node3D:
	var r := Node3D.new()
	_p(r, A + "Workbench", Vector3.ZERO, Vector3.ZERO, 0.95)
	var y := MM.caixa(A + "Workbench").end.y * 0.95
	_p(r, A + "Crate_Metal", Vector3(-0.3, minf(y, 0.9), -0.1), Vector3(0, 6, 0), 0.75)
	_p(r, A + "SmallBottles_1", Vector3(0.45, minf(y, 0.9), 0.05), Vector3(0, -12, 0), 1.6, {"emissao": Color(0.2, 0.12, 0.03)})
	_p(r, A + "Scroll_1", Vector3(0.35, minf(y, 0.9), 0.28), Vector3(0, 12, 0), 1.6)
	return r

static func selo() -> Node3D:
	var r := Node3D.new()
	_p(r, "natureza/Rock_Medium_2", Vector3(0, -0.1, -0.1), Vector3(0, 30, 0), 0.42, {"pedra": Color(1.05, 0.95, 1.1)})
	var ob := MM.caixa(K + "nature/statue_obelisk")
	_p(r, K + "nature/statue_obelisk", Vector3.ZERO, Vector3.ZERO, 1.9 / ob.size.y, {"cores": {"*": Color("#c8a060")}, "tri": "T_MetalOrnaments.jpg", "tri_esc": 0.7})
	for k in [-1.0, 1.0]:
		_p(r, "cristais/crystal_4", Vector3(k * 0.45, 0, 0.3), Vector3(0, k * 40, k * -14), 0.6 / MM.caixa("cristais/crystal_4").size.y, {"cores": {"*": Color("#7fe3d0")}, "emissao": Color(0.12, 0.4, 0.36)})
	return r

static func caixote() -> Node3D:
	var r := Node3D.new()
	_p(r, A + "Crate_Wooden", Vector3.ZERO, Vector3(0, 30, 0), 0.9)
	return r

## Portão da Eclusa (entrada do calabouço): o arco de pedra dos portais com a folha de grade fechada e luz âmbar atrás.
static func portao() -> Node3D:
	var r := Node3D.new()
	_p(r, V + "DoorFrame_Round_Brick", Vector3(0, -0.1, 0), Vector3.ZERO, Vector3(3.4, 2.3, 4.2), {"tinta": Color(0.98, 0.92, 1.0), "altura_tom": 3.0})
	var g := MM.caixa(K + "castle/gate")
	var mi := _p(r, K + "castle/gate", Vector3.ZERO, Vector3.ZERO, Vector3(3.9 / g.size.x, 4.6 / g.size.y, 0.4 / g.size.z), {"cores": {"*": Color("#b87848")}, "tri": "T_WoodTrim.jpg", "tri_esc": 0.4, "emissao": Color(0.10, 0.05, 0.01)})
	mi.position = Vector3(0, 2.3, 0) - mi.basis * g.get_center()
	for k in [-1.0, 1.0]:
		_p(r, A + "Lantern_Wall", Vector3(k * 2.7, 1.9, 0.5), Vector3.ZERO, 1.2, {"emissao": Color(0.3, 0.18, 0.05)})
	return r
