extends Node
## Som e música de CINZAS DO MERIDIANO (autoload "Sfx", carregado depois de Net).
## Gravações e músicas de autor em client/assets/audio (fontes e licenças em LICENCA.txt dessa pasta), igualadas em
## volume por tools/audio/montar_sons.py. Aqui só se escolhe, mistura e cruza: nada é sintetizado.
##
## Efeitos (pools de AudioStreamPlayer e AudioStreamPlayer3D: vários sons se sobrepõem; a tomada, o tom e o volume
## variam um pouco a cada vez; volume, variação e limite de repetição por som na tabela SOUNDS):
##   Sfx.play("hit_blade", posicao)       # no mundo 3D: atenua com a distância do ouvinte
##   Sfx.play("loot_coins")               # sem posição: toca direto (interface, o próprio jogador)
##   Sfx.ui("ui_click")                   # atalho para sons de interface
##   Sfx.cast(elemento, posicao), Sfx.burst(elemento, posicao)   # magia por elemento (ver element_of)
##   Sfx.voice(monstro, familia, "hurt" | "die", posicao, dB, tom)
##   Sfx.warn("valve")                    # avisos do chefe: "valve" (primeiro toque), "line" (segundo
##                                        # toque), "gate" (comporta descendo), "alarm" (apito)
## Música (faixas gravadas; cada clima tem uma lista, e a troca de clima ou de faixa é um crossfade):
##   Sfx.set_zone("estrada_velha")        # clima base do mapa: cidade "town", caça "explore", calabouço "dungeon"
##   Sfx.set_mood("title")                # força o clima base: explore, combat, boss, town, dungeon, title
##   Sfx.combat_ping()                    # o jogador local lutou agora: "combat" até ~6 s sem luta
##   Sfx.set_boss(true, fase)             # luta contra o Custódio: "boss" (na fase 3 entra o apito)
## Volume (0..1, salvo em user://settings.cfg, seção "som"):
##   Sfx.set_volume("master" | "music" | "sfx", v), Sfx.get_volume(tipo), Sfx.save_settings()
## Barramentos (D190): Master ← MusicDuck ← Music (o MusicDuck abaixa a música sob os avisos sem mexer no controle do
## jogador), SFX (compressor e eco da zona: sons do jogo), UI (sem efeitos: Sfx.ui). O controle "Efeitos" vale para
## SFX, UI e o ambiente (Ambient ← SFX).
## Em modo headless (driver de áudio Dummy) tudo roda igual, só que sem saída de som.

const SFX_DIR := "res://assets/audio/sfx/"
const MUSIC_DIR := "res://assets/audio/musica/"
const AMBIENT_DIR := "res://assets/audio/ambiente/"
const SETTINGS_PATH := "user://settings.cfg"
const COMBAT_HOLD_MS := 6000          # volta ao clima base depois de 6 s sem luta
const HEAR_DISTANCE := 48.0           # além disso, sons do mundo nem tocam
const POOL_UI := 10
const POOL_WORLD := 28
const SILENT_DB := -80.0
const FADE_IN_COMBAT := 1.2           # s: a música de luta entra rápido
const FADE_MOOD := 3.5                # s: as outras trocas de clima
const FADE_TRACK := 4.0               # s: de uma faixa para a próxima (ou de volta ao começo)

