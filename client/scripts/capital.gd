extends RefCounted
## Capital (D195): painéis de madeira das cidades (campo "banners" do mapa) e o painel de viagem
## rápida do Portal da Capital (NPC de papel "traveler"). O servidor confere nível, ouro e distância.

const Art = preload("res://scripts/art.gd")
const Theme_ = preload("res://scripts/ui_theme.gd")

## Nome exibido do mapa: o título (ex.: "Pedrâmbar — Capital") ou o nome.
static func map_title(m: Dictionary, fallback := "") -> String:
	return str(m.get("title", m.get("name", fallback)))

## Painéis das cidades (D215): tábuas, esteios de madeira, hera e lampiões do kit de vila, com o nome dos dois lados.
static func build_banners(world: Node3D, map: Dictionary) -> void:
	var sc = world.scenery
	for b in map.get("banners", []):
		var root := Node3D.new()
		root.position = world._gpos(float(b["x"]), float(b["z"]))
		root.rotation.y = deg_to_rad(float(b.get("yaw", 0)))
		world.add_child(root)
		if sc:
			var t: Transform3D = root.transform
			for k in [-1.0, 1.0]:
				sc.put("vila/Corner_Exterior_Wood", t * sc.em(Vector3(k * 1.62, -0.1, 0), 0.0, Vector3(1.5, 1.32, 1.5)), {})
				sc.put("vila/Prop_Brick%d" % (2 if k > 0 else 3), t * sc.em(Vector3(k * 1.62, 0.05, 0.1), 40.0 * k, 2.4), {})
				sc.put("aderecos/Lantern_Wall", t * sc.em(Vector3(k * 1.62, 2.3, 0.12), 0.0, 0.8), {"emissao": Color(0.12, 0.08, 0.03)})
			# travessas deitadas, em cima e embaixo das tábuas
			for y in [1.62, 3.5]:
				sc.put("vila/Corner_Exterior_Wood", t * Transform3D(Basis(Vector3.BACK, PI / 2.0) * Basis.from_scale(Vector3(1.0, 1.26, 1.1)), Vector3(1.9, y, 0)), {})
			# quadro: assoalho de tábuas em pé, frente e costas
			for face in [0.0, PI]:
				for k in [-1.0, 1.0]:
					var bt := Basis(Vector3.UP, face) * Basis(Vector3.RIGHT, PI / 2.0) * Basis.from_scale(Vector3(0.79, 1.0, 0.9))
					sc.put("vila/Floor_WoodDark", t * Transform3D(bt, Vector3(k * 0.79, 2.55, 0.05 * cos(face))), {"tinta": Color(0.92, 0.8, 0.7)})
			sc.put("vila/Prop_Vine4", t * sc.em(Vector3(-1.05, 3.45, 0.14), 0.0, 0.62), {}, false)
			sc.put("vila/Prop_Vine4", t * sc.em(Vector3(1.05, 3.45, -0.14), 180.0, 0.62), {}, false)
		for side in [1.0, -1.0]:
			var l := Label3D.new()
			l.text = str(b.get("text", ""))
			l.font_size = 52
			l.outline_size = 12
			l.modulate = Color("#ffe9bc")
			l.outline_modulate = Color("#3a2418")
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			l.width = 500.0
			l.pixel_size = 0.0058
			l.position = Vector3(0, 2.5, 0.12 * side)
			l.rotation.y = 0.0 if side > 0 else PI
			root.add_child(l)
	if sc:
		sc.descarrega()

## Painel do viajante (dentro da caixa do NPC no HUD): um botão por destino, com nível e custo.
static func travel_ui(hud: Node, box: Container, npc: Dictionary, r: Dictionary) -> void:
	var list: Array = r.get("travel", [])
	if list.is_empty():
		return
	hud._title(box, "Viagem rápida", 14)
	hud._text(box, "Leva ao posto de guarda do mapa escolhido. Cidades são de graça; mapas de caça custam pouco ouro.", Theme_.MUTED)
	var my_class := str(hud.main.ch.get("classId", "")) if hud.main.ch is Dictionary else ""
	for d in list:
		var b := Button.new()
		var cost := int(d.get("cost", 0))
		var lr = d.get("levelRange", null)
		var lv_txt := ("nível %d–%d" % [int(lr[0]), int(lr[1])]) if lr is Array and lr.size() == 2 else ""
		var tag := "★ " if d.get("capital", false) else ""
		b.text = "%s%s  ·  %s  ·  %s" % [tag, str(d["name"]), lv_txt, "grátis" if cost == 0 else "%d ouro" % cost]
		var masters: Array = d.get("masters", []) if d.get("masters", null) is Array else []
		for m in masters:
			if str(m.get("classId", "")) == my_class:
				b.text += "  ·  seu mestre: %s" % str(m.get("name", ""))
		if not d.get("ok", false):
			b.disabled = true
			b.text += "  (nível %d exigido)" % int(d.get("minLevel", 1))
		var to := str(d["mapId"])
		b.pressed.connect(func():
			Net.request("travel", {"npc": npc["id"], "to": to}, func(res):
				if res["ok"]:
					hud.system("Viagem para %s%s." % [str(d["name"]), "" if int(res.get("cost", 0)) == 0 else " (%d ouro)" % int(res.get("cost", 0))])
				else:
					hud.error(res["reason"]))
			hud.npc_panel.visible = false)
		box.add_child(b)
