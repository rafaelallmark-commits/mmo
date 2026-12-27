extends Node3D
## Cena 3D atrás das telas de menu: uma vila à beira do rio numa manhã clara, com um personagem
## em destaque (prévia da seleção e da criação). A câmera muda conforme a tela.

const Art = preload("res://scripts/art.gd")
const Kit = preload("res://scripts/kit_models.gd")

var camera: Camera3D
var preview: Node3D
var view := "title"
var stage: Node3D  # pedestal e luzes da prévia (só nas telas de personagem)
var _spin := 0.5
var _t := 0.0
const VIEWS := {
	"title": [Vector3(-4, 3.2, 13), Vector3(-2, 2.6, -8)],
	"login": [Vector3(6, 3.0, 11), Vector3(1, 2.4, -8)],
	"chars": [Vector3(0, 1.5, 4.5), Vector3(0, 1.05, 0)],
	"create": [Vector3(0, 1.5, 4.5), Vector3(0, 1.05, 0)],
}

func _ready() -> void:
	var env := WorldEnvironment.new()
	env.environment = _sky()
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42, -50, 0)
	sun.light_color = Color("#ffeccb")
	sun.light_energy = 0.95
	sun.shadow_enabled = true
	add_child(sun)
	Art.publish_sun(sun)
	var ground := PlaneMesh.new()
	ground.size = Vector2(160, 160)
	var gm: ShaderMaterial = Art.ground(Color("#8fbf55"), Color("#6fae58"))
	gm.set_shader_parameter("shade_tint", Color("#8f8fd0"))
	Art.part(self, ground, gm, Vector3.ZERO)
	var river := PlaneMesh.new()
	river.size = Vector2(160, 7)
	Art.part(self, river, Art.water(), Vector3(0, 0.03, -11))
	# vila à beira do rio, com peças prontas dos kits (altura em metros)
	for e in [["town/watermill", 6.5, -15.5, 3.2, 0.0], ["castle/tower-square", 34.0, -46.0, 9.0, 0.3],
			["town/cart", -4.6, -3.2, 1.5, 0.7], ["town/stall-green", -7.5, -4.6, 2.3, 0.5], ["town/stall-red", 7.6, -4.2, 2.3, -0.5],
			["nature/tent_detailedOpen", 11.0, -5.5, 2.0, -0.7], ["nature/campfire_stones", 9.0, -2.6, 0.35, 0.0], ["town/lantern", -3.0, -1.6, 2.2, 0.0],
			["town/lantern", 3.4, -2.6, 2.2, 0.0], ["town/banner-green", 5.2, -4.4, 2.2, 0.0], ["nature/log_stack", -9.5, -1.5, 0.9, 1.0], ["nature/sign", 4.9, 1.0, 1.2, -0.4]]:
		_prop(e[0], Vector3(e[1], 0, e[2]), e[3], e[4])
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var leaves := [Color("#7fbf5a"), Color("#5fae7a"), Color("#a5c85a"), Color("#c3d66e")]
	for i in 130:
		var at := rng.randf() * TAU
		var r := rng.randf_range(9.0, 48.0)
		var p := Vector3(cos(at) * r, 0, sin(at) * r)
		if absf(p.z + 11) < 5.5 or p.z > -4.0 or (absf(p.x) < 9.0 and p.z > -8.0):
			continue
		var k := rng.randf()
		if k < 0.5:
			_prop(["nature/tree_oak", "nature/tree_default", "nature/tree_detailed", "nature/tree_fat", "nature/tree_pineRoundA"][rng.randi() % 5], p, rng.randf_range(3.6, 6.0), rng.randf() * TAU, {"leafs": leaves[rng.randi() % 4]})
		elif k < 0.8:
			_prop("nature/plant_bushDetailed", p, rng.randf_range(0.7, 1.2), rng.randf() * TAU, {"leafs": leaves[rng.randi() % 3]})
		else:
			_prop(["nature/rock_largeA", "nature/rock_largeC"][rng.randi() % 2], p, rng.randf_range(0.7, 1.4), rng.randf() * TAU)
	for i in 130:
		var p2 := Vector3(rng.randf_range(-16, 16), 0, rng.randf_range(-7, 9))
		if p2.length() < 1.6:
			continue
		var f: String = ["nature/plant_bush", "nature/flower_redA", "nature/flower_yellowA", "nature/flower_purpleA"][rng.randi() % 4]
		_prop(f, p2, rng.randf_range(0.16, 0.34), rng.randf() * TAU, {"grass": Color("#9ad867"), "leafs": Color("#8ed060")})
	_build_stage()
	camera = Camera3D.new()
	camera.fov = 40
	add_child(camera)
	camera.current = true
	set_view("title")

## Céu claro de manhã, nuvens creme e neblina lavanda ao longe.
func _sky() -> Environment:
	var e: Environment = Art.environment("estrada_velha")
	if e.sky and e.sky.sky_material is ShaderMaterial:
		var sm := e.sky.sky_material as ShaderMaterial
		sm.set_shader_parameter("top_color", Color("#5f9ede"))
		sm.set_shader_parameter("horizon_color", Color("#f6e2c0"))
		sm.set_shader_parameter("ground_color", Color("#cfd9c4"))
		sm.set_shader_parameter("cloud_lit", Color("#fffaf0"))
		sm.set_shader_parameter("cloud_shade", Color("#dccdf0"))
		sm.set_shader_parameter("cloud_cover", 0.28)
	e.ambient_light_color = Color("#cfcaf0")
	e.ambient_light_energy = minf(e.ambient_light_energy, 0.5)
	e.fog_light_color = Color("#c9cdf0")
	e.fog_density = 0.45
	e.fog_depth_begin = 30.0
	e.fog_depth_end = 110.0
	e.fog_sky_affect = 0.0
	return e

