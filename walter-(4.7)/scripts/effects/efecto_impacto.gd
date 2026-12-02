class_name EfectoImpacto
extends Node2D

const ESCENA_PATH: String = "res://scenes/effects/EfectoImpacto.tscn"
const ESCENA_PACKED: PackedScene = preload("res://scenes/effects/EfectoImpacto.tscn")

# Tamaño de fuente FIJO para que FreeType cachee los glifos UNA sola vez en el atlas de GPU.
# El tamaño visual y el rebote se aplican por transformación GPU (cero trabones al aparecer golpes/misiles).
const FONT_SIZE_BASE: int = 48
const FONT_OUTLINE_BASE: int = 9

static var _activos: Array[EfectoImpacto] = []
static var _ultimo_tiempo_ms: int = 0
static var _ultima_pos: Vector2 = Vector2.INF

@export var texto: String = "PAW!"
@export var color_principal: Color = Color(1.0, 0.85, 0.22, 1.0)
@export var color_secundario: Color = Color(1.0, 0.32, 0.18, 1.0)
@export var escala_efecto: float = 1.0
@export var duracion: float = 0.40

var _tiempo: float = 0.0
var _acum_redraw: float = 0.0
var _intervalo_redraw: float = 0.0
var _rotacion_texto: float = 0.0
var _es_movil_ligero: bool = false
var _es_ultra_ligero: bool = false
var _ancho_texto: Vector2 = Vector2.ZERO
var _picos_estrella: PackedVector2Array = PackedVector2Array()
var _picos_borde: PackedVector2Array = PackedVector2Array()
var _picos_core: PackedVector2Array = PackedVector2Array()
var _lineas_cineticas: Array[Dictionary] = []
var _particulas: Array[Dictionary] = []

static func lanzar(
	origen: Node,
	pos_global: Vector2,
	nuevo_texto: String = "PAW!",
	color_pri: Color = Color(1.0, 0.85, 0.22, 1.0),
	nueva_escala: float = 1.0,
	color_sec: Color = Color(1.0, 0.35, 0.18, 1.0)
) -> void:
	if not is_instance_valid(origen) or not origen.is_inside_tree():
		return

	var es_movil: bool = Settings != null and Settings.es_dispositivo_movil()
	var calidad: int = Settings.calidad_grafica if Settings != null else 2
	var ultra_ligero: bool = Settings != null and Settings.es_modo_ultra_ligero()

	# Limpiar referencias liberadas
	var i: int = _activos.size() - 1
	while i >= 0:
		if not is_instance_valid(_activos[i]):
			_activos.remove_at(i)
		i -= 1

	# En móvil/bajo: evitar ráfagas duplicadas en el mismo punto y limitar simultáneos
	if es_movil or ultra_ligero:
		var ahora_ms: int = Time.get_ticks_msec()
		if ahora_ms - _ultimo_tiempo_ms < 55 and _ultima_pos.distance_squared_to(pos_global) < 110.0 * 110.0:
			return
		_ultimo_tiempo_ms = ahora_ms
		_ultima_pos = pos_global

	var max_simultaneos: int = 10
	if es_movil and calidad == 0:
		max_simultaneos = 2
	elif es_movil or ultra_ligero:
		max_simultaneos = 3
	elif calidad == 1:
		max_simultaneos = 6

	while _activos.size() >= max_simultaneos:
		var viejo: EfectoImpacto = _activos.pop_front()
		if is_instance_valid(viejo):
			viejo.queue_free()

	var fx: EfectoImpacto = ESCENA_PACKED.instantiate() as EfectoImpacto
	if fx == null:
		return
	fx.texto = nuevo_texto
	fx.color_principal = color_pri
	fx.color_secundario = color_sec
	fx.escala_efecto = nueva_escala
	var destino: Node = origen.get_tree().current_scene
	if destino == null:
		destino = origen.get_tree().root
	destino.add_child(fx)
	fx.global_position = pos_global
	_activos.append(fx)

