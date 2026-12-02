extends Node2D

@export var ancho_zona: float = 360.0
@export var altura_columna: float = 1800.0
@export var duracion_aviso: float = 1.05

var _tiempo: float = 0.0
var _impactado: bool = false
var _tiempo_explosion: float = 0.0
var _acum_redraw: float = 0.0
var _intervalo_redraw: float = 0.0
var _es_movil_ligero: bool = false
var _es_ultra_ligero: bool = false
const DURACION_EXPLOSION: float = 0.26

func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_es_movil_ligero = Settings != null and Settings.es_modo_rendimiento_movil()
	_es_ultra_ligero = Settings != null and Settings.es_modo_ultra_ligero()
	_intervalo_redraw = 0.05 if _es_ultra_ligero else (0.04 if _es_movil_ligero else 0.0)
	queue_redraw()

func configurar(nuevo_ancho: float, nueva_duracion: float) -> void:
	ancho_zona = nuevo_ancho
	duracion_aviso = maxf(nueva_duracion, 0.2)

func activar_impacto() -> void:
	if _impactado:
		return
	_impactado = true
	_tiempo_explosion = 0.0
	_acum_redraw = 0.0
	queue_redraw()

func _process(delta: float) -> void:
	if _impactado:
		_tiempo_explosion += delta
		if _tiempo_explosion >= DURACION_EXPLOSION:
			queue_free()
			return
	else:
		_tiempo += delta

	if _intervalo_redraw <= 0.0:
		queue_redraw()
	else:
		_acum_redraw += delta
		if _acum_redraw >= _intervalo_redraw:
			_acum_redraw = 0.0
			queue_redraw()

func _draw() -> void:
	if _impactado:
		var t_exp: float = clampf(_tiempo_explosion / DURACION_EXPLOSION, 0.0, 1.0)
		var radio: float = lerpf(ancho_zona * 0.25, ancho_zona * 0.95, t_exp)
		var alpha_exp: float = 1.0 - t_exp
		var segs_arco: int = 12 if _es_movil_ligero else 28
		if not _es_ultra_ligero:
			draw_circle(Vector2.ZERO, radio * 0.72, Color(1.0, 0.35, 0.12, 0.38 * alpha_exp))
		draw_arc(Vector2.ZERO, radio, 0.0, TAU, segs_arco, Color(1.0, 0.75, 0.25, 0.9 * alpha_exp), 14.0 * alpha_exp)
		return

	var progreso: float = clampf(_tiempo / duracion_aviso, 0.0, 1.0)
	var parpadeo: float = 0.65 + 0.35 * sin(_tiempo * (18.0 + 22.0 * progreso))

	# 1. Trayectoria desde arriba: en móvil se omiten columnas translúcidas gigantes para evitar overdraw GPU
	if not _es_movil_ligero:
		var ancho_col: float = lerpf(ancho_zona * 0.85, ancho_zona * 0.22, progreso)
		var rect_col := Rect2(-ancho_col * 0.5, -altura_columna, ancho_col, altura_columna)
		draw_rect(rect_col, Color(0.95, 0.18, 0.12, (0.10 + 0.18 * progreso) * parpadeo), true)

	# Líneas guía laterales ligeras
	var x_borde: float = ancho_zona * 0.5
	var alto_guia: float = 900.0 if _es_movil_ligero else altura_columna
	var col_guia := Color(1.0, 0.32, 0.15, 0.42 * parpadeo)
	draw_line(Vector2(-x_borde, -alto_guia), Vector2(-x_borde, 0.0), col_guia, 4.0)
	draw_line(Vector2(x_borde, -alto_guia), Vector2(x_borde, 0.0), col_guia, 4.0)

	# 2. Franja de peligro sobre el suelo
	var alto_piso: float = 42.0
	var rect_base := Rect2(-ancho_zona * 0.5, -alto_piso * 0.5, ancho_zona, alto_piso)
	draw_rect(rect_base, Color(0.25, 0.03, 0.03, 0.72), true)

	var ancho_relleno: float = ancho_zona * progreso
	var rect_fill := Rect2(-ancho_relleno * 0.5, -alto_piso * 0.42, ancho_relleno, alto_piso * 0.84)
	var color_fill := Color(1.0, 0.25, 0.12, 0.78).lerp(Color(1.0, 0.85, 0.25, 0.95), progreso * progreso)
	draw_rect(rect_fill, color_fill, true)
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
	if not _es_ultra_ligero:
		draw_polyline(PackedVector2Array([pts[0], pts[1], pts[2], pts[0]]), Color(1.0, 0.88, 0.35, 0.95), 6.0)

	draw_line(Vector2(0.0, y_tri - tam * 0.45), Vector2(0.0, y_tri + tam * 0.15), Color(1.0, 0.95, 0.8, 0.98), 10.0)
	draw_rect(Rect2(Vector2(-6.0, y_tri + tam * 0.32), Vector2(12.0, 12.0)), Color(1.0, 0.95, 0.8, 0.98), true)
