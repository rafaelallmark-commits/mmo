extends Node3D
## Efeitos das habilidades por fases (D198): cada uma das 48 habilidades tem um TIPO de efeito (tabela SKILL_FX) e a
## classe dá a identidade (CLASS_FX: cores e a forma das partículas). Fases:
##   1. antecipação — brilho na mão/arma e círculo de conjuração girando no chão sob quem usa;
##   2. disparo — no instante em que o golpe sai (release_in do corpo): rastro de arma em arco ou reto que se desfaz
##      com ruído (skill_trail.gdshader), estocada, projétil com cauda de brilho, onda no chão;
##   3. impacto — estouro pintado, centelhas na forma da classe, anel de choque, poeira e uma luzinha (não no modo leve);
##   4. resíduo — marca pintada no chão (skill_ground.gdshader) e pontos de luz ou fumaça que sobem e somem.
## As formas são texturas feitas à mão (Kenney Particle Pack, CC0, client/assets/fx/): o código só posiciona, anima e
## colore, com a cor da classe em três tons macios.
## "Reduzir clarões" (main.settings.reduce_flash) tira o clarão e a luz e baixa o brilho; o modo leve (Gear.light_mode)
## corta partículas pela metade, a luz e a fumaça. Chamado por vfx.gd (on_cast, on_cast_start, on_hit): quando
## on_cast devolve true, vfx.gd só toca os sons e não desenha as formas antigas por cima.

const Gear := preload("res://scripts/gear.gd")
const TRAIL_SHADER := preload("res://shaders/skill_trail.gdshader")
const GROUND_SHADER := preload("res://shaders/skill_ground.gdshader")
const GLOW_SHADER := preload("res://shaders/skill_glow.gdshader")
const LOOT_SHADER := preload("res://shaders/loot_beam.gdshader")

var vfx  # vfx.gd (dono deste nó)
var world  # world.gd

## Identidade por classe: c = cor principal, c2 = núcleo claro, shape = forma das partículas, circle = desenho do círculo
## de conjuração e das áreas (textura de assets/fx/), body = massa pintada das áreas, tongue = o que brota em pé na borda.
const CLASS_FX := {
	"breaker": {"c": Color(1.0, 0.45, 0.12), "c2": Color(1.0, 0.85, 0.55), "shape": "rock", "circle": "runa_2", "body": "spark_02", "tongue": "dirt_02"},
	"bastion": {"c": Color(0.9, 0.58, 0.22), "c2": Color(1.0, 0.88, 0.6), "shape": "plate", "circle": "runa_2", "body": "light_01", "tongue": "window_04"},
	"pikeman": {"c": Color(0.38, 0.6, 1.0), "c2": Color(0.88, 0.94, 1.0), "shape": "shard", "circle": "runa_4", "body": "scratch_01", "tongue": "trace_06"},
	"warden": {"c": Color(0.3, 0.9, 0.18), "c2": Color(0.8, 1.0, 0.45), "shape": "thorn", "circle": "runa_3", "body": "smoke_10", "tongue": "flame_05"},
	"dawnshield": {"c": Color(1.0, 0.78, 0.25), "c2": Color(1.0, 0.98, 0.82), "shape": "ray", "circle": "runa_4", "body": "magic_04", "tongue": "muzzle_01"},
	"windwalker": {"c": Color(0.1, 0.82, 1.0), "c2": Color(0.62, 0.98, 1.0), "shape": "streak", "circle": "runa_1", "body": "twirl_03", "tongue": "trace_05"},
	"veilsinger": {"c": Color(0.66, 0.4, 1.0), "c2": Color(1.0, 0.86, 0.55), "shape": "note", "circle": "runa_3", "body": "light_01", "tongue": "star_08"},
	"emberweaver": {"c": Color(1.0, 0.34, 0.08), "c2": Color(1.0, 0.82, 0.35), "shape": "ember", "circle": "runa_1", "body": "flame_04", "tongue": "flame_06"},
}
const DEFAULT_FX := {"c": Color(1.0, 0.9, 0.75), "c2": Color(1, 1, 1), "shape": "ember", "circle": "runa_3", "body": "light_01", "tongue": "star_06"}

## Habilidade -> tipo de efeito (docs/07, "Efeitos das habilidades"). Habilidade fora da tabela cai no efeito antigo.
const SKILL_FX := {
	# Quebraferro: fendas de pedra laranja
	"deep_cut": "slash_heavy", "momentum": "aura_up", "rupture": "cone_quake",
	"gravel_carapace": "aura_shell", "seismic_rift": "fissure", "bottomless_cut": "slash_heavy",
	# Bastião: bronze, placas de escudo
	"dynamic_plate": "aura_shell", "pull_pulse": "implode", "field_reinforcement": "party_aura",
	"locked_gear": "slash_heavy", "living_bastille": "taunt_burst", "bronze_toll": "slam",
	# Lanceiro: estocadas azul-aço
	"long_thrust": "thrust", "split_line": "thrust", "moat_charge": "charge",
	"firm_haft": "aura_up", "pike_wall": "cone_thrust", "moat_wheel": "spin",
	# Vigia: espinhos verdes
	"trail_mark": "mark_bolt", "passage_arrow": "pierce_arrow", "thorn_rain": "rain",
	"recoil_step": "dash", "spinal_shot": "arrow", "bell_arrow": "arrow",
	# Escudeiro da Aurora: luz dourada
	"solar_cut": "slash", "dawn_guard": "party_aura", "oath": "tether",
	"noon_blade": "slam", "daybreak": "heal_burst", "dawn_sentence": "judgement",
	# Andarilha: vento ciano
	"return_throw": "bolt", "side_step": "dash", "tailwind": "party_aura",
	"cutting_gust": "cone_wave", "eye_of_storm": "vortex", "ash_whirl": "vortex",
	# Cantora do Véu: notas e luz branca-lilás
	"sustain_chant": "heal", "shared_light": "heal_burst", "veil_seal": "tether",
	"clear_note": "bolt", "renewal_choir": "revive", "vigil_chant": "party_aura",
	# Tecelão de Brasa: brasa e fogo
	"glass_spark": "bolt", "ember_ground": "burst_area", "soot_circle": "nova",
	"heat_veil": "aura_shell", "furnace_heart": "delayed", "incandescent_thread": "beam",
}

var _land := {}  # eid de quem usou -> instante (ms) em que o golpe chega, para o impacto do hit cair junto
static var _mesh_cache := {}

# --- opções -------------------------------------------------------------------------------------------------

func _calm() -> bool:
	return world != null and world.main != null and bool(world.main.settings.get("reduce_flash", false))

func _lite() -> bool:
	return Gear.light_mode

## Lugar escuro (embaixo da terra: fundo de cor, sem céu): lá a mistura normal fica opaca e sem luz, então as peças
## pequenas voltam a somar luz e o brilho macio ganha núcleo acima de 1.
func _dark() -> bool:
	var w3 := get_world_3d()
	var env: Environment = w3.environment if w3 != null else null
	return env != null and int(env.get_meta("fundo", env.background_mode)) == Environment.BG_COLOR   # ver world._poupa_fundo

## Perto e à vista da câmera (rastro da arma, tremor e pausa do golpe: os bots longe ou fora da tela não pagam isso).
func _near_view(at: Vector3, max_d := 25.0) -> bool:
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	if cam == null:
		return true
	return cam.global_position.distance_to(at) <= max_d and cam.is_position_in_frustum(at + Vector3(0, 1.0, 0))

## Quem joga (ou nada, fora do mundo de verdade).
func _me_eid():
	if world == null or world.main == null or not ("ch" in world.main):
		return null
	return world.main.ch.get("eid", null)

func _n(amount: int) -> int:
	return maxi(2, amount / 2) if _lite() else amount

func _style(skill_id: String) -> Dictionary:
	var s: Dictionary = world.main.defs.get("skills", {}).get(skill_id, {})
	return CLASS_FX.get(str(s.get("classId", "")), DEFAULT_FX)

# --- texturas ------------------------------------------------------------------------------------------------

## Formas pintadas dos efeitos: Kenney Particle Pack (CC0), em tons de cinza, 256 px (assets/fx/, LICENCA.txt).
const FX_DIR := "res://assets/fx/"
static var _tex_cache := {}
static var _shared_done := false

## Textura com mipmaps feitos aqui (o jogo não depende da configuração de importação: os .import não vão ao git).
static func tex(name: String) -> Texture2D:
	if not _tex_cache.has(name):
		var out: Texture2D = null
		var path := FX_DIR + name + ".png"
		if ResourceLoader.exists(path):
			out = load(path)
			var img := out.get_image()
			if img != null:
				if img.is_compressed():
					img.decompress()
				img.generate_mipmaps()
				out = ImageTexture.create_from_image(img)
		_tex_cache[name] = out
	return _tex_cache[name]

