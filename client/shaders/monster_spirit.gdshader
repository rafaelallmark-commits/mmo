shader_type spatial;
// Espíritos (D214): o mesmo modelo pintado, translúcido — corpo leitoso com a borda acesa, desfazendo-se nos pés.
render_mode blend_mix, depth_prepass_alpha, cull_back, unshaded, shadows_disabled;

uniform sampler2D albedo_tex : source_color, hint_default_white, filter_linear_mipmap, repeat_enable;
uniform sampler2D smoke_tex : source_color, hint_default_white, filter_linear_mipmap, repeat_enable;
uniform vec4 base : source_color = vec4(1.0);
uniform vec4 tint : source_color = vec4(0.6, 0.85, 1.0, 1.0);
uniform vec4 glow : source_color = vec4(1.0);
uniform float gain = 1.0;
uniform float level = 1.0;
uniform float fade_h = 0.5;   // altura (m) até onde os pés se desfazem
uniform vec3 sun_c = vec3(1.0, 0.95, 0.85);

varying vec3 wp;
varying vec3 wn;
varying float foot;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	foot = wp.y - NODE_POSITION_WORLD.y;
}

void fragment() {
	vec3 t = texture(albedo_tex, UV).rgb * base.rgb * gain;
	float l = sqrt(clamp(dot(t, vec3(0.3, 0.59, 0.11)), 0.0, 1.0));
	float fr = 1.0 - clamp(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0);
	float up = wn.y * 0.5 + 0.5;
	vec3 c = mix(tint.rgb * vec3(0.34, 0.36, 0.55), tint.rgb, smoothstep(0.1, 0.75, l * 0.75 + up * 0.35));
	c = mix(c, vec3(1.0, 0.98, 0.92), smoothstep(0.75, 1.1, l * 0.8 + up * 0.35) * 0.5);
	float edge = smoothstep(0.45, 0.95, fr);
	c = mix(c, glow.rgb, edge * 0.7);
	float sm = texture(smoke_tex, vec2(wp.x + wp.z, wp.y * 0.6 - TIME * 0.12) * 0.55).r;
	float feet = smoothstep(0.0, fade_h, foot + (sm - 0.5) * 0.4 * fade_h);
	ALBEDO = c * level * (0.85 + 0.3 * edge);
	ALPHA = clamp(mix(0.82, 1.0, edge) * mix(0.88, 1.0, sm) * feet, 0.0, 1.0);
}