func _ready() -> void:
	z_index = 25
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_es_movil_ligero = Settings != null and Settings.es_modo_rendimiento_movil()
	_es_ultra_ligero = Settings != null and Settings.es_modo_ultra_ligero()

	if _es_ultra_ligero:
		duracion = 0.30
		_intervalo_redraw = 0.042 # ~24 Hz en gama baja
	elif _es_movil_ligero:
		duracion = 0.34
		_intervalo_redraw = 0.033 # ~30 Hz en móvil
	else:
		_intervalo_redraw = 0.0

	_rotacion_texto = randf_range(-0.22, 0.22)
	var fuente: Font = ThemeDB.fallback_font
	if fuente != null and not texto.is_empty():
		_ancho_texto = fuente.get_string_size(texto, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE_BASE)

	_generar_estrella()
	_generar_lineas()
	_generar_particulas()
	queue_redraw()

func _exit_tree() -> void:
	var idx: int = _activos.find(self)
	if idx >= 0:
		_activos.remove_at(idx)

func _generar_estrella() -> void:
	var num_picos: int = 6 if _es_ultra_ligero else (7 if _es_movil_ligero else 10)
	var total: int = num_picos * 2
	_picos_estrella.resize(total)
	_picos_borde.resize(total)
	_picos_core.resize(total)
	for i: int in total:
		var ang: float = (TAU * float(i)) / float(total) + randf_range(-0.08, 0.08)
		var radio: float = randf_range(155.0, 220.0) if i % 2 == 0 else randf_range(58.0, 84.0)
		var pt: Vector2 = Vector2.RIGHT.rotated(ang) * radio * escala_efecto
		_picos_estrella[i] = pt
		_picos_borde[i] = pt * 1.12
		_picos_core[i] = pt * 0.55

func _generar_lineas() -> void:
	var cantidad: int = 4 if _es_ultra_ligero else (6 if _es_movil_ligero else 10)
	for i: int in cantidad:
		var ang: float = (TAU * float(i)) / float(cantidad) + randf_range(-0.18, 0.18)
		_lineas_cineticas.append({
			"dir": Vector2.RIGHT.rotated(ang),
			"inicio": randf_range(95.0, 145.0) * escala_efecto,
			"largo": randf_range(120.0, 225.0) * escala_efecto,
			"grosor": randf_range(10.0, 18.0) * escala_efecto,
			"oscuro": i % 2 == 0
		})

func _generar_particulas() -> void:
	if _es_ultra_ligero or (Settings != null and not Settings.particulas_activas):
		return
	var cantidad: int = 4 if _es_movil_ligero else 12
	for i: int in cantidad:
		var ang: float = randf_range(0.0, TAU)
		var vel: float = randf_range(420.0, 1140.0) * escala_efecto
		var col: Color
		match i % 3:
			0:
				col = color_principal
			1:
				col = color_secundario
			_:
				col = Color(0.08, 0.09, 0.1, 1.0)
		_particulas.append({
			"pos": Vector2.ZERO,
			"vel": Vector2.RIGHT.rotated(ang) * vel,
			"tam": randf_range(16.0, 32.0) * escala_efecto,
			"color": col,
		})

func _process(delta: float) -> void:
	_tiempo += delta
	if _tiempo >= duracion:
		queue_free()
		return

	if not _particulas.is_empty():
		var drag: float = minf(delta * 5.5, 1.0)
		for p: Dictionary in _particulas:
			p["pos"] = (p["pos"] as Vector2) + (p["vel"] as Vector2) * delta
			p["vel"] = (p["vel"] as Vector2).lerp(Vector2.ZERO, drag)

	if _intervalo_redraw <= 0.0:
		queue_redraw()
	else:
		_acum_redraw += delta
		if _acum_redraw >= _intervalo_redraw:
			_acum_redraw = 0.0
			queue_redraw()

