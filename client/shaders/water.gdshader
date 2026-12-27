// Água pintada (D214): o desenho das ondulações é uma textura pintada à mão que desliza em duas camadas; a cor vai do
// raso claro ao fundo pela profundidade real (textura de profundidade), com espuma onde encosta na margem e em pedras.
shader_type spatial;
render_mode unshaded, depth_draw_always;

global uniform vec3 sun_direction;
global uniform vec4 sun_color;

uniform vec4 deep : source_color = vec4(0.08, 0.36, 0.50, 1.0);
uniform vec4 shallow : source_color = vec4(0.38, 0.76, 0.74, 1.0);
uniform vec4 foam : source_color = vec4(0.96, 0.99, 0.95, 1.0);
uniform vec4 sky_reflect : source_color = vec4(0.74, 0.88, 0.94, 1.0);
uniform float brilho = 0.0;   // água que tem luz própria (Galerias)
uniform vec2 size = vec2(10.0, 10.0);
uniform sampler2D tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D prof : hint_depth_texture, filter_nearest, repeat_disable;

varying vec3 wpos;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x), u.y);
}
float lum(vec3 c) { return dot(c, vec3(0.3, 0.59, 0.11)); }

void vertex() {
	VERTEX.y += sin(TIME * 1.1 + VERTEX.x * 0.7) * 0.02 + cos(TIME * 0.8 + VERTEX.z * 0.6) * 0.02;
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	// distância até o fundo, medida na vertical
	float z = texture(prof, SCREEN_UV).x;
	vec4 v = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, z, 1.0);
	vec3 fundo = (INV_VIEW_MATRIX * vec4(v.xyz / v.w, 1.0)).xyz;
	float h = clamp(wpos.y - fundo.y, 0.0, 3.0);
	vec2 onda = vec2(vnoise(wpos.xz * 0.5 + TIME * 0.25), vnoise(wpos.xz * 0.5 - TIME * 0.2 + 9.0)) - 0.5;
	float media = max(lum(textureLod(tex, vec2(0.5), 10.0).rgb), 0.05);
	float a = lum(texture(tex, wpos.xz * 0.13 + onda * 0.10 + vec2(TIME * 0.012, 0.0)).rgb) / media - 1.0;
	float b = lum(texture(tex, wpos.zx * 0.075 - onda * 0.08 + vec2(0.0, TIME * 0.009)).rgb) / media - 1.0;
	float fundo_k = smoothstep(0.05, 0.75, h + onda.x * 0.15);
	vec3 c = mix(shallow.rgb, deep.rgb, fundo_k);
	c *= 1.0 + clamp(a, -0.6, 0.8) * 0.26 + clamp(b, -0.6, 0.8) * 0.22;
	// céu no ângulo rasante, em aguada larga
	vec3 vd = normalize(CAMERA_POSITION_WORLD - wpos);
	float fr = pow(1.0 - clamp(vd.y, 0.0, 1.0), 2.2);
	c = mix(c, sky_reflect.rgb, clamp(fr * 0.75 + (onda.y) * 0.16, 0.0, 0.85));
	// cintilação do sol em pinceladas
	vec3 n = normalize(vec3(onda.x * 0.5 + a * 0.16, 1.0, onda.y * 0.5 + b * 0.16));
	float gl = pow(clamp(dot(reflect(-vd, n), normalize(sun_direction)), 0.0, 1.0), 48.0);
	c += sun_color.rgb * smoothstep(0.35, 0.65, gl) * 0.45;
	// espuma na margem e uma segunda linha que vai e volta
	float w = vnoise(wpos.xz * 1.7 + TIME * 0.35);
	float e1 = 1.0 - smoothstep(0.03, 0.13 + w * 0.08, h);
	float linha = h - 0.26 - 0.05 * sin(TIME * 0.9 + wpos.x * 0.4) - w * 0.10;
	float e2 = (1.0 - smoothstep(0.012, 0.05, abs(linha))) * smoothstep(0.35, 0.6, w + 0.15);
	c = mix(c, foam.rgb, clamp(e1 * 0.92 + e2 * 0.5, 0.0, 1.0));
	ALBEDO = c * mix(vec3(1.0), sun_color.rgb, 0.4);
	ALBEDO = mix(ALBEDO, c * 1.25 + shallow.rgb * 0.25 * (0.6 + 0.4 * sin(TIME * 0.8 + wpos.x * 0.3 + wpos.z * 0.2)), brilho);
	ALPHA = clamp(smoothstep(0.0, 0.05, h) * mix(0.80, 0.96, fundo_k) + e1 * 0.1, 0.0, 1.0);
}
