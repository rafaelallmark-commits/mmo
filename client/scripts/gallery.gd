extends Node3D
## Vitrine de arte: --gallery=pasta salva capturas das 8 classes, dos monstros, de NPCs, dos objetos de
## missão (art.gd quest_object, pelo kind ou pelo prefixo do id), das peças e dos aliados da prova de classe
## e do contorno na cor da classe. Armas por skin (D192): folhas "armas_faixas_N" (duas famílias por folha, as 7 faixas
## comuns + a única do Custódio + a especial da família), "armas_unicas", "refino" (+0, +3, +6) e "armas_jogo"
## (personagens com cada faixa na distância da câmera do jogo).

const Art = preload("res://scripts/art.gd")
const Gear = preload("res://scripts/gear.gd")
const Skins = preload("res://scripts/skins.gd")
var out_dir := ""
var cam: Camera3D
var _step := 0
var _until := 0
const CLASSES := [["breaker", "axe_1h"], ["bastion", "hammer_1h"], ["pikeman", "spear_2h"], ["warden", "bow"], ["dawnshield", "sword_1h"], ["windwalker", "javelin"], ["veilsinger", "scepter"], ["emberweaver", "staff_2h"]]
const MONSTERS := [
	{"id": "furrow_rat", "family": "beast", "level": 1, "rank": "normal", "aggro": "passive"},
	{"id": "ember_beetle", "family": "beast", "level": 2, "rank": "normal", "aggro": "passive"},
	{"id": "rust_hound", "family": "beast", "level": 3, "rank": "normal", "aggro": "aggressive"},
	{"id": "ballast_lizard", "family": "beast", "level": 4, "rank": "normal", "aggro": "passive"},
	{"id": "ash_boar", "family": "beast", "level": 5, "rank": "normal", "aggro": "aggressive"},
	{"id": "cracked_foreman", "family": "machine", "level": 4, "rank": "elite", "aggro": "aggressive"},
	{"id": "echoer", "family": "spirit", "level": 14, "rank": "normal", "aggro": "aggressive"},
]

## Um de cada modelo de objeto de missão (o id e o kind decidem o modelo, como nos mapas), em duas fileiras.
## (Os resgatados do tutorial não são objetos: são entidades da zona, com o corpo de morador; D165.)
const OBJECTS := [
	[{"id": "marker_1", "name": "Marco de rota"}, {"id": "page_heron_1", "name": "Páginas"}, {"id": "fuse_box_1", "name": "Fusíveis"},
	{"id": "order_vault", "name": "Cofre"}, {"id": "gauge_1", "name": "Medidor"}, {"id": "thermo_1", "name": "Medição térmica"},
	{"id": "valve_1", "name": "Válvula"}, {"id": "main_valve", "kind": "defense", "name": "Válvula principal"}],
	[{"id": "voice_tube_1", "name": "Tubo de voz"}, {"id": "reply_tube", "name": "Tubo de resposta"}, {"id": "old_post", "name": "Máquina do posto"},
	{"id": "deep_seal_1", "name": "Selo"}, {"id": "ilda_cart", "kind": "escort", "name": "Carroça parada"},
	{"id": "board_ambar", "kind": "board", "name": "Quadro de missões"}, {"id": "outro_qualquer", "name": "Sem modelo (cubo)"}],
]
## Peças da prova de classe (o pilar e o sino nos dois estados) e os monstros/aliados com aparência própria.
const PIECES := [
	{"id": "trial_pillar", "model": "pillar", "family": "machine", "level": 10, "rank": "normal", "_name": "Pilar blindado"},
	{"id": "trial_pillar", "model": "pillar", "family": "machine", "level": 10, "rank": "normal", "_name": "Pilar rachado", "_cracked": true},
	{"id": "trial_dummy", "model": "dummy", "family": "beast", "level": 10, "rank": "normal", "_name": "Boneco"},
	{"id": "trial_target", "model": "target", "family": "beast", "level": 10, "rank": "normal", "_name": "Alvo móvel", "_yaw": 90.0},
	{"id": "trial_bell", "model": "bell", "family": "machine", "level": 10, "rank": "normal", "_name": "Sino aceso"},
	{"id": "trial_bell", "model": "bell", "family": "machine", "level": 10, "rank": "normal", "_name": "Sino apagado", "_idle": true},
]
const FIGHTERS := [
	{"id": "trial_archer", "model": "archer", "family": "machine", "level": 10, "rank": "normal", "aggro": "aggressive", "_name": "Atirador"},
	{"id": "trial_runner", "model": "runner", "family": "machine", "level": 10, "rank": "normal", "aggro": "aggressive", "_name": "Perseguidor"},
	{"id": "trial_spark", "family": "spirit", "level": 10, "rank": "normal", "_name": "Fagulha"},
	{"id": "trial_construct", "family": "machine", "level": 10, "rank": "normal", "aggro": "aggressive", "_name": "Construto"},
]

