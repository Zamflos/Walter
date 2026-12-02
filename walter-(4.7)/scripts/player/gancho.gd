extends Node2D
# Gancho tentáculo: va como hijo del jugador.
# Estructura:
#   Gancho (Node2D)  <- este script
#   ├── Cuerda (Line2D)
#   └── Punta (Sprite2D o AnimatedSprite2D)

enum Estado { INACTIVO, LANZANDO, ENGANCHADO, REGRESANDO }

const TEXTURA_TENTACULO: Texture2D = preload("res://assets/sprites/player/atack/Arpon/tentaculo_gancho.png")

@export var alcance_maximo: float = 1400.0      # qué tan lejos llega el gancho
@export var rapidez_lanzamiento: float = 5400.0 # velocidad del tentáculo propulsado
@export var rapidez_regreso: float = 7400.0     # velocidad al recogerse al brazo
@export var recarga: float = 0.28
@export_flags_2d_physics var capas_enganchables: int = 8  # capa 4 = Mapa
@export var largo_arpon: float = 0.0  # respaldo manual si se requiere; normalmente se acopla a la cola de Punta

@export_group("Física del Tentáculo")
@export var segmentos_cuerda: int = 18
@export var grosor_tentaculo: float = 40.0
@export var gravedad_cuerda: float = 1750.0
@export var amortiguacion_agua: float = 0.90
@export var iteraciones_verlet: int = 8
@export var amplitud_desenrosque: float = 125.0
@export var frecuencia_desenrosque: float = 13.0
@export var velocidad_onda_desenrosque: float = 30.0
@export var amplitud_latigo_regreso: float = 58.0

@onready var cuerda: Line2D = $Cuerda
@onready var punta: Node2D = $Punta

var estado: Estado = Estado.INACTIVO
var punto_enganche: Vector2 = Vector2.ZERO
var direccion: Vector2 = Vector2.RIGHT
var distancia_recorrida: float = 0.0
var tiempo_recarga: float = 0.0
var posicion_x_base: float = 0.0
var lanzado_por_joystick: bool = false

# Simulación Verlet del tentáculo (en coordenadas globales para inercia real)
var _nodos_pos: PackedVector2Array = PackedVector2Array()
var _nodos_prev: PackedVector2Array = PackedVector2Array()
var _tiempo_tentaculo: float = 0.0
var _vibracion_impacto: float = 0.0
var _sentido_espiral: float = 1.0

# Mira visual cuando se apunta con JoystickArpon en móvil
var _mira_activa: bool = false
var _mira_direccion: Vector2 = Vector2.ZERO
var _mira_fin_local: Vector2 = Vector2.ZERO
var _mira_enganchable: bool = false

func _ready() -> void:
	# La punta se mueve en coordenadas del mundo, no sigue al jugador
	punta.top_level = true
	posicion_x_base = absf(position.x)
	_configurar_estilo_tentaculo()
	ocultar()
	configurar_control()

func _configurar_estilo_tentaculo() -> void:
	if cuerda == null:
		return
	cuerda.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	cuerda.texture = TEXTURA_TENTACULO
	cuerda.texture_mode = Line2D.LINE_TEXTURE_TILE
	cuerda.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	cuerda.default_color = Color(1.0, 1.0, 1.0, 1.0)
	cuerda.width = grosor_tentaculo
	cuerda.joint_mode = Line2D.LINE_JOINT_ROUND
	cuerda.begin_cap_mode = Line2D.LINE_CAP_ROUND
	cuerda.end_cap_mode = Line2D.LINE_CAP_ROUND
	cuerda.antialiased = true

	# Más grueso en el brazo y más fino hacia la punta del arpón
	var curva := Curve.new()
	curva.min_value = 0.0
	curva.max_value = 1.2
	curva.add_point(Vector2(0.0, 1.12))
	curva.add_point(Vector2(0.45, 0.92))
	curva.add_point(Vector2(1.0, 0.62))
	cuerda.width_curve = curva

# Clic derecho o tecla E
func configurar_control() -> void:
	if InputMap.has_action("gancho"):
		return
	InputMap.add_action("gancho")
	var clic := InputEventMouseButton.new()
	clic.button_index = MOUSE_BUTTON_RIGHT
	InputMap.action_add_event("gancho", clic)
	var tecla := InputEventKey.new()
	tecla.physical_keycode = KEY_E
	InputMap.action_add_event("gancho", tecla)

