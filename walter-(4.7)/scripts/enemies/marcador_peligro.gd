extends Node2D

@export var ancho_zona: float = 360.0
@export var altura_columna: float = 1800.0
@export var duracion_aviso: float = 1.05

var _tiempo: float = 0.0
var _impactado: bool = false
var _tiempo_explosion: float = 0.0
const DURACION_EXPLOSION: float = 0.28

func configurar(nuevo_ancho: float, nueva_duracion: float) -> void:
	ancho_zona = nuevo_ancho
	duracion_aviso = maxf(nueva_duracion, 0.2)

func activar_impacto() -> void:
	if _impactado:
		return
	_impactado = true
	_tiempo_explosion = 0.0

func _process(delta: float) -> void:
	if _impactado:
		_tiempo_explosion += delta
		queue_redraw()
		if _tiempo_explosion >= DURACION_EXPLOSION:
			queue_free()
		return

	_tiempo += delta
	queue_redraw()

func _draw() -> void:
	if _impactado:
		var t_exp: float = clampf(_tiempo_explosion / DURACION_EXPLOSION, 0.0, 1.0)
		var radio: float = lerpf(ancho_zona * 0.25, ancho_zona * 0.95, t_exp)
		var alpha_exp: float = 1.0 - t_exp
		draw_circle(Vector2.ZERO, radio * 0.75, Color(1.0, 0.35, 0.12, 0.45 * alpha_exp))
		draw_arc(Vector2.ZERO, radio, 0.0, TAU, 32, Color(1.0, 0.75, 0.25, 0.9 * alpha_exp), 14.0 * alpha_exp)
		return

	var progreso: float = clampf(_tiempo / duracion_aviso, 0.0, 1.0)
	var parpadeo: float = 0.65 + 0.35 * sin(_tiempo * (18.0 + 22.0 * progreso))

	# 1. Columna vertical de trayectoria desde arriba
	var ancho_col: float = lerpf(ancho_zona * 0.85, ancho_zona * 0.22, progreso)
	var rect_col := Rect2(-ancho_col * 0.5, -altura_columna, ancho_col, altura_columna)
	draw_rect(rect_col, Color(0.95, 0.18, 0.12, (0.10 + 0.18 * progreso) * parpadeo), true)

	# Líneas guía laterales de la columna
	var x_borde: float = ancho_zona * 0.5
	draw_line(Vector2(-x_borde, -altura_columna), Vector2(-x_borde, 0.0), Color(1.0, 0.32, 0.15, 0.35 * parpadeo), 4.0)
	draw_line(Vector2(x_borde, -altura_columna), Vector2(x_borde, 0.0), Color(1.0, 0.32, 0.15, 0.35 * parpadeo), 4.0)

	# 2. Franja de peligro sobre el suelo
	var alto_piso: float = 42.0
	var rect_base := Rect2(-ancho_zona * 0.5, -alto_piso * 0.5, ancho_zona, alto_piso)
	draw_rect(rect_base, Color(0.25, 0.03, 0.03, 0.72), true)

	# Barra interior que se expande hasta el 100% al momento del impacto
	var ancho_relleno: float = ancho_zona * progreso
	var rect_fill := Rect2(-ancho_relleno * 0.5, -alto_piso * 0.42, ancho_relleno, alto_piso * 0.84)
	var color_fill := Color(1.0, 0.25, 0.12, 0.78).lerp(Color(1.0, 0.85, 0.25, 0.95), progreso * progreso)
	draw_rect(rect_fill, color_fill, true)

	# Borde brillante de la zona en el piso
	draw_rect(rect_base, Color(1.0, 0.35, 0.18, 0.95 * parpadeo), false, 6.0)

	# 3. Triángulo de advertencia (!) sobre la zona
	var y_tri: float = -150.0 - 20.0 * sin(_tiempo * 14.0)
	var tam: float = 68.0
	var pts := PackedVector2Array([
		Vector2(0.0, y_tri - tam),
		Vector2(tam * 0.88, y_tri + tam * 0.65),
		Vector2(-tam * 0.88, y_tri + tam * 0.65)
	])
	draw_colored_polygon(pts, Color(0.95, 0.22, 0.12, 0.88 * parpadeo))
	draw_polyline(PackedVector2Array([pts[0], pts[1], pts[2], pts[0]]), Color(1.0, 0.88, 0.35, 0.95), 6.0)

	# Signo de exclamación dentro del triángulo
	draw_line(Vector2(0.0, y_tri - tam * 0.45), Vector2(0.0, y_tri + tam * 0.15), Color(1.0, 0.95, 0.8, 0.98), 10.0)
	draw_circle(Vector2(0.0, y_tri + tam * 0.38), 7.0, Color(1.0, 0.95, 0.8, 0.98))