## nome: [volume dB, variação de tom (±), intervalo mínimo entre repetições (s), tomadas, vozes ao mesmo tempo]
const SOUNDS := {
	"footstep_dirt": [-15.0, 0.08, 0.0, 6, 6],
	"footstep_grass": [-15.0, 0.08, 0.0, 6, 6],
	"footstep_mud": [-17.0, 0.08, 0.0, 5, 6],
	"footstep_stone": [-15.0, 0.07, 0.0, 5, 6],
	"footstep_metal": [-17.0, 0.07, 0.0, 5, 4],
	"swing_light": [-7.0, 0.10, 0.03, 5, 4],
	"swing_heavy": [-5.0, 0.08, 0.03, 5, 4],
	"hit_blade": [-1.0, 0.08, 0.03, 5, 5],
	"hit_blunt": [-1.5, 0.08, 0.03, 5, 5],
	"hit_flesh": [-2.0, 0.10, 0.03, 3, 5],
	"hit_metal": [-3.5, 0.08, 0.05, 5, 4],
	"bow_release": [-2.0, 0.06, 0.03, 2, 3],
	"arrow_hit": [-2.5, 0.08, 0.03, 4, 4],
	"javelin_throw": [-3.0, 0.06, 0.03, 2, 3],
	"spell_cast": [-4.0, 0.06, 0.05, 3, 3],
	"spell_cast_fire": [-3.5, 0.06, 0.05, 3, 3],
	"spell_cast_holy": [-5.0, 0.03, 0.05, 2, 3],
	"spell_cast_wind": [-4.0, 0.06, 0.05, 2, 3],
	"spell_cast_earth": [-4.0, 0.06, 0.05, 2, 3],
	"spell_fire": [0.0, 0.06, 0.05, 2, 3],
	"spell_burst_holy": [-2.0, 0.03, 0.05, 2, 3],
	"spell_burst_wind": [-1.0, 0.06, 0.05, 2, 3],
	"spell_burst_earth": [0.0, 0.06, 0.05, 2, 3],
	"spell_impact": [-3.0, 0.08, 0.04, 3, 4],
	"spell_impact_glass": [-4.5, 0.08, 0.04, 3, 4],
	"heal_chime": [-5.0, 0.03, 0.08, 1, 3],
	"shield_up": [-4.0, 0.04, 0.08, 1, 2],
	"buff": [-6.0, 0.04, 0.08, 2, 2],
	"debuff": [-6.0, 0.05, 0.08, 1, 2],
	"voice_beast_hurt": [-5.0, 0.10, 0.08, 4, 3],
	"voice_beast_die": [-3.0, 0.08, 0.05, 3, 3],
	"voice_rodent_hurt": [-7.0, 0.10, 0.08, 4, 3],
	"voice_rodent_die": [-5.0, 0.08, 0.05, 2, 3],
	"voice_insect_hurt": [-6.0, 0.10, 0.08, 3, 3],
	"voice_insect_die": [-4.0, 0.08, 0.05, 2, 3],
	"voice_reptile_hurt": [-5.0, 0.10, 0.08, 4, 3],
	"voice_reptile_die": [-3.0, 0.08, 0.05, 2, 3],
	"voice_slime_hurt": [-5.0, 0.10, 0.08, 4, 3],
	"voice_slime_die": [-3.0, 0.08, 0.05, 3, 3],
	"voice_spirit_hurt": [-6.0, 0.08, 0.08, 4, 3],
	"voice_spirit_die": [-4.0, 0.06, 0.05, 3, 3],
	"machine_die": [-2.0, 0.08, 0.05, 2, 3],
	"boss_roar": [0.0, 0.0, 5.0, 1, 1],
	"player_hurt": [-3.0, 0.08, 0.3, 3, 2],
	"player_die": [-3.0, 0.0, 0.5, 1, 1],
	"level_up": [0.0, 0.0, 0.5, 1, 2],
	"quest_done": [-2.5, 0.0, 0.5, 1, 1],
	"loot_coins": [-5.0, 0.06, 0.06, 4, 2],
	"loot_item": [-7.0, 0.06, 0.06, 3, 2],
	"potion": [-5.0, 0.04, 0.2, 1, 1],
	"ui_click": [-13.0, 0.05, 0.03, 1, 2],
	"ui_open": [-10.0, 0.04, 0.05, 3, 2],
	"ui_close": [-10.0, 0.04, 0.05, 1, 2],
	"ui_error": [-9.0, 0.0, 0.25, 1, 1],
	"refine_ok": [-2.0, 0.0, 0.3, 1, 1],
	"refine_fail": [-3.0, 0.0, 0.3, 1, 1],
	"portal": [-4.0, 0.03, 0.4, 1, 2],
	"bell_warn_1": [1.0, 0.0, 0.8, 1, 1],
	"bell_warn_2": [2.0, 0.0, 0.8, 1, 1],
	"gate_rumble": [0.0, 0.03, 1.0, 1, 1],
	"alarm_pulse": [-3.0, 0.0, 0.6, 1, 1],
	"steam_vent": [-3.0, 0.03, 1.0, 2, 2],
}
const DEFAULT_SOUND := [-6.0, 0.05, 0.03, 1, 3]

