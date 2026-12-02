extends ColorRect
# Ponlo en el ColorRect que tiene el shader agua_abismo.gdshader.

@export var jugador: Node2D
@export var y_superficie: float = 0.0       # Y del mundo donde la profundidad es 0 (luz)
@export var y_abismo: float = 12000.0       # Y del mundo donde la profundidad es 1 (oscuridad total)
@export var suavizado_profundidad: float = 2.0

var profundidad_actual: float = 0.0
var _mat: ShaderMaterial = null
var _calidad_cache: int = 1
var _vp_size_cache: Vector2 = Vector2.ZERO

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_mat = material as ShaderMaterial
	if Settings:
		if not Settings.ajustes_cambiados.is_connected(_aplicar_ajustes_graficos):
			Settings.ajustes_cambiados.connect(_aplicar_ajustes_graficos)
		_aplicar_ajustes_graficos()

func _aplicar_ajustes_graficos() -> void:
	var activo: bool = Settings.filtro_agua if Settings else true
	_calidad_cache = Settings.calidad_grafica if Settings else 1
	visible = activo
	set_process(activo)
	if _mat != null:
		_mat.set_shader_parameter("calidad_shader", _calidad_cache)

func _process(delta: float) -> void:
	if jugador == null or _mat == null or not visible:
		return

	var vp := get_viewport()
	var ct: Transform2D = vp.get_canvas_transform()
	var vp_size: Vector2 = vp.get_visible_rect().size
	if vp_size.x <= 0.0 or vp_size.y <= 0.0:
		return

	# Posición del jugador en UV de pantalla (para la luz a su alrededor)
	var pos_pantalla: Vector2 = ct * jugador.global_position
	_mat.set_shader_parameter("posicion_jugador", pos_pantalla / vp_size)

	# Solo subir parámetros de cámara/mundo si calidad >= Medio (en Bajo no hay burbujas en shader)
	if _calidad_cache >= 1:
		_mat.set_shader_parameter("offset_camara", ct.affine_inverse().origin)
		_mat.set_shader_parameter("zoom_camara", maxf(ct.get_scale().x, 0.001))
		if vp_size != _vp_size_cache:
			_vp_size_cache = vp_size
			_mat.set_shader_parameter("tamano_viewport", vp_size)

	# Profundidad según la altura del jugador, con transición suave
	var objetivo: float = clampf(inverse_lerp(y_superficie, y_abismo, jugador.global_position.y), 0.0, 1.0)
	profundidad_actual = lerpf(profundidad_actual, objetivo, 1.0 - exp(-suavizado_profundidad * delta))
	_mat.set_shader_parameter("profundidad", profundidad_actual)
