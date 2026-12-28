extends Node3D
## Cenário do mapa (D214, visual pintado): terreno com relevo e chão pintado, relva ao vento, árvores, pedras e
## arbustos (as mesmas peças com colisão do servidor, em data/maps.json), casas, muralhas, ruínas, acampamento, portais,
## água, colinas e bosque de fundo, partículas, céu e luz. As peças são modelos CC0 (mundo_models.gd) montados em
## scenery_kit.gd; aqui ficam o chão, a água, o clima, a paleta de cada mapa e a câmara da Última Eclusa.
## Tudo o que se repete vai para MultiMesh em células (put/descarrega), com alcance de visão e níveis de detalhe.

const Terrain := preload("res://scripts/terrain.gd")
const Gear := preload("res://scripts/gear.gd")
const MM := preload("res://scripts/mundo_models.gd")
const SceneryKit := preload("res://scripts/scenery_kit.gd")
const SKY := preload("res://shaders/sky.gdshader")
const RelvaMalhas := preload("res://scripts/relva_malhas.gd")
const GRASS := preload("res://shaders/grass.gdshader")
const TERRAIN_SH := preload("res://shaders/terrain.gdshader")
const WATER := preload("res://shaders/water.gdshader")
const LAVA := preload("res://shaders/lava.gdshader")
const Comp := preload("res://scripts/composicao.gd")
const FLAG := preload("res://shaders/flag.gdshader")
## Texturas pintadas do chão por parâmetro do terrain.gdshader (créditos em docs/CREDITOS.md).
const TERRAIN_TEX := {"tex_grama": "chao_grama.jpg", "tex_relva": "chao_relva.jpg", "tex_trilha": "chao_trilha.jpg",
	"tex_calcada": "chao_calcada.jpg", "tex_rocha": "chao_rocha.jpg", "tex_caverna": "chao_caverna.jpg"}

var map: Dictionary
var terrain: Terrain
var rng := RandomNumberGenerator.new()
var _mats := {}
var _lote := {}
var fire_light: OmniLight3D
var livre: SceneryKit.Livre  # scenery_kit.gd: Livre (onde cabe relva e enfeite)
var _t := 0.0

## Paleta pintada de cada mapa. grama: [sombra, meio, luz, flor]; copas: escalas de tinta das folhas (sombra, meio, luz).
const TINTAS := {
	"estrada_velha": {
		"grama": [Color("#4c7448"), Color("#80954f"), Color("#b9b968"), Color("#e2cf72")],
		"copas": [[Color("#2f8050"), Color("#6cb44c"), Color("#c8e068")], [Color("#28806c"), Color("#54ac70"), Color("#acdc88")], [Color("#4c8c4c"), Color("#98c04c"), Color("#e6e674")]],
		"betula": [[Color("#c47038"), Color("#f4b048"), Color("#ffe07c")], [Color("#c86c80"), Color("#f8aaa0"), Color("#ffdcc0")]],
		"pinho": [Color("#25706a"), Color("#449468"), Color("#94c878")], "arbusto": [Color("#3a7048"), Color("#789a4a"), Color("#c6cc6c")], "planta": Color(0.86, 0.84, 0.70)},
	"brejo_bombas": {
		"grama": [Color("#2f7a6a"), Color("#56a070"), Color("#9cc878"), Color("#b8e0a8")],
		"trilha": Color("#b89c78"), "trilha_borda": Color("#7c7458"), "terra": Color("#5c6a54"), "rocha": Color("#8492a4"),
		"copas": [[Color("#1c5a5c"), Color("#3f8f70"), Color("#9acb80")], [Color("#2c5a6c"), Color("#5a9a94"), Color("#b4dcb0")]],
		"salgueiro": [[Color("#1d5e62"), Color("#469a78"), Color("#a8d488")], [Color("#5a4a86"), Color("#9a7cc0"), Color("#dcbce8")]],
		"betula": [[Color("#5a4a86"), Color("#9a7cc0"), Color("#dcbce8")]],
		"pinho": [Color("#184f56"), Color("#2f7a68"), Color("#74b088")], "arbusto": [Color("#1f6a60"), Color("#4fa070"), Color("#a8d680")],
		"casca": Color(0.92, 0.96, 1.08), "agua": [Color("#1c5f6c"), Color("#63b89c")]},
	"oficina_soterrada": {
		"grama": [Color("#2c5c5a"), Color("#4c8c7c"), Color("#98bc84"), Color("#f0c878")], "caverna": 1.0,
		"trilha": Color("#ecc698"), "trilha_borda": Color("#7c5c58"), "terra": Color("#80747e"), "rocha": Color("#a2a6b8"),
		"copas": [[Color("#3c6a5c"), Color("#7ca070"), Color("#d0cc80")]], "pinho": [Color("#3c5a64"), Color("#5c8a80"), Color("#a0c49c")],
		"betula": [[Color("#a85a34"), Color("#eca23c"), Color("#ffd970")]], "arbusto": [Color("#4c6440"), Color("#8c9850"), Color("#d8c470")],
		"cristais": [Color("#ffb45c"), Color("#5ce0d4"), Color("#ffb45c")], "pedra": Color(1.0, 0.95, 0.95), "casca": Color(1.1, 0.95, 0.85), "musgo_f": 0.3,
		"agua": [Color("#1c5c5c"), Color("#6cc0a0")], "planta": Color(1.0, 0.92, 0.6)},
	"pedrambar": {
		"grama": [Color("#4a8f50"), Color("#82b054"), Color("#bed06c"), Color("#f0d868")], "calcada": Color("#f2dcb6"),
		"copas": [[Color("#38805a"), Color("#78b84c"), Color("#d2e46c")], [Color("#c47034"), Color("#f4b648"), Color("#ffe48c")]],
		"betula": [[Color("#b0642c"), Color("#f0ae3c"), Color("#ffe07c")]],
		"pinho": [Color("#1f6054"), Color("#3f8a5c"), Color("#90c06c")], "arbusto": [Color("#2f7a48"), Color("#74b048"), Color("#cce06c")]},
	"vau_de_nacar": {
		"grama": [Color("#4a7c68"), Color("#7c9f78"), Color("#b6c890"), Color("#d8e0b0")], "calcada": Color("#dfe0ea"),
		"trilha": Color("#e6d6bc"), "rocha": Color("#a4aec8"),
		"copas": [[Color("#2a7a70"), Color("#5cb488"), Color("#b8e094")], [Color("#b85c84"), Color("#f4a4b8"), Color("#ffdcdc")]],
		"betula": [[Color("#b85c84"), Color("#f4a4b8"), Color("#ffdcdc")], [Color("#8a68b0"), Color("#c4a0dc"), Color("#f0d8f4")]],
		"pinho": [Color("#1f6468"), Color("#409080"), Color("#90ccA0")], "arbusto": [Color("#2f8070"), Color("#68b888"), Color("#c0e49c")]},
	"galerias_eco": {
		"grama": [Color("#1f6474"), Color("#3c9c94"), Color("#8cdcac"), Color("#c4a8ec")], "caverna": 1.0,
		"trilha": Color("#ecd2ae"), "trilha_borda": Color("#8c7470"), "terra": Color("#726a7c"), "rocha": Color("#a09cb0"),
		"copas": [[Color("#2c5a8a"), Color("#4c9cb4"), Color("#9ce4dc")]], "pinho": [Color("#2c4a7c"), Color("#4c7ca4"), Color("#8cc8d0")],
		"betula": [[Color("#5a4a96"), Color("#9080cc"), Color("#d0c0f0")]], "arbusto": [Color("#2c5a8a"), Color("#4c9cb4"), Color("#9ce4dc")],
		"cristais": [Color("#5cd8ff"), Color("#ffb45c"), Color("#6cf0c8")], "pedra": Color(0.98, 0.94, 1.0), "casca": Color(1.0, 0.92, 0.95), "musgo_f": 0.3,
		"agua": [Color("#1c3c84"), Color("#4cc0e0")], "poca": [Color("#1c50b0"), Color("#64ecf4")], "planta": Color(0.55, 1.1, 1.1)},
	"canais_eclusa": {
		"grama": [Color("#38806c"), Color("#68a874"), Color("#acd084"), Color("#e4d480")],
		"trilha": Color("#d0bc9c"), "trilha_borda": Color("#8c8468"), "terra": Color("#5c7068"), "rocha": Color("#90a0b0"),
		"copas": [[Color("#1f6660"), Color("#4c9c70"), Color("#acd480")]], "salgueiro": [[Color("#1f6660"), Color("#4fa07c"), Color("#b0d890")]],
		"betula": [[Color("#a86a3c"), Color("#e8b04c"), Color("#ffe088")]],
		"pinho": [Color("#1b565c"), Color("#357f6c"), Color("#80b88c")], "arbusto": [Color("#27705c"), Color("#5ca874"), Color("#b4d888")],
		"agua": [Color("#1a6478"), Color("#60bcb0")]},
	"cava_primeira": {
		"grama": [Color("#3c4430"), Color("#6c6a3c"), Color("#b09850"), Color("#e0a050")], "caverna": 1.0,
		"trilha": Color("#d8ac84"), "trilha_borda": Color("#6c4838"), "terra": Color("#6c5048"), "rocha": Color("#8c7468"),
		"copas": [[Color("#7c3c30"), Color("#c86c3c"), Color("#ffb45c")]], "pinho": [Color("#5c3c3c"), Color("#985c44"), Color("#d89460")],
		"betula": [[Color("#7c3c30"), Color("#c86c3c"), Color("#ffb45c")]], "arbusto": [Color("#6c3c34"), Color("#b0643c"), Color("#f0a058")],
		"cristais": [Color("#ff9448"), Color("#48d8c4"), Color("#ffb850")], "pedra": Color(0.98, 0.80, 0.70), "casca": Color(0.95, 0.8, 0.72), "musgo_f": 0.2,
		"agua": [Color("#123c48"), Color("#3cb0a4")], "planta": Color(1.15, 0.85, 0.5)},
	"ultima_eclusa": {
		"grama": [Color("#5c4438"), Color("#80604c"), Color("#b08858"), Color("#e0a064")], "caverna": 1.0,
		"trilha": Color("#b88c70"), "trilha_borda": Color("#64443c"), "terra": Color("#6c4c40"), "rocha": Color("#94786c"),
		"copas": [[Color("#7c3c30"), Color("#c86c3c"), Color("#ffb45c")]], "pinho": [Color("#5c3c3c"), Color("#985c44"), Color("#d89460")],
		"betula": [[Color("#7c3c30"), Color("#c86c3c"), Color("#ffb45c")]], "arbusto": [Color("#6c3c34"), Color("#b0643c"), Color("#f0a058")],
		"cristais": [Color("#ff9448"), Color("#48d8c4")], "pedra": Color(0.98, 0.80, 0.72), "musgo_f": 0.1},
	"arena_prova": {
		"grama": [Color("#b08a68"), Color("#d2b28a"), Color("#ead2a8"), Color("#f4e4c4")],
		"copas": [[Color("#a85a34"), Color("#eca23c"), Color("#ffd970")]], "pinho": [Color("#3c6a54"), Color("#6c9a5c"), Color("#b8cc74")],
		"betula": [[Color("#a85a34"), Color("#eca23c"), Color("#ffd970")]], "arbusto": [Color("#8a6a3c"), Color("#c89c50"), Color("#f0d080")],
		"rocha": Color("#c49c8c")},
}
const TINTA_PADRAO := {"trilha": Color("#ecca92"), "trilha_borda": Color("#a88c58"), "terra": Color("#b89468"), "rocha": Color("#a4a2b4"),
	"calcada": Color("#e0d6c8"), "caverna": 0.0, "casca": Color.WHITE, "pedra": Color.WHITE, "agua": [Color("#1f7890"), Color("#6cc8bc")],
	"cristais": [Color("#7ad8ff"), Color("#c79aff")], "poca": [Color("#1c50b0"), Color("#64ecf4")], "planta": Color(1.0, 1.0, 0.8)}
