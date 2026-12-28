shader_type spatial;
// Contorno fino dos monstros (D218): a casca de trás um pouco inflada, marrom-escura (dourada-escura na elite).
render_mode unshaded, cull_front, shadows_disabled;

uniform vec4 line : source_color = vec4(0.17, 0.10, 0.09, 1.0);
uniform float width = 1.5;      // pixels a 1080p
uniform float far_m = 46.0;     // some de longe

void vertex() {
	vec4 clip = PROJECTION_MATRIX * (MODELVIEW_MATRIX * vec4(VERTEX, 1.0));
	vec3 n = normalize(MODELVIEW_NORMAL_MATRIX * NORMAL);
	vec2 off = normalize((PROJECTION_MATRIX * vec4(n, 0.0)).xy + vec2(1e-5));
	float d = clip.w;
	// de perto a linha engrossa pouco; de longe afina com a distância
	float px = width * clamp(20.0 / max(d, 0.1), 0.6, 1.7) * (VIEWPORT_SIZE.y / 1080.0);
	clip.xy += off * px * 2.0 / VIEWPORT_SIZE * clip.w * min(1.0, length(n.xy) * 1.6);
	POSITION = d > far_m || IN_SHADOW_PASS ? vec4(0.0, 0.0, -10.0, 1.0) : clip;
}

void fragment() {
	ALBEDO = line.rgb;
}
