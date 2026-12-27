extends RefCounted
## Orbes de vida (canto inferior esquerdo) e de mana (canto inferior direito), a esfera de vidro pintada (itsmars, CC0) com o
## líquido na proporção certa, num aro de ouro também pintado, e o número numa plaquinha de papel embaixo. O shader só recorta
## o nível do líquido e tinge a pintura. Os valores vêm das barras antigas de hud.gd (hp_bar e mp_bar, fora da tela), que
## continuam sendo a fonte.

const Theme_ = preload("res://scripts/ui_theme.gd")

const ORB := 124.0
const PAD_X := 12.0
const PAD_TOP := 8.0
const PAD_BOT := 28.0
const FW := ORB + PAD_X * 2.0          # largura total do orbe com a moldura
const FH := ORB + PAD_TOP + PAD_BOT    # altura total

## Líquido: a esfera pintada tingida, cortada no nível (com onda e menisco); fumaça pintada rolando devagar por dentro; por cima,
## a sombra e os reflexos do vidro pintados. A beirada escurece e o fundo acende, para a esfera ter volume (D219). `low` pulsa vermelho (vida abaixo de 25 %).
const SHADER := """
shader_type canvas_item;
uniform sampler2D orb : source_color;
uniform sampler2D smoke : source_color, repeat_enable;
uniform sampler2D gloss : source_color;
uniform sampler2D shade : source_color;
uniform float fill : hint_range(0.0, 1.0) = 1.0;
uniform vec4 liquid : source_color = vec4(0.85, 0.28, 0.23, 1.0);
uniform float t = 0.0;
uniform float low = 0.0;
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float f = clamp(fill, 0.0, 1.0);
	float live = step(0.01, f) * step(f, 0.995);
	float lvl = 1.0 - 2.0 * f + (sin(p.x * 5.0 + t * 2.2) * 0.025 + sin(p.x * 9.0 - t * 3.1) * 0.01) * live;
	float wall = sqrt(max(0.0, 1.0 - lvl * lvl));
	lvl -= 0.06 * pow(clamp(abs(p.x) / max(wall, 0.05), 0.0, 1.0), 6.0) * live;
	float lum = texture(orb, UV).r;
	float bulge = sqrt(max(0.0, 1.0 - r * r));   // 1 no meio, 0 na beirada: a esfera tem fundo
	// duas camadas de fumaça pintada rolando em sentidos opostos, curvadas pela esfera
	vec2 sp = p / (1.35 + 0.65 * bulge);
	float s1 = texture(smoke, sp * 0.42 + vec2(0.5 + t * 0.012, 0.3 + t * 0.024)).r;
	float s2 = texture(smoke, sp * 0.30 + vec2(0.1 - t * 0.017, 0.7 + t * 0.011)).r;
	float swirl = smoothstep(0.35, 1.05, s1 + s2 * 0.6);
	vec3 deep = liquid.rgb * vec3(0.30, 0.22, 0.42) + vec3(0.03, 0.0, 0.06);
	vec3 pale = mix(liquid.rgb, vec3(1.0, 0.95, 0.80), 0.6);
	vec3 lq = mix(deep, liquid.rgb, smoothstep(0.0, 0.85, bulge * 0.75 + lum * 0.35) * 0.8);
	lq = mix(lq, liquid.rgb * 1.12, swirl * 0.8 * bulge);
	lq = mix(lq, pale, smoothstep(0.55, 1.15, s1 + s2 * 0.55) * 0.5 * bulge);
	// luz que atravessa o vidro e acende o fundo, do lado oposto ao reflexo
	float glowb = smoothstep(0.75, 0.0, length(p - vec2(-0.30, 0.52)));
	lq += liquid.rgb * vec3(1.0, 0.85, 0.75) * glowb * 0.35;
	// bolhinhas do desenho original
	lq += vec3(1.0, 0.95, 0.9) * smoothstep(0.03, 0.12, lum - textureLod(orb, UV + vec2(0.012, 0.014), 0.0).r) * 0.35 * bulge;
	float d0 = p.y - lvl;
	lq = mix(lq, pale, smoothstep(0.06, 0.0, abs(d0 - 0.03)) * 0.85 * live);
	// parte vazia: vidro escuro violeta com um resto de brilho
	vec3 bg = mix(vec3(0.17, 0.12, 0.25), vec3(0.50, 0.43, 0.58), smoothstep(0.1, 0.95, lum * bulge));
	float inl = smoothstep(-0.012, 0.012, d0);
	vec3 col = mix(bg, lq, inl);
	vec4 sh = texture(shade, UV);
	col = mix(col, col * vec3(0.55, 0.42, 0.66), sh.a * 0.6);
	col *= mix(vec3(0.42, 0.32, 0.55), vec3(1.0), smoothstep(0.0, 0.42, bulge));
	// vidro: fio de luz na beirada de cima, janela pintada e os reflexos da pintura original
	float rim = smoothstep(0.80, 0.93, r) * smoothstep(1.0, 0.94, r);
	col += vec3(1.0, 0.92, 0.78) * rim * smoothstep(0.1, -0.9, p.y - p.x * 0.35) * 0.55;
	vec2 w = vec2(p.x * 0.80 + p.y * 0.60, -p.x * 0.60 + p.y * 0.80) - vec2(-0.72, 0.02);
	float win = smoothstep(1.0, 0.55, length(w / vec2(0.17, 0.42)));
	col = mix(col, vec3(1.0, 0.97, 0.90), win * 0.34);
	vec4 g = texture(gloss, UV);
	col = mix(col, vec3(1.0, 0.98, 0.93), clamp(g.a * g.r * 1.25, 0.0, 1.0));
	col = mix(col, vec3(0.93, 0.25, 0.18), low * 0.45);
	COLOR = vec4(col, smoothstep(1.0, 0.97, r) * mix(0.93, 1.0, inl));
}
"""

