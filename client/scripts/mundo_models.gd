extends RefCounted
## Modelos do cenário pintado (D214): kits CC0 de Quaternius (Stylized Nature, Medieval Village e Fantasy Props) em
## res://assets/mundo/{natureza,vila,aderecos}, cristais de iPoly3D em cristais/ e as peças da Kenney que não têm par
## nos kits (tronco, barraca, muralha com ameias, fonte...), estas com textura pintada projetada. As texturas estão em
## assets/mundo/texturas e entram aqui pelo nome do material; os .gltf vão sem textura para não repetir arquivo.
## Um modelo vira uma ArrayMesh (com os níveis de detalhe da importação) pronta para MultiMesh.

const BASE := "res://assets/mundo/"
const TEX := "res://assets/mundo/texturas/"
const PINTADO := preload("res://shaders/pintado.gdshader")
const FOLHA := preload("res://shaders/foliage.gdshader")

## material do kit -> [textura, tipo]. Tipos: solido, vertice (cor do vértice × textura), folha (escala de tintas),
## planta (cor da textura), recorte (pano), vidro.
const MATS := {
	"Leaves_TwistedTree": ["Leaves_TwistedTree.png", "folha"], "Leaves_NormalTree": ["Leaves_NormalTree.png", "folha"],
	"Leaves_Pine": ["Leaf_Pine.png", "folha"], "Leaves": ["Leaves.png", "planta"], "Flowers": ["Flowers.png", "planta"],
	"Grass": ["Grass.png", "solido"], "Mushrooms": ["Mushrooms.jpg", "solido"], "PathRocks": ["PathRocks_Diffuse.jpg", "solido"],
	"Rocks": ["Rocks_Diffuse.jpg", "solido"], "Bark_NormalTree": ["Bark_NormalTree.jpg", "casca"],
	"Bark_DeadTree": ["Bark_DeadTree.jpg", "casca"], "Bark_TwistedTree": ["Bark_TwistedTree.jpg", "casca"],
	"MI_WoodTrim": ["T_WoodTrim.jpg", "solido"], "MI_WoodTrim_Wear": ["T_WoodTrim.jpg", "solido"],
	"MI_RockTrim": ["T_RockTrim.jpg", "solido"], "MI_Brick": ["T_Brick.jpg", "solido"], "MI_RedBrick": ["T_RedBrick.jpg", "solido"],
	"MI_UnevenBrick": ["T_UnevenBrick.jpg", "solido"], "MI_Plaster": ["T_Plaster.jpg", "solido"],
	"MI_RoundTiles": ["T_RoundTiles.jpg", "solido"], "MI_MetalOrnaments": ["T_MetalOrnaments.jpg", "solido"],
	"MI_Vine": ["T_VineLeaf.png", "hera"], "MI_WindowGlass": ["", "vidro"],
	"MI_Trim_Metal": ["T_Trim_Metal.jpg", "solido"], "MI_Trim_Metal_Vertex": ["T_Trim_Metal.jpg", "vertice"],
	"MI_Trim_Furniture": ["T_Trim_Furniture.jpg", "solido"], "MI_Trim_Props": ["T_Trim_Props.jpg", "solido"],
	"MI_Trim_Props_Vertex": ["T_Trim_Props.jpg", "vertice"], "MI_Trim_Cloth": ["T_Trim_Cloth.png", "vertice"],
	"MI_Banner": ["T_Trim_Cloth.png", "vertice"],
}
## Tom de cada material antes da tinta do lugar: os kits vêm escuros e um pouco cinza; aqui sobem para a paleta creme.
## [tinta, saturação, clareia]
const TOM := {
	"MI_Plaster": [Color(1.22, 1.14, 1.0), 0.9, 0.25], "MI_WoodTrim": [Color(1.18, 1.06, 0.98), 1.0, 0.14],
	"MI_WoodTrim_Wear": [Color(1.18, 1.06, 0.98), 1.0, 0.14], "MI_RockTrim": [Color(1.22, 1.17, 1.14), 0.9, 0.16],
	"MI_Brick": [Color(1.22, 1.17, 1.14), 0.9, 0.16], "MI_UnevenBrick": [Color(1.24, 1.18, 1.12), 0.95, 0.16],
	"MI_RoundTiles": [Color(1.10, 1.06, 1.0), 0.88, 0.10], "MI_MetalOrnaments": [Color(0.95, 0.90, 0.95), 0.8, 0.1],
	"MI_Trim_Furniture": [Color(1.2, 1.1, 1.0), 1.0, 0.12], "MI_Trim_Metal": [Color(1.05, 0.98, 1.0), 0.9, 0.12],
	"MI_Trim_Props": [Color(1.1, 1.05, 1.0), 1.0, 0.1], "Rocks": [Color(1.5, 1.45, 1.5), 0.9, 0.18],
	"PathRocks": [Color(1.35, 1.3, 1.32), 0.8, 0.2], "Bark_NormalTree": [Color(1.12, 1.0, 0.95), 0.9, 0.16],
	"Bark_DeadTree": [Color(1.9, 1.75, 1.85), 1.0, 0.12], "Bark_TwistedTree": [Color(1.65, 1.5, 1.45), 1.0, 0.14],
	"MI_Trim_Props_Vertex": [Color(1.6, 1.6, 1.6), 1.0, 0.1], "Mushrooms": [Color(1.25, 1.2, 1.15), 1.05, 0.15],
	"MI_Trim_Cloth": [Color(1.35, 1.3, 1.25), 1.0, 0.1], "MI_Banner": [Color(1.15, 1.1, 1.05), 0.85, 0.2],
}

