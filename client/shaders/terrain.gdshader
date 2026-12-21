// Terreno texturizado (D202): texturas fotográficas CC0 (ambientCG) de grama, grama rala com terra,
// trilha, terra/folhiço, pedra e calçamento, misturadas pelas cores dos vértices (R estrada,
// G variação, B terra/pedra), pela inclinação (encostas viram rocha) e pela altura (cumes claros).
// A cor de cada camada vem do detalhe da textura (textura ÷ sua média) vezes a cor da paleta do
// mapa, então os mapas subterrâneos continuam frios/pardos. Anti-repetição: cada textura é lida em
// duas escalas e com rotação, misturadas por ruído largo. Iluminação realista do motor (Lambert/GGX).
shader_type spatial;
render_mode specular_schlick_ggx;

uniform vec4 grass_a : source_color = vec4(0.47, 0.55, 0.29, 1.0);
uniform vec4 grass_b : source_color = vec4(0.58, 0.60, 0.32, 1.0);
uniform vec4 grass_dry : source_color = vec4(0.66, 0.58, 0.36, 1.0);
uniform vec4 road : source_color = vec4(0.62, 0.50, 0.36, 1.0);
uniform vec4 road_edge : source_color = vec4(0.52, 0.42, 0.30, 1.0);
uniform vec4 dirt : source_color = vec4(0.48, 0.38, 0.30, 1.0);
uniform vec4 rock : source_color = vec4(0.50, 0.46, 0.48, 1.0);
uniform vec4 peak : source_color = vec4(0.72, 0.68, 0.80, 1.0);
uniform float paving = 0.0;   // 1 = ruas calçadas com pedras (cidades)
// a luz direcional com sombra soma em dobro no renderizador de compatibilidade (D158/D199): o albedo
// vai reduzido e uma luz de céu neutra entra como emissão (o lado da sombra não fica preto)
uniform float light_scale = 0.56;
uniform vec4 sky_fill : source_color = vec4(0.30, 0.31, 0.32, 1.0);
uniform float saturation = 0.9;

uniform sampler2D tex_grass : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D tex_grass2 : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D tex_road : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D tex_dirt : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D tex_rock : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D tex_pave : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D nrm_road : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D nrm_rock : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D nrm_pave : hint_normal, filter_linear_mipmap, repeat_enable;

varying vec3 wpos;
varying vec4 vcol;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x), u.y);
}

// detalhe da textura: a cor dividida pela média (mip mais baixo), em duas escalas, a segunda girada
vec3 detail2(sampler2D t, vec2 p, float scale, float mixk) {
	vec3 avg = max(textureLod(t, vec2(0.5), 10.0).rgb, vec3(0.02));
	vec2 q = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) * p;
	vec3 a = texture(t, p * scale).rgb;
	vec3 b = texture(t, q * scale * 0.43 + 0.37).rgb;
	return mix(a, b, mixk) / avg;
}

vec3 desat(vec3 c, float s) {
	return mix(vec3(dot(c, vec3(0.3, 0.59, 0.11))), c, s);
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vcol = COLOR;
}

void fragment() {
	vec2 p = wpos.xz;
	float n1 = vnoise(p * 0.05);
	float n2 = vnoise(p * 0.21 + 3.1);
	float mk = smoothstep(0.3, 0.7, vnoise(p * 0.09 + 11.0));
	// camadas
	vec3 g1 = detail2(tex_grass, p, 0.42, mk);
	vec3 g2 = detail2(tex_grass2, p, 0.22, mk);
	float patch = smoothstep(0.42, 0.62, n1 * 0.75 + vcol.g * 0.25);
	vec3 g = mix(grass_a.rgb * g1, grass_b.rgb * mix(g1, g2, 0.6), patch);
	float dry = smoothstep(0.6, 0.85, n1 + (n2 - 0.5) * 0.3);
	g = mix(g, grass_dry.rgb * g2, dry * 0.75);
	// estrada de terra batida (ou calçada nas cidades)
	float r = vcol.r;
	vec3 rd_t = detail2(tex_road, p, 0.3, mk);
	vec3 rd = mix(road_edge.rgb, road.rgb, smoothstep(0.3, 0.8, r)) * rd_t;
	vec3 nt = texture(nrm_road, p * 0.3).rgb * 2.0 - 1.0;
	float nstr = 0.6;
	if (paving > 0.5) {
		vec3 pv = texture(tex_pave, p * 0.32).rgb / max(textureLod(tex_pave, vec2(0.5), 10.0).rgb, vec3(0.02));
		rd = mix(rd, road.rgb * pv, smoothstep(0.4, 0.75, r));
		nt = mix(nt, texture(nrm_pave, p * 0.32).rgb * 2.0 - 1.0, smoothstep(0.4, 0.75, r));
		nstr = 1.0;
	}
	// a borda da trilha "come" a grama com ruído (sem faixa reta)
	float rb = smoothstep(0.22, 0.55, r + (n2 - 0.5) * 0.25 + (g1.g - 1.0) * 0.15);
	vec3 c = mix(g, rd, rb);
	// terra/folhiço do leito e pedra das colinas
	vec3 dt = dirt.rgb * detail2(tex_dirt, p, 0.35, mk);
	vec3 rk_t = detail2(tex_rock, p, 0.18, mk);
	vec3 ground = mix(dt, rock.rgb * rk_t, smoothstep(0.45, 0.75, n2));
	float db = smoothstep(0.2, 0.6, vcol.b + (n2 - 0.5) * 0.2);
	c = mix(c, ground, db);
	// encostas íngremes viram rocha
	vec3 wn = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	float slope = 1.0 - wn.y;
	float cliff = smoothstep(0.26, 0.48, slope + (n2 - 0.5) * 0.14) * (1.0 - smoothstep(0.5, 0.8, r));
	vec2 cp = vec2(wpos.x + wpos.z, wpos.y) * 0.22;
	vec3 cliff_c = rock.rgb * texture(tex_rock, cp).rgb / max(textureLod(tex_rock, vec2(0.5), 10.0).rgb, vec3(0.02));
	c = mix(c, cliff_c, cliff);
	// fundo dos vales um pouco mais escuro e cumes claros na cordilheira
	c *= 0.9 + 0.1 * smoothstep(-2.0, 6.0, wpos.y);
	c = mix(c, peak.rgb * rk_t, smoothstep(30.0, 52.0, wpos.y + n2 * 6.0));
	// variação larga de tom (manchas de luz/umidade vistas do alto)
	c *= 0.9 + 0.2 * vnoise(p * 0.015 + 7.0);
	c = desat(max(c, vec3(0.0)), saturation);
	// relevo das texturas (aproximação em espaço do mundo, o chão é quase plano)
	vec3 rn = texture(nrm_rock, p * 0.18).rgb * 2.0 - 1.0;
	vec3 tn = mix(nt * nstr * rb, rn * 0.8, max(db * smoothstep(0.45, 0.75, n2), cliff));
	vec3 pn = normalize(wn + vec3(tn.x, 0.0, -tn.y) * 0.55);
	NORMAL = normalize((VIEW_MATRIX * vec4(pn, 0.0)).xyz);
	ALBEDO = c * light_scale;
	EMISSION = c * sky_fill.rgb;
	ROUGHNESS = 0.92;
	SPECULAR = 0.25;
}
