shader_type canvas_item;

// Vaivén submarino ligero en GPU para algas, helechos, flores y plantas colgantes.
// Diseñado para sprites anclados por su base (VERTEX.y = 0 en la raíz del suelo o del techo).

uniform float amplitud : hint_range(0.0, 80.0) = 18.0;
uniform float velocidad : hint_range(0.0, 6.0) = 1.35;
uniform float altura_referencia : hint_range(50.0, 2000.0) = 500.0;
uniform float brillo_biolum : hint_range(0.0, 0.5) = 0.0;

void vertex() {
	float fase = MODEL_MATRIX[3].x * 0.0023 + MODEL_MATRIX[3].y * 0.0017;
	float peso = clamp(abs(VERTEX.y) / max(altura_referencia, 1.0), 0.0, 1.5);
	float onda = sin(TIME * velocidad + fase) + 0.35 * sin(TIME * velocidad * 1.9 + fase * 1.7 + VERTEX.y * 0.004);
	VERTEX.x += onda * amplitud * peso * peso;
}

void fragment() {
	if (brillo_biolum > 0.001 && COLOR.a > 0.01) {
		float pulso = 0.85 + 0.15 * sin(TIME * 2.1);
		COLOR.rgb += COLOR.rgb * brillo_biolum * pulso;
	}
}
