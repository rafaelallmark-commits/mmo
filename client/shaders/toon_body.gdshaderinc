// Sombreamento em faixas (cel shading) com sombra colorida e luz de borda. Corpo de toon.gdshader e de
// toon_fx.gdshader (este com os efeitos do corpo de um personagem, FX_BODY: fx_body.gdshaderinc). Com VERTEX_COLOR
// (toon_vc.gdshader e toon_vc_fx.gdshader, D192), a cor vem da cor de vértice das peças assadas (Gear.bake),
// multiplicada por albedo; COLOR.a marca o gume, que brilha com o refino +4..+6 (glow, glow_color).

uniform vec4 albedo : source_color = vec4(1.0);
uniform vec4 shade_tint : source_color = vec4(0.50, 0.44, 0.64, 1.0);
uniform float lit_level = 0.78;
uniform float threshold = 0.48;
uniform float softness = 0.03;
uniform vec4 rim_color : source_color = vec4(1.0, 0.94, 0.82, 1.0);
uniform float rim_strength = 0.45;
uniform vec4 emission : source_color = vec4(0.0, 0.0, 0.0, 1.0);
// D199: contorno de leitura. Borda clara pelo ângulo de visão, também no lado da sombra, que
// destaca personagens e monstros do chão (Art.toon liga em quem tem contorno; cenário fica em 0).
uniform float pop_rim = 0.0;
uniform vec4 pop_color : source_color = vec4(0.85, 0.88, 1.0, 1.0);
#ifdef VERTEX_COLOR
uniform float emit_gain = 0.0;     // superfície dos cristais: emissão = cor do vértice × ganho
uniform vec4 glow_color : source_color = vec4(0.5, 0.91, 0.88, 1.0);
uniform float glow = 0.0;          // brilho do gume (refino +4..+6), só onde COLOR.a = 1
uniform float pulse = 0.0;         // 1: o brilho do gume pulsa (fora do modo leve)
#endif

#ifdef FX_BODY
#include "res://shaders/fx_body.gdshaderinc"
#endif

#ifdef SPIN
// foco da mão secundária (toon_vc_spin, D192): o cristal e os anéis giram em volta do eixo Y da peça, sem custo de CPU
uniform float spin_speed = 1.3;
void vertex() {
	float a = TIME * spin_speed;
	mat2 r = mat2(vec2(cos(a), -sin(a)), vec2(sin(a), cos(a)));
	VERTEX.xz = r * VERTEX.xz;
	NORMAL.xz = r * NORMAL.xz;
}
#endif

void fragment() {
#ifdef VERTEX_COLOR
	vec3 base = albedo.rgb * COLOR.rgb;
	// COLOR.a: 0 parte comum; 1 gume (brilho do refino); 0,5 parte que brilha sozinha (peças de armadura assadas
	// numa superfície só, Gear.piece: gemas, brasas e filetes sem precisar de uma superfície própria)
	float self_emit = step(0.25, COLOR.a) * step(COLOR.a, 0.75);
	float g = glow * step(0.75, COLOR.a) * (1.0 - pulse * 0.35 * (0.5 + 0.5 * sin(TIME * 2.6)));
	vec3 emit = emission.rgb + base * (emit_gain + self_emit * 1.1) + glow_color.rgb * g;
#else
	vec3 base = albedo.rgb;
	vec3 emit = emission.rgb;
#endif
	emit += pop_color.rgb * pop_rim * smoothstep(0.58, 0.78, 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0));
#ifdef FX_BODY
	float fx_glow = fx_cut((INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz);
	if (fx_glow < 0.0) {
		discard;
	}
	ALBEDO = fx_color(base) * (1.0 - fx_glow);
	EMISSION = emit + fx_edge.rgb * fx_glow * 1.6;
#else
	ALBEDO = base;
	EMISSION = emit;
#endif
}

void light() {
	float ndl = dot(NORMAL, LIGHT) * 0.5 + 0.5;
	float lit = smoothstep(threshold - softness, threshold + softness, ndl);
	// Sol: ATTENUATION é a sombra, e o degrau a deixa dura. Luz pontual (fogueira, alarme do Custódio): ATTENUATION
	// é o decaimento com a distância; a contribuição inteira decai com ele em 3 faixas (D190). Antes o degrau virava
	// um disco de luz cheia perto da lâmpada e uma lavagem de shade_tint igual no resto do alcance.
	float fall = 1.0;
	if (LIGHT_IS_DIRECTIONAL) {
		lit *= step(0.35, ATTENUATION);
	} else {
		fall = ceil(clamp(ATTENUATION, 0.0, 1.0) * 3.0) / 3.0;
	}
	vec3 band = mix(shade_tint.rgb * lit_level, vec3(lit_level), lit);
	DIFFUSE_LIGHT += ALBEDO * band * LIGHT_COLOR * fall / PI;
	float rim = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	rim = smoothstep(0.62, 0.68, rim) * lit;
	DIFFUSE_LIGHT += rim * rim_color.rgb * rim_strength * LIGHT_COLOR * fall / PI;
}
