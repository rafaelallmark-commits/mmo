extends RefCounted
## Capital (D195): estandartes 3D procedurais das cidades (campo "banners" do mapa) e o painel de viagem
## rápida do Portal da Capital (NPC de papel "traveler"). O servidor confere nível, ouro e distância.

const Art = preload("res://scripts/art.gd")
const Theme_ = preload("res://scripts/ui_theme.gd")

## Nome exibido do mapa: o título (ex.: "Pedrâmbar — Capital") ou o nome.
static func map_title(m: Dictionary, fallback := "") -> String:
	return str(m.get("title", m.get("name", fallback)))

## Estandartes: dois postes de pedra, viga e pano âmbar com a placa de texto dos dois lados.
static func build_banners(world: Node3D, map: Dictionary) -> void:
	for b in map.get("banners", []):
		var root := Node3D.new()
		root.position = world._gpos(float(b["x"]), float(b["z"]))
		root.rotation.y = deg_to_rad(float(b.get("yaw", 0)))
		world.add_child(root)
		var stone := Art.toon(Color("#6d6258"))
		var wood := Art.toon(Color("#5a3d28"))
		for k in [-1.0, 1.0]:
			Art.part(root, Art.cyl(0.18, 0.24, 5.2, 10), wood, Vector3(k * 1.6, 2.6, 0))
			Art.part(root, Art.box(Vector3(0.7, 0.5, 0.7)), stone, Vector3(k * 1.6, 0.25, 0))
			# ponta dourada de cada poste
			Art.part(root, Art.sphere(0.22, 6), Art.toon(Color("#e8b04a"), true, Color(0.45, 0.3, 0.05)), Vector3(k * 1.6, 5.35, 0))
		Art.part(root, Art.box(Vector3(3.8, 0.22, 0.22)), wood, Vector3(0, 4.9, 0))
		# pano: âmbar com barra escura embaixo
		Art.part(root, Art.box(Vector3(2.9, 2.6, 0.08)), Art.toon(Color("#b8742a")), Vector3(0, 3.45, 0))
		Art.part(root, Art.box(Vector3(2.9, 0.3, 0.1)), Art.toon(Color("#3c2a1e")), Vector3(0, 2.05, 0))
		# emblema: losango brilhante no meio do pano
		Art.part(root, Art.box(Vector3(0.55, 0.55, 0.12)), Art.toon(Color("#ffd27a"), false, Color(0.9, 0.6, 0.2)), Vector3(0, 4.15, 0), Vector3.ONE, Vector3(0, 0, PI / 4.0))
		for side in [1.0, -1.0]:
			var l := Label3D.new()
			l.text = str(b.get("text", ""))
			l.font_size = 44
			l.outline_size = 10
			l.modulate = Color("#fff1cf")
			l.outline_modulate = Color("#2a1a10")
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			l.pixel_size = 0.006
			l.position = Vector3(0, 3.3, 0.07 * side)
			l.rotation.y = 0.0 if side > 0 else PI
			root.add_child(l)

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
