extends Node3D
## Efeitos das habilidades por fases (D198): cada uma das 48 habilidades tem um TIPO de efeito (tabela SKILL_FX) e a
## classe dá a identidade (CLASS_FX: cores e a forma das partículas). Fases:
##   1. antecipação — brilho na mão/arma e círculo de conjuração girando no chão sob quem usa;
##   2. disparo — no instante em que o golpe sai (release_in do corpo): rastro de arma em arco ou reto que se desfaz
##      com ruído (skill_trail.gdshader), estocada, projétil com cauda de brilho, onda no chão;
##   3. impacto — clarão curto, faíscas na forma da classe, anel de choque e uma luzinha (não no modo leve);
##   4. resíduo — decalque de rachadura/brasa no chão (skill_ground.gdshader) e brasas ou fumaça que sobem e somem.
## "Reduzir clarões" (main.settings.reduce_flash) tira o clarão e a luz e baixa o brilho; o modo leve (Gear.light_mode)
## corta partículas pela metade, a luz e a fumaça. Chamado por vfx.gd (on_cast, on_cast_start, on_hit): quando
## on_cast devolve true, vfx.gd só toca os sons e não desenha as formas antigas por cima.

const Gear := preload("res://scripts/gear.gd")
const TRAIL_SHADER := preload("res://shaders/skill_trail.gdshader")
const GROUND_SHADER := preload("res://shaders/skill_ground.gdshader")
const GLOW_SHADER := preload("res://shaders/skill_glow.gdshader")

var vfx  # vfx.gd (dono deste nó)
var world  # world.gd

## Identidade por classe: c = cor principal, c2 = núcleo claro, shape = forma das partículas, spokes = pontas do círculo.
const CLASS_FX := {
	"breaker": {"c": Color(1.0, 0.45, 0.12), "c2": Color(1.0, 0.85, 0.55), "shape": "rock", "spokes": 5.0},
	"bastion": {"c": Color(0.9, 0.58, 0.22), "c2": Color(1.0, 0.88, 0.6), "shape": "plate", "spokes": 6.0},
	"pikeman": {"c": Color(0.38, 0.6, 1.0), "c2": Color(0.88, 0.94, 1.0), "shape": "shard", "spokes": 4.0},
	"warden": {"c": Color(0.3, 0.9, 0.18), "c2": Color(0.8, 1.0, 0.45), "shape": "thorn", "spokes": 7.0},
	"dawnshield": {"c": Color(1.0, 0.78, 0.25), "c2": Color(1.0, 0.98, 0.82), "shape": "ray", "spokes": 8.0},
	"windwalker": {"c": Color(0.1, 0.82, 1.0), "c2": Color(0.62, 0.98, 1.0), "shape": "streak", "spokes": 3.0},
	"veilsinger": {"c": Color(0.66, 0.4, 1.0), "c2": Color(1.0, 0.86, 0.55), "shape": "note", "spokes": 5.0},
	"emberweaver": {"c": Color(1.0, 0.34, 0.08), "c2": Color(1.0, 0.82, 0.35), "shape": "ember", "spokes": 6.0},
}
const DEFAULT_FX := {"c": Color(1.0, 0.9, 0.75), "c2": Color(1, 1, 1), "shape": "ember", "spokes": 6.0}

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
	return env != null and env.background_mode == Environment.BG_COLOR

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

# --- peças --------------------------------------------------------------------------------------------------

