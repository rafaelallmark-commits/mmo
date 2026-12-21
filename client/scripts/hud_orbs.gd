extends RefCounted
## HUD clássica (D203, moldura trabalhada D208): orbes de vida (canto inferior esquerdo) e de mana (canto inferior direito) com líquido
## proporcional (shader canvas_item: nível com onda, sombreado de esfera e reflexo de vidro), moldura de metal escuro e o
## número embaixo (o texto inteiro na dica do mouse). Os valores vêm das barras antigas de hud.gd (hp_bar e mp_bar,
## fora da tela), que continuam sendo a fonte; aqui só se desenha.

const ORB := 118.0
## Moldura trabalhada em volta do orbe (D208): asas para os lados, crista no alto e base de pedra embaixo.
const PAD_X := 42.0
const PAD_TOP := 32.0
const PAD_BOT := 36.0
const FW := ORB + PAD_X * 2.0   # largura total do orbe com a moldura
const FH := ORB + PAD_TOP + PAD_BOT   # altura total
const GLASS_R := 50.0   # raio do vidro (o aro de metal vai de 49 a 69 px do centro)

## Vidro com líquido (D208): nível com onda e menisco subindo na parede, bolhas subindo, brilho interno, faixa clara da
## superfície, fresnel, reflexo curvo e ponto especular; `low` pulsa vermelho (vida abaixo de 25 %).
const SHADER := """
shader_type canvas_item;
uniform float fill : hint_range(0.0, 1.0) = 1.0;
uniform vec4 liquid : source_color = vec4(0.75, 0.1, 0.08, 1.0);
uniform float t = 0.0;
uniform float low = 0.0;
float h1(float n) { return fract(sin(n * 127.1) * 43758.5453); }
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	if (r > 1.0) { discard; }
	float z = sqrt(max(0.0, 1.0 - r * r));
	float f = clamp(fill, 0.0, 1.0);
	float live = step(0.01, f) * step(f, 0.995);
	float lvl = 1.0 - 2.0 * f + (sin(p.x * 5.0 + t * 2.2) * 0.03 + sin(p.x * 9.0 - t * 3.1) * 0.012) * live;
	// menisco: a superfície sobe junto da parede do vidro
	float wall = sqrt(max(0.0, 1.0 - lvl * lvl));
	lvl -= 0.075 * pow(clamp(abs(p.x) / max(wall, 0.05), 0.0, 1.0), 6.0) * live;
	vec3 bg = vec3(0.03, 0.026, 0.028) * (0.5 + 0.5 * z) + liquid.rgb * 0.06;
	float inl = smoothstep(lvl - 0.012, lvl + 0.012, p.y);
	float depth = clamp((p.y - lvl) * 0.5, 0.0, 1.0);
	vec3 lq = mix(liquid.rgb * 1.15, liquid.rgb * 0.26, depth * 0.85 + (1.0 - z) * 0.45);
	// brilho interno: núcleo mais claro no meio do líquido
	vec2 cc = p - vec2(0.0, 0.3);
	lq += liquid.rgb * exp(-dot(cc, cc) * 3.0) * 0.5;
	lq *= 1.0 + 0.09 * sin(p.x * 7.0 + p.y * 5.0 + t * 1.3) * sin(p.y * 6.0 - t * 0.9);
	// faixa clara logo abaixo da superfície
	float d0 = p.y - lvl;
	lq += liquid.rgb * smoothstep(0.0, 0.06, d0) * smoothstep(0.16, 0.05, d0) * 0.4 * live;
	// bolhas subindo do fundo até a superfície
	float bub = 0.0;
	for (int i = 0; i < 14; i++) {
		float fi = float(i);
		float ph = fract(h1(fi + 3.7) + t * (0.08 + h1(fi) * 0.14));
		float by = mix(0.97, lvl + 0.04, ph);
		float bx = (h1(fi + 1.3) * 1.5 - 0.75) * sqrt(max(0.0, 1.0 - by * by)) + sin(t * 2.3 + fi * 1.7) * 0.03 * ph;
		float rad = 0.022 + h1(fi + 9.1) * 0.032;
		vec2 q = (p - vec2(bx, by)) / rad;
		float d = length(q);
		float ring = smoothstep(1.0, 0.8, d) * (0.25 + 0.75 * smoothstep(0.45, 1.0, d));
		ring += smoothstep(0.45, 0.0, length(q - vec2(-0.35, -0.4))) * 0.9;
		bub += ring * smoothstep(0.0, 0.15, ph) * smoothstep(1.0, 0.9, ph);
	}
	lq += (vec3(1.0, 0.95, 0.9) * 0.45 + liquid.rgb * 0.35) * bub;
	vec3 col = mix(bg, lq, inl);
	// linha da superfície
	col += (vec3(1.0, 0.9, 0.8) * 0.5 + liquid.rgb * 0.35) * exp(-pow(d0 / 0.016, 2.0)) * live;
	// vida baixa: pulso vermelho dentro do vidro
	col += vec3(0.95, 0.06, 0.03) * low * (0.18 + 0.32 * (1.0 - z));
	// vidro: borda escura, fresnel, reflexo curvo no alto à esquerda e ponto especular
	col *= mix(0.32, 1.0, smoothstep(1.0, 0.55, r));
	col += vec3(0.55, 0.6, 0.7) * pow(1.0 - z, 3.0) * 0.22;
	vec2 qa = p - vec2(0.06, 0.1);
	float ang = atan(qa.y, qa.x);
	float crescent = smoothstep(0.07, 0.0, abs(length(qa) - 0.74) - 0.035) * smoothstep(1.0, 0.15, abs(ang + 2.25));
	col += vec3(0.95, 0.97, 1.0) * crescent * 0.42;
	col += vec3(1.0) * smoothstep(0.11, 0.0, length((p - vec2(-0.36, -0.5)) * vec2(1.0, 1.4))) * 0.75;
	col += vec3(1.0) * smoothstep(0.05, 0.0, length(p - vec2(-0.18, -0.62))) * 0.6;
	col += vec3(0.8, 0.85, 1.0) * smoothstep(0.06, 0.0, abs(length(p - vec2(-0.1, -0.1)) - 0.8)) * smoothstep(0.6, 0.0, abs(atan(p.y + 0.1, p.x + 0.1) - 0.75)) * 0.18;
	COLOR = vec4(col, smoothstep(1.0, 0.975, r));
}
"""

