// Marcas no chão das habilidades (skill_fx.gd), num plano 2x2 (UV de 0 a 1, centro no meio). Os desenhos são texturas
// de assets/fx/ (Kenney Particle Pack, CC0); o shader gira, abre, recorta e colore:
// mode 0 = círculo de conjuração (tex = símbolo, tex2 = aro macio, girando em sentidos opostos), mode 1 = resíduo no
// chão (tex = estouro/brasa que some aos poucos), mode 2 = onda de choque (tex = aro que cresce até "progress",
// desfiado pela fumaça), mode 3 = faixa reta (tex = pincelada, UV.y ao longo, revelada até "progress").
// mode 4 = área grande (raio de metros): corpo pintado ralo (tex2), borda de pincelada com largura em metros e o círculo
// de runas da classe (tex), cada um girando no seu ritmo; o miolo fica quase limpo, para não esconder ninguém.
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
uniform float rune = 0.8;  // força do círculo de runas (mode 4)
uniform float hollow = 0.55; // quanto o miolo da área fica limpo (mode 4)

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
	float meters = length(MODEL_MATRIX[0].xyz);
	// cerdas do pincel ao longo da volta: a fumaça lida em volta do círculo, esticada no sentido do traço
	float turn = ang / 6.28318;
	float bristle = texture(grain, vec2(turn * max(2.0, floor(meters)) + seed, r * meters * 0.45)).r;
	if (mode == 4) {
		float pr = max(progress, 0.01);
		float q = r / pr;
		float wob = (bristle - 0.45) * 0.34;
		float in_rim = (0.93 - q) * meters * pr;   // metros para dentro da borda
		float brush = smoothstep(-0.05, 0.05, in_rim + wob * 0.5) * (1.0 - smoothstep(0.16, 0.42, in_rim + wob));
		float halo = smoothstep(-0.02, 0.1, in_rim) * exp(-max(in_rim, 0.0) * 0.9) * smoothstep(0.25, 0.7, bristle);
		float mass = max(at(tex2, rot(p / pr, seed + TIME * spin * 0.12)), at(tex2, rot(p / pr * 1.7, -seed)) * 0.8);
		mass = smoothstep(0.2, 0.85, mass * mix(0.6, 1.3, n)) * mix(1.0, smoothstep(0.1, 0.95, q), hollow) * smoothstep(-0.02, 0.2, in_rim);
		float sym = at(tex, rot(p / pr * 1.16, seed + TIME * spin * 0.35)) * rune * mix(0.85, 1.15, n);
		float side = 0.0;
		if (half_angle < 3.14159) {
			// os dois lados do leque ganham a mesma pincelada
			float dist = (half_angle - abs(ang)) * r * meters;
			side = smoothstep(-0.05, 0.05, dist) * (1.0 - smoothstep(0.08, 0.3, dist + (n - 0.5) * 0.4)) * step(q, 0.95) * smoothstep(0.05, 0.3, q);
			cut = smoothstep(-0.06, 0.04, dist);
		}
		float line = max(brush, side);
		float eat = smoothstep(1.0 - fade - 0.12, 1.0 - fade + 0.22, bristle * 0.55 + n * 0.45 + 0.08);
		float shade = max(mass * 0.8, halo * 0.65);
		vec3 paint = mix(edge.rgb, tint.rgb, smoothstep(0.12, 0.5, shade));
		paint = mix(paint, tint.rgb, clamp(line * 1.2, 0.0, 1.0));
		float light = max(smoothstep(0.35, 0.8, sym), smoothstep(0.5, 1.0, line) * smoothstep(0.42, 0.68, bristle));
		paint = mix(paint, tint2.rgb, light);
		ALBEDO = paint * mix(1.0, glow * 1.12, light);
		ALPHA = clamp(max(max(line * 0.92, sym * 0.85), shade), 0.0, 0.94) * eat * cut * smoothstep(0.0, 0.12, fade);
	} else {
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
		// a largura do aro é em metros: numa área grande ele continua uma pincelada, não uma faixa chapada
		float band = max(meters * pr / 2.2, 1.0);
		float q = 1.0 - (1.0 - r / pr) * band;
		v = at(tex, vec2(sin(ang), cos(ang)) * q) * step(0.0, q) * mix(0.35, 1.35, bristle);
		v *= smoothstep(1.0 - fade - 0.1, 1.0 - fade + 0.3, n + 0.15);
	} else {
		float along = UV.y;
		float reveal = 1.0 - smoothstep(progress - 0.1, progress, along);
		float s = texture(tex, vec2(0.5 + (UV.x - 0.5) * 0.42, clamp(1.0 - along / max(progress, 0.05), 0.02, 0.98))).r;
		float gr = texture(grain, vec2(UV.x * 0.5 + seed, along * 0.45 + seed)).r;
		float half_w = length(MODEL_MATRIX[0].xyz);
		float side = (1.0 - abs(UV.x * 2.0 - 1.0)) * half_w;   // metros até a beirada
		float hair = texture(grain, vec2(UV.x * 1.3 + seed, along * 0.35 + seed)).r;
		float rough = texture(grain, vec2(UV.x * 0.3 + seed * 1.7, along * 1.6)).r;
		float hem = smoothstep(0.02, 0.1, side - rough * 0.34);
		float lip = hem * (1.0 - smoothstep(0.06, 0.26, side - rough * 0.34));
		float ends = smoothstep(0.0, 0.08, along) * (1.0 - smoothstep(0.86, 1.0, along + (rough - 0.5) * 0.2));
		// miolo ralo e riscado no sentido do golpe, beirada pintada mais forte
		v = max(max(s, lip * 0.6), hem * smoothstep(0.3, 0.8, hair) * 0.42) * mix(0.6, 1.2, gr) * reveal * ends;
		v *= smoothstep(1.0 - fade - 0.1, 1.0 - fade + 0.3, hair * 0.6 + gr * 0.4 + 0.12);
		cut = 1.0;
	}
	vec3 col = mix(edge.rgb, tint.rgb, smoothstep(0.06, 0.32, v));
	float hot = smoothstep(0.55, 0.95, v);
	hot *= mix(1.0, 0.45, big);
	col = mix(col, tint2.rgb, hot);
	ALBEDO = col * mix(1.0, glow, hot);
	ALPHA = clamp(v * 1.2, 0.0, mix(0.95, 0.72, big)) * fade * cut;
	}
}
