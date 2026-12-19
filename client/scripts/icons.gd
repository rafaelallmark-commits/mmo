extends Node
## Ícones dos itens (D192, etapa 3): cada ícone é a MESMA malha que o item tem no mundo (skins.gd → gear.gd: armas,
## peças de armadura, mão secundária) fotografada numa SubViewport 128×128 de fundo transparente, câmera ortográfica
## em 3/4 e luz fixa, e reduzida a 64×64. Joias, tônicos, materiais, itens de missão e o mapa têm desenho próprio
## aqui (procedural, como o resto). Nada vem de arquivo de arte; nada muda em data/items.json.
##
## Uso: Icons.texture(defId) devolve na hora uma ImageTexture PERMANENTE daquele item. Enquanto o ícone não fica pronto
## ela mostra a silhueta do tipo (arma, cabeça, anel...); quando fica, a mesma textura recebe a imagem (set_image), e
## tudo o que a usa (bolsa, boneco, loja, dica) se atualiza sozinho. A fila faz 1 ícone por quadro no jogo (a
## vitrine --iconsheet faz vários). Cache em memória (64×64, ~16 KB cada) e em disco: user://icon_cache/<versão>/.
## O refino não muda o ícone (o selo "+N" é desenhado no canto pela célula, cell()).
##
## Este script é estático com um nó auxiliar (criado sozinho na primeira fila), que guarda as SubViewports.

const Gear := preload("res://scripts/gear.gd")
const Skins := preload("res://scripts/skins.gd")
const Theme_ := preload("res://scripts/ui_theme.gd")
const BuildInfo := preload("res://scripts/build_info.gd")
const TOON_VC := preload("res://shaders/toon_vc.gdshader")
const OUTLINE := preload("res://shaders/outline.gdshader")

## Suba quando o desenho de algum item mudar: o cache em disco é por versão (e pela versão do cliente).
const VERSION := 1
const RENDER := 128
const SIZE := 64
const LONG := {"spear_2h": 0.5, "javelin": 0.55, "staff_2h": 0.55}
const WEAPONS := ["sword_1h", "sword_2h", "axe_1h", "axe_2h", "hammer_1h", "claw", "spear_2h", "staff_2h", "bow", "javelin", "wand", "scepter"]

static var _tex := {}        # defId -> ImageTexture (permanente; recebe a imagem quando o ícone fica pronto)
static var _done := {}       # defId -> true (feito ou lido do disco)
static var _queue: Array = []
static var _queued := {}
static var _node = null      # nó auxiliar (este script instanciado) com as SubViewports
static var _sil := {}        # tipo -> Image (silhueta provisória)
static var _mats := {}
## Quantos ícones novos por quadro (jogo: 1; vitrine: vários) e se usa o cache em disco.
static var per_frame := 1
static var use_disk := true
## Medições (vitrine e --perf): ícones feitos e lidos, tempo de montagem (CPU) por ícone e do trabalho por quadro.
static var stats := {"rendered": 0, "loaded": 0, "build_ms_max": 0.0, "build_ms_total": 0.0, "frame_ms_max": 0.0, "read_ms_max": 0.0}

# ---------------- API ----------------

## A textura do ícone (permanente). Pede o ícone se ainda não existe.
static func texture(def_id: String) -> ImageTexture:
	if _tex.has(def_id):
		return _tex[def_id]
	var t := ImageTexture.create_from_image(silhouette(kind_of(def_id)))
	_tex[def_id] = t
	_enqueue(def_id)
	return t

static func is_ready(def_id: String) -> bool:
	return _done.has(def_id)

static func pending() -> int:
	return _queue.size() + (_node.busy() if _node != null and is_instance_valid(_node) else 0)

## Aquecimento (tela Carregando): põe na fila os ícones dos itens do personagem.
static func warm(ids: Array) -> void:
	for id in ids:
		if str(id) != "":
			texture(str(id))

## Esquece tudo da memória (a vitrine e o --perf medem a primeira vez); com disk, apaga também o cache em disco.
static func reset(disk := false) -> void:
	_tex.clear()
	_done.clear()
	_queue.clear()
	_queued.clear()
	for k in stats.keys():
		stats[k] = 0 if stats[k] is int else 0.0
	if disk:
		var d := DirAccess.open(_dir())
		if d != null:
			for f in d.get_files():
				d.remove(f)

## Tipo do item para a silhueta e para o enquadramento.
static func kind_of(def_id: String) -> String:
	var d: Dictionary = Skins.items.get(def_id, {})
	var fam := str(d.get("family", Skins.family_of(def_id)))
	var slot = d.get("slot", null)
	if Skins.ARMOR.has(fam):
		return Skins.armor_slot(fam)
	if fam in Skins.OFFHAND:
		return "offhand"
	if fam in ["ring", "amulet", "potion", "map", "quest"]:
		return fam
	if fam == "material":
		return "material"
	if str(d.get("kind", "")) == "weapon" or slot == "weapon" or fam in WEAPONS:
		return "weapon"
	return "material"

static func _available() -> bool:
	return DisplayServer.get_name() != "headless" and Engine.get_main_loop() is SceneTree

static func _enqueue(def_id: String) -> void:
	if _queued.has(def_id) or _done.has(def_id) or not _available():
		return
	_queued[def_id] = true
	_queue.append(def_id)
	if _node == null or not is_instance_valid(_node):
		_node = load("res://scripts/icons.gd").new()
		_node.name = "Icons"
		(Engine.get_main_loop() as SceneTree).root.add_child.call_deferred(_node)

static func _dir() -> String:
	return "user://icon_cache/%d-%s" % [VERSION, BuildInfo.version().validate_filename()]

static func _path(def_id: String) -> String:
	return _dir().path_join(def_id.validate_filename() + ".png")

## Apaga as pastas de versões antigas do cache.
static func _prune_old() -> void:
	DirAccess.make_dir_recursive_absolute(_dir())
	var root := DirAccess.open("user://icon_cache")
	if root == null:
		return
	var keep := _dir().get_file()
	for sub in root.get_directories():
		if sub == keep:
			continue
		var d := DirAccess.open("user://icon_cache".path_join(sub))
		if d != null:
			for f in d.get_files():
				d.remove(f)
		root.remove(sub)

# ---------------- o nó auxiliar ----------------
var _slots := []     # [{vp, cam, pivot, id, model, t}]

func busy() -> int:
	var n := 0
	for s in _slots:
		if str(s["id"]) != "":
			n += 1
	return n

func _ready() -> void:
	process_priority = 100
	_prune_old()

