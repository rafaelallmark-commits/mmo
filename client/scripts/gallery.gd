extends Node3D
## Vitrine de arte: --gallery=pasta salva capturas das 8 classes, dos monstros, de NPCs, dos objetos de
## missão (art.gd quest_object, pelo kind ou pelo prefixo do id), das peças e dos aliados da prova de classe
## e do contorno na cor da classe. Armas por skin (D192): folhas "armas_<família>" (as 7 faixas comuns + a única do
## Custódio + a especial da família), "armas_unicas_1m"/"_2m", "refino" (+0, +3, +6) e "armas_jogo" (personagens com
## cada faixa na distância da câmera do jogo). Armaduras: "armaduras_*", "conjuntos_custodio_*", "classes_kit_t1",
## "classes_sem_peca" e as 8 classes vestidas por faixa ("classes_kit_t5", "classes_kit_t25", "classes_custodio").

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
	var tags := []
	for i in ids.size():
		var w := Gear.weapon_skin(str(ids[i]), int(enhs[i]))
		# lança e dardo têm a ponta achatada em XY: mostra de frente (sem girar) para ver o desenho da ponta
		if Skins.family_of(str(ids[i])) in ["spear_2h", "javelin"]:
			w.set_meta("front", true)
		var b := _box(w)
		if w.has_meta("front"):
			b = AABB(Vector3(b.position.x, b.position.y, b.position.x), Vector3(b.size.x, b.size.y, b.size.x))
		ws.append(w)
		boxes.append(b)
		top = maxf(top, b.end.y)
		bottom = minf(bottom, b.position.y)
	for i in boxes.size():
		var b: AABB = boxes[i]
		# largura mínima por coluna, para os rótulos não se sobreporem (o rótulo cresce com a arma mais alta da
		# folha; nomes das únicas são mais longos que "faixa N")
		var minw := maxf(0.16, b.size.y * 0.3)
		minw = maxf(minw, (str(labels[i]).length() + 1) * 0.034 * maxf(1.0, top - bottom))
		if b.size.z < minw:
			b = AABB(Vector3(b.position.x, b.position.y, b.get_center().z - minw * 0.5), Vector3(b.size.x, b.size.y, minw))
		boxes[i] = b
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
		_tag(str(labels[i]), Vector3(x + 0.06 + b.size.z * 0.5, y0 + bottom - 0.06, 0.4), 0.0016)
		tags.append(get_child(get_child_count() - 1))
		x += b.size.z + 0.12
	# rótulos legíveis também nas folhas largas (machados, martelos): a escala segue o enquadramento da folha
	for t in tags:
		(t as Label3D).pixel_size = 0.0016 * maxf(1.0, maxf(top - bottom, 0.55 * width / (16.0 / 9.0)))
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

## Armaduras por skin (D192, etapa 2): para cada tipo (pesada, leve, mágica) e modelo (menino, menina), as 8 faixas
## com o conjunto inteiro da faixa (cabeça, corpo, mãos, pés, mão secundária e arma da classe), em duas tomadas de 4;
## os 3 conjuntos do Custódio completos de frente e de costas; e as 8 classes com o kit inicial (data/classes.json).
const ARMOR_ROWS := [
	["heavy", "bastion", ["heavy_helm", "heavy_armor", "heavy_gloves", "heavy_boots"], "shield", "hammer_1h"],
	["heavy", "dawnshield", ["heavy_helm", "heavy_armor", "heavy_gloves", "heavy_boots"], "shield", "sword_1h"],
	["light", "warden", ["light_hood", "light_armor", "light_gloves", "light_boots"], "quiver", "bow"],
	["light", "windwalker", ["light_hood", "light_armor", "light_gloves", "light_boots"], "light_shield", "javelin"],
	["robe", "emberweaver", ["robe_circlet", "robe", "robe_gloves", "robe_sandals"], "focus", "wand"],
	["robe", "veilsinger", ["robe_circlet", "robe", "robe_gloves", "robe_sandals"], "focus", "scepter"],
]
const ARMOR_X := 300.0   # cada tomada numa coluna própria (x = 300 + 20·n), longe das outras
var _extra := []   # [nome, centro, tamanho ortográfico] das tomadas depois das armas