func _physics_process(delta: float) -> void:
	# El gancho sale del brazo del lado hacia donde mira el jugador
	var jugador := get_parent()
	if "mirando" in jugador:
		position.x = posicion_x_base * jugador.mirando

	if tiempo_recarga > 0.0:
		tiempo_recarga -= delta

	_actualizar_mira_arpon(jugador)

	match estado:
		Estado.INACTIVO:
			if Input.is_action_just_pressed("gancho") and tiempo_recarga <= 0.0:
				var objetivo: Vector2 = _calcular_objetivo_lanzamiento(jugador)
				lanzar(objetivo)

		Estado.LANZANDO:
			_tiempo_tentaculo += delta
			avanzar_punta(delta)
			_simular_desenrosque(delta)
		Estado.ENGANCHADO:
			_tiempo_tentaculo += delta
			punta.global_position = punto_enganche
			_simular_verlet_enganchado(delta, jugador)
		Estado.REGRESANDO:
			_tiempo_tentaculo += delta
			regresar_punta(delta)
			if estado == Estado.REGRESANDO:
				_simular_verlet_regreso(delta)

	if estado != Estado.INACTIVO:
		actualizar_cuerda()

func _actualizar_mira_arpon(jugador: Node) -> void:
	var nueva_activa: bool = false
	var nueva_dir: Vector2 = Vector2.ZERO

	if "joystick_arpon" in jugador and jugador.joystick_arpon \
			and jugador.joystick_arpon.has_method("is_aiming") \
			and jugador.joystick_arpon.is_aiming():
		nueva_dir = jugador.joystick_arpon.get_direction().normalized()
		nueva_activa = nueva_dir.length_squared() > 0.01

	if not nueva_activa:
		if _mira_activa:
			_mira_activa = false
			queue_redraw()
		return

	_mira_activa = true
	_mira_direccion = nueva_dir

	var desde: Vector2 = global_position
	var hasta: Vector2 = desde + _mira_direccion * alcance_maximo
	var consulta := PhysicsRayQueryParameters2D.create(desde, hasta, capas_enganchables)
	if jugador is CollisionObject2D:
		consulta.exclude = [jugador.get_rid()]
	var choque: Dictionary = get_world_2d().direct_space_state.intersect_ray(consulta)
	if not choque.is_empty():
		_mira_fin_local = to_local(choque.position)
		_mira_enganchable = true
	else:
		_mira_fin_local = to_local(hasta)
		_mira_enganchable = false
	queue_redraw()

func _calcular_objetivo_lanzamiento(jugador: Node) -> Vector2:
	var usando_tactil: bool = Settings.debe_mostrar_controles_tactiles() if Settings else OS.has_feature("mobile")

	# 1. Móvil / táctil activo: joystick de apuntado del arpón
	if usando_tactil and "joystick_arpon" in jugador and jugador.joystick_arpon \
			and jugador.joystick_arpon.visible \
			and jugador.joystick_arpon.has_method("is_aiming") \
			and jugador.joystick_arpon.is_aiming():
		var dir_a: Vector2 = jugador.joystick_arpon.get_direction().normalized()
		return global_position + dir_a * alcance_maximo

	# 2. Móvil / táctil activo: botón rápido de gancho mientras mueve el stick izquierdo
	if usando_tactil and "joystick_movimiento" in jugador and jugador.joystick_movimiento \
			and jugador.joystick_movimiento.visible \
			and jugador.joystick_movimiento.has_method("get_direction"):
		var dir_m: Vector2 = jugador.joystick_movimiento.get_direction()
		if dir_m.length() > 0.25:
			return global_position + dir_m.normalized() * alcance_maximo

	# 3. En móvil real sin stick inclinado: diagonal hacia adelante-arriba (evita apuntar al botón tocado)
	if Settings != null and Settings.es_dispositivo_movil() and usando_tactil:
		var lado: float = jugador.mirando if "mirando" in jugador else 1.0
		return global_position + Vector2(lado, -0.45).normalized() * alcance_maximo

	# 4. En PC: siempre apunta al cursor del mouse
	return get_global_mouse_position()

