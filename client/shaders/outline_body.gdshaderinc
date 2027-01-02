// Contorno por casca invertida: desenha as faces de trás, infladas pela normal. Corpo de outline.gdshader e de
// outline_fx.gdshader (FX_BODY: o contorno some junto com o corpo que se desfaz em brasas).

uniform vec4 outline_color : source_color = vec4(0.17, 0.10, 0.075, 1.0);
uniform float thickness = 0.025;
// recuo (metros): a casca vai para trás na linha do olhar, e o traço só aparece na silhueta, não em cada mecha ou dobra
uniform float recuo = 0.0;
// traço na cor do lugar: a da textura, mais escura e mais quente (local_mix 0 = outline_color)
uniform float local_mix = 0.0;
uniform vec4 local_tint : source_color = vec4(1.0);
uniform sampler2D local_tex : source_color, filter_linear_mipmap, repeat_enable, hint_default_white;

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
	if (recuo > 0.0) {
		vec3 olho = (inverse(MODELVIEW_MATRIX) * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
		VERTEX += normalize(VERTEX - olho) * recuo;
	}
	if (IN_SHADOW_PASS) { VERTEX = vec3(0.0); }   // a casca do traço não faz sombra
}

void fragment() {
	vec3 traco = outline_color.rgb;
	if (local_mix > 0.0) {
		vec4 lt = texture(local_tex, UV);
		if (lt.a < 0.4) {
			discard;
		}
		vec3 lc = lt.rgb * local_tint.rgb;
		traco = mix(traco, lc * vec3(0.30, 0.20, 0.22) + vec3(0.012, 0.006, 0.008), local_mix);
	}
#ifdef FX_BODY
	float fx_glow = fx_cut((INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz);
	if (fx_glow < 0.0) {
		discard;
	}
	ALBEDO = mix(traco, fx_edge.rgb * 1.6, fx_glow);
#else
	ALBEDO = traco;
#endif
}