func _add_mat(c: Color, alpha := 1.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	# somar luz só no escuro: no chão claro do dia a soma estoura em branco e as peças viram recortes chapados
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD if _dark() else BaseMaterial3D.BLEND_MODE_MIX
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	var cc := c
	if not _dark():
		cc = Color.from_hsv(c.h, minf(c.s * 1.3 + 0.08, 1.0), c.v)
	m.albedo_color = Color(cc.r, cc.g, cc.b, alpha)
	return m

## Brilho macio (skill_glow.gdshader): borda some com o ângulo, núcleo claro; "alpha" anima o sumiço.
func _glow_mat(st: Dictionary, alpha := 1.0, soft := 1.6) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = GLOW_SHADER
	m.set_shader_parameter("tint", st["c"])
	m.set_shader_parameter("core", st["c2"])
	m.set_shader_parameter("alpha", alpha)
	m.set_shader_parameter("soft", soft)
	m.set_shader_parameter("glow", 0.8 if _dark() and not _calm() else 0.0)
	return m

## Esfera lisa para o brilho (a "orb" das partículas tem 6 lados: grande, vira um losango chapado).
func _orb_hi() -> Mesh:
	return _cached("orb_hi", func(): return Gear.sphere(1.0, 16, 8))

func _solid_mat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.9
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

## Malha da partícula da classe (tamanho ~1, a escala da partícula dá o tamanho final).
func _shape_mesh(shape: String) -> Mesh:
	match shape:
		"rock":
			return _cached("rock", func(): return Gear.box(Vector3(1, 0.8, 0.9)))
		"plate":
			return _cached("plate", func(): return Gear.cyl(0.8, 0.8, 0.18, 6))
		"shard", "ray", "streak":
			return _cached("shard", func(): return Gear.box(Vector3(0.18, 1.6, 0.18)))
		"thorn":
			return _cached("thorn", func(): return Gear.cyl(0.0, 0.3, 1.6, 5))
	return _cached("orb", func(): return Gear.sphere(0.6, 6, 3))

func _plane() -> Mesh:
	return _cached("plane", func():
		var p := PlaneMesh.new()
		p.size = Vector2(2, 2)
		return p)

## Fita em arco no plano XZ (raio externo 1, largura relativa w, ângulo total arc); UV.x ao longo do arco.
func _arc_mesh(arc: float, w: float) -> Mesh:
	var key := "arc|%.2f|%.2f" % [arc, w]
	if _mesh_cache.has(key):
		return _mesh_cache[key]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 24
	for i in n:
		var t0 := float(i) / n
		var t1 := float(i + 1) / n
		var a0 := -arc / 2.0 + arc * t0
		var a1 := -arc / 2.0 + arc * t1
		var o0 := Vector3(sin(a0), 0, cos(a0))
		var o1 := Vector3(sin(a1), 0, cos(a1))
		var i0 := o0 * (1.0 - w)
		var i1 := o1 * (1.0 - w)
		for v in [[i0, Vector2(t0, 0)], [o0, Vector2(t0, 1)], [o1, Vector2(t1, 1)], [i0, Vector2(t0, 0)], [o1, Vector2(t1, 1)], [i1, Vector2(t1, 0)]]:
			st.set_uv(v[1])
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

func _trail_mat(st: Dictionary) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = TRAIL_SHADER
	m.set_shader_parameter("tint", st["c"])
	m.set_shader_parameter("core", st["c2"])
	m.set_shader_parameter("seed", randf() * 50.0)
	m.set_shader_parameter("energy", 0.75 if _calm() else (1.5 if _dark() else 1.15))
	m.set_shader_parameter("head", 0.0)
	return m

func _ground_mat(st: Dictionary, mode: int) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = GROUND_SHADER
	m.set_shader_parameter("tint", st["c"])
	m.set_shader_parameter("tint2", st["c2"])
	m.set_shader_parameter("mode", mode)
	m.set_shader_parameter("seed", randf() * 50.0)
	m.set_shader_parameter("spokes", st.get("spokes", 6.0))
	m.set_shader_parameter("glow", 1.4 if _dark() and not _calm() else 1.0)
	m.render_priority = -1
	return m

## Anima um parâmetro de shader de a até b.
func _tw_param(tw: Tween, m: ShaderMaterial, param: String, a: float, b: float, t: float) -> MethodTweener:
	return tw.tween_method(func(v: float): m.set_shader_parameter(param, v), a, b, t)

# --- primitivas por fase -------------------------------------------------------------------------------------

## Antecipação: brilho que cresce na mão e círculo de conjuração sob os pés.
func charge_up(at: Vector3, yaw: float, st: Dictionary, t: float, circle := 1.6) -> void:
	var hand := at + Vector3(0, 1.25, 0) + Vector3(sin(yaw), 0, cos(yaw)) * 0.45
	var orb := _mi(_orb_hi(), _glow_mat(st, 0.95), hand)
	orb.scale = Vector3.ONE * 0.03
	var tw := create_tween()
	tw.tween_property(orb, "scale", Vector3.ONE * 0.2, maxf(t, 0.08)).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(orb, "scale", Vector3.ONE * 0.03, 0.08)
	tw.tween_callback(orb.queue_free)
	_bits(hand, st, 8, -1.6, 0.0, maxf(t, 0.15), 180.0, 0.5)   # partículas puxadas para a mão (velocidade negativa)
	circle_at(at, circle, st, t + 0.35)

func circle_at(at: Vector3, radius: float, st: Dictionary, life: float) -> void:
	var m := _ground_mat(st, 0)
	m.set_shader_parameter("width", 0.06)
	m.set_shader_parameter("spin", 1.6)
	var mi := _mi(_plane(), m, at + Vector3(0, 0.09, 0))
	mi.scale = Vector3.ONE * radius
	var tw := create_tween()
	_tw_param(tw, m, "progress", 0.3, 1.0, 0.18).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	tw.tween_interval(maxf(0.0, life - 0.4))
	_tw_param(tw, m, "fade", 1.0, 0.0, 0.22)
	tw.tween_callback(mi.queue_free)

## Disparo: rastro de arma em arco (yaw = para onde, tilt = inclinação do corte, arc em radianos).
func arc_trail(at: Vector3, yaw: float, radius: float, arc: float, tilt: float, st: Dictionary, t := 0.18, w := 0.3, h := 1.1) -> void:
	var root := Node3D.new()
	add_child(root)
	root.position = at + Vector3(0, h, 0)
	root.rotation = Vector3(0, yaw, tilt)
	var m := _trail_mat(st)
	m.set_shader_parameter("tail_len", 0.75)
	var mi := _mi(_arc_mesh(arc, w), m, Vector3.ZERO, root)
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
	var m := _trail_mat(st)
	m.set_shader_parameter("tail_len", 0.9)
	var mi := _mi(_strip_mesh(), m, a + Vector3(0, lift, 0))
	mi.rotation.y = atan2(d.x, d.z)
	mi.scale = Vector3(w, 1, d.length())
	# uma segunda fita de pé cruza a primeira: a estocada lê de qualquer ângulo de câmera
	var m2 := m
	var mi2 := _mi(_strip_mesh(), m2, Vector3.ZERO, mi)
	mi2.rotation.z = PI / 2.0
	var tw := create_tween()
	_tw_param(tw, m, "head", 0.0, 1.0, t).set_ease(Tween.EASE_OUT)
	_tw_param(tw, m, "dissolve", 0.0, 1.0, 0.28)
	tw.tween_callback(mi.queue_free)

## Impacto: clarão, faíscas da classe, anel de choque e luzinha.
func burst(at: Vector3, st: Dictionary, big := false, ring_r := 1.4) -> void:
	var p := at + Vector3(0, 0.9, 0)
	if not _calm():
		var fm := _glow_mat(st, 0.9, 2.2)
		var fl := _mi(_orb_hi(), fm, p)
		fl.scale = Vector3.ONE * (0.3 if big else 0.18)
		var tw := create_tween()
		tw.tween_property(fl, "scale", Vector3.ONE * (0.95 if big else 0.6), 0.1).set_ease(Tween.EASE_OUT)
		_tw_param(tw.parallel(), fm, "alpha", 0.9, 0.0, 0.16)
		tw.tween_callback(fl.queue_free)
		if not _lite():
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
	_bits(p, st, 18 if big else 10, 4.5 if big else 3.0, 0.6, 0.5, 80.0)
	shock(at, ring_r * (1.5 if big else 1.0), st, 0.3)

## Anel de choque no chão que corre até o raio.
func shock(at: Vector3, radius: float, st: Dictionary, t := 0.35) -> void:
	var m := _ground_mat(st, 2)
	m.set_shader_parameter("width", clampf(0.5 / maxf(radius, 0.5), 0.04, 0.2))
	var mi := _mi(_plane(), m, at + Vector3(0, 0.11, 0))
	mi.scale = Vector3.ONE * radius
	var tw := create_tween()
	_tw_param(tw, m, "progress", 0.1, 0.95, t).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	_tw_param(tw, m, "fade", 1.0, 0.0, t * 0.7).set_delay(t * 0.4)
	tw.tween_callback(mi.queue_free)

## Resíduo: decalque com ruído (rachadura, brasa) que demora a sumir; half_angle recorta um leque (yaw à frente).
func decal(at: Vector3, radius: float, st: Dictionary, life := 1.6, yaw := 0.0, half_angle := 3.2) -> void:
	var m := _ground_mat(st, 1)
	m.set_shader_parameter("half_angle", half_angle)
	var mi := _mi(_plane(), m, at + Vector3(0, 0.08, 0))
	mi.scale = Vector3.ONE * radius
	mi.rotation.y = yaw
	var tw := create_tween()
	_tw_param(tw, m, "progress", 0.2, 1.0, 0.16).set_ease(Tween.EASE_OUT)
	# área grande some mais cedo (não fica cobrindo a tela)
	var k := clampf(2.5 / maxf(radius, 0.5), 0.55, 1.0)
	tw.tween_interval(life * 0.4 * k)
	_tw_param(tw, m, "fade", 1.0, 0.0, life * 0.45 * k)
	tw.tween_callback(mi.queue_free)

## Faixa no chão com fenda que se abre de a até o comprimento (golpes em linha).
func ground_line(at: Vector3, yaw: float, length: float, width: float, st: Dictionary, t := 0.18, life := 1.2) -> void:
	var m := _ground_mat(st, 3)
	var mi := _mi(_plane(), m, at + Vector3(sin(yaw), 0, cos(yaw)) * (length / 2.0) + Vector3(0, 0.09, 0))
	mi.rotation.y = yaw
	mi.scale = Vector3(width / 2.0, 1, length / 2.0)
	var tw := create_tween()
	_tw_param(tw, m, "progress", 0.0, 1.05, t)
	tw.tween_interval(life * 0.4)
	_tw_param(tw, m, "fade", 1.0, 0.0, life * 0.6)
	tw.tween_callback(mi.queue_free)

## Partículas na forma da classe. speed < 0 puxa para o centro (antecipação).
func _bits(at: Vector3, st: Dictionary, amount: int, speed: float, up: float, life: float, spread := 70.0, radius := 0.0) -> void:
	var shape: String = st.get("shape", "ember")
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
	var sm := 0.065
	var sx := 0.14
	match shape:
		"rock":
			sm = 0.07; sx = 0.16
			p.angular_velocity_min = -360.0
			p.angular_velocity_max = 360.0
		"plate":
			sm = 0.09; sx = 0.16
		"shard", "ray", "streak", "thorn":
			p.particle_flag_align_y = true
			sm = 0.08; sx = 0.16
	p.scale_amount_min = sm
	p.scale_amount_max = sx
	p.scale_amount_curve = Gear.shrink_curve()
	p.mesh = _shape_mesh(shape)
	if shape == "rock":
		p.material_override = _solid_mat(st["c"].darkened(0.55))
	elif shape == "plate":
		p.material_override = _add_mat(st["c"], 0.9)
	else:
		p.material_override = _add_mat(st["c2"] if shape in ["ray", "note"] else st["c"], 1.0)
	add_child(p)
	p.position = at
	p.emitting = true
	get_tree().create_timer(life + 0.4).timeout.connect(p.queue_free)
	if shape == "rock":   # pedra vem com faísca laranja
		_bits_plain(at, st["c"], amount / 2, speed, life * 0.8)

func _bits_plain(at: Vector3, c: Color, amount: int, speed: float, life: float) -> void:
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.amount = _n(maxi(amount, 2))
	p.lifetime = life
	p.explosiveness = 0.95
	p.direction = Vector3.UP
	p.spread = 80.0
	p.initial_velocity_min = absf(speed) * 0.5
	p.initial_velocity_max = absf(speed) * 1.1
	p.gravity = Vector3(0, -6, 0)
	p.particle_flag_align_y = true
	p.scale_amount_min = 0.03
	p.scale_amount_max = 0.06
	p.scale_amount_curve = Gear.shrink_curve()
	p.mesh = _shape_mesh("shard")
	p.material_override = _add_mat(c, 1.0)
	add_child(p)
	p.position = at
	p.emitting = true
	get_tree().create_timer(life + 0.4).timeout.connect(p.queue_free)

## Resíduo: brasas (ou notas, luz) que sobem devagar e somem; fumaça escura só fora do modo leve.
func residue(at: Vector3, radius: float, st: Dictionary, smoke := false) -> void:
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.amount = _n(int(clampf(radius * 6.0, 6.0, 26.0)))
	p.lifetime = 1.4
	p.explosiveness = 0.5
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(radius * 0.7, 0.1, radius * 0.7)
	p.direction = Vector3.UP
	p.spread = 20.0
	p.initial_velocity_min = 0.3
	p.initial_velocity_max = 1.0
	p.gravity = Vector3(0, 0.8, 0)
	p.scale_amount_min = 0.03
	p.scale_amount_max = 0.07
	p.scale_amount_curve = Gear.shrink_curve()
	p.mesh = _shape_mesh("orb")
	p.material_override = _add_mat(st["c"], 1.0)
	add_child(p)
	p.position = at + Vector3(0, 0.2, 0)
	p.emitting = true
	get_tree().create_timer(1.9).timeout.connect(p.queue_free)
	if smoke and not _lite():
		var s := CPUParticles3D.new()
		s.one_shot = true
		s.amount = 8
		s.lifetime = 1.3
		s.explosiveness = 0.7
		s.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
		s.emission_sphere_radius = radius * 0.5
		s.direction = Vector3.UP
		s.spread = 30.0
		s.initial_velocity_min = 0.4
		s.initial_velocity_max = 0.9
		s.gravity = Vector3(0, 0.5, 0)
		s.scale_amount_min = 0.4
		s.scale_amount_max = 0.8
		var curve := Curve.new()
		curve.add_point(Vector2(0, 0.4))
		curve.add_point(Vector2(0.5, 1.0))
		curve.add_point(Vector2(1, 0.0))
		s.scale_amount_curve = curve
		s.mesh = _shape_mesh("orb")
		var sm := StandardMaterial3D.new()
		sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		sm.albedo_color = Color(0.16, 0.14, 0.13, 0.35)
		s.material_override = sm
		add_child(s)
		s.position = at + Vector3(0, 0.4, 0)
		s.emitting = true
		get_tree().create_timer(1.8).timeout.connect(s.queue_free)

## Projétil com núcleo, halo esticado na direção do voo e cauda de brilho (partículas no espaço do mundo).
func missile(a: Vector3, b: Vector3, st: Dictionary, arrow: bool, t: float, on_arrive := Callable()) -> void:
	var from := a + Vector3(0, 1.2, 0)
	var to := b + Vector3(0, 0.9, 0)
	var root := Node3D.new()
	add_child(root)
	root.position = from
	if from.distance_to(to) > 0.05:
		root.look_at_from_position(from, to + Vector3(0.001, 0, 0), Vector3.UP)
	var core := _mi(_orb_hi(), _glow_mat(st, 1.0, 0.8), Vector3.ZERO, root)
	core.scale = Vector3(0.07, 0.07, 0.42) if arrow else Vector3.ONE * 0.16
	var halo := _mi(_orb_hi(), _glow_mat(st, 0.55, 2.0), Vector3(0, 0, 0.15), root)
	halo.scale = Vector3(0.18, 0.18, 0.85) if arrow else Vector3(0.34, 0.34, 0.8)
	var tail := CPUParticles3D.new()
	tail.amount = _n(24)
	tail.lifetime = 0.35
	tail.local_coords = false
	tail.direction = Vector3(0, 0, 1)
	tail.spread = 12.0
	tail.initial_velocity_min = 0.2
	tail.initial_velocity_max = 0.8
	tail.gravity = Vector3.ZERO
	tail.scale_amount_min = 0.06
	tail.scale_amount_max = 0.12
	tail.scale_amount_curve = Gear.shrink_curve()
	tail.mesh = _shape_mesh("orb")
	tail.material_override = _add_mat(st["c"], 1.0)
	root.add_child(tail)
	tail.emitting = true
	var tw := create_tween()
	tw.tween_property(root, "position", to, t).set_trans(Tween.TRANS_SINE)
	tw.tween_callback(func():
		core.visible = false
		halo.visible = false
		tail.emitting = false
		if on_arrive.is_valid():
			on_arrive.call())
	tw.tween_interval(0.4)
	tw.tween_callback(root.queue_free)

## Coluna de luz (cura, bênção, sentença) presa ao chão.
func pillar(at: Vector3, st: Dictionary, h := 3.0, r := 0.7, t := 0.7) -> void:
	# luz da classe com borda macia (não um cilindro branco opaco): só as laterais, sem tampa
	var a0 := 0.35 if not _calm() else 0.2
	var pm := _glow_mat({"c": st["c"], "c2": st["c"].lerp(st["c2"], 0.5)}, a0, 1.2)
	var mi := _mi(_cached("pillar_open", func(): return _tube_mesh()), pm, at)
	mi.scale = Vector3(r * 0.2, h, r * 0.2)
	var tw := create_tween()
	tw.tween_property(mi, "scale", Vector3(r, h, r), 0.12).set_ease(Tween.EASE_OUT)
	tw.tween_property(mi, "scale", Vector3(r * 0.1, h, r * 0.1), t).set_ease(Tween.EASE_IN)
	_tw_param(tw.parallel(), pm, "alpha", a0, 0.0, t)
	tw.tween_callback(mi.queue_free)

## Tubo aberto (raio 1, altura 0..1, sem tampas), com normais para fora: a coluna de luz.
func _tube_mesh() -> Mesh:
	var stt := SurfaceTool.new()
	stt.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 20
	for i in n:
		var a0 := TAU * i / n
		var a1 := TAU * (i + 1) / n
		var d0 := Vector3(sin(a0), 0, cos(a0))
		var d1 := Vector3(sin(a1), 0, cos(a1))
		for v in [[d0, 0.0], [d1, 0.0], [d1, 1.0], [d0, 0.0], [d1, 1.0], [d0, 1.0]]:
			stt.set_normal(v[0])
			stt.add_vertex(v[0] + Vector3(0, v[1], 0))
	return stt.commit()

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
	var mat: Material = _solid_mat(st["c"].darkened(0.5)) if shape == "rock" else _add_mat(st["c"], 0.85)
	for i in count:
		var a := TAU * i / count
		var piece := _mi(_shape_mesh(shape), mat, Vector3(sin(a), randf_range(-0.4, 0.5), cos(a)) * r, root)
		piece.scale = Vector3.ONE * (0.22 if shape in ["rock", "plate"] else 0.16)
		piece.rotation = Vector3(randf() * TAU, a, randf() * TAU)
		if shape == "plate":
			piece.rotation = Vector3(PI / 2.0, a, 0)
	root.scale = Vector3.ONE * inv * 0.2
	var tw := create_tween()
	tw.tween_property(root, "scale", Vector3.ONE * inv, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(root, "rotation:y", TAU * t * 0.8, t)
	tw.tween_property(root, "scale", Vector3.ONE * inv * 1.4, 0.15)
	tw.tween_callback(root.queue_free)

## Raio entre dois pontos (fio incandescente, laço de proteção).
func beam(a: Vector3, b: Vector3, st: Dictionary, t := 0.35, w := 0.12) -> void:
	var p0 := a + Vector3(0, 1.2, 0)
	var p1 := b + Vector3(0, 1.0, 0)
	var d := p1.distance_to(p0)
	if d < 0.1:
		return
	var root := Node3D.new()
	add_child(root)
	root.position = (p0 + p1) / 2.0
	root.look_at_from_position(root.position, p1 + Vector3(0.001, 0, 0), Vector3.UP)
	var inner := _mi(_cached("beam", func(): return Gear.cyl(1.0, 1.0, 1.0, 8)), _add_mat(st["c2"], 0.95), Vector3.ZERO, root)
	inner.rotation.x = PI / 2.0
	inner.scale = Vector3(w * 0.5, d, w * 0.5)
	var outer := _mi(_cached("beam", func(): return Gear.cyl(1.0, 1.0, 1.0, 8)), _add_mat(st["c"], 0.4), Vector3.ZERO, root)
	outer.rotation.x = PI / 2.0
	outer.scale = Vector3(w * 1.6, d, w * 1.6)
	var tw := create_tween()
	tw.tween_property(root, "scale", Vector3(0.2, 0.2, 1.0), t).set_ease(Tween.EASE_IN)
	tw.tween_callback(root.queue_free)

# --- peso do golpe (D211) --------------------------------------------------------------------------------------

## Golpes com rastro da arma de verdade (a fita segue o gume pelo arco que o corpo faz).
const RIBBON_KINDS := ["slash", "slash_heavy", "judgement", "thrust", "cone_thrust", "cone_quake", "cone_wave", "fissure", "spin", "slam", "charge", "taunt_burst"]
## Golpes pesados: tremor curto da câmera (perto de quem joga, pela força da opção) e pausa no impacto.
const HEAVY_KINDS := ["slash_heavy", "judgement", "cone_quake", "fissure", "slam", "spin", "charge"]
## Fitas ativas ao mesmo tempo (os 25 bots também usam habilidades: além disso, só o rastro desenhado).
const MAX_RIBBONS := 6
var _ribbons := 0

## Fita que segue a base e a ponta do gume (vrm_character.weapon_edge) de delay até delay + t, guardando os pontos
## dos últimos ~0,12 s; um ImmediateMesh refeito por quadro, com cor da classe e núcleo claro, que some pela cauda.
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
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.vertex_color_use_as_albedo = true
		m.no_depth_test = false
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
			var mid: Vector3 = (p[1] as Vector3).lerp(p[2], 0.55)
			_im.surface_set_color(Color(c.r, c.g, c.b, 0.3 * a))
			_im.surface_add_vertex(p[1])
			_im.surface_set_color(Color(c2.r, c2.g, c2.b, 0.9 * a))
			_im.surface_add_vertex(mid)
		_im.surface_end()
		_im.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
		for p in _pts:
			var a := clampf(1.0 - (_t - float(p[0])) / keep, 0.0, 1.0)
			var mid: Vector3 = (p[1] as Vector3).lerp(p[2], 0.55)
			_im.surface_set_color(Color(c2.r, c2.g, c2.b, 0.9 * a))
			_im.surface_add_vertex(mid)
			_im.surface_set_color(Color(c.r, c.g, c.b, 0.8 * a))
			_im.surface_add_vertex(p[2])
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
	_bits(at + Vector3(0, 0.12, 0), dust, 10, 2.6, 0.15, 0.45, 85.0, 0.6)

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
			decal(src, reach, st, 1.0, yaw, half)
			shock(src, reach, st, 0.25)
		"cone_quake", "cone_wave":
			var half := deg_to_rad(float(eff.get("angleDeg", 90))) / 2.0
			arc_trail(src, yaw, reach * 0.6, half * 2.0, 0.0, st, 0.14, 0.35, 0.8)
			decal(src, reach, st, 1.5 if kind == "cone_quake" else 0.9, yaw, half)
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
		"spin":
			var sr := minf(reach, float(s_range(m, reach)))
			arc_trail(src, yaw, sr * 0.85, TAU * 0.95, 0.0, st, 0.24, 0.22, 0.9)
			shock(src, sr, st, 0.3)
			decal(src, sr, st, 0.8)
			_bits(src + Vector3(0, 0.6, 0), st, 14, 4.0, 0.2, 0.4, 90.0, 1.0)
		"charge", "dash":
			var to: Vector3 = tgt if (kind == "charge" and tgt != null) else src
			var from: Vector3 = src - fwd * 2.5 if kind == "dash" else src
			straight_trail(from, to if kind == "charge" else src, st, 0.9, 0.12, 0.9)
			_bits(src + Vector3(0, 0.2, 0), {"c": Color(0.6, 0.52, 0.42), "c2": Color(0.8, 0.72, 0.6), "shape": "ember"}, 10, 1.6, 0.4, 0.6, 60.0)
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
			circle_at(at, radius, st, travel + 0.5)
			if kind == "rain":
				_rain(at, radius, st, int(eff.get("pulses", 3)), float(eff.get("intervalMs", 500)) / 1000.0)
			else:
				missile(src, at, st, false, travel, func():
					burst(at, st, true, radius)
					decal(at, radius, st, 2.2)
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
			decal(src, r, st, 1.6)
			if kind == "taunt_burst":
				orbit(eid, st, 6, 0.9, 1.2)
			if kind in ["slam", "nova"]:
				burst(src, st, true, r * 0.4)
				residue(src, r * 0.7, st, kind == "nova")
		"aura_up", "aura_shell", "party_aura":
			var r := 1.4 if kind != "party_aura" else float(s_range(m, reach))
			circle_at(src, r, st, 0.9)
			pillar(src, st, 2.6, 0.7, 0.6)
			_bits(src + Vector3(0, 0.2, 0), st, 14, 1.4, 1.0, 0.9, 20.0, 0.7)
			if kind == "aura_shell":
				orbit(eid, st, 6, 1.0)
			if kind == "party_aura":
				shock(src, r, st, 0.5)
		"heal", "heal_burst", "revive":
			var who = m.get("target") if m.get("target") != null else eid
			var wp = _pos(who)
			if wp == null:
				wp = src
			if kind == "heal_burst":
				shock(src, float(s_range(m, reach)), st, 0.55)
				circle_at(src, float(s_range(m, reach)) * 0.5, st, 0.9)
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
			decal(at, radius, st, ms + 1.5)
			var tw := create_tween()
			tw.tween_interval(ms)
			tw.tween_callback(func():
				burst(at, st, true, radius)
				_bits(at + Vector3(0, 0.3, 0), st, 24, 6.0, 1.0, 0.9, 40.0, radius * 0.5)
				residue(at, radius, st, true))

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
			p.scale_amount_min = 0.12
			p.scale_amount_max = 0.2
			p.mesh = _shape_mesh(st.get("shape", "thorn"))
			p.material_override = _add_mat(st["c"], 1.0)
			add_child(p)
			p.position = at + Vector3(0, 5.5, 0)
			p.emitting = true
			get_tree().create_timer(0.9).timeout.connect(p.queue_free)
			shock(at, radius, st, 0.3))
		tw.tween_interval(every)
	decal(at, radius, st, pulses * every + 1.0)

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
	decal(at, radius, st, t + 0.6)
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