static var _mesh := {}
static var _mat := {}
static var _crua := {}
static var _tex := {}

## Textura com mipmaps. A importação padrão do Godot não os gera (e os .import não vão para o repositório): sem eles a
## superfície cintila de longe e a média de cor que os shaders leem no último nível sai errada.
static func tex(nome: String) -> Texture2D:
	if _tex.has(nome):
		return _tex[nome]
	var t: Texture2D = load(TEX + nome)
	var img := t.get_image() if t else null
	if img and not img.has_mipmaps():
		if img.is_compressed():
			img.decompress()
		img.generate_mipmaps()
		t = ImageTexture.create_from_image(img)
	_tex[nome] = t
	return t

## Malha "pasta/modelo" (ex.: "natureza/CommonTree_1", "kenney/nature/log"). Opções (todas opcionais):
##   folha: [sombra, meio, luz]; tinta: Color sobre tudo; telha: Color e telha_sat; pano: Color;
##   tri: nome da textura projetada (peças da Kenney) e tri_esc; cores: {material: Color}; musgo: 0..1;
##   musgo_cor; emissao: Color; balanco; altura_tom; casca: Color.
static func mesh(id: String, op := {}) -> ArrayMesh:
	var key := id + "|" + str(op)
	if _mesh.has(key):
		return _mesh[key]
	var cru := _base(id)
	var out: ArrayMesh = cru[0].duplicate()
	var cx := out.get_aabb()
	for s in out.get_surface_count():
		out.surface_set_material(s, _material(id, str(cru[1][s]), cru[2][s], op, cx))
	if op.has("so_folha"):
		# só a copa: segunda camada de folhas girada, para a copa fechar
		for s in range(out.get_surface_count() - 1, -1, -1):
			if MATS.get(str(cru[1][s]), ["", ""])[1] != "folha":
				out.surface_remove(s)
	_mesh[key] = out
	return out

## Caixa do modelo, sem escala.
static func caixa(id: String) -> AABB:
	return (_base(id)[0] as ArrayMesh).get_aabb()

## [ArrayMesh, nomes dos materiais, cores dos materiais]
static func _base(id: String) -> Array:
	if _crua.has(id):
		return _crua[id]
	var nomes := []
	var cores := []
	var res: Resource = null
	var kenney := id.begins_with("kenney/")
	if kenney:
		res = load("res://assets/%s.glb" % id)
	elif id.begins_with("cristais/"):
		res = load(BASE + id + ".obj")
	else:
		res = load(BASE + id + ".gltf")
	var m: ArrayMesh = null
	if res is ArrayMesh:
		m = res
		for s in m.get_surface_count():
			nomes.append("cristal")
			cores.append(Color.WHITE)
	elif res is PackedScene:
		var root: Node = (res as PackedScene).instantiate()
		var achados := []
		_procura(root, Transform3D.IDENTITY, achados, true)
		if achados.size() == 1 and (achados[0][1] as Transform3D).is_equal_approx(Transform3D.IDENTITY) and achados[0][0].mesh is ArrayMesh:
			var mi: MeshInstance3D = achados[0][0]
			m = mi.mesh
			for s in m.get_surface_count():
				_anota(mi.get_active_material(s), nomes, cores)
		else:
			# várias partes: junta por material (sem os níveis de detalhe)
			var grupos := {}
			for a in achados:
				var mi: MeshInstance3D = a[0]
				for s in mi.mesh.get_surface_count():
					var mat := mi.get_active_material(s)
					var nm := mat.resource_name if mat else "padrao"
					if not grupos.has(nm):
						var st := SurfaceTool.new()
						st.begin(Mesh.PRIMITIVE_TRIANGLES)
						grupos[nm] = [st, mat]
					(grupos[nm][0] as SurfaceTool).append_from(mi.mesh, s, a[1])
			m = ArrayMesh.new()
			for nm in grupos.keys():
				(grupos[nm][0] as SurfaceTool).commit(m)
				_anota(grupos[nm][1], nomes, cores)
		root.free()
	if m == null:
		push_warning("modelo do cenário ausente: " + id)
		m = ArrayMesh.new()
	_crua[id] = [m, nomes, cores]
	return _crua[id]

static func _anota(mat: Material, nomes: Array, cores: Array) -> void:
	nomes.append(mat.resource_name if mat else "padrao")
	cores.append((mat as BaseMaterial3D).albedo_color if mat is BaseMaterial3D else Color.WHITE)

static func _procura(n: Node, pai: Transform3D, out: Array, raiz: bool) -> void:
	var t := pai
	if n is Node3D and not raiz:
		t = pai * (n as Node3D).transform
	if n is MeshInstance3D and (n as MeshInstance3D).mesh != null:
		out.append([n, t])
	for c in n.get_children():
		_procura(c, t, out, false)