## Texturas que valem para o shader inteiro (padrão do uniforme): a fumaça que desfia rastros e marcas, e o feixe
## do saque, cujo material nasce em world.gd.
static func _shared_textures() -> void:
	if _shared_done:
		return
	_shared_done = true
	var smoke := tex("smoke_04")
	if smoke != null:
		RenderingServer.shader_set_default_texture_parameter(TRAIL_SHADER.get_rid(), "grain", smoke.get_rid())
		RenderingServer.shader_set_default_texture_parameter(GROUND_SHADER.get_rid(), "grain", smoke.get_rid())
	var trace := tex("trace_04")
	if trace != null:
		RenderingServer.shader_set_default_texture_parameter(LOOT_SHADER.get_rid(), "tex", trace.get_rid())

func _init() -> void:
	_shared_textures()

# --- peças --------------------------------------------------------------------------------------------------

## Cor da borda: a da classe mais funda e puxada para o violeta (a sombra da paleta do jogo, nunca preto).
static func edge_of(c: Color) -> Color:
	return c.darkened(0.3).lerp(Color(0.42, 0.26, 0.5), 0.35)

## Estilo a partir de uma cor solta (golpes básicos, curas, avisos: vfx.gd).
static func style_of(c: Color, shape := "ember") -> Dictionary:
	return {"c": c, "c2": c.lerp(Color(1.0, 0.98, 0.9), 0.72), "shape": shape, "circle": "magic_02"}