## Voz de cada monstro; quem não está aqui usa a da família (bicho, espírito, máquina).
const VOICES := {
	"furrow_rat": "rodent", "echo_bat": "rodent", "basalt_mole": "rodent", "gear_rat": "rodent",
	"ember_beetle": "insect", "conduit_spider": "insect", "thermal_larva": "insect",
	"ballast_lizard": "reptile", "cistern_salamander": "reptile", "silt_eel": "reptile", "rust_heron": "rodent",
	"trial_dummy": "none", "trial_target": "none",   # boneco e alvo de palha: só o som do golpe
	"pump_toad": "slime", "boiling_leech": "slime", "pressure_slag": "slime",
}
## Elemento das magias de cada classe (a Faísca de Vidro estala como vidro).
const CLASS_ELEMENT := {"emberweaver": "fire", "veilsinger": "holy", "dawnshield": "holy", "windwalker": "wind",
	"breaker": "earth", "bastion": "earth"}

# ---------------- música ----------------
## Faixas e volume de cada clima; ao entrar, começa por uma sorteada e segue a lista.
const MOODS := {
	"title": {"tracks": ["titulo"], "db": 0.0},
	"town": {"tracks": ["cidade_ambar", "cidade_feira"], "db": -3.0},
	"explore": {"tracks": ["estrada", "alaude"], "db": -3.0},
	"combat": {"tracks": ["combate", "combate_2"], "db": -3.0},
	"dungeon": {"tracks": ["calabouco", "caverna"], "db": -3.0},
	"boss": {"tracks": ["chefe"], "db": -1.5},
}
## Sabor de cada mapa: clima base, faixas próprias enquanto o clima tocando é o base, som ambiente [arquivo, dB]
## e verb: quanto de reverberação o barramento SFX ganha (túneis e câmaras ecoam mais).
const ZONES := {
	"pedrambar": {"base": "town", "amb": ["campo", -9.0], "verb": 0.04},
	"vau_de_nacar": {"base": "town", "tracks": ["cidade_nacar", "alaude"], "amb": ["canal", -8.5], "verb": 0.04},
	"estrada_velha": {"base": "explore", "amb": ["campo", -3.0], "verb": 0.03},
	"brejo_bombas": {"base": "explore", "tracks": ["alaude", "caverna"], "db": -5.0, "amb": ["brejo", -4.0], "verb": 0.05},
	"oficina_soterrada": {"base": "explore", "tracks": ["caverna", "calabouco"], "amb": ["oficina", -4.5], "verb": 0.12},
	"galerias_eco": {"base": "explore", "tracks": ["calabouco", "caverna"], "amb": ["gruta", -4.0], "verb": 0.2},
	"canais_eclusa": {"base": "explore", "tracks": ["caverna", "estrada"], "amb": ["canal", -3.0], "verb": 0.12},
	"cava_primeira": {"base": "explore", "tracks": ["calabouco", "caverna"], "amb": ["vento", -4.0], "verb": 0.18},
	"ultima_eclusa": {"base": "dungeon", "amb": ["oficina", -4.0], "verb": 0.22},
	"arena_prova": {"base": "dungeon", "tracks": ["combate_2"], "db": -6.0, "amb": ["vento", -8.0], "verb": 0.1},
}

var volumes := {"master": 0.9, "music": 0.7, "sfx": 0.9}
const BUSES := {"master": ["Master"], "music": ["Music"], "sfx": ["SFX", "UI", "Ambient"]}
## Barramentos criados em _ensure_buses, na ordem dos índices: um barramento só manda o som para um de índice menor,
## então o MusicDuck vem antes do Music.
const BUS_SENDS := [["MusicDuck", "Master"], ["Music", "MusicDuck"], ["SFX", "Master"], ["UI", "Master"], ["Ambient", "Master"]]
## Abaixar a música sob um aviso (D190): [dB no MusicDuck, segurar (s), voltar (s)]. Desce em 0,05 s.
const DUCK_WARN := [-9.0, 1.2, 0.4]
const DUCK_SOFT := [-8.0, 2.6, 1.0]   # subir de nível e missão concluída: a fanfarra fica na frente

