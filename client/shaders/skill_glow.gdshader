// Brilho macio das habilidades (D212, skill_fx.gd): esferas de clarão, núcleo de projétil e colunas de luz.
// Borda some pelo ângulo de visão (fresnel invertido), núcleo claro no centro e a cor da classe na borda; mistura
// normal (no chão claro do dia não vira um recorte branco chapado). "glow" > 0 empurra o núcleo acima de 1 (lugares
// escuros, onde a mistura normal sozinha fica opaca e sem luz). Sem textura (gl_compatibility).
shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec4 tint : source_color = vec4(1.0, 0.5, 0.2, 1.0);
uniform vec4 core : source_color = vec4(1.0, 0.95, 0.85, 1.0);
uniform float alpha = 1.0;
uniform float glow = 0.0;
uniform float soft = 1.6;

void fragment() {
	float facing = clamp(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0);
	float body = pow(facing, soft);
	vec3 col = mix(tint.rgb, core.rgb, pow(facing, 3.0) * 0.8);
	float lum = dot(col, vec3(0.299, 0.587, 0.114));
	col = mix(vec3(lum), col, 1.4);
	ALBEDO = clamp(col * (1.0 + glow * body), 0.0, 2.0);
	ALPHA = clamp(body * alpha, 0.0, 1.0);
}
