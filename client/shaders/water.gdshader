// Água estilizada (D199): ondas por ruído que se movem, reflexo falso do céu pelo ângulo de visão
// (fresnel: rasante reflete, de cima mostra o fundo), brilho do sol em faixas, espuma na margem que
// recua e avança e cor mais funda no centro. Sem textura de tela nem de profundidade (compatibility).
shader_type spatial;
render_mode unshaded;

global uniform vec3 sun_direction;
global uniform vec4 sun_color;

uniform vec4 deep : source_color = vec4(0.14, 0.33, 0.40, 1.0);
uniform vec4 shallow : source_color = vec4(0.30, 0.55, 0.56, 1.0);
uniform vec4 foam : source_color = vec4(0.92, 0.96, 0.94, 1.0);
uniform vec4 sky_reflect : source_color = vec4(0.70, 0.82, 0.88, 1.0);
uniform vec2 size = vec2(10.0, 10.0);

varying vec3 wpos;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x), u.y);
}
float waves(vec2 p, float t) {
	return vnoise(p * 0.55 + vec2(t * 0.25, t * 0.12)) * 0.6 + vnoise(p * 1.3 - vec2(t * 0.18, -t * 0.3)) * 0.4;
}

void vertex() {
	VERTEX.y += sin(TIME * 1.2 + VERTEX.x * 0.8) * 0.03 + cos(TIME * 0.9 + VERTEX.z * 0.6) * 0.03;
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = UV * size;
	vec2 edge = min(p, size - p);
	float e = min(edge.x, edge.y);
	vec3 c = mix(shallow.rgb, deep.rgb, smoothstep(0.0, 4.5, e));
	// normal perturbada pelas ondas (diferenças finitas do ruído)
	float h0 = waves(wpos.xz, TIME);
	float hx = waves(wpos.xz + vec2(0.15, 0.0), TIME);
	float hz = waves(wpos.xz + vec2(0.0, 0.15), TIME);
	vec3 n = normalize(vec3((h0 - hx) * 2.2, 1.0, (h0 - hz) * 2.2));
	vec3 v = normalize(CAMERA_POSITION_WORLD - wpos);
	// reflexo falso do céu: mais forte no ângulo rasante, em faixas (cel)
	float fres = pow(1.0 - clamp(dot(n, v), 0.0, 1.0), 3.0);
	fres = smoothstep(0.08, 0.5, fres);
	vec3 sky = mix(sky_reflect.rgb, sun_color.rgb, 0.25);
	c = mix(c, sky, fres * 0.55 + 0.08);
	// cristas claras das ondas
	c = mix(c, shallow.rgb * 1.3, smoothstep(0.66, 0.72, h0) * 0.35);
	// brilho do sol: reflexo da direção do sol, cortado em degrau
	vec3 r = reflect(-v, n);
	float glint = pow(clamp(dot(r, normalize(sun_direction)), 0.0, 1.0), 90.0);
	c += sun_color.rgb * smoothstep(0.35, 0.5, glint) * 0.7;
	// espuma: faixa na margem que respira e uma segunda linha mais fina mais para dentro
	float wob = vnoise(wpos.xz * 1.4 + TIME * 0.3) * 0.35;
	float f1 = 1.0 - smoothstep(0.25, 0.55, e - wob * 0.6 + 0.12 * sin(TIME * 1.4 + p.x * 0.5 + p.y * 0.4));
	float ring = fract(e * 0.6 - TIME * 0.18);
	float f2 = smoothstep(0.86, 0.93, ring) * (1.0 - smoothstep(0.8, 2.6, e)) * step(0.45, vnoise(wpos.xz * 2.0 + TIME * 0.2));
	c = mix(c, foam.rgb, clamp(f1 + f2 * 0.7, 0.0, 1.0));
	ALBEDO = c;
}
