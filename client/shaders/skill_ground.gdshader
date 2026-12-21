// Marcas no chão das habilidades (D198, skill_fx.gd), num plano 2x2 (UV de 0 a 1, centro no meio):
// mode 0 = círculo de conjuração (dois anéis, risquinhos e o polígono girando), mode 1 = decalque de rachaduras
// ou brasa com ruído (o resíduo que fica), mode 2 = anel de choque (raio em "progress", borda quebrada pelo ruído),
// mode 3 = faixa reta com fenda no meio (UV.y ao longo, revelada até "progress").
// "half_angle" recorta um leque à frente (+Z local) para os golpes em cone. Mistura com cor cheia (não somada: no chão claro do dia a cor da classe não estoura em branco), sem textura.
shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec4 tint : source_color = vec4(1.0, 0.5, 0.2, 1.0);
uniform vec4 tint2 : source_color = vec4(1.0, 0.9, 0.7, 1.0);
uniform int mode = 0;
uniform float progress = 1.0;
uniform float fade = 1.0;
uniform float seed = 0.0;
uniform float spokes = 6.0;
uniform float half_angle = 3.2;
uniform float width = 0.08;
uniform float spin = 1.0;
uniform float glow = 1.0; // > 1 no escuro (D212): sem soma de luz, o núcleo passa de 1 para ainda brilhar

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash(i);
	float b = hash(i + vec2(1.0, 0.0));
	float c = hash(i + vec2(0.0, 1.0));
	float d = hash(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}
float fbm(vec2 p) {
	float v = vnoise(p) * 0.55;
	v += vnoise(p * 2.1 + 3.7) * 0.3;
	v += vnoise(p * 4.3 - 1.3) * 0.15;
	return v;
}

void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float r = length(p);
	float ang = atan(p.x, p.y);
	float amask = 1.0 - smoothstep(half_angle - 0.06, half_angle, abs(ang));
	float a = 0.0;
	vec3 col = tint.rgb;
	if (mode == 0) {
		float rot = ang + TIME * spin;
		float pr = max(progress, 0.001);
		float ring1 = smoothstep(width, 0.0, abs(r - 0.92 * pr));
		float ring2 = smoothstep(width * 0.6, 0.0, abs(r - 0.74 * pr));
		float ticks = step(0.7, fract(rot * spokes * 4.0 / 6.2832)) * step(0.76 * pr, r) * step(r, 0.9 * pr);
		float seg = 6.2832 / spokes;
		float la = mod(rot, seg) - seg * 0.5;
		float poly = smoothstep(width * 0.7, 0.0, abs(r * cos(la) - 0.6 * pr)) * step(r, 0.74 * pr);
		a = ring1 + ring2 * 0.8 + ticks * 0.7 + poly * 0.8 + smoothstep(0.7 * pr, 0.0, r) * 0.18;
		col = mix(tint.rgb, tint2.rgb, clamp(ring1 + poly * 0.5, 0.0, 1.0));
	} else if (mode == 1) {
		float n = fbm(p * 3.2 + seed);
		float cr = smoothstep(0.05, 0.0, abs(n - 0.5));
		float inside = 1.0 - smoothstep(progress * 0.8, progress, r);
		float glow0 = 1.0 - smoothstep(0.0, max(progress, 0.01), r);
		// só as linhas da rachadura e uma borda; o miolo quase limpo (área grande não cobre a tela)
		float rim = smoothstep(0.12, 0.0, abs(r - progress * 0.92));
		a = inside * (cr * 1.2 + rim * 0.45 + glow0 * glow0 * 0.1 + n * 0.04);
		col = mix(tint.rgb, tint2.rgb, cr);
	} else if (mode == 2) {
		float n = vnoise(vec2(ang * 3.0 + seed, TIME * 2.0 + seed));
		float w = width * (0.5 + n);
		float band = smoothstep(w, 0.0, abs(r - progress));
		a = band * (0.6 + 0.7 * n) + (1.0 - smoothstep(0.0, max(progress, 0.01), r)) * 0.04;
		col = mix(tint.rgb, tint2.rgb, smoothstep(w * 0.6, 0.0, abs(r - progress)));
	} else {
		float along = UV.y;
		float wob = (vnoise(vec2(along * 12.0 + seed, seed)) - 0.5) * 0.7;
		float xx = UV.x * 2.0 - 1.0;
		float crack = smoothstep(0.14, 0.0, abs(xx - wob));
		float body = (1.0 - abs(xx)) * 0.28 * (0.6 + vnoise(vec2(along * 30.0, xx * 3.0 + seed)) * 0.8);
		float reveal = 1.0 - smoothstep(progress - 0.04, progress, along);
		a = reveal * (crack * 1.3 + body) * smoothstep(0.0, 0.06, along);
		col = mix(tint.rgb, tint2.rgb, crack);
		amask = 1.0;
		r = 0.0;
	}
	// cor saturada e um pouco acima de 1 no núcleo claro: lê como luz sem lavar o chão
	float lum = dot(col, vec3(0.299, 0.587, 0.114));
	col = mix(vec3(lum), col, 1.6) * 1.1 * glow;
	ALBEDO = clamp(col, 0.0, 2.2);
	ALPHA = clamp(a * fade * amask * step(r, 1.0) * 0.9, 0.0, 1.0);
}
