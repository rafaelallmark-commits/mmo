// Luz pintada do cenário (D214): duas faixas macias de sol, sombra colorida (a cor da sombra vem do ambiente
// violeta-azulado do mapa, nunca preto), um fio quente na passagem luz/sombra, como pincelada úmida, e um
// contraluz leve. Usada por toda peça de cenário, pelo chão e pela folhagem.
// Não multiplicar por ALBEDO aqui: o motor já multiplica a luz difusa pelo albedo no fim.
uniform float borda = 0.22;      // contraluz
uniform float banda_dura = 1.0;  // 1 = faixas; 0 = Lambert macio (grama e chão)

float faixa_sol(float ndl) {
	float b = smoothstep(-0.22, 0.10, ndl) * 0.42 + smoothstep(0.22, 0.62, ndl) * 0.58;
	return mix(clamp(ndl * 0.8 + 0.2, 0.0, 1.0), b, banda_dura);
}

void light() {
	float ndl = dot(NORMAL, LIGHT);
	vec3 lc = LIGHT_COLOR / PI;
	vec3 soma;
	if (LIGHT_IS_DIRECTIONAL) {
		float l = faixa_sol(ndl) * smoothstep(0.02, 0.9, ATTENUATION);
		soma = lc * l;
		soma += lc * vec3(0.16, 0.05, 0.07) * (4.0 * l * (1.0 - l));
		float r = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
		soma += lc * borda * smoothstep(0.55, 0.95, r) * (0.35 + 0.65 * l);
	} else {
		soma = lc * smoothstep(-0.25, 0.7, ndl) * ATTENUATION;
	}
	// triângulo degenerado ou fino como um fio, bem longe: a conta vira NaN e o brilho espalha um clarão branco
	if (!(soma.r + soma.g + soma.b < 1e4)) { soma = vec3(0.0); }
	DIFFUSE_LIGHT += soma;
}
