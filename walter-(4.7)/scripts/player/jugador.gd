extends CharacterBody2D

# --- Referencias a los nodos de animación ---
@onready var sprite: Sprite2D = $Sprite2D
@onready var arbol: AnimationTree = $AnimationTree
var estado_anim: AnimationNodeStateMachinePlayback
var atacando: bool = false
var id_ataque: int = 0
@export var recarga_ataque: float = 0.5   # segundos entre un ataque y el siguiente
@export var dano_ataque: float = 25.0
@export var duracion_zona_ataque: float = 0.25
var tiempo_recarga_ataque: float = 0.0
var enemigos_golpeados_ataque: Array[Node] = []
# --- Para disparo / zona de ataque ---
@onready var punto_disparo: Marker2D = $PuntoDisparo
@onready var zona_ataque: Area2D = get_node_or_null("ZonaAtaque")
@onready var colision_ataque: CollisionShape2D = get_node_or_null("ZonaAtaque/CollisionShape2D")
@onready var camara: Camera2D = get_node_or_null("Camera2D")
# --- Gancho (opcional: si no existe el nodo, el juego funciona igual) ---
@onready var gancho: Node = get_node_or_null("Gancho")
@export var rapidez_gancho: float = 2500.0
@export var distancia_llegada_gancho: float = 90.0
@export_range(0.0, 1.5) var impulso_al_soltar: float = 1.0  # cuánta velocidad conservas al soltarte (propulsión)
@export var duracion_impulso: float = 0.4      # tiempo que dura el vuelo antes de recuperar el control normal
@export var control_en_impulso: float = 7000.0 # qué tanto puedes desviar el vuelo con A/D
var tiempo_impulso: float = 0.0
var tiempo_atascado: float = 0.0

# --- Columpio (mantener presionado el gancho) ---
@export var gravedad_columpio: float = 3000.0     # qué tan fuerte cae al columpiarse
@export var fuerza_columpio: float = 2000.0       # qué tanto te impulsas con A/D
@export var velocidad_max_columpio: float = 2200.0
@export var jalon_inicial: float = 3000.0          # cuánto te jala el brazo al engancharte (solo una vez)
@export var rapidez_jalon_inicial: float = 2500.0 # qué tan rápido es ese primer jalón
@export var largo_minimo_columpio: float = 300.0  # el jalón nunca te deja más cerca que esto del arpón
var jalon_pendiente: float = 0.0
@export var rapidez_ajuste_cuerda: float = 1200.0 # W acorta, S alarga
var largo_cuerda: float = 0.0
var modo_columpio: bool = false
var enganche_iniciado: bool = false

# --- Movimiento ---
@export var velocidad_movimiento: float = 1200.0
@export var multiplicador_aire: float = 1.25   # más rapidez horizontal en el aire = saltos más largos

# --- Salto (se define por altura y tiempo; la gravedad se calcula sola) ---
@export var altura_salto: float = 420.0        # qué tan alto sube (en píxeles)
@export var tiempo_subida: float = 0.34        # segundos en llegar arriba (menos = menos flotante)
@export var tiempo_caida: float = 0.28         # segundos en caer desde lo más alto
@export var caida_maxima: float = 3500.0       # límite de velocidad al caer
@export_range(0.0, 1.0) var corte_salto: float = 0.25  # al soltar salto, cuánto se conserva de la subida
@export var tiempo_coyote: float = 0.1
@export var tiempo_buffer_salto: float = 0.12

# --- Doble salto ---
@export var doble_salto_activo: bool = true
@export var altura_doble_salto: float = 420.0

# --- Pared (aferrarse, deslizar y saltar) ---
@export var pared_activa: bool = true
@export var velocidad_deslizar_pared: float = 300.0
@export var impulso_salto_pared: float = 1800.0
@export var bloqueo_control_salto_pared: float = 0.12
var en_pared: bool = false
var lado_pared: float = 0.0   # dirección para alejarse de la pared (1 o -1)

