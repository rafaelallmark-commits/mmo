// Chão pintado (D214): relva, trilha, calçada, chão de caverna e rocha com texturas pintadas à mão (CC0/CC-BY, ver
// docs/CREDITOS.md) misturadas pelas cores dos vértices (R distância à estrada, G variação, B terra/pedra), com margens macias e
// irregulares. A relva usa a mesma escala de tintas dos tufos (chao_cor), a textura só dá o claro/escuro da pincelada.
shader_type spatial;
render_mode specular_disabled;

#include "res://shaders/chao_cor.gdshaderinc"
#include "res://shaders/luz_pintada.gdshaderinc"

uniform vec3 trilha : source_color = vec3(0.86, 0.70, 0.46);
uniform vec3 trilha_borda : source_color = vec3(0.62, 0.52, 0.32);
uniform vec3 calcada : source_color = vec3(0.86, 0.82, 0.76);
uniform vec3 terra : source_color = vec3(0.62, 0.50, 0.36);
uniform vec3 rocha : source_color = vec3(0.62, 0.62, 0.70);
uniform vec3 pico : source_color = vec3(0.86, 0.86, 0.96);
uniform vec3 longe_cor : source_color = vec3(0.60, 0.74, 0.62);
uniform float calcamento = 0.0;     // 1 = ruas calçadas (cidades)
uniform float caverna = 0.0;        // 1 = chão de pedra da caverna no lugar da relva
uniform float piso = 0.0;           // 1 = salão lajeado (Última Eclusa)
uniform float areia = 0.0;          // 1 = areia da arena no lugar da relva
uniform vec2 mapa = vec2(160.0, 100.0);

uniform sampler2D tex_grama : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_relva : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_trilha : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_calcada : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_rocha : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_caverna : source_color, filter_linear_mipmap_anisotropic, repeat_enable;

varying vec3 wpos;
varying vec4 vcol;
// cor média de cada textura (último mipmap), lida uma vez por vértice
varying flat vec3 med_grama;
varying flat vec3 med_relva;
varying flat vec3 med_trilha;
varying flat vec3 med_calcada;
varying flat vec3 med_rocha;
varying flat vec3 med_caverna;
vec3 media_de(sampler2D t) { return max(textureLod(t, vec2(0.5), 10.0).rgb, vec3(0.03)); }

float lum(vec3 c) { return dot(c, vec3(0.3, 0.59, 0.11)); }
// claro/escuro da pincelada em volta de 0
float traco(sampler2D t, vec2 uv, vec3 media) {
	return lum(texture(t, uv).rgb) / lum(media) - 1.0;
}
vec3 desenho(sampler2D t, vec2 uv, vec3 media) {
	return texture(t, uv).rgb / media;
}

// Desvio de verdade (D228): cada leitura só acontece onde o peso dela passa de zero, e a conta final é a mesma. O grupo
// de 2 x 2 pontos decide junto, para a placa continuar sabendo o tamanho da textura na tela dentro do desvio.
bool se(bool b) {
#ifdef CHAO_INTEIRO
	return true;   // só o medidor (custo.gd): lê tudo em todo ponto, como antes
#else
	float f = float(b);
	f = max(f, fwidth(f));
	return f + fwidth(f) > 0.0;
#endif
}

// textura pintada sem repetição à vista: duas leituras giradas, com a troca seguindo manchas de ruído
vec3 pintura(sampler2D t, vec2 uv, vec3 media, float troca) {
	vec2 uv2 = mat2(vec2(-0.6, 0.8), vec2(-0.8, -0.6)) * uv * 0.87 + 0.37;
	vec3 a = vec3(0.0);
	vec3 b = vec3(0.0);
	if (se(troca < 1.0)) { a = texture(t, uv).rgb; }
	if (se(troca > 0.0)) { b = texture(t, uv2).rgb; }
	return mix(a, b, troca) / media;
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vcol = COLOR;
	med_grama = media_de(tex_grama);
	med_relva = media_de(tex_relva);
	med_trilha = media_de(tex_trilha);
	med_calcada = media_de(tex_calcada);
	med_rocha = media_de(tex_rocha);
	med_caverna = media_de(tex_caverna);
}