## Funções comuns dos shaders de moldura: ruído, distâncias assinadas e luz de metal.
const LIB := """
float hash2(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash2(i), hash2(i + vec2(1.0, 0.0)), f.x), mix(hash2(i + vec2(0.0, 1.0)), hash2(i + vec2(1.0, 1.0)), f.x), f.y);
}
float fbm(vec2 p) { float v = 0.0; float a = 0.5; for (int i = 0; i < 4; i++) { v += a * noise(p); p *= 2.03; a *= 0.5; } return v; }
float sdTaper(vec2 p, vec2 a, vec2 b, float ra, float rb) {
	vec2 pa = p - a; vec2 ba = b - a; float h = clamp(dot(pa, ba) / dot(ba, ba), 0.0, 1.0);
	return length(pa - ba * h) - mix(ra, rb, h);
}
float sdSeg(vec2 p, vec2 a, vec2 b) { vec2 pa = p - a; vec2 ba = b - a; float h = clamp(dot(pa, ba) / dot(ba, ba), 0.0, 1.0); return length(pa - ba * h); }
float sdBox(vec2 p, vec2 b, float r) { vec2 q = abs(p) - b + r; return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r; }
// asa estilizada: lâminas curvas em leque saindo de `root` para fora (lado esquerdo; espelhe x para o direito)
float wing(vec2 p, vec2 root, float sc, int n) {
	float d = 1e5;
	for (int k = 0; k < 4; k++) {
		if (k >= n) { break; }
		float fk = float(k);
		float e = radians(40.0 - fk * 22.0);
		float L = (34.0 - abs(fk - 1.0) * 5.0 - fk * 1.5) * sc;
		vec2 a = root + vec2(0.0, fk * 5.5 * sc);
		vec2 dir = vec2(-cos(e), -sin(e));
		vec2 m = a + dir * L * 0.55;
		float e2 = e + 0.45;
		vec2 b = m + vec2(-cos(e2), -sin(e2)) * L * 0.5;
		d = min(d, min(sdTaper(p, a, m, 6.0 * sc, 4.2 * sc), sdTaper(p, m, b, 4.2 * sc, 0.5)));
	}
	return d;
}
const vec3 LDIR = vec3(-0.45, -0.75, 0.65);
const vec3 GOLD = vec3(0.86, 0.66, 0.3);
vec3 metal(vec3 base, vec3 n, float shine) {
	vec3 L = normalize(LDIR);
	float dif = max(dot(n, L), 0.0);
	float sp = pow(max(dot(reflect(-L, n), vec3(0.0, 0.0, 1.0)), 0.0), 18.0);
	return base * (0.22 + 1.0 * dif) + mix(base, vec3(1.0, 0.92, 0.75), 0.5) * sp * shine;
}
// normal de um chanfro arredondado a partir da distância assinada e do gradiente
vec3 bevel(float d, vec2 g, float w) {
	float s = clamp(-d / w, 0.0, 1.0);
	float h = sqrt(max(0.0, 1.0 - (1.0 - s) * (1.0 - s)));
	return normalize(vec3(g * (1.0 - s) / max(h, 0.2), 1.0));
}
void over(inout vec4 acc, vec3 c, float a) { acc = vec4(c * a + acc.rgb * (1.0 - a), a + acc.a * (1.0 - a)); }
"""