func _slot() -> Dictionary:
	for s in _slots:
		if str(s["id"]) == "":
			return s
	if _slots.size() >= per_frame:
		return {}
	var vp := SubViewport.new()
	vp.size = Vector2i(RENDER, RENDER)
	vp.transparent_bg = true
	vp.own_world_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	vp.render_target_clear_mode = SubViewport.CLEAR_MODE_ALWAYS
	add_child(vp)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_CLEAR_COLOR
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.5, 0.48, 0.55)
	e.ambient_light_energy = 0.8
	e.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	env.environment = e
	vp.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.light_color = Color(1.0, 0.97, 0.92)
	sun.light_energy = 1.15
	sun.shadow_enabled = false
	# de cima, da esquerda e da frente
	sun.basis = Basis.looking_at(Vector3(0.55, -0.75, -0.6).normalized(), Vector3.UP)
	vp.add_child(sun)
	# contraluz fraca de trás e da direita: separa do fundo escuro as peças escuras (Aço Fundo, Fundadores)
	var back := DirectionalLight3D.new()
	back.light_color = Color(0.85, 0.9, 1.0)
	back.light_energy = 0.4
	back.shadow_enabled = false
	back.basis = Basis.looking_at(Vector3(-0.5, -0.3, 0.8).normalized(), Vector3.UP)
	vp.add_child(back)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.position = Vector3(0, 0, 6)
	cam.near = 0.05
	cam.far = 14.0
	cam.current = true
	vp.add_child(cam)
	var pivot := Node3D.new()
	vp.add_child(pivot)
	var s := {"vp": vp, "cam": cam, "pivot": pivot, "id": "", "model": null, "t": 0}
	_slots.append(s)
	return s

func _process(_dt: float) -> void:
	var t0 := Time.get_ticks_usec()
	# 1) lê o que foi desenhado no quadro anterior
	for s in _slots:
		if str(s["id"]) == "" or Engine.get_frames_drawn() <= int(s["t"]):
			continue
		var r0 := Time.get_ticks_usec()
		var img: Image = (s["vp"] as SubViewport).get_texture().get_image()
		var id: String = s["id"]
		if img != null and not img.is_empty():
			if img.get_format() != Image.FORMAT_RGBA8:
				img.convert(Image.FORMAT_RGBA8)
			img.resize(SIZE, SIZE, Image.INTERPOLATE_LANCZOS)
			_finish(id, img)
			if use_disk:
				img.save_png(_path(id))
			stats["rendered"] = int(stats["rendered"]) + 1
		_done[id] = true
		(s["model"] as Node).queue_free()
		s["model"] = null
		s["id"] = ""
		(s["vp"] as SubViewport).render_target_update_mode = SubViewport.UPDATE_DISABLED
		stats["read_ms_max"] = maxf(float(stats["read_ms_max"]), (Time.get_ticks_usec() - r0) / 1000.0)
	# 2) o próximo da fila: do disco (até ~2 ms por quadro) ou montado e desenhado numa SubViewport livre
	while not _queue.is_empty():
		var id: String = _queue[0]
		if use_disk and FileAccess.file_exists(_path(id)):
			if Time.get_ticks_usec() - t0 > 2000:
				break
			_queue.pop_front()
			_queued.erase(id)
			var img := Image.load_from_file(_path(id))
			if img != null and not img.is_empty():
				_finish(id, img)
				_done[id] = true
				stats["loaded"] = int(stats["loaded"]) + 1
				continue
			_queue.push_front(id)
			_queued[id] = true
			DirAccess.remove_absolute(_path(id))
		var s := _slot()
		if s.is_empty():
			break
		_queue.pop_front()
		_queued.erase(id)
		var b0 := Time.get_ticks_usec()
		_stage(s, id)
		var ms := (Time.get_ticks_usec() - b0) / 1000.0
		stats["build_ms_max"] = maxf(float(stats["build_ms_max"]), ms)
		stats["build_ms_total"] = float(stats["build_ms_total"]) + ms
	stats["frame_ms_max"] = maxf(float(stats["frame_ms_max"]), (Time.get_ticks_usec() - t0) / 1000.0)

static func _finish(id: String, img: Image) -> void:
	var t: ImageTexture = _tex.get(id, null)
	if t == null:
		_tex[id] = ImageTexture.create_from_image(img)
	elif t.get_size() == Vector2(img.get_size()):
		t.update(img)
	else:
		t.set_image(img)

## Monta o item na SubViewport, enquadra e pede um desenho.
func _stage(s: Dictionary, id: String) -> void:
	var was_light := Gear.light_mode
	Gear.light_mode = false   # o ícone tem sempre todos os detalhes (o cache em disco serve aos dois modos)
	var m := model(id)
	Gear.light_mode = was_light
	var holder := Node3D.new()
	holder.basis = view_basis(id)
	holder.add_child(m)
	(s["pivot"] as Node3D).add_child(holder)
	# caixa no espaço da câmera (o holder já girado), para centrar e escolher o tamanho. Armas compridas e finas
	# (lança, azagaia, cajado): o enquadramento pega só a parte de cima (a ponta), e o cabo sai pelo canto
	var box := _box_in(m, holder.basis)
	if kind_of(id) == "weapon" and Skins.family_of(id) in LONG:
		var loc := _box_in(m, Basis.IDENTITY)
		var keep := float(LONG[Skins.family_of(id)])
		loc = AABB(Vector3(loc.position.x, loc.end.y - loc.size.y * keep, loc.position.z), Vector3(loc.size.x, loc.size.y * keep, loc.size.z))
		box = AABB()
		for i in 8:
			var v: Vector3 = holder.basis * loc.get_endpoint(i)
			box = AABB(v, Vector3.ZERO) if i == 0 else box.expand(v)
	var c := box.get_center()
	holder.position = -Vector3(c.x, c.y, c.z)
	var ext := maxf(box.size.x, box.size.y)
	var cam: Camera3D = s["cam"]
	cam.size = maxf(ext * 1.1, 0.02)
	cam.position = Vector3(0, 0, maxf(3.0, box.size.z + 1.0))
	_icon_materials(m, cam.size / RENDER * 1.4)
	s["id"] = id
	s["model"] = holder
	s["t"] = Engine.get_frames_drawn()
	(s["vp"] as SubViewport).render_target_update_mode = SubViewport.UPDATE_ONCE

## Caixa das malhas de n (no espaço do pai de n, girada por rot).
static func _box_in(n: Node3D, rot: Basis) -> AABB:
	var out := AABB()
	var first := true
	for node in n.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		if mi.mesh == null:
			continue
		var xf := Transform3D.IDENTITY
		var p: Node = mi
		while p != null and p != n.get_parent():
			if p is Node3D:
				xf = (p as Node3D).transform * xf
			p = p.get_parent()
		xf = Transform3D(rot, Vector3.ZERO) * xf
		var b := mi.get_aabb()
		for i in 8:
			var v: Vector3 = xf * b.get_endpoint(i)
			if first:
				out = AABB(v, Vector3.ZERO)
				first = false
			else:
				out = out.expand(v)
	return out