void fragment() {
	vec2 p = wpos.xz;
	vec2 q = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) * p;
	float n2 = ruido(p * 0.23 + 3.1);
	float n3 = ruido(q * 0.9 + 17.0);
	float mk = smoothstep(0.35, 0.65, ruido(p * 0.08 + 11.0));
	// trilha: metros até a borda; no miolo dela (e da calçada) a relva não aparece e nem é calculada
	float de = (0.5 - vcol.r) * 8.0 + (n2 - 0.5) * 0.7 + (n3 - 0.5) * 0.35;
	float r = 1.0 - smoothstep(-0.5, 1.0, de);
	bool ve_relva = se(r < (calcamento > 0.5 ? 0.95 : 0.64));
	// relva: duas pinceladas (folhas compridas e trevo), a segunda girada; de longe só a mancha
	float dist = length(CAMERA_POSITION_WORLD - wpos);
	float detalhe = 1.0 - smoothstep(25.0, 90.0, dist) * 0.75;
	float t1 = 0.0;
	float t2 = 0.0;
	if (se(ve_relva && mk < 1.0)) { t1 = traco(tex_grama, p * 0.16, med_grama); }
	if (se(ve_relva && mk > 0.0)) { t2 = traco(tex_relva, q * 0.12, med_relva); }
	float tr = mix(t1 * 0.9, t2 * 1.1, mk) * detalhe;
	float troca = smoothstep(0.42, 0.58, ruido(p * 0.19 + 53.0) + (n3 - 0.5) * 0.3);
	vec3 c = vec3(0.0);
	// nas cavernas a relva só aparece no musgo; na arena e no salão, nunca
	float musgo = smoothstep(0.30, 0.62, vcol.a + (n3 - 0.5) * 0.3 + tr * 0.25);
	if (se(ve_relva && piso + areia < 0.5 && (caverna < 0.5 || musgo > 0.0))) {
		c = cor_grama(p, clamp(tr * 1.6, -1.0, 1.0) - 0.05);
		// a pincelada da textura entra inteira (folhas desenhadas, com o verde fundo entre elas), não só como claro/escuro
		vec3 folhas = pintura(tex_grama, p * 0.33, med_grama, troca);
		if (se(mk > 0.0)) { folhas = mix(folhas, desenho(tex_relva, q * 0.19, med_relva), mk * 0.55); }
		folhas = pow(max(folhas, vec3(0.02)), vec3(mix(1.0, 1.9, detalhe)));
		c *= mix(vec3(1.0), folhas, 0.85);
	}
	// campo aberto: baixadas de relva funda, sol de pincel e clareiras de terra batida com a margem roída
	if (caverna + calcamento + piso + areia < 0.5 && ve_relva) {
		float baixa = smoothstep(0.52, 0.72, ruido(q * 0.115 + 27.0) + (n3 - 0.5) * 0.22);
		c = mix(c, mix(grama_sombra, grama_meio, 0.35) * vec3(0.94, 1.0, 1.06) * (1.0 + tr * 0.6), baixa * 0.50);
		float sol = smoothstep(0.56, 0.74, ruido(p * 0.17 + 63.0) + (n3 - 0.5) * 0.25);
		c = mix(c, grama_luz * vec3(1.05, 1.02, 0.92) * (1.0 + tr * 0.5), sol * 0.38);
		float cl = ruido(q * 0.135 + 141.0) + (n3 - 0.5) * 0.20 + tr * 0.10;
		c *= 1.0 - 0.14 * smoothstep(0.70, 0.76, cl) * (1.0 - smoothstep(0.76, 0.83, cl));
		if (se(cl > 0.75)) {
			vec3 chao = mix(terra, trilha, 0.42) * mix(vec3(1.0), desenho(tex_trilha, p * 0.13, med_trilha), 0.8);
			c = mix(c, chao, smoothstep(0.75, 0.86, cl) * 0.60);
		}
	}
	// chão de caverna: lajes de pedra pintadas com musgo da paleta nas manchas
	if (caverna > 0.5 && ve_relva) {
		vec3 dl = max(desenho(tex_caverna, q * 0.10, med_caverna), vec3(0.52, 0.48, 0.60));
		// entre as lajes, chão batido liso em manchas; as lajes só aparecem em parte do piso
		float laje = smoothstep(0.38, 0.62, ruido(q * 0.13 + 71.0) + (n3 - 0.5) * 0.25);
		vec3 pedra = mix(terra * 1.15 * mix(vec3(1.0), desenho(tex_rocha, p * 0.09, med_rocha), 0.55), rocha * dl, laje * 0.9);
		pedra *= mix(vec3(0.84, 0.86, 1.02), vec3(1.14, 1.08, 1.0), mancha(p * 1.6));
		c = mix(pedra, c, musgo);
	}
	if (piso > 0.5) {
		// roda de pedra miúda no centro, lajes grandes em volta, com um anel claro entre as duas
		float raio = length(p - mapa * 0.5);
		vec3 pv = max(desenho(tex_calcada, p * 0.15, med_calcada), vec3(0.42, 0.38, 0.42));
		vec3 pl = max(desenho(tex_caverna, q * 0.085, med_caverna), vec3(0.42, 0.38, 0.46));
		pv = mix(pv, pl, smoothstep(12.6, 13.0, raio)) * (1.0 + 0.55 * smoothstep(12.0, 12.4, raio) * (1.0 - smoothstep(13.2, 13.6, raio)));
		c = rocha * pv * mix(vec3(0.72, 0.68, 0.76), vec3(1.16, 1.06, 0.96), mancha(p * 2.2));
		c = mix(c, terra * desenho(tex_rocha, q * 0.12, med_rocha), smoothstep(0.62, 0.80, ruido(q * 0.17 + 31.0) + (n3 - 0.5) * 0.2) * 0.8);
	}
	if (areia > 0.5) {
		c = mix(grama_meio, grama_luz, mancha(p * 2.0)) * mix(vec3(1.0), desenho(tex_trilha, p * 0.13, med_trilha), 0.9);
		c = mix(c, grama_sombra, smoothstep(0.55, 0.85, ruido(q * 0.3 + 5.0)) * 0.35);
		// anel de pedra e roda central gastos, meio cobertos de areia
		float ra = length(p - mapa * 0.5);
		float an = max(smoothstep(10.6, 10.9, ra) * (1.0 - smoothstep(12.4, 12.7, ra)), 1.0 - smoothstep(3.6, 3.9, ra));
		an = max(an, smoothstep(0.0, 1.2, max(abs(p.x - mapa.x * 0.5), abs(p.y - mapa.y * 0.5)) - mapa.x * 0.5 + 2.4));
		vec3 pe = calcada * vec3(0.98, 0.80, 0.62) * max(desenho(tex_calcada, p * 0.2, med_calcada), vec3(0.5, 0.44, 0.42));
		c = mix(c, pe, an * smoothstep(0.22, 0.48, ruido(q * 0.45 + 2.0) + n3 * 0.15));
	}
	// trilha: areia clara no miolo, terra na margem, e um filete de relva escura em volta (a tinta "junta" na borda)
	float rb = smoothstep(0.36, 0.50, r + tr * 0.12);
	// leito seco, fundo da lagoa e barrancos: a parte de terra usa a mesma pintura da trilha
	float fora = max(max(-p.x, p.x - mapa.x), max(-p.y, p.y - mapa.y));
	float db = smoothstep(0.18, 0.55, vcol.b + (n2 - 0.5) * 0.22) * (1.0 - smoothstep(2.0, 14.0, fora));
	float pav = calcamento > 0.5 ? smoothstep(0.40, 0.62, r) : 0.0;   // 1 = só pedra, a trilha está coberta
	vec3 tt = vec3(1.0);
	if (se(db > 0.0 || (rb > 0.0 && pav < 1.0))) {
		tt = mix(vec3(1.0), pow(pintura(tex_trilha, p * 0.17, med_trilha, troca) * mix(vec3(1.0), desenho(tex_rocha, q * 0.13, med_rocha), 0.45), vec3(1.35)), 0.95);
	}
	// trilhos de roda, bem de leve
	c *= 1.0 - 0.20 * smoothstep(0.18, 0.36, r) * (1.0 - smoothstep(0.36, 0.46, r));
	if (se(rb > 0.0)) {
		vec3 rd = mix(trilha_borda, trilha, smoothstep(0.42, 0.85, r)) * tt;
		rd *= mix(vec3(0.90, 0.90, 0.98), vec3(1.07, 1.03, 0.96), ruido(q * 0.35));
		if (caverna > 0.5) {
			// caminho antigo das cavernas: lajes gastas que aparecem no chão batido
			vec3 lj = trilha * 0.94 * max(desenho(tex_calcada, p * 0.17, med_calcada), vec3(0.42, 0.38, 0.40));
			rd = mix(rd, lj, smoothstep(0.34, 0.60, ruido(q * 0.21 + 9.0) + (n3 - 0.5) * 0.3) * smoothstep(0.5, 0.75, r) * 0.95);
		}
		if (se(pav > 0.0)) {
			vec3 pv = desenho(tex_calcada, p * 0.23, med_calcada);
			// junta clareada: o desenho das pedras fica, sem o risco preto
			pv = max(pv, vec3(0.34, 0.32, 0.38)) * vec3(0.90, 0.89, 0.88);
			vec3 cal = calcada * mix(vec3(1.0), pv, 0.95) * mix(vec3(0.90, 0.92, 1.0), vec3(1.08, 1.04, 0.96), mancha(p * 1.7));
			cal *= vec3(0.72, 0.72, 0.75);   // ao sol a pedra não estoura: o desenho dela aparece
			// relva entre as pedras perto da margem
			float junta = smoothstep(0.75, 0.45, lum(pv));
			cal = mix(cal, c * 0.9, junta * (1.0 - smoothstep(0.5, 0.95, r)));
			rd = mix(rd, cal, pav);
		}
		c = mix(c, rd, rb);
	}
	if (se(db > 0.0)) {
		vec3 rk = rocha * mix(vec3(1.0), desenho(tex_rocha, p * 0.10, med_rocha), 0.7);
		c = mix(c, mix(terra * tt, rk, n2 * 0.5), db);
	}
	// pedra pintada nas encostas, com faixas claras na horizontal
	vec3 wn = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	float inc = 1.0 - wn.y;
	float cliff = smoothstep(0.20, 0.36, inc + (n2 - 0.5) * 0.16) * (1.0 - smoothstep(0.5, 0.8, r));
	if (se(cliff > 0.0)) {
		vec2 cp = vec2(wpos.x * 0.8 + wpos.z * 0.6, wpos.y);
		float camada = ruido(vec2(cp.x * 0.05, wpos.y * 0.55 + ruido(cp * 0.12) * 2.0));
		vec3 pr = rocha * mix(vec3(1.0), desenho(tex_rocha, cp * 0.10, med_rocha), 0.6) * mix(vec3(0.80, 0.82, 0.95), vec3(1.15, 1.10, 1.02), smoothstep(0.3, 0.7, camada));
		c = mix(c, pr, cliff);
	}
	c = mix(c, pico, smoothstep(34.0, 56.0, wpos.y + n2 * 9.0) * 0.8);
	// colinas de fundo: aguada na cor da distância
	c = mix(c, longe_cor, smoothstep(30.0, 170.0, fora) * 0.55);
	// relevo tirado da própria pintura (pedra da calçada, laje, folha): a luz do sol pega na borda de cima
	if (detalhe > 0.4) {
		float h = lum(c);
		vec3 px = dFdx(VERTEX); vec3 py = dFdy(VERTEX);
		vec3 r1 = cross(py, NORMAL); vec3 r2 = cross(NORMAL, px);
		float det = dot(px, r1);
		vec3 g = sign(det) * (dFdx(h) * r1 + dFdy(h) * r2);
		vec3 nn = abs(det) * NORMAL - g * 0.045 * detalhe;
		if (dot(nn, nn) > 1e-20) { NORMAL = normalize(nn); }
	}
	ALBEDO = c;
	ROUGHNESS = 1.0;
}