# --- Dash (8 direcciones) ---
@export var rapidez_dash: float = 3500.0
@export var tiempo_dash: float = 0.16
@export var recarga_dash: float = 0.4
var esta_haciendo_dash: bool = false
var direccion_dash: Vector2 = Vector2.RIGHT

# --- Daño (retroceso e invulnerabilidad) ---
@export var tiempo_invulnerable: float = 1.0
@export var fuerza_retroceso: Vector2 = Vector2(1200.0, -700.0)
@export var duracion_retroceso: float = 0.15
var invulnerable: bool = false

# --- Salud y Vidas ---
@export var salud_maxima: float = 100.0
var salud_actual: float = 100.0
@export var tanques_reserva: int = 3

# --- Energía (Barra de Bilis) ---
@export var bilis_maxima: float = 100.0
var bilis_actual: float = 0.0
@export var ganancia_bilis_por_golpe: float = 15.0
@export var costo_curacion: float = 30.0
@export var curacion_cantidad: float = 25.0

# --- Arpón ---
@export var arpon_scene: PackedScene
@export var pantalla_muerte_scene: PackedScene = preload("res://scenes/ui/PantallaMuerte.tscn")

# --- Joystick de apuntado (móvil) ---
var joystick_arpon: Control = null

# --- Valores calculados del salto ---
var vel_salto: float
var vel_doble_salto: float
var grav_subida: float
var grav_caida: float

# --- Estado interno ---
var mirando: float = 1.0
var contador_coyote: float = 0.0
var contador_buffer: float = 0.0
var saltos_extra: int = 0
var dash_aereo_disponible: bool = true
var tiempo_dash_restante: float = 0.0
var tiempo_recarga_dash: float = 0.0
var tiempo_retroceso: float = 0.0
var tiempo_bloqueo_control: float = 0.0
var muerto: bool = false
var tiempo_pasos: float = 0.0
var tiempo_respiracion: float = 4.5
var _shake_intensidad: float = 0.0
var _shake_duracion: float = 0.0
var _shake_tiempo: float = 0.0
var _camara_offset_base: Vector2 = Vector2.ZERO

# Signals
signal salud_cambiada(salud, tanques)
signal bilis_cambiada(nuevo_valor)
signal inventario_alternado()

func _ready() -> void:
	# Añadir al grupo para que los enemigos puedan encontrarlo
	add_to_group("jugadores")
	configurar_controles()
	calcular_salto()

	# AnimationTree
	arbol.active = true
	estado_anim = arbol.get("parameters/playback")
	arbol.animation_finished.connect(_on_animacion_terminada)

	if zona_ataque:
		zona_ataque.monitoring = false
		zona_ataque.body_entered.connect(_on_zona_ataque_body_entered)
		zona_ataque.area_entered.connect(_on_zona_ataque_area_entered)
	if colision_ataque:
		colision_ataque.disabled = true
	if camara:
		_camara_offset_base = camara.offset

	salud_actual = salud_maxima
	salud_cambiada.emit(salud_actual, tanques_reserva)
	bilis_cambiada.emit(bilis_actual)
	AudioManager.reproducir_musica_exploracion()

# Buscar el joystick de apuntado
	var controles = get_tree().get_first_node_in_group("controles_tactiles")
	if controles:
		joystick_arpon = controles.get_node_or_null("JoystickArpon")
		
		# Conectar la señal para que al soltar el stick dispare
		if joystick_arpon and joystick_arpon.has_signal("disparar_arpón"):
			joystick_arpon.disparar_arpón.connect(_on_joystick_disparar)
			# Cargar partida si venimos del botón "Cargar"
	if SaveManager.has_meta("cargar_al_iniciar") and SaveManager.get_meta("cargar_al_iniciar"):
		SaveManager.cargar(self)
		SaveManager.remove_meta("cargar_al_iniciar")

func _on_joystick_disparar(dir: Vector2) -> void:
	# Forzamos el ataque hacia la dirección del stick
	_ejecutar_ataque(dir)
	