## Materiais do ícone: os mesmos do mundo (toon com cor de vértice), com o contorno na espessura do enquadramento
## (no mundo o contorno é em metros; num anel ampliado ele ficaria grosso demais).
static func _icon_materials(root: Node3D, thick: float) -> void:
	var th := snappedf(thick, 0.0002)
	for node in root.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		if mi.mesh == null:
			continue
		if mi.material_override != null:
			# partes soltas (a corda do arco): só o contorno
			var mo := mi.material_override as ShaderMaterial
			if mo != null and mo.next_pass != null:
				mi.material_override = _loose_mat(mo, th)
			continue
		for i in mi.mesh.get_surface_count():
			var m := mi.get_surface_override_material(i) as ShaderMaterial
			var kind := 1
			if m != null and m.next_pass != null:
				kind = 0
			elif m != null and m.get_shader_parameter("emit_gain") != null and float(m.get_shader_parameter("emit_gain")) > 0.0:
				kind = 2
			mi.set_surface_override_material(i, _icon_mat(kind, th))

static func _icon_mat(kind: int, th: float) -> ShaderMaterial:
	var key := "vc|%d|%s" % [kind, th]
	if _mats.has(key):
		return _mats[key]
	var m := ShaderMaterial.new()
	m.shader = TOON_VC
	m.set_shader_parameter("lit_level", 0.95)
	m.set_shader_parameter("rim_strength", 0.35)
	if kind == 2:
		m.set_shader_parameter("emit_gain", 1.1)
	if kind == 0:
		var o := ShaderMaterial.new()
		o.shader = OUTLINE
		o.set_shader_parameter("thickness", th)
		m.next_pass = o
	_mats[key] = m
	return m

static func _loose_mat(src: ShaderMaterial, th: float) -> ShaderMaterial:
	var key := "loose|%d|%s" % [src.get_instance_id(), th]
	if _mats.has(key):
		return _mats[key]
	var m := src.duplicate() as ShaderMaterial
	var o := ShaderMaterial.new()
	o.shader = OUTLINE
	o.set_shader_parameter("thickness", th)
	m.next_pass = o
	_mats[key] = m
	return m

# ---------------- o modelo de cada item ----------------

## Giro de apresentação no ícone: armas na diagonal (punho embaixo à esquerda), peças em 3/4.
static func view_basis(def_id: String) -> Basis:
	var fam := Skins.family_of(def_id)
	match kind_of(def_id):
		"weapon":
			var yaw := 20.0 if fam in ["spear_2h", "javelin"] else 70.0
			if fam == "bow":
				yaw = 75.0
			return Basis(Vector3.BACK, deg_to_rad(-45.0)) * Basis(Vector3.UP, deg_to_rad(yaw))
		"head":
			match Skins.armor_kind(fam):
				"robe":
					return Basis(Vector3.RIGHT, deg_to_rad(48.0)) * Basis(Vector3.UP, deg_to_rad(-20.0))
				"light":
					return Basis(Vector3.RIGHT, deg_to_rad(28.0)) * Basis(Vector3.UP, deg_to_rad(-32.0))
			return Basis(Vector3.RIGHT, deg_to_rad(16.0)) * Basis(Vector3.UP, deg_to_rad(-32.0))
		"body":
			return Basis(Vector3.RIGHT, deg_to_rad(10.0)) * Basis(Vector3.UP, deg_to_rad(-28.0))
		"hands":
			return Basis(Vector3.BACK, deg_to_rad(-28.0)) * Basis(Vector3.UP, deg_to_rad(-40.0))
		"feet":
			return Basis(Vector3.RIGHT, deg_to_rad(12.0)) * Basis(Vector3.UP, deg_to_rad(-62.0))
		"offhand":
			if fam in ["shield", "light_shield"]:
				return Basis(Vector3.UP, deg_to_rad(-22.0)) * Basis(Vector3.RIGHT, deg_to_rad(72.0))
			if fam == "quiver":
				return Basis(Vector3.BACK, deg_to_rad(-30.0)) * Basis(Vector3.UP, deg_to_rad(-30.0))
			return Basis(Vector3.RIGHT, deg_to_rad(14.0)) * Basis(Vector3.UP, deg_to_rad(-20.0))
	return Basis(Vector3.RIGHT, deg_to_rad(18.0)) * Basis(Vector3.UP, deg_to_rad(-28.0))

## O item em 3D (as mesmas malhas assadas do personagem; joias e o resto, daqui). Orientação natural: armas com +Y
## para a ponta, peças com a frente em +Z e o alto em +Y. Usado pelo ícone e pelo saque no chão (world.gd).
static func model(def_id: String) -> Node3D:
	var kind := kind_of(def_id)
	var s: Dictionary = Skins.of(def_id)
	var fam := str(s.get("family", ""))
	var id := def_id
	match kind:
		"weapon":
			return Gear.weapon_skin(def_id, 0)
		"head":
			match Skins.armor_kind(fam):
				"heavy":
					return Gear.piece("helm|" + id, func(): return Gear.helm(s))
				"light":
					return Gear.piece("ihood|" + id, func(): return _hood_icon(s))
				_:
					return Gear.piece("icirc|" + id, func(): return _circlet_icon(s))
		"body":
			return Gear.piece("ibody|" + id, func(): return _body_icon(s))
		"hands":
			return Gear.piece("ihands|" + id, func(): return _hands_icon(s))
		"feet":
			return Gear.piece("ifeet|" + id, func(): return _feet_icon(s))
		"offhand":
			match fam:
				"shield":
					return Gear.piece("shield|%s|%s" % [id, 0.21], func(): return Gear.shield_skin(s, 0.21))
				"light_shield":
					return Gear.piece("shield|%s|%s" % [id, 0.15], func(): return Gear.shield_skin(s, 0.15))
				"quiver":
					return Gear.piece("quiver|" + id, func(): return Gear.quiver_skin(s))
				_:
					return Gear.piece("ifocus|" + id, func(): return _focus_icon(s))
		"ring":
			return Gear.piece("iring|" + id, func(): return _ring(s, id))
		"amulet":
			return Gear.piece("iamul|" + id, func(): return _amulet(s, id))
		"potion":
			return Gear.piece("ipot|" + id, func(): return _potion(id))
		"map":
			return Gear.piece("imap|" + id, func(): return _map())
		"quest":
			return Gear.piece("iqi|" + id, func(): return _quest(id))
	return Gear.piece("imat|" + id, func(): return _material(id))

# ----- armaduras (as peças do personagem, juntas numa figura só) -----
const P := preload("res://scripts/gear.gd")

static func _hood_icon(s: Dictionary) -> Node3D:
	# o capuz levantado não existe no corpo (fica caído nas costas): no ícone, o capuz caído visto de trás e de lado
	var n := Node3D.new()
	var h := Gear.hood(s)
	h.rotation_degrees = Vector3(0, 150, 0)
	n.add_child(h)
	return n

static func _circlet_icon(s: Dictionary) -> Node3D:
	var n := Node3D.new()
	var c := Gear.circlet(s)
	n.add_child(c)
	return n

