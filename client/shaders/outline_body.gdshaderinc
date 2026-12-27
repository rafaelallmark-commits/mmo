// Contorno por casca invertida: desenha as faces de trás, infladas pela normal. Corpo de outline.gdshader e de
// outline_fx.gdshader (FX_BODY: o contorno some junto com o corpo que se desfaz em brasas).

uniform vec4 outline_color : source_color = vec4(0.17, 0.10, 0.075, 1.0);
uniform float thickness = 0.025;

#ifdef FX_BODY
#include "res://shaders/fx_body.gdshaderinc"
#endif

void vertex() {
	// fino e de largura quase constante na tela: thickness é o teto (metros do modelo); de perto afina
	float d = -(MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).z;
	float s = length(MODEL_MATRIX[0].xyz);
	float want = clamp(d * 0.00115, 0.0012, 0.02);
	// longe (mais de 40 m) some aos poucos: viraria um borrão escuro
	want *= 1.0 - smoothstep(38.0, 60.0, d);
	VERTEX += NORMAL * min(thickness * 1.6, want / max(s, 0.001));
}

void fragment() {
#ifdef FX_BODY
	float fx_glow = fx_cut((INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz);
	if (fx_glow < 0.0) {
		discard;
	}
	ALBEDO = mix(outline_color.rgb, fx_edge.rgb * 1.6, fx_glow);
#else
	ALBEDO = outline_color.rgb;
#endif
}
