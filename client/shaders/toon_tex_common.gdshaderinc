// Personagens com textura pintada (heróis, moradores, monstros com textura): a cor da textura com a luz pintada de
// toon_light.gdshaderinc. Recebe a sombra e o ambiente do motor (Environment do mapa).
// recolor: uma cor para a peça inteira, mantendo o claro-escuro da textura (cabelo). regions: máscara com três regiões
// (R pano, G segundo pano, B couro) em que a textura está em cinza (média 0,6) e a cor vem dos parâmetros: a mesma
// roupa muda de cor por classe, morador e equipamento sem perder dobras e costuras.

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 albedo : source_color = vec4(1.0);
uniform bool recolor_on = false;
uniform vec4 recolor : source_color = vec4(1.0);
uniform float ref_lum = 0.5;
uniform float recolor_mix = 1.0;
uniform bool regions_on = false;
uniform sampler2D region_tex : filter_linear_mipmap, repeat_enable, hint_default_black;
uniform vec4 region_a : source_color = vec4(0.5, 0.5, 0.5, 1.0);
uniform vec4 region_b : source_color = vec4(0.5, 0.5, 0.5, 1.0);
uniform vec4 region_c : source_color = vec4(0.5, 0.5, 0.5, 1.0);
// partes que não são de nenhuma região (metal, botões, linho): tinta multiplicada
uniform vec4 region_rest : source_color = vec4(1.0);
// tingimento: a máscara diz onde e a cor da região (alfa = força) entra por cima da pintura, com o claro-escuro dela
// (region_ref: a luminância média da pintura em cada região)
uniform bool dye_on = false;
uniform vec3 region_ref = vec3(0.3);
// o gume do refino (+4 em diante): o metal da máscara (R) acende devagar; armas em gear.gd
uniform vec4 glow_color : source_color = vec4(0.0, 0.0, 0.0, 1.0);
uniform float glow = 0.0;
uniform float pulse = 0.0;
uniform float alpha_cut = 0.0;
uniform vec4 shade_tint : source_color = vec4(0.66, 0.60, 0.88, 1.0);
uniform float lit_level = 1.06;
uniform float threshold = 0.40;
uniform float softness = 0.05;
uniform vec4 rim_color : source_color = vec4(1.0, 0.93, 0.78, 1.0);
uniform float rim_strength = 0.30;
uniform vec4 emission_color : source_color = vec4(0.0, 0.0, 0.0, 1.0);
uniform float pop_rim = 0.14;
#ifdef HAIR
// anel de brilho do cabelo, na cor da mecha, quebrado pelos fios da pintura
uniform float gloss = 0.8;
#endif
#ifdef FACE
// cor do vértice: R traço (sobrancelha, cílios), G íris, B branco do olho (montar_herois.py)
varying flat vec3 mark;

void vertex() {
	mark = COLOR.rgb;
}
#endif

#ifdef FX_BODY
#include "res://shaders/fx_body.gdshaderinc"
#endif