func _add_mat(c: Color, alpha := 1.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.albedo_color = Color(c.r, c.g, c.b, alpha)
	return m

## Material do sprite pintado (skill_glow.gdshader). facing: 0 de frente para a câmera, 1 em volta do eixo Y, 2 parado.
func _spr_mat(t: String, st: Dictionary, alpha := 1.0, facing := 0, body := 1.0, soft := 0.35) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = GLOW_SHADER
	m.set_shader_parameter("tex", tex(t))
	m.set_shader_parameter("tint", st["c"])
	m.set_shader_parameter("core", st["c2"])
	m.set_shader_parameter("edge", st.get("edge", edge_of(st["c"])))
	m.set_shader_parameter("alpha", alpha * (0.7 if _calm() else 1.0))
	m.set_shader_parameter("dissolve", 0.0)
	m.set_shader_parameter("body", body)
	m.set_shader_parameter("facing", facing)
	m.set_shader_parameter("soft_depth", soft)
	m.set_shader_parameter("glow", 0.9 if _dark() and not _calm() else 0.0)
	return m

func _quad() -> Mesh:
	return _cached("quad", func():
		var q := QuadMesh.new()
		q.size = Vector2(1, 1)
		return q)

## Quadrado com a origem no pé (coluna, chama): cresce para cima.
func _quad_up() -> Mesh:
	return _cached("quad_up", func():
		var q := QuadMesh.new()
		q.size = Vector2(1, 1)
		q.center_offset = Vector3(0, 0.5, 0)
		return q)

## Um sprite solto, do tamanho dado (m).
func sprite(t: String, st: Dictionary, pos: Vector3, size: float, alpha := 1.0, parent: Node3D = null, body := 1.0) -> MeshInstance3D:
	var m := _spr_mat(t, st, alpha, 0, body)
	m.set_shader_parameter("roll", randf() * TAU)
	var mi := _mi(_quad(), m, pos, parent)
	mi.scale = Vector3.ONE * size
	mi.extra_cull_margin = size
	return mi

func _solid_mat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.95
	return m

func _mi(mesh: Mesh, mat: Material, pos: Vector3, parent: Node3D = null) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	(parent if parent else self).add_child(mi)
	mi.position = pos
	return mi

func _cached(key: String, make: Callable) -> Mesh:
	if not _mesh_cache.has(key):
		_mesh_cache[key] = make.call()
	return _mesh_cache[key]

## Pedra de verdade (Stylized Nature MegaKit, CC0, a mesma do cenário) para os estilhaços das classes de pedra.
static var _rock_k := 1.0   # leva o maior lado da pedra a 1 m
func _rock_mesh() -> Mesh:
	return _cached("rock", func():
		var path := "res://assets/mundo/natureza/Rock_Medium_2.gltf"
		if ResourceLoader.exists(path):
			var n: Node = (load(path) as PackedScene).instantiate()
			var found := n.find_children("*", "MeshInstance3D", true, false)
			var m: Mesh = (found[0] as MeshInstance3D).mesh if not found.is_empty() else null
			n.free()
			if m != null:
				_rock_k = 1.0 / maxf(m.get_aabb().get_longest_axis_size(), 0.01)
				return m
		return Gear.box(Vector3(1, 0.8, 0.9)))

## Partículas por classe: [textura, tamanho mínimo, máximo, alinhada ao voo].
const BITS := {
	"rock": ["dirt_02", 0.35, 0.7, false],
	"plate": ["star_07", 0.22, 0.45, false],
	"shard": ["trace_06", 0.3, 0.6, true],
	"thorn": ["flame_05", 0.35, 0.7, true],
	"ray": ["star_06", 0.25, 0.55, false],
	"streak": ["trace_05", 0.35, 0.8, true],
	"note": ["symbol_02", 0.3, 0.6, false],
	"ember": ["fire_01", 0.16, 0.38, false],
}

func _plane() -> Mesh:
	return _cached("plane", func():
		var p := PlaneMesh.new()
		p.size = Vector2(2, 2)
		return p)

## Fita em arco no plano XZ (raio externo 1, largura relativa w, ângulo total arc); UV.x ao longo do arco. A largura
## afina nas pontas (meia-lua), como uma pincelada.
func _arc_mesh(arc: float, w: float) -> Mesh:
	var key := "arc|%.2f|%.2f" % [arc, w]
	if _mesh_cache.has(key):
		return _mesh_cache[key]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 28
	var full := arc > TAU * 0.8
	for i in n:
		var q := []
		for t in [float(i) / n, float(i + 1) / n]:
			var a: float = -arc / 2.0 + arc * t
			var o := Vector3(sin(a), 0, cos(a))
			var ww: float = w * (1.0 if full else (0.25 + 0.75 * sin(PI * clampf(t, 0.0, 1.0))))
			q.append([o * (1.0 - ww), o, t])
		for v in [[q[0][0], q[0][2], 0], [q[0][1], q[0][2], 1], [q[1][1], q[1][2], 1], [q[0][0], q[0][2], 0], [q[1][1], q[1][2], 1], [q[1][0], q[1][2], 0]]:
			st.set_uv(Vector2(v[1], v[2]))
			st.add_vertex(v[0])
	_mesh_cache[key] = st.commit()
	return _mesh_cache[key]

## Fita reta de comprimento 1 ao longo de +Z (largura 1); UV.x ao longo.
func _strip_mesh() -> Mesh:
	return _cached("strip", func():
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var q := [[Vector3(-0.5, 0, 0), Vector2(0, 0)], [Vector3(0.5, 0, 0), Vector2(0, 1)], [Vector3(0.5, 0, 1), Vector2(1, 1)],
			[Vector3(-0.5, 0, 0), Vector2(0, 0)], [Vector3(0.5, 0, 1), Vector2(1, 1)], [Vector3(-0.5, 0, 1), Vector2(1, 0)]]
		for v in q:
			st.set_uv(v[1])
			st.add_vertex(v[0])
		return st.commit())

func _trail_mat(st: Dictionary, bow := 0.0) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = TRAIL_SHADER
	m.set_shader_parameter("tex", tex("trace_05"))
	m.set_shader_parameter("tint", st["c"])
	m.set_shader_parameter("core", st["c2"])
	m.set_shader_parameter("edge", edge_of(st["c"]))
	m.set_shader_parameter("seed", randf() * 5.0)
	m.set_shader_parameter("energy", 0.95 if _calm() else (1.6 if _dark() else 1.15))
	m.set_shader_parameter("alpha", 0.7 if _calm() else 1.0)
	m.set_shader_parameter("bow", bow)
	m.set_shader_parameter("head", 0.0)
	m.set_shader_parameter("dissolve", 0.0)
	return m

## mode: 0 círculo de conjuração, 1 resíduo, 2 onda de choque, 3 faixa.
func _ground_mat(st: Dictionary, mode: int) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = GROUND_SHADER
	m.set_shader_parameter("tex", tex([str(st.get("circle", "magic_02")), "scorch_03", "circle_03", "trace_04", str(st.get("circle", "runa_3"))][mode]))
	if mode == 0:
		m.set_shader_parameter("tex2", tex("light_03"))
	m.set_shader_parameter("tint", st["c"])
	m.set_shader_parameter("tint2", st["c2"])
	m.set_shader_parameter("edge", edge_of(st["c"]))
	m.set_shader_parameter("mode", mode)
	m.set_shader_parameter("fade", 1.0)
	m.set_shader_parameter("seed", randf() * TAU)
	m.set_shader_parameter("glow", 1.5 if _dark() and not _calm() else 1.05)
	m.render_priority = -1
	return m

## Anima um parâmetro de shader de a até b.
func _tw_param(tw: Tween, m: ShaderMaterial, param: String, a: float, b: float, t: float) -> MethodTweener:
	return tw.tween_method(func(v: float): m.set_shader_parameter(param, v), a, b, t)

# --- primitivas por fase -------------------------------------------------------------------------------------

## Antecipação: estrela de luz que cresce na mão e círculo de conjuração sob os pés.
func charge_up(at: Vector3, yaw: float, st: Dictionary, t: float, circle := 1.6) -> void:
	var hand := at + Vector3(0, 1.25, 0) + Vector3(sin(yaw), 0, cos(yaw)) * 0.45
	var orb := sprite("star_09", st, hand, 0.1, 0.95)
	var tw := create_tween()
	tw.tween_property(orb, "scale", Vector3.ONE * 0.85, maxf(t, 0.08)).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(orb, "scale", Vector3.ONE * 0.1, 0.08)
	tw.tween_callback(orb.queue_free)
	_bits(hand, st, 8, -1.6, 0.0, maxf(t, 0.15), 180.0, 0.5)   # partículas puxadas para a mão (velocidade negativa)
	circle_at(at, circle, st, t + 0.35)

func circle_at(at: Vector3, radius: float, st: Dictionary, life: float) -> void:
	var m := _ground_mat(st, 0)
	m.set_shader_parameter("spin", 1.6)
	var mi := _mi(_plane(), m, at + Vector3(0, 0.09, 0))
	mi.scale = Vector3.ONE * radius * 1.12
	var tw := create_tween()
	_tw_param(tw, m, "progress", 0.3, 1.0, 0.18).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	tw.tween_interval(maxf(0.0, life - 0.4))
	_tw_param(tw, m, "fade", 1.0, 0.0, 0.22)
	tw.tween_callback(mi.queue_free)

## Disparo: pincelada em arco (yaw = para onde, tilt = inclinação do corte, arc em radianos).
func arc_trail(at: Vector3, yaw: float, radius: float, arc: float, tilt: float, st: Dictionary, t := 0.18, w := 0.3, h := 1.1) -> void:
	var root := Node3D.new()
	add_child(root)
	root.position = at + Vector3(0, h, 0)
	root.rotation = Vector3(0, yaw, tilt)
	var m := _trail_mat(st, 1.0)
	m.set_shader_parameter("tail_len", 0.9)
	var mi := _mi(_arc_mesh(arc, clampf(w * 1.5, 0.2, 0.6)), m, Vector3.ZERO, root)
	mi.scale = Vector3.ONE * radius
	var tw := create_tween()
	_tw_param(tw, m, "head", 0.0, 1.0, t).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	_tw_param(tw, m, "dissolve", 0.0, 1.0, 0.3)
	tw.tween_callback(root.queue_free)

## Disparo: estocada ou rastro reto de a até b (largura w).
func straight_trail(a: Vector3, b: Vector3, st: Dictionary, w := 0.35, t := 0.12, lift := 1.1) -> void:
	var d := b - a
	d.y = 0
	if d.length() < 0.05:
		return
	# duas pinceladas que viram para a câmera em volta do eixo da estocada: o halo largo e o fio claro
	var root := _along(a + Vector3(0, lift, 0), b + Vector3(0, lift, 0))
	var len := d.length()
	var mats := []
	for q in [["trace_05", 1.9, 0.75], ["trace_06", 0.55, 1.0]]:
		var m := _spr_mat(q[0], st, q[2], 1, 1.0, 0.1)
		var mi := _mi(_quad_up(), m, Vector3.ZERO, root)
		mi.scale = Vector3(w * float(q[1]) * 1.6, 0.05, 1)
		mi.extra_cull_margin = len
		mats.append([m, mi])
	var tw := create_tween()
	tw.set_parallel(true)
	for q in mats:
		tw.tween_property(q[1], "scale:y", len * 1.08, t).set_ease(Tween.EASE_OUT)
		_tw_param(tw, q[0], "dissolve", 0.0, 1.0, 0.26).set_delay(t)
		tw.tween_property(q[1], "scale:x", 0.02, 0.26).set_delay(t).set_ease(Tween.EASE_IN)
	tw.chain().tween_callback(root.queue_free)

## Nó em p0 com o eixo +Y apontando para p1 (fitas, raios e caudas que giram em volta do próprio eixo).
func _along(p0: Vector3, p1: Vector3, parent: Node3D = null) -> Node3D:
	var root := Node3D.new()
	(parent if parent else self).add_child(root)
	var y := (p1 - p0).normalized()
	var x := y.cross(Vector3.UP)
	x = x.normalized() if x.length() > 0.01 else Vector3.RIGHT
	root.transform = Transform3D(Basis(x, y, x.cross(y)), p0)
	return root

## Impacto: estouro pintado, estilhaços da classe, onda de choque, tufo de poeira e uma luzinha.
func burst(at: Vector3, st: Dictionary, big := false, ring_r := 1.4) -> void:
	var p := at + Vector3(0, 0.9, 0)
	flash(p, st, 2.6 if big else 1.6, big)
	if not _calm() and not _lite():
		var l := OmniLight3D.new()
		l.light_color = st["c"]
		l.light_energy = 2.5 if big else 1.4
		l.omni_range = 4.0 if big else 2.5
		l.shadow_enabled = false
		add_child(l)
		l.position = p
		var tl := create_tween()
		tl.tween_property(l, "light_energy", 0.0, 0.25)
		tl.tween_callback(l.queue_free)
	_bits(p, st, 14 if big else 8, 4.5 if big else 3.0, 0.6, 0.5, 80.0)
	if big and not _lite():
		puff(at + Vector3(0, 0.35, 0), st["c"].lerp(Color(0.93, 0.86, 0.8), 0.6), 7, ring_r * 0.45, 1.1, 0.75, 0.5)
	shock(at, ring_r * (1.5 if big else 1.0), st, 0.3)

## Clarão do impacto: estouro de tinta com uma estrela no meio, abrindo depressa e se desfazendo.
func flash(p: Vector3, st: Dictionary, size: float, big := false) -> void:
	for q in [["scorch_03" if big else "scorch_01", 1.0, 0.24, 0.9], ["star_09", 0.62, 0.14, 0.95]]:
		if q[0] == "star_09" and _calm():
			continue
		var s := sprite(q[0], st, p, size * 0.35 * float(q[1]), q[3])
		var m: ShaderMaterial = s.material_override
		var tw := create_tween()
		tw.tween_property(s, "scale", Vector3.ONE * size * float(q[1]), float(q[2]) * 0.45).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
		_tw_param(tw, m, "dissolve", 0.02, 1.0, float(q[2]))
		tw.tween_callback(s.queue_free)

## Tufo de fumaça ou poeira pintada: nuvens macias que incham, sobem um pouco e se desfazem (sem miolo claro).
func puff(at: Vector3, c: Color, amount: int, radius: float, size: float, life := 0.9, alpha := 0.55, up := 0.5) -> void:
	var st := {"c": c, "c2": c.lightened(0.35), "edge": c.lerp(Color(0.52, 0.46, 0.66), 0.55)}
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.amount = _n(amount)
	p.lifetime = life
	p.explosiveness = 0.92
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = radius
	p.direction = Vector3.UP
	p.spread = 75.0
	p.initial_velocity_min = up
	p.initial_velocity_max = up + radius * 0.9
	p.damping_min = 1.0
	p.damping_max = 2.0
	p.gravity = Vector3(0, 0.35, 0)
	p.angle_min = 0.0
	p.angle_max = 360.0
	p.angular_velocity_min = -35.0
	p.angular_velocity_max = 35.0
	p.scale_amount_min = size * 0.7
	p.scale_amount_max = size * 1.25
	p.scale_amount_curve = _swell_curve()
	p.color_ramp = _fade_ramp()
	p.mesh = _quad()
	p.material_override = _spr_mat(["smoke_04", "smoke_07", "smoke_08"].pick_random(), st, alpha, 0, 0.35, 0.6)
	add_child(p)
	p.position = at
	p.emitting = true
	get_tree().create_timer(life + 0.4).timeout.connect(p.queue_free)

static var _swell: Curve
static func _swell_curve() -> Curve:
	if _swell == null:
		_swell = Curve.new()
		_swell.add_point(Vector2(0, 0.35))
		_swell.add_point(Vector2(0.35, 0.85))
		_swell.add_point(Vector2(1, 1.0))
	return _swell

static var _ramp: Gradient
static func _fade_ramp() -> Gradient:
	if _ramp == null:
		_ramp = Gradient.new()
		_ramp.offsets = PackedFloat32Array([0.0, 0.12, 0.5, 1.0])
		_ramp.colors = PackedColorArray([Color(1, 1, 1, 0.0), Color(1, 1, 1, 1.0), Color(1, 1, 1, 0.7), Color(1, 1, 1, 0.0)])
	return _ramp

## Anel de choque no chão que corre até o raio.
func shock(at: Vector3, radius: float, st: Dictionary, t := 0.35) -> void:
	var m := _ground_mat(st, 2)
	var mi := _mi(_plane(), m, at + Vector3(0, 0.11, 0))
	mi.scale = Vector3.ONE * radius * 1.12
	var tw := create_tween()
	_tw_param(tw, m, "progress", 0.15, 0.98, t).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	_tw_param(tw.parallel(), m, "fade", 1.0, 0.0, t).set_delay(t * 0.45)
	tw.tween_callback(mi.queue_free)

## Resíduo: marca pintada no chão que demora a sumir; half_angle recorta um leque (yaw à frente).
func decal(at: Vector3, radius: float, st: Dictionary, life := 1.6, yaw := 0.0, half_angle := 3.2) -> void:
	var m := _ground_mat(st, 1)
	m.set_shader_parameter("half_angle", half_angle)
	var mi := _mi(_plane(), m, at + Vector3(0, 0.08, 0))
	mi.scale = Vector3.ONE * radius * 1.1
	mi.rotation.y = yaw
	var tw := create_tween()
	_tw_param(tw, m, "progress", 0.2, 1.0, 0.16).set_ease(Tween.EASE_OUT)
	# área grande some mais cedo (não fica cobrindo a tela)
	var k := clampf(2.5 / maxf(radius, 0.5), 0.55, 1.0)
	tw.tween_interval(life * 0.25 * k)
	_tw_param(tw, m, "fade", 1.0, 0.0, life * 0.6 * k)
	tw.tween_callback(mi.queue_free)

var _others := false   # a habilidade que está sendo desenhada é de outra pessoa

## Área grande pintada (D221): corpo ralo, borda de pincelada e o círculo de runas da classe num só plano; na borda brotam
## as línguas da classe (chama, espinho, raio de luz, placa...). Abre depressa, segura `life` e se desfaz em 0,35 s.
func area(at: Vector3, radius: float, st: Dictionary, life := 0.7, yaw := 0.0, half_angle := 3.2, tongues := true) -> void:
	var m := _ground_mat(st, 4)
	m.set_shader_parameter("tex2", tex(str(st.get("body", "light_01"))))
	m.set_shader_parameter("half_angle", half_angle)
	m.set_shader_parameter("spin", 1.2)
	# área usada por outra pessoa: runas mais fracas e miolo mais limpo (muita gente junta não vira um tapete)
	m.set_shader_parameter("rune", (0.85 if half_angle > 3.0 else 0.45) * (0.5 if _others else 1.0))
	m.set_shader_parameter("hollow", 0.85 if _others else 0.55)
	var mi := _mi(_plane(), m, at + Vector3(0, 0.1, 0))
	mi.scale = Vector3.ONE * radius / 0.93
	mi.rotation.y = yaw
	var tw := create_tween()
	_tw_param(tw, m, "progress", 0.25, 1.0, 0.2).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw.tween_interval(life)
	_tw_param(tw, m, "fade", 1.0, 0.0, 0.35)
	tw.tween_callback(mi.queue_free)
	if tongues:
		_tongues(at, radius, st, yaw, half_angle, minf(life + 0.2, 0.9))

## Tamanho (largura, altura) do que brota em pé na borda da área, por textura.
const TONGUES := {"dirt_02": [1.6, 1.4], "window_04": [0.9, 0.9], "trace_06": [0.7, 2.2], "flame_05": [2.4, 2.4],
	"muzzle_01": [1.5, 2.4], "trace_05": [1.2, 2.2], "star_08": [1.4, 1.4], "flame_06": [3.0, 3.2], "star_06": [1.0, 1.0]}

func _tongues(at: Vector3, radius: float, st: Dictionary, yaw: float, half_angle: float, life: float) -> void:
	var t := str(st.get("tongue", "star_06"))
	var dim: Array = TONGUES.get(t, [0.9, 1.2])
	var fan := half_angle < 3.0
	var n := int(clampf(radius * (1.8 if fan else 3.4), 6.0, 26.0))
	n = _n(n)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = _quad_up()
	mm.instance_count = n
	for i in n:
		var a := yaw + (lerpf(-half_angle, half_angle, (i + 0.5) / n) if fan else TAU * (i + randf_range(-0.3, 0.3)) / n)
		var d := radius * randf_range(0.86, 0.97)
		var k := randf_range(0.65, 1.2)
		mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(dim[0] * k * (1.0 if i % 2 == 0 else -1.0), dim[1] * k, 1)), Vector3(sin(a) * d, (-0.28 if t.begins_with("flame") else -0.06) * float(dim[1]) * k, cos(a) * d)))
	var m := _spr_mat(t, st, 0.92, 1, 0.7, 0.5)
	m.set_shader_parameter("flip_v", t.begins_with("trace"))
	m.set_shader_parameter("rise", 1.0)
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	mi.position = at
	mi.scale = Vector3(1, 0.1, 1)
	var tw := create_tween()
	tw.tween_property(mi, "scale:y", 1.0, 0.16).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	_tw_param(tw, m, "dissolve", 0.0, 1.0, life)
	tw.tween_callback(mi.queue_free)

