// Brasa viva (D220): textura pintada à mão (Lava, de Chloe Wolfe, CC-BY 3.0) que escorre devagar em duas camadas. O
// que é laranja na pintura vira luz; a crosta fica escura e quente. Clareia perto da margem, onde encosta na pedra.
shader_type spatial;
render_mode unshaded, depth_draw_always;

uniform sampler2D tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D prof : hint_depth_texture, filter_nearest, repeat_disable;
uniform vec3 crosta : source_color = vec3(0.42, 0.17, 0.12);
uniform float forca = 1.35;
uniform float escala = 0.10;
varying vec3 wpos;

void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }

void fragment() {
	vec2 p = wpos.xz * escala;
	vec2 torce = vec2(sin(p.y * 5.0 + TIME * 0.25), cos(p.x * 4.0 - TIME * 0.2)) * 0.03;
	vec3 a = texture(tex, p + torce + vec2(0.004, 0.016) * TIME).rgb;
	vec3 b = texture(tex, p.yx * 1.7 - torce - vec2(0.012, 0.0) * TIME).rgb;
	float q = max(smoothstep(0.25, 0.95, a.r - a.b * 0.7), 0.55 * smoothstep(0.3, 1.0, b.r - b.b * 0.7));
	// correntes largas: trechos mais quentes entre placas de crosta
	float veio = sin(wpos.x * 0.21 + sin(wpos.z * 0.17 + TIME * 0.05) * 2.2) * sin(wpos.z * 0.19 + sin(wpos.x * 0.13) * 2.0);
	q = clamp(q + smoothstep(0.1, 0.9, veio) * 0.45, 0.0, 1.0);
	q *= 0.85 + 0.15 * sin(TIME * 1.3 + wpos.x * 0.4 + wpos.z * 0.3);
	float z = texture(prof, SCREEN_UV).x;
	vec4 v = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, z, 1.0);
	vec3 fundo = (INV_VIEW_MATRIX * vec4(v.xyz / v.w, 1.0)).xyz;
	float margem = 1.0 - smoothstep(0.02, 0.5, wpos.y - fundo.y);
	q = clamp(q + margem * 0.55, 0.0, 1.0);
	vec3 c = mix(crosta * (0.7 + 0.6 * a.g), vec3(0.92, 0.22, 0.06), smoothstep(0.05, 0.45, q));
	c = mix(c, vec3(1.0, 0.66, 0.22), smoothstep(0.42, 0.95, q));
	c *= mix(1.0, forca, q);
	ALBEDO = (c.r + c.g + c.b < 20.0) ? c : crosta;
}