## Corpo: um busto simples na cor da roupa (a armadura tinge a roupa do modelo) com as peças do item por cima.
static func _body_icon(s: Dictionary) -> Node3D:
	var n := Node3D.new()
	var kind := Skins.armor_kind(str(s.get("family", "")))
	var tint: Color = Skins.body_tint(s)
	# busto: tronco e quadril
	P.part(n, P.cyl(0.125, 0.105, 0.3, 14), P.mat(tint), Vector3(0, -0.09, -0.01), Vector3(1.0, 1.0, 0.72))
	P.part(n, P.sphere(0.13, 14, 7), P.mat(tint), Vector3(0, 0.04, -0.01), Vector3(1.25, 0.55, 0.75))
	match kind:
		"heavy":
			n.add_child(Gear.chest_skin(s))
			for sd in [1.0, -1.0]:
				var p := Gear.pauldron_skin(s, sd)
				p.position = Vector3(sd * 0.165, 0.07, -0.01)
				n.add_child(p)
			var ts := Gear.tassets(s, 0.11)
			ts.position = Vector3(0, -0.25, -0.01)
			n.add_child(ts)
		"light":
			var lea: Color = s["leather"]
			P.part(n, P.cyl(0.118, 0.11, 0.05, 14), P.mat(lea.darkened(0.3)), Vector3(0, -0.2, -0.01), Vector3(1.0, 1.0, 0.75))
			n.add_child(Gear.strap(s))
			var lp := Gear.leather_pauldron(s, 1.0)
			lp.position = Vector3(0.155, 0.06, -0.01)
			n.add_child(lp)
			var sk := Gear.skirt_skin(s, 0.11, 0.17, 0.16, true)
			sk.position = Vector3(0, -0.22, -0.01)
			n.add_child(sk)
		_:
			var mt := Gear.mantle(s)
			mt.position = Vector3(0, 0.08, -0.01)
			n.add_child(mt)
			var tb := Gear.tabard(s, 0.085)
			tb.position = Vector3(0, -0.2, -0.01)
			n.add_child(tb)
	return n

## Mãos: o par de peças, uma à frente da outra.
static func _hands_icon(s: Dictionary) -> Node3D:
	var n := Node3D.new()
	var kind := Skins.armor_kind(str(s.get("family", "")))
	var ln := 0.13
	for i in 2:
		var g: Node3D
		match kind:
			"heavy":
				g = Gear.gauntlet(s, ln)
			"light":
				g = Gear.bracer_skin(s, ln)
			_:
				g = Gear.wraps(s, ln)
		g.position = Vector3(0.07 * i, -0.02 * i, -0.06 * i)
		n.add_child(g)
		# a mão (palma e dedos) na cor do couro/pano, para o par ler como luvas
		var hand: Color = s["leather"] if kind != "heavy" else s["metal"]
		if kind == "robe":
			hand = (s["cloth"] as Color).darkened(0.1)
		P.part(n, P.box(Vector3(0.07, 0.07, 0.03)), P.mat(hand), g.position + Vector3(0, ln * 0.5 + 0.04, 0))
		P.part(n, P.box(Vector3(0.022, 0.04, 0.026)), P.mat(hand), g.position + Vector3(-0.045, ln * 0.5 + 0.03, 0.006), Vector3.ONE, Vector3(0, 0, 35))
	return n

## Pés: uma bota inteira (cano + pé), como no corpo (o cano fica a 30% da canela acima do tornozelo).
static func _feet_icon(s: Dictionary) -> Node3D:
	var n := Node3D.new()
	var kind := Skins.armor_kind(str(s.get("family", "")))
	var shin := 0.36
	for i in 2:
		var o := Vector3(-0.07 * i, 0.0, -0.05 * i)
		var sh := Gear.boot_shaft_skin(s, kind, shin)
		sh.position = o + Vector3(0, shin * 0.3, 0)
		n.add_child(sh)
		var ft := Gear.boot_foot_skin(s, kind)
		ft.position = o
		n.add_child(ft)
		if kind == "robe":
			# sandália: a perna de pano por baixo das tiras, para o ícone não virar só anéis soltos
			P.part(n, P.cyl(0.04, 0.036, shin * 0.5, 10), P.mat((s["cloth"] as Color).darkened(0.25)), o + Vector3(0, shin * 0.22, 0))
		elif kind == "heavy":
			# grevas: a perna até o joelho, para a joelheira não ficar solta no ar
			P.part(n, P.cyl(0.046, 0.05, shin * 0.42, 10), P.mat((s["cloth"] as Color).lerp(s["metal_dark"], 0.5)), o + Vector3(0, shin * 0.55, 0))
	return n

## Foco: o cristal com os anéis (no ícone, parado).
static func _focus_icon(s: Dictionary) -> Node3D:
	var n := Node3D.new()
	n.add_child(Gear.focus_skin(s))
	return n

# ----- joias -----
static func _ring(s: Dictionary, id: String) -> Node3D:
	var n := Node3D.new()
	var t := int(s.get("tier", 1))
	var setid := str(s.get("set", ""))
	var band: Color = s["trim"] if t >= 5 else s["metal"]
	if t == 21:
		band = s["metal"]
	var r := 0.05
	var thick := 0.007 if t == 1 else 0.009 + 0.0006 * t / 5.0
	# aro em pé, de frente para a câmera (o ícone gira em 3/4)
	P.part(n, P.torus(r - thick, r + thick, 28, 8), P.mat(band), Vector3.ZERO, Vector3.ONE, Vector3(90, 0, 0))
	if t == 1:
		# Anel de Arame: arame enrolado (duas voltas finas)
		P.part(n, P.torus(r - 0.004, r + 0.004, 24, 5), P.mat((s["metal"] as Color).lightened(0.15)), Vector3(0, 0, 0.008), Vector3.ONE, Vector3(90, 0, 0))
	if Skins.has(s, "engraved"):
		P.part(n, P.torus(r + thick * 0.6, r + thick * 1.05, 28, 5), P.mat(s["trim2"]), Vector3.ZERO, Vector3.ONE, Vector3(90, 0, 0))
	# engaste e gema no alto
	var gem: Color = s["gem"]
	var glow := float(s.get("gem_glow", 0.0))
	var gr := 0.012 + 0.0012 * t / 2.0
	if id == "ring_furrow":
		# Anel do Sulco: cobre com o sulco verde no meio e uma pedra de musgo
		gem = Color("#5fbf5a")
		glow = 0.5
		P.part(n, P.torus(r + thick * 0.2, r + thick * 0.75, 28, 5), P.mat(Color("#3f8a4a"), false, Color("#3f8a4a") * 0.5), Vector3.ZERO, Vector3.ONE, Vector3(90, 0, 0))
	P.part(n, P.cyl(gr * 1.3, gr * 1.0, 0.012, 10), P.mat(band.darkened(0.1)), Vector3(0, r + thick + 0.004, 0))
	P.part(n, P.crystal(gr, gr * 2.0), P.mat(gem, false, gem * (0.25 + 0.75 * glow)), Vector3(0, r + thick + 0.016, 0))
	if Skins.has(s, "gem2"):
		for k in [-1.0, 1.0]:
			P.part(n, P.crystal(gr * 0.5, gr), P.mat(gem, false, gem * 0.4), Vector3(k * 0.02, r + thick + 0.006, 0.006))
	if Skins.has(s, "serrated"):
		for k in [-1.0, 1.0]:
			P.part(n, P.cyl(0.0, 0.006, 0.02, 5), P.mat(s["trim2"]), Vector3(k * (r + 0.006), 0.012, 0), Vector3.ONE, Vector3(0, 0, -70 * k))
	if Skins.has(s, "winged"):
		var wing := PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.4, 0.1), Vector2(1.0, 0.7), Vector2(0.55, 0.55), Vector2(0.2, 0.4)])
		for k in [-1.0, 1.0]:
			var pts := PackedVector2Array()
			for p in wing:
				pts.append(Vector2(p.x * 0.035 * k, p.y * 0.03))
			if k < 0:
				pts.reverse()
			P.part(n, P.extrude(pts, 0.004), P.mat(s["trim"]), Vector3(k * 0.012, r + thick, 0.0))
	if setid != "" or (t == 20):
		# Anel do Meridiano: disco solar no engaste, filete âmbar no aro
		P.part(n, P.torus(r - thick * 0.3, r + thick * 0.3, 28, 5), P.mat(s["ember"], false, s["ember"]), Vector3(0, 0, thick * 0.9), Vector3.ONE, Vector3(90, 0, 0))
		for i in 8:
			var a := TAU * i / 8.0
			P.part(n, P.box(Vector3(0.006, 0.014, 0.004)), P.mat(s["trim"]), Vector3(cos(a) * 0.022, r + thick + 0.016 + sin(a) * 0.022, -0.004), Vector3.ONE, Vector3(0, 0, rad_to_deg(a) - 90))
	return n