## Moldura do orbe, desenhada por cima do vidro: base de pedra, asas de ferro com fio dourado, crista com gema, aro de
## bronze envelhecido com runas gravadas e cravos de ouro, sombra interna no vidro e brilho vermelho de vida baixa.
const FRAME := """
shader_type canvas_item;
uniform vec2 size = vec2(202.0, 186.0);
uniform vec2 center = vec2(101.0, 91.0);
uniform vec4 accent : source_color = vec4(0.8, 0.1, 0.08, 1.0);
uniform float low = 0.0;
uniform float t = 0.0;
""" + LIB + """
float plinthD(vec2 p) { return min(sdBox(p - vec2(0.0, 76.0), vec2(50.0, 13.0), 4.0), sdBox(p - vec2(0.0, 89.5), vec2(60.0, 5.5), 2.0)); }
float wingD(vec2 p) { p.x = -abs(p.x); return wing(p, vec2(-60.0, -24.0), 1.0, 4); }
float crestD(vec2 p) {
	vec2 q = vec2(abs(p.x), p.y);
	float d = sdTaper(p, vec2(0.0, -66.0), vec2(0.0, -90.0), 7.5, 0.5);
	d = min(d, min(sdTaper(q, vec2(9.0, -64.0), vec2(20.0, -78.0), 5.0, 2.6), sdTaper(q, vec2(20.0, -78.0), vec2(17.0, -88.0), 2.6, 0.4)));
	return min(d, length(p - vec2(0.0, -70.0)) - 10.0);
}
// garras de dragão agarrando o aro embaixo, dos dois lados (desenhadas por cima do aro)
float clawD(vec2 p) {
	vec2 q = vec2(abs(p.x), p.y);
	vec2 kn = vec2(58.0, 50.0);   // nó da pata, fora do aro
	float d = min(length(q - kn) - 6.5, sdTaper(q, kn, vec2(74.0, 66.0), 6.0, 4.0));
	vec2 dc = normalize(-kn);
	for (int k = 0; k < 3; k++) {
		float a = (float(k) - 1.0) * 0.62;
		vec2 dir = vec2(dc.x * cos(a) - dc.y * sin(a), dc.x * sin(a) + dc.y * cos(a));
		vec2 m = kn + dir * 9.0;
		float c = 0.7;
		vec2 d2 = vec2(dir.x * cos(c) - dir.y * sin(c), dir.x * sin(c) + dir.y * cos(c));
		d = min(d, min(sdTaper(q, kn, m, 3.6, 2.6), sdTaper(q, m, m + d2 * 8.0, 2.6, 0.3)));
	}
	return d;
}
float allD(vec2 p) { return min(min(min(plinthD(p), wingD(p)), clawD(p)), min(crestD(p), abs(length(p) - 59.0) - 10.0)); }
vec2 grad(vec2 p, float d0, int w) {
	vec2 e = vec2(0.6, 0.0);
	if (w == 0) { return (vec2(plinthD(p + e.xy), plinthD(p + e.yx)) - d0) / 0.6; }
	if (w == 1) { return (vec2(wingD(p + e.xy), wingD(p + e.yx)) - d0) / 0.6; }
	if (w == 2) { return (vec2(crestD(p + e.xy), crestD(p + e.yx)) - d0) / 0.6; }
	return (vec2(clawD(p + e.xy), clawD(p + e.yx)) - d0) / 0.6;
}
void fragment() {
	vec2 p = UV * size - center;
	float r = length(p);
	vec4 acc = vec4(0.0);
	// sombra projetada e brilho vermelho de vida baixa em volta da moldura
	float ds = allD(p - vec2(2.5, 3.5));
	over(acc, vec3(0.0), smoothstep(5.0, -2.0, ds) * 0.55 * step(49.0, r));
	float da = allD(p);
	if (low > 0.0 && da > 0.0) { over(acc, vec3(1.0, 0.08, 0.04), exp(-da / 7.0) * low * 0.7); }
	float pat = fbm(p * 0.09);
	// base de pedra
	float d = plinthD(p);
	if (d < 1.0) {
		vec3 n = bevel(d, grad(p, d, 0), 3.0);
		vec3 st = vec3(0.24, 0.22, 0.2) * (0.6 + 0.6 * fbm(p * 0.21));
		st *= 1.0 - 0.45 * smoothstep(0.035, 0.0, abs(fbm(p * 0.07 + 3.0) - 0.5));
		vec3 c = st * (0.35 + 0.85 * max(dot(n, normalize(LDIR)), 0.0));
		c = mix(c, GOLD * 0.7, smoothstep(0.9, 0.2, abs(d + 3.2)) * 0.8);
		over(acc, c, clamp(0.5 - d, 0.0, 1.0));
	}
	// asas de ferro escuro com fio dourado
	d = wingD(p);
	if (d < 1.0) {
		vec3 n = bevel(d, grad(p, d, 1), 4.0);
		vec3 base = mix(vec3(0.16, 0.14, 0.13), vec3(0.3, 0.22, 0.13), pat);
		base = mix(base, GOLD, smoothstep(1.7, 0.6, -d));
		over(acc, metal(base, n, 1.0), clamp(0.5 - d, 0.0, 1.0));
	}
	// crista e garras de bronze com borda de ouro
	d = crestD(p);
	if (d < 1.0) {
		vec3 n = bevel(d, grad(p, d, 2), 4.0);
		vec3 base = mix(vec3(0.36, 0.25, 0.13), vec3(0.24, 0.3, 0.24), smoothstep(0.55, 0.8, pat) * 0.6);
		base = mix(base, GOLD, smoothstep(1.6, 0.5, -d));
		over(acc, metal(base, n, 1.2), clamp(0.5 - d, 0.0, 1.0));
		// gema da crista, com a cor do líquido
		float gd = length(p - vec2(0.0, -70.0));
		if (gd < 6.5) {
			vec3 gn = normalize(vec3((p - vec2(0.0, -70.0)) / 6.5, 0.7));
			vec3 gc = accent.rgb * (0.45 + 0.9 * max(dot(gn, normalize(LDIR)), 0.0)) + vec3(1.0) * pow(max(dot(reflect(-normalize(LDIR), gn), vec3(0.0, 0.0, 1.0)), 0.0), 30.0);
			gc += accent.rgb * (0.25 + 0.25 * sin(t * 2.0)) + vec3(1.0, 0.2, 0.1) * low * 0.6;
			over(acc, gc, smoothstep(6.5, 5.5, gd));
		}
	}
	// aro de bronze: perfil de tubo, fios de ouro, runas gravadas e cravos
	float tr = (r - 59.0) / 10.0;
	if (abs(tr) < 1.1) {
		vec2 dir = p / max(r, 0.001);
		vec3 n = normalize(vec3(dir * tr * 1.5, sqrt(max(0.0, 1.0 - tr * tr)) + 0.05));
		vec3 base = mix(vec3(0.3, 0.2, 0.11), vec3(0.45, 0.31, 0.16), fbm(p * 0.15));
		base = mix(base, vec3(0.2, 0.32, 0.27), smoothstep(0.6, 0.85, pat) * 0.5);   // pátina
		float gl = smoothstep(0.1, 0.02, abs(abs(tr) - 0.74));
		base = mix(base, GOLD, gl);
		vec3 c = metal(base, n, 1.0 + gl);
		// runas: 16 casas em volta; uma a cada quatro é um cravo de ouro
		float a = atan(p.y, p.x) + 3.14159265;
		float seg = floor(a / 6.2831853 * 16.0);
		float u = fract(a / 6.2831853 * 16.0);
		vec2 g = vec2((u - 0.5) * 23.0, r - 59.0);
		if (mod(seg, 4.0) == 1.0) {
			float sd = length(g);
			vec3 sn = normalize(vec3(g / 3.6, 0.8));
			if (sd < 3.8) { c = mix(c, metal(GOLD, sn, 1.6), smoothstep(3.8, 3.0, sd)); }
		} else {
			float m = 1e5;
			for (int k = 0; k < 3; k++) {
				float hk = hash2(vec2(seg, float(k)));
				float hj = hash2(vec2(float(k), seg + 7.0));
				vec2 a0 = vec2(floor(hk * 3.0) - 1.0, floor(fract(hk * 7.0) * 3.0) - 1.0) * vec2(3.6, 3.4);
				vec2 a1 = vec2(floor(hj * 3.0) - 1.0, floor(fract(hj * 7.0) * 3.0) - 1.0) * vec2(3.6, 3.4);
				if (k == 0) { a0 = vec2(0.0, -3.6); a1 = vec2(0.0, 3.6); }
				if (length(a1 - a0) > 0.5) { m = min(m, sdSeg(g, a0, a1)); }
			}
			float eng = smoothstep(1.1, 0.35, m) * step(abs(tr), 0.6);
			c = mix(c, c * 0.2, eng);
			c += (GOLD * 0.65 + accent.rgb * 0.35) * eng * (0.6 + 0.4 * low);
		}
		over(acc, c, smoothstep(1.0, 0.92, abs(tr)));
	}
	// garras por cima do aro
	d = clawD(p);
	if (d < 1.0) {
		vec3 n = bevel(d, grad(p, d, 3), 3.5);
		vec3 base = mix(vec3(0.17, 0.15, 0.14), vec3(0.32, 0.23, 0.13), pat);
		base = mix(base, GOLD, smoothstep(1.4, 0.5, -d));
		over(acc, metal(base, n, 1.1), clamp(0.5 - d, 0.0, 1.0));
	}
	// sombra interna no vidro (profundidade)
	if (r < 49.5) { over(acc, vec3(0.0), smoothstep(40.0, 49.5, r) * 0.6); }
	COLOR = vec4(acc.rgb / max(acc.a, 0.0001), acc.a);
}
"""