func _prop(id: String, at: Vector3, height: float, rot: float, recolor := {}) -> void:
	if not ResourceLoader.exists("res://assets/kenney/" + id + ".glb"):
		return
	var m: ArrayMesh = Kit.mesh(id, recolor, Color.WHITE, 0.0, 0.0)
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.scale = Vector3.ONE * (height / maxf(m.get_aabb().size.y, 0.01))
	mi.position = at
	mi.rotation.y = rot
	add_child(mi)

## Pedestal de pedra clara com um fio de ouro e pontos de luz subindo: a prévia do personagem fica destacada do fundo.
func _build_stage() -> void:
	stage = Node3D.new()
	add_child(stage)
	Art.part(stage, Art.cyl(0.92, 1.0, 0.1, 48), Art.toon(Color("#b9a98e"), false), Vector3(0, 0.05, 0))
	Art.part(stage, Art.cyl(0.78, 0.82, 0.08, 48), Art.toon(Color("#d8c8a8"), false), Vector3(0, 0.14, 0))
	var ring := TorusMesh.new()
	ring.inner_radius = 0.7
	ring.outer_radius = 0.73
	ring.rings = 48
	Art.part(stage, ring, Art.toon(Color("#e3b04a"), false, Color(0.35, 0.22, 0.04)), Vector3(0, 0.175, 0))
	var key := SpotLight3D.new()
	key.position = Vector3(1.6, 3.2, 3.0)
	key.light_color = Color("#ffe2b8")
	key.light_energy = 0.55
	key.spot_range = 9.0
	key.spot_angle = 28.0
	stage.add_child(key)
	key.look_at_from_position(key.position, Vector3(0, 0.9, 0), Vector3.UP)
	var rim := OmniLight3D.new()
	rim.position = Vector3(-1.2, 2.0, -1.4)
	rim.light_color = Color("#8fd0ff")
	rim.light_energy = 0.7
	rim.omni_range = 4.0
	stage.add_child(rim)
	var glow := OmniLight3D.new()
	glow.position = Vector3(0, 0.45, 0.6)
	glow.light_color = Color("#ffe0a0")
	glow.light_energy = 0.12
	glow.omni_range = 2.2
	stage.add_child(glow)
	var embers := CPUParticles3D.new()
	embers.amount = 28
	embers.lifetime = 3.5
	embers.position = Vector3(0, 0.2, 0)
	embers.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	embers.emission_ring_axis = Vector3.UP
	embers.emission_ring_radius = 0.78
	embers.emission_ring_inner_radius = 0.6
	embers.emission_ring_height = 0.05
	embers.direction = Vector3.UP
	embers.spread = 12.0
	embers.gravity = Vector3(0, 0.15, 0)
	embers.initial_velocity_min = 0.15
	embers.initial_velocity_max = 0.4
	embers.scale_amount_min = 0.5
	embers.scale_amount_max = 1.0
	var q := QuadMesh.new()
	q.size = Vector2(0.018, 0.018)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.albedo_color = Color(1.0, 0.92, 0.65)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.vertex_color_use_as_albedo = true
	q.material = m
	embers.mesh = q
	var ramp := Gradient.new()
	ramp.set_color(0, Color(1, 0.95, 0.7, 1))
	ramp.set_color(1, Color(1, 0.85, 0.5, 0))
	embers.color_ramp = ramp
	stage.add_child(embers)
	stage.visible = false

func set_view(v: String) -> void:
	view = v
	if stage:
		stage.visible = v in ["chars", "create"]
	if preview:
		preview.visible = v in ["chars", "create"]

## Tira o personagem da prévia (conta sem personagens, depois de excluir o último).
func clear_character() -> void:
	if preview:
		preview.queue_free()
		preview = null

## Mostra (ou troca) o personagem da prévia. weapon: o id do item da arma (ou só a família); gear: as peças do kit da
## classe (data/classes.json; D192), como o personagem entra no mundo.
func show_character(class_id: String, weapon: String, gear := {}) -> void:
	if preview:
		preview.queue_free()
	preview = Art.character(class_id, weapon, false, Color("#c9b07a"), 0, "?", "", 0, gear)
	preview.position = Vector3(0, 0.18, 0)  # em cima do pedestal
	preview.rotation.y = _spin
	add_child(preview)
	preview.visible = view in ["chars", "create"]

func _process(delta: float) -> void:
	_t += delta
	var target: Array = VIEWS.get(view, VIEWS["title"])
	var pos: Vector3 = target[0]
	if view == "title":
		pos.x += sin(_t * 0.08) * 5.0  # passeio lento de um lado a outro, sempre com a vila ao fundo
	camera.position = camera.position.lerp(pos, 1.0 - exp(-5.0 * delta))  # igual em qualquer FPS (D189)
	camera.look_at(target[1], Vector3.UP)
	if preview:
		# giro lento e contínuo (vitrine), guardado para o próximo personagem continuar do mesmo ângulo
		_spin = wrapf(_spin + delta * 0.35, -PI, PI)
		preview.rotation.y = _spin
