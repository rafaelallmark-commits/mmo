// Peças sólidas do cenário pintado (D214): modelos dos kits com a textura pintada do próprio kit ou, nas peças lisas
// (kits da Kenney), uma textura pintada projetada pelos três eixos. Luz de luz_pintada.gdshaderinc.
// Sem VAZA, VEU_PASSE nem RECORTE não há discard nem escrita em VERTEX: a placa descarta o que está escondido antes de
// pintar. scenery.vaza() troca para VAZA + VEU_PASSE só a peça que chega perto da linha do olhar.
#if defined(VAZA) || defined(VEU_PASSE)
#include "res://shaders/fade.gdshaderinc"
#endif
#include "res://shaders/luz_pintada.gdshaderinc"


uniform sampler2D tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float relevo = 0.0;         // > 0: mapa de normais do próprio kit
uniform sampler2D tex_pedra : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float pedra_f = 0.0;        // > 0: pincelada de rocha projetada por cima do desenho do modelo (pedras lisas)
uniform bool usa_tex = false;
uniform float tri = 0.0;            // > 0: projeta a textura pelos eixos do mundo, com esta escala
uniform float maciez = 0.0;         // níveis de mipmap a mais: menos ruído de superfície
uniform float recorte = 0.0;        // > 0: recorta pelo alfa (heras, panos)
uniform vec4 tinta : source_color = vec4(1.0);
uniform float saturacao = 1.0;
uniform float clareia = 0.0;        // puxa os escuros da textura para cima
uniform vec4 emissao : source_color = vec4(0.0, 0.0, 0.0, 1.0);
uniform float cor_vertice = 0.0;    // 1: multiplica pela cor do vértice
uniform float variacao = 0.06;
uniform float altura_tom = 0.0;     // pé mais frio e escuro, topo mais claro, até esta altura (m)
uniform vec4 musgo : source_color = vec4(0.36, 0.5, 0.2, 1.0);
uniform float musgo_forca = 0.0;    // relva pintada no que olha para cima
uniform float topo = 0.0;           // luz de pincel: faces de cima quentes e claras, de lado e de baixo frias
uniform bool some_perto = true;

varying vec3 inst;
varying vec3 wpos;
varying vec3 wnrm;

void vertex() {
	// triângulo degenerado de algum modelo vem sem normal: sem isto ela vira NaN e o brilho espalha um clarão branco
	if (!(dot(NORMAL, NORMAL) > 1e-4)) { NORMAL = vec3(0.0, 1.0, 0.0); }
	inst = MODEL_MATRIX[3].xyz;
#ifdef VEU_PASSE
	if (IN_SHADOW_PASS) { VERTEX = vec3(0.0); }   // o véu não faz sombra
#endif
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = normalize(mat3(MODEL_MATRIX) * NORMAL + vec3(0.0, 1e-5, 0.0));
}

