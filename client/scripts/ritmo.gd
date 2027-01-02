extends Node
## Ritmo do jogo (D227): na qualidade normal, se a placa não alcança 60 quadros por segundo, a cena 3D passa a ser
## desenhada um pouco menor e ampliada pelo filtro da placa (MetalFX no Mac, FSR nos outros), em degraus e sem mexer na
## interface, nas sombras ou nos efeitos. Se nem no último degrau o ritmo melhora, o peso não é da imagem: volta tudo.

const DEGRAUS := [1.0, 0.86, 0.73, 0.62]
const JANELA := 2.0      # segundos de medição por decisão
const CARENCIA := 5.0    # depois de entrar num mapa (ou de mudar de degrau: 0,6 s) nada é medido

var main
var degrau := 0
var _mundo: Object = null
var _parado := false
var _espera := CARENCIA
var _soma := 0.0
var _n := 0
var _antes := 0.0        # ms por quadro no primeiro degrau, para saber se adiantou

static func alvo_ms() -> float:
	var hz := DisplayServer.screen_get_refresh_rate()
	hz = 60.0 if hz <= 0.0 else minf(hz, 60.0)
	if Engine.max_fps > 0:
		hz = minf(hz, float(Engine.max_fps))
	return 1000.0 / hz

func fator() -> float:
	return DEGRAUS[degrau]

func _process(delta: float) -> void:
	if main == null or not main.in_world or main.world == null or not main.ritmo_vale() or not get_window().has_focus():
		_soma = 0.0
		_n = 0
		return
	if main.world != _mundo:
		_mundo = main.world
		_parado = false
		_espera = CARENCIA
	if _parado:
		return
	if _espera > 0.0:
		_espera -= delta
		_soma = 0.0
		_n = 0
		return
	_soma += delta
	_n += 1
	if _soma < JANELA:
		return
	var novo := decide(_soma * 1000.0 / _n, alvo_ms())
	_soma = 0.0
	_n = 0
	if novo != degrau:
		degrau = novo
		_espera = 0.6
		main.aplica_escala_3d()

## O degrau que vale depois de uma janela com esta média de ms por quadro.
func decide(ms: float, alvo: float) -> int:
	if ms <= alvo * 1.15:
		return degrau
	if degrau == 0:
		_antes = ms
	if degrau < DEGRAUS.size() - 1:
		return degrau + 1
	_parado = true
	return 0 if _antes > 0.0 and ms > _antes * 0.92 else degrau
