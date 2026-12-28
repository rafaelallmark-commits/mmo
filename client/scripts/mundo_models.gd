extends RefCounted
## Modelos do cenário pintado (D214): kits CC0 de Quaternius (Stylized Nature, Medieval Village e Fantasy Props) em
## res://assets/mundo/{natureza,vila,aderecos}, cristais de iPoly3D em cristais/ e as peças da Kenney que não têm par
## nos kits (tronco, barraca, muralha com ameias, fonte...), estas com textura pintada projetada. As texturas estão em
## assets/mundo/texturas e entram aqui pelo nome do material; os .gltf vão sem textura para não repetir arquivo.
## Um modelo vira uma ArrayMesh (com os níveis de detalhe da importação) pronta para MultiMesh.

const BASE := "res://assets/mundo/"
const TEX := "res://assets/mundo/texturas/"
const PINTADO := preload("res://shaders/pintado.gdshader")
const FECHADO := preload("res://shaders/pintado_fechado.gdshader")
const RECORTE := preload("res://shaders/pintado_recorte.gdshader")
const VAZA := preload("res://shaders/pintado_vaza.gdshader")
const VEU := preload("res://shaders/pintado_veu.gdshader")
const SOMBRA := preload("res://shaders/sombra.gdshader")
const FECHADAS := preload("res://scripts/malhas_fechadas.gd").FECHADAS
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

## Peças de outros autores livres (assets/mundo/{ruinas,rochas,mina,agua,cidade,terreno,masmorra,cripta,hexa}), já
## convertidas em metros, com o sombreado de contato na cor do vértice. material -> [cor, textura, escala]: escala > 0
## projeta a textura pintada pelos eixos do mundo; 0 usa o desenho do próprio modelo.
const NOVOS := {
	"M_pedra": [Color("#d8ccc0"), "chao_rocha.jpg", 0.30], "M_tijolo": [Color("#d6c4ac"), "T_UnevenBrick.jpg", 0.36],
	"M_piso": [Color("#c8b8a8"), "chao_caverna.jpg", 0.30], "M_rocha": [Color("#b4a8a8"), "chao_rocha.jpg", 0.22],
	"M_madeira": [Color(1.35, 1.12, 0.98), "madeira.jpg", 0.0], "M_ferro": [Color(2.6, 2.2, 2.1), "ferro.jpg", 0.0],
	"M_pano": [Color("#f0d4a0"), "T_Plaster.jpg", 0.5], "M_agua": [Color("#6ccfd0"), "", 0.0], "M_luz": [Color("#ffd890"), "", 0.0],
	
	"M_poco": [Color(1.25, 1.15, 1.1), "poco.jpg", 0.0],
	"M_kk_masmorra": [Color(1.15, 1.08, 1.05), "kk_masmorra.png", 0.0], "M_kk_cripta": [Color(1.2, 1.12, 1.15), "kk_cripta.png", 0.0],
	"M_kk_hexa": [Color(1.1, 1.05, 1.0), "kk_hexa.png", 0.0],
	"M_rocha_pintada_1": [Color(1.65, 1.6, 1.62), "rocha_pintada_1.jpg", 0.0], "M_rocha_pintada_2": [Color(1.65, 1.6, 1.62), "rocha_pintada_2.jpg", 0.0],
	"M_rocha_pintada_3": [Color(1.65, 1.6, 1.62), "rocha_pintada_3.jpg", 0.0], "M_rocha_pintada_4": [Color(1.65, 1.6, 1.62), "rocha_pintada_4.jpg", 0.0],
	"M_rocha_pintada_5": [Color(1.65, 1.6, 1.62), "rocha_pintada_5.jpg", 0.0],
	"Wood_Dark": [Color("#8c6248"), "madeira.jpg", 0.5], "Wood_Light": [Color("#c89868"), "madeira.jpg", 0.5],
	"Oak_Leaves": [Color("#6c9c54"), "", 0.0], "Cattail": [Color("#9c6440"), "", 0.0], "Rock": [Color("#b4a8a8"), "chao_rocha.jpg", 0.3],
	"Mushroom_White": [Color("#fff0d8"), "", 0.0], "Dark_Red_Mushroom": [Color("#b84c44"), "", 0.0], "Red_Mushroom": [Color("#d8604c"), "", 0.0],
	"Grass": [Color("#7cac54"), "", 0.0], "Water": [Color("#8cd8dc"), "", 0.0],
}
const PEDRAS := ["M_pedra", "M_tijolo", "M_piso", "M_rocha", "Rock", "M_kk_masmorra", "M_kk_cripta"]
const NOVAS_PASTAS := ["ruinas", "rochas", "mina", "agua", "cidade", "terreno", "masmorra", "cripta", "hexa"]

