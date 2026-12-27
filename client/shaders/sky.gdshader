// Céu pintado (D214): três faixas de cor em aguada, sol com halo largo e nuvens em cúmulos macios com a barriga lilás
// e a borda acesa do lado do sol, passando devagar.
shader_type sky;

uniform vec3 top_color : source_color = vec3(0.29, 0.60, 0.85);
uniform vec3 mid_color : source_color = vec3(0.56, 0.80, 0.90);
uniform vec3 horizon_color : source_color = vec3(0.99, 0.92, 0.80);
uniform vec3 ground_color : source_color = vec3(0.66, 0.79, 0.64);
uniform vec3 cloud_lit : source_color = vec3(1.0, 0.98, 0.94);
uniform vec3 cloud_shade : source_color = vec3(0.70, 0.72, 0.89);
uniform float cloud_cover = 0.5;
uniform vec3 sun_dir = vec3(0.45, 0.74, 0.5);

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x), u.y);
}
// tufos redondos: 1 - |ruído| dobrado dá barrigas de cúmulo em vez de fumaça
float tufo(vec2 p) {
	float v = 0.0;
	float a = 0.55;
	for (int i = 0; i < 4; i++) {
		v += a * (1.0 - abs(vnoise(p) * 2.0 - 1.0));
		p = mat2(vec2(1.6, 1.2), vec2(-1.2, 1.6)) * p + 5.3;
		a *= 0.42;
	}
	return v;
}
float nuvem(vec2 p) {
	return vnoise(p * 0.55 + 2.0) * 0.62 + tufo(p * 1.1) * 0.38;
}

void sky() {
	vec3 d = EYEDIR;
	float up = d.y;
	float ond = (vnoise(d.xz * 3.0 + d.y * 6.0) - 0.5) * 0.06;
	vec3 col = mix(horizon_color, mid_color, smoothstep(0.0, 0.24, up + ond));
	col = mix(col, top_color, smoothstep(0.18, 0.75, up + ond));
	col = mix(col, ground_color, smoothstep(0.0, -0.12, up));
	vec3 sd = LIGHT0_ENABLED ? LIGHT0_DIRECTION : normalize(sun_dir);
	float sdot = max(dot(d, sd), 0.0);
	col += vec3(1.0, 0.84, 0.58) * (pow(sdot, 6.0) * 0.14 + pow(sdot, 40.0) * 0.28) + vec3(1.0, 0.96, 0.86) * smoothstep(0.9975, 0.9992, sdot);
	if (up > 0.015) {
		vec2 uv = d.xz / (up + 0.18) * 1.15 + vec2(TIME * 0.005, TIME * 0.0016);
		float n = nuvem(uv);
		float lim = 1.0 - cloud_cover * 0.62;
		float c = smoothstep(lim, lim + 0.10, n);
		float n2 = nuvem(uv + normalize(sd.xz + 0.001) * 0.16);
		float acesa = smoothstep(-0.05, 0.09, n - n2);
		float miolo = smoothstep(lim + 0.02, lim + 0.22, n);
		vec3 cc = mix(cloud_shade, cloud_lit, clamp(acesa * 0.75 + (1.0 - miolo) * 0.45, 0.0, 1.0));
		cc = mix(cc, horizon_color, (1.0 - smoothstep(0.0, 0.3, up)) * 0.5);
		col = mix(col, cc, c * smoothstep(0.015, 0.14, up) * 0.94);
	}
	COLOR = col;
}
