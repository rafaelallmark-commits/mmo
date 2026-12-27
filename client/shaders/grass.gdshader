// Tufos de grama do kit (MultiMesh): a raiz tem a cor do chão naquele ponto (chao_cor) e a ponta a mesma tinta mais
// clara; a normal é a do chão, então o tufo recebe a luz e a sombra como se fosse parte dele. Vento em ondas largas.
// Longe da câmera o tufo encolhe até sumir no chão, que tem a mesma cor (sem estalo).
shader_type spatial;
render_mode cull_disabled, specular_disabled, world_vertex_coords;

#include "res://shaders/chao_cor.gdshaderinc"
#include "res://shaders/luz_pintada.gdshaderinc"

uniform float altura = 1.3;
uniform float vento = 0.16;
uniform float longe = 46.0;

varying float ponta;
varying flat vec4 raiz;   // mancha, clareira florida e sorteio do tufo: contados uma vez por vértice, não por ponto da tela

void vertex() {
	// world_vertex_coords: VERTEX já vem no mundo, sem inverter a matriz do tufo
	vec3 o = MODEL_MATRIX[3].xyz;
	float tom = hash_c(floor(o.xz * 7.0));
	raiz = vec4(mancha(o.xz), florida(o.xz), tom, campo(o.xz));
	ponta = clamp((VERTEX.y - o.y) / (altura * length(MODEL_MATRIX[1].xyz)), 0.0, 1.0);
	float k = 1.0 - smoothstep(longe * 0.62, longe, distance(CAMERA_POSITION_WORLD, o) + tom * 6.0);
	if (k < 0.04) { k = 0.0; }   // um ponto só: nada a desenhar
	float onda = ruido(o.xz * 0.11 - vec2(TIME * 0.55, TIME * 0.3));
	float dobra = ((onda - 0.35) * 1.5 + sin(TIME * 1.9 + o.x * 0.5 + o.z * 0.35) * 0.25) * vento * ponta * ponta;
	VERTEX = o + (VERTEX - o + vec3(0.9 * dobra, -0.35 * abs(dobra), 0.45 * dobra)) * k;
	NORMAL = vec3(0.0, 1.0, 0.0);
}

void fragment() {
	// a grama do kit vem com dupla face: a normal não vira nas costas da folha
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	float pt = ponta > 0.0 ? min(ponta, 1.0) : 0.0;   // também barra NaN de folha fininha longe
	float tt = mix(-0.75, 1.15, smoothstep(0.0, 1.0, pt)) + (raiz.z - 0.5) * 0.8;
	vec3 c = com_campo(tinta_grama(raiz.x, raiz.y, tt), raiz.w, tt);
	c *= mix(vec3(0.52, 0.60, 0.66), vec3(1.22, 1.17, 0.98), smoothstep(0.0, 0.85, pt)) * mix(0.88, 1.12, raiz.z);
	ALBEDO = c;
	ROUGHNESS = 1.0;
}