## Segundo campo do mapa: [cor, força]. Capim dourado, urze, musgo claro... quebra o verde de uma ponta à outra.
const CAMPO := {"estrada_velha": [Color("#c9b060"), 0.62], "brejo_bombas": [Color("#8c84b4"), 0.62], "canais_eclusa": [Color("#d0c070"), 0.7],
	"pedrambar": [Color("#d4c860"), 0.4], "vau_de_nacar": [Color("#a0d8b4"), 0.5], "oficina_soterrada": [Color("#7c9c78"), 0.5],
	"galerias_eco": [Color("#8c78cc"), 0.7], "cava_primeira": [Color("#a86438"), 0.6]}

static func tintas(map_id: String) -> Dictionary:
	var d: Dictionary = TINTA_PADRAO.duplicate()
	d.merge(TINTAS.get(map_id, TINTAS["estrada_velha"]), true)
	if not d.has("salgueiro"):
		d["salgueiro"] = d["copas"]
	return d

func build(p_map: Dictionary) -> void:
	map = p_map
	rng.seed = hash(map.get("id", "mapa"))
	terrain = Terrain.new(map)
	if DisplayServer.get_name() == "headless":
		return # sem tela (testes automáticos): só o relevo, para as alturas
	var pal := tintas(str(map.get("id", "")))
	_build_terrain(pal)
	livre = SceneryKit.Livre.new(self, map)
	var comp := Comp.new(self, SceneryKit, map, pal, livre)
	comp.povoa()
	SceneryKit.props(self, map, pal)
	_build_ground_cover(pal)
	_build_water(pal)
	comp.liquidos()
	comp.beira()
	comp.pontas()
	if not map.get("id", "") in ["arena_prova", "ultima_eclusa"]:
		comp.campos()
		comp.vazios()
	SceneryKit.estruturas(self, map, pal)
	if map.get("id", "") == "ultima_eclusa":
		_eclusa_chamber()
	SceneryKit.acampamento(self, map, pal)
	SceneryKit.portais(self, map, pal)
	SceneryKit.arredores(self, map, pal)
	if map.get("id", "") in SceneryKit.SUB:
		if map["id"] != "ultima_eclusa":
			comp.paredao()
	elif not map.get("city", false) and map.get("id", "") != "arena_prova" and map.has("spawns"):
		comp.barranco()
	descarrega()
	_build_motes()

func height(x: float, z: float) -> float:
	return terrain.height(x, z)

## Nível da lâmina d'água: poça rasa, canal fundo ou lagoa.
func nivel_agua(x: float, z: float) -> float:
	match str(terrain.carve_mask(x, z)[1]):
		"poca": return -0.20
		"canal": return -0.62
	return -0.38

func mat_agua(cores: Array, brilho := 0.0) -> ShaderMaterial:
	var key := "agua|%s|%s" % [cores, brilho]
	if _mats.has(key):
		return _mats[key]
	var m := ShaderMaterial.new()
	m.shader = WATER
	m.set_shader_parameter("tex", MM.tex("agua.jpg"))
	m.set_shader_parameter("deep", cores[0])
	m.set_shader_parameter("shallow", cores[1])
	m.set_shader_parameter("brilho", brilho)
	var c: Dictionary = SKIES.get(str(map.get("id", "")), SKIES["estrada_velha"])
	m.set_shader_parameter("sky_reflect", (c["horizon"] as Color).lerp(c["top"], 0.35))
	_mats[key] = m
	return m

func mat_lava() -> ShaderMaterial:
	if not _mats.has("lava"):
		var m := ShaderMaterial.new()
		m.shader = LAVA
		m.set_shader_parameter("tex", MM.tex("lava.jpg"))
		_mats["lava"] = m
	return _mats["lava"]

# ---------------- montagem em lote ----------------
## Guarda uma peça para o lote do modelo; descarrega() cria uma MultiMesh por modelo e célula.
func put(id: String, xf: Transform3D, op := {}, sombra := true, alcance := 0.0) -> void:
	var k := "%s|%s|%s|%s" % [id, op, sombra, alcance]
	if not _lote.has(k):
		_lote[k] = {"id": id, "op": op, "sombra": sombra, "alcance": alcance, "cel": {}}
	# cidade cabe num quadro só: uma célula para o mapa inteiro sai mais barata que várias
	var lado := 140.0 if map.get("city", false) else (38.0 if alcance > 0.0 else 56.0)
	var meio := 40.0 if map.get("city", false) else 0.0
	var c := Vector2i(int(floor((xf.origin.x + meio) / lado)), int(floor((xf.origin.z + meio) / lado)))
	if not _lote[k]["cel"].has(c):
		_lote[k]["cel"][c] = []
	_lote[k]["cel"][c].append(xf)

func descarrega() -> void:
	for g in _lote.values():
		var m := MM.mesh(g["id"], g["op"], vazavel)
		var mv: ArrayMesh = MM.vazada(m) if vazavel else null
		for lista in (g["cel"] as Dictionary).values():
			var mmi := _multimesh(m, null, lista, false, g["alcance"])
			if g["sombra"]:
				mmi.set_meta("faz_sombra", true)   # para o medidor voltar ao jeito antigo (custo.gd)
			if mv:
				_registra(mmi, mv, lista, g["sombra"], g["alcance"])
	_descarrega_sombras()
	_lote.clear()

## Quem faz sombra: a peça visível não entra no mapa de sombras; no lugar dela vai uma malha só de posições
## (mundo_models.malha_sombra), a mesma para todas as tintas do modelo e em células menores. A peça com alcance repete a
## célula da visível: o alcance conta do centro da célula, e com outra a sombra aparecia sem a peça (ou o contrário).
func _descarrega_sombras() -> void:
	var lotes := {}
	for g in _lote.values():
		if not g["sombra"]:
			continue
		if g["alcance"] > 0.0:
			for lista in (g["cel"] as Dictionary).values():
				_multimesh(MM.malha_sombra(g["id"], g["op"]), null, lista, true, g["alcance"]).set_meta("so_sombra", true)
			continue
		var k := "%s|%s" % [g["id"], g["op"].get("balanco", "")]
		if not lotes.has(k):
			lotes[k] = {"malha": MM.malha_sombra(g["id"], g["op"]), "cel": {}}
		var cel: Dictionary = lotes[k]["cel"]
		for lista in (g["cel"] as Dictionary).values():
			for t: Transform3D in lista:
				var c := Vector2i(int(floor(t.origin.x / CELULA_SOMBRA)), int(floor(t.origin.z / CELULA_SOMBRA)))
				if not cel.has(c):
					cel[c] = []
				cel[c].append(t)
	for g in lotes.values():
		for lista in (g["cel"] as Dictionary).values():
			var mmi := _multimesh(g["malha"], null, lista, true)
			mmi.set_meta("so_sombra", true)
			if map.get("city", false):
				mmi.lod_bias = 100.0   # na cidade a peça visível (uma célula só) fica sempre inteira: a sombra acompanha