func lanzar_en_direccion(dir: Vector2) -> bool:
	if dir.length_squared() <= 0.001:
		return false
	if estado == Estado.ENGANCHADO or estado == Estado.LANZANDO:
		ocultar()
		estado = Estado.INACTIVO
	elif estado == Estado.REGRESANDO or tiempo_recarga > 0.0:
		ocultar()
		estado = Estado.INACTIVO
		tiempo_recarga = 0.0

	var jugador := get_parent()
	if "mirando" in jugador and absf(dir.x) > 0.1:
		jugador.mirando = signf(dir.x)
		position.x = posicion_x_base * jugador.mirando

	lanzar(global_position + dir.normalized() * alcance_maximo)
	lanzado_por_joystick = true
	return true

func lanzar(objetivo: Vector2) -> void:
	lanzado_por_joystick = false
	var jugador := get_parent()
	if "mirando" in jugador and absf(objetivo.x - jugador.global_position.x) > 12.0:
		jugador.mirando = signf(objetivo.x - jugador.global_position.x)
		position.x = posicion_x_base * jugador.mirando

	direccion = (objetivo - global_position).normalized()
	if direccion == Vector2.ZERO:
		return
	punta.global_position = global_position
	punta.rotation = direccion.angle()
	punta.reset_physics_interpolation()
	distancia_recorrida = 0.0
	_tiempo_tentaculo = 0.0
	_vibracion_impacto = 0.0
	_sentido_espiral = jugador.mirando if ("mirando" in jugador and jugador.mirando != 0.0) else 1.0
	_inicializar_cadena(global_position)
	punta.visible = true
	cuerda.visible = true
	estado = Estado.LANZANDO
	animar("lanzando")
	AudioManager.reproducir_sfx("gancho", -3.0, 0.08)

func _obtener_cola_punta_global() -> Vector2:
	if largo_arpon > 0.0:
		return punta.global_position - Vector2.RIGHT.rotated(punta.rotation) * largo_arpon
	if punta is AnimatedSprite2D or punta is Sprite2D:
		return punta.to_global(Vector2(-380.0, 0.0))
	return punta.global_position

func _inicializar_cadena(pos_origen: Vector2) -> void:
	var n: int = maxi(segmentos_cuerda + 1, 6)
	_nodos_pos.resize(n)
	_nodos_prev.resize(n)
	for i: int in n:
		_nodos_pos[i] = pos_origen
		_nodos_prev[i] = pos_origen

func _simular_desenrosque(delta: float) -> void:
	var n: int = _nodos_pos.size()
	if n < 3:
		return
	var inicio: Vector2 = global_position
	var fin: Vector2 = _obtener_cola_punta_global()
	var vector_tramo: Vector2 = fin - inicio
	var largo: float = vector_tramo.length()
	var dir_tramo: Vector2 = vector_tramo / maxf(largo, 0.001) if largo > 1.0 else direccion
	var perp: Vector2 = Vector2(-dir_tramo.y, dir_tramo.x) * _sentido_espiral

	# Al salir del brazo está enrollado en espiral y se va estirando conforme avanza
	var progreso_estirado: float = clampf(largo / maxf(alcance_maximo, 1.0), 0.0, 1.0)
	var amp_actual: float = amplitud_desenrosque * lerpf(1.15, 0.42, progreso_estirado) * clampf(largo / 260.0, 0.15, 1.0)

	_nodos_prev[0] = inicio
	_nodos_pos[0] = inicio
	_nodos_prev[n - 1] = fin
	_nodos_pos[n - 1] = fin

	for i: int in range(1, n - 1):
		var t: float = float(i) / float(n - 1)
		var base: Vector2 = inicio.lerp(fin, t)
		var envolvente: float = sin(t * PI)
		# Doble armónico: onda látigo principal + rizo más rápido cerca del brazo
		var fase: float = t * frecuencia_desenrosque - _tiempo_tentaculo * velocidad_onda_desenrosque
		var onda_perp: float = sin(fase) * 0.78 + sin(fase * 1.85 + 0.7) * 0.22
		var rizo_long: float = cos(fase) * (amp_actual * 0.28) * (1.0 - t)
		var nuevo_pos: Vector2 = base + perp * (onda_perp * amp_actual * envolvente) + dir_tramo * (rizo_long * envolvente)

		# Conserva velocidad parcial para que al clavarse pase suave a física Verlet
		_nodos_prev[i] = _nodos_pos[i].lerp(nuevo_pos, 0.55)
		_nodos_pos[i] = nuevo_pos

	if delta <= 0.0:
		return