func _set_gear(fams: Array, oh: String, t: String) -> Dictionary:
	var slots := ["head", "body", "hands", "feet"]
	var g := {}
	for i in 4:
		g[slots[i]] = "%s_%s" % [fams[i], t]
	g["offhand"] = "%s_%s" % [oh, t]
	return g

func _build_armor_sheets() -> void:
	var models := {"bastion": "menino", "dawnshield": "menina", "warden": "menino", "windwalker": "menina", "emberweaver": "menino", "veilsinger": "menina"}
	var kinds := {"heavy": "pesada", "light": "leve", "robe": "magica"}
	for r in ARMOR_ROWS.size():
		var row: Array = ARMOR_ROWS[r]
		for half in 2:
			var x := ARMOR_X + _extra.size() * 20.0
			for c in 4:
				var t: String = WEAPON_COLS[half * 4 + c]
				var ch := Art.character(row[1], "%s_%s" % [row[4], t], false, Color("#c9b07a"), 0, "?", "", 0, _set_gear(row[2], row[3], t))
				ch.position = Vector3(x - 1.5 + c * 1.0, 0, 0)
				add_child(ch)
				if ch.has_method("accessory_draws"):
					print("[gallery] desenhos de acessórios %s %s: %d" % [row[1], t, ch.accessory_draws()])
				_tag("única" if t == "t20" else "faixa " + t.substr(1), Vector3(x - 1.5 + c * 1.0, -0.12, 0.45), 0.003)
			_extra.append(["armaduras_%s_%s_%d" % [kinds[row[0]], models[row[1]], half + 1], Vector3(x, 0.85, 0), 2.45])
	# conjuntos do Custódio completos: de frente e de costas (uma cópia girada)
	for back in 2:
		var x2 := ARMOR_X + _extra.size() * 20.0
		for i in ARMOR_ROWS.size():
			var row: Array = ARMOR_ROWS[i]
			var ch := Art.character(row[1], "%s_t20" % row[4], false, Color("#c9b07a"), 0, "?", "", 0, _set_gear(row[2], row[3], "t20"))
			ch.position = Vector3(x2 - 2.5 + i * 1.0, 0, 0)
			ch.rotation.y = PI if back == 1 else 0.0
			add_child(ch)
		_extra.append(["conjuntos_custodio_%s" % ("costas" if back == 1 else "frente"), Vector3(x2, 0.9, 0), 3.2])
	# as 8 classes com o kit inicial e, ao lado, sem peça nenhuma (o visual base)
	var classes := {}
	var items := {}
	var f := FileAccess.open(ProjectSettings.globalize_path("res://").path_join("../data/classes.json"), FileAccess.READ)
	if f != null:
		var d = JSON.parse_string(f.get_as_text())
		if d is Dictionary:
			classes = d.get("classes", {})
	items = Skins.items
	for nokit in 2:
		var x3 := ARMOR_X + _extra.size() * 20.0
		for i in CLASSES.size():
			var kit := Art.kit_of(CLASSES[i][0], classes, items)
			var ch := Art.character(CLASSES[i][0], str(kit["weapon"]) if nokit == 0 else CLASSES[i][1], false, Color("#c9b07a"), 0, "?", "", 0, kit["gear"] if nokit == 0 else {})
			ch.position = Vector3(x3 - 3.5 + i * 1.0, 0, 0)
			add_child(ch)
			if ch.has_method("accessory_draws"):
				print("[gallery] desenhos de acessórios %s %s: %d" % [CLASSES[i][0], "kit" if nokit == 0 else "base", ch.accessory_draws()])
		_extra.append(["classes_%s" % ("kit_t1" if nokit == 0 else "sem_peca"), Vector3(x3, 0.9, 0), 4.6])
	# as 8 classes com o conjunto comum de uma faixa baixa (5), de uma alta (25) e o conjunto do Custódio (20):
	# armadura pelo peso da classe, arma e mão secundária do kit inicial na mesma faixa
	var weight := {"heavy": ARMOR_ROWS[0][2], "light": ARMOR_ROWS[2][2], "robe": ARMOR_ROWS[4][2]}
	for t in ["t5", "t25", "t20"]:
		var x4 := ARMOR_X + _extra.size() * 20.0
		for i in CLASSES.size():
			var cid: String = CLASSES[i][0]
			var kit := Art.kit_of(cid, classes, items)
			var wfam := Skins.family_of(str(kit["weapon"])) if str(kit["weapon"]) != "" else str(CLASSES[i][1])
			var g := _set_gear(weight.get(str(classes.get(cid, {}).get("armorWeight", "heavy")), ARMOR_ROWS[0][2]), "", t)
			g.erase("offhand")
			if (kit["gear"] as Dictionary).has("offhand"):
				g["offhand"] = "%s_%s" % [Skins.family_of(str(kit["gear"]["offhand"])), t]
			var ch := Art.character(cid, "%s_%s" % [wfam, t], false, Color("#c9b07a"), 0, "?", "", 0, g)
			ch.position = Vector3(x4 - 3.5 + i * 1.0, 0, 0)
			add_child(ch)
			_tag(str(classes.get(cid, {}).get("name", cid)).split(" ")[0], Vector3(x4 - 3.5 + i * 1.0, -0.12, 0.45), 0.003)
		_tag({"t5": "conjunto comum da faixa 5", "t25": "conjunto comum da faixa 25", "t20": "conjunto do Custódio (nível 20)"}[t], Vector3(x4, 2.55, 0.45), 0.004)
		_extra.append(["classes_%s" % ("custodio" if t == "t20" else "kit_" + t), Vector3(x4, 0.85, 0), 4.6])