## Faixa no chão que corre de a até o comprimento (golpes em linha).
func ground_line(at: Vector3, yaw: float, length: float, width: float, st: Dictionary, t := 0.18, life := 1.2) -> void:
	var m := _ground_mat(st, 3)
	var mi := _mi(_plane(), m, at + Vector3(sin(yaw), 0, cos(yaw)) * (length / 2.0) + Vector3(0, 0.09, 0))
	mi.rotation.y = yaw
	mi.scale = Vector3(width / 2.0 * 1.25, 1, length / 2.0)
	var tw := create_tween()
	_tw_param(tw, m, "progress", 0.0, 1.1, t)
	tw.tween_interval(life * 0.3)
	_tw_param(tw, m, "fade", 1.0, 0.0, life * 0.6)
	tw.tween_callback(mi.queue_free)

## Partículas na forma da classe. speed < 0 puxa para o centro (antecipação).
func _bits(at: Vector3, st: Dictionary, amount: int, speed: float, up: float, life: float, spread := 70.0, radius := 0.0) -> void:
	var shape: String = st.get("shape", "ember")
	var spec: Array = BITS.get(shape, BITS["ember"])
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.amount = _n(amount)
	p.lifetime = life
	p.explosiveness = 0.9
	p.direction = Vector3(0, maxf(up, 0.01), 0) if up >= 0.0 else Vector3(0, up, 0)
	p.spread = spread
	if radius > 0.0 or speed < 0.0:
		p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
		p.emission_sphere_radius = maxf(radius, 0.6)
	if speed < 0.0:
		p.radial_accel_min = speed * 6.0
		p.radial_accel_max = speed * 4.0
		p.initial_velocity_min = 0.0
		p.initial_velocity_max = 0.2
		p.gravity = Vector3.ZERO
	else:
		p.initial_velocity_min = speed * 0.45
		p.initial_velocity_max = speed
		p.gravity = Vector3(0, -9.0, 0) if shape in ["rock", "plate"] else (Vector3(0, 1.2, 0) if shape in ["ember", "note", "ray"] else Vector3(0, -2.5, 0))
		p.damping_min = 1.0
		p.damping_max = 3.0
	p.particle_flag_align_y = spec[3]
	if not spec[3]:
		p.angle_min = 0.0 if shape != "note" else -25.0
		p.angle_max = 360.0 if shape != "note" else 25.0
	p.scale_amount_min = spec[1]
	p.scale_amount_max = spec[2]
	p.scale_amount_curve = Gear.shrink_curve()
	p.mesh = _quad()
	p.material_override = _spr_mat(spec[0], st, 1.0, 1 if spec[3] else 0, 1.0, 0.12)
	add_child(p)
	p.position = at
	p.emitting = true
	get_tree().create_timer(life + 0.4).timeout.connect(p.queue_free)
	if shape == "rock" and speed > 0.0:   # as pedrinhas pintadas vêm com umas poucas pedras de verdade
		_rocks(at, amount / 3, speed, life)

