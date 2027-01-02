// Luz pintada, comum aos personagens e monstros (toon_body e toon_tex_common): três faixas macias — luz creme, meio-tom e
// sombra azul-violeta que nunca chega ao preto — e um filete claro na borda do lado da luz. A sombra projetada empurra
// a cor para a faixa da sombra em vez de apagá-la. Quem inclui declara: shade_tint, lit_level, threshold, softness,
// rim_color e rim_strength.
void light() {
	float nl = dot(NORMAL, LIGHT) * 0.5 + 0.5;
	float rim = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
#ifdef FACE
	// rosto: duas faixas limpas sobre normais de esfera; a sombra projetada só aquece a pele, nunca a mancha
	if (LIGHT_IS_DIRECTIONAL) {
		float vf = nl * mix(0.72, 1.0, clamp(ATTENUATION, 0.0, 1.0));
		float f = smoothstep(threshold - 0.03 - softness, threshold + 0.03 + softness, vf);
		DIFFUSE_LIGHT += mix(shade_tint.rgb, vec3(1.0), f) * lit_level * LIGHT_COLOR / PI;
	} else {
		DIFFUSE_LIGHT += smoothstep(0.2, 0.8, nl) * ATTENUATION * lit_level * 0.8 * LIGHT_COLOR / PI;
	}
#else
	if (LIGHT_IS_DIRECTIONAL) {
		float v = nl * mix(0.42, 1.0, clamp(ATTENUATION, 0.0, 1.0));
		float s = max(softness, 0.02) + 0.045;
		float half_t = smoothstep(threshold - s, threshold + s, v);
		float full_t = smoothstep(threshold + 0.24 - s * 1.5, threshold + 0.24 + s * 1.5, v);
		vec3 shade = shade_tint.rgb * 0.7;
		vec3 tone = mix(shade, mix(shade, vec3(1.0), 0.66), half_t);
		tone = mix(tone, vec3(1.0), full_t);
		DIFFUSE_LIGHT += tone * lit_level * LIGHT_COLOR / PI;
		DIFFUSE_LIGHT += smoothstep(0.62, 0.86, rim) * full_t * rim_color.rgb * rim_strength * LIGHT_COLOR / PI;
	} else {
		// lampiões, brasas e magias: uma faixa macia só
		DIFFUSE_LIGHT += smoothstep(0.3, 0.72, nl) * ATTENUATION * lit_level * LIGHT_COLOR / PI;
	}
#endif
	SPECULAR_LIGHT += vec3(0.0);
}
