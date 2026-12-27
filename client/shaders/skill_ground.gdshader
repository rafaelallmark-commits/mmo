// Marcas no chão das habilidades (skill_fx.gd), num plano 2x2 (UV de 0 a 1, centro no meio). Os desenhos são texturas
// de assets/fx/ (Kenney Particle Pack, CC0); o shader gira, abre, recorta e colore:
// mode 0 = círculo de conjuração (tex = símbolo, tex2 = aro macio, girando em sentidos opostos), mode 1 = resíduo no
// chão (tex = estouro/brasa que some aos poucos), mode 2 = onda de choque (tex = aro que cresce até "progress",
// desfiado pela fumaça), mode 3 = faixa reta (tex = pincelada, UV.y ao longo, revelada até "progress").
// "half_angle" recorta um leque à frente (+Z local) para os golpes em cone.
shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;

uniform sampler2D tex : filter_linear_mipmap, repeat_disable, hint_default_black;
uniform sampler2D tex2 : filter_linear_mipmap, repeat_disable, hint_default_black;
uniform sampler2D grain : filter_linear_mipmap, repeat_enable, hint_default_white;
uniform vec4 tint : source_color = vec4(1.0, 0.5, 0.2, 1.0);
uniform vec4 tint2 : source_color = vec4(1.0, 0.9, 0.7, 1.0);
uniform vec4 edge : source_color = vec4(0.5, 0.25, 0.4, 1.0);
uniform int mode = 0;
uniform float progress = 1.0;
uniform float fade = 1.0;
uniform float seed = 0.0;
uniform float half_angle = 3.2;
uniform float spin = 1.0;
uniform float glow = 1.0; // > 1 no escuro

float at(sampler2D t, vec2 p) {
	// fora do desenho não há nada (as texturas não se repetem)
	vec2 q = p * 0.5 + 0.5;
	vec2 in_box = step(vec2(0.0), q) * step(q, vec2(1.0));
	return texture(t, q).r * in_box.x * in_box.y;
}

vec2 rot(vec2 p, float a) {
	return vec2(p.x * cos(a) - p.y * sin(a), p.x * sin(a) + p.y * cos(a));
}

void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float r = length(p);
	float ang = atan(p.x, p.y);
	float n = texture(grain, p * 0.31 + seed).r;
	float cut = 1.0;
	if (half_angle < 3.14159) {
		cut = 1.0 - smoothstep(half_angle - 0.22, half_angle, abs(ang) + (n - 0.5) * 0.12);
	}
	// marcas largas (metros): menos carregadas, para o chão e os personagens continuarem à vista
	float big = smoothstep(1.6, 4.0, length(MODEL_MATRIX[0].xyz));
	float v = 0.0;
	if (mode == 0) {
		float pr = max(progress, 0.01);
		float sym = at(tex, rot(p / pr, TIME * spin * 0.5 + seed));
		float ring = at(tex2, rot(p / pr * 1.02, -TIME * spin * 0.3));
		v = max(sym * 1.25, ring * 0.7);
	} else if (mode == 1) {
		float pr = max(progress, 0.01);
		float mark = at(tex, rot(p / pr, seed));
		// área grande: o desenho ganha corpo da fumaça para não virar um borrão esticado
		float wash = smoothstep(1.0, 0.35, r / pr) * smoothstep(0.35, 0.75, n) * 0.55;
		mark *= mix(1.0, 0.42 + 0.3 * r, big);
		v = max(mark, wash * mix(1.0, 0.7, big)) * smoothstep(1.0 - fade - 0.05, 1.0 - fade + 0.35, n * 0.8 + 0.25);
	} else if (mode == 2) {
		float pr = max(progress, 0.01);
		v = at(tex, rot(p / pr, seed)) * mix(0.55, 1.2, n);
		v *= smoothstep(1.0 - fade - 0.1, 1.0 - fade + 0.3, n + 0.15);
	} else {
		float along = UV.y;
		float reveal = 1.0 - smoothstep(progress - 0.1, progress, along);
		float s = texture(tex, vec2(0.5 + (UV.x - 0.5) * 0.42, clamp(1.0 - along / max(progress, 0.05), 0.02, 0.98))).r;
		float gr = texture(grain, vec2(UV.x * 0.5 + seed, along * 0.45 + seed)).r;
		float w = 1.0 - smoothstep(0.35, 1.0, abs(UV.x * 2.0 - 1.0) + (gr - 0.5) * 0.7);
		v = max(s, w * 0.55) * mix(0.6, 1.25, gr) * reveal * smoothstep(0.0, 0.1, along);
		cut = 1.0;
	}
	vec3 col = mix(edge.rgb, tint.rgb, smoothstep(0.06, 0.32, v));
	float hot = smoothstep(0.55, 0.95, v);
	hot *= mix(1.0, 0.45, big);
	col = mix(col, tint2.rgb, hot);
	ALBEDO = col * mix(1.0, glow, hot);
	ALPHA = clamp(v * 1.2, 0.0, mix(0.95, 0.72, big)) * fade * cut;
}
