shader_type canvas_item;

// Cristal de casco de buceo ligero (SIN hint_screen_texture):
// Cero copias de backbuffer ni mipmaps, conserva el tinte curvo, viñeta y reflejos del HUD.

uniform float aspect = 2.2;
uniform float glass_opacity : hint_range(0.0, 1.0) = 0.86;
uniform float corner_radius : hint_range(0.0, 1.0) = 0.435;
uniform float corner_feather : hint_range(0.005, 0.3) = 0.13;
uniform float corner_fade : hint_range(0.0, 0.8) = 0.288;
uniform float fade_curve : hint_range(0.5, 3.0) = 0.85;
uniform float corner_darken : hint_range(0.0, 0.8) = 0.62;
uniform vec4 glass_tint : source_color = vec4(0.08, 0.32, 0.29, 0.52);
uniform vec4 deep_tint : source_color = vec4(0.015, 0.08, 0.10, 0.72);
uniform float reflection_strength : hint_range(0.0, 1.0) = 0.32;
uniform vec4 reflection_color : source_color = vec4(0.85, 1.0, 0.95, 1.0);

float box_sd(vec2 pa, vec2 hs, float rad) {
	float r = min(rad, min(hs.x, hs.y));
	vec2 q = abs(pa) - (hs - vec2(r));
	return length(max(q, vec2(0.0))) + min(max(q.x, q.y), 0.0) - r;
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	vec2 pa = vec2(p.x * aspect, p.y);
	float sd = box_sd(pa, vec2(aspect, 1.0), corner_radius);
	float e = pow(abs(p.x), 4.0) + pow(abs(p.y), 4.0);
	float corner_amt = smoothstep(1.0, 2.0, e);
	float fade_w = max(mix(corner_feather, corner_fade, corner_amt), 0.001);
	float t = clamp(-sd / fade_w, 0.0, 1.0);
	float mask = pow(smoothstep(0.0, 1.0, t), fade_curve);

	float edge = max(smoothstep(0.32, 1.3, e), smoothstep(-corner_darken, 0.0, sd));
	vec3 col = mix(glass_tint.rgb, deep_tint.rgb, clamp(edge * 0.75, 0.0, 1.0));

	// Reflejos diagonales y arco superior izquierdo sin ruido fbm costoso
	float dd = dot(pa, vec2(0.8829, 0.4695));
	float s1 = smoothstep(0.22, 0.0, abs(dd + 0.9));
	float s2 = smoothstep(0.07, 0.0, abs(dd + 0.35));
	float streaks = (s1 * 0.45 + s2 * 0.85) * smoothstep(1.0, -0.4, p.y);

	float ring = abs(length(p * vec2(0.62, 1.0)) - 0.85);
	float arc = smoothstep(0.05, 0.0, ring) * smoothstep(0.35, 0.8, dot(normalize(p + 0.0001), normalize(vec2(-0.6, -1.0))));

	col += reflection_color.rgb * (streaks * 0.45 + arc * 0.75) * reflection_strength;
	float alpha = clamp(glass_tint.a + edge * 0.35 + (streaks + arc) * reflection_strength * 0.4, 0.0, 0.92);
	COLOR = vec4(clamp(col, 0.0, 1.0), alpha * mask * glass_opacity);
}