var listener_pos := Vector3.ZERO
var _listener_on := false
var _ui: Array = []             # sons sem posição do jogo (barramento SFX)
var _ui_bus: Array = []         # sons da interface (Sfx.ui, barramento UI, sem eco nem compressor)
var _world: Array = []
var _next := {"ui": 0, "ui_bus": 0, "world": 0}
var _last_var := {}             # som -> última tomada tocada (a seguinte é outra)
var _duck_tw: Tween = null
var _duck_until := 0            # ms: até quando a música está abaixada
var _streams := {}
var _last := {}
var _later: Array = []          # [ms, nome, posição, dB, tom]: efeitos agendados
var _missing_warned := false
var _reverb: AudioEffectReverb

var _zone := ""
var _base := ""
var _mood := ""
var _combat_until := 0
var _boss := false
var _boss_phase := 1
var _alarm_at := 0
var _music := {}                # {pool, now, name, db}: canais das faixas
var _amb := {}                  # o mesmo para o som ambiente
var _list: Array = []           # faixas do clima atual, na ordem
var _list_i := 0
var _resume := {}               # faixa -> segundo em que parou (a volta da luta retoma a música do mapa)
var _dirty := false             # volumes mudaram e ainda não foram salvos

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_ensure_buses()
	for i in POOL_UI:
		_ui.append(_player(false, "SFX"))
		_ui_bus.append(_player(false, "UI"))
	for i in POOL_WORLD:
		_world.append(_player(true, "SFX"))
	_music = _deck("Music")
	_amb = _deck("Ambient")
	load_settings()
	get_tree().node_added.connect(_on_node_added)

## Três canais: o atual, o que está saindo e um livre (trocas rápidas de clima).
func _deck(bus: String) -> Dictionary:
	return {"pool": [_player(false, bus), _player(false, bus), _player(false, bus)], "now": null, "name": "", "db": 0.0}

## Ao fechar o jogo: salva volumes ainda não salvos (ex.: janela fechada com Opções aberta), para tudo e
## dá ao mixer um instante para soltar os sons que estavam tocando (o AudioServer libera as reproduções
## na thread de áudio; sem a espera o Godot acusa vazamento). Os filhos saem da árvore antes do pai e
## já pararam sozinhos, então a espera vale sempre que algum som foi carregado nesta sessão.
func _exit_tree() -> void:
	if _dirty:
		save_settings()
	for pool in [_ui, _ui_bus, _world, _music["pool"], _amb["pool"]]:
		for p in pool:
			p.stop()
	if not _streams.is_empty():
		OS.delay_msec(150)

# ---------------- efeitos ----------------
## Toca um efeito. world_pos (Vector3) = no mundo 3D; null = direto, sem posição. ui_bus: pelo barramento UI.
func play(snd: String, world_pos = null, volume_db := 0.0, pitch := 1.0, ui_bus := false) -> void:
	var d: Array = SOUNDS.get(snd, DEFAULT_SOUND)
	var now := Time.get_ticks_msec()
	if now - int(_last.get(snd, -1000000)) < int(float(d[2]) * 1000.0):
		return
	var at_world := world_pos is Vector3
	var wp := Vector3.ZERO
	if at_world:
		wp = world_pos
		if _listener_on and wp.distance_to(listener_pos) > HEAR_DISTANCE:
			return
	var key := "world" if at_world else ("ui_bus" if ui_bus else "ui")
	var pool: Array = _world if at_world else (_ui_bus if ui_bus else _ui)
	if _busy(pool, snd) >= int(d[4]):
		return
	var s := _sfx_stream(snd, int(d[3]))
	if s == null:
		return
	_last[snd] = now
	var p = _pick(pool, key)
	p.stop()
	p.stream = s
	# sons repetidos do jogo variam ±1 dB (centrado: o volume médio não muda), além do tom (D190)
	p.volume_db = float(d[0]) + volume_db + (0.0 if ui_bus else randf_range(-1.0, 1.0))
	p.pitch_scale = maxf(0.05, pitch * (1.0 + randf_range(-float(d[1]), float(d[1]))))
	p.set_meta("snd", snd)
	if at_world:
		(p as AudioStreamPlayer3D).global_position = wp
	p.play()