func _on_animacion_terminada(anim_name: StringName) -> void:
	if anim_name == "attack":
		atacando = false
		_desactivar_zona_ataque()

# Salto con Espacio o W. W va en una acción aparte ("saltar_alterno")
# para que en el gancho W sirva para subir sin soltarte.
# Las flechas ↑/↓ apuntan el dash sin hacerte saltar.
func configurar_controles() -> void:
	if not InputMap.has_action("saltar"):
		InputMap.add_action("saltar")
	for evento in InputMap.action_get_events("saltar"):
		if evento is InputEventKey and (evento.keycode == KEY_W or evento.physical_keycode == KEY_W):
			InputMap.action_erase_event("saltar", evento)

	agregar_tecla("saltar", KEY_SPACE)
	agregar_tecla("saltar_alterno", KEY_W)
	agregar_tecla("mover_arriba", KEY_W)
	agregar_tecla("mover_arriba", KEY_UP)
	agregar_tecla("mover_abajo", KEY_S)
	agregar_tecla("mover_abajo", KEY_DOWN)

func agregar_tecla(accion: String, tecla: Key) -> void:
	if not InputMap.has_action(accion):
		InputMap.add_action(accion)
	for evento in InputMap.action_get_events(accion):
		if evento is InputEventKey and (evento.keycode == tecla or evento.physical_keycode == tecla):
			return
	var nuevo := InputEventKey.new()
	nuevo.physical_keycode = tecla
	InputMap.action_add_event(accion, nuevo)

# Convierte altura y tiempos en velocidad de salto y gravedad
func calcular_salto() -> void:
	grav_subida = 2.0 * altura_salto / (tiempo_subida * tiempo_subida)
	grav_caida = 2.0 * altura_salto / (tiempo_caida * tiempo_caida)
	vel_salto = -2.0 * altura_salto / tiempo_subida
	vel_doble_salto = -sqrt(2.0 * grav_subida * altura_doble_salto)