func _tag(text: String, pos: Vector3, px := 0.006) -> void:
	var l := Label3D.new()
	l.text = text
	l.font_size = 40
	l.pixel_size = px
	l.outline_size = 8
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.position = pos
	add_child(l)

## Folhas de armas (D192): uma por família, colunas = faixas (+ a especial da família), enquadradas pela caixa das armas.
const WEAPON_FAMILIES := ["sword_1h", "sword_2h", "axe_1h", "axe_2h", "hammer_1h", "claw", "spear_2h", "staff_2h", "bow", "javelin", "wand", "scepter"]
const WEAPON_COLS := ["t1", "t5", "t9", "t13", "t17", "t20", "t21", "t25"]
const UNIQUE_LABEL := {"sword_1h_t20": "espada", "axe_1h_t20": "machado", "hammer_1h_t20": "martelo", "claw_t20": "garra",
	"javelin_t20": "dardo", "wand_t20": "varinha", "scepter_t20": "cetro", "axe_1h_t5_u": "machado f5", "scepter_t17": "cetro f17",
	"sword_2h_t20": "montante", "axe_2h_t20": "machado 2m", "spear_2h_t20": "lança", "staff_2h_t20": "cajado", "bow_t20": "arco"}
const WEAPON_EXTRA := {"axe_1h": "axe_1h_t5_u"}  # scepter_t17 já é a rara da faixa 17 (coluna t17)
const SHEET_X := 200.0   # as folhas ficam longe do resto, em x = 200 + 30·n
const SHEET_Y := 30.0
var _sheets := []       # [centro, tamanho ortográfico] de cada folha, na ordem das tomadas

func _load_items() -> void:
	var f := FileAccess.open(ProjectSettings.globalize_path("res://").path_join("../data/items.json"), FileAccess.READ)
	if f != null:
		var d = JSON.parse_string(f.get_as_text())
		if d is Dictionary:
			Skins.set_items(d.get("items", {}))

## Caixa (no espaço da arma) das malhas de um nó.
func _box(n: Node3D) -> AABB:
	var out := AABB()
	var first := true
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		var b: AABB = m.transform * m.get_aabb()
		out = b if first else out.merge(b)
		first = false
	return out

