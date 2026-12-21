// Coluna de luz do saque no chão (D192, etapa 3): cilindro aberto, aditivo, na cor da raridade; forte no chão e
// sumindo para cima (UV.y = 0 no topo do CylinderMesh, 1 embaixo). Uma chamada de desenho, sem textura.
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform vec4 color : source_color = vec4(1.0, 0.7, 0.3, 1.0);
uniform float strength = 0.6;

void fragment() {
	float up = 0.12 + 0.88 * pow(clamp(UV.y, 0.0, 1.0), 1.3);
	// mais forte nas bordas do cilindro (visto de lado), como um feixe
	float edge = 1.0 - abs(dot(NORMAL, VIEW));
	ALBEDO = color.rgb * strength * 1.6 * up * (0.5 + 0.5 * edge);
}
