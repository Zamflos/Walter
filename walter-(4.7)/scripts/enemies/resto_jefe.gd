extends Node2D
class_name RestoJefe

# Pieza física destruida del Coloso de Mortero que sale despedida en la explosión,
# rebota contra el suelo de la arena y permanece rota en el piso.

var velocidad: Vector2 = Vector2.ZERO
var velocidad_angular: float = 0.0
var gravedad: float = 2900.0
var radio_base: float = 110.0
var rebotes: int = 0
var asentado: bool = false
var _tiempo_humo: float = 0.0
var _duracion_humo: float = 3.8
var _sprite: Sprite2D = null

func configurar(textura: Texture2D, escala_pieza: Vector2, vel_inicial: Vector2, giro_inicial: float, rot_inicial: float = 0.0) -> void:
	z_index = -1
	rotation = rot_inicial
	velocidad = vel_inicial
	velocidad_angular = giro_inicial

	_sprite = Sprite2D.new()
	_sprite.texture = textura
	_sprite.scale = escala_pieza
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	add_child(_sprite)

	if textura:
		radio_base = maxf(textura.get_size().y * escala_pieza.y * 0.36, 65.0)

func _physics_process(delta: float) -> void:
	if _tiempo_humo < _duracion_humo:
		_tiempo_humo += delta
		queue_redraw()

	if asentado:
		if _tiempo_humo >= _duracion_humo:
			set_physics_process(false)
			queue_redraw()
		return

	velocidad.y = minf(velocidad.y + gravedad * delta, 3200.0)
	var pos_siguiente: Vector2 = global_position + velocidad * delta

	# Detectar suelo (capa de colisión 8 = terreno) mediante raycast ligero
	if velocidad.y > 0.0 and get_world_2d() != null:
		var desde := Vector2(global_position.x, global_position.y)
		var hasta := Vector2(pos_siguiente.x, pos_siguiente.y + radio_base)
		var consulta := PhysicsRayQueryParameters2D.create(desde, hasta, 8)
		var choque: Dictionary = get_world_2d().direct_space_state.intersect_ray(consulta)
		if not choque.is_empty():
			var y_suelo: float = (choque.position as Vector2).y - radio_base * 0.72
			global_position = Vector2(pos_siguiente.x, y_suelo)
			rebotes += 1
			if rebotes >= 2 or absf(velocidad.y) < 340.0:
				velocidad = Vector2.ZERO
				velocidad_angular = 0.0
				asentado = true
				# Inclinar ligeramente como chatarra apoyada en el suelo
				rotation = clampf(wrapf(rotation, -PI, PI), -0.65, 0.65)
			else:
				velocidad.y = -absf(velocidad.y) * 0.34
				velocidad.x *= 0.52
				velocidad_angular *= 0.45
			return

	global_position = pos_siguiente
	rotation += velocidad_angular * delta

	# Freno de seguridad si cayera fuera del límite inferior
	if global_position.y > 45000.0:
		asentado = true
		set_physics_process(false)

func _draw() -> void:
	# Columnas sutiles de humo y brasas saliendo de los restos recién destruidos
	if _tiempo_humo >= _duracion_humo:
		return
	var fade: float = 1.0 - clampf(_tiempo_humo / _duracion_humo, 0.0, 1.0)
	for i: int in 3:
		var t_p: float = fmod(_tiempo_humo * 0.85 + float(i) * 0.33, 1.0)
		var pos_h := Vector2(sin(_tiempo_humo * 2.5 + float(i) * 2.1) * 32.0, -45.0 - t_p * 170.0)
		var r_h: float = lerpf(28.0, 74.0, t_p)
		var a_h: float = (1.0 - t_p) * fade * 0.32
		draw_circle(pos_h, r_h, Color(0.10, 0.12, 0.12, a_h))
	if fade > 0.35:
		var a_brasa: float = (fade - 0.35) * 0.85
		draw_circle(Vector2(0.0, -10.0), 34.0 * fade, Color(1.0, 0.48, 0.14, a_brasa * 0.35))