static func _amulet(s: Dictionary, id: String) -> Node3D:
	var n := Node3D.new()
	var t := int(s.get("tier", 1))
	var metal: Color = s["trim"] if t >= 5 else s["metal"]
	var gem: Color = s["gem"]
	var glow := float(s.get("gem_glow", 0.0))
	# cordão (aro fino oval) e o pingente embaixo
	var cord: Color = s["leather"] if t < 9 else metal.darkened(0.15)
	P.part(n, P.torus(0.04, 0.044, 28, 4), P.mat(cord, true, Color(0, 0, 0), 0.003), Vector3(0, 0.03, 0), Vector3(0.75, 1.0, 1.0), Vector3(90, 0, 0))
	var py := -0.026
	match id:
		"amulet_t1", "amulet_second_toll":
			# sino pequeno (o Segundo Toque: dois sinos, um azul)
			var bells := [Vector3(0, py, 0)] if id == "amulet_t1" else [Vector3(-0.016, py + 0.006, 0), Vector3(0.018, py - 0.004, 0.004)]
			for i in bells.size():
				var col: Color = metal if i == 0 else Color("#5aa2ff")
				P.part(n, P.cyl(0.008, 0.022, 0.032, 12), P.mat(col), bells[i])
				P.part(n, P.torus(0.018, 0.024, 12, 4), P.mat(col.darkened(0.2)), bells[i] + Vector3(0, -0.016, 0))
				P.part(n, P.sphere(0.006, 6, 3), P.mat(s["metal_dark"]), bells[i] + Vector3(0, -0.022, 0))
			if id == "amulet_second_toll":
				P.part(n, P.crystal(0.008, 0.016), P.mat(Color("#5aa2ff"), false, Color("#5aa2ff") * 0.8), Vector3(0, py + 0.03, 0.004))
		"amulet_t9":
			# Amuleto de Válvula: volante de válvula
			P.part(n, P.torus(0.016, 0.022, 16, 5), P.mat(metal), Vector3(0, py, 0), Vector3.ONE, Vector3(90, 0, 0))
			for i in 3:
				P.part(n, P.box(Vector3(0.004, 0.036, 0.004)), P.mat(metal), Vector3(0, py, 0), Vector3.ONE, Vector3(0, 0, i * 60))
			P.part(n, P.sphere(0.007, 8, 4), P.mat(gem, false, gem * 0.4), Vector3(0, py, 0.004))
		_:
			# medalhão da faixa: disco com aro, gema no meio
			var r := 0.026 + 0.0008 * t
			P.part(n, P.cyl(r, r, 0.006, 16), P.mat(metal), Vector3(0, py, 0), Vector3.ONE, Vector3(90, 0, 0))
			P.part(n, P.torus(r * 0.85, r * 1.05, 18, 4), P.mat(metal.darkened(0.2)), Vector3(0, py, 0.002), Vector3.ONE, Vector3(90, 0, 0))
			if t == 20:
				for i in 10:
					var a := TAU * i / 10.0
					P.part(n, P.box(Vector3(0.008, 0.008, 0.005)), P.mat(s["trim"]), Vector3(cos(a), sin(a), 0) * r * 1.15 + Vector3(0, py, 0), Vector3.ONE, Vector3(0, 0, rad_to_deg(a)))
				P.part(n, P.cyl(r * 0.45, r * 0.45, 0.008, 12), P.mat(s["ember"], false, s["ember"]), Vector3(0, py, 0.002), Vector3.ONE, Vector3(90, 0, 0))
			else:
				P.part(n, P.crystal(r * 0.42, r * 0.9), P.mat(gem, false, gem * (0.25 + 0.75 * glow)), Vector3(0, py, 0.006), Vector3.ONE, Vector3(90, 0, 0))
			if t == 17:
				P.part(n, P.crystal(0.008, 0.022), P.mat(gem, false, gem * 0.6), Vector3(0, py - r - 0.01, 0.002))
			if Skins.has(s, "winged"):
				for k in [-1.0, 1.0]:
					P.part(n, P.box(Vector3(0.024, 0.01, 0.004)), P.mat(s["trim"]), Vector3(k * (r + 0.012), py + 0.006, 0), Vector3.ONE, Vector3(0, 0, 20 * k))
			if Skins.has(s, "basalt") or t == 21:
				P.part(n, P.torus(r * 0.55, r * 0.65, 14, 4), P.mat(s["ember"], false, s["ember"] * 0.8), Vector3(0, py, 0.004), Vector3.ONE, Vector3(90, 0, 0))
	P.part(n, P.torus(0.005, 0.008, 10, 4), P.mat(metal), Vector3(0, py + 0.028 if id != "amulet_second_toll" else py + 0.03, 0))
	return n