const CELULA_SOMBRA := 36.0

## Transformação comum: posição, giro em graus e escala (número ou Vector3).
static func em(pos: Vector3, giro := 0.0, esc: Variant = 1.0) -> Transform3D:
	var e: Vector3 = esc if esc is Vector3 else Vector3.ONE * float(esc)
	return Transform3D(Basis(Vector3.UP, deg_to_rad(giro)) * Basis.from_scale(e), pos)

# ---------------- vazado só onde precisa ----------------
## As peças dos lotes são opacas. A que chega perto da linha do olhar (o funil de fade.gdshaderinc, ou colada na câmera)
## passa para um segundo lote, com o material vazado; o shader decide o desenho exato, então a troca não aparece.
const VAZA_CEL := 8.0
const VAZA_ENTRA := 0.5   # folga (m) para entrar; cobre o que câmera e foco andam entre duas contas (VAZA_PASSO)
const VAZA_SAI := 1.1
const VAZA_PASSO := 0.2
const ALCANCE_FOLGA := 6.0
var vazavel := true       # false antes do build() para quem não chama vaza() (tela inicial e abertura): véu fixo
var _grupos := []         # {mm, malha, sombra, alcance, caixa, xfs, fora (índices), vaz (lote vazado, criado no primeiro uso)}
var _pecas := []          # [centro, meia caixa, grupo, índice]
var _grade := {}          # célula -> [peças]
var _fora := {}           # peças no lote vazado
var _mudou := {}          # grupos a refazer
var _com_alcance := []    # grupos com alcance de visão
var _ativos := {}         # grupos com alguma peça no lote vazado
var _prontas := {}        # malhas vazadas que já têm um lote
var _vaza_cam := Vector3.INF
var _vaza_foco := Vector3.INF
var _vaza_abre := 0.0

func _registra(mmi: MultiMeshInstance3D, vazada: ArrayMesh, lista: Array, sombra: bool, alcance: float) -> void:
	var cx := vazada.get_aabb()
	var tudo: AABB = lista[0] * cx
	for i in lista.size():
		var b: AABB = lista[i] * cx
		tudo = tudo.merge(b)
		var n := _pecas.size()
		_pecas.append([b.get_center(), b.size * 0.5, _grupos.size(), i])
		for gx in range(floori(b.position.x / VAZA_CEL), floori(b.end.x / VAZA_CEL) + 1):
			for gz in range(floori(b.position.z / VAZA_CEL), floori(b.end.z / VAZA_CEL) + 1):
				_grade.get_or_add(Vector2i(gx, gz), []).append(n)
	mmi.custom_aabb = tudo   # a peça tirada do lote não muda corte, alcance nem nível de detalhe das outras
	var g := {"mm": mmi.multimesh, "malha": vazada, "sombra": sombra, "alcance": alcance, "caixa": tudo, "xfs": lista, "fora": {}, "vaz": null, "vis": alcance <= 0.0}
	if alcance > 0.0:
		_com_alcance.append(g)
	if not _prontas.has(vazada):
		_prontas[vazada] = true
		_lote_vazado(g)   # um por malha já na montagem: nenhum shader para compilar andando
	_grupos.append(g)

func _lote_vazado(g: Dictionary) -> void:
	var v := _multimesh(g["malha"], null, g["xfs"])   # a sombra vem de _descarrega_sombras, que tem a peça sempre no lugar
	if g["sombra"]:
		v.set_meta("faz_sombra", true)
	v.multimesh.visible_instance_count = 0
	v.visible = false
	g["vaz"] = v

func _troca(n: int, sai: bool) -> void:
	var g: Dictionary = _grupos[_pecas[n][2]]
	var i: int = _pecas[n][3]
	var t: Transform3D = g["xfs"][i]
	if sai:
		_fora[n] = true
		g["fora"][i] = true
	else:
		_fora.erase(n)
		g["fora"].erase(i)
	# miúda e muito abaixo do mapa, e não tirada da lista: as outras peças seguem na mesma ordem de desenho.
	# Escala zero não serve: foliage.gdshader inverte MODEL_MATRIX, e o tronco divide o lote com a copa.
	(g["mm"] as MultiMesh).set_instance_transform(i, Transform3D(t.basis * 0.001, t.origin - Vector3(0, 1000, 0)) if sai else t)
	_mudou[_pecas[n][2]] = true

func _refaz() -> void:
	for k: int in _mudou:
		var g: Dictionary = _grupos[k]
		if g["vaz"] == null:
			_lote_vazado(g)
		var v: MultiMeshInstance3D = g["vaz"]
		var ids: Array = g["fora"].keys()
		ids.sort()
		v.visible = not ids.is_empty()
		if ids.is_empty():
			_ativos.erase(k)
		else:
			_ativos[k] = true
		v.multimesh.visible_instance_count = ids.size()
		var cx: AABB = (g["malha"] as ArrayMesh).get_aabb()
		var tudo := AABB()
		for j in ids.size():
			var t: Transform3D = g["xfs"][ids[j]]
			v.multimesh.set_instance_transform(j, t)
			tudo = t * cx if j == 0 else tudo.merge(t * cx)
		v.custom_aabb = tudo
	_mudou.clear()

## foco: o mesmo valor de focus_pos. Chamar todo quadro, depois de mover a câmera.
func vaza(foco: Vector3) -> void:
	var c := get_viewport().get_camera_3d()
	if c == null or _pecas.is_empty():
		return
	var cam := c.get_camera_transform().origin   # com o tremor, como o CAMERA_POSITION_WORLD do shader
	_detalhe(cam)
	var alvo := foco + Vector3(0, 1.1, 0)
	var tam := get_viewport().get_visible_rect().size
	var tl := maxf(cam.distance_to(alvo), 0.01)
	var d := (alvo - cam) / tl
	# meia abertura da tela na diagonal, mais o quanto a câmera olha para fora da linha (tremor incluso)
	var abre := atan(tan(deg_to_rad(c.fov * 0.5)) * Vector2(1.0, tam.x / maxf(tam.y, 1.0)).length()) + d.angle_to(-c.global_basis.z) + 0.1
	if cam.distance_to(_vaza_cam) + foco.distance_to(_vaza_foco) < VAZA_PASSO and absf(abre - _vaza_abre) < 0.05:
		return
	_vaza_cam = cam
	_vaza_foco = foco
	_vaza_abre = abre
	for g: Dictionary in _com_alcance:   # a mesma folga do motor (_multimesh), um passo antes de o lote aparecer
		g["vis"] = cam.distance_to((g["caixa"] as AABB).get_center()) < g["alcance"] + (ALCANCE_FOLGA if g["vis"] else VAZA_PASSO - ALCANCE_FOLGA)
	var perto := 5.25 * tan(minf(abre, 1.4))
	var folga := maxf(6.2, perto) + VAZA_SAI
	var a := Vector2(cam.x, cam.z)
	var b := Vector2(alvo.x, alvo.z)
	var visto := {}
	for gx in range(floori((minf(a.x, b.x) - folga) / VAZA_CEL), floori((maxf(a.x, b.x) + folga) / VAZA_CEL) + 1):
		for gz in range(floori((minf(a.y, b.y) - folga) / VAZA_CEL), floori((maxf(a.y, b.y) + folga) / VAZA_CEL) + 1):
			var lista = _grade.get(Vector2i(gx, gz))
			if lista == null:
				continue
			var q := Vector2(gx + 0.5, gz + 0.5) * VAZA_CEL
			if Geometry2D.get_closest_point_to_segment(q, a, b).distance_to(q) > folga + VAZA_CEL * 0.71:
				continue
			for n: int in lista:
				if visto.has(n):
					continue
				visto[n] = true
				if _tapa(_pecas[n], cam, d, tl, foco.y, perto, VAZA_SAI if _fora.has(n) else VAZA_ENTRA):
					if not _fora.has(n):
						_troca(n, true)
				elif _fora.has(n):
					_troca(n, false)
	for n: int in _fora.keys():
		if not visto.has(n):
			_troca(n, false)
	_refaz()
	_detalhe(cam)

## O motor escolhe o nível de detalhe pela distância à caixa do lote: o vazado usa o mesmo nível do lote de origem.
func _detalhe(cam: Vector3) -> void:
	for k: int in _ativos:
		var g: Dictionary = _grupos[k]
		var v: MultiMeshInstance3D = g["vaz"]
		var lote := _longe(g["caixa"], cam)
		v.lod_bias = clampf(_longe(v.custom_aabb, cam) / lote, 0.001, 100.0) if lote > 0.0 else 100.0

static func _longe(b: AABB, p: Vector3) -> float:
	return (b.position - p).max(p - b.end).max(Vector3.ZERO).length()

## A caixa da peça toca a região onde occluder_fade passa de 0,16 (0,89 do raio do funil; 5,25 m da câmera)?
func _tapa(p: Array, cam: Vector3, d: Vector3, tl: float, fy: float, perto: float, m: float) -> bool:
	var h: Vector3 = p[1]
	var v: Vector3 = p[0] - cam
	var pr := v.dot(d)
	var e := d.abs().dot(h) + m
	if pr + e < 0.0 or pr - e > tl - 0.9:
		return false
	var lado := v - d * pr
	var dist := lado.length()
	var vao := dist - (lado / maxf(dist, 1e-3)).abs().dot(h) - m
	var k := clampf((pr - e) / tl, 0.0, 1.0)
	var r := lerpf(6.2, 4.4, k) if p[0].y + h.y + m > fy + 2.0 else lerpf(3.2, 2.3, k)
	if vao > r * 0.89 and (pr - e > 5.25 or vao > perto):
		return false
	return _grupos[p[2]]["vis"]

