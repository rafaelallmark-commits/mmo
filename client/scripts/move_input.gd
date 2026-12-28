extends RefCounted
## Andar pelo teclado (D201): WASD e setas relativos à câmera (W = para onde a câmera olha). O servidor continua
## autoritativo: o cliente manda só a direção ("move_dir"), o servidor escolhe um destino curto à frente (até 4 m,
## deslizando ao longo de paredes; server/src/movedir.js) e devolve o caminho, que a previsão local (motion.gd
## Predictor) segue na hora, com a mesma aceleração e frenagem do servidor. Soltar as teclas manda o destino para
## onde o personagem já está (previsto) e ele para em poucos centímetros, sem voltar atrás.
## Com W segurado, a câmera vai para trás do personagem devagar (opção "Câmera segue o personagem", ligada por padrão).
## O clique no chão continua igual; segurar uma tecla de andar cancela o clique-e-segure.

const ACTIONS := {
	&"andar_frente": [KEY_W, KEY_UP],
	&"andar_tras": [KEY_S, KEY_DOWN],
	&"andar_esq": [KEY_A, KEY_LEFT],
	&"andar_dir": [KEY_D, KEY_RIGHT],
}
const LOOK := 3.5           # m à frente pedidos ao servidor
const RESEND := 0.25        # s: renova o destino à frente mesmo sem mudar a direção (a 5 m/s, 1,25 m)
const MIN_GAP := 0.07       # s: intervalo mínimo entre pedidos (o limite do servidor é 20/s)
const TURN_RESEND := 0.2    # rad: mudou de direção mais que isso, pede já
const FOLLOW_RATE := 1.6    # 1/s: quão depressa a câmera vai para trás de quem anda com W

var world # world.gd
var active := false         # andando pelo teclado agora
var _sent_dir := Vector2.ZERO
var _last_send := -1000.0
var sends := 0              # pedidos enviados (autoteste)

func _init(w) -> void:
	world = w
	ensure_actions()

## As ações nascem aqui, pela posição física da tecla (a mesma em qualquer leiaute), se o project.godot não as tiver.
static func ensure_actions() -> void:
	for an in ACTIONS.keys():
		if InputMap.has_action(an):
			continue
		InputMap.add_action(an, 0.2)
		for k in ACTIONS[an]:
			var ev := InputEventKey.new()
			ev.physical_keycode = k
			InputMap.action_add_event(an, ev)

## Direção pedida pelas teclas, já no plano do mundo (x, z), ou zero. Nada anda enquanto se digita ou com menu aberto.
func wish_dir() -> Vector2:
	var main = world.main
	if not main.in_world or main.menu_open() or main.typing() or main.ch.get("dead", false):
		return Vector2.ZERO
	var v := Input.get_vector(&"andar_esq", &"andar_dir", &"andar_frente", &"andar_tras")
	if v.length() < 0.2:
		return Vector2.ZERO
	return camera_relative(v, float(world.cam_yaw))

## v: x = direita, y = trás (como Input.get_vector); a câmera fica em (sin yaw, cos yaw) atrás do personagem.
static func camera_relative(v: Vector2, yaw: float) -> Vector2:
	var fwd := Vector2(-sin(yaw), -cos(yaw))
	var right := Vector2(-fwd.y, fwd.x)
	return (right * v.x - fwd * v.y).normalized()

func tick(delta: float) -> void:
	var wish := wish_dir()
	var now := Time.get_ticks_msec() / 1000.0
	if wish == Vector2.ZERO:
		if active:
			active = false
			_stop_here()
		return
	if not active:
		active = true
		world._hold_move = false
		world.pending_cast = {}
		world.pending_pickup = ""
		world.pending_action = {}
		world.dest_marker.visible = false
		_sent_dir = Vector2.ZERO
	var turned := _sent_dir == Vector2.ZERO or absf(_sent_dir.angle_to(wish)) > TURN_RESEND
	if now - _last_send >= MIN_GAP and (turned or now - _last_send >= RESEND):
		_send(wish)
	_follow_camera(delta)

func _send(d: Vector2) -> void:
	_sent_dir = d
	_last_send = Time.get_ticks_msec() / 1000.0
	sends += 1
	_sync_speed()
	Net.request("move_dir", {"dx": snappedf(d.x, 0.001), "dz": snappedf(d.y, 0.001), "len": LOOK}, func(r):
		if active and r.get("ok", false) and is_instance_valid(world):   # a resposta pode chegar depois da troca de mapa (D230)
			_predict(r))

## Soltou as teclas: o destino é onde o personagem já está na tela, um pouco à frente (a frenagem curta do
## servidor); o servidor, alguns centímetros atrás por causa da latência, alcança o mesmo ponto sem tranco.
func _stop_here() -> void:
	var e: Dictionary = world.me()
	if e.is_empty() or world.main.ch.get("dead", false):
		return
	var p: Vector2 = world._lp_render
	var v: Vector2 = e["vel"]
	var ahead: Vector2 = p + v.limit_length(6.0) * 0.06
	_sync_speed()
	Net.request("move", {"x": ahead.x, "z": ahead.y}, func(r):
		if not active and r.get("ok", false) and is_instance_valid(world):
			_predict(r))

func _sync_speed() -> void:
	var ms: Dictionary = world.main.ch.get("stats", {})
	world.pred.max_speed = float(ms.get("moveSpeed", world.pred.max_speed))
	world.pred.accel = float(ms.get("accel", world.pred.accel))
	world.pred.decel = float(ms.get("decel", world.pred.decel))

func _predict(r: Dictionary) -> void:
	if not r.has("path") or world.me().is_empty() or world.main.ch.get("dead", false):
		return
	if not world.pred.active:
		world._lp_offset = Vector2.ZERO
	world.pred.start(world._lp_render, world.me()["vel"], r["path"])

## Com W (andando para a frente) e a opção ligada, a câmera gira devagar para trás do personagem; A/D sozinhos não
## giram (senão andar de lado viraria um círculo), nem enquanto se gira a câmera com o botão direito.
func _follow_camera(delta: float) -> void:
	if not bool(world.main.settings.get("camera_follow", true)) or world._rotating:
		return
	var fwd := -Input.get_axis(&"andar_frente", &"andar_tras")
	fwd *= 1.0 - absf(Input.get_axis(&"andar_esq", &"andar_dir"))  # W+A: curva suave, sem rodar sem fim
	if fwd <= 0.1:
		return
	var e: Dictionary = world.me()
	if e.is_empty():
		return
	var v: Vector2 = e["vel"]
	if v.length() < 1.0:
		return
	var behind := atan2(-v.x, -v.y)
	var diff := wrapf(behind - float(world.cam_yaw), -PI, PI)
	world.cam_yaw = float(world.cam_yaw) + diff * (1.0 - exp(-FOLLOW_RATE * fwd * delta))
