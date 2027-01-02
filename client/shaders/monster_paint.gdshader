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
uniform float rim_level = 0.8;
uniform vec4 under : source_color = vec4(0.0);        // cor do ventre e das partes de baixo (a = quanto entra)
uniform vec4 back : source_color = vec4(0.0);         // cor do lombo e das partes de cima (a = quanto entra)
uniform vec4 accent : source_color = vec4(0.0);       // cor das partes vivas (saturadas) da textura do modelo
uniform sampler2D brush_tex : source_color, hint_default_white, filter_linear_mipmap, repeat_enable; // pincelada
uniform float brush = 0.0;                            // força da pincelada sobre o UV do modelo
uniform vec4 marks : source_color = vec4(0.0);        // manchas da espécie, recortadas da pincelada (a = quanto entra)
uniform float size_m = 1.0;                           // altura do monstro (m)

uniform sampler2D pelo_tex : source_color, hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable; // pincelada de pelo, casco ou ferro
uniform float pelo = 0.0;                             // força do desenho da superfície
uniform float pelo_esc = 1.1;                         // repetições por altura do bicho
uniform bool usa_albedo = false;                      // o modelo tem textura do autor
uniform float contraste = 1.0;                        // quanto do claro-escuro da textura do autor entra
uniform float focinho = 0.0;                          // escurece a ponta do focinho e as patas
uniform vec4 ponta : source_color = vec4(0.16, 0.10, 0.13, 1.0);

varying vec3 wn;
varying float hy;
varying vec3 rp;             // lugar no corpo parado (0..1 na altura): a pintura anda com o bicho
varying vec3 rn;
varying flat vec3 med;
varying flat float med_pelo;

void vertex() {
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	hy = ((MODEL_MATRIX * vec4(VERTEX, 1.0)).y - NODE_POSITION_WORLD.y) / size_m;
	rp = CUSTOM0.xyz;
	rn = dot(CUSTOM1.xyz, CUSTOM1.xyz) > 0.1 ? CUSTOM1.xyz : wn;
	med = max(textureLod(albedo_tex, vec2(0.5), 10.0).rgb, vec3(0.02));
	med_pelo = max(dot(textureLod(pelo_tex, vec2(0.5), 10.0).rgb, vec3(0.3, 0.59, 0.11)), 0.02);
}

float lum(vec3 c) { return dot(c, vec3(0.3, 0.59, 0.11)); }

void fragment() {
	vec3 bruto = texture(albedo_tex, UV).rgb;
	vec3 t = bruto * base.rgb * gain;
	vec3 n = normalize(rn);
	// desenho do pelo: três projeções no corpo parado
	float tr = 0.0;
	if (pelo > 0.0) {
		vec3 w = pow(abs(n), vec3(4.0)); w /= w.x + w.y + w.z;
		vec3 q = rp * pelo_esc;
		tr = lum(texture(pelo_tex, vec2(q.z, -q.y)).rgb) * w.x + lum(texture(pelo_tex, q.zx).rgb) * w.y + lum(texture(pelo_tex, vec2(q.x, -q.y)).rgb) * w.z;
		tr = clamp(tr / med_pelo - 1.0, -0.8, 0.9);
	}
	// claro-escuro da textura do autor, na cor da espécie, sem degraus (as passagens duras viravam retalho)
	float d = usa_albedo ? mix(1.0, clamp(lum(bruto) / lum(med), 0.25, 1.9), contraste) : 1.0;
	float mx = max(t.r, max(t.g, t.b));
	float sat = (mx - min(t.r, min(t.g, t.b))) / max(mx, 0.02);
	float s = clamp(sqrt(clamp(lum(t), 0.0, 1.0)), 0.0, 1.0);
	float k = d + tr * pelo;
	vec3 corpo = tint.rgb;
	float macio = tr * pelo * 0.45 + (d - 1.0) * 0.18;
	corpo = mix(corpo, under.rgb, under.a * smoothstep(0.15, -0.75, n.y + macio));
	corpo = mix(corpo, back.rgb, back.a * smoothstep(-0.05, 0.95, n.y + macio));
	// três tintas: sombra fria, meio, luz quente
	vec3 r = mix(corpo * vec3(0.40, 0.34, 0.50), corpo, smoothstep(0.35, 1.0, k));
	r = mix(r, mix(corpo * 1.25, vec3(1.0, 0.92, 0.76), 0.22 + 0.15 * metal), smoothstep(1.05, 1.75, k));
	r = mix(r, accent.rgb * mix(0.62, 1.12, s), accent.a * smoothstep(0.38, 0.62, sat) * smoothstep(0.02, 0.10, lum(t)));
	vec3 c = mix(t * (1.0 + tr * pelo * 0.6), r, recolor);
	if (focinho > 0.0) {
		float pe = smoothstep(0.26, 0.02, rp.y + macio * 0.15);
		c = mix(c, ponta.rgb * (0.7 + 0.5 * k), focinho * pe * 0.85);
	}
	float br = texture(brush_tex, UV * 2.3).r;
	c = mix(c, marks.rgb, marks.a * smoothstep(0.52, 0.60, br) * smoothstep(-0.2, 0.3, n.y));
	float up = wn.y * 0.5 + 0.5;
	c *= mix(vec3(0.74, 0.74, 0.90), vec3(1.07, 1.04, 0.97), smoothstep(0.1, 0.9, up));
	c = clamp(mix(vec3(lum(c)), c, 1.1), 0.0, 1.0);
	ALBEDO = c;
	ROUGHNESS = 1.0;
	float fr = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 3.0);
	float g = max(texture(glow_tex, UV).r, max(texture(glow_tex, UV).g, texture(glow_tex, UV).b));
	vec3 em = glow.rgb * (g * glow_level + ember * (1.0 - smoothstep(0.12, 0.5, s)) * 1.4);
	em += glow.rgb * hot * smoothstep(0.45, 0.7, sat);
	// borda clara de recorte (a silhueta se solta do chão), mais forte em cima
	em += mix(rim.rgb * c, rim.rgb, 0.42) * smoothstep(0.34, 0.70, fr) * rim_level * 0.7 * (0.25 + 0.75 * up);
	// piso de cor: a sombra nunca vira preto
	em += c * vec3(0.05, 0.05, 0.09);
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