## Medição (custo.gd): o vazado em todas as peças, como antes.
func veu_em_tudo(ligado: bool) -> void:
	for n: int in _fora.keys():
		_troca(n, false)
	_refaz()
	MM.veu_em_tudo(ligado)
	_vaza_cam = Vector3.INF
	if not ligado:
		vaza(_vaza_foco)

# ---------------- materiais ----------------
## Material pintado para o que não vem de um kit: cor e, se quiser, o desenho de uma textura pintada projetada.
func tinta(cor: Color, textura := "", esc := 0.35, emissao := Color(0, 0, 0)) -> ShaderMaterial:
	var key := "%s|%s|%s|%s" % [cor.to_html(), textura, esc, emissao.to_html()]
	if _mats.has(key):
		return _mats[key]
	var m := ShaderMaterial.new()
	m.set_shader_parameter("tinta", cor)
	m.set_shader_parameter("emissao", emissao)
	if textura != "":
		m.set_shader_parameter("tex", MM.tex(textura))
		m.set_shader_parameter("usa_tex", true)
		m.set_shader_parameter("tri", esc)
	m.shader = MM.VAZA
	var veu: ShaderMaterial = m.duplicate()
	veu.shader = MM.VEU
	m.next_pass = veu
	_mats[key] = m
	return m

# ---------------- malhas ----------------
## Junta peças [malha, transformação] numa única ArrayMesh.
static func merge(parts: Array) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for p in parts:
		var mesh: Mesh = p[0]
		for s in mesh.get_surface_count():
			st.append_from(mesh, s, p[1])
	return st.commit()

static func xf(pos: Vector3, rot_deg := Vector3.ZERO, scl := Vector3.ONE) -> Transform3D:
	var b := Basis.from_euler(rot_deg * (PI / 180.0)).scaled(scl)
	return Transform3D(b, pos)

