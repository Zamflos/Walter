extends Control

@export var es_movimiento: bool = true
@export var es_apuntado: bool = false

@export var deadzone: float = 0.22
@export var umbral_eje_x: float = 0.26
@export var umbral_eje_y: float = 0.45
@export var max_distance: float = 72.0
@export var margen_tactil: float = 28.0
@export var solo_en_tactil: bool = true

@onready var base: TextureRect = $Base
@onready var stick: TextureRect = $Stick

var touching: bool = false
var touch_index: int = -1
var direction: Vector2 = Vector2.ZERO
var ultima_direccion_valida: Vector2 = Vector2.ZERO
var was_aiming: bool = false

# Se mantienen ambos nombres (con y sin tilde) por compatibilidad
signal disparar_arpón(direccion: Vector2)
signal disparar_arpon(direccion: Vector2)
signal apuntado_actualizado(direccion: Vector2, activo: bool)

func _ready() -> void:
	if solo_en_tactil:
		visible = DisplayServer.is_touchscreen_available() or OS.has_feature("mobile")
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_centrar_stick()
	resized.connect(_centrar_stick)

func _centrar_stick() -> void:
	if stick:
		if not touching:
			stick.position = (size - stick.size) * 0.5

func configurar_dimension(diametro: float, nuevo_margen: float = -1.0) -> void:
	var d: float = maxf(diametro, 48.0)
	max_distance = d * 0.39
	if nuevo_margen >= 0.0:
		margen_tactil = nuevo_margen
	if stick:
		stick.size = Vector2.ONE * (d * 0.46)
		if not touching:
			stick.position = (Vector2(d, d) - stick.size) * 0.5

func _radio_efectivo() -> float:
	var radio_tam: float = minf(size.x, size.y) * 0.42
	return radio_tam if radio_tam > 10.0 else max_distance

func _a_local(screen_pos: Vector2) -> Vector2:
	return get_global_transform_with_canvas().affine_inverse() * screen_pos

func _input(event: InputEvent) -> void:
	if not visible or not is_visible_in_tree():
		return

	if event is InputEventScreenTouch:
		_handle_touch(event as InputEventScreenTouch)
	elif event is InputEventScreenDrag and touching and (event as InputEventScreenDrag).index == touch_index:
		_update_stick((event as InputEventScreenDrag).position)

func _handle_touch(event: InputEventScreenTouch) -> void:
	if event.pressed:
		if touching:
			return
		var local: Vector2 = _a_local(event.position)
		var area_toque: Rect2 = Rect2(Vector2.ZERO, size).grow(margen_tactil)
		if not area_toque.has_point(local):
			return
		touching = true
		touch_index = event.index
		was_aiming = false
		ultima_direccion_valida = Vector2.ZERO
		_update_stick(event.position)
	else:
		if touching and event.index == touch_index:
			_release()

func _update_stick(screen_pos: Vector2) -> void:
	var local: Vector2 = _a_local(screen_pos)
	var center: Vector2 = size * 0.5
	var offset: Vector2 = local - center
	var radio: float = _radio_efectivo()

	if offset.length() > radio:
		offset = offset.normalized() * radio

	if stick:
		stick.position = (size - stick.size) * 0.5 + offset

	var strength: float = offset.length() / maxf(radio, 1.0)
	if strength < deadzone:
		direction = Vector2.ZERO
	else:
		direction = offset.normalized() * ((strength - deadzone) / maxf(1.0 - deadzone, 0.001))
		ultima_direccion_valida = direction.normalized()
		was_aiming = true

	if es_movimiento:
		_simular_movimiento()
	elif es_apuntado:
		apuntado_actualizado.emit(direction, direction.length() > 0.08)

func _release() -> void:
	var dir_disparo: Vector2 = Vector2.ZERO
	if es_apuntado and was_aiming:
		if direction.length() > 0.08:
			dir_disparo = direction.normalized()
		elif ultima_direccion_valida.length() > 0.1:
			dir_disparo = ultima_direccion_valida.normalized()

	touching = false
	touch_index = -1
	direction = Vector2.ZERO
	ultima_direccion_valida = Vector2.ZERO
	was_aiming = false
	_centrar_stick()

	if es_movimiento:
		_soltar_movimiento()
	elif es_apuntado:
		apuntado_actualizado.emit(Vector2.ZERO, false)
		if dir_disparo != Vector2.ZERO:
			disparar_arpon.emit(dir_disparo)
			disparar_arpón.emit(dir_disparo)

func _simular_movimiento() -> void:
	if direction.x < -umbral_eje_x:
		Input.action_press("mover_izquierda")
		Input.action_release("mover_derecha")
	elif direction.x > umbral_eje_x:
		Input.action_press("mover_derecha")
		Input.action_release("mover_izquierda")
	else:
		Input.action_release("mover_izquierda")
		Input.action_release("mover_derecha")

	if direction.y < -umbral_eje_y:
		Input.action_press("mover_arriba")
		Input.action_release("mover_abajo")
	elif direction.y > umbral_eje_y:
		Input.action_press("mover_abajo")
		Input.action_release("mover_arriba")
	else:
		Input.action_release("mover_arriba")
		Input.action_release("mover_abajo")

func _soltar_movimiento() -> void:
	Input.action_release("mover_izquierda")
	Input.action_release("mover_derecha")
	Input.action_release("mover_arriba")
	Input.action_release("mover_abajo")

func reiniciar() -> void:
	touching = false
	touch_index = -1
	direction = Vector2.ZERO
	ultima_direccion_valida = Vector2.ZERO
	was_aiming = false
	_centrar_stick()
	if es_movimiento:
		_soltar_movimiento()
	elif es_apuntado:
		apuntado_actualizado.emit(Vector2.ZERO, false)

func get_direction() -> Vector2:
	return direction

func is_aiming() -> bool:
	return direction.length() > 0.08
