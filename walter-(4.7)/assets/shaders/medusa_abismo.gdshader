shader_type canvas_item;

// Ondulación orgánica de tentáculos y pulso bioluminiscente para la Medusa Abisal.
uniform float amplitud_tentaculos : hint_range(0.0, 20.0) = 6.5;
uniform float velocidad_onda : hint_range(0.0, 8.0) = 3.2;
uniform float pulso_brillo : hint_range(0.0, 0.5) = 0.18;

void vertex() {
	// En los sprites 256x256 centrados, VERTEX.y > 0 corresponde a los tentáculos inferiores
	float factor_tentaculo = clamp((VERTEX.y + 10.0) / 135.0, 0.0, 1.0);
	float fase = MODEL_MATRIX[3].x * 0.004 + VERTEX.y * 0.045;
	VERTEX.x += sin(TIME * velocidad_onda + fase) * amplitud_tentaculos * factor_tentaculo * factor_tentaculo;
}

void fragment() {
	if (COLOR.a > 0.01 && pulso_brillo > 0.001) {
		// Realza sutilmente los tonos cian bioluminiscentes
		float es_cian = smoothstep(0.45, 0.85, max(COLOR.g, COLOR.b) - COLOR.r * 0.5);
		float pulso = 0.5 + 0.5 * sin(TIME * 2.6);
		COLOR.rgb += vec3(0.08, 0.45, 0.42) * es_cian * pulso_brillo * (0.6 + 0.6 * pulso);
	}
}