static func _nova(id: String) -> bool:
	return id.get_slice("/", 0) in NOVAS_PASTAS

static var _mesh := {}
static var _mat := {}
static var _crua := {}
static var _tex := {}
static var _var := {}     # material de base -> {shader: variante}
static var _fonte := {}   # malha de lote -> [é alta, materiais de base por superfície]

## Esvazia as peças guardadas do mapa que acabou de sair (D226); as que ainda estão em cena continuam vivas nos nós.
static func soltar() -> void:
	for v in _var.values():
		for m in v.values():
			(m as ShaderMaterial).next_pass = null
	for d in [_mesh, _mat, _crua, _tex, _var, _fonte]:
		d.clear()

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
## lote: peça do cenário, toda opaca; scenery.vaza() troca pela malha vazada() só a que chega perto da linha do olhar.
static func mesh(id: String, op := {}, lote := false) -> ArrayMesh:
	var key := id + "|" + str(op) + ("|lote" if lote else "")
	if _mesh.has(key):
		return _mesh[key]
	var cru := _base(id)
	var out: ArrayMesh = cru[0].duplicate()
	var cx := out.get_aabb()
	var alta := cx.end.y > 0.9   # só a peça alta tapa quem joga
	var fontes := []
	var fechadas: Array = FECHADAS.get(id, [])
	for s in out.get_surface_count():
		var m := _material(id, str(cru[1][s]), cru[2][s], op, cx)
		var pintada := m.shader == PINTADO
		fontes.append(m if pintada else null)
		if pintada:
			m = _opaca(m, lote and s in fechadas) if lote or not alta else _vazada(m)
		out.surface_set_material(s, m)
	if lote and not op.has("so_folha"):
		_fonte[out] = [alta, fontes]
	if op.has("so_folha"):
		# só a copa: segunda camada de folhas girada, para a copa fechar
		for s in range(out.get_surface_count() - 1, -1, -1):
			if MATS.get(str(cru[1][s]), ["", ""])[1] != "folha":
				out.surface_remove(s)
	_mesh[key] = out
	return out

## Malha que só faz sombra: as superfícies opacas viram uma só, com posições soldadas e sem o passe do véu. Os níveis
## de detalhe são os da peça visível, trocados às mesmas distâncias: com outros, a malha da sombra passa por cima da
## que está na tela e suja a face iluminada. Folha e hera continuam recortadas pela textura.
static func malha_sombra(id: String, op := {}) -> ArrayMesh:
	var key := "sombra|%s|%s" % [id, op.get("balanco", "")]
	if _mesh.has(key):
		return _mesh[key]
	var cru := _base(id)
	var peca: ArrayMesh = cru[0]
	# malha nova: tirar superfícies e pôr outra com níveis de detalhe derruba o motor no desenho por OpenGL (4.8)
	var out := ArrayMesh.new()
	var cx := peca.get_aabb()
	var pts := PackedVector3Array()
	var ponto := {}      # posição -> índice soldado
	var partes := []     # por superfície: [[distância de troca, índices], ...], do mais fino ao mais simples
	var trocas := {}
	for s in peca.get_surface_count():
		var nome := str(cru[1][s])
		var de := peca.surface_get_arrays(s)
		var vs: PackedVector3Array = de[Mesh.ARRAY_VERTEX]
		var finos := _niveis(peca, s, vs.size())
		if not (_nova(id) and NOVOS.has(nome)) and MATS.get(nome, ["", ""])[1] in ["folha", "planta", "hera"]:
			var m := _material(id, nome, cru[2][s], op, cx)
			out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, de, [], finos, peca.surface_get_format(s) & Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES)
			out.surface_set_material(out.get_surface_count() - 1, _opaca(m, false) if m.shader == PINTADO else m)
			continue
		var novo := PackedInt32Array()
		novo.resize(vs.size())
		for k in vs.size():
			var i: int = ponto.get(vs[k], -1)
			if i < 0:
				i = pts.size()
				ponto[vs[k]] = i
				pts.append(vs[k])
			novo[k] = i
		var ind: PackedInt32Array = de[Mesh.ARRAY_INDEX] if de[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(vs.size()))
		var niveis := [[0.0, _solda(ind, novo)]]
		for t: float in finos:
			niveis.append([t, _solda(finos[t], novo)])
			trocas[t] = true
		partes.append(niveis)
	if not pts.is_empty():
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = pts
		a[Mesh.ARRAY_INDEX] = _no_nivel(partes, 0.0)
		var lods := {}
		for t: float in trocas:
			lods[t] = _no_nivel(partes, t)
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], lods)
		if _mat_sombra == null:
			_mat_sombra = ShaderMaterial.new()
			_mat_sombra.shader = SOMBRA
		out.surface_set_material(out.get_surface_count() - 1, _mat_sombra)
	_mesh[key] = out
	return out

