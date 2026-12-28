extends Node3D
## Cena 3D atrás das telas de menu: uma vila à beira do rio numa manhã clara, com um personagem
## em destaque (prévia da seleção e da criação). A câmera muda conforme a tela.

const Art = preload("res://scripts/art.gd")
const Scenery := preload("res://scripts/scenery.gd")
const Kit := preload("res://scripts/scenery_kit.gd")

var camera: Camera3D
var preview: Node3D
var view := "title"
var stage: Node3D  # pedestal e luzes da prévia (só nas telas de personagem)
var _spin := 0.5
var _t := 0.0
const VIEWS := {
	"title": [Vector3(-4, 3.2, 13), Vector3(-2, 2.6, -8)],
	"login": [Vector3(6, 3.0, 11), Vector3(1, 2.4, -8)],
	# da coxa para cima no vão entre os painéis, com a câmera na altura do rosto; na criação o painel do nome é mais
	# alto, então o personagem sobe na tela
	"chars": [Vector3(0, 1.62, 2.25), Vector3(0, 1.33, 0)],
	"create": [Vector3(0, 1.58, 2.6), Vector3(0, 1.14, 0)],
}

func _ready() -> void:
	var env := WorldEnvironment.new()
	env.environment = Scenery.environment("estrada_velha")
	env.environment.fog_depth_end = 150.0
	add_child(env)
	var sun := DirectionalLight3D.new()
	Scenery.setup_sun(sun, "estrada_velha")
	sun.rotation_degrees = Vector3(-38, -60, 0)
	add_child(sun)
	Art.publish_sun(sun, Scenery.char_ambient("estrada_velha"))
	montar_lugar(self)
	_build_stage()
	camera = Camera3D.new()
	camera.fov = 40
	add_child(camera)
	camera.current = true
	set_view("title")

## O lugar é um mapa pequeno só do menu, montado pelo mesmo cenário do jogo (D214): estrada, riacho com ponte de
## pedra, a carroça parada e o bosque em volta. O centro do mapa fica na origem, embaixo do pedestal.
## A abertura (intro.gd) usa o mesmo lugar, sem a carga nem o lampião da cabeceira (carga = false).
static func montar_lugar(pai: Node3D, carga := true) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var c := Vector2(40, 40)
	var m := {"id": "estrada_velha", "size": [80, 80], "serra": 0.0, "npcs": [{"id": "menu", "x": c.x, "z": c.y}], "props": [],
		"roads": [{"w": 4.5, "pts": [[34, -20], [34, 26], [36, 38], [44, 52], [62, 60], [100, 62]]}],
		"blocked": [{"name": "Lagoa do menu", "x0": 0, "z0": 27, "x1": 80, "z1": 35}],
		"structures": [{"type": "house", "x": 20, "z": 14, "w": 7, "d": 6, "rot": 0, "style": 0}, {"type": "house", "x": 47, "z": 13, "w": 6, "d": 5, "rot": 0, "style": 1}]}
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var tent := 0
	while m["props"].size() < 90 and tent < 900:
		tent += 1
		var p := Vector2(rng.randf_range(2, 78), rng.randf_range(2, 78))
		# clareira em volta do personagem e do giro da câmera do título
		if p.distance_to(c) < 18.0 and rng.randf() < 0.97:
			continue
		if (p.y > 25 and p.y < 37) or absf(p.x - 34) < 4.0 or (p.x > 13 and p.x < 53 and p.y < 21) or (p.y > 48 and p.y < 66 and p.x > 36):
			continue
		var t: String = ["tree_round", "tree_round", "tree_pine", "tree_birch", "bush", "rock_m", "bush", "rock_s", "log"][rng.randi() % 9]
		m["props"].append({"t": t, "x": p.x, "z": p.y, "r": 0.5, "s": rng.randf_range(0.85, 1.2), "rot": rng.randf() * 360.0})
	var sc := Scenery.new()
	sc.vazavel = false
	pai.add_child(sc)
	sc.build(m)
	var y: float = sc.height(c.x, c.y)
	sc.position = Vector3(-c.x, -y, -c.y)
	# ponte de pedra: lajes do kit de vila, guarda-corpo baixo e lampiões; a carroça parada na cabeceira
	var pedra := {"pedra": Color(1.3, 1.15, 0.92), "musgo": 0.4}
	for k in 6:
		for l in [-1.0, 1.0]:
			sc.put("vila/Floor_UnevenBrick", Scenery.em(Vector3(34 + l, y + 0.16, 26 + k * 2.0)), {})
			sc.put("masmorra/wall", Scenery.em(Vector3(34 + l * 2.15, y - 1.3, 26 + k * 2.0), 90.0, Vector3(2.02 / 4.6, 2.2 / 4.6, 0.5)), pedra)
	for q in ([Vector3(31.4, y, 24.4), Vector3(36.8, y, 37.2)] if carga else [Vector3(31.4, y, 24.4)]):
		Kit.poste(sc, q, 90.0 if q.x < 34.0 else -90.0, true)
	if carga:
		sc.put("vila/Prop_Wagon", Scenery.em(Vector3(35.0, y + 0.02, 39.6), 24.0, 1.1), {})
		sc.put("aderecos/Crate_Wooden", Scenery.em(Vector3(33.0, y, 39.4), 12.0, 0.9), {})
		sc.put("aderecos/Barrel", Scenery.em(Vector3(32.2, y, 40.2), 0.0, 1.2), {})
		sc.put("aderecos/FarmCrate_Apple", Scenery.em(Vector3(33.0, y + 0.92, 39.4), 40.0, 1.0), {}, false)
	sc.descarrega()
	RenderingServer.global_shader_parameter_set("focus_pos", Vector3(0, 0, 0))