func _rocks(at: Vector3, amount: int, speed: float, life: float) -> void:
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.amount = _n(maxi(amount, 2))
	p.lifetime = life * 1.2
	p.explosiveness = 0.95
	p.direction = Vector3.UP
	p.spread = 55.0
	p.initial_velocity_min = speed * 0.5
	p.initial_velocity_max = speed * 1.1
	p.gravity = Vector3(0, -10, 0)
	p.particle_flag_rotate_y = true
	p.angle_max = 360.0
	p.mesh = _rock_mesh()
	p.scale_amount_min = 0.14 * _rock_k
	p.scale_amount_max = 0.42 * _rock_k
	p.scale_amount_curve = Gear.shrink_curve()
	p.material_override = _solid_mat(Color(0.62, 0.47, 0.38))
	add_child(p)
	p.position = at
	p.emitting = true
	get_tree().create_timer(life * 1.2 + 0.4).timeout.connect(p.queue_free)

## Resíduo: faíscas de luz que sobem devagar e somem; fumaça pintada só fora do modo leve.
func residue(at: Vector3, radius: float, st: Dictionary, smoke := false) -> void:
	motes(at + Vector3(0, 0.2, 0), st, int(clampf(radius * 5.0, 5.0, 20.0)), radius * 0.7, 1.4)
	if smoke and not _lite():
		puff(at + Vector3(0, 0.4, 0), st["c"].lerp(Color(0.72, 0.66, 0.74), 0.72), 7, radius * 0.45, clampf(radius * 0.7, 0.9, 2.2), 1.4, 0.42)

## Pontos de luz subindo devagar numa área.
func motes(at: Vector3, st: Dictionary, amount: int, radius: float, life := 1.2, up := 0.7, parent: Node3D = null, scale := 1.0) -> void:
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.amount = _n(amount)
	p.lifetime = life
	p.explosiveness = 0.5
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(radius, 0.1, radius)
	p.direction = Vector3.UP
	p.spread = 20.0
	p.initial_velocity_min = up * 0.5
	p.initial_velocity_max = up * 1.6
	p.gravity = Vector3(0, 0.8, 0)
	p.scale_amount_min = 0.12
	p.scale_amount_max = 0.3
	p.scale_amount_curve = Gear.shrink_curve()
	p.mesh = _quad()
	p.material_override = _spr_mat("star_05" if st.get("shape", "") != "ray" else "star_07", st, 1.0, 0, 1.0, 0.1)
	(parent if parent else self).add_child(p)
	p.position = at
	p.scale = Vector3.ONE * scale
	p.emitting = true
	get_tree().create_timer(life + 0.5).timeout.connect(p.queue_free)

## Projétil: miolo de luz, cauda de cometa na direção do voo e um fio de centelhas que fica para trás.
func missile(a: Vector3, b: Vector3, st: Dictionary, arrow: bool, t: float, on_arrive := Callable()) -> void:
	var from := a + Vector3(0, 1.2, 0)
	var to := b + Vector3(0, 0.9, 0)
	if from.distance_to(to) < 0.05:
		to = from + Vector3(0, 0, 0.1)
	var root := _along(from, to)
	var tail := _mi(_quad_up(), _spr_mat("trace_06" if arrow else "trace_05", st, 1.0, 1, 1.0, 0.1), Vector3(0, -1.5 if arrow else -1.25, 0), root)
	tail.scale = Vector3(0.42, 1.75, 1) if arrow else Vector3(1.0, 1.55, 1)
	tail.extra_cull_margin = 2.0
	var core: MeshInstance3D = null
	if not arrow:
		core = sprite("star_09" if str(st.get("shape", "")) in ["ray", "note"] else "fire_01", st, Vector3.ZERO, 0.75, 1.0, root)
	else:
		core = sprite("star_07", st, Vector3.ZERO, 0.5, 0.9, root)
	var sparks := CPUParticles3D.new()
	sparks.amount = _n(18)
	sparks.lifetime = 0.35
	sparks.local_coords = false
	sparks.direction = Vector3(0, -1, 0)
	sparks.spread = 25.0
	sparks.initial_velocity_min = 0.3
	sparks.initial_velocity_max = 1.0
	sparks.gravity = Vector3.ZERO
	sparks.scale_amount_min = 0.14
	sparks.scale_amount_max = 0.32
	sparks.scale_amount_curve = Gear.shrink_curve()
	sparks.angle_max = 360.0
	sparks.mesh = _quad()
	sparks.material_override = _spr_mat("star_05", st, 0.9, 0, 1.0, 0.1)
	root.add_child(sparks)
	sparks.emitting = true
	var tw := create_tween()
	tw.tween_property(root, "position", to, t).set_trans(Tween.TRANS_SINE)
	tw.tween_callback(func():
		core.visible = false
		tail.visible = false
		sparks.emitting = false
		if on_arrive.is_valid():
			on_arrive.call())
	tw.tween_interval(0.4)
	tw.tween_callback(root.queue_free)

## Coluna de luz (cura, bênção, sentença): duas pinceladas verticais de frente para a câmera e o halo no pé. Com
## parent, acompanha o corpo (scale desfaz a escala dele).
func pillar(at: Vector3, st: Dictionary, h := 3.0, r := 0.7, t := 0.7, parent: Node3D = null, scale := 1.0) -> void:
	var root := Node3D.new()
	(parent if parent else self).add_child(root)
	root.position = at
	root.scale = Vector3.ONE * scale
	var mats := []
	for q in [["trace_05", 3.6, 1.12, 0.55], ["trace_06", 1.5, 1.0, 0.6]]:
		var m := _spr_mat(q[0], st, q[3], 1, 0.75, 0.5)
		m.set_shader_parameter("flip_v", true)
		var mi := _mi(_quad_up(), m, Vector3(0, -0.12 * h, 0), root)
		mi.scale = Vector3(r * float(q[1]) * 0.25, h * float(q[2]), 1)
		mi.extra_cull_margin = h
		mats.append([m, mi, r * float(q[1])])
	var halo := sprite("light_02", st, Vector3(0, 0.25, 0), r * 2.2, 0.35, root, 0.5)
	mats.append([halo.material_override, halo, r * 2.6])
	var tw := create_tween()
	tw.set_parallel(true)
	for q in mats:
		tw.tween_property(q[1], "scale:x", q[2], 0.14).set_ease(Tween.EASE_OUT)
		tw.tween_property(q[1], "scale:x", float(q[2]) * 0.3, t).set_delay(0.14).set_ease(Tween.EASE_IN)
		_tw_param(tw, q[0], "dissolve", 0.0, 1.0, t * 0.85).set_delay(0.14 + t * 0.15)
	tw.chain().tween_callback(root.queue_free)