void fragment() {
#ifdef FX_BODY
	float fx_glow = fx_cut((INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz);
	if (fx_glow < 0.0) {
		discard;
	}
#endif
	vec4 t = texture(albedo_tex, UV) * albedo;
	vec3 c = t.rgb;
	if (recolor_on) {
		float lum = dot(c, vec3(0.299, 0.587, 0.114));
		vec3 rc = recolor.rgb * clamp(lum / max(ref_lum, 0.01), 0.0, 1.8);
		c = mix(c, rc, recolor_mix);
	}
	if (regions_on) {
		vec3 m = texture(region_tex, UV).rgb;
		// o cinza da textura está em sRGB (0,6 na tela = 0,32 linear): volta a ser fator em torno de 1
		float k = pow(max(c.g, 0.0), 0.8) / pow(0.32, 0.8);
		float rest = clamp(1.0 - m.r - m.g - m.b, 0.0, 1.0);
		c = pow(c, vec3(0.82)) * region_rest.rgb * rest + k * (region_a.rgb * m.r + region_b.rgb * m.g + region_c.rgb * m.b);
	}
	if (dye_on) {
		vec3 m = texture(region_tex, UV).rgb;
		vec3 q = clamp(dot(c, vec3(0.299, 0.587, 0.114)) / max(region_ref, vec3(0.02)), 0.0, 2.4);
		c = mix(c, region_a.rgb * q.x, m.r * region_a.a);
		c = mix(c, region_b.rgb * q.y, m.g * region_b.a);
		c = mix(c, region_c.rgb * q.z, m.b * region_c.a);
	}
#ifdef HAIR
	{
		vec3 vw = normalize(mat3(INV_VIEW_MATRIX) * VIEW);
		vec3 nw = normalize(mat3(INV_VIEW_MATRIX) * NORMAL);
		float l = dot(c, vec3(0.299, 0.587, 0.114));
		float fio = sin(UV.x * 1900.0) * 0.5 + sin(UV.x * 760.0 + 1.3) * 0.5;
		float e = nw.y - vw.y * 0.45 + fio * 0.035;
		float faixa = smoothstep(0.42, 0.50, e) * (1.0 - smoothstep(0.56, 0.68, e));
		float fina = smoothstep(0.24, 0.28, e) * (1.0 - smoothstep(0.29, 0.34, e)) * 0.4;
		float ndv = clamp(dot(normalize(NORMAL), VIEW), 0.0, 1.0);
		vec3 alto = c * mix(1.9, 1.12, smoothstep(0.12, 0.5, l)) + vec3(0.10, 0.085, 0.07) * (0.5 + l);
		c = mix(c, alto, clamp((faixa + fina) * smoothstep(0.35, 0.7, ndv) * gloss, 0.0, 1.0));
		// nuca e parte de baixo mais fundas: o volume aparece sem riscar cada mecha
		c *= mix(vec3(0.66, 0.56, 0.62), vec3(1.0), smoothstep(-0.55, 0.35, nw.y + ndv * 0.35));
	}
#endif
	// panos quase brancos: seguram a luz do sol sem estourar
#ifndef FACE
	c *= 1.0 - 0.3 * smoothstep(0.45, 0.95, dot(c, vec3(0.2126, 0.7152, 0.0722)));
#endif
	float rim = 1.0 - clamp(dot(normalize(NORMAL), VIEW), 0.0, 1.0);
	vec3 emit = emission_color.rgb + c * smoothstep(0.6, 0.86, rim) * pop_rim;
	// piso de cor e borda clara por cima, como nos monstros (monster_paint): a pessoa se solta do chão nos mapas escuros
	float up = clamp((INV_VIEW_MATRIX * vec4(normalize(NORMAL), 0.0)).y * 0.5 + 0.5, 0.0, 1.0);
	emit += c * vec3(0.10, 0.095, 0.14);
#ifdef HAIR
	emit += c * smoothstep(0.6, 0.9, rim) * (0.04 + 0.2 * up);
#else
	emit += mix(c, vec3(1.0, 0.93, 0.78), 0.35) * smoothstep(0.55, 0.85, rim) * (0.04 + 0.16 * up);
#endif
#ifdef FACE
	// o rosto não ganha filete nas bochechas; íris e branco têm luz própria e o olho fica vivo na sombra
	emit = emission_color.rgb + c * vec3(0.10, 0.085, 0.085) + c * (mark.g * 0.42 + mark.b * 0.12);
#endif
	if (glow > 0.0) {
		float g = texture(region_tex, UV).r * (0.35 + 0.65 * smoothstep(0.35, 0.95, rim));
		emit += glow_color.rgb * glow * g * mix(1.0, 0.72 + 0.28 * sin(TIME * 2.6), pulse);
	}
#ifdef FX_BODY
	ALBEDO = fx_color(c) * (1.0 - fx_glow);
	EMISSION = emit + fx_edge.rgb * 1.6 * fx_glow;
#else
	ALBEDO = c;
	EMISSION = emit;
#endif
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	ALPHA_SCISSOR_THRESHOLD = alpha_cut;
	ALPHA = t.a;
}

#include "res://shaders/toon_light.gdshaderinc"