## Pedestal de pedra com anel de brasa, luz de frente quente, luz de contorno fria e brasas subindo: a prévia do
## personagem fica destacada do fundo, como num salão de escolha de herói.
func _build_stage() -> void:
	stage = Node3D.new()
	add_child(stage)
	# pedestal: a laje redonda de pedra do kit de natureza, na medida do anel
	var laje := MeshInstance3D.new()
	laje.mesh = Kit.MM.mesh("natureza/RockPath_Round_Wide", {"tinta": Color(0.8, 0.74, 0.74)})
	var lc := laje.mesh.get_aabb()
	laje.scale = Vector3(1.75 / lc.size.x, 0.18 / lc.end.y, 1.75 / lc.size.z)
	stage.add_child(laje)
	# círculo dourado pintado (pacote de efeitos), somado à pedra
	var ring := MeshInstance3D.new()
	var rq := QuadMesh.new()
	rq.size = Vector2(2.15, 2.15)
	ring.mesh = rq
	var rm := StandardMaterial3D.new()
	rm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	rm.albedo_texture = load("res://assets/fx/circle_03.png")
	rm.albedo_color = Color(0.8, 0.52, 0.16)
	ring.material_override = rm
	ring.rotation_degrees.x = -90.0
	ring.position.y = 0.2
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	stage.add_child(ring)
	var key := SpotLight3D.new()
	# três quartos: a luz quente vem do alto, de um lado do rosto
	key.position = Vector3(-1.5, 2.7, 2.3)
	key.light_color = Color("#ffe2b8")
	key.light_energy = 0.58
	key.spot_range = 9.0
	key.spot_angle = 28.0
	stage.add_child(key)
	key.look_at_from_position(key.position, Vector3(0, 1.35, 0), Vector3.UP)
	var rim := OmniLight3D.new()
	rim.position = Vector3(1.2, 2.1, -1.4)
	rim.light_color = Color("#8fd0ff")
	rim.light_energy = 1.4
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
	# brasa redonda de borda macia (sem textura, cada uma era um quadradinho)
	var disco := GradientTexture2D.new()
	disco.fill = GradientTexture2D.FILL_RADIAL
	disco.fill_from = Vector2(0.5, 0.5)
	disco.fill_to = Vector2(1.0, 0.5)
	disco.gradient = Gradient.new()
	disco.gradient.set_color(0, Color(1, 1, 1, 1))
	disco.gradient.set_color(1, Color(1, 1, 1, 0))
	m.albedo_texture = disco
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
	if "olhar_camera" in preview:
		preview.olhar_camera = camera
	if preview.has_method("express"):
		preview.express("feliz", 0.6, 2.5)

func _process(delta: float) -> void:
	_t += delta
	var target: Array = VIEWS.get(view, VIEWS["title"])
	var pos: Vector3 = target[0]
	if view == "title":
		pos.x += sin(_t * 0.08) * 5.0  # passeio lento de um lado a outro, sempre com a vila ao fundo
	camera.position = camera.position.lerp(pos, 1.0 - exp(-5.0 * delta))  # igual em qualquer FPS (D189)
	camera.look_at(target[1], Vector3.UP)
	if preview:
		# balanço lento de um lado a outro, sempre com o rosto à vista
		_spin = 0.22 + 0.34 * sin(_t * 0.4)
		preview.rotation.y = _spin