## Modo leve contra normal (D192, etapa 4): --gallery=pasta --leve monta tudo no modo leve (assado sem
## microdetalhes, gume sem pulso, enfeites pequenos cortados além de 30 m). As tomadas "leve_perto" e "leve_longe"
## mostram os mesmos 6 personagens de faixa 25 com arma +6 a 4,5 m e a 40 m (teleobjetiva), para comparar as duas
## execuções lado a lado.
func _build_light_sheets() -> void:
	var x := ARMOR_X + _extra.size() * 20.0
	for i in ARMOR_ROWS.size():
		var row: Array = ARMOR_ROWS[i]
		var g := _set_gear(row[2], row[3], "t25")
		g["oh_enh"] = 6
		var ch := Art.character(row[1], "%s_t25" % row[4], false, Color("#c9b07a"), 0, "?", "", 6, g)
		ch.position = Vector3(x - 2.5 + i * 1.0, 0, 0)
		add_child(ch)
		if ch.has_method("accessory_draws"):
			print("[gallery] desenhos de acessórios (leve=%s) %s t25: %d" % [Gear.light_mode, row[1], ch.accessory_draws()])
	_extra.append(["leve_perto", Vector3(x, 0.95, 0), 0.0, Vector3(x, 1.6, 4.5), 40.0])
	_extra.append(["leve_longe", Vector3(x, 0.95, 0), 0.0, Vector3(x, 14.0, 37.5), 9.0])

func start(dir: String) -> void:
	out_dir = dir
	if "--leve" in OS.get_cmdline_user_args():
		Gear.set_light_mode(true)
		preload("res://scripts/vrm_character.gd").anim_max_dist = 30.0
		print("[gallery] modo leve")
	_load_items()
	_build_weapon_sheets()
	_build_armor_sheets()
	_build_light_sheets()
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
	if i >= 30 and i - 30 < _extra.size():
		# armaduras (ortográficas, de frente, um pouco de cima)
		var ex: Array = _extra[i - 30]
		if ex.size() > 3:
			# tomada em perspectiva (modo leve): posição e abertura próprias
			cam.projection = Camera3D.PROJECTION_PERSPECTIVE
			cam.fov = float(ex[4])
			cam.position = ex[3]
			cam.look_at(ex[1] as Vector3)
			return
		cam.projection = Camera3D.PROJECTION_ORTHOGONAL
		cam.size = float(ex[2])
		cam.position = (ex[1] as Vector3) + Vector3(0, 0.5, 8.0)
		cam.look_at(ex[1] as Vector3)
		return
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
	for ex in _extra:
		names.append(ex[0])
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [out_dir, names[_step]])
	print("[gallery] ", names[_step])
	_step += 1
	if _step >= names.size():
		get_tree().quit(0)
		return
	_shot_pos(_step)
	_until = Time.get_ticks_msec() + 500