## Moldura da barra central (habilidades + XP) no mesmo estilo: pedra escura por dentro, borda de bronze em tubo com
## fios de ouro e cravos, asas nas pontas e uma crista com gema âmbar no meio do alto.
const BAR_FRAME := """
shader_type canvas_item;
uniform vec2 size = vec2(560.0, 140.0);
uniform vec4 margin = vec4(48.0, 24.0, 48.0, 14.0);   // esquerda, cima, direita, baixo
""" + LIB + """
void fragment() {
	vec2 inner = size - vec2(margin.x + margin.z, margin.y + margin.w);
	vec2 p = UV * size - (vec2(margin.x, margin.y) + inner * 0.5);
	vec2 hi = inner * 0.5;
	vec4 acc = vec4(0.0);
	float dIn = sdBox(p, hi, 6.0);
	float dTube = sdBox(p, hi + 3.5, 8.0);
	vec2 pw = vec2(-abs(p.x), p.y);
	float dWing = wing(pw, vec2(-hi.x - 8.0, -10.0), 0.85, 3);
	vec2 pc = p - vec2(0.0, -hi.y - 4.0);
	vec2 qc = vec2(abs(pc.x), pc.y);
	float dCrest = min(min(sdTaper(pc, vec2(0.0, 0.0), vec2(0.0, -20.0), 6.5, 0.5), length(pc - vec2(0.0, -3.0)) - 7.5),
		sdTaper(qc, vec2(7.0, -1.0), vec2(20.0, -12.0), 4.0, 0.4));
	float dAll = min(min(abs(dTube) - 4.5, dWing), dCrest);
	over(acc, vec3(0.0), smoothstep(5.0, -2.0, min(sdBox(p - vec2(2.5, 3.5), hi + 8.0, 8.0), dAll + 0.0)) * 0.5);
	float pat = fbm(p * 0.09);
	// pedra escura por dentro
	if (dIn < 1.0) {
		vec3 st = vec3(0.085, 0.075, 0.068) * (0.7 + 0.6 * fbm(p * 0.13));
		st *= 1.0 - 0.6 * smoothstep(-14.0, 0.0, dIn);
		over(acc, st, clamp(0.5 - dIn, 0.0, 1.0) * 0.95);
	}
	// asas nas pontas
	if (dWing < 1.0) {
		vec2 e = vec2(0.6, 0.0);
		vec2 g = (vec2(wing(pw + e.xy, vec2(-hi.x - 8.0, -10.0), 0.85, 3), wing(pw + e.yx, vec2(-hi.x - 8.0, -10.0), 0.85, 3)) - dWing) / 0.6;
		g.x *= sign(p.x + 0.0001) * -1.0;
		vec3 base = mix(vec3(0.16, 0.14, 0.13), vec3(0.3, 0.22, 0.13), pat);
		base = mix(base, GOLD, smoothstep(1.5, 0.5, -dWing));
		over(acc, metal(base, bevel(dWing, g, 3.0), 1.0), clamp(0.5 - dWing, 0.0, 1.0));
	}
	// borda em tubo de bronze
	float tr = dTube / 4.5;
	if (abs(tr) < 1.1) {
		vec2 e = vec2(0.6, 0.0);
		vec2 g = (vec2(sdBox(p + e.xy, hi + 3.5, 8.0), sdBox(p + e.yx, hi + 3.5, 8.0)) - dTube) / 0.6;
		vec3 n = normalize(vec3(g * tr * 1.5, sqrt(max(0.0, 1.0 - tr * tr)) + 0.05));
		vec3 base = mix(vec3(0.3, 0.2, 0.11), vec3(0.45, 0.31, 0.16), fbm(p * 0.15));
		base = mix(base, vec3(0.2, 0.32, 0.27), smoothstep(0.6, 0.85, pat) * 0.5);
		float gl = smoothstep(0.14, 0.03, abs(abs(tr) - 0.7));
		base = mix(base, GOLD, gl);
		vec3 c = metal(base, n, 1.0 + gl);
		// cravos de ouro no alto e embaixo
		if (abs(p.x) < hi.x - 10.0) {
			vec2 sp = vec2(p.x - (floor(p.x / 52.0) + 0.5) * 52.0, abs(p.y) - hi.y - 3.5);
			float sd = length(sp);
			if (sd < 3.0) { c = mix(c, metal(GOLD, normalize(vec3(sp * sign(vec2(1.0, p.y)) / 3.0, 0.8)), 1.6), smoothstep(3.0, 2.3, sd)); }
		}
		over(acc, c, smoothstep(1.0, 0.9, abs(tr)));
	}
	// crista no meio do alto, com gema âmbar
	if (dCrest < 1.0) {
		vec2 e = vec2(0.6, 0.0);
		vec2 q1 = pc + e.xy; vec2 q2 = pc + e.yx;
		float c1 = min(min(sdTaper(q1, vec2(0.0), vec2(0.0, -20.0), 6.5, 0.5), length(q1 - vec2(0.0, -3.0)) - 7.5), sdTaper(vec2(abs(q1.x), q1.y), vec2(7.0, -1.0), vec2(20.0, -12.0), 4.0, 0.4));
		float c2 = min(min(sdTaper(q2, vec2(0.0), vec2(0.0, -20.0), 6.5, 0.5), length(q2 - vec2(0.0, -3.0)) - 7.5), sdTaper(vec2(abs(q2.x), q2.y), vec2(7.0, -1.0), vec2(20.0, -12.0), 4.0, 0.4));
		vec3 base = mix(vec3(0.36, 0.25, 0.13), GOLD, smoothstep(1.5, 0.5, -dCrest));
		over(acc, metal(base, bevel(dCrest, (vec2(c1, c2) - dCrest) / 0.6, 3.5), 1.2), clamp(0.5 - dCrest, 0.0, 1.0));
		float gd = length(pc - vec2(0.0, -3.0));
		if (gd < 4.5) {
			vec3 gn = normalize(vec3((pc - vec2(0.0, -3.0)) / 4.5, 0.7));
			vec3 gc = vec3(1.0, 0.55, 0.12) * (0.5 + 0.8 * max(dot(gn, normalize(LDIR)), 0.0)) + vec3(1.0) * pow(max(dot(reflect(-normalize(LDIR), gn), vec3(0.0, 0.0, 1.0)), 0.0), 30.0);
			over(acc, gc, smoothstep(4.5, 3.6, gd));
		}
	}
	COLOR = vec4(acc.rgb / max(acc.a, 0.0001), acc.a);
}
"""