## Peças da classe girando em volta da entidade (escudo, carapaça, véu).
func orbit(eid, st: Dictionary, count := 5, t := 1.0, r := 0.9) -> void:
	if eid == null or not world.entities.has(eid):
		return
	var node: Node3D = world.entities[eid]["node"]
	var inv := 1.0 / maxf(node.scale.x, 0.01)
	var root := Node3D.new()
	node.add_child(root)
	root.position = Vector3(0, 1.0 * inv, 0)
	root.scale = Vector3.ONE * inv
	var shape: String = st.get("shape", "ember")
	for i in count:
		var a := TAU * i / count
		var pos := Vector3(sin(a), randf_range(-0.4, 0.5), cos(a)) * r
		if shape == "rock":
			var piece := _mi(_rock_mesh(), _solid_mat(Color(0.62, 0.47, 0.38)), pos, root)
			piece.scale = Vector3.ONE * 0.38 * _rock_k
			piece.rotation = Vector3(randf() * TAU, a, randf() * TAU)
		else:
			var spec: Array = BITS.get(shape, BITS["ember"])
			var s := sprite(spec[0], st, pos, 0.75, 0.95, root)
			if spec[3]:
				(s.material_override as ShaderMaterial).set_shader_parameter("roll", 0.0)
	# o véu da aura: uma pincelada em redemoinho em volta do corpo
	var tm := _trail_mat(st, 0.0)
	tm.set_shader_parameter("head", 1.0)
	tm.set_shader_parameter("tail_len", 1.0)
	var band := _mi(_arc_mesh(TAU * 0.9, 0.3), tm, Vector3(0, 0.05, 0), root)
	band.scale = Vector3.ONE * r * 1.15
	root.scale = Vector3.ONE * inv * 0.2
	var tw := create_tween()
	tw.tween_property(root, "scale", Vector3.ONE * inv, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(root, "rotation:y", TAU * t * 0.8, t)
	_tw_param(tw.parallel(), tm, "dissolve", 0.0, 1.0, t)
	tw.tween_property(root, "scale", Vector3.ONE * inv * 0.05, 0.15)
	tw.tween_callback(root.queue_free)

## Raio entre dois pontos (fio incandescente, laço de proteção, corrente).
func beam(a: Vector3, b: Vector3, st: Dictionary, t := 0.35, w := 0.12) -> void:
	var p0 := a + Vector3(0, 1.2, 0)
	var p1 := b + Vector3(0, 1.0, 0)
	var d := p1.distance_to(p0)
	if d < 0.1:
		return
	var root := _along(p0, p1)
	var tw := create_tween()
	tw.set_parallel(true)
	for q in [["trace_06", 11.0, 0.7], ["trace_03", 9.0, 1.0]]:
		var m := _spr_mat(q[0], st, q[2], 1, 1.0, 0.05)
		var mi := _mi(_quad_up(), m, Vector3(0, -0.06 * d, 0), root)
		mi.scale = Vector3(w * float(q[1]), d * 1.12, 1)
		mi.extra_cull_margin = d
		tw.tween_property(mi, "scale:x", w * 0.6, t).set_ease(Tween.EASE_IN)
		_tw_param(tw, m, "dissolve", 0.0, 1.0, t * 0.6).set_delay(t * 0.5)
	for e in [Vector3.ZERO, Vector3(0, d, 0)]:
		var s := sprite("star_09", st, e, w * 7.0, 0.9, root)
		tw.tween_property(s, "scale", Vector3.ONE * w, t)
	tw.chain().tween_callback(root.queue_free)

# --- peso do golpe (D211) --------------------------------------------------------------------------------------

## Golpes com rastro da arma de verdade (a fita segue o gume pelo arco que o corpo faz).
const RIBBON_KINDS := ["slash", "slash_heavy", "judgement", "thrust", "cone_thrust", "cone_quake", "cone_wave", "fissure", "spin", "slam", "charge", "taunt_burst"]
## Golpes pesados: tremor curto da câmera (perto de quem joga, pela força da opção) e pausa no impacto.
const HEAVY_KINDS := ["slash_heavy", "judgement", "cone_quake", "fissure", "slam", "spin", "charge"]
## Fitas ativas ao mesmo tempo (os 25 bots também usam habilidades: além disso, só o rastro desenhado).
const MAX_RIBBONS := 6
var _ribbons := 0

## Fita que segue a base e a ponta do gume (vrm_character.weapon_edge) de delay até delay + t, guardando os pontos
## dos últimos ~0,12 s; um ImmediateMesh refeito por quadro, com a pincelada da classe (skill_trail.gdshader), que some pela cauda.
func weapon_ribbon(node: Node3D, st: Dictionary, delay: float, t: float, heavy: bool) -> void:
	if not node.has_method("weapon_edge") or _ribbons >= (MAX_RIBBONS >> 1 if _lite() else MAX_RIBBONS):
		return
	if not _near_view(node.global_position):
		return
	var r := Ribbon.new()
	r.src = node
	r.c = st["c"]
	r.c2 = st["c2"]
	r.life = t
	r.delay = delay
	r.keep = 0.2 if heavy else 0.15
	r.fx = self
	_ribbons += 1
	add_child(r)

class Ribbon extends MeshInstance3D:
	var src: Node3D
	var fx
	var c := Color.WHITE
	var c2 := Color.WHITE
	var life := 0.3
	var delay := 0.0
	var keep := 0.1
	var _t := 0.0
	var _pts: Array = []  # [instante, base, ponta]
	var _im := ImmediateMesh.new()

	func _ready() -> void:
		top_level = true
		global_transform = Transform3D.IDENTITY
		mesh = _im
		cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var m: ShaderMaterial = fx._trail_mat({"c": c, "c2": c2}, 1.0)   # a mesma pincelada dos arcos
		m.set_shader_parameter("head", 1.0)
		m.set_shader_parameter("tail_len", 1.0)
		m.render_priority = 2   # por cima das marcas no chão (-1) e dos rastros fixos
		material_override = m

	func _exit_tree() -> void:
		if fx != null and is_instance_valid(fx):
			fx._ribbons -= 1

	func _process(delta: float) -> void:
		_t += delta
		if _t < delay:
			return
		if _t > delay + life + keep or not is_instance_valid(src):
			queue_free()
			return
		if _t <= delay + life:
			var e: Array = src.weapon_edge()
			if e.size() == 2:
				_pts.append([_t, e[0], e[1]])
		while _pts.size() > 0 and _t - float(_pts[0][0]) > keep:
			_pts.pop_front()
		_im.clear_surfaces()
		if _pts.size() < 2:
			return
		_im.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
		for p in _pts:
			var a := clampf(1.0 - (_t - float(p[0])) / keep, 0.0, 1.0)
			# o gume novo vai até a ponta da pincelada; a cauda se afina até a ponta da arma
			var base: Vector3 = (p[2] as Vector3).lerp(p[1], 0.35 + 0.65 * a)
			for v in [[base, 0.0], [p[2], 1.0]]:
				_im.surface_set_color(Color(1, 1, 1, a))
				_im.surface_set_uv(Vector2(a * 0.95, v[1]))
				_im.surface_add_vertex(v[0])
		_im.surface_end()

## Peso do golpe pesado: tremor (world.shake_near respeita a opção "Tremor da tela"), pausa no impacto de quem golpeia
## (45 ms) e poeira baixa no ponto do golpe. Tremor cheio só quando quem joga golpeia ou é o alvo; golpe de outro
## (os bots) treme 0,3x e só bem perto. Longe da câmera ou fora da tela, nada.
func punch(eid, at: Vector3, st: Dictionary, amount: float, victim = null) -> void:
	if not _near_view(at):
		return
	if world != null and world.has_method("shake_near"):
		var me = _me_eid()
		if me != null and (eid == me or victim == me):
			world.shake_near(at, 8.0, amount)
		else:
			world.shake_near(at, 4.0, amount * 0.3)   # shake_near aceita até 1,5x o raio: 6 m
	if eid != null and world.entities.has(eid):
		var n: Node3D = world.entities[eid]["node"]
		if n.has_method("hit_stop"):
			n.hit_stop(0.045)
	var dust := {"c": st["c"].lerp(Color(0.55, 0.5, 0.42), 0.6), "c2": st["c2"], "shape": "ember"}
	puff(at + Vector3(0, 0.2, 0), dust["c"].lerp(Color(0.95, 0.88, 0.78), 0.45), 8, 0.6, 0.9, 0.7, 0.55, 0.2)

# --- entrada pelo vfx.gd --------------------------------------------------------------------------------------

func _pos(eid) -> Variant:
	if eid == null or not world.entities.has(eid):
		return null
	return world.entities[eid]["node"].position

## Conjuração com tempo (cast_start): círculo da classe sob os pés pelo tempo todo. Devolve true se desenhou.
func on_cast_start(m: Dictionary) -> bool:
	var sid := str(m.get("skill", ""))
	if not SKILL_FX.has(sid):
		return false
	var src = _pos(m.get("eid"))
	if src == null:
		return false
	var secs := maxf(0.2, float(m.get("ms", 1000)) / 1000.0)
	var st := _style(sid)
	circle_at(src, 2.0, st, secs + 0.15)
	_bits(src + Vector3(0, 0.3, 0), st, 14, 0.8, 1.0, secs, 25.0, 1.0)
	return true

## Uso de habilidade (cast). Devolve true quando desenhou (vfx.gd então só toca os sons).
func on_cast(m: Dictionary, s: Dictionary, src: Vector3, tgt, point, yaw: float, reach: float) -> bool:
	var sid := str(m.get("skill", ""))
	if not SKILL_FX.has(sid):
		return false
	var kind: String = SKILL_FX[sid]
	var st := _style(sid)
	var eff: Dictionary = s.get("effect", {})
	var eid = m.get("eid")
	var node: Node3D = world.entities[eid]["node"]
	# o golpe sai quando o corpo chega ao ponto do disparo (mesma regra do ataque básico à distância)
	var wait := 0.12
	if node.has_method("strike_in"):
		wait = clampf(float(node.strike_in()), 0.08, 0.6)
	elif node.has_method("release_in"):
		wait = clampf(float(node.release_in()), 0.08, 0.4)
	if kind in RIBBON_KINDS:
		weapon_ribbon(node, st, maxf(0.0, wait - 0.18), 0.4, kind in HEAVY_KINDS)
	var fwd := Vector3(sin(yaw), 0, cos(yaw))
	var aim = tgt if tgt != null else point
	var travel := 0.0
	if kind in ["bolt", "arrow", "mark_bolt", "pierce_arrow", "burst_area", "rain"] and aim != null:
		travel = clampf(src.distance_to(aim) / 32.0, 0.12, 0.45)
	_land[eid] = Time.get_ticks_msec() + int((wait + travel) * 1000.0)
	charge_up(src, yaw, st, wait, 1.3 if kind in ["slash", "slash_heavy", "thrust", "dash", "charge"] else 1.8)
	var go := func(): _release(kind, eid, st, eff, src, tgt, point, yaw, fwd, reach, travel, m)
	var tw := create_tween()
	tw.tween_interval(wait)
	tw.tween_callback(go)
	return true

func _release(kind: String, eid, st: Dictionary, eff: Dictionary, src: Vector3, tgt, point, yaw: float, fwd: Vector3, reach: float, travel: float, m: Dictionary) -> void:
	_release_kind(kind, eid, st, eff, src, tgt, point, yaw, fwd, reach, travel, m)
	if kind in HEAVY_KINDS:
		var p = _pos(eid)
		var base: Vector3 = p if p != null else src
		var victim = m.get("target")
		var vp = _pos(victim)
		# a poeira sai onde o golpe bate: no alvo ao alcance, ou à frente na distância do golpe (área em volta: aos pés)
		var hit_at: Vector3 = base
		if vp != null and base.distance_to(vp) <= reach + 1.0:
			hit_at = vp
		elif kind in ["slash_heavy", "judgement", "cone_quake", "fissure", "charge"]:
			hit_at = base + fwd * minf(reach, 3.0) * 0.6
		punch(eid, hit_at, st, 0.45 if kind in ["slam", "cone_quake", "fissure", "judgement"] else 0.3, victim)

func _release_kind(kind: String, eid, st: Dictionary, eff: Dictionary, src: Vector3, tgt, point, yaw: float, fwd: Vector3, reach: float, travel: float, m: Dictionary) -> void:
	var cur = _pos(eid)
	if cur != null:
		src = cur
	var me = _me_eid()
	_others = me != null and me != eid
	var t2 = _pos(m.get("target"))
	if t2 != null:
		tgt = t2
	var radius: float = float(eff.get("radius", 3.0))
	match kind:
		"slash", "slash_heavy":
			var heavy := kind == "slash_heavy"
			var at: Vector3 = src.lerp(tgt, 0.5) if tgt != null and src.distance_to(tgt) < 4.0 else src + fwd * 0.6
			arc_trail(at, yaw, 1.6 if heavy else 1.3, deg_to_rad(150), randf_range(-0.6, 0.6), st, 0.16, 0.32 if heavy else 0.24)
			if heavy:
				arc_trail(at, yaw, 1.3, deg_to_rad(120), randf_range(-0.5, 0.5) + PI * 0.1, st, 0.2, 0.2, 0.9)
			var hit_at: Vector3 = tgt if tgt != null else src + fwd * 1.5
			burst(hit_at, st, heavy)
			decal(hit_at, 1.4 if heavy else 1.0, st, 1.4)
			if heavy:
				residue(hit_at, 0.8, st)
		"judgement":
			arc_trail(src + fwd * 0.6, yaw, 1.6, deg_to_rad(160), -1.2, st, 0.18, 0.34)
			var hit_at: Vector3 = tgt if tgt != null else src + fwd * 1.5
			pillar(hit_at, st, 5.0, 0.8, 0.6)
			burst(hit_at, st, true, 2.0)
			decal(hit_at, 1.6, st, 1.6)
			residue(hit_at, 1.0, st)
		"thrust":
			var end: Vector3 = src + fwd * reach
			straight_trail(src + fwd * 0.3, end, st, 0.5, 0.1)
			ground_line(src, yaw, reach, float(eff.get("width", 1.4)), st, 0.12, 0.9)
			_bits(end + Vector3(0, 1.0, 0), st, 10, 4.0, 0.2, 0.4, 30.0)
			burst(end, st, false, 0.8)
		"cone_thrust":
			var half := deg_to_rad(float(eff.get("angleDeg", 60))) / 2.0
			for i in 3:
				var a := yaw - half * 0.7 + half * 0.7 * i
				var dir := Vector3(sin(a), 0, cos(a))
				straight_trail(src + dir * 0.3, src + dir * reach, st, 0.4, 0.1 + 0.04 * i, 1.0 + 0.1 * i)
			area(src, reach, st, 0.45, yaw, half)
			shock(src, reach, st, 0.25)
		"cone_quake", "cone_wave":
			var half := deg_to_rad(float(eff.get("angleDeg", 90))) / 2.0
			arc_trail(src, yaw, reach * 0.6, half * 2.0, 0.0, st, 0.14, 0.35, 0.8)
			area(src, reach, st, 0.7 if kind == "cone_quake" else 0.35, yaw, half)
			for i in 4:
				var a := yaw + randf_range(-half, half)
				var p := src + Vector3(sin(a), 0, cos(a)) * reach * randf_range(0.4, 0.95)
				_bits(p + Vector3(0, 0.2, 0), st, 6, 4.0 if kind == "cone_quake" else 2.5, 1.0 if kind == "cone_quake" else 0.3, 0.6, 40.0)
			if kind == "cone_wave":
				arc_trail(src, yaw, reach * 0.95, half * 2.0, 0.0, st, 0.22, 0.2, 1.0)
			else:
				residue(src + fwd * reach * 0.5, reach * 0.4, st, true)
		"fissure":
			ground_line(src, yaw, reach, float(eff.get("width", 1.6)), st, 0.25, 1.8)
			for i in 5:
				var p := src + fwd * reach * (0.2 + 0.18 * i)
				var tw := create_tween()
				tw.tween_interval(0.05 * i)
				tw.tween_callback(func(): _bits(p + Vector3(0, 0.1, 0), st, 7, 4.5, 1.0, 0.7, 25.0))
			residue(src + fwd * reach * 0.5, reach * 0.3, st, true)
			_cracks(src, fwd, reach, st)
		"spin":
			var sr := minf(reach, float(s_range(m, reach)))
			arc_trail(src, yaw, sr * 0.85, TAU * 0.95, 0.0, st, 0.24, 0.22, 0.9)
			shock(src, sr, st, 0.3)
			area(src, sr, st, 0.3)
			_bits(src + Vector3(0, 0.6, 0), st, 14, 4.0, 0.2, 0.4, 90.0, 1.0)
		"charge", "dash":
			var to: Vector3 = tgt if (kind == "charge" and tgt != null) else src
			var from: Vector3 = src - fwd * 2.5 if kind == "dash" else src
			straight_trail(from, to if kind == "charge" else src, st, 0.9, 0.12, 0.9)
			puff(src + Vector3(0, 0.2, 0), Color(0.86, 0.78, 0.66), 8, 0.5, 0.8, 0.7, 0.55, 0.3)
			_bits(src + Vector3(0, 0.8, 0), st, 10, 2.0, 0.3, 0.4, 70.0)
			if kind == "charge" and tgt != null:
				ground_line(src, yaw, src.distance_to(tgt), 0.9, st, 0.12, 0.8)
				burst(tgt, st, true)
		"bolt", "arrow", "mark_bolt", "pierce_arrow":
			var arrow := kind in ["arrow", "pierce_arrow"]
			var end: Vector3 = tgt if tgt != null else (point if point != null else src + fwd * reach)
			if kind == "pierce_arrow":
				end = src + fwd * reach
				ground_line(src, yaw, reach, float(eff.get("width", 1.2)), st, travel, 0.8)
			var victim = m.get("target")
			missile(src, end, st, arrow, travel, func():
				var e = _pos(victim)
				var at: Vector3 = e if (e != null and kind != "pierce_arrow") else end
				burst(at, st, false)
				if kind == "mark_bolt":
					orbit(victim, st, 4, 0.8, 0.7))
		"beam":
			if tgt != null:
				beam(src, tgt, st, 0.4, 0.14)
				burst(tgt, st, true)
				residue(tgt, 0.6, st, true)
		"rain", "burst_area":
			var at: Vector3 = point if point != null else (tgt if tgt != null else src)
			if kind == "burst_area":
				area(at, radius, st, travel, 0.0, 3.2, false)
			if kind == "rain":
				_rain(at, radius, st, int(eff.get("pulses", 3)), float(eff.get("intervalMs", 500)) / 1000.0)
			else:
				missile(src, at, st, false, travel, func():
					burst(at, st, true, radius)
					area(at, radius, st, 0.9)
					residue(at, radius, st, true))
		"vortex":
			var at: Vector3 = point if point != null else src
			_vortex(at, radius, st, 1.2)
		"slam", "nova", "taunt_burst", "implode":
			var r := radius if kind != "taunt_burst" else float(eff.get("radius", reach))
			if kind == "implode":
				r = reach
				shock(src, r, st, 0.35)
				_bits(src + Vector3(0, 0.6, 0), st, 18, -2.5, 0.0, 0.5, 180.0, r * 0.8)
			else:
				shock(src, r, st, 0.32)
				var tw := create_tween()
				tw.tween_interval(0.08)
				tw.tween_callback(func(): shock(src, r * 0.75, st, 0.3))
				_bits(src + Vector3(0, 0.3, 0), st, 18, 4.5, 0.9, 0.7, 50.0, r * 0.5)
			area(src, r, st, 0.8)
			if kind == "taunt_burst":
				orbit(eid, st, 6, 0.9, 1.2)
			if kind in ["slam", "nova"]:
				burst(src, st, true, r * 0.4)
				residue(src, r * 0.7, st, kind == "nova")
		"aura_up", "aura_shell", "party_aura":
			var r := 1.4 if kind != "party_aura" else float(s_range(m, reach))
			circle_at(src, minf(r, 2.0), st, 0.9)
			pillar(src, st, 2.6, 0.7, 0.6)
			_bits(src + Vector3(0, 0.2, 0), st, 14, 1.4, 1.0, 0.9, 20.0, 0.7)
			if kind == "aura_shell":
				orbit(eid, st, 6, 1.0)
			if kind == "party_aura":
				area(src, r, st, 0.5)
		"heal", "heal_burst", "revive":
			var who = m.get("target") if m.get("target") != null else eid
			var wp = _pos(who)
			if wp == null:
				wp = src
			if kind == "heal_burst":
				shock(src, float(s_range(m, reach)), st, 0.55)
				area(src, float(s_range(m, reach)), st, 0.6)
			if who != eid and kind != "heal_burst":
				missile(src, wp, st, false, 0.2)
			pillar(wp, st, 3.5 if kind == "revive" else 2.6, 0.9 if kind == "revive" else 0.6, 0.9 if kind == "revive" else 0.6)
			_bits(wp + Vector3(0, 0.1, 0), st, 18 if kind == "revive" else 10, 1.2, 1.0, 1.1, 15.0, 0.6)
		"tether":
			var who = m.get("target")
			var wp = _pos(who)
			if wp != null:
				beam(src, wp, st, 0.45, 0.08)
				orbit(who, st, 5, 1.0)
		"delayed":
			var at: Vector3 = point if point != null else src
			var ms := float(eff.get("delayMs", 2000)) / 1000.0
			area(at, radius, st, ms, 0.0, 3.2, false)
			var tw := create_tween()
			tw.tween_interval(ms)
			tw.tween_callback(func():
				burst(at, st, true, radius)
				area(at, radius, st, 0.5)
				_bits(at + Vector3(0, 0.3, 0), st, 24, 6.0, 1.0, 0.9, 40.0, radius * 0.5)
				residue(at, radius, st, true))

## Fenda da pancada em linha: um raio de brasa pintado, deitado sobre a faixa.
func _cracks(src: Vector3, fwd: Vector3, reach: float, st: Dictionary) -> void:
	for i in 3:
		var m := _spr_mat("spark_06", {"c": st["c2"], "c2": Color(1.0, 0.97, 0.85), "edge": st["c"]}, 1.0, 2, 1.0, 0.02)
		var mi := _mi(_plane(), m, src + fwd * reach * (0.18 + 0.32 * i) + Vector3(0, 0.13, 0))
		mi.rotation.y = atan2(fwd.x, fwd.z) + randf_range(-0.12, 0.12) + (PI if i == 1 else 0.0)
		mi.scale = Vector3(1.1, 1, reach * 0.19)
		var tw := create_tween()
		tw.tween_interval(0.35 + 0.08 * i)
		_tw_param(tw, m, "dissolve", 0.0, 1.0, 0.7)
		tw.tween_callback(mi.queue_free)

func s_range(m: Dictionary, fallback: float) -> float:
	var s: Dictionary = world.main.defs.get("skills", {}).get(str(m.get("skill", "")), {})
	var r = s.get("range", fallback)
	return fallback if str(r) == "weapon" else maxf(float(r), 2.0)

## Chuva de espinhos/flechas: pulsos de peças caindo do alto na área.
func _rain(at: Vector3, radius: float, st: Dictionary, pulses: int, every: float) -> void:
	var tw := create_tween()
	for i in clampi(pulses, 1, 6):
		tw.tween_callback(func():
			var p := CPUParticles3D.new()
			p.one_shot = true
			p.amount = _n(int(clampf(radius * 4.0, 8.0, 24.0)))
			p.lifetime = 0.45
			p.explosiveness = 0.6
			p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
			p.emission_box_extents = Vector3(radius * 0.75, 0.1, radius * 0.75)
			p.direction = Vector3.DOWN
			p.spread = 4.0
			p.initial_velocity_min = 12.0
			p.initial_velocity_max = 15.0
			p.gravity = Vector3(0, -10, 0)
			p.particle_flag_align_y = true
			p.scale_amount_min = 1.0
			p.scale_amount_max = 1.7
			p.mesh = _cached("shaft", func():
				var q := QuadMesh.new()
				q.size = Vector2(0.42, 1.9)
				return q)
			p.material_override = _spr_mat("trace_06", st, 1.0, 1, 0.8, 0.1)
			add_child(p)
			p.position = at + Vector3(0, 5.5, 0)
			p.emitting = true
			get_tree().create_timer(0.9).timeout.connect(p.queue_free)
			shock(at, radius, st, 0.3))
		tw.tween_interval(every)
	area(at, radius, st, pulses * every + 0.3)

## Redemoinho: fitas em arco girando subindo em espiral, poeira e anel.
func _vortex(at: Vector3, radius: float, st: Dictionary, t: float) -> void:
	for i in 3:
		var root := Node3D.new()
		add_child(root)
		root.position = at + Vector3(0, 0.3 + 0.6 * i, 0)
		var m := _trail_mat(st)
		m.set_shader_parameter("tail_len", 0.8)
		m.set_shader_parameter("head", 1.0)
		var mi := _mi(_arc_mesh(PI * 1.2, 0.25), m, Vector3.ZERO, root)
		mi.scale = Vector3.ONE * radius * (0.6 + 0.2 * i)
		var tw := create_tween()
		tw.set_parallel(true)
		tw.tween_property(root, "rotation:y", TAU * 2.0 * (1 if i % 2 == 0 else -1), t)
		_tw_param(tw, m, "dissolve", 0.0, 1.0, t).set_ease(Tween.EASE_IN)
		tw.chain().tween_callback(root.queue_free)
	shock(at, radius, st, 0.5)
	area(at, radius, st, t)
	_bits(at + Vector3(0, 0.3, 0), st, 16, 2.0, 1.0, t, 40.0, radius * 0.7)

## Golpe de habilidade acertou (hit com skill): faísca e anel da classe no alvo, quando o efeito chega lá.
func on_skill_hit(m: Dictionary) -> void:
	var sid = m.get("skill", null)
	if sid == null or not SKILL_FX.has(str(sid)) or m.get("miss", false):
		return
	var st := _style(str(sid))
	var src = m.get("src")
	var delay := 0.0
	if _land.has(src):
		delay = clampf(float(int(_land[src]) - Time.get_ticks_msec()) / 1000.0, 0.0, 0.6)
	var dst = m.get("dst")
	var crit: bool = m.get("crit", false)
	var heavy: bool = SKILL_FX[str(sid)] in HEAVY_KINDS
	var fire := func():
		var p = _pos(dst)
		if p == null:
			return
		_bits(p + Vector3(0, 1.0, 0), st, 8 if not crit else 14, 3.0, 0.5, 0.4, 70.0)
		var me = _me_eid()
		if (heavy or crit) and (me == null or src == me or dst == me) and _near_view(p):
			var dn: Node3D = world.entities[dst]["node"] if world.entities.has(dst) else null
			if dn != null and dn.has_method("hit_stop"):
				dn.hit_stop(0.05)
		if crit:
			shock(p, 1.6, st, 0.25)
	if delay > 0.01:
		var tw := create_tween()
		tw.tween_interval(delay)
		tw.tween_callback(fire)
	else:
		fire.call()

## Peças de aquecimento dos dois shaders (vfx.warm_nodes).
static func warm_nodes() -> Array:
	var out := []
	for sh in [TRAIL_SHADER, GROUND_SHADER, GLOW_SHADER]:
		var sm := ShaderMaterial.new()
		sm.shader = sh
		var mi := MeshInstance3D.new()
		var q := QuadMesh.new()
		q.size = Vector2(0.01, 0.01)
		mi.mesh = q
		mi.material_override = sm
		out.append(mi)
	return out