## Como play(), mas daqui a `delay` segundos (ex.: o impacto logo depois do golpe cortar o ar).
func play_later(delay: float, snd: String, world_pos = null, volume_db := 0.0, pitch := 1.0) -> void:
	_later.append([Time.get_ticks_msec() + int(delay * 1000.0), snd, world_pos, volume_db, pitch])

## Som de interface (sem posição), pelo barramento UI: sem o eco da caverna nem o compressor do combate.
func ui(snd: String, volume_db := 0.0) -> void:
	play(snd, null, volume_db, 1.0, true)
	if snd == "level_up" or snd == "quest_done":
		duck_music(DUCK_SOFT)

## Abaixa a música (barramento MusicDuck) e a devolve depois de segurar: [dB, segurar s, voltar s]. O controle
## "Música" do jogador fica no barramento Music e não é tocado.
func duck_music(spec: Array) -> void:
	var i := AudioServer.get_bus_index("MusicDuck")
	if i < 0:
		return
	var from := AudioServer.get_bus_volume_db(i)
	var to := minf(float(spec[0]), from) if Time.get_ticks_msec() < _duck_until else float(spec[0])
	_duck_until = maxi(_duck_until, Time.get_ticks_msec() + int((0.05 + float(spec[1])) * 1000.0))
	if _duck_tw and _duck_tw.is_valid():
		_duck_tw.kill()
	var set_db := func(db: float) -> void: AudioServer.set_bus_volume_db(i, db)
	_duck_tw = create_tween()
	_duck_tw.tween_method(set_db, from, to, 0.05)
	_duck_tw.tween_interval(maxf(0.0, (_duck_until - Time.get_ticks_msec()) / 1000.0 - 0.05))
	_duck_tw.tween_method(set_db, to, 0.0, float(spec[2])).set_trans(Tween.TRANS_SINE)

## Elemento de uma habilidade (data/skills.json): fogo, sagrado, vento, terra, vidro ou "" (arcano).
func element_of(id: String, skill: Dictionary) -> String:
	if id == "glass_spark":
		return "glass"
	return str(CLASS_ELEMENT.get(str(skill.get("classId", "")), ""))

## Conjurar e estourar uma magia, com o som do elemento.
func cast(element: String, at = null, volume_db := 0.0, pitch := 1.0) -> void:
	var el := "fire" if element == "glass" else element
	play("spell_cast_" + el if SOUNDS.has("spell_cast_" + el) else "spell_cast", at, volume_db, pitch)

func burst(element: String, at = null, volume_db := 0.0, pitch := 1.0) -> void:
	if element == "glass":
		play("spell_impact_glass", at, volume_db + 2.0, pitch)
	else:
		play("spell_burst_" + element if SOUNDS.has("spell_burst_" + element) else "spell_fire", at, volume_db, pitch)

## Voz de um monstro ao apanhar ("hurt") ou cair ("die"). Máquinas não gritam: soam metal.
func voice(def_id: String, fam: String, what: String, at = null, volume_db := 0.0, pitch := 1.0) -> void:
	var v := str(VOICES.get(def_id, "" if fam == "machine" else ("spirit" if fam == "spirit" else "beast")))
	if v != "" and v != "none":
		play("voice_%s_%s" % [v, what], at, volume_db, pitch)
	if fam == "machine":
		play("machine_die" if what == "die" else "hit_metal", at, volume_db, pitch)

## Avisos de perigo do chefe (ouvidos por todos na câmara, sem posição). A música abaixa enquanto o aviso soa
## (D190): o aviso tem de vencer.
func warn(kind: String) -> void:
	duck_music(DUCK_WARN)
	match kind:
		"line", "bell2":
			play("bell_warn_2")
		"gate", "gates":
			play("gate_rumble")
		"alarm":
			play("alarm_pulse")
		_:
			play("bell_warn_1")

## Ouvinte dos sons 3D (world.gd atualiza a cada quadro; além de HEAR_DISTANCE nada toca).
func set_listener(pos: Vector3) -> void:
	listener_pos = pos
	_listener_on = true