## Um orbe: vidro com líquido + moldura (shader) por cima + número numa base de pedra embaixo.
class Orb extends Control:
	var mat: ShaderMaterial
	var frame_mat: ShaderMaterial
	var label: Label
	var bar: ProgressBar
	var prefix := ""
	var pulse_low := false   # só a vida pulsa vermelho abaixo de 25 %
	var _t := 0.0
	static var _frame: Shader   # um só shader de moldura para os dois orbes

	static func _frame_shader() -> Shader:
		if _frame == null:
			_frame = Shader.new()
			_frame.code = FRAME
		return _frame

	func setup(shader: Shader, col: Color, b: ProgressBar, pre: String) -> void:
		bar = b
		prefix = pre
		pulse_low = pre == "Vida"
		custom_minimum_size = Vector2(FW, FH)
		size = custom_minimum_size
		mouse_filter = Control.MOUSE_FILTER_STOP
		var c := Vector2(PAD_X + ORB / 2.0, PAD_TOP + ORB / 2.0)
		var glass := ColorRect.new()
		glass.position = c - Vector2(GLASS_R, GLASS_R)
		glass.size = Vector2(GLASS_R, GLASS_R) * 2.0
		mat = ShaderMaterial.new()
		mat.shader = shader
		mat.set_shader_parameter("liquid", col)
		glass.material = mat
		glass.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(glass)
		var frame := ColorRect.new()
		frame.size = Vector2(FW, FH)
		frame_mat = ShaderMaterial.new()
		frame_mat.shader = _frame_shader()
		frame_mat.set_shader_parameter("size", frame.size)
		frame_mat.set_shader_parameter("center", c)
		frame_mat.set_shader_parameter("accent", col.lightened(0.15))
		frame.material = frame_mat
		frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(frame)
		label = Label.new()
		label.position = Vector2(c.x - 50.0, c.y + 64.0)
		label.size = Vector2(100, 24)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		label.add_theme_font_size_override("font_size", 14)
		label.add_theme_color_override("font_color", Color("#f6e7c4"))
		label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 1))
		label.add_theme_constant_override("outline_size", 6)
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(label)

	func _process(delta: float) -> void:
		_t += delta
		if bar == null:
			return
		var mx := maxf(1.0, bar.max_value)
		var f := clampf(bar.value / mx, 0.0, 1.0)
		var low := 0.0
		if pulse_low and f < 0.25 and bar.max_value > 0.0:
			low = (0.55 + 0.45 * sin(_t * 5.5)) * (0.55 + 0.45 * (0.25 - f) / 0.25)
		mat.set_shader_parameter("fill", f)
		mat.set_shader_parameter("t", _t)
		mat.set_shader_parameter("low", low)
		frame_mat.set_shader_parameter("t", _t)
		frame_mat.set_shader_parameter("low", low)
		var txt := "%d / %d" % [int(bar.value), int(bar.max_value)]
		if label.text != txt:
			label.text = txt
			tooltip_text = "%s %s" % [prefix, txt]
		label.add_theme_color_override("font_color", Color("#ffb0a0") if low > 0.0 else Color("#f6e7c4"))

