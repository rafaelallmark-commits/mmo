shader_type spatial;
// Monstros pintados (D218): a cor do modelo, puxada para a cor da espécie, com duas faixas de luz suaves, sombra
// azul-violeta (nunca preta) e uma borda clara. A luz é a do jogo (sol, tochas, sombras projetadas).
render_mode diffuse_lambert, specular_disabled, cull_back;

uniform sampler2D albedo_tex : source_color, hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D glow_tex : source_color, hint_default_black, filter_linear_mipmap, repeat_enable;
uniform vec4 base : source_color = vec4(1.0);
uniform vec4 tint : source_color = vec4(1.0);
uniform float recolor : hint_range(0.0, 1.0) = 0.0;   // 0 = cor do modelo; 1 = só o claro-escuro dele na cor da espécie
uniform float gain = 1.0;                             // clareia texturas escuras antes de recolorir
uniform vec4 glow : source_color = vec4(0.0);
uniform float glow_level = 0.0;                       // luz própria nas partes acesas do modelo
uniform float ember = 0.0;                            // brasa nas partes escuras (escória, larva)
uniform float hot = 0.0;                              // brasa nas partes de cor viva do modelo (cristais do golem)
uniform float metal = 0.0;
uniform vec4 rim : source_color = vec4(1.0, 0.95, 0.82, 1.0);
uniform float rim_level = 0.5;
uniform vec4 under : source_color = vec4(0.0);        // cor do ventre e das partes de baixo (a = quanto entra)
uniform vec4 back : source_color = vec4(0.0);         // cor do lombo e das partes de cima (a = quanto entra)
uniform vec4 accent : source_color = vec4(0.0);       // cor das partes vivas (saturadas) da textura do modelo
uniform sampler2D brush_tex : source_color, hint_default_white, filter_linear_mipmap, repeat_enable; // pincelada
uniform float brush = 0.0;                            // força da pincelada sobre o UV do modelo
uniform vec4 marks : source_color = vec4(0.0);        // manchas da espécie, recortadas da pincelada (a = quanto entra)
uniform float size_m = 1.0;                           // altura do monstro (m)

varying vec3 wn;
varying float hy;

void vertex() {
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	hy = ((MODEL_MATRIX * vec4(VERTEX, 1.0)).y - NODE_POSITION_WORLD.y) / size_m;
}

void fragment() {
	vec3 t = texture(albedo_tex, UV).rgb * base.rgb * gain;
	float l = clamp(dot(t, vec3(0.3, 0.59, 0.11)), 0.0, 1.0);
	// escala de cor da espécie: escuro puxado para o violeta, claro puxado para o creme
	vec3 dark = tint.rgb * mix(vec3(0.42, 0.36, 0.55), vec3(0.6), metal * 0.5);
	vec3 light = mix(tint.rgb, vec3(1.0, 0.94, 0.8), 0.2 + 0.16 * metal);
	float s = sqrt(l);
	vec3 r = mix(dark, tint.rgb, smoothstep(0.08, 0.55, s));
	r = mix(r, light, smoothstep(0.6, 1.0, s));
	float sat0 = (max(t.r, max(t.g, t.b)) - min(t.r, min(t.g, t.b))) / max(max(t.r, max(t.g, t.b)), 0.02);
	// partes vivas da textura do autor guardam uma segunda cor em vez de virar tudo a cor da espécie
	r = mix(r, accent.rgb * mix(0.62, 1.12, s), accent.a * smoothstep(0.38, 0.62, sat0) * smoothstep(0.02, 0.10, l));
	vec3 c = mix(t, r, recolor);
	// ventre e lombo com cores próprias, passagem de aquarela
	float br = texture(brush_tex, UV * 2.3).r;
	float e = (br - 0.5) * 0.5 * step(0.001, brush);
	c = mix(c, under.rgb * mix(0.72, 1.12, s), under.a * smoothstep(0.05, -0.55, wn.y + e));
	c = mix(c, back.rgb * mix(0.70, 1.15, s), back.a * smoothstep(0.35, 0.85, wn.y + e));
	c = mix(c, marks.rgb, marks.a * smoothstep(0.52, 0.60, br) * smoothstep(-0.2, 0.3, wn.y));
	c *= 1.0 + (br - 0.5) * brush;
	// pincelada larga: em cima um pouco mais quente e claro, embaixo mais frio
	float up = wn.y * 0.5 + 0.5;
	c *= mix(vec3(0.80, 0.80, 0.95), vec3(1.07, 1.04, 0.97), smoothstep(0.1, 0.9, up));
	float cl = dot(c, vec3(0.3, 0.59, 0.11));
	c = clamp(mix(vec3(cl), c, 1.16), 0.0, 1.0) * 0.95;
	ALBEDO = c;
	ROUGHNESS = 1.0;
	float fr = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 3.0);
	float g = max(texture(glow_tex, UV).r, max(texture(glow_tex, UV).g, texture(glow_tex, UV).b));
	vec3 em = glow.rgb * (g * glow_level + ember * (1.0 - smoothstep(0.12, 0.5, s)) * 1.4);
	float sat = (max(t.r, max(t.g, t.b)) - min(t.r, min(t.g, t.b))) / max(max(t.r, max(t.g, t.b)), 0.02);
	em += glow.rgb * hot * smoothstep(0.45, 0.7, sat);
	// borda clara de recorte (a silhueta se solta do chão), mais forte em cima
	em += mix(rim.rgb * c, rim.rgb, 0.42) * smoothstep(0.28, 0.62, fr) * rim_level * (0.25 + 0.75 * up);
	// piso de cor: a sombra nunca vira preto
	em += c * vec3(0.10, 0.10, 0.17);
	EMISSION = em;
	RIM = 0.0;
}

void light() {
	float nl = dot(NORMAL, LIGHT);
	float a = ATTENUATION;
	// luz principal: três valores com passagem macia; a sombra projetada segue a mesma escada
	float k = LIGHT_IS_DIRECTIONAL ? nl * mix(0.35, 1.0, a) - (1.0 - a) * 0.25 : nl;
	float band = 0.55 * smoothstep(-0.12, 0.12, k) + 0.45 * smoothstep(0.42, 0.66, k);
	vec3 lc = LIGHT_COLOR / PI;
	if (LIGHT_IS_DIRECTIONAL) {
		vec3 shade = vec3(0.30, 0.29, 0.46) * length(LIGHT_COLOR) / 1.73 / PI;
		DIFFUSE_LIGHT += mix(shade, lc, band);
		vec3 h = normalize(LIGHT + VIEW);
		SPECULAR_LIGHT += lc * metal * 0.5 * smoothstep(0.86, 0.93, dot(NORMAL, h)) * a * ALBEDO;
	} else {
		DIFFUSE_LIGHT += lc * band * a;
	}
}
