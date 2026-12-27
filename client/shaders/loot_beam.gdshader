// Coluna de luz do saque no chão (D192, etapa 3): cilindro aberto, aditivo, na cor da raridade; forte no chão e
// sumindo para cima (UV.y = 0 no topo do CylinderMesh, 1 embaixo). O feixe é a pincelada de luz de assets/fx/
// (Kenney, CC0) correndo devagar para cima.
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform sampler2D tex : source_color, filter_linear_mipmap, repeat_disable, hint_default_white;
uniform vec4 color : source_color = vec4(1.0, 0.7, 0.3, 1.0);
uniform float strength = 0.6;

void fragment() {
	float up = pow(clamp(UV.y, 0.0, 1.0), 1.4);
	float facing = abs(dot(normalize(NORMAL), normalize(VIEW)));
	float core = smoothstep(0.15, 1.0, facing);
	float motes = texture(tex, vec2(0.25 + 0.5 * fract(UV.x * 2.0), fract(UV.y * 0.6 + TIME * 0.12))).r;
	ALBEDO = mix(color.rgb, vec3(1.0, 0.96, 0.85), 0.35 * core * up) * strength * up * core * (0.7 + 0.8 * motes);
}
