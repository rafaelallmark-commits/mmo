// Terreno: mistura grama (duas cores), estrada de terra, terra/lama e pedra pelas cores dos
// vértices (R estrada, G variação, B terra/pedra) + manchas por ruído. Iluminação do próprio
// motor em modo cel (diffuse_toon), que recebe sombras corretamente.
shader_type spatial;
render_mode diffuse_toon, specular_disabled;

uniform vec4 grass_a : source_color = vec4(0.47, 0.55, 0.29, 1.0);
uniform vec4 grass_b : source_color = vec4(0.58, 0.60, 0.32, 1.0);
uniform vec4 grass_dry : source_color = vec4(0.66, 0.58, 0.36, 1.0);
uniform vec4 road : source_color = vec4(0.62, 0.50, 0.36, 1.0);
uniform vec4 road_edge : source_color = vec4(0.52, 0.42, 0.30, 1.0);
uniform vec4 dirt : source_color = vec4(0.48, 0.38, 0.30, 1.0);
uniform vec4 rock : source_color = vec4(0.50, 0.46, 0.48, 1.0);
uniform vec4 peak : source_color = vec4(0.72, 0.68, 0.80, 1.0);
// Sombra "de anime": em vez de quase preto, um tom frio. A luz direcional com sombra soma em
// dobro no renderizador de compatibilidade (medido; ver docs/DECISOES.md), então o albedo vai
// pela metade e o preenchimento entra como emissão.
uniform vec4 shadow_fill : source_color = vec4(0.40, 0.38, 0.52, 1.0);
uniform float paving = 0.0;   // 1 = ruas calçadas com pedras (cidades)
uniform float light_scale = 0.45;

varying vec3 wpos;
varying vec4 vcol;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x), u.y);
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vcol = COLOR;
}

void fragment() {
	// D199: menos ruído no chão de jogo. O grão fino some com a distância (nada de pontilhado
	// cintilando a 30 m), as manchas são mais largas e o chão perto do personagem fica calmo,
	// para personagens e monstros lerem por cima dele.
	float cam_d = length(wpos - CAMERA_POSITION_WORLD);
	float near = 1.0 - smoothstep(14.0, 40.0, cam_d);
	float n1 = vnoise(wpos.xz * 0.06);
	float n2 = vnoise(wpos.xz * 0.45);
	float n3 = vnoise(wpos.xz * 2.4);
	float grain = (smoothstep(0.4, 0.7, n3) - 0.5) * near;
	// grama em manchas largas com duas faixas de cor (visual de anime)
	float patch = smoothstep(0.44, 0.58, n1 * 0.75 + vcol.g * 0.25);
	vec3 g = mix(grass_a.rgb, grass_b.rgb, patch);
	g = mix(g, grass_dry.rgb, smoothstep(0.64, 0.82, n1) * 0.45);
	g *= 1.0 + 0.05 * grain;
	// estrada: centro claro, borda mais escura (faixa definida, para ler o caminho de longe)
	float r = vcol.r;
	vec3 rd = mix(road_edge.rgb, road.rgb, smoothstep(0.35, 0.75, r));
	rd *= 1.0 + 0.07 * grain;
	if (paving > 0.5) {
		// pedras assentadas em fiadas desencontradas, com rejunte escuro
		vec2 q = wpos.xz * vec2(1.25, 1.6);
		q.x += step(1.0, mod(floor(q.y), 2.0)) * 0.5;
		vec2 f = fract(q);
		float joint = max(1.0 - smoothstep(0.0, 0.07, min(f.x, 1.0 - f.x)), 1.0 - smoothstep(0.0, 0.09, min(f.y, 1.0 - f.y)));
		// tom por pedra e por fiada; o rejunte some com a distância (fwidth), senão serrilha de longe
		vec3 stone = rd * (0.88 + 0.16 * hash(floor(q)) + 0.05 * (hash(vec2(floor(q.y), 7.0)) - 0.5));
		joint *= 1.0 - smoothstep(0.12, 0.35, fwidth(q.x) + fwidth(q.y));
		rd = mix(stone, rd * 0.66, joint * smoothstep(0.45, 0.8, r));
	}
	// meio-fio: uma linha um pouco mais escura onde a estrada encontra a grama
	float edge_line = smoothstep(0.18, 0.3, r) * (1.0 - smoothstep(0.3, 0.45, r));
	vec3 c = mix(g, rd, smoothstep(0.28, 0.5, r));
	c *= 1.0 - 0.12 * edge_line;
	// terra/lama do leito e pedra das colinas
	vec3 ground = mix(dirt.rgb, rock.rgb, smoothstep(0.4, 0.7, n2));
	c = mix(c, ground * (1.0 + 0.06 * grain), smoothstep(0.2, 0.6, vcol.b));
	// D199: pedra pela inclinação (encostas e barrancos viram rocha em vez de grama esticada),
	// com estrias horizontais por altura para ler o relevo
	vec3 wn = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	float slope = 1.0 - wn.y;
	float cliff = smoothstep(0.28, 0.5, slope + (n2 - 0.5) * 0.12);
	vec3 strata = rock.rgb * (0.86 + 0.14 * smoothstep(0.3, 0.7, vnoise(vec2(wpos.y * 1.7, (wpos.x + wpos.z) * 0.15))));
	c = mix(c, strata, cliff * (1.0 - smoothstep(0.5, 0.8, r)));
	// fundo dos vales um pouco mais escuro e cumes claros na cordilheira (leitura da altura)
	c *= 0.93 + 0.07 * smoothstep(-2.0, 6.0, wpos.y);
	c = mix(c, peak.rgb, smoothstep(30.0, 52.0, wpos.y + n2 * 6.0));
	ALBEDO = c * light_scale;
	EMISSION = c * shadow_fill.rgb;
	ROUGHNESS = 0.6;
}
