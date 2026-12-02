shader_type canvas_item;

// Shader para las barras de Tubo (Salud) y Bilis usando barra.png (5 estados verticales de 100% a 0%).
// Cada barra ocupa X=31..975 (ancho 944) y alto 241, espaciadas cada 512 px verticalmente (Y inicio = 137).

uniform float porcentaje : hint_range(0.0, 1.0) = 1.0;
uniform bool es_bilis = false;

const vec2 TAMANO_ATLAS = vec2(1024.0, 2860.0);
const float BARRA_X = 31.0;
const float BARRA_ANCHO = 944.0;
const float BARRA_Y0 = 137.0;
const float BARRA_ALTO = 241.0;
const float PASO_Y = 512.0;

varying vec4 v_modulate;

void vertex() {
	v_modulate = COLOR;
}

vec4 muestrear_frame(sampler2D tex, vec2 uv_local, int indice) {
	float px = BARRA_X + clamp(uv_local.x, 0.0, 1.0) * BARRA_ANCHO;
	float py = BARRA_Y0 + float(indice) * PASO_Y + clamp(uv_local.y, 0.0, 1.0) * BARRA_ALTO;
	return texture(tex, vec2(px, py) / TAMANO_ATLAS);
}

void fragment() {
	float p = clamp(porcentaje, 0.0, 1.0);
	// Frame 0 = 100% llena, Frame 4 = 0% vacía
	float f = (1.0 - p) * 4.0;
	int i0 = clamp(int(floor(f)), 0, 4);
	int i1 = min(i0 + 1, 4);
	float mezcla = fract(f);

	vec4 c0 = muestrear_frame(TEXTURE, UV, i0);
	vec4 c1 = muestrear_frame(TEXTURE, UV, i1);
	vec4 col = mix(c0, c1, mezcla);

	if (es_bilis && col.a > 0.01) {
		// Máscara limitada al interior del cristal para no alterar el marco metálico de latón
		float dentro_x = smoothstep(0.085, 0.115, UV.x) * (1.0 - smoothstep(0.885, 0.915, UV.x));
		float dentro_y = smoothstep(0.20, 0.25, UV.y) * (1.0 - smoothstep(0.75, 0.80, UV.y));

		float luma = dot(col.rgb, vec3(0.299, 0.587, 0.114));
		float brillo_liquido = max(smoothstep(0.38, 0.68, col.g), smoothstep(0.38, 0.62, luma));
		float mascara = dentro_x * dentro_y * brillo_liquido;

		if (mascara > 0.001) {
			vec3 amarillo = vec3(
				min(1.0, col.g * 1.06 + col.r * 0.12),
				min(1.0, col.g * 0.82 + col.b * 0.20),
				min(1.0, col.b * 0.30 + max(0.0, (col.b - 0.62) * 1.6))
			);
			col.rgb = mix(col.rgb, amarillo, mascara);
		}
	}

	COLOR = col * v_modulate;
}
