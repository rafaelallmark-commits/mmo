extends Node3D
## Coroa dourada da equipe (D209): aro com cinco pontas e gemas, letras "GM" na frente e atrás, girando devagar e
## flutuando sobre a cabeça, com brilho emissivo e algumas centelhas douradas. Toda procedural (primitivas).
## Quem decide se aparece é world.gd (campo staff do servidor; some com gi, o mestre invisível).

const GOLD := Color("#f2c04a")
const GOLD_DEEP := Color("#b9832a")
const RADIUS := 0.2
const BAND_H := 0.11
const SPIN := 0.7       # rad/s
const BOB := 0.035      # m, amplitude da flutuação
const BOB_HZ := 0.45

var base_y := 0.0
var _t := 0.0
var _spin: Node3D

static func gold_material(energy := 0.55, color := GOLD) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.metallic = 1.0
	m.roughness = 0.22
	m.metallic_specular = 0.8
	m.emission_enabled = true
	m.emission = color
	m.emission_energy_multiplier = energy
	m.rim_enabled = true
	m.rim = 0.6
	m.rim_tint = 0.2
	return m

func _init() -> void:
	name = "GmCrown"
	_t = randf() * 10.0
	_spin = Node3D.new()
	add_child(_spin)
	var gold := gold_material()
	var deep := gold_material(0.35, GOLD_DEEP)
	# aro: tubo (fora e dentro) com dois frisos
	var band := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = RADIUS
	cyl.bottom_radius = RADIUS * 0.93
	cyl.height = BAND_H
	cyl.radial_segments = 28
	cyl.rings = 1
	cyl.cap_top = false
	cyl.cap_bottom = false
	band.mesh = cyl
	band.material_override = gold
	_spin.add_child(band)
	var inner := MeshInstance3D.new()
	var cin := cyl.duplicate() as CylinderMesh
	cin.top_radius = RADIUS * 0.94
	cin.bottom_radius = RADIUS * 0.87
	cin.flip_faces = true
	inner.mesh = cin
	inner.material_override = deep
	_spin.add_child(inner)
	for y in [-BAND_H * 0.5, BAND_H * 0.5]:
		var rim := MeshInstance3D.new()
		var tor := TorusMesh.new()
		var r: float = RADIUS * (0.93 if y < 0.0 else 1.0)
		tor.inner_radius = r - 0.012
		tor.outer_radius = r + 0.012
		tor.rings = 28
		tor.ring_segments = 8
		rim.mesh = tor
		rim.position.y = y
		rim.material_override = deep
		_spin.add_child(rim)
	# cinco pontas (cones de quatro lados) com uma gema na ponta; as pontas ficam entre as letras
	var gem_mat := gold_material(1.6, Color("#fff1b0"))
	for i in 5:
		var a := TAU * (float(i) + 0.5) / 5.0
		var dir := Vector3(sin(a), 0.0, cos(a))
		var spike := MeshInstance3D.new()
		var cone := CylinderMesh.new()
		cone.top_radius = 0.0
		cone.bottom_radius = 0.055
		cone.height = 0.13
		cone.radial_segments = 4
		cone.rings = 1
		spike.mesh = cone
		spike.material_override = gold
		spike.position = dir * RADIUS * 0.99 + Vector3.UP * (BAND_H * 0.5 + 0.06)
		spike.rotation.y = a + PI * 0.25
		spike.rotation.x = 0.0
		_spin.add_child(spike)
		var gem := MeshInstance3D.new()
		var sph := SphereMesh.new()
		sph.radius = 0.022
		sph.height = 0.044
		sph.radial_segments = 10
		sph.rings = 5
		gem.mesh = sph
		gem.material_override = gem_mat
		gem.position = dir * RADIUS * 0.99 + Vector3.UP * (BAND_H * 0.5 + 0.135)
		_spin.add_child(gem)
	# letras GM gravadas no aro, na frente e atrás (giram com a coroa)
	for back in [false, true]:
		var l := Label3D.new()
		l.text = "GM"
		l.font_size = 64
		l.pixel_size = 0.0016
		l.modulate = Color("#fff6d6")
		l.outline_size = 14
		l.outline_modulate = Color("#6a3e08")
		l.double_sided = false
		l.shaded = false
		l.billboard = BaseMaterial3D.BILLBOARD_DISABLED
		l.position = Vector3(0.0, 0.0, (RADIUS + 0.004) * (-1.0 if back else 1.0))
		l.rotation.y = PI if back else 0.0
		_spin.add_child(l)
	# centelhas douradas que sobem devagar em volta
	var p := CPUParticles3D.new()
	p.amount = 18
	p.lifetime = 1.4
	p.preprocess = 1.4
	p.local_coords = false
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	p.emission_ring_axis = Vector3.UP
	p.emission_ring_radius = RADIUS * 1.25
	p.emission_ring_inner_radius = RADIUS * 0.6
	p.emission_ring_height = BAND_H
	p.direction = Vector3.UP
	p.spread = 25.0
	p.gravity = Vector3(0.0, 0.12, 0.0)
	p.initial_velocity_min = 0.05
	p.initial_velocity_max = 0.18
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.0
	var curve := Curve.new()
	curve.add_point(Vector2(0.0, 0.0))
	curve.add_point(Vector2(0.25, 1.0))
	curve.add_point(Vector2(1.0, 0.0))
	p.scale_amount_curve = curve
	var q := QuadMesh.new()
	q.size = Vector2(0.05, 0.05)
	var pm := StandardMaterial3D.new()
	pm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	pm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	pm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	pm.albedo_texture = _spark_tex()
	pm.albedo_color = Color("#ffd970")
	q.material = pm
	p.mesh = q
	add_child(p)

## Estrela de quatro pontas suave, desenhada uma vez (32x32).
static var _tex: ImageTexture
static func _spark_tex() -> ImageTexture:
	if _tex:
		return _tex
	var n := 32
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	for y in n:
		for x in n:
			var u := (float(x) + 0.5) / n * 2.0 - 1.0
			var v := (float(y) + 0.5) / n * 2.0 - 1.0
			var core := clampf(1.0 - sqrt(u * u + v * v) * 2.2, 0.0, 1.0)
			var cross := clampf(1.0 - absf(u) * 9.0, 0.0, 1.0) * clampf(1.0 - absf(v), 0.0, 1.0) + clampf(1.0 - absf(v) * 9.0, 0.0, 1.0) * clampf(1.0 - absf(u), 0.0, 1.0)
			var a := clampf(core + cross * 0.8, 0.0, 1.0)
			img.set_pixel(x, y, Color(1.0, 1.0, 1.0, a))
	_tex = ImageTexture.create_from_image(img)
	return _tex

func _ready() -> void:
	# sem sombra: a coroa é marca, não peça do mundo
	for n in find_children("*", "GeometryInstance3D", true, false):
		(n as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _process(delta: float) -> void:
	_t += delta
	_spin.rotation.y = fmod(_t * SPIN, TAU)
	position.y = base_y + sin(_t * TAU * BOB_HZ) * BOB