class Orb extends Control:
	var mat: ShaderMaterial
	var label: Label
	var ring: TextureRect
	var bar: ProgressBar
	var prefix := ""
	var pulse_low := false   # só a vida pulsa vermelho abaixo de 25 %
	var _t := 0.0

	func setup(shader: Shader, col: Color, b: ProgressBar, pre: String) -> void:
		bar = b
		prefix = pre
		pulse_low = pre == "Vida"
		custom_minimum_size = Vector2(FW, FH)
		size = custom_minimum_size
		mouse_filter = Control.MOUSE_FILTER_STOP
		# berço trançado de ouro atrás da esfera (a mesma arte da esfera, itsmars)
		var cradle := _piece("berco", Vector2(PAD_X - 4.5, PAD_TOP + ORB - 60.5), Vector2(ORB + 9.0, 67.0))
		add_child(cradle)
		var glass := ColorRect.new()
		glass.position = Vector2(PAD_X + 6.0, PAD_TOP + 6.0)
		glass.size = Vector2(ORB - 12.0, ORB - 12.0)
		mat = ShaderMaterial.new()
		mat.shader = shader
		mat.set_shader_parameter("liquid", col)
		mat.set_shader_parameter("orb", Theme_.image("esfera_fill"))
		mat.set_shader_parameter("smoke", Theme_.image("esfera_fumaca"))
		mat.set_shader_parameter("gloss", Theme_.image("esfera_highlight"))
		mat.set_shader_parameter("shade", Theme_.image("esfera_shadow"))
		glass.material = mat
		glass.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(glass)
		ring = TextureRect.new()
		ring.texture = Theme_.image("aro")
		ring.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ring.position = Vector2(PAD_X, PAD_TOP)
		ring.size = Vector2(ORB, ORB)
		ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(ring)
		var tag := PanelContainer.new()
		tag.add_theme_stylebox_override("panel", Theme_.tag_style())
		tag.position = Vector2(FW / 2.0 - 52.0, PAD_TOP + ORB - 9.0)
		tag.size = Vector2(104, 26)
		tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(tag)
		label = Label.new()
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		label.add_theme_font_size_override("font_size", 14)
		label.add_theme_color_override("font_color", Theme_.TEXT)
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tag.add_child(label)

	func _piece(img: String, pos: Vector2, dim: Vector2) -> TextureRect:
		var p := TextureRect.new()
		p.texture = Theme_.image(img)
		p.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		p.position = pos
		p.size = dim
		p.mouse_filter = Control.MOUSE_FILTER_IGNORE
		return p

	func _process(delta: float) -> void:
		_t += delta
		if bar == null:
			return
		var mx := maxf(1.0, bar.max_value)
		var f := clampf(bar.value / mx, 0.0, 1.0)
		var low := 0.0
		if pulse_low and f < 0.25 and bar.max_value > 0.0:
			low = (0.55 + 0.45 * sin(_t * 5.5)) * (0.55 + 0.45 * (0.25 - f) / 0.25)
		mat.set_shader_parameter("fill", f)
		mat.set_shader_parameter("t", _t)
		mat.set_shader_parameter("low", low)
		ring.modulate = Color.WHITE.lerp(Color(1.0, 0.55, 0.45), low)
		var txt := "%d / %d" % [int(bar.value), int(bar.max_value)]
		if label.text != txt:
			label.text = txt
			tooltip_text = "%s %s" % [prefix, txt]
		label.add_theme_color_override("font_color", Theme_.RED if low > 0.0 else Theme_.TEXT)

static func make(shader: Shader, col: Color, b: ProgressBar, pre: String) -> Orb:
	var o := Orb.new()
	o.setup(shader, col, b, pre)
	return o

static func shader() -> Shader:
	var s := Shader.new()
	s.code = SHADER
	return s

## Barra central (habilidades e XP): plaquinha de pergaminho; o enfeite pintado do alto vem de `bar_frame`.
static func frame_style() -> StyleBox:
	return Theme_.plate(1.0, 7)

## Enfeite de losangos sobre a borda de cima da barra central, acompanhando o painel `target`.
class BarFrame extends TextureRect:
	var target: Control
	func _init(t: Control) -> void:
		target = t
		texture = Theme_.image("enfeite_centro")
		expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		size = Vector2(120, 30)
	func _process(_d: float) -> void:
		if target == null or not is_instance_valid(target):
			return
		visible = target.is_visible_in_tree()
		position = target.position + Vector2(target.size.x / 2.0 - size.x / 2.0, -size.y * 0.5 - 5.0)

static func bar_frame(target: Control) -> Control:
	return BarFrame.new(target)

## Painel compacto (retrato, alvo, rastreador): plaquinha de papel.
static func plate_style(alpha := 0.9) -> StyleBox:
	return Theme_.plate(alpha, 7)