# ---------------- montagem ----------------
func _multimesh(mesh: Mesh, mat: Material, xforms: Array, so_sombra := false, vis_end := 0.0, margem := ALCANCE_FOLGA) -> MultiMeshInstance3D:
	if xforms.is_empty():
		return null
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = xforms.size()
	for i in xforms.size():
		mm.set_instance_transform(i, xforms[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if so_sombra else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if vis_end > 0.0:
		mmi.visibility_range_end = vis_end
		mmi.visibility_range_end_margin = margem
	add_child(mmi)
	return mmi

func _build_terrain(pal: Dictionary) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = terrain.build_mesh()
	var m := ShaderMaterial.new()
	m.shader = TERRAIN_SH
	for k in TERRAIN_TEX:
		m.set_shader_parameter(k, MM.tex(TERRAIN_TEX[k]))
	_paleta_grama(m, pal)
	for k in ["trilha", "trilha_borda", "terra", "rocha", "calcada"]:
		m.set_shader_parameter(k, pal[k])
	var id := str(map.get("id", ""))
	var ceu: Dictionary = SKIES.get(id, SKIES["estrada_velha"])
	m.set_shader_parameter("longe_cor", (ceu["fog"] as Color).lerp(pal["grama"][1], 0.35))
	m.set_shader_parameter("pico", (ceu["fog"] as Color).lightened(0.35))
	m.set_shader_parameter("caverna", pal["caverna"])
	m.set_shader_parameter("areia", 1.0 if id == "arena_prova" else 0.0)
	m.set_shader_parameter("piso", 1.0 if id == "ultima_eclusa" else 0.0)
	m.set_shader_parameter("mapa", Vector2(terrain.w, terrain.h))
	m.set_shader_parameter("calcamento", 1.0 if map.get("city", false) else 0.0)
	m.set_shader_parameter("banda_dura", 0.35)
	m.set_shader_parameter("borda", 0.0)
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)

func _paleta_grama(m: ShaderMaterial, pal: Dictionary) -> void:
	var g: Array = pal["grama"]
	m.set_shader_parameter("grama_sombra", g[0])
	m.set_shader_parameter("grama_meio", g[1])
	m.set_shader_parameter("grama_luz", g[2])
	m.set_shader_parameter("grama_flor", g[3])
	var cp: Array = CAMPO.get(str(map.get("id", "")), [g[2], 0.0])
	m.set_shader_parameter("grama_alt", cp[0])
	m.set_shader_parameter("grama_alt_f", cp[1])

## Relva (tufos do kit em blocos com alcance de visão), canteiros de flores, trevos, samambaias e pedrinhas.
const RELVA := {"oficina_soterrada": 2.6, "galerias_eco": 2.6, "cava_primeira": 2.6, "arena_prova": 0.0, "ultima_eclusa": 0.0,
	"brejo_bombas": 4.0, "canais_eclusa": 3.6, "pedrambar": 3.4, "vau_de_nacar": 3.6}

const PEDACO_RELVA := 10.0

func _build_ground_cover(pal: Dictionary) -> void:
	var id: String = map.get("id", "")
	var dens: float = RELVA.get(id, 4.2)
	var sub: bool = pal["caverna"] > 0.0
	if dens <= 0.0 and not sub:
		return
	if dens > 0.0:
		var malhas := []
		for par in [["natureza/Grass_Common_Short", 1.3], ["natureza/Grass_Wispy_Short", 1.0], ["natureza/Grass_Common_Tall", 1.8]]:
			var gm := ShaderMaterial.new()
			gm.shader = GRASS
			_paleta_grama(gm, pal)
			gm.set_shader_parameter("altura", par[1])
			gm.set_shader_parameter("banda_dura", 0.35)
			gm.set_shader_parameter("borda", 0.0)
			gm.set_meta("kit", par[0])
			malhas.append([RelvaMalhas.malha(par[0]), gm, par[1]])
		var bloco := 20.0
		var cx := -10.0
		while cx < terrain.w + 10.0:
			var cz := -10.0
			while cz < terrain.h + 10.0:
				var listas := [[], [], []]
				for k in int(bloco * bloco * dens):
					var x := cx + rng.randf() * bloco
					var z := cz + rng.randf() * bloco
					var v := livre.relva(x, z)
					if v <= 0.0:
						continue
					if sub and terrain.musgo(x, z) < 0.55:
						continue
					# touceiras: mais alta e mais cheia nas manchas do ruído, rala nas clareiras
					var n := terrain.noise.get_noise_2d(x * 2.3 + 50.0, z * 2.3) * 0.5 + 0.5
					if rng.randf() > 0.40 + n * 0.95:
						continue
					var qual := 0 if rng.randf() < 0.80 else (1 if rng.randf() < 0.55 else 2)
					var alt := lerpf(0.28, 0.70, n) * rng.randf_range(0.75, 1.25) * v
					if qual == 2:
						alt *= 1.5
					if id == "brejo_bombas":
						alt *= 1.25
					var larg := alt / float(malhas[qual][2]) * rng.randf_range(1.5, 2.1)
					var b := Basis(Vector3.UP, rng.randf() * TAU) * Basis.from_scale(Vector3(larg, alt / float(malhas[qual][2]), larg))
					listas[qual].append(Transform3D(b, Vector3(x, livre.altura(x, z) - 0.02, z)))
				# D228: o sorteio segue em blocos de 20 m, mas a placa recebe pedaços menores: fora da tela não custam
				# nada e os do fundo usam a malha simplificada. O tufo some a 46 m (grass.gdshader): daí o alcance.
				for q in 3:
					var pedacos := {}
					for t in listas[q]:
						var c := Vector2i(int((t.origin.x - cx) / PEDACO_RELVA), int((t.origin.z - cz) / PEDACO_RELVA))
						if not pedacos.has(c):
							pedacos[c] = []
						pedacos[c].append(t)
					for l in pedacos.values():
						_multimesh(malhas[q][0], malhas[q][1], l, false, 46.0 + PEDACO_RELVA * 0.75, 0.0)
				cz += bloco
			cx += bloco
	SceneryKit.canteiros(self, map, pal, livre)

func _build_water(pal: Dictionary) -> void:
	for b in map.get("blocked", []):
		var nm: String = b.get("name", "")
		if not ("Lagoa" in nm or "água" in nm or "Cisterna" in nm):
			continue
		var x0 := float(b["x0"])
		var z0 := float(b["z0"])
		var sx := float(b["x1"]) - x0
		var sz := float(b["z1"]) - z0
		# lado encostado na borda do mapa: a água segue pelas colinas, como o leito
		var pz := 60.0 if z0 + sz >= terrain.h - 0.5 else 0.0
		var az := 60.0 if z0 <= 0.5 else 0.0
		var pm := PlaneMesh.new()
		pm.size = Vector2(sx, sz + pz + az)
		pm.subdivide_width = int(sx / 2.0)
		pm.subdivide_depth = int(pm.size.y / 2.0)
		var mi := MeshInstance3D.new()
		mi.mesh = pm
		mi.material_override = mat_agua(pal["agua"], 0.25 if pal["caverna"] > 0.0 else 0.0)
		mi.position = Vector3(x0 + sx / 2.0, nivel_agua(x0 + sx / 2.0, z0 + sz / 2.0), z0 + (sz + pz - az) / 2.0)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		if not "Canal" in nm:
			SceneryKit.margem(self, Rect2(x0, z0, sx, sz), pal, pal["caverna"] > 0.0)

# ---------------- peças soltas ----------------
func _part(parent: Node3D, mesh: Mesh, mat: Material, pos: Vector3, rot := Vector3.ZERO, scl := Vector3.ONE) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot
	mi.scale = scl
	parent.add_child(mi)
	return mi

## Partículas de clima perto da câmera, por mapa (D191): cinza caindo devagar na superfície (o
## nome do mundo), esporos azuis nas Galerias, brasas subindo na Cava e na Última Eclusa, poeira
## fria na Oficina; vapor baixo sobre a água no Brejo e nos Canais. Quads virados para a câmera
## com um disco macio; world.apply_graphics corta pela metade (e tira o vapor) no modo leve.
const MOTES := {
	"default": {"amount": 70, "size": [0.14, 0.22], "color": Color(0.86, 0.83, 0.8, 0.75), "gravity": Vector3(0.1, -0.16, 0.04), "vel": [0.05, 0.25], "dir": Vector3(1, -0.3, 0.3)},
	"brejo_bombas": {"amount": 50, "size": [0.1, 0.16], "color": Color(0.8, 0.92, 0.55, 0.8), "gravity": Vector3(0.05, 0.02, 0), "vel": [0.1, 0.35], "dir": Vector3(1, 0.2, 0.3), "vapor": Color(0.86, 0.96, 0.9, 0.34)},
	"canais_eclusa": {"amount": 60, "size": [0.14, 0.22], "color": Color(0.82, 0.8, 0.78, 0.7), "gravity": Vector3(0.08, -0.12, 0.02), "vel": [0.05, 0.25], "dir": Vector3(1, -0.3, 0.3), "vapor": Color(0.95, 0.95, 0.92, 0.26)},
	"oficina_soterrada": {"amount": 70, "size": [0.08, 0.14], "color": Color(0.6, 0.85, 1.0, 0.85), "gravity": Vector3(0.05, -0.05, 0), "vel": [0.1, 0.4], "dir": Vector3(1, 0.1, 0.3)},
	"galerias_eco": {"amount": 60, "size": [0.1, 0.18], "color": Color(0.55, 0.8, 1.2, 0.9), "gravity": Vector3(0.0, 0.05, 0.0), "vel": [0.05, 0.2], "dir": Vector3(0, 1, 0), "vapor": Color(0.45, 0.6, 1.0, 0.16)},
	"cava_primeira": {"amount": 60, "size": [0.12, 0.2], "color": Color(1.5, 0.7, 0.28, 0.95), "gravity": Vector3(0.05, 0.25, 0.0), "vel": [0.2, 0.6], "dir": Vector3(0, 1, 0)},
	"ultima_eclusa": {"amount": 50, "size": [0.12, 0.2], "color": Color(1.5, 0.66, 0.28, 0.95), "gravity": Vector3(0.05, 0.25, 0.0), "vel": [0.2, 0.6], "dir": Vector3(0, 1, 0)},
	"pedrambar": {"amount": 60, "size": [0.1, 0.16], "color": Color(1.0, 0.95, 0.8, 0.8), "gravity": Vector3(0.05, 0.02, 0), "vel": [0.1, 0.35], "dir": Vector3(1, 0.2, 0.3)},
	"vau_de_nacar": {"amount": 60, "size": [0.1, 0.16], "color": Color(1.0, 0.97, 0.9, 0.8), "gravity": Vector3(0.05, 0.02, 0), "vel": [0.1, 0.35], "dir": Vector3(1, 0.2, 0.3)},
}
var motes_node: CPUParticles3D
var vapor_node: CPUParticles3D
var _motes_amount := 70
var flames := []

## Textura de efeito em tons de cinza usada como transparência (branca, com o cinza no alfa).
static var _fumos := {}
static func fumo(nome: String) -> Texture2D:
	if not _fumos.has(nome):
		var img: Image = (load("res://assets/fx/%s.png" % nome) as Texture2D).get_image()
		if img.is_compressed():
			img.decompress()
		img.clear_mipmaps()
		img.convert(Image.FORMAT_L8)
		var d := img.get_data()
		var o := PackedByteArray()
		o.resize(d.size() * 2)
		for i in d.size():
			o[i * 2] = 255
			o[i * 2 + 1] = d[i]
		var im := Image.create_from_data(img.get_width(), img.get_height(), false, Image.FORMAT_LA8, o)
		im.generate_mipmaps()
		_fumos[nome] = ImageTexture.create_from_image(im)
	return _fumos[nome]

static func _soft_disc() -> GradientTexture2D:
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	g.add_point(0.45, Color(1, 1, 1, 0.55))
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(1.0, 0.5)
	t.width = 32
	t.height = 32
	return t

func _particle_mat(color: Color, tex: Texture2D, near := 5.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_texture = tex
	m.albedo_color = color
	m.vertex_color_use_as_albedo = true   # rampa de cor: nasce e some aos poucos
	m.disable_receive_shadows = true
	# some perto da câmera (sem textura de profundidade: só a distância), senão vira mancha na tela
	m.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA
	m.distance_fade_min_distance = near
	m.distance_fade_max_distance = near * 2.2
	return m

func _build_motes() -> void:
	var id: String = map.get("id", "")
	var pf: Dictionary = MOTES.get(id, MOTES["default"])
	var tex := _soft_disc()
	# o tamanho vai na malha: no renderizador de compatibilidade o billboard de partícula não
	# leva a escala de cada partícula (medido: com escala 0,05 num quad de 1 m saíam discos de 0,5 m)
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * float(pf["size"][1])
	var fade := Gradient.new()
	fade.set_color(0, Color(1, 1, 1, 0))
	fade.set_color(1, Color(1, 1, 1, 0))
	fade.add_point(0.15, Color(1, 1, 1, 1))
	fade.add_point(0.8, Color(1, 1, 1, 1))
	motes_node = CPUParticles3D.new()
	_motes_amount = int(pf["amount"])
	motes_node.amount = _motes_amount
	motes_node.lifetime = 6.0
	motes_node.preprocess = 6.0
	motes_node.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	motes_node.emission_box_extents = Vector3(18, 4, 18)
	motes_node.direction = pf["dir"]
	motes_node.spread = 60.0
	motes_node.gravity = pf["gravity"]
	motes_node.initial_velocity_min = pf["vel"][0]
	motes_node.initial_velocity_max = pf["vel"][1]
	motes_node.scale_amount_min = float(pf["size"][0]) / float(pf["size"][1])
	motes_node.scale_amount_max = 1.0
	# balanço lateral (flocos e esporos não caem em linha reta)
	motes_node.tangential_accel_min = -0.06
	motes_node.tangential_accel_max = 0.06
	motes_node.color_ramp = fade
	motes_node.mesh = quad
	motes_node.material_override = _particle_mat(pf["color"], tex)
	motes_node.local_coords = false
	motes_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(motes_node)
	if pf.has("vapor"):
		# vapor baixo: poucos quads grandes e bem transparentes, rente ao chão e à água
		vapor_node = CPUParticles3D.new()
		vapor_node.amount = 22
		vapor_node.lifetime = 9.0
		vapor_node.preprocess = 9.0
		vapor_node.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		vapor_node.emission_box_extents = Vector3(16, 0.2, 16)
		vapor_node.direction = Vector3(1, 0.4, 0.2)
		vapor_node.spread = 40.0
		vapor_node.gravity = Vector3(0.05, 0.04, 0)
		vapor_node.initial_velocity_min = 0.05
		vapor_node.initial_velocity_max = 0.15
		vapor_node.color_ramp = fade
		var big := QuadMesh.new()
		big.size = Vector2(7.0, 4.5)
		vapor_node.mesh = big
		vapor_node.material_override = _particle_mat(pf["vapor"], fumo("smoke_07"), 7.0)
		vapor_node.local_coords = false
		vapor_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(vapor_node)

## Modo leve: metade das partículas e sem vapor.
func set_light_mode(light: bool) -> void:
	if motes_node and motes_node.amount != (_motes_amount / 2 if light else _motes_amount):
		motes_node.amount = _motes_amount / 2 if light else _motes_amount
	if vapor_node:
		vapor_node.visible = not light
		vapor_node.emitting = not light

func follow(focus: Vector3) -> void:
	if motes_node:
		motes_node.global_position = focus + Vector3(0, 2.5, 0)
	if vapor_node:
		# acima do chão e da lâmina d'água (-0,38): rente a 0,3 m, os quads de 3 m eram cortados
		# em linha reta pelo terreno e sumiam embaixo da água da lagoa
		vapor_node.global_position = Vector3(focus.x, maxf(height(focus.x, focus.z), -0.38) + 0.9, focus.z)

func _process(delta: float) -> void:
	_t += delta
	if _valve_spin >= 0 and _valve_spin < valve_wheels.size():
		(valve_wheels[_valve_spin] as Node3D).rotate_object_local(Vector3.FORWARD, delta * 6.0)
	if alarm_light:
		alarm_light.light_energy = (0.6 + 0.9 * absf(sin(_t * 4.0))) if _alarm else 0.5
		_tint_alarm()
	if fire_light:
		fire_light.light_energy = 1.4 + sin(_t * 13.0) * 0.15 + sin(_t * 7.3) * 0.2 + randf() * 0.1
	for i in flames.size():
		var f: Node3D = flames[i]
		f.scale = Vector3(1.0 + sin(_t * 17.0 + i) * 0.08, 1.0 + sin(_t * 11.0 + i * 2.0) * 0.18, 1.0 + cos(_t * 15.0 + i) * 0.08)

# ---------------- céu e ambiente ----------------
## Luz de cada mapa (D214). sun: cor do sol; ambient: cor da sombra (violeta-azulada, nunca preta); fog: aguada da
## distância; top/meio/horizon: faixas do céu; under = embaixo da terra (fundo de cor em vez de céu).
const SKIES := {
	"estrada_velha": {"sun": Color("#ffe9bc"), "ambient": Color("#8f97cf"), "top": Color("#4a9ad8"), "meio": Color("#8fcbe6"), "horizon": Color("#fdeccb"), "ground": Color("#a9c9a4"), "fog": Color("#bfe0dc"), "cloud_lit": Color("#fffaf0"), "cloud_shade": Color("#b4b8e4"), "cover": 0.5},
	"brejo_bombas": {"sun": Color("#fff0b8"), "ambient": Color("#7c8ccc"), "top": Color("#6a94bc"), "meio": Color("#a4c8c8"), "horizon": Color("#e6e8c4"), "ground": Color("#7ca698"), "fog": Color("#a8d0bc"), "cloud_lit": Color("#f4f4e0"), "cloud_shade": Color("#9aa4cc"), "cover": 0.62},
	"oficina_soterrada": {"sun": Color("#ffdcb8"), "ambient": Color("#7c88cc"), "top": Color("#584a84"), "meio": Color("#a4749c"), "horizon": Color("#f4b48c"), "ground": Color("#84647c"), "fog": Color("#40406c"), "cloud_lit": Color("#ffd4ac"), "cloud_shade": Color("#8468a0"), "cover": 0.55},
	"pedrambar": {"sun": Color("#ffe4b0"), "ambient": Color("#9698cc"), "top": Color("#4e9cd8"), "meio": Color("#98cee4"), "horizon": Color("#ffecc4"), "ground": Color("#b4cc9c"), "fog": Color("#cfe2d8"), "cloud_lit": Color("#fffaf0"), "cloud_shade": Color("#bcbce4"), "cover": 0.45},
	"vau_de_nacar": {"sun": Color("#fff0d4"), "ambient": Color("#98a2dc"), "top": Color("#5aa6e0"), "meio": Color("#a4d4ee"), "horizon": Color("#ffe8e0"), "ground": Color("#b0d0cc"), "fog": Color("#cfe4ec"), "cloud_lit": Color("#ffffff"), "cloud_shade": Color("#bcc4f0"), "cover": 0.45},
	"galerias_eco": {"sun": Color("#ffe2c0"), "ambient": Color("#8a84bc"), "top": Color("#2c3470"), "meio": Color("#4c5ca0"), "horizon": Color("#7c94cc"), "ground": Color("#3c4478"), "fog": Color("#383460"), "cloud_lit": Color("#9cb4ec"), "cloud_shade": Color("#4c5898"), "cover": 0.6},
	"canais_eclusa": {"sun": Color("#ffe8bc"), "ambient": Color("#8696cc"), "top": Color("#5c94c0"), "meio": Color("#a0c8d0"), "horizon": Color("#f4e4c4"), "ground": Color("#8cb0a4"), "fog": Color("#b0d2cc"), "cloud_lit": Color("#fcf6ec"), "cloud_shade": Color("#a4b0d8"), "cover": 0.58},
	"cava_primeira": {"sun": Color("#ffcc9c"), "ambient": Color("#7c74b4"), "top": Color("#40284c"), "meio": Color("#7c4460"), "horizon": Color("#d47c5c"), "ground": Color("#583454"), "fog": Color("#4c2a2c"), "cloud_lit": Color("#f0a07c"), "cloud_shade": Color("#6c4468"), "cover": 0.6},
	"ultima_eclusa": {"sun": Color("#ffc898"), "ambient": Color("#7c74b4"), "top": Color("#38244c"), "meio": Color("#6c3c60"), "horizon": Color("#c06c5c"), "ground": Color("#4c3050"), "fog": Color("#482830"), "cloud_lit": Color("#e08c74"), "cloud_shade": Color("#5c3c64"), "cover": 0.7},
	"arena_prova": {"sun": Color("#ffe8c8"), "ambient": Color("#a08cc8"), "top": Color("#5c7cc4"), "meio": Color("#c8a4c4"), "horizon": Color("#ffd0a0"), "ground": Color("#d4a88c"), "fog": Color("#f0ccac"), "cloud_lit": Color("#fff0d4"), "cloud_shade": Color("#c494bc"), "cover": 0.5},
}

## Ajustes por mapa. Névoa por profundidade: limpa até um pouco além do personagem (o início acompanha o zoom em
## world.gd) e cheia em fog_end; fog_max é a opacidade máxima. Névoa de altura só abaixo de fog_height.
const LOOK_DEFAULT := {"fog_end": 230.0, "fog_max": 0.55, "fog_curve": 1.8, "fog_height": -40.0, "fog_height_density": 0.0,
	"sun_energy": 0.98, "amb_energy": 0.50, "contrast": 1.10, "saturation": 1.04, "under": false, "glow": 0.28, "sol": Vector2(-50, -40), "gente": 0.30}
const LOOK := {
	"brejo_bombas": {"fog_end": 130.0, "fog_max": 0.7, "fog_curve": 1.2, "fog_height": -0.3, "fog_height_density": 0.10, "sun_energy": 1.04, "amb_energy": 0.52, "contrast": 1.10, "saturation": 1.12, "sol": Vector2(-36, -72)},
	"oficina_soterrada": {"fog_end": 95.0, "fog_max": 0.9, "fog_curve": 1.1, "sun_energy": 0.50, "amb_energy": 0.60, "contrast": 1.08, "saturation": 1.12, "under": true, "glow": 0.7, "sol": Vector2(-42, -78)},
	"pedrambar": {"fog_end": 230.0, "fog_max": 0.6, "sun_energy": 1.0, "sol": Vector2(-46, -62)},
	"vau_de_nacar": {"fog_end": 220.0, "fog_max": 0.6, "sun_energy": 1.06, "sol": Vector2(-52, -18)},
	"galerias_eco": {"fog_end": 88.0, "fog_max": 0.94, "fog_curve": 1.0, "sun_energy": 0.62, "amb_energy": 0.58, "under": true, "glow": 0.85, "sol": Vector2(-62, -30), "gente": 0.34},
	"canais_eclusa": {"fog_end": 135.0, "fog_max": 0.8, "fog_height": -0.3, "fog_height_density": 0.10, "sun_energy": 1.06, "sol": Vector2(-40, -58)},
	"cava_primeira": {"fog_end": 80.0, "fog_max": 0.95, "fog_curve": 1.0, "sun_energy": 0.68, "amb_energy": 0.64, "contrast": 1.08, "saturation": 1.08, "under": true, "glow": 0.85, "sol": Vector2(-54, -66), "gente": 0.40},
	"ultima_eclusa": {"fog_end": 80.0, "fog_max": 0.94, "fog_curve": 1.0, "sun_energy": 0.66, "amb_energy": 0.60, "contrast": 1.08, "saturation": 1.08, "under": true, "glow": 0.85, "sol": Vector2(-56, -52), "gente": 0.40},
	"arena_prova": {"fog_end": 170.0, "sun_energy": 0.92, "amb_energy": 0.52, "sol": Vector2(-38, -64)},
}

static func look(map_id: String) -> Dictionary:
	var d: Dictionary = LOOK_DEFAULT.duplicate()
	d.merge(LOOK.get(map_id, {}), true)
	return d

static func sun_color(map_id: String) -> Color:
	return SKIES.get(map_id, SKIES["estrada_velha"])["sun"]

## Sol do mapa: alto e de lado, com sombra de borda bem macia até onde a câmera de jogo enxerga.
static func setup_sun(sun: DirectionalLight3D, map_id: String) -> void:
	var ang: Vector2 = look(map_id)["sol"]
	sun.rotation_degrees = Vector3(ang.x, ang.y, 0)
	sun.light_color = sun_color(map_id)
	sun.light_energy = float(look(map_id)["sun_energy"])
	sun.light_angular_distance = 0.0   # com ângulo, a penumbra das peças finas sai pontilhada
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	# câmera a uns 20 m: a segunda faixa (15 a 27 m) é a do personagem e fica com mais pontos por metro
	# (D227: a sombra ia a 75 m; dali em diante só há neblina. As faixas guardam as mesmas distâncias em metros)
	sun.directional_shadow_split_1 = 0.26
	sun.directional_shadow_split_2 = 0.47
	sun.directional_shadow_split_3 = 0.72
	sun.directional_shadow_max_distance = 58.0
	sun.directional_shadow_blend_splits = true
	sun.shadow_bias = 0.05
	sun.shadow_normal_bias = 1.2
	sun.shadow_blur = 0.75

## Sombra da câmera de jogo: uma faixa só, do tamanho do que a tela mostra. As quatro faixas se sobrepunham (com
## a mistura entre elas, cada peça era desenhada até quatro vezes) e a primeira cobria o ar entre a câmera e o chão; com
## o atlas inteiro numa faixa, o ponto da sombra em volta do personagem fica do mesmo tamanho ou menor que antes.
## alto: altura da câmera sobre o chão; incl: inclinação (rad); dist: da câmera ao personagem.
static func sombra_de_jogo(sun: DirectionalLight3D, alto: float, incl: float, dist: float, fov := 45.0) -> void:
	# profundidade em que o topo da tela encontra o chão (1 m abaixo, para os baixios), com a folga do esmaecer
	var meio := deg_to_rad(fov * 0.5)
	var teto := maxf(58.0, dist * 1.3)
	var a := incl - meio
	var ate := teto if a < 0.05 else minf((alto + 1.0) * cos(meio) / sin(a) / 0.95, teto)
	# em degraus e com folga na volta: mudar o alcance ou o corte muda a grade dos pontos da sombra
	var agora := sun.directional_shadow_max_distance
	var era_perto := sun.directional_shadow_mode == DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	# câmera baixa e colada: uma faixa para o personagem e outra para o fundo
	var perto := dist < (15.0 if era_perto else 14.0) and ate > (31.0 if era_perto else 34.0)
	var modo := DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS if perto else DirectionalLight3D.SHADOW_ORTHOGONAL
	var alcance := agora
	if sun.directional_shadow_mode != modo or ate > agora or ate < agora - 5.0:
		alcance = ceilf(ate / 2.0) * 2.0
	var esmaece := 0.8 if ate >= teto else 0.95
	if sun.directional_shadow_mode == modo and alcance == agora and is_equal_approx(sun.directional_shadow_fade_start, esmaece) \
			and (not perto or absf((dist + 6.0) / alcance - sun.directional_shadow_split_1) < 0.04):
		return
	sun.directional_shadow_mode = modo
	sun.directional_shadow_max_distance = alcance
	sun.directional_shadow_split_1 = (dist + 6.0) / alcance
	sun.directional_shadow_fade_start = esmaece
	# mesma maciez e mesmo descolamento em centímetros que as faixas de antes tinham à distância do personagem
	var ponto := 1.85 * (alcance if not perto else (dist + 6.0) * 1.5) / 4096.0
	var antes := remap(clampf(dist, 13.0, 21.0), 13.0, 21.0, 0.0136, 0.0244) if dist < 21.0 else remap(clampf(dist, 26.0, 48.0), 26.0, 48.0, 0.0244, 0.047)
	sun.shadow_blur = clampf(0.75 * antes / ponto, 0.6, 1.5)
	sun.shadow_bias = 0.05 * 70.0 / (1.85 * alcance + 20.0) / maxf(1.0, sun.shadow_blur)

## Luz ambiente dos materiais unshaded (personagens VRM; global ambient_tint, D190): a cor ambiente do mapa numa
## fração fixa, para acompanhar o clima do lugar sem lavar o personagem.
static func char_ambient(map_id: String) -> Color:
	var c: Color = SKIES.get(map_id, SKIES["estrada_velha"])["ambient"]
	var k: float = look(map_id)["gente"]
	return Color(c.r * k, c.g * k, c.b * k)

static func environment(map_id: String) -> Environment:
	var cfg: Dictionary = SKIES.get(map_id, SKIES["estrada_velha"])
	var lk := look(map_id)
	var e := Environment.new()
	if lk["under"]:
		# embaixo da terra: sem nuvens; o fundo é a própria névoa, um pouco mais escura
		e.background_mode = Environment.BG_COLOR
		e.background_color = (cfg["fog"] as Color).darkened(0.18)
	else:
		var sky := Sky.new()
		var sm := ShaderMaterial.new()
		sm.shader = SKY
		sm.set_shader_parameter("top_color", cfg["top"])
		sm.set_shader_parameter("mid_color", cfg["meio"])
		sm.set_shader_parameter("horizon_color", cfg["horizon"])
		sm.set_shader_parameter("ground_color", (cfg["ground"] as Color).lerp(cfg["fog"], 0.6))
		sm.set_shader_parameter("cloud_lit", cfg["cloud_lit"])
		sm.set_shader_parameter("cloud_shade", cfg["cloud_shade"])
		sm.set_shader_parameter("cloud_cover", cfg["cover"])
		sky.sky_material = sm
		sky.radiance_size = Sky.RADIANCE_SIZE_32
		# o ambiente vem de cor e não há reflexo: a radiância do céu não precisa ser refeita a cada quadro
		sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL
		e.background_mode = Environment.BG_SKY
		e.sky = sky
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = cfg["ambient"]
	e.ambient_light_energy = lk["amb_energy"]
	e.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	e.fog_enabled = true
	e.fog_mode = Environment.FOG_MODE_DEPTH
	e.fog_light_color = cfg["fog"]
	e.fog_density = lk["fog_max"]
	e.fog_depth_begin = 24.0   # world.gd acompanha o zoom
	e.fog_depth_end = lk["fog_end"]
	e.fog_depth_curve = lk["fog_curve"]
	e.fog_height = lk["fog_height"]
	e.fog_height_density = lk["fog_height_density"]
	e.fog_sky_affect = 0.06
	# D214: sem curva de filme. O AgX (D213) desbota os meios-tons, que é justamente onde mora a tinta; as cores já
	# saem dos shaders na faixa certa, então o tom é linear e a paleta chega à tela como foi escolhida.
	e.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	e.tonemap_exposure = 1.0
	# D213: oclusão e luz indireta de tela e névoa volumétrica leve, só no Forward+; world.apply_graphics desliga no
	# modo leve. A oclusão entra larga e fraca, como uma aguada no pé das coisas.
	e.ssao_enabled = true
	e.ssao_radius = 0.9
	e.ssao_intensity = 2.4
	e.ssao_power = 1.5
	e.ssao_detail = 0.5
	e.ssao_light_affect = 0.22
	# sem luz indireta de tela (D227): a 0,35 mal se via e custava um passe inteiro da placa
	e.ssil_enabled = false
	e.ssil_radius = 4.0
	e.ssil_intensity = 0.35
	e.sdfgi_enabled = false
	e.ssr_enabled = false
	# sem névoa volumétrica (D226): era quase invisível (densidade 0,001 a 0,0025) e ligava e desligava um passe inteiro
	# da placa a cada troca de mapa; a névoa por distância e por altura faz o papel dela
	e.volumetric_fog_enabled = false
	e.adjustment_enabled = true
	e.adjustment_contrast = lk["contrast"]
	e.adjustment_saturation = lk["saturation"]
	# brilho nos emissivos e um véu macio nas luzes mais claras
	e.glow_enabled = true
	e.glow_intensity = lk["glow"]
	e.glow_strength = 1.0
	e.glow_bloom = 0.0
	e.glow_hdr_threshold = 1.05
	e.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	for i in range(1, 8):
		e.set("glow_levels/%d" % i, 1.0 if i in [2, 3, 4, 5] else 0.0)
	return e


# ---------------- A Última Eclusa ----------------
var gate_doors := {}    # id -> Node3D da folha da comporta (sobe/desce com o progresso)
var valve_wheels := []  # rodas das válvulas (giram no aviso)
var valve_rings := []

## Câmara do Custódio: paredes de metal, trilhas de descarga no piso (as linhas da fase 2),
## quatro válvulas e três comportas de saída com contador.
func _eclusa_chamber() -> void:
	var w: float = terrain.w
	var h: float = terrain.h
	var op := {"pedra": Color(0.96, 0.78, 0.70), "altura_tom": 4.0}
	for sd in [[Vector2(0.4, 0.4), Vector2(w - 0.4, 0.4)], [Vector2(w - 0.4, 0.4), Vector2(w - 0.4, h - 0.4)], [Vector2(w - 0.4, h - 0.4), Vector2(0.4, h - 0.4)], [Vector2(0.4, h - 0.4), Vector2(0.4, 0.4)]]:
		var a: Vector2 = sd[0]
		var b: Vector2 = sd[1]
		var len := a.distance_to(b)
		var dir := (b - a) / len
		var horizontal := absf(dir.y) < 0.5
		var n := int(len / 4.0)
		for k in n:
			var c := a + dir * (k + 0.5) * (len / n)
			var skip := false
			for g in map.get("gates", []):
				if c.distance_to(Vector2(float(g["x"]), float(g["z"]))) < 3.0:
					skip = true
			if c.y < 1.5 and absf(c.x - w / 2.0) < 3.0:
				skip = true # entrada
			if skip:
				continue
			var giro := 0.0 if horizontal else 90.0
			var pd := Vector2(w, h) * 0.5 - c
			pd = Vector2(0, signf(pd.y)) if horizontal else Vector2(signf(pd.x), 0)
			var g2 := rad_to_deg(atan2(pd.x, pd.y))
			put("masmorra/" + ("wall_gated" if k % 4 == 2 else ("wall_cracked" if k % 5 == 1 else "wall")), em(Vector3(c.x, -0.05, c.y), giro, Vector3((len / n + 0.04) / 4.6, 1.35, 1.3)), op)
			if k % 2 == 0:
				put("ruinas/coluna", em(Vector3(c.x + pd.x * 0.7, -0.05, c.y + pd.y * 0.7), g2, Vector3(0.9, 1.3, 0.9)), op)
			else:
				put("masmorra/torch_mounted", em(Vector3(c.x + pd.x * 0.75, 2.4, c.y + pd.y * 0.75), g2, 1.3), {}, false)
				SceneryKit.chama(self, Vector3(c.x + pd.x * 1.1, 3.5, c.y + pd.y * 1.1), 0.7, false)
				var lt := OmniLight3D.new()
				lt.light_color = Color("#ff9a48")
				lt.light_energy = 2.4
				lt.omni_range = 9.0
				lt.light_specular = 0.0
				lt.position = Vector3(c.x + pd.x * 1.6, 3.4, c.y + pd.y * 1.6)
				add_child(lt)
	_eclusa_entorno(w, h)
	# trilhas metálicas do piso (onde as descargas passam)
	var strips := []
	for v in [8.0, 16.0, 24.0, 32.0, 40.0]:
		strips.append([Gear.box(Vector3(w - 2.0, 0.05, 0.35)), xf(Vector3(w / 2.0, 0.03, v))])
		strips.append([Gear.box(Vector3(0.35, 0.05, h - 2.0)), xf(Vector3(v, 0.03, h / 2.0))])
	var sm := MeshInstance3D.new()
	sm.mesh = merge(strips)
	sm.material_override = tinta(Color("#e8b878"), "", 0.3, Color(0.10, 0.06, 0.03))
	sm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(sm)
	# válvulas: cano, roda e anel âmbar no chão
	for v in map.get("valves", []):
		var p := Vector3(float(v["x"]), 0, float(v["z"]))
		var to_c := Vector2(w / 2.0 - p.x, h / 2.0 - p.z).normalized()
		put("masmorra/column", em(p + Vector3(-to_c.x, 0, -to_c.y) * 1.0, 45.0, Vector3(1.2, 2.7 / MM.caixa("masmorra/column").size.y, 1.2)), {"tinta": Color(0.9, 0.66, 0.5)})
		var wheel := Node3D.new()
		wheel.position = p + Vector3(0, 1.6, 0)
		wheel.rotation.y = atan2(to_c.x, to_c.y)
		add_child(wheel)
		var roda := MeshInstance3D.new()
		roda.mesh = MM.mesh("kenney/town/wheel", {"cores": {"*": Color("#e8a868")}, "tri": "T_Trim_Metal.jpg", "tri_esc": 0.5})
		var rc := roda.mesh.get_aabb()
		var rb := Basis(Vector3.UP, 0.0 if rc.size.z < rc.size.x else PI / 2.0) * Basis.from_scale(Vector3.ONE * 1.7 / rc.size.y)
		roda.transform = Transform3D(rb, -(rb * rc.get_center()))
		wheel.add_child(roda)
		valve_wheels.append(wheel)
		var ring := TorusMesh.new()
		ring.inner_radius = 2.2
		ring.outer_radius = 2.5
		ring.rings = 40
		var rm := StandardMaterial3D.new()
		rm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		rm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		rm.albedo_color = Color(1.0, 0.7, 0.2, 0.0)
		var rmi := _part(self, ring, rm, p + Vector3(0, 0.08, 0), Vector3.ZERO, Vector3(1, 0.1, 1))
		valve_rings.append(rmi)
	# comportas de saída
	for g in map.get("gates", []):
		var gp := Vector3(float(g["x"]), 0, float(g["z"]))
		var root := Node3D.new()
		root.position = gp
		var along_x: bool = absf(gp.z - h) < 2.0 or gp.z < 2.0
		root.rotation.y = 0.0 if along_x else PI / 2.0
		add_child(root)
		var rt := root.transform
		for k in [-1.0, 1.0]:
			put("masmorra/pillar_decorated", rt * em(Vector3(k * 2.7, -0.05, 0), 0.0, Vector3(1.2, 2.3, 1.2)), op)
		put("masmorra/barrier", rt * em(Vector3(0, 10.0, 0), 0.0, Vector3(1.5, 0.8, 2.4)), op)
		var door := Node3D.new()
		door.position.y = 10.0
		root.add_child(door)
		# a folha: tábuas em pé com cintas de ferro, peças do kit de vila
		var folha := []
		for a in 2:
			for b in 2:
				for f in [90.0, -90.0]:
					folha.append(Transform3D(Basis(Vector3.RIGHT, deg_to_rad(f)) * Basis.from_scale(Vector3(1.1, 1.0, 1.2)), Vector3(-1.1 + a * 2.2, -1.2 - b * 2.4, 0.04 * signf(f))))
		for t in folha:
			var mi := _part(door, MM.mesh("vila/Floor_WoodDark", {"tinta": Color(1.1, 0.75, 0.55)}), null, Vector3.ZERO)
			mi.transform = t
		for k in 4:
			var ci := _part(door, MM.mesh("vila/Corner_Exterior_Wood", {"tinta": Color(0.55, 0.48, 0.5)}), null, Vector3.ZERO)
			ci.transform = Transform3D(Basis(Vector3.BACK, PI / 2.0) * Basis.from_scale(Vector3(1.0, 1.5, 1.5)), Vector3(2.25, -0.5 - k * 1.2, 0))
		gate_doors[g["id"]] = door
	# luz vermelha de alarme
	var l := OmniLight3D.new()
	l.light_color = Color("#ff6a3a")
	l.light_energy = 1.0
	l.omni_range = 34.0
	l.position = Vector3(w / 2.0, 9.0, h / 2.0)
	add_child(l)
	alarm_light = l

## Em volta da câmara: um lago de brasa entre penhascos, com colunas e pontas de rocha contra o escuro.
func _eclusa_entorno(w: float, h: float) -> void:
	var pm := PlaneMesh.new()
	pm.size = Vector2(w + 120.0, h + 120.0)
	var mi := MeshInstance3D.new()
	mi.mesh = pm
	mi.material_override = mat_lava()
	mi.position = Vector3(w / 2.0, -1.6, h / 2.0)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	var rk := {"pedra": Color(0.86, 0.68, 0.60), "altura_tom": 5.0}
	for k in 56:
		var a := k * 2.39996
		var r := 32.0 + fmod(k * 7.3, 26.0)
		var q := Vector2(w / 2.0 + cos(a) * r * 1.15, h / 2.0 + sin(a) * r * 1.15)
		if terrain.outside_dist(q.x, q.y) < 5.0:
			continue
		var id: String = ["rochas/penhasco_1", "rochas/pontas_3", "rochas/penhasco_3", "rochas/pontas_5", "ruinas/coluna_quebrada", "rochas/laje_1"][k % 6]
		put(id, em(Vector3(q.x, -2.4, q.y), k * 77.0, 1.0 + fmod(k * 0.37, 0.8) + (0.6 if id.begins_with("ruinas") else 0.0)), rk, r < 44.0)
	# quatro guardiões de pedra atrás dos cantos, mais altos que o muro
	for c in [Vector2(-5.0, -5.0), Vector2(w + 5.0, -5.0), Vector2(-5.0, h + 5.0), Vector2(w + 5.0, h + 5.0)]:
		var d: Vector2 = Vector2(w, h) * 0.5 - c
		put("ruinas/farol", em(Vector3(c.x, -2.2, c.y), rad_to_deg(atan2(d.x, d.y)), 2.3), rk)
	for k in 10:
		var l := OmniLight3D.new()
		l.light_color = Color("#ff8438")
		l.light_energy = 4.0
		l.omni_range = 16.0
		l.light_specular = 0.0
		l.position = Vector3(w / 2.0 + cos(k * TAU / 10.0) * 35.0, 1.0, h / 2.0 + sin(k * TAU / 10.0) * 35.0)
		add_child(l)

var alarm_light: OmniLight3D
var _valve_spin := -1
var _alarm := false
var _alarm_tinted := false

## Fase 3 do Custódio (D190): o pulso vermelho do alarme também chega aos personagens (luz ambiente global, no máximo
## 30% na direção do vermelho do alarme), que antes ficavam com a luz de sempre no meio da câmara pulsando. Volta à
## luz do mapa quando o alarme desliga.
func _tint_alarm() -> void:
	if _alarm:
		var base := char_ambient(str(map.get("id", "")))
		var f := 0.3 * clampf((alarm_light.light_energy - 0.6) / 0.9, 0.0, 1.0)
		var red := Color(alarm_light.light_color.r * 0.4, alarm_light.light_color.g * 0.4, alarm_light.light_color.b * 0.4)
		RenderingServer.global_shader_parameter_set("ambient_tint", base.lerp(red, f))
		_alarm_tinted = true
	elif _alarm_tinted:
		_alarm_tinted = false
		RenderingServer.global_shader_parameter_set("ambient_tint", char_ambient(str(map.get("id", ""))))

## Estado do chefe vindo do servidor (evento boss).
func on_boss(m: Dictionary) -> void:
	if m.get("gates", null) != null:
		for g in m["gates"]:
			var door: Node3D = gate_doors.get(g["id"], null)
			if door:
				var tw := create_tween()
				# aberta: folha recolhida no alto (y 10); fechada: encosta no chão (y 4,8)
				tw.tween_property(door, "position:y", lerpf(10.0, 4.8, float(g["progress"])), 0.45)
				door.set_meta("progress", float(g["progress"]))
	_alarm = m.get("phase", 1) == 3
	var v = m.get("valve", null)
	_valve_spin = -1
	for i in valve_rings.size():
		var mat: StandardMaterial3D = valve_rings[i].material_override
		var on: bool = v != null and int(v.get("i", -1)) == i and v.get("state", "") in ["warning", "venting"]
		mat.albedo_color.a = 0.0 if not on else (0.85 if v["state"] == "venting" else 0.45)
		if on:
			_valve_spin = i
	if m.get("state", "") in ["reset", "victory"]:
		_alarm = false
		for door in gate_doors.values():
			(door as Node3D).position.y = 10.0