## Níveis de detalhe da superfície: {distância de troca: índices}.
static func _niveis(m: ArrayMesh, s: int, pontos: int) -> Dictionary:
	var r := {}
	for l: Dictionary in RenderingServer.mesh_get_surface(m.get_rid(), s).get("lods", []):
		var dados: PackedByteArray = l["index_data"]
		if pontos > 65536:
			r[float(l["edge_length"])] = dados.to_int32_array()
			continue
		var li := PackedInt32Array()
		li.resize(dados.size() / 2)
		for k in li.size():
			li[k] = dados.decode_u16(k * 2)
		r[float(l["edge_length"])] = li
	return r

static func _solda(ind: PackedInt32Array, novo: PackedInt32Array) -> PackedInt32Array:
	for k in ind.size():
		ind[k] = novo[ind[k]]
	return ind

## Os índices de todas as superfícies no nível que cada uma usa a partir da distância de troca t.
static func _no_nivel(partes: Array, t: float) -> PackedInt32Array:
	var r := PackedInt32Array()
	for niveis: Array in partes:
		var usa: PackedInt32Array = niveis[0][1]
		for n in niveis:
			if n[0] <= t:
				usa = n[1]
		r.append_array(usa)
	return r

static var _mat_sombra: ShaderMaterial

static func _variante(m: ShaderMaterial, sh: Shader) -> ShaderMaterial:
	var d: Dictionary = _var.get_or_add(m, {})
	if not d.has(sh):
		var v: ShaderMaterial = m.duplicate()
		v.shader = sh
		d[sh] = v
	return d[sh]

static func _opaca(m: ShaderMaterial, fechada: bool) -> ShaderMaterial:
	if m.get_shader_parameter("recorte") != null:
		return _variante(m, RECORTE)
	return _variante(m, FECHADO) if fechada else m

static func _vazada(m: ShaderMaterial) -> ShaderMaterial:
	var v := _variante(m, VAZA)
	if v.next_pass == null:
		v.next_pass = _variante(m, VEU)
	return v

## A malha de lote com os materiais do véu, para a peça que chega perto da linha do olhar; null se a peça não tapa.
static func vazada(malha: ArrayMesh) -> ArrayMesh:
	var f: Array = _fonte.get(malha, [false, []])
	if not f[0] or f[1].all(func(m): return m == null):
		return null
	if f.size() == 2:
		var v: ArrayMesh = malha.duplicate()
		for s in v.get_surface_count():
			if f[1][s]:
				v.surface_set_material(s, _vazada(f[1][s]))
		f.append(v)
	return f[2]

## Medição (custo.gd): devolve a todas as malhas de lote os materiais de antes, com o vazado no mapa inteiro.
static func veu_em_tudo(ligado: bool) -> void:
	for malha: ArrayMesh in _fonte:
		for s in malha.get_surface_count():
			var m: ShaderMaterial = _fonte[malha][1][s]
			if m == null:
				continue
			var k := "novo%d" % s
			if ligado:
				malha.set_meta(k, malha.surface_get_material(s))
				var v := _vazada(m)
				if not _fonte[malha][0]:
					v = v.duplicate()
					v.next_pass = null
					v.set_shader_parameter("some_perto", false)
				malha.surface_set_material(s, v)
			elif malha.has_meta(k):
				malha.surface_set_material(s, malha.get_meta(k))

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
		res = load(BASE + id + (".glb" if _nova(id) else ".gltf"))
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
			m = _com_detalhe(m)
		root.free()
	if m == null:
		push_warning("modelo do cenário ausente: " + id)
		m = ArrayMesh.new()
	_crua[id] = [m, nomes, cores]
	return _crua[id]