func clear_listener() -> void:
	_listener_on = false

# ---------------- música ----------------
## Zona atual: escolhe o clima base (cidade, caça, calabouço) e o eco do barramento de efeitos.
func set_zone(map_id: String) -> void:
	_zone = map_id
	_base = String(ZONES.get(map_id, {}).get("base", "explore")) if map_id != "" else ""
	_boss = false
	_boss_phase = 1
	_combat_until = 0
	_mood = "-"   # reaplica o clima: o sabor da zona pode ter mudado
	_resume.clear()
	var amb: Array = ZONES.get(map_id, {}).get("amb", [])
	_swap(_amb, AMBIENT_DIR, str(amb[0]) if not amb.is_empty() else "", float(amb[1]) if not amb.is_empty() else 0.0, FADE_MOOD)
	if _reverb:
		_reverb.wet = float(ZONES.get(map_id, {}).get("verb", 0.04))

## Força o clima base ("explore", "combat", "boss", "town", "dungeon" ou "title").
func set_mood(mood: String) -> void:
	if MOODS.has(mood):
		_base = mood

## O jogador local está lutando: clima de combate até COMBAT_HOLD_MS depois da última luta.
func combat_ping() -> void:
	_combat_until = Time.get_ticks_msec() + COMBAT_HOLD_MS

## Luta contra o Custódio em andamento (fase 1–3).
func set_boss(active: bool, phase := 1) -> void:
	if active and not _boss:
		play("boss_roar")
	_boss = active
	_boss_phase = phase

func stop_music() -> void:
	_base = ""
	_swap(_amb, AMBIENT_DIR, "", 0.0, 1.5)

func current_mood() -> String:
	return _mood

func _wanted_mood() -> String:
	if _base == "":
		return ""
	if _boss:
		return "boss"
	if Time.get_ticks_msec() < _combat_until and not (_base in ["town", "title"]):
		return "boss" if _zone == "ultima_eclusa" else "combat"
	return _base

func _process(delta: float) -> void:
	if not _later.is_empty():
		var now := Time.get_ticks_msec()
		var i := 0
		while i < _later.size():
			var e: Array = _later[i]
			if now >= int(e[0]):
				_later.remove_at(i)
				play(String(e[1]), e[2], float(e[3]), float(e[4]))
			else:
				i += 1
	var want := _wanted_mood()
	if want != _mood:
		_apply_mood(want)
	_keep_going(_music, true)
	_keep_going(_amb, false)
	if _mood == "boss" and _boss_phase >= 3 and Time.get_ticks_msec() >= _alarm_at:
		_alarm_at = Time.get_ticks_msec() + 9600
		play("alarm_pulse", null, -6.0)

func _apply_mood(m: String) -> void:
	var from := _mood
	_mood = m
	if m == "":
		_list = []
		_swap(_music, MUSIC_DIR, "", 0.0, 2.0)
		return
	var cfg: Dictionary = MOODS[m]
	var z: Dictionary = ZONES.get(_zone, {})
	var own: bool = str(z.get("base", "")) == m
	_list = z.get("tracks", cfg["tracks"]) if own else cfg["tracks"]
	var db := float(z.get("db", cfg["db"])) if own else float(cfg["db"])
	# de volta da luta: retoma a faixa do mapa de onde ela parou
	_list_i = randi() % _list.size()
	for i in _list.size():
		if _resume.has(_list[i]):
			_list_i = i
	_swap(_music, MUSIC_DIR, _list[_list_i], db, FADE_IN_COMBAT if m in ["combat", "boss"] and from != "" else FADE_MOOD)

## Perto do fim da faixa entra a próxima da lista (ou a mesma, do começo), cruzando as duas.
func _keep_going(deck: Dictionary, music: bool) -> void:
	var p: AudioStreamPlayer = deck["now"]
	if p == null or p.stream == null:
		return
	if p.playing and p.get_playback_position() < p.stream.get_length() - FADE_TRACK - 0.1:
		return
	var next: String = deck["name"]
	if music and not _list.is_empty():
		_list_i = (_list_i + 1) % _list.size()
		next = _list[_list_i]
	_swap(deck, MUSIC_DIR if music else AMBIENT_DIR, next, float(deck["db"]), FADE_TRACK, true)