func _physics_process(delta: float) -> void:
	if get_tree().paused:
		return

	_actualizar_temblor(delta)

	if muerto:
		return
		
	var direccion: float = Input.get_axis("mover_izquierda", "mover_derecha")

	if tiempo_recarga_dash > 0.0:
		tiempo_recarga_dash -= delta
	if tiempo_recarga_ataque > 0.0:
		tiempo_recarga_ataque -= delta

	# --- Durante el dash: recto en la dirección elegida, sin gravedad ---
	if esta_haciendo_dash:
		tiempo_dash_restante -= delta
		velocity = direccion_dash * rapidez_dash
		move_and_slide()
		var choco: bool = (is_on_wall() and absf(direccion_dash.x) > 0.7) \
				or (is_on_ceiling() and direccion_dash.y < -0.7) \
				or (is_on_floor() and direccion_dash.y > 0.7)
		if tiempo_dash_restante <= 0.0 or choco:
			terminar_dash()
		actualizar_animacion(mirando)
		return

	# --- Durante el retroceso por daño: sin control ---
	if tiempo_retroceso > 0.0:
		tiempo_retroceso -= delta
		velocity.y = min(velocity.y + grav_caida * delta, caida_maxima)
		move_and_slide()
		actualizar_animacion(0.0)
		return

	# --- Jalado por el gancho ---
	if gancho and gancho.esta_enganchado():
		tirar_hacia_gancho(delta)
		return
	enganche_iniciado = false

	# --- Suelo / Gravedad ---
	if is_on_floor():
		contador_coyote = tiempo_coyote
		recargar_habilidades_aereas()
	else:
		contador_coyote -= delta
		var g: float = grav_subida if velocity.y < 0.0 else grav_caida
		velocity.y = min(velocity.y + g * delta, caida_maxima)

	# --- Pegado a la pared: cae lento ---
	if en_pared:
		if direccion != 0.0 and signf(direccion) == lado_pared:
			en_pared = false   # presionar hacia afuera suelta la pared
		else:
			velocity.y = min(velocity.y, velocidad_deslizar_pared)
			velocity.x = -lado_pared * 50.0
			mirando = lado_pared

	# --- Salto (Espacio): buffer, coyote, pared y doble salto ---
	if salto_presionado():
		contador_buffer = tiempo_buffer_salto
	else:
		contador_buffer -= delta

	if contador_buffer > 0.0:
		if en_pared:
			salto_pared()
		elif contador_coyote > 0.0:
			saltar(vel_salto)
		elif saltos_extra > 0:
			saltos_extra -= 1
			saltar(vel_doble_salto)

	# Salto variable: al soltar el botón deja de subir
	if salto_soltado() and velocity.y < 0.0:
		velocity.y *= corte_salto

	# --- Movimiento horizontal instantáneo; más rápido en el aire ---
	if is_on_floor():
		tiempo_impulso = 0.0   # al tocar el suelo se acaba el vuelo del arpón

	if tiempo_bloqueo_control > 0.0:
		tiempo_bloqueo_control -= delta
	elif not en_pared:
		var rapidez: float = velocidad_movimiento
		if not is_on_floor():
			rapidez *= multiplicador_aire
		var objetivo: float = direccion * rapidez
		if tiempo_impulso > 0.0:
			# Volando por el arpón: conserva el impulso y solo se desvía poco a poco
			tiempo_impulso -= delta
			velocity.x = move_toward(velocity.x, objetivo, control_en_impulso * delta)
		else:
			velocity.x = objetivo
		if direccion != 0.0 and not atacando:
			mirando = signf(direccion)

	move_and_slide()

	actualizar_pared(direccion)

	# --- Sonidos de pasos y respiración submarina ---
	if is_on_floor() and absf(velocity.x) > 80.0 and not esta_haciendo_dash and not en_pared:
		tiempo_pasos -= delta
		if tiempo_pasos <= 0.0:
			AudioManager.reproducir_sfx("pasos", -9.0, 0.12)
			tiempo_pasos = 0.28
	else:
		tiempo_pasos = 0.05

	tiempo_respiracion -= delta
	if tiempo_respiracion <= 0.0:
		AudioManager.reproducir_sfx("respiracion", -18.0, 0.06)
		tiempo_respiracion = randf_range(6.0, 8.5)

	# --- Control de Animación ---
	actualizar_animacion(0.0 if en_pared else direccion)

	# --- Acciones y Habilidades ---

	# Dash (Shift Izq) en 8 direcciones con WASD
	if Input.is_action_just_pressed("dash") and tiempo_recarga_dash <= 0.0 \
			and (is_on_floor() or en_pared or dash_aereo_disponible):
		ejecutar_dash()

	# Ataque con Arpón (Clic Izquierdo / botón táctil)
	if Input.is_action_just_pressed("atacar"):
		atacar()

	# Curación (Tecla F)
	if Input.is_action_just_pressed("curar"):
		intentar_curacion()

	# Abrir/Cerrar Inventario (Tecla Tab)
	if Input.is_action_just_pressed("inventario"):
		inventario_alternado.emit()

