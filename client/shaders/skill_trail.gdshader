// Rastro de golpe das habilidades (skill_fx.gd): fita em arco, reta ou presa ao gume da arma, com UV.x ao longo
// (0 = cauda, 1 = ponta) e UV.y de través. O traço é a pincelada de uma textura de assets/fx/ (Kenney, CC0), esticada
// ao longo da fita; a ponta avança com "head", a cauda some em "tail_len" e "dissolve" come a fita pela textura de
// fumaça. Cor em três tons macios, como o sprite (skill_glow.gdshader).
shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;

uniform sampler2D tex : filter_linear_mipmap, repeat_disable, hint_default_white;
uniform sampler2D grain : filter_linear_mipmap, repeat_enable, hint_default_white;
uniform vec4 tint : source_color = vec4(1.0, 0.6, 0.2, 1.0);
uniform vec4 core : source_color = vec4(1.0, 0.95, 0.85, 1.0);
uniform vec4 edge : source_color = vec4(0.5, 0.25, 0.4, 1.0);
uniform float head = 1.0;
uniform float tail_len = 0.7;
uniform float dissolve = 0.0;
uniform float seed = 0.0;
uniform float energy = 1.0;
uniform float alpha = 1.0;
uniform float bow = 0.0;   // 1: gume no lado de fora (arcos): a pincelada encosta na borda externa

void fragment() {
	float along = clamp((UV.x - (head - tail_len)) / max(tail_len, 0.001), 0.0, 1.0) * step(UV.x, head);
	float y = mix(UV.y, pow(UV.y, 2.2), bow);
	// a pincelada (vertical na textura, miolo no meio) deitada ao longo da fita; ocupa a largura toda
	float stroke = texture(tex, vec2(0.5 + (y - 0.5) * 0.36, 1.0 - clamp(along, 0.02, 0.98))).r;
	float hair = texture(grain, vec2(y * 0.55 + seed, UV.x * 0.16 + seed * 0.37)).r;
	float taper = smoothstep(0.0, 0.75, along) * (1.0 - smoothstep(0.97, 1.0, along));
	float width = smoothstep(0.0, 0.35, UV.y) * (1.0 - smoothstep(mix(0.65, 0.93, bow), 1.0, UV.y));
	float v = clamp(max(stroke, 0.55 * width) * mix(0.55, 1.25, hair) * 1.25, 0.0, 1.0) * taper * width;
	if (dissolve > 0.0) {
		v *= smoothstep(dissolve - 0.12, dissolve + 0.1, hair * 0.85 + 0.1 * along);
	}
	vec3 col = mix(edge.rgb, tint.rgb, smoothstep(0.08, 0.32, v));
	float hot = smoothstep(0.5, 0.85, v);
	col = mix(col, core.rgb, hot);
	ALBEDO = col * mix(1.0, energy, hot);
	ALPHA = clamp(v * 1.5, 0.0, 1.0) * alpha * COLOR.a;
}