## Uma fileira de armas de pé (gume para a direita), centrada em x0; devolve [centro, altura, largura].
func _weapon_row(ids: Array, labels: Array, enhs: Array, x0: float, y0: float) -> Array:
	var ws := []
	var boxes := []
	var top := -INF
	var bottom := INF
	var width := 0.0
	for i in ids.size():
		var w := Gear.weapon_skin(str(ids[i]), int(enhs[i]))
		# lança e dardo têm a ponta achatada em XY: mostra de frente (sem girar) para ver o desenho da ponta
		if Skins.family_of(str(ids[i])) in ["spear_2h", "javelin"]:
			w.set_meta("front", true)
		var b := _box(w)
		if w.has_meta("front"):
			b = AABB(Vector3(b.position.x, b.position.y, b.position.x), Vector3(b.size.x, b.size.y, b.size.x))
		# largura mínima por coluna, para os rótulos não se sobreporem
		var minw := maxf(0.16, b.size.y * 0.3)
		if b.size.z < minw:
			b = AABB(Vector3(b.position.x, b.position.y, b.get_center().z - minw * 0.5), Vector3(b.size.x, b.size.y, minw))
		ws.append(w)
		boxes.append(b)
		top = maxf(top, b.end.y)
		bottom = minf(bottom, b.position.y)
		width += b.size.z + 0.12
	var x := x0 - width * 0.5
	for i in ws.size():
		var w: Node3D = ws[i]
		var b: AABB = boxes[i]
		# girada 90° em Y: o z da arma (gume) vira x na tela
		if w.has_meta("front"):
			w.position = Vector3(x + 0.06 + b.size.z * 0.5 - b.get_center().z, y0, 0.0)
		else:
			w.rotation_degrees = Vector3(0, 90, 0)
			w.position = Vector3(x + 0.06 + b.size.z * 0.5 + b.get_center().z, y0, 0.0)
		add_child(w)
		_tag(str(labels[i]), Vector3(x + 0.06 + b.size.z * 0.5, y0 + bottom - 0.06, 0.4), 0.0016 * maxf(1.0, (top - bottom)))
		x += b.size.z + 0.12
	return [Vector3(x0, y0 + (top + bottom) * 0.5 - 0.05, 0.0), top - bottom + 0.3, width]

func _sheet(center: Vector3, h: float, wdt: float) -> void:
	_sheets.append([center, maxf(h, wdt / (16.0 / 9.0)) * 1.08])

func _build_weapon_sheets() -> void:
	var n := 0
	for fam in WEAPON_FAMILIES:
		var ids := []
		var lbl := []
		for c in WEAPON_COLS:
			ids.append("%s_%s" % [fam, c])
			lbl.append("única" if c == "t20" else "faixa " + c.substr(1))
		if WEAPON_EXTRA.has(fam):
			ids.append(WEAPON_EXTRA[fam])
			lbl.append("rara" if fam == "scepter" else "incomum")
		var r := _weapon_row(ids, lbl, ids.map(func(_x): return 0), SHEET_X + n * 30.0, SHEET_Y)
		_sheet(r[0], r[1], r[2])
		n += 1
	# únicas do Custódio + as duas especiais: 1 mão e 2 mãos em folhas separadas
	var one := ["sword_1h_t20", "axe_1h_t20", "hammer_1h_t20", "claw_t20", "javelin_t20", "wand_t20", "scepter_t20", "axe_1h_t5_u", "scepter_t17"]
	var two := ["sword_2h_t20", "axe_2h_t20", "spear_2h_t20", "staff_2h_t20", "bow_t20"]
	for grp in [one, two]:
		var lb := []
		for id in grp:
			lb.append(UNIQUE_LABEL.get(id, str(Skins.parse(id)["family"])))
		var r2 := _weapon_row(grp, lb, grp.map(func(_x): return 0), SHEET_X + n * 30.0, SHEET_Y)
		_sheet(r2[0], r2[1], r2[2])
		n += 1
	# refino: +0, +3, +6 lado a lado
	var ref := ["sword_1h_t13", "sword_1h_t13", "sword_1h_t13", "axe_1h_t21", "axe_1h_t21", "axe_1h_t21", "wand_t9", "wand_t9", "wand_t9", "claw_t5", "claw_t5", "claw_t5"]
	var r3 := _weapon_row(ref, ["+0", "+3", "+6", "+0", "+3", "+6", "+0", "+3", "+6", "+0", "+3", "+6"], [0, 3, 6, 0, 3, 6, 0, 3, 6, 0, 3, 6], SHEET_X + n * 30.0, SHEET_Y)
	_sheet(r3[0], r3[1], r3[2])
	# na escala do jogo: duas fileiras de personagens, cada um com uma faixa
	var rows := [["dawnshield", "sword_1h"], ["pikeman", "spear_2h"]]
	for rr in rows.size():
		for c in WEAPON_COLS.size():
			var ch := Art.character(rows[rr][0], "%s_%s" % [rows[rr][1], WEAPON_COLS[c]])
			ch.position = Vector3(-5.6 + c * 1.6, 0, 72.0 + rr * 2.2)
			add_child(ch)