func tirar_hacia_gancho(delta: float) -> void:
	en_pared = false
	var hacia: Vector2 = gancho.punto_enganche - global_position

	# Primer cuadro enganchado: decide el modo.
	# Botón mantenido = columpio. Un toque rápido = jalón directo.
	if not enganche_iniciado:
		enganche_iniciado = true
		modo_columpio = Input.is_action_pressed("gancho")
		largo_cuerda = hacia.length()
		jalon_pendiente = jalon_inicial

	# Cancelar con salto o con dash (en ambos modos)
	if Input.is_action_just_pressed("saltar"):
		soltar_gancho()
		saltar(vel_salto * 0.8)
		return
	if Input.is_action_just_pressed("dash") and tiempo_recarga_dash <= 0.0:
		soltar_gancho()
		ejecutar_dash()
		return

	if modo_columpio:
		# Soltar el botón = sales volando con la velocidad del columpio
		if not Input.is_action_pressed("gancho"):
			soltar_gancho()
			actualizar_animacion(mirando)
			return
		columpiarse(delta)
		return

	# --- Modo jalón directo ---
	# Llegó al gancho: sale disparado con la velocidad que traía
	if hacia.length() <= distancia_llegada_gancho:
		soltar_gancho()
		actualizar_animacion(0.0)
		return

	velocity = hacia.normalized() * rapidez_gancho
	if velocity.x != 0.0:
		mirando = signf(velocity.x)

	var antes: Vector2 = global_position
	move_and_slide()
	# Si algo lo bloquea en el camino un momento, se suelta
	if global_position.distance_to(antes) < rapidez_gancho * delta * 0.2:
		tiempo_atascado += delta
		if tiempo_atascado > 0.08:
			soltar_gancho()
	else:
		tiempo_atascado = 0.0

	actualizar_animacion(mirando)

func columpiarse(delta: float) -> void:
	var ancla: Vector2 = gancho.punto_enganche

	# Gravedad: es lo que hace que el columpio baje y suba
	velocity.y += gravedad_columpio * delta

	# A/D empujan para tomar vuelo
	var empuje: float = Input.get_axis("mover_izquierda", "mover_derecha")
	velocity.x += empuje * fuerza_columpio * delta
	velocity = velocity.limit_length(velocidad_max_columpio)

	# W acorta la cuerda (subes), S la alarga (bajas)
	var ajuste: float = Input.get_axis("mover_arriba", "mover_abajo")
	# Jalón solo al engancharte; después el brazo solo cambia con W/S
	var recoger: float = 0.0
	if jalon_pendiente > 0.0:
		recoger = minf(rapidez_jalon_inicial * delta, jalon_pendiente)
		# No te acerca más del largo mínimo, para que quede espacio para columpiarte
		recoger = minf(recoger, maxf(largo_cuerda - largo_minimo_columpio, 0.0))
		jalon_pendiente -= recoger
		if recoger <= 0.0:
			jalon_pendiente = 0.0
	largo_cuerda += ajuste * rapidez_ajuste_cuerda * delta - recoger
	largo_cuerda = clampf(largo_cuerda, distancia_llegada_gancho, gancho.alcance_maximo)

	move_and_slide()

	# La cuerda no se estira: si te pasas del largo, te regresa al círculo
	var desde_ancla: Vector2 = global_position - ancla
	var distancia: float = desde_ancla.length()
	if distancia > largo_cuerda and distancia > 0.0:
		var normal: Vector2 = desde_ancla / distancia
		move_and_collide(ancla + normal * largo_cuerda - global_position)
		# Quita la velocidad que te aleja del ancla; queda solo el balanceo
		var hacia_afuera: float = velocity.dot(normal)
		if hacia_afuera > 0.0:
			velocity -= normal * hacia_afuera

	if absf(velocity.x) > 50.0:
		mirando = signf(velocity.x)
	actualizar_animacion(0.0)

func soltar_gancho() -> void:
	enganche_iniciado = false
	gancho.soltar()                # el brazo regresa a su lugar
	velocity *= impulso_al_soltar  # sales disparado con la velocidad del jalón
	tiempo_impulso = duracion_impulso
	tiempo_atascado = 0.0
	recargar_habilidades_aereas()

func salto_presionado() -> bool:
	return Input.is_action_just_pressed("saltar") or Input.is_action_just_pressed("saltar_alterno")

# Cuenta como "soltar el salto" solo si ya no tienes presionada ninguna de las dos teclas
func salto_soltado() -> bool:
	var solto: bool = Input.is_action_just_released("saltar") or Input.is_action_just_released("saltar_alterno")
	var sigue: bool = Input.is_action_pressed("saltar") or Input.is_action_pressed("saltar_alterno")
	return solto and not sigue

func recargar_habilidades_aereas() -> void:
	dash_aereo_disponible = true
	saltos_extra = 1 if doble_salto_activo else 0