func _draw() -> void:
	var t: float = clampf(_tiempo / duracion, 0.0, 1.0)
	var alpha: float = 1.0 - pow(t, 1.6)

	# 1. Estrella cómic escalada por transformación GPU (cero copias de arreglos por fotograma)
	if t < 0.72 and _picos_estrella.size() >= 6:
		var t_est: float = t / 0.72
		var esc_est: float = lerpf(0.35, 1.28, sqrt(t_est))
		var alpha_est: float = 1.0 - pow(t_est, 1.8)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE * esc_est)
		if not _es_ultra_ligero:
			draw_colored_polygon(_picos_borde, Color(0.05, 0.06, 0.07, 0.9 * alpha_est))
		draw_colored_polygon(_picos_estrella, Color(color_principal.r, color_principal.g, color_principal.b, 0.92 * alpha_est))
		if t_est < 0.45 and not _es_ultra_ligero:
			draw_colored_polygon(_picos_core, Color(1.0, 1.0, 1.0, (1.0 - t_est / 0.45) * 0.95))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# 2. Líneas cinéticas radiales (líneas rápidas en móvil, triángulos en PC Alto)
	var avance_linea: float = lerpf(0.6, 1.55, t)
	for l: Dictionary in _lineas_cineticas:
		var dir: Vector2 = l["dir"]
		var p1: Vector2 = dir * float(l["inicio"]) * avance_linea
		var p2: Vector2 = p1 + dir * float(l["largo"]) * (1.0 - t * 0.45)
		var col_l: Color = Color(0.05, 0.06, 0.07, alpha * 0.9) if l["oscuro"] else Color(1.0, 0.97, 0.85, alpha * 0.85)
		if _es_movil_ligero:
			draw_line(p1, p2, col_l, maxf(float(l["grosor"]) * (1.0 - t * 0.65), 2.0), false)
		else:
			var perp: Vector2 = Vector2(-dir.y, dir.x) * float(l["grosor"]) * (1.0 - t * 0.7)
			draw_colored_polygon(PackedVector2Array([p1 - perp, p2, p1 + perp]), col_l)

	# 3. Partículas ligeras (cuadrados de 2 triángulos en vez de círculos de 32 vértices)
	for p: Dictionary in _particulas:
		var pos: Vector2 = p["pos"]
		var tam: float = float(p["tam"]) * (1.0 - t * 0.75)
		if tam <= 1.5:
			continue
		var col_p: Color = p["color"]
		col_p.a *= alpha
		draw_rect(Rect2(pos - Vector2(tam * 0.5, tam * 0.5), Vector2(tam, tam)), col_p, true)

	# 4. Onomatopeya cómic con tamaño de fuente FIJO + escala por matriz GPU (0 re-rasterización)
	if not texto.is_empty():
		var fuente: Font = ThemeDB.fallback_font
		if fuente != null:
			var rebote: float = 1.0 + 0.40 * sin(minf(t * 3.2, 1.0) * PI)
			var pos_txt := Vector2(0.0, -110.0 * escala_efecto - t * 135.0 * escala_efecto)
			var escala_txt: float = (112.0 / float(FONT_SIZE_BASE)) * escala_efecto * rebote
			var origen_txt := Vector2(-_ancho_texto.x * 0.5, _ancho_texto.y * 0.25)

			draw_set_transform(pos_txt, _rotacion_texto, Vector2.ONE * escala_txt)
			if not _es_movil_ligero:
				draw_string(fuente, origen_txt + Vector2(4.0, 5.0), texto, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE_BASE, Color(0.03, 0.03, 0.04, 0.88 * alpha))
			draw_string_outline(fuente, origen_txt, texto, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE_BASE, FONT_OUTLINE_BASE, Color(0.04, 0.05, 0.06, alpha))
			draw_string(fuente, origen_txt, texto, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE_BASE, Color(color_principal.r, color_principal.g, color_principal.b, alpha))
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