# ----- tônicos, materiais, missão e mapa -----
static func _potion(id: String) -> Node3D:
	var n := Node3D.new()
	var hp := id.begins_with("potion_hp")
	var big := id.ends_with("_m")
	var liquid := Color("#d8333a") if hp else Color("#3f7fd0")
	var glass := Color("#d8e6ea")
	var r := 0.05 if not big else 0.058
	if big:
		# médio: frasco quadrado com colarinho de latão
		P.part(n, P.box(Vector3(r * 1.7, r * 1.9, r * 1.2)), P.mat(liquid, true, liquid * 0.35), Vector3(0, 0, 0))
		P.part(n, P.box(Vector3(r * 1.78, r * 0.35, r * 1.28)), P.mat(glass), Vector3(0, r * 0.82, 0))
		P.part(n, P.box(Vector3(r * 1.0, r * 0.7, r * 1.25)), P.mat(Color("#e8dcc0")), Vector3(0, -r * 0.1, 0.004))
		P.part(n, P.cyl(0.016, 0.016, 0.02, 10), P.mat(Color("#c9a24a")), Vector3(0, r * 1.15, 0))
	else:
		P.part(n, P.sphere(r, 16, 8), P.mat(liquid, true, liquid * 0.35), Vector3.ZERO)
		P.part(n, P.sphere(r * 0.45, 10, 5), P.mat(liquid.lightened(0.45), false, liquid.lightened(0.3) * 0.5), Vector3(-r * 0.4, r * 0.35, r * 0.55), Vector3(1.0, 0.7, 0.4))
	P.part(n, P.cyl(0.014, 0.016, 0.04, 10), P.mat(glass), Vector3(0, r + 0.018, 0))
	P.part(n, P.cyl(0.018, 0.018, 0.008, 10), P.mat(glass.darkened(0.15)), Vector3(0, r + 0.036, 0))
	P.part(n, P.cyl(0.012, 0.014, 0.022, 8), P.mat(Color("#8a6a42")), Vector3(0, r + 0.048, 0))
	return n

static func _material(id: String) -> Node3D:
	var n := Node3D.new()
	match id:
		"mat_scrap":
			# sucata de condutor: pedaços de cano de cobre e uma chapa amassada
			P.part(n, P.box(Vector3(0.11, 0.008, 0.08)), P.mat(Color("#7d838a")), Vector3(0, -0.02, 0), Vector3.ONE, Vector3(8, 20, -6))
			P.part(n, P.cyl(0.012, 0.012, 0.12, 8), P.mat(Color("#c07a48")), Vector3(-0.01, 0.0, 0.01), Vector3.ONE, Vector3(0, 0, 70))
			P.part(n, P.cyl(0.01, 0.01, 0.09, 8), P.mat(Color("#a8683c")), Vector3(0.015, 0.02, -0.01), Vector3.ONE, Vector3(30, 0, -40))
			P.part(n, P.torus(0.008, 0.016, 10, 4), P.mat(Color("#c9a24a")), Vector3(0.04, 0.01, 0.02), Vector3.ONE, Vector3(70, 0, 0))
		"mat_ember":
			# brasa cristalizada: cristais laranja que brilham
			for c in [[Vector3(0, 0, 0), 0.03, 0.09, 0.0], [Vector3(0.03, -0.012, 0.01), 0.02, 0.06, -30.0], [Vector3(-0.028, -0.014, 0.0), 0.018, 0.055, 28.0]]:
				P.part(n, P.crystal(c[1], c[2]), P.mat(Color("#ff8a3a"), true, Color("#ff7a2a") * 0.9), c[0], Vector3.ONE, Vector3(0, 0, c[3]))
			P.part(n, P.sphere(0.04, 10, 5), P.mat(Color("#3a302a")), Vector3(0, -0.04, 0), Vector3(1.4, 0.4, 1.0))
		"mat_refine", "mat_refine_sup":
			# pó de refino: saquinho e um montinho do pó (o superior: prateado-azul com laço dourado)
			var sup := id == "mat_refine_sup"
			var dust := Color("#c8d8f0") if sup else Color("#9a9690")
			var sack := Color("#6b5a8a") if sup else Color("#8a6a42")
			P.part(n, P.sphere(0.045, 14, 7), P.mat(sack), Vector3(-0.015, 0.0, -0.01), Vector3(1.0, 1.1, 0.9))
			P.part(n, P.cyl(0.012, 0.022, 0.03, 10), P.mat(sack.darkened(0.15)), Vector3(-0.015, 0.055, -0.01))
			P.part(n, P.torus(0.012, 0.018, 10, 4), P.mat(Color("#e2b450") if sup else Color("#c9b48a")), Vector3(-0.015, 0.045, -0.01))
			P.part(n, P.cyl(0.0, 0.04, 0.03, 12), P.mat(dust, true, dust * (0.4 if sup else 0.0)), Vector3(0.035, -0.032, 0.03))
		"protect_seal":
			# selo de proteção: lacre rubro com a engrenagem gravada e fita
			P.part(n, P.box(Vector3(0.03, 0.09, 0.004)), P.mat(Color("#3f6ad0")), Vector3(-0.012, -0.05, -0.006), Vector3.ONE, Vector3(0, 0, 18))
			P.part(n, P.box(Vector3(0.03, 0.09, 0.004)), P.mat(Color("#2f52a8")), Vector3(0.014, -0.05, -0.006), Vector3.ONE, Vector3(0, 0, -18))
			P.part(n, P.cyl(0.05, 0.05, 0.014, 18), P.mat(Color("#b8333a")), Vector3.ZERO, Vector3.ONE, Vector3(90, 0, 0))
			P.part(n, P.torus(0.03, 0.036, 16, 4), P.mat(Color("#e2b450")), Vector3(0, 0, 0.008), Vector3.ONE, Vector3(90, 0, 0))
			for i in 8:
				var a := TAU * i / 8.0
				P.part(n, P.box(Vector3(0.01, 0.01, 0.006)), P.mat(Color("#e2b450")), Vector3(cos(a) * 0.04, sin(a) * 0.04, 0.008), Vector3.ONE, Vector3(0, 0, rad_to_deg(a)))
			P.part(n, P.sphere(0.012, 8, 4), P.mat(Color("#ffd07a"), false, Color("#ffd07a") * 0.6), Vector3(0, 0, 0.01))
	return n