func saltar(fuerza: float) -> void:
	velocity.y = fuerza
	contador_buffer = 0.0
	contador_coyote = 0.0

func actualizar_pared(dir: float) -> void:
	if not pared_activa or is_on_floor() or not is_on_wall():
		en_pared = false
		return

	if en_pared:
		return

	var normal_x: float = signf(get_wall_normal().x)
	var presiona_hacia_pared: bool = dir != 0.0 and signf(dir) == -normal_x
	if presiona_hacia_pared and velocity.y >= 0.0:
		en_pared = true
		lado_pared = normal_x
		tiempo_bloqueo_control = 0.0
		recargar_habilidades_aereas()

func salto_pared() -> void:
	en_pared = false
	velocity.y = vel_salto * 0.9
	var dir: float = Input.get_axis("mover_izquierda", "mover_derecha")

	if dir != 0.0 and signf(dir) == lado_pared:
		# Hacia afuera: salto largo alejándote de la pared
		velocity.x = lado_pared * impulso_salto_pared
		mirando = lado_pared
		tiempo_bloqueo_control = bloqueo_control_salto_pared
	elif dir != 0.0:
		# Hacia la pared: subes pegado a ella (para escalar)
		velocity.x = 0.0
		mirando = -lado_pared
		tiempo_bloqueo_control = 0.0
	else:
		# Sin dirección: subes casi recto, despegándote apenas
		velocity.x = lado_pared * impulso_salto_pared * 0.3
		mirando = lado_pared
		tiempo_bloqueo_control = 0.06

	contador_buffer = 0.0
	contador_coyote = 0.0

func actualizar_animacion(dir: float) -> void:
	if estado_anim == null:
		return

	# El ataque no se interrumpe ni voltea repentinamente hasta que termine
	if atacando:
		return

	# Voltear el sprite
	sprite.flip_h = mirando < 0.0
	punto_disparo.position.x = abs(punto_disparo.position.x) * mirando
	if zona_ataque:
		zona_ataque.scale.x = mirando

	var nuevo: String = "walk" if dir != 0.0 else "idle"
	if estado_anim.get_current_node() != nuevo:
		estado_anim.travel(nuevo)

func ejecutar_dash() -> void:
	var dir: Vector2 = Input.get_vector("mover_izquierda", "mover_derecha", "mover_arriba", "mover_abajo")

	if en_pared:
		# Desde la pared nunca se dashea hacia la pared
		if dir.x == 0.0 or signf(dir.x) == -lado_pared:
			dir.x = lado_pared
		en_pared = false

	if dir == Vector2.ZERO:
		dir = Vector2(mirando, 0.0)

	# En el suelo, un dash hacia abajo se vuelve horizontal
	if is_on_floor() and dir.y > 0.0:
		dir.y = 0.0
		if dir.x == 0.0:
			dir.x = mirando

	direccion_dash = dir.normalized()
	if direccion_dash.x != 0.0:
		mirando = signf(direccion_dash.x)

	esta_haciendo_dash = true
	tiempo_dash_restante = tiempo_dash
	if not is_on_floor():
		dash_aereo_disponible = false

	# Flash del dash
	modulate = Color(0.6, 1.2, 1.5)
	AudioManager.reproducir_sfx("dash", -4.0, 0.08)

func terminar_dash() -> void:
	esta_haciendo_dash = false
	tiempo_recarga_dash = recarga_dash
	velocity *= 0.25   # frena al terminar para que no salga disparado
	modulate = Color(1, 1, 1)

func atacar() -> void:
	if tiempo_recarga_ataque > 0.0:
		return

	var dir: Vector2

	# Preferimos el joystick si está apuntando
	if joystick_arpon and joystick_arpon.is_aiming():
		dir = joystick_arpon.get_direction().normalized()
	else:
		dir = (get_global_mouse_position() - global_position).normalized()

	if dir == Vector2.ZERO:
		dir = Vector2(mirando, 0.0)

	_ejecutar_ataque(dir)

