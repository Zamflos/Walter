shader_type canvas_item;

// Shader animado para las nuevas barras pintadas a mano (barra_salud_nueva.png y barra_bilis_nueva.png).
// Dibuja el líquido vivo (esmeralda luminoso para Salud / obsidiana y oro fundido para Bilis Negra)
// directamente dentro de la cámara de cristal del tubo, conservando el marco metálico y el reflejo del vidrio.

uniform float porcentaje : hint_range(0.0, 1.0) = 1.0;
uniform bool es_bilis = false;
uniform float pulso_alerta : hint_range(0.0, 1.0) = 0.0;
uniform vec4 rect_cristal = vec4(0.289, 0.280, 0.711, 0.706);

varying vec4 v_modulate;

void vertex() {
	v_modulate = COLOR;
}

void fragment() {
	vec4 base = texture(TEXTURE, UV);
	vec4 col = base;

	if (base.a > 0.05) {
		// Máscara suave de la cámara de cristal interior (x0, y0, x1, y1)
		float mx = smoothstep(rect_cristal.x - 0.004, rect_cristal.x + 0.008, UV.x)
				* (1.0 - smoothstep(rect_cristal.z - 0.008, rect_cristal.z + 0.004, UV.x));
		float my = smoothstep(rect_cristal.y - 0.012, rect_cristal.y + 0.022, UV.y)
				* (1.0 - smoothstep(rect_cristal.w - 0.022, rect_cristal.w + 0.012, UV.y));

		// Evita pintar sobre la línea negra de tinta del borde interior del cristal
		float luma = dot(base.rgb, vec3(0.299, 0.587, 0.114));
		float no_tinta = smoothstep(0.07, 0.14, luma);
		float dentro_cristal = mx * my * no_tinta;

		if (dentro_cristal > 0.001) {
			float p = clamp(porcentaje, 0.0, 1.0);
			float u_rel = clamp((UV.x - rect_cristal.x) / max(rect_cristal.z - rect_cristal.x, 0.001), 0.0, 1.0);
			float v_rel = clamp((UV.y - rect_cristal.y) / max(rect_cristal.w - rect_cristal.y, 0.001), 0.0, 1.0);

			// Menisco ondulante vivo en la frontera actual del líquido
			float tiene_borde = step(0.015, p) * step(p, 0.985);
			float onda_frente = sin(v_rel * 9.0 - TIME * 4.4) * 0.010 * tiene_borde;
			float p_onda = p + onda_frente;
			float mascara_lleno = (1.0 - smoothstep(p_onda - 0.014, p_onda + 0.008, u_rel)) * step(0.004, p);

			if (mascara_lleno > 0.001) {
				float dir_flujo = es_bilis ? -1.0 : 1.0;
				float ola1 = sin(u_rel * 16.0 - TIME * 3.0 * dir_flujo + v_rel * 4.5);
				float ola2 = cos(u_rel * 27.0 + TIME * 2.1 * dir_flujo - v_rel * 6.5);
				float corriente = 0.5 + 0.5 * (ola1 * 0.62 + ola2 * 0.38);

				// Micro-burbujas / partículas alquímicas viajando por el tubo
				float b1 = pow(max(0.0, sin(u_rel * 30.0 - TIME * 2.4 * dir_flujo) * sin(v_rel * 11.0 + TIME * 3.0)), 5.0);
				float b2 = pow(max(0.0, cos(u_rel * 44.0 - TIME * 1.7 * dir_flujo + 1.3) * sin(v_rel * 15.0 + TIME * 2.3 + 0.6)), 6.0);
				float burbujas = clamp((b1 + b2) * 0.9, 0.0, 1.0);

				// Brillo vivo justo en el menisco
				float menisco = exp(-pow((u_rel - p_onda) * 24.0, 2.0)) * tiene_borde;

				// Sombreado cilíndrico vertical del vidrio (más luminoso arriba-centro, profundo abajo)
				float perfil_cilindro = 0.58 + 0.42 * sin(v_rel * 3.14159);
				float reflejo_vidrio = smoothstep(0.32, 0.10, v_rel) * smoothstep(0.03, 0.14, v_rel) * 0.32;

				vec3 col_liquido;
				if (es_bilis) {
					// Bilis Negra: vetas oscuras de tinta abisal arremolinadas con oro alquímico fundido
					float remolino = 0.5 + 0.5 * sin(u_rel * 13.0 + TIME * 2.2 + sin(v_rel * 6.0 - TIME * 1.8) * 1.4);
					vec3 obsidiana = vec3(0.11, 0.08, 0.05);
					vec3 oro_medio = vec3(0.76, 0.54, 0.15);
					vec3 oro_brillo = vec3(1.0, 0.90, 0.44);
					col_liquido = mix(obsidiana, oro_medio, 0.35 + 0.55 * remolino);
					col_liquido = mix(col_liquido, oro_brillo, corriente * 0.38 + burbujas * 0.55 + menisco * 0.72);
				} else {
					// Salud: elixir esmeralda-jade bioluminiscente acorde al musgo del parallax
					vec3 esm_oscuro = vec3(0.07, 0.34, 0.25);
					vec3 esm_medio = vec3(0.16, 0.72, 0.48);
					vec3 esm_brillo = vec3(0.58, 1.0, 0.80);
					col_liquido = mix(esm_oscuro, esm_medio, 0.42 + 0.58 * corriente);
					col_liquido = mix(col_liquido, esm_brillo, burbujas * 0.52 + menisco * 0.72);
				}

				col_liquido *= perfil_cilindro;
				// Conservar el brillo especular pintado del cristal por encima del fluido
				float brillo_base_vidrio = max(0.0, luma - 0.22) * 0.85;
				col_liquido = min(vec3(1.0), col_liquido + vec3(reflejo_vidrio + brillo_base_vidrio));

				// Pulso de alerta (salud crítica en rojo-coral / bilis lista en oro vivo)
				if (pulso_alerta > 0.01) {
					float latido = 0.5 + 0.5 * sin(TIME * (es_bilis ? 5.2 : 7.8));
					vec3 col_alerta = es_bilis ? vec3(1.0, 0.94, 0.46) : vec3(1.0, 0.26, 0.22);
					col_liquido = mix(col_liquido, min(vec3(1.0), col_liquido * 0.68 + col_alerta * 0.72), pulso_alerta * latido * 0.68);
				}

				col.rgb = mix(base.rgb, col_liquido, dentro_cristal * mascara_lleno);
			}
		}
	}

	COLOR = col * v_modulate;
}