static func _mul(a: Color, b: Color) -> Color:
	return Color(a.r * b.r, a.g * b.g, a.b * b.b)

static func _material(id: String, nome: String, cor: Color, op: Dictionary, cx: AABB) -> ShaderMaterial:
	var key := "%s|%s|%s|%s" % [nome, id if (id.begins_with("kenney/") or id.begins_with("natureza/")) else "", cor.to_html(), op]
	if _mat.has(key):
		return _mat[key]
	var m := ShaderMaterial.new()
	_mat[key] = m
	var info: Array = MATS.get(nome, ["", "liso"])
	var tipo: String = info[1]
	var tinta: Color = op.get("tinta", Color.WHITE)
	if tipo in ["folha", "planta"]:
		m.shader = FOLHA
		m.set_shader_parameter("tex", tex(info[0]))
		m.set_shader_parameter("altura", maxf(cx.end.y, 0.2))
		m.set_shader_parameter("balanco", op.get("balanco", 0.02))
		if tipo == "planta":
			m.set_shader_parameter("usa_cor_tex", true)
			m.set_shader_parameter("recorte", 0.5)
			var pt: Color = op.get("planta", Color(1.15, 1.12, 1.0)) if nome == "Leaves" else op.get("flor", Color(1.35, 1.3, 1.3))
			m.set_shader_parameter("tinta", Vector3(pt.r, pt.g, pt.b))
		else:
			var f: Array = op.get("folha", [Color("#1f5a3c"), Color("#5a9a3a"), Color("#b4d058")])
			m.set_shader_parameter("sombra", f[0])
			m.set_shader_parameter("meio", f[1])
			m.set_shader_parameter("luz", f[2])
			if not nome.contains("Pine"):
				var arv := cx.size.y > 2.5
				m.set_shader_parameter("copa", Vector3(cx.get_center().x, cx.position.y + cx.size.y * (0.6 if arv else 0.25), cx.get_center().z))
				m.set_shader_parameter("redonda", 0.6)
		return m
	m.shader = PINTADO
	if op.has("emissao"):
		m.set_shader_parameter("emissao", op["emissao"])
	if op.has("musgo"):
		m.set_shader_parameter("musgo_forca", op["musgo"])
		m.set_shader_parameter("musgo", op.get("musgo_cor", Color("#7c9c44")))
	if op.has("altura_tom"):
		m.set_shader_parameter("altura_tom", op["altura_tom"])
	if op.has("variacao"):
		m.set_shader_parameter("variacao", op["variacao"])
	if tipo == "vidro":
		m.set_shader_parameter("tinta", Color("#ffe2a4"))
		m.set_shader_parameter("emissao", op.get("vidro", Color(0.30, 0.19, 0.06)))
		return m
	if tipo == "liso":
		# peças da Kenney e cristais: cor lisa, com o desenho de uma textura pintada projetada
		var c: Color = cor
		var cs: Dictionary = op.get("cores", {})
		for k in cs.keys():
			if str(k) == "*" or str(k).to_lower() in nome.to_lower():
				c = cs[k]
				break
		m.set_shader_parameter("tinta", _mul(c, tinta))
		if op.has("tri"):
			m.set_shader_parameter("tex", tex(op["tri"]))
			m.set_shader_parameter("usa_tex", true)
			m.set_shader_parameter("tri", op.get("tri_esc", 0.35))
		return m
	var tom: Array = TOM.get(nome, [Color.WHITE, 1.0, 0.08])
	var ct := _mul(tom[0], tinta)
	var sat: float = tom[1]
	m.set_shader_parameter("tex", tex(info[0]))
	m.set_shader_parameter("usa_tex", true)
	m.set_shader_parameter("maciez", 0.4)
	m.set_shader_parameter("clareia", tom[2])
	if nome == "MI_RoundTiles" and op.has("telha"):
		ct = _mul(ct, op["telha"])
		sat = op.get("telha_sat", sat)
	elif nome == "MI_Plaster" and op.has("reboco"):
		ct = _mul(ct, op["reboco"])
	elif nome == "MI_Banner" and op.has("pano"):
		ct = _mul(ct, op["pano"])
	elif tipo == "casca" and op.has("casca"):
		ct = _mul(ct, op["casca"])
	elif nome == "Rocks" and op.has("pedra"):
		ct = _mul(ct, op["pedra"])
	m.set_shader_parameter("tinta", ct)
	m.set_shader_parameter("saturacao", sat)
	match tipo:
		"vertice":
			m.set_shader_parameter("cor_vertice", 1.0)
		"casca":
			m.set_shader_parameter("cor_vertice", 0.45)
			m.set_shader_parameter("altura_tom", 2.5)
		"hera":
			m.set_shader_parameter("recorte", 0.45)
			m.set_shader_parameter("tinta", op.get("hera", Color(0.42, 0.62, 0.22)))
	if nome == "MI_Banner" or nome == "MI_Trim_Cloth":
		m.set_shader_parameter("maciez", 0.0)
	return m