static func _quest(id: String) -> Node3D:
	var n := Node3D.new()
	match id:
		"qi_warm_shell":
			P.part(n, P.hemi(0.05, 14), P.mat(Color("#b8582a"), true, Color("#ff7a2a") * 0.25), Vector3.ZERO, Vector3(1.0, 0.8, 1.3))
			for i in 3:
				P.part(n, P.box(Vector3(0.006, 0.006, 0.12)), P.mat(Color("#ffb347"), false, Color("#ffb347") * 0.8), Vector3(-0.02 + i * 0.02, 0.034 - absf(i - 1) * 0.008, 0))
		"qi_scorched_hide":
			P.part(n, P.box(Vector3(0.13, 0.01, 0.1)), P.mat(Color("#7a5236")), Vector3.ZERO, Vector3.ONE, Vector3(0, 10, 6))
			P.part(n, P.sphere(0.03, 8, 4), P.mat(Color("#2a1e18")), Vector3(0.025, 0.006, 0.01), Vector3(1.0, 0.2, 0.8))
			P.part(n, P.sphere(0.02, 8, 4), P.mat(Color("#2a1e18")), Vector3(-0.035, 0.006, -0.02), Vector3(1.0, 0.2, 0.8))
			P.part(n, P.sphere(0.01, 6, 3), P.mat(Color("#ff7a2a"), false, Color("#ff7a2a")), Vector3(0.03, 0.01, 0.012))
		"qi_steam_gland":
			P.part(n, P.sphere(0.045, 14, 7), P.mat(Color("#c8a0a0")), Vector3.ZERO, Vector3(1.0, 0.85, 0.9))
			for k in [-1.0, 1.0]:
				P.part(n, P.cyl(0.008, 0.01, 0.03, 8), P.mat(Color("#8a6a6a")), Vector3(k * 0.025, 0.045, 0), Vector3.ONE, Vector3(0, 0, -25 * k))
				P.part(n, P.sphere(0.012, 6, 3), P.mat(Color("#f0f4f8"), false, Color("#f0f4f8") * 0.5), Vector3(k * 0.034, 0.066, 0))
		"qi_eel_wire":
			for i in 3:
				P.part(n, P.torus(0.03, 0.038, 18, 4), P.mat(Color("#c07a48") if i != 1 else Color("#e8eef0")), Vector3(0, -0.012 + i * 0.012, 0), Vector3.ONE, Vector3(80, 0, i * 10))
		"qi_heron_beak":
			P.part(n, P.cyl(0.0, 0.02, 0.14, 8), P.mat(Color("#9a8a7a")), Vector3.ZERO, Vector3(1.0, 1.0, 0.6), Vector3(0, 0, -60))
			P.part(n, P.box(Vector3(0.02, 0.006, 0.01)), P.mat(Color("#b8582a")), Vector3(0.045, -0.024, 0.0), Vector3.ONE, Vector3(0, 0, 30))
		"qi_old_fuse":
			P.part(n, P.cyl(0.016, 0.016, 0.1, 12), P.mat(Color("#d8e6ea")), Vector3.ZERO, Vector3.ONE, Vector3(0, 0, -40))
			for k in [-1.0, 1.0]:
				P.part(n, P.cyl(0.02, 0.02, 0.02, 12), P.mat(Color("#e3a548") if k < 0 else Color("#9fd3d1")), Vector3(sin(deg_to_rad(40)) * 0.05 * k, cos(deg_to_rad(40)) * 0.05 * k, 0), Vector3.ONE, Vector3(0, 0, -40))
			P.part(n, P.box(Vector3(0.004, 0.06, 0.004)), P.mat(Color("#7d838a")), Vector3.ZERO, Vector3.ONE, Vector3(0, 0, -40))
		"qi_trapped_echo":
			P.part(n, P.crystal(0.03, 0.1), P.mat(Color("#9fd3d1"), true, Color("#5fc8d0") * 0.5), Vector3.ZERO, Vector3.ONE, Vector3(0, 0, 18))
			for i in 2:
				P.part(n, P.torus(0.04 + i * 0.014, 0.043 + i * 0.014, 18, 3), P.mat(Color("#7fe8e0"), false, Color("#7fe8e0") * 0.7), Vector3.ZERO, Vector3.ONE, Vector3(90, 0, 0))
		"qi_conduit_silk":
			P.part(n, P.cyl(0.03, 0.03, 0.07, 14), P.mat(Color("#e8e0d0")), Vector3.ZERO, Vector3.ONE, Vector3(0, 0, 80))
			for k in [-1.0, 1.0]:
				P.part(n, P.cyl(0.04, 0.04, 0.008, 14), P.mat(Color("#8a6a42")), Vector3(k * 0.038, 0.007 * k, 0), Vector3.ONE, Vector3(0, 0, 80))
			P.part(n, P.box(Vector3(0.06, 0.004, 0.004)), P.mat(Color("#ffcf6a"), false, Color("#ffcf6a") * 0.5), Vector3(0.03, -0.04, 0.01), Vector3.ONE, Vector3(0, 0, -20))
		"qi_slag_core":
			P.part(n, P.sphere(0.05, 8, 5), P.mat(Color("#6a5a54")), Vector3.ZERO, Vector3(1.0, 0.9, 1.0))
			for i in 6:
				var a := TAU * i / 6.0 + 0.4
				P.part(n, P.box(Vector3(0.005, 0.04, 0.004)), P.mat(Color("#ff7a2a"), false, Color("#ff7a2a")), Vector3(cos(a) * 0.03, sin(a) * 0.02, 0.042), Vector3.ONE, Vector3(0, 0, rad_to_deg(a)))
		_:
			P.part(n, P.box(Vector3(0.08, 0.08, 0.08)), P.mat(Color("#9a927f")), Vector3.ZERO)
	return n

static func _map() -> Node3D:
	var n := Node3D.new()
	# mapa dobrado (folha com dobras e marcas) e o rolo do lado
	var paper := Color("#e8dcc0")
	for i in 3:
		P.part(n, P.box(Vector3(0.05, 0.13, 0.004)), P.mat(paper.darkened(0.06 * (i % 2))), Vector3(-0.05 + i * 0.048, 0, (i % 2) * 0.01), Vector3.ONE, Vector3(0, (i % 2) * 24 - 12, 0))
	P.part(n, P.box(Vector3(0.03, 0.006, 0.003)), P.mat(Color("#b8333a")), Vector3(-0.04, 0.02, 0.006), Vector3.ONE, Vector3(0, 0, 25))
	P.part(n, P.box(Vector3(0.006, 0.05, 0.003)), P.mat(Color("#3f6ad0")), Vector3(0.0, -0.01, 0.016))
	P.part(n, P.sphere(0.008, 6, 3), P.mat(Color("#b8333a")), Vector3(0.05, 0.03, 0.006))
	return n

# ---------------- silhuetas provisórias ----------------

