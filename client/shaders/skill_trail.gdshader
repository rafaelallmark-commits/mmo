// Rastro de golpe das habilidades (D198, skill_fx.gd): fita em arco ou reta com UV.x ao longo (0 = cauda, 1 = ponta)
// e UV.y de través. A ponta avança com "head", a cauda some em "tail_len"; "dissolve" come a fita com ruído e
// deixa a borda do recorte mais quente. Cor cheia misturada (núcleo claro, borda saturada), sem sombra e sem textura (compatível com gl_compatibility).
shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec4 tint : source_color = vec4(1.0, 0.6, 0.2, 1.0);
uniform vec4 core : source_color = vec4(1.0, 0.95, 0.85, 1.0);
uniform float head = 1.0;
uniform float tail_len = 0.7;
uniform float dissolve = 0.0;
uniform float seed = 0.0;
uniform float energy = 1.0;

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

void fragment() {
	float x = UV.x;
	float y = UV.y * 2.0 - 1.0;
	float along = clamp((x - (head - tail_len)) / max(tail_len, 0.001), 0.0, 1.0);
	along *= step(x, head);
	float across = 1.0 - abs(y);
	float d = vnoise(vec2(x * 11.0 + seed, y * 2.5 + TIME * 4.0)) * 0.65 + vnoise(vec2(x * 27.0 - seed, y * 6.0)) * 0.35;
	if (d < dissolve) {
		discard;
	}
	float edge = smoothstep(dissolve, dissolve + 0.14, d);
	float hot = pow(across, 5.0) * along;
	float a = pow(along, 1.4) * smoothstep(0.0, 0.55, across);
	vec3 col = mix(tint.rgb, core.rgb, clamp(hot * 1.4, 0.0, 1.0));
	col += tint.rgb * (1.0 - edge) * 1.6 * step(0.001, dissolve);
	float lum = dot(col, vec3(0.299, 0.587, 0.114));
	col = mix(vec3(lum), col, 1.3);
	ALBEDO = clamp(col * energy, 0.0, 1.8);
	ALPHA = clamp(a * 1.25 * mix(1.0, edge, step(0.001, dissolve)), 0.0, 1.0);
}
