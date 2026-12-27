// Peças entre a câmera e o personagem ficam "vazadas" (padrão de pontos), para nunca esconder
// quem está jogando. focus_pos é publicado por world.gd a cada quadro.
global uniform vec3 focus_pos;

// Saída limpa, sem pontilhado: a peça que tapa o personagem perde cobertura (alpha_to_coverage do MSAA 4x). Todas as
// folhas da copa ficam na mesma fração das amostras, então a copa vira um véu liso em vez de um emaranhado de camadas.
const float VEU = 0.25;   // o que sobra da copa ou do telhado na frente de quem joga
// Só frações cheias das 4 amostras: no meio-termo o driver pontilha a cobertura.
float degrau4(float a) { return floor(clamp(a, 0.0, 1.0) * 4.0 + 0.5) * 0.25; }

// Bayer 8x8 (64 níveis) pela recursão do 2x2: vazado mais fino que o 4x4 de antes (D191)
float bayer2(vec2 a) {
	a = floor(a);
	return fract(a.x / 2.0 + a.y * a.y * 0.75);
}
float bayer8(vec2 a) {
	return bayer2(0.25 * a) * 0.0625 + bayer2(0.5 * a) * 0.25 + bayer2(a);
}

// O vazado é um funil: largo perto da câmera (copas, telhados e paredões que tapariam a tela) e justo no personagem.
float occluder_fade(vec3 wp, vec3 cam) {
	vec3 tgt = focus_pos + vec3(0.0, 1.1, 0.0);
	vec3 seg = tgt - cam;
	float len = length(seg);
	if (len < 0.01) {
		return 0.0;
	}
	vec3 dirv = seg / len;
	float proj = dot(wp - cam, dirv);
	if (proj <= 0.0 || proj > len - 0.9) {
		return 0.0;
	}
	float dist = length((wp - cam) - dirv * proj);
	// telhado, torre e copa (acima da cabeça) abrem mais que a parede: o beiral some antes de cobrir quem joga
	float cima = smoothstep(2.0, 4.0, wp.y - focus_pos.y);
	float r = mix(mix(3.2, 2.3, proj / len), mix(6.2, 4.4, proj / len), cima);
	float fade = 0.0;
	if (dist < r) {
		fade = (1.0 - smoothstep(r * 0.55, r, dist)) * smoothstep(len - 0.9, len - 2.5, proj);
	}
	// colado na câmera: some por inteiro
	fade = max(fade, 1.0 - smoothstep(3.0, 6.0, proj));
	return clamp(fade * mix(0.9, 1.0, cima), 0.0, 1.0);
}

// Copa inteira entre a câmera e o personagem: 0..1 pela distância do centro dela até a linha do olhar.
float occluder_whole(vec3 centro, float raio, vec3 cam) {
	vec3 tgt = focus_pos + vec3(0.0, 1.1, 0.0);
	vec3 seg = tgt - cam;
	float len = max(length(seg), 0.01);
	vec3 dirv = seg / len;
	float proj = dot(centro - cam, dirv);
	if (proj <= 0.0 || proj > len - 0.5) {
		return 0.0;
	}
	float dist = length((centro - cam) - dirv * proj);
	return 1.0 - smoothstep(raio * 0.8, raio * 1.35, dist);
}