func _simular_verlet_enganchado(delta: float, jugador: Node) -> void:
	var n: int = _nodos_pos.size()
	if n < 3:
		_inicializar_cadena(global_position)
		n = _nodos_pos.size()

	var inicio: Vector2 = global_position
	var fin: Vector2 = _obtener_cola_punta_global()
	var dist_recta: float = inicio.distance_to(fin)

	# Determinar longitud real del tentáculo: si estás columpiándote con holgura, cuelga con física
	var largo_objetivo: float = dist_recta * 1.03
	if "modo_columpio" in jugador and jugador.modo_columpio and "largo_cuerda" in jugador:
		largo_objetivo = maxf(float(jugador.largo_cuerda) * 0.96, dist_recta * 1.015)

	var dir_tramo: Vector2 = (fin - inicio) / maxf(dist_recta, 0.001)
	var perp: Vector2 = Vector2(-dir_tramo.y, dir_tramo.x)
	var holgura: float = clampf((largo_objetivo - dist_recta) / 140.0, 0.0, 1.0)

	if _vibracion_impacto > 0.0:
		_vibracion_impacto = maxf(_vibracion_impacto - delta * 4.5, 0.0)

	var dt_sq: float = delta * delta

	# 1. Integración Verlet con inercia, gravedad submarina, corriente y vibración al clavarse
	for i: int in range(1, n - 1):
		var t: float = float(i) / float(n - 1)
		var actual: Vector2 = _nodos_pos[i]
		var vel: Vector2 = (actual - _nodos_prev[i]) * amortiguacion_agua
		_nodos_prev[i] = actual

		# Gravedad submarina (genera catenaria real cuando hay holgura o balanceo)
		var fuerza := Vector2(0.0, gravedad_cuerda * (0.35 + 0.65 * holgura))

		# Ondulación orgánica sutil por corriente del agua
		var corriente: float = sin(_tiempo_tentaculo * 5.2 + t * 7.5) * 420.0 * sin(t * PI)
		fuerza += perp * corriente

		# Vibración elástica breve justo al clavarse en la roca/techo
		if _vibracion_impacto > 0.0:
			var latigo: float = sin(_tiempo_tentaculo * 52.0 + t * 9.0) * 6800.0 * _vibracion_impacto * sin(t * PI)
			fuerza += perp * latigo

		_nodos_pos[i] = actual + vel + fuerza * dt_sq

	# 2. Relajación de restricciones de longitud (mantiene el tentáculo conectado y flexible)
	var largo_seg: float = maxf(largo_objetivo / float(n - 1), 2.0)
	_resolver_restricciones_verlet(inicio, fin, largo_seg, iteraciones_verlet)

func _simular_verlet_regreso(delta: float) -> void:
	var n: int = _nodos_pos.size()
	if n < 3:
		return
	var inicio: Vector2 = global_position
	var fin: Vector2 = _obtener_cola_punta_global()
	var dist_recta: float = inicio.distance_to(fin)
	var dir_tramo: Vector2 = (fin - inicio) / maxf(dist_recta, 0.001)
	var perp: Vector2 = Vector2(-dir_tramo.y, dir_tramo.x) * _sentido_espiral
	var dt_sq: float = delta * delta

	for i: int in range(1, n - 1):
		var t: float = float(i) / float(n - 1)
		var actual: Vector2 = _nodos_pos[i]
		var vel: Vector2 = (actual - _nodos_prev[i]) * 0.84
		_nodos_prev[i] = actual

		# Látigo orgánico al retraerse hacia el brazo
		var onda: float = sin(t * 10.0 + _tiempo_tentaculo * 26.0) * amplitud_latigo_regreso * 42.0 * sin(t * PI)
		var fuerza: Vector2 = Vector2(0.0, gravedad_cuerda * 0.4) + perp * onda
		_nodos_pos[i] = actual + vel + fuerza * dt_sq

	var largo_seg: float = maxf((dist_recta * 1.07) / float(n - 1), 2.0)
	_resolver_restricciones_verlet(inicio, fin, largo_seg, 6)

