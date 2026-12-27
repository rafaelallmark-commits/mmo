// Tufos de grama do kit (MultiMesh): a raiz tem a cor do chão naquele ponto (chao_cor) e a ponta a mesma tinta mais
// clara; a normal é a do chão, então o tufo recebe a luz e a sombra como se fosse parte dele. Vento em ondas largas.
// Longe da câmera o tufo encolhe até sumir no chão, que tem a mesma cor (sem estalo).
shader_type spatial;
render_mode cull_disabled, specular_disabled;

#include "res://shaders/chao_cor.gdshaderinc"
#include "res://shaders/luz_pintada.gdshaderinc"

uniform float altura = 1.3;
uniform float vento = 0.16;
uniform float longe = 46.0;

varying float ponta;
varying flat vec2 raiz;
varying flat float tom;

void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz;
	raiz = o.xz;
	tom = hash_c(floor(o.xz * 7.0));
	ponta = clamp(VERTEX.y / altura, 0.0, 1.0);
	float d = distance(CAMERA_POSITION_WORLD, o);
	float k = 1.0 - smoothstep(longe * 0.62, longe, d + tom * 6.0);
	if (k < 0.04) { k = 0.0; }   // um ponto só: nada a desenhar
	VERTEX *= vec3(k, k, k);
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float onda = ruido(o.xz * 0.11 - vec2(TIME * 0.55, TIME * 0.3));
	float t = TIME * 1.9 + o.x * 0.5 + o.z * 0.35;
	float dobra = (onda - 0.35) * 1.5 + sin(t) * 0.25;
	w.xz += vec2(0.9, 0.45) * dobra * vento * ponta * ponta * k;
	w.y -= abs(dobra) * vento * 0.35 * ponta * ponta * k;
	VERTEX = (inverse(MODEL_MATRIX) * vec4(w, 1.0)).xyz;
	NORMAL = normalize(inverse(mat3(MODEL_MATRIX)) * normalize(vec3(0.18 * dobra, 1.0, 0.0)));
}

void fragment() {
	// a grama do kit vem com dupla face: a normal não vira nas costas da folha
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	float pt = ponta > 0.0 ? min(ponta, 1.0) : 0.0;   // também barra NaN de folha fininha longe
	vec3 c = cor_grama(raiz, mix(-0.35, 1.0, smoothstep(0.0, 1.0, pt)) + (tom - 0.5) * 0.5);
	c *= mix(vec3(0.86, 0.90, 0.95), vec3(1.10, 1.08, 1.0), pt);
	ALBEDO = c;
	ROUGHNESS = 1.0;
}