func start(dir: String) -> void:
	out_dir = dir
	_load_items()
	_build_weapon_sheets()
	var env := WorldEnvironment.new()
	env.environment = Art.environment("estrada_velha")
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-40, -30, 0)
	sun.light_energy = 1.05
	sun.shadow_enabled = true
	add_child(sun)
	Art.publish_sun(sun)
	var g := PlaneMesh.new()
	g.size = Vector2(130, 130)
	Art.part(self, g, Art.ground(Color("#857549"), Color("#677a44")), Vector3.ZERO)
	for i in CLASSES.size():
		var c := Art.character(CLASSES[i][0], CLASSES[i][1])
		c.position = Vector3(-5.25 + i * 1.5, 0, 0)
		add_child(c)
	for i in MONSTERS.size():
		var m := Art.monster(MONSTERS[i])
		m.position = Vector3(-6.0 + i * 2.0, 0, -6)
		add_child(m)
	for i in 4:
		var n := Art.character("", "", true, Color.from_hsv(i * 0.22, 0.35, 0.75), i * 7919)
		n.position = Vector3(-2.25 + i * 1.5, 0, 3)
		add_child(n)
	# objetos de missão: fileiras em z = 14 e z = 32, centradas em x = 0, de frente (+z do modelo) para a câmera
	# que olha de z menor
	for r in OBJECTS.size():
		var row: Array = OBJECTS[r]
		for i in row.size():
			var o: Node3D = Art.quest_object(row[i])
			o.position = Vector3((row.size() - 1) * 1.3 - i * 2.6, 0, 14.0 + r * 18.0)
			o.rotation.y = PI
			add_child(o)
			_tag(row[i]["name"], o.position + Vector3(0, 0.25, -1.3))
	# peças da prova em z = −20 e os que lutam em z = −34, de frente para a câmera que olha de z maior
	for i in PIECES.size():
		var d: Dictionary = PIECES[i]
		var m := Art.monster(d)
		m.position = Vector3(-6.5 + i * 2.6, 0, -20.0)
		m.rotation.y = deg_to_rad(float(d.get("_yaw", 0.0)))
		if d.get("_cracked", false):
			(m.get_meta("armor") as Node3D).visible = false
			(m.get_meta("cracks") as Node3D).visible = true
		if d.get("_idle", false):
			(m.get_meta("glow") as Node3D).visible = false
		add_child(m)
		_tag(str(d["_name"]), m.position + Vector3(0, 0.25, 1.4))
	for i in FIGHTERS.size():
		var m := Art.monster(FIGHTERS[i])
		m.position = Vector3(-6.5 + i * 2.6, 0, -34.0)
		m.scale = Vector3.ONE * 1.15
		add_child(m)
		_tag(str(FIGHTERS[i]["_name"]), m.position + Vector3(0, 0.25, 1.4))
	var allies := [["apprentice", "Aprendiz Lia", true], ["apprentice", "Aprendiz Brás", false], ["pilgrim", "Peregrino Odilon", false]]
	for i in allies.size():
		var a := Art.trial_ally(allies[i][0], hash(allies[i][1]), allies[i][2])
		a.position = Vector3(3.9 + i * 1.6, 0, -34.0)
		a.scale = Vector3.ONE * 1.3
		add_child(a)
		_tag(allies[i][1], a.position + Vector3(0, 0.25, 1.4))
	# o próprio personagem com o contorno da classe, ao lado de um igual com o contorno escuro
	var mine := Art.character("emberweaver", "staff_2h")
	mine.position = Vector3(-1.0, 0, 46.0)
	Art.tint_outline(mine, Art.CLASS_OUTLINE["emberweaver"])
	add_child(mine)
	var other := Art.character("emberweaver", "staff_2h")
	other.position = Vector3(1.0, 0, 46.0)
	add_child(other)
	cam = Camera3D.new()
	cam.fov = 40
	add_child(cam)
	cam.current = true
	_shot_pos(0)
	_until = Time.get_ticks_msec() + 800

