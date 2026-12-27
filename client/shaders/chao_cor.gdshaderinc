// Cor da grama pelo lugar no mundo: a mesma conta no chão (terrain) e nas folhas de grama (grass), para o tufo
// nascer da cor do chão e a relva parecer uma mancha de tinta só.
uniform vec3 grama_sombra : source_color = vec3(0.16, 0.36, 0.24);
uniform vec3 grama_meio : source_color = vec3(0.36, 0.55, 0.22);
uniform vec3 grama_luz : source_color = vec3(0.62, 0.74, 0.30);
uniform vec3 grama_flor : source_color = vec3(0.80, 0.78, 0.38);

global uniform sampler2D ruido_tex : filter_linear, repeat_enable;
float hash_c(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float ruido(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
#ifdef RUIDO_CONTA
	// só o medidor (custo.gd) usa: a conta de antes, para comparar o tempo
	return mix(mix(hash_c(i), hash_c(i + vec2(1.0, 0.0)), u.x), mix(hash_c(i + vec2(0.0, 1.0)), hash_c(i + vec2(1.0, 1.0)), u.x), u.y);
#else
	// D227: os quatro sorteios vêm prontos de uma textura (ruido_valor.png, 256 x 256) e a placa faz a mistura: uma
	// leitura no lugar de quatro senos; o chão chama isto umas 15 vezes por ponto da tela
	return textureLod(ruido_tex, (i + u + 0.5) / 256.0, 0.0).r;
#endif
}
// 0..1 manchas largas (dezenas de metros) e médias (poucos metros)
float mancha(vec2 p) {
	return ruido(p * 0.045 + 3.7) * 0.6 + ruido(mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) * p * 0.16) * 0.4;
}
// clareira florida: 0..1 em manchas largas
float florida(vec2 p) { return smoothstep(0.62, 0.85, ruido(p * 0.06 + 40.0)) * 0.45; }
// t: claro/escuro local (textura no chão, altura da folha na grama), -1..1; m = mancha(p), fl = florida(p)
uniform vec3 grama_alt : source_color = vec3(0.6, 0.6, 0.3);   // segundo campo do mapa (capim dourado, urze, musgo)
uniform float grama_alt_f = 0.0;
float campo(vec2 p) { return smoothstep(0.50, 0.72, ruido(p * 0.028 + 91.0) + (ruido(p * 0.22) - 0.5) * 0.16) * grama_alt_f; }
vec3 tinta_grama(float m, float fl, float t) {
	float k = clamp(m * 0.92 + 0.10 + t * 0.32, 0.0, 1.0);
	vec3 c = mix(grama_sombra, grama_meio, smoothstep(0.12, 0.5, k));
	c = mix(c, grama_luz, smoothstep(0.5, 0.88, k));
	return mix(c, grama_flor, fl * smoothstep(0.35, 0.7, k));
}
vec3 com_campo(vec3 c, float k, float t) { return mix(c, grama_alt * (1.0 + t * 0.35), k); }
vec3 cor_grama(vec2 p, float t) { return com_campo(tinta_grama(mancha(p), florida(p), t), campo(p), t); }