## Troca o que toca num grupo de canais com crossfade de potência constante: o atual desce enquanto o novo sobe e a
## soma fica no mesmo volume. Mesmo arquivo: só o volume se ajusta, a não ser com `restart` (volta ao começo).
func _swap(deck: Dictionary, dir: String, file: String, db: float, time: float, restart := false) -> void:
	var old: AudioStreamPlayer = deck["now"]
	deck["db"] = db
	if file == deck["name"] and file != "" and old != null and not restart:
		_fade(old, db, time)
		return
	if old != null:
		if old.playing and not restart:
			_resume[deck["name"]] = old.get_playback_position()
		_fade(old, SILENT_DB, time, true)
	deck["now"] = null
	deck["name"] = file
	if file == "":
		return
	var s := _load(dir + file + ".ogg")
	if s == null:
		return
	var p := _quietest(deck["pool"], old)
	_kill_tween(p)
	p.stop()
	p.stream = s
	p.volume_db = SILENT_DB
	var at := float(_resume.get(file, 0.0))
	_resume.erase(file)
	p.play(at if not restart and at < s.get_length() - 2.0 * FADE_TRACK else 0.0)
	deck["now"] = p
	_fade(p, db, time)

## Canal livre do grupo ou, se todos estiverem tocando, o mais baixo (nunca o que acabou de começar a sair).
func _quietest(pool: Array, avoid: AudioStreamPlayer) -> AudioStreamPlayer:
	var best: AudioStreamPlayer = null
	for p in pool:
		if p == avoid:
			continue
		if not p.playing:
			return p
		if best == null or p.volume_db < best.volume_db:
			best = p
	return best

## Leva o volume do canal até `db` em `time` s interpolando a potência (curva seno²), não os dB: dois
## canais que se cruzam com o mesmo tempo somam sempre a mesma potência (crossfade sem buraco).
## db <= -60 é silêncio; stop_after para o canal no fim.
func _fade(p: AudioStreamPlayer, db: float, time: float, stop_after := false) -> void:
	_kill_tween(p)
	var a := db_to_linear(p.volume_db)
	var b := 0.0 if db <= -60.0 else db_to_linear(db)
	var tw := create_tween()
	tw.tween_method(_set_power.bind(p, a * a, b * b), 0.0, 1.0, time)
	if stop_after:
		tw.tween_callback(p.stop)
	p.set_meta("tw", tw)

func _set_power(u: float, p: AudioStreamPlayer, p0: float, p1: float) -> void:
	var w := sin(u * PI * 0.5)
	p.volume_db = linear_to_db(sqrt(maxf(1e-8, lerpf(p0, p1, w * w))))

func _kill_tween(p: Node) -> void:
	if not p.has_meta("tw"):
		return
	var tw = p.get_meta("tw")
	if tw is Tween and (tw as Tween).is_valid():
		(tw as Tween).kill()
	p.remove_meta("tw")

# ---------------- volume ----------------
func set_volume(kind: String, v: float) -> void:
	if volumes.has(kind):
		volumes[kind] = clampf(v, 0.0, 1.0)
		_dirty = true
		_apply_volumes()

func get_volume(kind: String) -> float:
	return float(volumes.get(kind, 1.0))

func load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS_PATH) == OK:
		for k in volumes.keys():
			volumes[k] = clampf(float(cfg.get_value("som", k, volumes[k])), 0.0, 1.0)
	_apply_volumes()

func save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.load(SETTINGS_PATH)   # preserva outras seções, se houver
	for k in volumes.keys():
		cfg.set_value("som", k, volumes[k])
	if cfg.save(SETTINGS_PATH) == OK:
		_dirty = false

## Curva quadrática: o meio do controle soa como "metade do volume".
func _apply_volumes() -> void:
	for k in volumes.keys():
		for bus_name in BUSES[k]:
			var i := AudioServer.get_bus_index(bus_name)
			if i < 0:
				continue
			var v := float(volumes[k])
			AudioServer.set_bus_mute(i, v <= 0.001)
			AudioServer.set_bus_volume_db(i, linear_to_db(maxf(v * v, 0.0001)))