func _shot_pos(i: int) -> void:
	if i >= 13 and i - 13 < _sheets.size():
		# folhas de armas (ortográficas, de frente)
		var sh: Array = _sheets[i - 13]
		cam.projection = Camera3D.PROJECTION_ORTHOGONAL
		cam.size = float(sh[1])
		cam.position = (sh[0] as Vector3) + Vector3(0, 0, 8.0)
		cam.look_at(cam.position + Vector3(0, 0, -1))
		return
	match i:
		0:
			cam.position = Vector3(0, 2.0, 8.0)
			cam.look_at(Vector3(0, 1.0, 0))
		1:
			cam.position = Vector3(-3.0, 1.7, 3.2)
			cam.look_at(Vector3(-3.0, 1.15, 0))
		2:
			cam.position = Vector3(3.0, 1.7, 3.2)
			cam.look_at(Vector3(3.0, 1.15, 0))
		3:
			cam.position = Vector3(0, 2.2, -1.5)
			cam.look_at(Vector3(0, 0.6, -6))
		4:
			cam.position = Vector3(0, 14, 12)
			cam.look_at(Vector3(0, 0, -1))
		5:
			cam.position = Vector3(-5.25, 1.42, 0.75)
			cam.look_at(Vector3(-5.25, 1.36, 0))
		6:
			cam.position = Vector3(0.75, 1.42, 0.75)
			cam.look_at(Vector3(0.75, 1.36, 0))
		7:
			cam.position = Vector3(0.0, 6.0, -1.5)
			cam.look_at(Vector3(0.0, 0.8, 14.0))
		8:
			cam.position = Vector3(0.0, 6.0, 16.5)
			cam.look_at(Vector3(0.0, 0.8, 32.0))
		9:
			cam.position = Vector3(0.0, 4.8, -8.0)
			cam.look_at(Vector3(0.0, 1.2, -20.0))
		10:
			cam.position = Vector3(0.0, 4.8, -22.0)
			cam.look_at(Vector3(0.0, 1.2, -34.0))
		11:
			cam.position = Vector3(0.0, 2.2, 50.0)
			cam.look_at(Vector3(0.0, 1.1, 46.0))
		12:
			# o contorno de longe, na distância da câmera do jogo
			cam.position = Vector3(0.0, 11.0, 60.0)
			cam.look_at(Vector3(0.0, 1.0, 46.0))
		28:
			cam.projection = Camera3D.PROJECTION_PERSPECTIVE
			cam.position = Vector3(0.0, 11.0, 88.0)
			cam.look_at(Vector3(0.0, 1.0, 73.0))
		29:
			cam.position = Vector3(0.0, 2.6, 79.0)
			cam.look_at(Vector3(0.0, 1.0, 73.0))

func _process(_d: float) -> void:
	if Time.get_ticks_msec() < _until:
		return
	var names := ["classes", "classes_esq", "classes_dir", "monstros", "visao_de_jogo", "rosto_menino", "rosto_menina", "objetos_missao_1", "objetos_missao_2", "pecas_prova", "prova_lutadores_aliados", "contorno_classe", "contorno_classe_longe",
		"armas_sword_1h", "armas_sword_2h", "armas_axe_1h", "armas_axe_2h", "armas_hammer_1h", "armas_claw", "armas_spear_2h", "armas_staff_2h",
		"armas_bow", "armas_javelin", "armas_wand", "armas_scepter", "armas_unicas_1m", "armas_unicas_2m", "refino",
		"armas_jogo", "armas_jogo_perto"]
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [out_dir, names[_step]])
	print("[gallery] ", names[_step])
	_step += 1
	if _step >= names.size():
		get_tree().quit(0)
		return
	_shot_pos(_step)
	_until = Time.get_ticks_msec() + 500