func _resolver_restricciones_verlet(inicio: Vector2, fin: Vector2, largo_seg: float, iteraciones: int) -> void:
	var n: int = _nodos_pos.size()
	for _it: int in iteraciones:
		_nodos_pos[0] = inicio
		_nodos_pos[n - 1] = fin
		for i: int in range(n - 1):
			var p1: Vector2 = _nodos_pos[i]
			var p2: Vector2 = _nodos_pos[i + 1]
			var diff: Vector2 = p2 - p1
			var dist: float = diff.length()
			if dist < 0.0001:
				continue
			var error: float = (dist - largo_seg) / dist
			if i == 0:
				_nodos_pos[i + 1] = p2 - diff * error
			elif i + 1 == n - 1:
				_nodos_pos[i] = p1 + diff * error
			else:
				var corr: Vector2 = diff * (error * 0.5)
				_nodos_pos[i] = p1 + corr
				_nodos_pos[i + 1] = p2 - corr
	_nodos_pos[0] = inicio
	_nodos_pos[n - 1] = fin

func avanzar_punta(delta: float) -> void:
	var paso: float = rapidez_lanzamiento * delta
	var desde: Vector2 = punta.global_position
	var hasta: Vector2 = desde + direccion * paso

	# Revisa si en este tramo la punta toca el mapa
	var consulta := PhysicsRayQueryParameters2D.create(desde, hasta, capas_enganchables)
	var jugador := get_parent()
	if jugador is CollisionObject2D:
		consulta.exclude = [jugador.get_rid()]
	var choque: Dictionary = get_world_2d().direct_space_state.intersect_ray(consulta)

	if not choque.is_empty():
		punto_enganche = choque.position
		punta.global_position = punto_enganche
		estado = Estado.ENGANCHADO
		_vibracion_impacto = 1.0
		animar("clavado")
		return

	punta.global_position = hasta
	distancia_recorrida += paso
	if distancia_recorrida >= alcance_maximo:
		empezar_regreso()

func regresar_punta(delta: float) -> void:
	var hacia: Vector2 = global_position - punta.global_position
	var paso: float = rapidez_regreso * delta
	if hacia.length() <= paso:
		ocultar()
		estado = Estado.INACTIVO
		tiempo_recarga = recarga
	else:
		punta.global_position += hacia.normalized() * paso
		if _nodos_pos.size() >= 3:
			var tangente: Vector2 = _nodos_pos[_nodos_pos.size() - 1] - _nodos_pos[_nodos_pos.size() - 2]
			if tangente.length_squared() > 1.0:
				punta.rotation = tangente.angle()
		else:
			punta.rotation = (-hacia).angle()

func soltar() -> void:
	if estado == Estado.ENGANCHADO or estado == Estado.LANZANDO:
		empezar_regreso()

func empezar_regreso() -> void:
	estado = Estado.REGRESANDO
	animar("regresando")

func animar(nombre: String) -> void:
	if not punta is AnimatedSprite2D:
		return
	var anim := punta as AnimatedSprite2D
	if anim.sprite_frames == null:
		return
	var candidatos: Array[String] = [nombre]
	if nombre == "lanzando":
		candidatos.append("lanzado")
	elif nombre == "regresando":
		candidatos.append("Regresando")
		candidatos.append("lanzado")
		candidatos.append("lanzando")
	for candidato: String in candidatos:
		if anim.sprite_frames.has_animation(candidato):
			anim.play(candidato)
			return

func esta_enganchado() -> bool:
	return estado == Estado.ENGANCHADO

func ocultar() -> void:
	lanzado_por_joystick = false
	punta.visible = false
	cuerda.visible = false
	cuerda.clear_points()
	_nodos_pos.clear()
	_nodos_prev.clear()

func actualizar_cuerda() -> void:
	if not cuerda.visible or _nodos_pos.size() < 2:
		return
	var pts_locales := PackedVector2Array()
	pts_locales.resize(_nodos_pos.size())
	for i: int in _nodos_pos.size():
		pts_locales[i] = to_local(_nodos_pos[i])
	cuerda.points = pts_locales

func _draw() -> void:
	if not _mira_activa:
		return
	var col_linea: Color = Color(0.3, 1.0, 0.85, 0.78) if _mira_enganchable else Color(0.75, 0.92, 1.0, 0.45)
	draw_dashed_line(Vector2.ZERO, _mira_fin_local, col_linea, 10.0, 26.0, true)
	var radio_mira: float = 26.0 if _mira_enganchable else 18.0
	draw_arc(_mira_fin_local, radio_mira, 0.0, TAU, 24, col_linea, 7.0, true)
	if _mira_enganchable:
		draw_circle(_mira_fin_local, 9.0, Color(1.0, 1.0, 1.0, 0.95))