# ---------------- infraestrutura ----------------
## Cria os barramentos de BUS_SENDS (se o projeto não tiver), com compressor e eco no SFX e um limitador no
## Master para muitos sons juntos não estourarem.
func _ensure_buses() -> void:
	for e in BUS_SENDS:
		if AudioServer.get_bus_index(e[0]) < 0:
			AudioServer.add_bus()
			AudioServer.set_bus_name(AudioServer.bus_count - 1, e[0])
		AudioServer.set_bus_send(AudioServer.get_bus_index(e[0]), e[1])
	var sfx := AudioServer.get_bus_index("SFX")
	if AudioServer.get_bus_effect_count(sfx) == 0:
		# só segura o acúmulo de muitos sons juntos (o detector é de pico: limiar alto, ataque que deixa
		# passar o transiente); um som sozinho passa intacto
		var comp := AudioEffectCompressor.new()
		comp.threshold = -6.0
		comp.ratio = 2.5
		comp.attack_us = 3000.0
		comp.release_ms = 200.0
		AudioServer.add_bus_effect(sfx, comp)
		_reverb = AudioEffectReverb.new()
		_reverb.room_size = 0.55
		_reverb.damping = 0.55
		_reverb.spread = 0.6
		_reverb.predelay_msec = 35.0
		_reverb.hipass = 0.15
		_reverb.dry = 1.0
		_reverb.wet = 0.04
		AudioServer.add_bus_effect(sfx, _reverb)
	var master := AudioServer.get_bus_index("Master")
	if AudioServer.get_bus_effect_count(master) == 0 and ClassDB.class_exists("AudioEffectHardLimiter"):
		var lim = ClassDB.instantiate("AudioEffectHardLimiter")
		lim.set("ceiling_db", -1.0)   # pico real até -1 dBTP (D190)
		AudioServer.add_bus_effect(master, lim)

func _player(world: bool, bus: String) -> Node:
	var p: Node
	if world:
		var p3 := AudioStreamPlayer3D.new()
		p3.unit_size = 4.0
		p3.max_db = 6.0
		p3.max_distance = HEAR_DISTANCE
		p3.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
		p3.attenuation_filter_cutoff_hz = 6000.0
		p3.attenuation_filter_db = -14.0
		p3.panning_strength = 0.8
		p = p3
	else:
		p = AudioStreamPlayer.new()
	p.set("bus", bus)
	add_child(p)
	return p

## Canal livre do pool (ou o mais antigo, se todos estiverem tocando).
func _pick(pool: Array, key: String):
	var n := pool.size()
	var start := int(_next[key])
	for k in n:
		var i := (start + k) % n
		if not pool[i].playing:
			_next[key] = (i + 1) % n
			return pool[i]
	_next[key] = (start + 1) % n
	return pool[start]

func _busy(pool: Array, snd: String) -> int:
	var c := 0
	for p in pool:
		if p.playing and String(p.get_meta("snd", "")) == snd:
			c += 1
	return c

func _sfx_stream(snd: String, variants: int) -> AudioStream:
	# sorteia entre as outras tomadas: nunca a mesma duas vezes seguidas (D190)
	var k := randi() % variants
	if variants > 1 and _last_var.has(snd):
		k = (int(_last_var[snd]) + 1 + randi() % (variants - 1)) % variants
	_last_var[snd] = k
	return _load("%s%s_%d.ogg" % [SFX_DIR, snd, k + 1])

func _load(path: String) -> AudioStream:
	if _streams.has(path):
		return _streams[path]
	var s: AudioStream = null
	if ResourceLoader.exists(path):
		s = load(path) as AudioStream
	if s == null and not _missing_warned:
		_missing_warned = true
		push_warning("Sfx: som ausente (%s). Importe o projeto: godot --headless --path client --import" % path)
	_streams[path] = s
	return s

## Todo botão da interface faz um clique (exceto os marcados com a meta "sfx_silent").
func _on_node_added(n: Node) -> void:
	if n is BaseButton and not n.has_meta("sfx_silent"):
		var b := n as BaseButton
		if not b.pressed.is_connected(_on_button):
			b.pressed.connect(_on_button)

func _on_button() -> void:
	ui("ui_click")