func _ejecutar_ataque(dir: Vector2) -> void:
	if tiempo_recarga_ataque > 0.0:
		return

	tiempo_recarga_ataque = recarga_ataque
	if absf(dir.x) > 0.05:
		mirando = -1.0 if dir.x < 0.0 else 1.0

	sprite.flip_h = mirando < 0.0
	enemigos_golpeados_ataque.clear()

	# Activar zona de ataque invisible solo durante el golpe
	if zona_ataque and colision_ataque:
		zona_ataque.scale.x = mirando
		colision_ataque.disabled = false
		zona_ataque.monitoring = true
		call_deferred("_aplicar_danio_en_zona")

	# Animación
	atacando = true
	id_ataque += 1
	var mi_id: int = id_ataque
	estado_anim.start("attack")
	AudioManager.reproducir_sfx("ataque_jugador", -2.0, 0.1)

	await get_tree().create_timer(duracion_zona_ataque).timeout
	if is_inside_tree() and mi_id == id_ataque:
		_desactivar_zona_ataque()

	var restante: float = maxf(0.5 - duracion_zona_ataque, 0.0)
	if restante > 0.0:
		await get_tree().create_timer(restante).timeout
	if is_inside_tree() and mi_id == id_ataque:
		atacando = false

func _desactivar_zona_ataque() -> void:
	if colision_ataque:
		colision_ataque.set_deferred("disabled", true)
	if zona_ataque:
		zona_ataque.set_deferred("monitoring", false)

func _aplicar_danio_en_zona() -> void:
	if zona_ataque == null:
		return
	for body: Node2D in zona_ataque.get_overlapping_bodies():
		_intentar_golpear_objetivo(body)
	for area: Area2D in zona_ataque.get_overlapping_areas():
		_intentar_golpear_objetivo(area)

func _on_zona_ataque_body_entered(body: Node2D) -> void:
	_intentar_golpear_objetivo(body)

func _on_zona_ataque_area_entered(area: Area2D) -> void:
	_intentar_golpear_objetivo(area)

func _intentar_golpear_objetivo(objetivo: Node) -> void:
	if objetivo == null or objetivo == self or objetivo in enemigos_golpeados_ataque:
		return
	if objetivo.is_in_group("enemigos") and objetivo.has_method("recibir_danio"):
		enemigos_golpeados_ataque.append(objetivo)
		objetivo.recibir_danio(dano_ataque)
		recuperar_bilis(ganancia_bilis_por_golpe)
		sacudir_camara(45.0, 0.12)
		var punto_fx: Vector2 = global_position + Vector2(mirando * 180.0, -40.0)
		if objetivo is Node2D:
			punto_fx = global_position.lerp((objetivo as Node2D).global_position, 0.55)
		var palabras: Array[String] = ["PAW!", "ZAS!", "POW!"]
		EfectoImpacto.lanzar(self, punto_fx, palabras[randi() % palabras.size()], Color(0.45, 0.96, 0.85), 1.35, Color(1.0, 0.92, 0.35))

func sacudir_camara(intensidad: float = 120.0, duracion: float = 0.28) -> void:
	if camara == null:
		return
	_shake_intensidad = maxf(_shake_intensidad, intensidad)
	_shake_duracion = maxf(duracion, 0.05)
	_shake_tiempo = _shake_duracion

func _actualizar_temblor(delta: float) -> void:
	if camara == null or _shake_tiempo <= 0.0:
		return
	_shake_tiempo = maxf(_shake_tiempo - delta, 0.0)
	if _shake_tiempo <= 0.0:
		_shake_intensidad = 0.0
		camara.offset = _camara_offset_base
	else:
		var factor: float = _shake_tiempo / maxf(_shake_duracion, 0.001)
		var amp: float = _shake_intensidad * factor
		camara.offset = _camara_offset_base + Vector2(randf_range(-amp, amp), randf_range(-amp, amp))

