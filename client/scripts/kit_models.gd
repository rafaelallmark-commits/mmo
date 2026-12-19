## Modelos prontos do cenário (D200): peças CC0 dos kits da Kenney (kenney.nl) em
## res://assets/kenney/<kit>/. Cada .glb vira UMA ArrayMesh (todas as partes juntas, uma
## superfície por material) com o material toon do jogo, pronta para MultiMeshInstance3D.
## Os materiais podem ganhar outra cor por nome (folhas, grama) para casar com a paleta do mapa.
extends RefCounted

const BASE := "res://assets/kenney/"
const TOON_KIT := preload("res://shaders/toon_kit.gdshader")
const OUTLINE := preload("res://shaders/outline_fade.gdshader")
## D202: visual realista sem contorno (a casca não é montada no cenário)
const OUTLINES := false

## Cores dos materiais lisos do Nature Kit trocadas pela paleta do jogo (o kit vem em tons de
## bala: pedra rosada, folha verde-água).
const NATURE_COLORS := {
	"dirt": Color("#8a8278"), "stone": Color("#9a948c"), "stoneDark": Color("#6e6862"),
	"woodBark": Color("#6a4a32"), "woodBarkDark": Color("#4e3a2a"), "woodInner": Color("#c8a070"),
	"wood": Color("#9a6a40"), "woodDark": Color("#5a3e2a"), "woodBirch": Color("#ece6dc"),
	"leafsGreen": Color("#6f8c3a"), "leafsDark": Color("#4f7040"), "leafsFall": Color("#d09a40"),
	"grass": Color("#7a9a4a"), "colorTan": Color("#d8c09a"), "colorRed": Color("#c8403a"),
	"colorYellow": Color("#f2c84a"), "colorPurple": Color("#a070c8"), "_defaultMat": Color("#ece0c8"),
}

static var _meshes := {}
static var _mats := {}

## Malha do modelo "kit/nome" (ex.: "nature/tree_oak"). `recolor` troca a cor dos materiais cujo
## nome contém a chave ({"leafs": Color}); `tint` multiplica tudo; `sway` balança a folhagem;
## `outline` é a espessura do contorno em unidades do modelo (0 = sem contorno).
static func mesh(id: String, recolor := {}, tint := Color.WHITE, sway := 0.0, outline := 0.012, sat := 1.0) -> ArrayMesh:
	var key := "%s|%s|%s|%s|%s|%s" % [id, str(recolor), tint.to_html(), sway, outline, sat]
	if _meshes.has(key):
		return _meshes[key]
	var out := ArrayMesh.new()
	var ps: PackedScene = load(BASE + id + ".glb")
	if ps == null:
		push_warning("modelo do kit ausente: " + id)
		_meshes[key] = out
		return out
	var root: Node = ps.instantiate()
	var tools := {} # nome do material -> [SurfaceTool, material original]
	_collect(root, Transform3D.IDENTITY, tools, true)
	root.free()
	for mname in tools.keys():
		var st: SurfaceTool = tools[mname][0]
		st.commit(out)
		out.surface_set_material(out.get_surface_count() - 1, _material(tools[mname][1], mname, recolor, tint, sway, outline, sat))
	_meshes[key] = out
	return out

## Altura (Y) do modelo sem escala, para escalar pelo tamanho que o mapa pede.
static func height_of(id: String) -> float:
	var m := mesh(id)
	return maxf(m.get_aabb().size.y, 0.01)

static func _collect(n: Node, parent_xf: Transform3D, tools: Dictionary, is_root: bool) -> void:
	var t := parent_xf
	if n is Node3D and not is_root:
		t = parent_xf * (n as Node3D).transform
	if n is MeshInstance3D:
		var mi := n as MeshInstance3D
		var m: Mesh = mi.mesh
		if m != null:
			for s in m.get_surface_count():
				var mat: Material = mi.get_active_material(s)
				var mname := "padrao"
				if mat != null and mat.resource_name != "":
					mname = mat.resource_name
				if not tools.has(mname):
					var st := SurfaceTool.new()
					st.begin(Mesh.PRIMITIVE_TRIANGLES)
					tools[mname] = [st, mat]
				(tools[mname][0] as SurfaceTool).append_from(m, s, t)
	for c in n.get_children():
		_collect(c, t, tools, false)

static func _material(src: Material, mname: String, recolor: Dictionary, tint: Color, sway: float, outline: float, sat: float) -> ShaderMaterial:
	var col := Color.WHITE
	var tex: Texture2D = null
	if src is BaseMaterial3D:
		col = (src as BaseMaterial3D).albedo_color
		tex = (src as BaseMaterial3D).albedo_texture
	if tex == null and NATURE_COLORS.has(mname):
		col = NATURE_COLORS[mname]
	var lname := mname.to_lower()
	var is_leaf := false
	for k in recolor.keys():
		if str(k).to_lower() in lname:
			col = recolor[k]
			is_leaf = true
			break
	if "leaf" in lname or "grass" in lname:
		is_leaf = true
	if lname == "water":
		col = Color("#6fa8c8")
	col = Color(col.r * tint.r, col.g * tint.g, col.b * tint.b, 1.0)
	var key := "%s|%s|%s|%s|%s|%s" % [col.to_html(), tex.get_rid() if tex else 0, sway if is_leaf else 0.0, outline, lname == "water", sat]
	if _mats.has(key):
		return _mats[key]
	var m := ShaderMaterial.new()
	m.shader = TOON_KIT
	m.set_shader_parameter("albedo", col)
	m.set_shader_parameter("saturation", sat)
	if tex != null:
		m.set_shader_parameter("tex", tex)
		m.set_shader_parameter("use_tex", true)
	if is_leaf and sway > 0.0:
		m.set_shader_parameter("sway", sway)
	if lname == "water":
		m.set_shader_parameter("emission", Color(0.08, 0.14, 0.18))
	if OUTLINES and outline > 0.0 and lname != "water":
		var o := ShaderMaterial.new()
		o.shader = OUTLINE
		o.set_shader_parameter("thickness", outline)
		o.set_shader_parameter("outline_color", Color("#26301c") if is_leaf else Color("#2a1c18"))
		m.next_pass = o
	_mats[key] = m
	return m
