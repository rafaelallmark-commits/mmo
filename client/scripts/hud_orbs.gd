extends RefCounted
## HUD clássica (D203): orbes de vida (canto inferior esquerdo) e de mana (canto inferior direito) com líquido
## proporcional (shader canvas_item: nível com onda, sombreado de esfera e reflexo de vidro), moldura de metal escuro e o
## número embaixo (o texto inteiro na dica do mouse). Os valores vêm das barras antigas de hud.gd (hp_bar e mp_bar,
## fora da tela), que continuam sendo a fonte; aqui só se desenha.

const ORB := 118.0

const SHADER := """
shader_type canvas_item;
uniform float fill : hint_range(0.0, 1.0) = 1.0;
uniform vec4 liquid : source_color = vec4(0.75, 0.1, 0.08, 1.0);
uniform float t = 0.0;
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	if (r > 1.0) { discard; }
	float z = sqrt(max(0.0, 1.0 - r * r));
	// nível do líquido, de baixo para cima, com uma onda leve
	float lvl = 1.0 - 2.0 * fill + sin(p.x * 5.0 + t * 2.2) * 0.035 * step(0.01, fill) * step(fill, 0.99);
	vec3 col = vec3(0.035, 0.03, 0.03) * (0.6 + 0.4 * z);
	if (p.y > lvl) {
		vec3 deep = liquid.rgb * 0.35;
		vec3 lit = liquid.rgb * 1.25;
		col = mix(deep, lit, z * 0.8 + 0.2 * (1.0 - (p.y + 1.0) * 0.5));
		// redemoinho discreto no líquido
		col *= 1.0 + 0.06 * sin(p.x * 6.0 + p.y * 4.0 + t * 1.2);
		// linha clara na superfície
		col += vec3(0.35) * smoothstep(0.05, 0.0, abs(p.y - lvl)) * step(0.01, fill);
	}
	// reflexo de vidro no alto à esquerda e escurecido na borda
	float hl = smoothstep(0.30, 0.0, length((p - vec2(-0.30, -0.50)) * vec2(0.8, 1.6)));
	col += vec3(0.9) * hl * 0.35;
	// sombra de vidro no alto (o vazio fica com um leve tom do líquido)
	col += liquid.rgb * 0.08 * (1.0 - step(lvl, p.y));
	col *= mix(0.45, 1.0, smoothstep(1.0, 0.7, r));
	COLOR = vec4(col, 1.0);
}
"""

## Um orbe: fundo de vidro com líquido + aro de metal desenhado por cima + número embaixo.
class Orb extends Control:
	var mat: ShaderMaterial
	var label: Label
	var bar: ProgressBar
	var prefix := ""
	var _t := 0.0

	func setup(shader: Shader, col: Color, b: ProgressBar, pre: String) -> void:
		bar = b
		prefix = pre
		custom_minimum_size = Vector2(ORB, ORB + 20)
		size = custom_minimum_size
		mouse_filter = Control.MOUSE_FILTER_STOP
		var glass := ColorRect.new()
		glass.position = Vector2(6, 6)
		glass.size = Vector2(ORB - 12, ORB - 12)
		mat = ShaderMaterial.new()
		mat.shader = shader
		mat.set_shader_parameter("liquid", col)
		glass.material = mat
		glass.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(glass)
		label = Label.new()
		label.position = Vector2(-20, ORB - 2)
		label.size = Vector2(ORB + 40, 20)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.add_theme_font_size_override("font_size", 13)
		label.add_theme_color_override("font_color", Color("#f0e6d2"))
		label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.95))
		label.add_theme_constant_override("outline_size", 5)
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(label)

	func _process(delta: float) -> void:
		_t += delta
		if bar == null:
			return
		var mx := maxf(1.0, bar.max_value)
		mat.set_shader_parameter("fill", clampf(bar.value / mx, 0.0, 1.0))
		mat.set_shader_parameter("t", _t)
		var txt := "%d / %d" % [int(bar.value), int(bar.max_value)]
		if label.text != txt:
			label.text = txt
			tooltip_text = "%s %s" % [prefix, txt]
		queue_redraw()

	func _draw() -> void:
		var c := Vector2(ORB, ORB) / 2.0
		var r := ORB / 2.0
		# aro de metal escuro: borda grossa, fio âmbar por dentro e rebites
		draw_arc(c, r - 4.0, 0, TAU, 96, Color("#17130f"), 9.0, true)
		draw_arc(c, r - 0.5, 0, TAU, 96, Color("#55483a"), 2.0, true)
		draw_arc(c, r - 8.0, 0, TAU, 96, Color("#8a6a3a"), 1.5, true)
		for i in 6:
			var a := TAU * float(i) / 6.0 - PI / 2.0
			draw_circle(c + Vector2(cos(a), sin(a)) * (r - 4.0), 2.6, Color("#7a6650"))

static func make(shader: Shader, col: Color, b: ProgressBar, pre: String) -> Orb:
	var o := Orb.new()
	o.setup(shader, col, b, pre)
	return o

static func shader() -> Shader:
	var s := Shader.new()
	s.code = SHADER
	return s

## Moldura de pedra/metal escuro da barra central (atalhos + XP).
static func frame_style() -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = Color("#16120f", 0.92)
	s.border_color = Color("#4d4136")
	s.set_border_width_all(2)
	s.border_width_top = 3
	s.set_corner_radius_all(3)
	s.corner_radius_top_left = 10
	s.corner_radius_top_right = 10
	s.set_content_margin_all(6)
	s.content_margin_top = 7
	s.shadow_color = Color(0, 0, 0, 0.55)
	s.shadow_size = 6
	return s

## Painel compacto escuro (retrato, alvo, rastreador): fundo mais transparente, borda de metal.
static func plate_style(alpha := 0.7) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = Color("#14110e", alpha)
	s.border_color = Color("#4d4136")
	s.set_border_width_all(1)
	s.set_corner_radius_all(4)
	s.set_content_margin_all(6)
	return s