func recuperar_bilis(cantidad: float) -> void:
	bilis_actual = clamp(bilis_actual + cantidad, 0.0, bilis_maxima)
	bilis_cambiada.emit(bilis_actual)

func intentar_curacion() -> void:
	if bilis_actual >= costo_curacion and salud_actual < salud_maxima:
		bilis_actual -= costo_curacion
		curar(curacion_cantidad)
		bilis_cambiada.emit(bilis_actual)
		AudioManager.reproducir_sfx("curar", -2.0, 0.05)

# origen: posición de lo que hizo daño (para saber hacia dónde empujar)
func recibir_danio(cantidad: float, origen: Vector2 = Vector2.INF) -> void:
	if invulnerable or muerto:
		return

	AudioManager.reproducir_sfx("danio_jugador", -1.0, 0.08)
	var tanque_roto: bool = false
	salud_actual -= cantidad
	if salud_actual <= 0:
		if tanques_reserva > 0:
			tanques_reserva -= 1
			salud_actual = salud_maxima
			tanque_roto = true
			AudioManager.reproducir_sfx("respiracion", -6.0, 0.05)
		else:
			salud_actual = 0.0
			salud_cambiada.emit(salud_actual, tanques_reserva)
			AudioManager.reproducir_sfx("vida_baja", -2.0, 0.0)
			sacudir_camara(190.0, 0.4)
			EfectoImpacto.lanzar(self, global_position + Vector2(0.0, -60.0), "CRACK!", Color(1.0, 0.25, 0.2), 1.8, Color(1.0, 0.85, 0.25))
			morir()
			return
	elif salud_actual <= 30.0:
		AudioManager.reproducir_sfx("vida_baja", -3.0, 0.0)
	salud_cambiada.emit(salud_actual, tanques_reserva)

	sacudir_camara(175.0 if tanque_roto else 125.0, 0.36 if tanque_roto else 0.26)
	var punto_golpe: Vector2 = global_position if origen == Vector2.INF else global_position.lerp(origen, 0.35)
	EfectoImpacto.lanzar(
		self,
		punto_golpe + Vector2(0.0, -50.0),
		"CRACK!" if tanque_roto else "BAM!",
		Color(1.0, 0.3, 0.22),
		1.7 if tanque_roto else 1.4,
		Color(1.0, 0.88, 0.3)
	)

	if esta_haciendo_dash:
		terminar_dash()
	if gancho:
		gancho.soltar()
	atacando = false
	_desactivar_zona_ataque()
	en_pared = false
	var lado: float = -mirando
	if origen != Vector2.INF and global_position.x != origen.x:
		lado = signf(global_position.x - origen.x)
	velocity = Vector2(lado * fuerza_retroceso.x, fuerza_retroceso.y)
	tiempo_retroceso = duracion_retroceso

	activar_invulnerabilidad()

func activar_invulnerabilidad() -> void:
	invulnerable = true
	var parpadeos: int = int(tiempo_invulnerable / 0.1)
	for i in parpadeos:
		if not is_inside_tree():
			return
		modulate.a = 0.3 if i % 2 == 0 else 1.0
		await get_tree().create_timer(0.1).timeout
	if is_inside_tree():
		modulate.a = 1.0
	invulnerable = false

func curar(cantidad: float) -> void:
	salud_actual = clamp(salud_actual + cantidad, 0.0, salud_maxima)
	salud_cambiada.emit(salud_actual, tanques_reserva)

func morir() -> void:
	if muerto:
		return
	muerto = true
	invulnerable = false
	if esta_haciendo_dash:
		terminar_dash()
	if gancho:
		gancho.soltar()
	atacando = false
	_desactivar_zona_ataque()

	if pantalla_muerte_scene == null:
		get_tree().reload_current_scene()
		return

	var pantalla: Node = pantalla_muerte_scene.instantiate()
	var destino: Node = get_tree().current_scene if get_tree().current_scene != null else get_tree().root
	destino.add_child(pantalla)
