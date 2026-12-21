extends Node3D
## Cena 3D atrás das telas de menu: a ponte da abertura ao amanhecer, com um personagem
## em destaque (prévia da seleção e da criação). A câmera muda conforme a tela.

const Art = preload("res://scripts/art.gd")

var camera: Camera3D
var preview: Node3D
var view := "title"
var stage: Node3D  # pedestal e luzes da prévia (só nas telas de personagem)
var _spin := 0.5
var _t := 0.0
const VIEWS := {
	"title": [Vector3(9, 4.5, 13), Vector3(0, 1.6, -4)],
	"login": [Vector3(-7, 3.5, 9), Vector3(1, 1.4, 0)],
	"chars": [Vector3(0, 1.5, 4.5), Vector3(0, 1.05, 0)],
	"create": [Vector3(0, 1.5, 4.5), Vector3(0, 1.05, 0)],
}

func _ready() -> void:
	var env := WorldEnvironment.new()
	env.environment = Art.environment("estrada_velha")
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-35, -60, 0)
	sun.light_color = Color("#ffd9b0")
	sun.light_energy = 1.05
	sun.shadow_enabled = true
	add_child(sun)
	Art.publish_sun(sun)
	var ground := PlaneMesh.new()
	ground.size = Vector2(120, 120)
	Art.part(self, ground, Art.ground(Color("#857549"), Color("#677a44")), Vector3.ZERO)
	# rio e ponte de pedra
	var river := PlaneMesh.new()
	river.size = Vector2(120, 10)
	Art.part(self, river, Art.water(), Vector3(0, 0.03, -8))
	Art.part(self, Art.box(Vector3(4.5, 0.6, 14)), Art.toon(Color("#9a8e80")), Vector3(-6, 0.3, -8))
	for z in [-14.0, -2.0]:
		for x in [-8.1, -3.9]:
			Art.part(self, Art.cyl(0.25, 0.3, 1.6, 8), Art.toon(Color("#7a6e64")), Vector3(x, 0.8, z))
	# sulco vermelho entre as pedras (a abertura)
	Art.part(self, Art.box(Vector3(0.25, 0.05, 6)), Art.toon(Color("#ff4a2a"), false, Color(1.0, 0.25, 0.1)), Vector3(-6, 0.62, -9))
	# carroça e caixas
	Art.part(self, Art.box(Vector3(1.8, 0.8, 2.6)), Art.toon(Color("#8a5a32")), Vector3(-6, 1.1, -3.5))
	for i in 3:
		Art.part(self, Art.box(Vector3(0.6, 0.6, 0.6)), Art.toon(Color("#b58a52")), Vector3(-4.2 + i * 0.3, 0.3 + (0.6 if i == 2 else 0.0), -1.5 - i * 0.4))
	var lan := Art.lantern()
	lan.position = Vector3(-3, 0, 1)
	add_child(lan)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in 40:
		var p := Vector3(rng.randf_range(-30, 30), 0, rng.randf_range(-30, 25))
		if absf(p.z + 8) < 7 or (absf(p.x) < 5 and absf(p.z) < 5):
			continue
		var prop: Node3D = Art.tree(rng, [Color("#6f8c3a"), Color("#a8743a"), Color("#8a9a3e")]) if rng.randf() < 0.55 else Art.rock(rng)
		prop.position = p
		add_child(prop)
	_build_stage()
	camera = Camera3D.new()
	camera.fov = 40
	add_child(camera)
	camera.current = true
	set_view("title")

## Pedestal de pedra com anel de brasa, luz de frente quente, luz de contorno fria e brasas subindo: a prévia do
## personagem fica destacada do fundo, como num salão de escolha de herói.
func _build_stage() -> void:
	stage = Node3D.new()
	add_child(stage)
	Art.part(stage, Art.cyl(0.78, 0.86, 0.16, 32), Art.toon(Color("#3b332d")), Vector3(0, 0.08, 0))
	Art.part(stage, Art.cyl(0.68, 0.68, 0.02, 32), Art.toon(Color("#5a4c3e")), Vector3(0, 0.17, 0))
	var ring := TorusMesh.new()
	ring.inner_radius = 0.74
	ring.outer_radius = 0.79
	ring.rings = 48
	Art.part(stage, ring, Art.toon(Color("#ffb24a"), false, Color(1.0, 0.55, 0.15)), Vector3(0, 0.16, 0))
	var key := SpotLight3D.new()
	key.position = Vector3(1.6, 3.2, 3.0)
	key.light_color = Color("#ffe2b8")
	key.light_energy = 2.2
	key.spot_range = 9.0
	key.spot_angle = 28.0
	stage.add_child(key)
	key.look_at_from_position(key.position, Vector3(0, 0.9, 0), Vector3.UP)
	var rim := OmniLight3D.new()
	rim.position = Vector3(-1.2, 2.0, -1.4)
	rim.light_color = Color("#8fd0ff")
	rim.light_energy = 2.5
	rim.omni_range = 4.0
	stage.add_child(rim)
	var glow := OmniLight3D.new()
	glow.position = Vector3(0, 0.45, 0.6)
	glow.light_color = Color("#ff8a3a")
	glow.light_energy = 0.8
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
	m.albedo_color = Color(1.0, 0.65, 0.25)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.vertex_color_use_as_albedo = true
	q.material = m
	embers.mesh = q
	var ramp := Gradient.new()
	ramp.set_color(0, Color(1, 0.8, 0.4, 1))
	ramp.set_color(1, Color(1, 0.3, 0.1, 0))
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
		pos = Vector3(cos(_t * 0.05) * 14.0, 4.5, sin(_t * 0.05) * 14.0 + 2.0)
	camera.position = camera.position.lerp(pos, 1.0 - exp(-5.0 * delta))  # igual em qualquer FPS (D189)
	camera.look_at(target[1], Vector3.UP)
	if preview:
		# giro lento e contínuo (vitrine), guardado para o próximo personagem continuar do mesmo ângulo
		_spin = wrapf(_spin + delta * 0.35, -PI, PI)
		preview.rotation.y = _spin