## Níveis de detalhe (D227): a junção por SurfaceTool perde os do importador, e a peça ia inteira para a tela e para
## cada faixa da sombra, mesmo a 60 m.
static func _com_detalhe(m: ArrayMesh) -> ArrayMesh:
	var im := ImporterMesh.new()
	for s in m.get_surface_count():
		im.add_surface(Mesh.PRIMITIVE_TRIANGLES, m.surface_get_arrays(s))
	im.generate_lods(60.0, -1.0, [])
	return im.get_mesh()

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

## Material das peças de NOVOS. Opções: pedra (tinta das pedras), tinta, cores {trecho do nome: Color}, tris {trecho:
## textura}, musgo, musgo_cor, emissao, luz (Color dos lampiões), pano, altura_tom.
static func _material_novo(nome: String, op: Dictionary) -> ShaderMaterial:
	var key := "novo|%s|%s" % [nome, op]
	if _mat.has(key):
		return _mat[key]
	var info: Array = NOVOS[nome]
	var m := ShaderMaterial.new()
	_mat[key] = m
	m.shader = PINTADO
	var c: Color = _mul(info[0], op.get("tinta", Color.WHITE))
	var eh_pedra := nome in PEDRAS or nome.begins_with("M_rocha")
	if eh_pedra and op.has("pedra"):
		c = _mul(c, op["pedra"])
	if nome == "M_pano" and op.has("pano"):
		c = op["pano"]
	var cs: Dictionary = op.get("cores", {})
	for k in cs.keys():
		if str(k) == "*" or str(k).to_lower() in nome.to_lower():
			c = cs[k]
			break
	m.set_shader_parameter("tinta", c)
	m.set_shader_parameter("cor_vertice", 0.85)
	if str(info[1]) != "":
		m.set_shader_parameter("tex", tex(info[1]))
		m.set_shader_parameter("usa_tex", true)
		m.set_shader_parameter("tri", info[2])
		m.set_shader_parameter("maciez", 0.0)
		m.set_shader_parameter("clareia", 0.05)
	if nome.begins_with("M_rocha_pintada"):
		_pedra(m)
	if eh_pedra:
		m.set_shader_parameter("topo", op.get("topo", 0.8))
		if op.has("musgo"):
			m.set_shader_parameter("musgo_forca", op["musgo"])
			m.set_shader_parameter("musgo", op.get("musgo_cor", Color("#7c9c44")))
	if op.has("altura_tom"):
		m.set_shader_parameter("altura_tom", op["altura_tom"])
	if nome == "M_luz":
		m.set_shader_parameter("emissao", op.get("luz", Color(1.0, 0.68, 0.28)))
	elif nome == "M_agua" or nome == "Water":
		m.set_shader_parameter("emissao", Color(0.04, 0.10, 0.11))
	elif op.has("emissao"):
		m.set_shader_parameter("emissao", op["emissao"])
	return m

static func _pedra(m: ShaderMaterial) -> void:
	m.set_shader_parameter("tex_pedra", tex("chao_rocha.jpg"))
	m.set_shader_parameter("pedra_f", 0.75)

static func _material(id: String, nome: String, cor: Color, op: Dictionary, cx: AABB) -> ShaderMaterial:
	if _nova(id) and NOVOS.has(nome):
		return _material_novo(nome, op)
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
			var pt: Color = op.get("planta", Color(0.80, 0.72, 0.78)) if nome == "Leaves" else op.get("flor", Color(1.35, 1.3, 1.3))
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
	m.set_shader_parameter("clareia", float(tom[2]) * 0.4)
	var nn := "N_" + str(info[0])
	if ResourceLoader.exists(TEX + nn):
		m.set_shader_parameter("tex_n", tex(nn))
		m.set_shader_parameter("relevo", 1.0)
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
	if nome in ["Rocks", "PathRocks"]:
		_pedra(m)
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
			m.set_shader_parameter("tinta", op.get("hera", Color(0.85, 1.15, 0.45)))
	if nome == "MI_Banner" or nome == "MI_Trim_Cloth":
		m.set_shader_parameter("maciez", 0.0)
	return m
