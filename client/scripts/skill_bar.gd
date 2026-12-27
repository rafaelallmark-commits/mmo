extends RefCounted
## Barra de atalhos com ícones (D197). Os 8 botões da HUD (hud.gd) viram quadrados de 60 px: a pintura da
## habilidade (glyphs.gd) ou do tônico, o número da tecla no canto, o custo de mana
## embaixo, a recarga como um setor escuro que gira (com os segundos no meio) e, ao passar o mouse, o nome, o que faz,
## o custo e a recarga. A lógica (teclas, fila, recusas) continua em hud.gd; aqui só se desenha.

const Glyphs = preload("res://scripts/glyphs.gd")
const Icons = preload("res://scripts/icons.gd")
const Theme_ = preload("res://scripts/ui_theme.gd")
const SLOT := 56.0

var hud
var _slot_skill := {}  # índice -> id da habilidade no espaço (a dica própria, skill_tip.gd)
var _slot_extra := {}  # índice -> linha extra da dica (tecla, falta mana, nível)
var _cd_total := {}   # índice -> maior recarga vista desde que começou (para a fração do setor)

## Desenho de um espaço: fica por cima do botão (o botão continua recebendo o clique).
class SlotDraw extends Control:
	var tex: Texture2D
	var key := ""
	var corner := ""          # custo de mana ou quantidade
	var corner_color := Color("#d6ecff")
	var cd_frac := 0.0        # 0..1 da recarga que falta
	var cd_text := ""
	var dim := false          # bloqueada (nível) ou sem tônico
	var red := false          # falta mana
	var lock_text := ""

	static func _rounded(r: Rect2, rad: float) -> PackedVector2Array:
		var o := PackedVector2Array()
		for k in 4:
			var ctr := Vector2(r.end.x - rad if k in [0, 3] else r.position.x + rad, r.end.y - rad if k < 2 else r.position.y + rad)
			for i in 6:
				o.append(ctr + Vector2.from_angle(PI / 2.0 * (float(k) + float(i) / 5.0)) * rad)
		return o

	func _draw() -> void:
		var r := Rect2(Vector2(4, 4), size - Vector2(8, 8))
		if tex:
			draw_texture_rect(tex, r, false, Color(1, 1, 1, 0.38) if dim else (Color(1.0, 0.62, 0.58) if red else Color.WHITE))
		var f := ThemeDB.fallback_font
		if cd_frac > 0.0:
			var c := r.get_center()
			var pts := PackedVector2Array([c])
			var steps := 24
			for i in steps + 1:
				var a := -PI / 2.0 + TAU * cd_frac * float(i) / float(steps)
				pts.append(c + Vector2(cos(a), sin(a)) * r.size.x)
			# corta o setor ao quadrado do ícone
			var clipped := Geometry2D.intersect_polygons(pts, _rounded(r.grow(-1.0), 7.0))
			for poly in clipped:
				draw_colored_polygon(poly, Color(0.25, 0.17, 0.36, 0.66))
			if cd_text != "":
				var w := f.get_string_size(cd_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
				draw_string_outline(f, Vector2(c.x - w / 2.0, c.y + 7), cd_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, 4, Theme_.SHADE)
				draw_string(f, Vector2(c.x - w / 2.0, c.y + 7), cd_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color.WHITE)
		if lock_text != "":
			var lw := f.get_string_size(lock_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
			draw_string_outline(f, Vector2((size.x - lw) / 2.0, size.y / 2.0 + 4), lock_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, 3, Theme_.SHADE)
			draw_string(f, Vector2((size.x - lw) / 2.0, size.y / 2.0 + 4), lock_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Theme_.LIGHT)
		draw_string_outline(f, Vector2(7, 19), key, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, 4, Theme_.SHADE)
		draw_string(f, Vector2(7, 19), key, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color("#fff0c0"))
		if corner != "":
			var cw := f.get_string_size(corner, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
			draw_string_outline(f, Vector2(size.x - cw - 6, size.y - 7), corner, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, 4, Theme_.SHADE)
			draw_string(f, Vector2(size.x - cw - 6, size.y - 7), corner, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color("#ffc0b0") if red else corner_color)

func _init(h) -> void:
	hud = h
	# a barra fica centrada embaixo (8 × 60 px), longe do chat no canto esquerdo
	var p: Control = hud.hotbar.get_parent()
	var w := (SLOT + 4.0) * float(hud.HOT_SLOTS) + 20.0
	p.offset_left = -w / 2.0  # centrada entre os orbes (D203)
	p.offset_right = p.offset_left
	for i in hud.hot_buttons.size():
		var btn: Button = hud.hot_buttons[i]
		var idx: int = i
		if hud.skill_tip:
			hud.skill_tip.attach(btn, func(): return str(_slot_skill.get(idx, "")), func(): return str(_slot_extra.get(idx, "")))
		btn.custom_minimum_size = Vector2(SLOT, SLOT)
		btn.autowrap_mode = TextServer.AUTOWRAP_OFF
		btn.clip_text = true  # o texto reserva do hud não alarga o quadrado
		for st in ["normal", "hover", "pressed", "disabled"]:
			btn.add_theme_stylebox_override(st, Theme_.item_slot_style(Theme_.BORDER, "common", st))
		var d := SlotDraw.new()
		d.name = "Slot"
		d.set_anchors_preset(Control.PRESET_FULL_RECT)
		d.mouse_filter = Control.MOUSE_FILTER_IGNORE
		btn.add_child(d)

## Chamada no fim de hud._refresh_hotbar(): troca o texto comprido pelo desenho.
func apply(acts: Array) -> void:
	var m = hud.main
	for i in acts.size():
		var a: Dictionary = acts[i]
		var b: Button = hud.hot_buttons[i]
		var d: SlotDraw = b.get_node_or_null("Slot")
		if d == null:
			continue
		b.text = ""
		d.key = str(i + 1)
		d.red = false
		d.cd_frac = 0.0
		d.cd_text = ""
		d.lock_text = ""
		if a["kind"] == "skill":
			var s: Dictionary = m.defs["skills"].get(a["id"], {})
			var rank := int(m.ch.get("skills", {}).get(a["id"], 0))
			var mp := int(s.get("mp", 0))  # o mesmo número que a barra antiga e a ficha mostravam
			d.tex = Glyphs.skill_texture(str(a["id"]), s) if not s.is_empty() else null
			d.dim = rank == 0
			d.corner = str(mp) if rank > 0 else ""
			d.corner_color = Color("#d6ecff")
			if rank == 0:
				d.lock_text = "nv %d" % int(s.get("unlockLevel", 1))
			var left: float = hud._cd_left(a["id"])
			if rank > 0 and left > 0.05:
				var tot := maxf(float(_cd_total.get(i, 0.0)), left)
				tot = maxf(tot, float(s.get("cooldownMs", 0)) / 1000.0) if left > 1.0 else tot
				_cd_total[i] = tot
				d.cd_frac = clampf(left / maxf(tot, 0.01), 0.0, 1.0)
				d.cd_text = ("%.1f" % left) if left < 3.0 else str(ceili(left))
			else:
				_cd_total.erase(i)
				d.red = rank > 0 and int(m.ch.get("mp", 0)) < mp
			b.modulate = Color.WHITE
			# a dica é o painel próprio (skill_tip.gd): sem a dica de texto do Godot
			_slot_skill[i] = str(a["id"]) if not s.is_empty() else ""
			var extra := "Tecla %d." % (i + 1)
			if rank == 0:
				extra = "Libera no nível %d." % int(s.get("unlockLevel", 1))
			elif d.red:
				extra = "Falta mana."
			_slot_extra[i] = extra
			if b.tooltip_text != "":
				b.tooltip_text = ""
		else:
			_slot_skill[i] = ""
			var count := 0
			for it in m.ch.get("items", []):
				if it["defId"] == a["id"] and it["loc"] == "bag":
					count += int(it["qty"])
			d.tex = Icons.texture(str(a["id"]))
			d.dim = count == 0
			d.corner = "x%d" % count
			d.corner_color = Theme_.LIGHT
			var nm := str(m.defs["items"].get(a["id"], {}).get("name", ""))
			var itip := "%s  (tecla %d)\nVocê tem %d. Compre mais na loja de tônicos." % [nm, i + 1, count]
			if b.tooltip_text != itip:
				b.tooltip_text = itip
		d.queue_redraw()

static func _secs(ms: int) -> String:
	var s := float(ms) / 1000.0
	return str(int(s)) if is_equal_approx(s, roundf(s)) else ("%.1f" % s).replace(".", ",")
