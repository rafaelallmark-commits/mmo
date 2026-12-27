// Sobrancelhas e cílios por cima da franja, meio transparentes: a mesma malha do rosto desenhada de novo, só o traço
// (cor do vértice R), puxada para perto da câmera na linha do olhar.
shader_type spatial;
render_mode unshaded, cull_back, depth_draw_never, blend_mix, shadows_disabled, fog_disabled;
#define FX_BODY
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic;
uniform vec4 albedo : source_color = vec4(1.0);
uniform float frente = 0.05;
uniform float forca = 0.8;
#include "res://shaders/fx_body.gdshaderinc"

void vertex() {
	vec3 olho = (inverse(MODELVIEW_MATRIX) * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	vec3 v = normalize(olho - VERTEX);
	// some de lado e de costas, e nas peças que não são traço
	COLOR.a = smoothstep(0.15, 0.5, dot(normalize(NORMAL), v)) * step(0.5, COLOR.r);
	VERTEX = COLOR.r > 0.5 ? VERTEX + v * frente : vec3(0.0);
}

void fragment() {
	if (fx_cut((INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz) < 0.0) {
		discard;
	}
	vec4 t = texture(albedo_tex, UV) * albedo;
	ALBEDO = t.rgb * 0.8;
	ALPHA = t.a * COLOR.a * forca;
}