global uniform sampler2D ruido_tex : filter_linear, repeat_enable;
float h21(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
float rn(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return textureLod(ruido_tex, (i + f + 0.5) / 256.0, 0.0).r;   // D227: ver chao_cor
}

void fragment() {
	if (!(dot(NORMAL, NORMAL) > 0.01)) { NORMAL = VIEW; }
#if defined(VAZA) || defined(VEU_PASSE)
	float some = some_perto && !IN_SHADOW_PASS ? occluder_fade(wpos, CAMERA_POSITION_WORLD) : 0.0;
#ifdef VEU_PASSE
	if (some < 0.16) { discard; }
	some = degrau4(1.0 - some * 0.8);
	if (some < 0.1) { discard; }
	ALPHA = some;
#else
	if (some >= 0.16) { discard; }   // esta parte sai no passe do véu
#endif
#endif
	vec3 c = vec3(1.0);
	if (usa_tex) {
		if (tri > 0.0) {
			vec3 w = pow(abs(normalize(wnrm + vec3(1e-4))), vec3(4.0));
			w /= w.x + w.y + w.z;
			vec3 tx = texture(tex, vec2(wpos.z, -wpos.y) * tri, maciez).rgb;
			vec3 ty = texture(tex, wpos.xz * tri, maciez).rgb;
			vec3 tz = texture(tex, vec2(wpos.x, -wpos.y) * tri, maciez).rgb;
			vec3 media = max(textureLod(tex, vec2(0.5), 10.0).rgb, vec3(0.03));
			c = (tx * w.x + ty * w.y + tz * w.z) / media; // só o desenho; a cor vem da tinta
			c = mix(vec3(1.0), c, 0.8);
		} else {
			vec4 t = texture(tex, UV, maciez);
			c = t.rgb;
#if defined(VAZA) || defined(VEU_PASSE) || defined(RECORTE)
			if (recorte > 0.0 && t.a < recorte) { discard; }
#endif
			if (relevo > 0.0) {
				vec3 nt = texture(tex_n, UV, maciez).xyz * 2.0 - 1.0;
				vec3 px = dFdx(VERTEX); vec3 py = dFdy(VERTEX);
				vec2 ux = dFdx(UV); vec2 uy = dFdy(UV);
				vec3 a = cross(py, NORMAL); vec3 b = cross(NORMAL, px);
				vec3 T = a * ux.x + b * uy.x;
				vec3 B = a * ux.y + b * uy.y;
				float im = max(dot(T, T), dot(B, B));
				if (im > 1e-14) {
					float inv = 1.0 / sqrt(im);
					NORMAL = normalize(NORMAL * max(nt.z, 0.2) + (T * nt.x - B * nt.y) * inv * relevo);
					if (!(dot(NORMAL, NORMAL) > 0.5)) { NORMAL = VIEW; }
				}
			}
		}
	}
	if (pedra_f > 0.0) {
		vec3 w = pow(abs(normalize(wnrm + vec3(1e-4))), vec3(4.0));
		w /= w.x + w.y + w.z;
		vec3 pd = texture(tex_pedra, vec2(wpos.z, -wpos.y) * 0.33).rgb * w.x + texture(tex_pedra, wpos.xz * 0.33).rgb * w.y + texture(tex_pedra, vec2(wpos.x, -wpos.y) * 0.33).rgb * w.z;
		c *= mix(vec3(1.0), pd / max(textureLod(tex_pedra, vec2(0.5), 10.0).rgb, vec3(0.03)), pedra_f);
	}
	c = mix(c, vec3(1.0), clareia * (1.0 - c));
	c = max(mix(vec3(dot(c, vec3(0.3, 0.59, 0.11))), c, saturacao), vec3(0.0));
	c *= tinta.rgb * mix(vec3(1.0), COLOR.rgb, cor_vertice);
	c *= 1.0 - variacao + h21(inst.xz) * variacao * 2.0;
	// aguada larga: a parede e a pedra não ficam de um tom só
	float ag = rn(wpos.xz * 0.7 + wpos.y * 0.9);
	c *= mix(vec3(0.93, 0.95, 1.03), vec3(1.06, 1.03, 0.97), ag);
	if (altura_tom > 0.0) {
		float a = smoothstep(0.0, altura_tom, wpos.y - inst.y);
		c *= mix(vec3(0.76, 0.80, 0.92), vec3(1.05, 1.03, 1.0), a);
	}
	vec3 n = normalize(wnrm + vec3(1e-4)) * (FRONT_FACING ? 1.0 : -1.0);
	if (topo > 0.0) {
		c *= mix(vec3(1.0), mix(vec3(0.74, 0.74, 0.92), vec3(1.22, 1.14, 1.0), smoothstep(-0.35, 0.95, n.y + (ag - 0.5) * 0.35)), topo);
	}
	if (musgo_forca > 0.0) {
		float mu = smoothstep(0.55, 0.85, n.y + (ag - 0.5) * 0.5) * musgo_forca;
		c = mix(c, musgo.rgb * (0.85 + 0.3 * ag), mu);
	}
	if (!(c.r + c.g + c.b < 20.0)) { c = tinta.rgb; }
	ALBEDO = c;
	EMISSION = emissao.rgb * (usa_tex ? c : vec3(1.0));
	ROUGHNESS = 1.0;
}