## Silhueta do tipo (64×64, cinza translúcido): enquanto o ícone não fica pronto e nos espaços vazios do boneco.
static func silhouette(kind: String) -> Image:
	if _sil.has(kind):
		return (_sil[kind] as Image).duplicate()
	var img := Image.create(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var c := Color(0.85, 0.8, 0.72, 0.32)
	match kind:
		"weapon":
			_poly(img, [Vector2(12, 46), Vector2(46, 12), Vector2(52, 12), Vector2(52, 18), Vector2(18, 52)], c)
			_poly(img, [Vector2(10, 40), Vector2(24, 54), Vector2(21, 57), Vector2(7, 43)], c)
			_poly(img, [Vector2(8, 50), Vector2(14, 56), Vector2(9, 61), Vector2(3, 55)], c)
		"offhand":
			_poly(img, [Vector2(14, 10), Vector2(50, 10), Vector2(50, 34), Vector2(32, 56), Vector2(14, 34)], c)
		"head":
			_circle(img, Vector2(32, 34), 20, c, Vector2(0, -1))
			_poly(img, [Vector2(12, 34), Vector2(52, 34), Vector2(50, 46), Vector2(14, 46)], c)
		"body":
			_poly(img, [Vector2(10, 14), Vector2(24, 10), Vector2(32, 16), Vector2(40, 10), Vector2(54, 14), Vector2(50, 30), Vector2(46, 30), Vector2(46, 54), Vector2(18, 54), Vector2(18, 30), Vector2(14, 30)], c)
		"hands":
			_poly(img, [Vector2(20, 58), Vector2(20, 30), Vector2(16, 18), Vector2(22, 16), Vector2(26, 26), Vector2(28, 8), Vector2(34, 8), Vector2(34, 24), Vector2(38, 10), Vector2(44, 12), Vector2(42, 28), Vector2(50, 22), Vector2(52, 28), Vector2(44, 42), Vector2(44, 58)], c)
		"feet":
			_poly(img, [Vector2(20, 8), Vector2(36, 8), Vector2(36, 40), Vector2(56, 46), Vector2(56, 56), Vector2(16, 56), Vector2(20, 40)], c)
		"ring":
			_ring_px(img, Vector2(32, 36), 18, 11, c)
			_circle(img, Vector2(32, 14), 7, c)
		"amulet":
			_ring_px(img, Vector2(32, 22), 18, 15, c)
			_circle(img, Vector2(32, 44), 12, c)
		"potion":
			_circle(img, Vector2(32, 40), 17, c)
			_poly(img, [Vector2(27, 8), Vector2(37, 8), Vector2(37, 26), Vector2(27, 26)], c)
		"map":
			_poly(img, [Vector2(8, 14), Vector2(24, 10), Vector2(40, 14), Vector2(56, 10), Vector2(56, 50), Vector2(40, 54), Vector2(24, 50), Vector2(8, 54)], c)
		"quest":
			_poly(img, [Vector2(32, 6), Vector2(54, 32), Vector2(32, 58), Vector2(10, 32)], c)
		_:
			_poly(img, [Vector2(32, 8), Vector2(52, 22), Vector2(46, 52), Vector2(18, 52), Vector2(12, 22)], c)
	_sil[kind] = img
	return img.duplicate()

static func _poly(img: Image, pts: Array, c: Color) -> void:
	var poly := PackedVector2Array(pts)
	for y in SIZE:
		for x in SIZE:
			if Geometry2D.is_point_in_polygon(Vector2(x + 0.5, y + 0.5), poly):
				img.set_pixel(x, y, c)

static func _circle(img: Image, ctr: Vector2, r: float, c: Color, half := Vector2.ZERO) -> void:
	for y in SIZE:
		for x in SIZE:
			var p := Vector2(x + 0.5, y + 0.5) - ctr
			if p.length() <= r and (half == Vector2.ZERO or p.dot(half) >= 0.0):
				img.set_pixel(x, y, c)

static func _ring_px(img: Image, ctr: Vector2, r: float, r_in: float, c: Color) -> void:
	for y in SIZE:
		for x in SIZE:
			var d := (Vector2(x + 0.5, y + 0.5) - ctr).length()
			if d <= r and d >= r_in:
				img.set_pixel(x, y, c)

# ---------------- a célula da interface ----------------

## Célula quadrada de um item: o ícone, a borda na cor da raridade (único: borda dupla com brilho), o selo "+N" do
## refino no canto de cima e a quantidade embaixo. É um Button (clique e botão direito como antes).
static func cell(def_id: String, defs: Dictionary, enh := 0, qty := 1, px := 52, missing := false) -> Button:
	var d: Dictionary = defs.get("items", {}).get(def_id, {})
	var rarity := str(d.get("rarity", "common"))
	var col := Color(defs.get("rarities", {}).get(rarity, {}).get("color", "#d9d4c7"))
	var b := Button.new()
	b.custom_minimum_size = Vector2(px, px)
	b.focus_mode = Control.FOCUS_NONE
	b.clip_contents = false
	for st in ["normal", "hover", "pressed", "disabled"]:
		b.add_theme_stylebox_override(st, Theme_.item_slot_style(col, rarity, st))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	var tr := TextureRect.new()
	tr.name = "Icon"
	tr.texture = texture(def_id) if def_id != "" else null
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.set_anchors_preset(Control.PRESET_FULL_RECT)
	tr.offset_left = 2
	tr.offset_top = 2
	tr.offset_right = -2
	tr.offset_bottom = -2
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if missing:
		tr.modulate = Color(1.0, 0.8, 0.78)
	b.add_child(tr)
	if rarity == "unique":
		# borda dupla: o fio de dentro
		var inner := Panel.new()
		var sb := StyleBoxFlat.new()
		sb.draw_center = false
		sb.border_color = Color(col, 0.75)
		sb.set_border_width_all(1)
		sb.set_corner_radius_all(2)
		inner.add_theme_stylebox_override("panel", sb)
		inner.set_anchors_preset(Control.PRESET_FULL_RECT)
		inner.offset_left = 4
		inner.offset_top = 4
		inner.offset_right = -4
		inner.offset_bottom = -4
		inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(inner)
	if enh > 0:
		var l := Label.new()
		l.name = "Enh"
		l.text = "+%d" % enh
		l.add_theme_font_size_override("font_size", 11 if px < 60 else 13)
		l.add_theme_color_override("font_color", Color("#7fe8e0") if enh >= 4 else Skins.REFINE)
		l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.95))
		l.add_theme_constant_override("outline_size", 4)
		var bg := StyleBoxFlat.new()
		bg.bg_color = Color(0.05, 0.05, 0.06, 0.8)
		bg.set_corner_radius_all(3)
		bg.content_margin_left = 2
		bg.content_margin_right = 2
		bg.content_margin_top = 0
		bg.content_margin_bottom = 0
		l.add_theme_stylebox_override("normal", bg)
		l.position = Vector2(2, 1)
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(l)
	if qty > 1:
		var q := Label.new()
		q.name = "Qty"
		q.text = str(qty)
		q.add_theme_font_size_override("font_size", 11)
		q.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.95))
		q.add_theme_constant_override("outline_size", 4)
		q.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		q.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
		q.grow_horizontal = Control.GROW_DIRECTION_BEGIN
		q.grow_vertical = Control.GROW_DIRECTION_BEGIN
		q.offset_right = -3
		q.offset_bottom = 0
		q.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(q)
	if missing:
		var m := Label.new()
		m.text = "!"
		m.add_theme_font_size_override("font_size", 13)
		m.add_theme_color_override("font_color", Theme_.RED)
		m.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.95))
		m.add_theme_constant_override("outline_size", 4)
		m.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
		m.grow_vertical = Control.GROW_DIRECTION_BEGIN
		m.offset_left = 4
		m.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(m)
	return b

## Ícone pequeno num botão de texto (loja, ferreiro, depósito, troca): o mesmo ícone, até 28 px.
static func on_button(b: Button, def_id: String, px := 28) -> void:
	b.icon = texture(def_id)
	b.expand_icon = false
	b.add_theme_constant_override("icon_max_width", px)
