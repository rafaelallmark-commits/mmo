// Modelos prontos do cenário (kits CC0 da Kenney, D200): o mesmo cel shading de toon_lit, com a
// cor vinda da textura-paleta do kit (colormap) ou da cor do material, um tom por mapa e balanço
// leve de folhagem.
shader_type spatial;
render_mode specular_schlick_ggx;

#include "res://shaders/fade.gdshaderinc"

uniform vec4 albedo : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform sampler2D tex : source_color, filter_linear_mipmap;
uniform bool use_tex = false;
uniform float saturation = 1.0; // < 1 apaga as cores vivas do kit antes do tom do mapa
uniform vec4 emission : source_color = vec4(0.0, 0.0, 0.0, 1.0);
uniform float var_amount = 0.07;
uniform bool fade_enabled = true;
uniform float sway = 0.0;
uniform vec4 shadow_fill : source_color = vec4(0.24, 0.25, 0.27, 1.0);
uniform float light_scale = 0.5;

varying vec3 inst_pos;
varying vec3 wpos;

void vertex() {
	inst_pos = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	if (sway > 0.0) {
		float ph = inst_pos.x * 0.37 + inst_pos.z * 0.23;
		float k = max(VERTEX.y, 0.0);
		VERTEX.x += sin(TIME * 1.3 + ph) * sway * k * k;
		VERTEX.z += cos(TIME * 1.1 + ph * 1.3) * sway * 0.6 * k * k;
	}
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	if (fade_enabled && occluder_cut(wpos, CAMERA_POSITION_WORLD, FRAGCOORD)) {
		discard;
	}
	float v = fract(sin(dot(inst_pos.xz, vec2(12.9898, 78.233))) * 43758.5453);
	vec3 base = vec3(1.0);
	if (use_tex) {
		base = texture(tex, UV).rgb;
	}
	base = mix(vec3(dot(base, vec3(0.3, 0.59, 0.11))), base, saturation) * albedo.rgb;
	base = mix(vec3(dot(base, vec3(0.3, 0.59, 0.11))), base, 0.72); // D202: paleta sóbria
	vec3 c = base * (1.0 - var_amount + v * var_amount * 2.0);
	ALBEDO = c * light_scale;
	EMISSION = c * shadow_fill.rgb + emission.rgb;
	ROUGHNESS = 0.85;
	SPECULAR = 0.3;
}
