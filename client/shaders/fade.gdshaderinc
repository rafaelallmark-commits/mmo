// Peças entre a câmera e o personagem ficam "vazadas" (padrão de pontos), para nunca esconder
// quem está jogando. focus_pos é publicado por world.gd a cada quadro.
global uniform vec3 focus_pos;

// Bayer 8x8 (64 níveis) pela recursão do 2x2: vazado mais fino que o 4x4 de antes (D191)
float bayer2(vec2 a) {
	a = floor(a);
	return fract(a.x / 2.0 + a.y * a.y * 0.75);
}
float bayer8(vec2 a) {
	return bayer2(0.25 * a) * 0.0625 + bayer2(0.5 * a) * 0.25 + bayer2(a);
}

bool occluder_cut(vec3 wp, vec3 cam, vec4 fragcoord) {
	vec3 tgt = focus_pos + vec3(0.0, 1.1, 0.0);
	vec3 seg = tgt - cam;
	float len = length(seg);
	if (len < 0.01) {
		return false;
	}
	vec3 dirv = seg / len;
	float proj = dot(wp - cam, dirv);
	if (proj <= 0.0 || proj > len - 0.9) {
		return false;
	}
	float dist = length((wp - cam) - dirv * proj);
	float r = 2.1;
	if (dist >= r) {
		return false;
	}
	float fade = (1.0 - smoothstep(r * 0.45, r, dist)) * smoothstep(len - 0.9, len - 2.5, proj);
	return fade * 0.8 > bayer8(fragcoord.xy) + 0.5 / 64.0;
}