static func make(shader: Shader, col: Color, b: ProgressBar, pre: String) -> Orb:
	var o := Orb.new()
	o.setup(shader, col, b, pre)
	return o

static func shader() -> Shader:
	var s := Shader.new()
	s.code = SHADER
	return s

## Moldura da barra central: fundo transparente (a pedra e a borda vêm de `BarFrame`, atrás do painel).
static func frame_style() -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = Color(0, 0, 0, 0)
	s.set_content_margin_all(6)
	s.content_margin_top = 8
	return s

## Desenho da moldura da barra central, atrás do painel `target` e acompanhando o retângulo dele.
class BarFrame extends ColorRect:
	const M := Vector4(48.0, 24.0, 48.0, 14.0)
	var target: Control
	static var _bar: Shader
	func _init(t: Control) -> void:
		target = t
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		color = Color.WHITE
		var m := ShaderMaterial.new()
		if _bar == null:
			_bar = Shader.new()
			_bar.code = BAR_FRAME
		m.shader = _bar
		m.set_shader_parameter("margin", M)
		material = m
	func _process(_d: float) -> void:
		if target == null or not is_instance_valid(target):
			return
		visible = target.is_visible_in_tree()
		var r := Rect2(target.position - Vector2(M.x, M.y), target.size + Vector2(M.x + M.z, M.y + M.w))
		if r.position != position or r.size != size:
			position = r.position
			size = r.size
			(material as ShaderMaterial).set_shader_parameter("size", size)

static func bar_frame(target: Control) -> Control:
	return BarFrame.new(target)

## Painel compacto escuro (retrato, alvo, rastreador): fundo mais transparente, borda de metal.
static func plate_style(alpha := 0.7) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = Color("#14110e", alpha)
	s.border_color = Color("#4d4136")
	s.set_border_width_all(1)
	s.set_corner_radius_all(4)
	s.set_content_margin_all(6)
	return s
