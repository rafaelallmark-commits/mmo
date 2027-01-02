// Sprite pintado dos efeitos (skill_fx.gd e vfx.gd): as formas vêm das texturas em tons de cinza de assets/fx/ (Kenney
// Particle Pack, CC0); aqui só a cor. O valor da textura vira três tons macios, como guache: borda (a cor da classe
// puxada para o violeta), corpo (a cor da classe) e miolo claro. Serve a malhas soltas e a partículas (COLOR e
// INSTANCE_CUSTOM). facing: 0 = sempre de frente para a câmera, 1 = gira só em volta do próprio eixo Y (fitas, raios,
// colunas), 2 = parado como a malha está.
shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;

uniform sampler2D tex : filter_linear_mipmap, repeat_disable, hint_default_white;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
uniform vec4 tint : source_color = vec4(1.0, 0.5, 0.2, 1.0);
uniform vec4 core : source_color = vec4(1.0, 0.95, 0.85, 1.0);
uniform vec4 edge : source_color = vec4(0.5, 0.25, 0.4, 1.0);
uniform float alpha = 1.0;
uniform float glow = 0.0;       // lugares escuros: empurra o miolo acima de 1
uniform float dissolve = 0.0;   // come a forma pela borda fraca da textura
uniform float body = 1.0;       // < 1: fumaça e poeira, sem miolo claro
uniform float soft_depth = 0.35; // some ao encostar no chão ou num corpo (m)
uniform int facing = 0;
uniform float roll = 0.0;
uniform bool flip_v = false;
uniform float rise = 0.0;       // o que brota do chão: claro no pé, a cor da classe no meio e a borda funda na ponta

varying float v_alpha;

void vertex() {
	vec3 sc = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
	if (facing == 0) {
		float a = INSTANCE_CUSTOM.x + roll;
		vec2 p = VERTEX.xy * sc.xy;
		p = vec2(p.x * cos(a) - p.y * sin(a), p.x * sin(a) + p.y * cos(a));
		vec3 w = MODEL_MATRIX[3].xyz + normalize(INV_VIEW_MATRIX[0].xyz) * p.x + normalize(INV_VIEW_MATRIX[1].xyz) * p.y;
		MODELVIEW_MATRIX = VIEW_MATRIX;
		VERTEX = w;
	} else if (facing == 1) {
		vec3 ax = MODEL_MATRIX[1].xyz / max(sc.y, 1e-5);
		vec3 c = MODEL_MATRIX[3].xyz;
		vec3 side = cross(ax, INV_VIEW_MATRIX[3].xyz - c);
		// escala negativa em X espelha o desenho (length perde o sinal; determinante guarda)
		side = length(side) > 1e-4 ? normalize(side) : normalize(INV_VIEW_MATRIX[0].xyz);
		MODELVIEW_MATRIX = VIEW_MATRIX;
		VERTEX = c + side * VERTEX.x * sc.x * (determinant(mat3(MODEL_MATRIX)) < 0.0 ? -1.0 : 1.0) + ax * VERTEX.y * sc.y;
	}
	v_alpha = COLOR.a;
}

void fragment() {
	vec2 uv = flip_v ? vec2(UV.x, 1.0 - UV.y) : UV;
	float v = texture(tex, uv).r;
	vec3 col = mix(edge.rgb, tint.rgb, smoothstep(0.08, 0.34, v));
	float hot = smoothstep(0.52, 0.86, v) * body;
	col = mix(col, core.rgb, hot);
	float a = v * 1.35;
	if (rise > 0.0) {
		float up = smoothstep(0.72, 0.18, UV.y);
		vec3 grow = mix(core.rgb, tint.rgb, smoothstep(0.1, 0.55, up));
		grow = mix(grow, mix(tint.rgb, edge.rgb, 0.6), smoothstep(0.6, 1.0, up));
		col = mix(col, grow, 0.85 * rise);
		a *= mix(1.0, 0.45, up);
	}
	if (dissolve > 0.0) {
		a *= smoothstep(dissolve, dissolve + 0.22, v + 0.02);
	}
	float d = texture(depth_tex, SCREEN_UV).r;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	vec4 vp = INV_PROJECTION_MATRIX * vec4(vec3(SCREEN_UV, d) * 2.0 - 1.0, 1.0);
#else
	vec4 vp = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, d, 1.0);
#endif
	float gap = VERTEX.z - vp.z / vp.w;
	a *= clamp(gap / max(soft_depth, 0.01), 0.0, 1.0);
	ALBEDO = col * (1.0 + (0.12 + glow) * hot);
	ALPHA = clamp(a, 0.0, 1.0) * alpha * v_alpha;
}
