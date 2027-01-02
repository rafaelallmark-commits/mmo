// Copas, arbustos e plantas pintadas (D214): o recorte da folha vem do kit; a cor é uma escala de três tintas
// (sombra, meio, luz) escolhida pela luz, pela altura na copa e por manchas de pincel. As normais do kit já vêm
// "infladas" pela copa, o que dá volumes macios. Recebe sombra do sol e deixa passar luz por trás.
shader_type spatial;
render_mode cull_disabled, specular_disabled, alpha_to_coverage_and_one, depth_draw_always;

#include "res://shaders/fade.gdshaderinc"

uniform sampler2D tex : source_color, filter_linear_mipmap, repeat_disable;
uniform bool usa_cor_tex = false;   // plantas e flores: a cor pintada da própria textura
uniform vec3 sombra : source_color = vec3(0.10, 0.30, 0.22);
uniform vec3 meio : source_color = vec3(0.30, 0.50, 0.18);
uniform vec3 luz : source_color = vec3(0.62, 0.74, 0.28);
uniform vec3 tinta : source_color = vec3(1.0);
uniform float altura = 6.0;         // altura do modelo (unidades do modelo)
uniform float balanco = 0.02;
uniform float recorte = 0.42;
uniform bool some_perto = true;
uniform vec3 copa = vec3(0.0);       // centro da copa (unidades do modelo)
uniform float redonda = 0.0;        // 0..1: normal da folha -> normal de uma copa redonda (volume macio, sem picote)

varying vec3 inst;
varying vec3 wpos;
varying float alto;
varying float tom;
varying flat float some;   // copa inteira na frente do personagem
varying vec3 nrm;

global uniform sampler2D ruido_tex : filter_linear, repeat_enable;
float h21(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
float rn(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return textureLod(ruido_tex, (i + f + 0.5) / 256.0, 0.0).r;   // D227: ver chao_cor
}

void vertex() {
	inst = MODEL_MATRIX[3].xyz;
	alto = clamp(VERTEX.y / altura, 0.0, 1.0);
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float t = TIME * 1.2 + inst.x * 0.31 + inst.z * 0.23;
	vec3 b = vec3(sin(t) + 0.4 * sin(t * 2.3 + w.y * 1.3), 0.25 * sin(t * 1.7 + w.x), 0.6 * cos(t * 0.9)) * balanco * alto * alto;
	b += vec3(sin(TIME * 2.6 + w.x * 2.1 + w.y * 1.7), cos(TIME * 2.2 + w.z * 2.3), 0.0) * balanco * 0.18 * alto;
	w += b * length(MODEL_MATRIX[1].xyz) * altura * 0.5;
	wpos = w;
	VERTEX = (inverse(MODEL_MATRIX) * vec4(w, 1.0)).xyz;
	vec3 nl = normalize(mix(normalize(NORMAL + vec3(0.0, 1e-4, 0.0)), normalize(VERTEX - copa + vec3(0.0, 0.001, 0.0)), redonda));
	nrm = (VIEW_MATRIX * vec4(normalize(mat3(MODEL_MATRIX) * nl), 0.0)).xyz;
	tom = h21(inst.xz);
	float esc = length(MODEL_MATRIX[1].xyz);
	float alt_m = altura * esc;
	some = 0.0;
	if (some_perto) {
		vec3 meio_c = inst + vec3(0.0, alt_m * 0.62, 0.0);
		// a planta some por inteiro, nunca em pedaços; o ramo baixo segue o funil da parede
		some = alt_m > 3.0 ? occluder_whole(meio_c, alt_m * 0.42, CAMERA_POSITION_WORLD) : occluder_fade(meio_c, CAMERA_POSITION_WORLD);
	}
}

void fragment() {
	NORMAL = dot(nrm, nrm) > 1e-6 ? normalize(nrm) : VIEW;   // não vira nas costas da folha
	vec4 t = texture(tex, UV);
	// os mipmaps "comem" a folha de longe: devolve a cobertura
	vec2 dx = dFdx(UV * 512.0); vec2 dy = dFdy(UV * 512.0);
	float lod = max(0.0, 0.5 * log2(max(dot(dx, dx), dot(dy, dy))));
	float cob = clamp(t.a * (1.0 + lod * 0.28), 0.0, 1.0);
	// borda da folha nítida: a passagem ocupa um ponto da tela, resolvido pelas amostras do MSAA
	cob = clamp((cob - recorte) / max(fwidth(cob), 0.02) + 0.5, 0.0, 1.0);
	if (some_perto && !IN_SHADOW_PASS) {
		cob *= degrau4(1.0 - some * (1.0 - VEU));
	}
	if (cob < 0.02) { discard; }
	ALPHA = cob;
	vec3 c;
	if (usa_cor_tex) {
		c = t.rgb / max(t.a, 0.5) * tinta;
		c *= mix(vec3(0.72, 0.80, 0.92), vec3(1.08, 1.05, 0.98), smoothstep(0.0, 0.7, alto));
	} else {
		vec3 up = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
		float cima = dot(NORMAL, up) * 0.5 + 0.5;
		float pincel = rn(wpos.xz * 1.6 + wpos.y * 1.1) * 0.6 + rn(wpos.xy * 3.7 + wpos.z) * 0.4;
		float k = cima * 0.55 + smoothstep(0.25, 1.0, alto) * 0.45 + (pincel - 0.5) * 0.42 + (tom - 0.5) * 0.18;
		c = mix(sombra, meio, smoothstep(0.18, 0.52, k));
		c = mix(c, luz, smoothstep(0.70, 1.15, k));
		// desenho da folha (nervura e recorte do kit) por cima da aguada: a copa deixa de ser uma mancha lisa
		float fl = dot(t.rgb, vec3(0.3, 0.59, 0.11)) / max(dot(textureLod(tex, vec2(0.5), 5.0).rgb, vec3(0.3, 0.59, 0.11)), 0.05);
		c *= tinta * mix(1.0, clamp(fl, 0.72, 1.5), 0.8) * vec3(0.76, 0.80, 0.80);
	}
	if (!(c.r + c.g + c.b < 20.0)) { c = meio; }
	ALBEDO = c;
	ROUGHNESS = 1.0;
	BACKLIGHT = vec3(0.5);
}

void light() {
	float ndl = dot(NORMAL, LIGHT);
	vec3 lc = LIGHT_COLOR / PI;
	vec3 soma;
	if (LIGHT_IS_DIRECTIONAL) {
		float b = smoothstep(-0.45, 0.15, ndl) * 0.45 + smoothstep(0.15, 0.75, ndl) * 0.55;
		// a sombra da copa em si mesma entra pela metade: menos picote entre as folhas
		float s = mix(0.28, 1.0, smoothstep(0.0, 0.9, ATTENUATION));
		soma = lc * b * s;
		float tras = pow(clamp(dot(VIEW, -LIGHT), 0.0, 1.0), 2.0) * 0.55;
		soma += lc * vec3(1.0, 0.95, 0.45) * tras * s;
	} else {
		soma = lc * smoothstep(-0.4, 0.8, ndl) * ATTENUATION;
	}
	if (!(soma.r + soma.g + soma.b < 1e4)) { soma = vec3(0.0); }   // ver luz_pintada
	DIFFUSE_LIGHT += soma;
}
