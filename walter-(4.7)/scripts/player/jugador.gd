extends CharacterBody2D

# --- Referencias a los nodos de animación ---
@onready var sprite: Sprite2D = $Sprite2D
@onready var arbol: AnimationTree = $AnimationTree
var estado_anim: AnimationNodeStateMachinePlayback
var atacando: bool = false
var id_ataque: int = 0
@export var recarga_ataque: float = 0.42   # segundos entre un ataque y el siguiente
@export var dano_ataque: float = 25.0
@export var duracion_zona_ataque: float = 0.22
@export var fuerza_knockback_enemigo: float = 780.0
@export var fuerza_recoil_golpe: float = 480.0
@export var multiplicador_rebote_pogo: float = 0.92
var tiempo_recarga_ataque: float = 0.0
var enemigos_golpeados_ataque: Array[Node] = []
var direccion_ataque_actual: Vector2 = Vector2.RIGHT
var _recoil_aplicado_ataque: bool = false
# --- Para disparo / zona de ataque ---
@onready var punto_disparo: Marker2D = $PuntoDisparo
@onready var zona_ataque: Area2D = get_node_or_null("ZonaAtaque")
@onready var colision_ataque: CollisionShape2D = get_node_or_null("ZonaAtaque/CollisionShape2D")
@onready var slash_visual: AnimatedSprite2D = get_node_or_null("ZonaAtaque/SlashVisual")
@onready var camara: Camera2D = get_node_or_null("Camera2D")
# --- Gancho (opcional: si no existe el nodo, el juego funciona igual) ---
@onready var gancho: Node = get_node_or_null("Gancho")
@export var rapidez_gancho: float = 2500.0
@export var distancia_llegada_gancho: float = 90.0
@export_range(0.0, 1.5) var impulso_al_soltar: float = 1.18  # cuánta velocidad conservas al soltarte (propulsión)
@export var duracion_impulso: float = 0.4      # tiempo que dura el vuelo antes de recuperar el control normal
@export var control_en_impulso: float = 7000.0 # qué tanto puedes desviar el vuelo con A/D
var tiempo_impulso: float = 0.0
var tiempo_atascado: float = 0.0

# --- Columpio (mantener presionado el gancho o enganchar arriba con joystick) ---
@export var gravedad_columpio: float = 2600.0     # qué tan fuerte cae al columpiarse
@export var fuerza_columpio: float = 2900.0       # qué tanto te impulsas con A/D o stick
@export var velocidad_max_columpio: float = 2600.0
@export var jalon_inicial: float = 120.0          # tensa levemente el tentáculo sin acortar todo el columpio
@export var rapidez_jalon_inicial: float = 1400.0 # qué tan rápido tensa al engancharse
@export var largo_minimo_columpio: float = 260.0  # largo mínimo para dejar espacio para columpiarte
var jalon_pendiente: float = 0.0
@export var rapidez_ajuste_cuerda: float = 1200.0 # W acorta, S alarga
var largo_cuerda: float = 0.0
var modo_columpio: bool = false
var columpio_libre: bool = false
var enganche_iniciado: bool = false

# --- Movimiento (física fluida bajo el agua) ---
@export var velocidad_movimiento: float = 1160.0
@export var multiplicador_aire: float = 1.18   # maniobrabilidad fluida nadando/flotando
@export var aceleracion_suelo: float = 6800.0
@export var frenado_suelo: float = 4000.0
@export var aceleracion_aire: float = 7800.0
@export var frenado_aire: float = 1650.0
@export var inclinacion_max_agua: float = 0.085

# --- Salto y flotabilidad submarina (la gravedad se calcula sola) ---
@export var altura_salto: float = 460.0        # impulso vertical en el agua
@export var tiempo_subida: float = 0.42        # subida más ligera y fluida
@export var tiempo_caida: float = 0.45         # caída amortiguada por el agua
@export var caida_maxima: float = 1650.0       # velocidad terminal submarina
@export_range(0.0, 1.0) var corte_salto: float = 0.42  # al soltar salto frena suave en el agua
@export_range(0.2, 1.0) var gravedad_cuspide_factor: float = 0.62  # ingravidez en lo más alto del salto
@export var tiempo_coyote: float = 0.12
@export var tiempo_buffer_salto: float = 0.14

# --- Doble salto ---
@export var doble_salto_activo: bool = true
@export var altura_doble_salto: float = 620.0

# --- Pared (aferrarse, deslizar y saltar) ---
@export var pared_activa: bool = true
@export var velocidad_deslizar_pared: float = 220.0
@export var impulso_salto_pared: float = 1320.0
@export var bloqueo_control_salto_pared: float = 0.06
var en_pared: bool = false
var lado_pared: float = 0.0   # dirección para alejarse de la pared (1 o -1)

# --- Dash (8 direcciones, alargado y destructor de proyectiles) ---
@export var rapidez_dash: float = 4000.0
@export var tiempo_dash: float = 0.23
@export var recarga_dash: float = 0.4
@export var radio_elimina_proyectiles_dash: float = 240.0
var esta_haciendo_dash: bool = false
var direccion_dash: Vector2 = Vector2.RIGHT

# --- Parry y Bloqueo (Tecla C / Clic Derecho / botón táctil PARRY) ---
@export var ventana_parry: float = 0.22
@export var recarga_parry: float = 0.45
@export_range(0.1, 0.95) var reduccion_dano_bloqueo: float = 0.75
@export var bilis_por_parry: float = 30.0
@export var dano_contra_parry: float = 20.0
@export var multiplicador_vel_bloqueo: float = 0.42
var bloqueando: bool = false
var tiempo_parry_restante: float = 0.0
var tiempo_recarga_parry: float = 0.0
var _flash_parry: float = 0.0

# --- Daño (retroceso e invulnerabilidad) ---
@export var tiempo_invulnerable: float = 1.0
@export var fuerza_retroceso: Vector2 = Vector2(1150.0, -640.0)
@export var duracion_retroceso: float = 0.22
@export var arrastre_agua_retroceso: float = 2400.0
var invulnerable: bool = false

# --- Salud y Vidas ---
@export var salud_maxima: float = 100.0
var salud_actual: float = 100.0
@export var tanques_reserva: int = 3
@export var tanques_maximos: int = 3
@export var tiempo_recarga_tanque: float = 2.0
@export var costo_recuperar_tanque: float = 45.0

# --- Energía (Barra de Bilis) ---
@export var bilis_maxima: float = 100.0
var bilis_actual: float = 0.0
@export var ganancia_bilis_por_golpe: float = 15.0
@export var costo_curacion: float = 30.0
@export var curacion_cantidad: float = 25.0

# --- Arpón ---
@export var arpon_scene: PackedScene
@export var pantalla_muerte_scene: PackedScene = preload("res://scenes/ui/PantallaMuerte.tscn")

# --- Joysticks (móvil) ---
var joystick_movimiento: Control = null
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
var _efecto_dash_actual: EfectoRayosDash = null
var _tiempo_recargando_tanque: float = 0.0
var _tanque_recargado_en_pulsacion: bool = false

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
	if slash_visual:
		slash_visual.visible = false
		slash_visual.animation_finished.connect(_on_slash_terminado)
	if camara:
		_camara_offset_base = camara.offset

	salud_actual = salud_maxima
	salud_cambiada.emit(salud_actual, tanques_reserva)
	bilis_cambiada.emit(bilis_actual)
	AudioManager.reproducir_musica_exploracion()

	# Buscar los joysticks táctiles (movimiento y apuntado del arpón)
	var controles = get_tree().get_first_node_in_group("controles_tactiles")
	if controles:
		joystick_movimiento = controles.get_node_or_null("JoystickMovimiento")
		joystick_arpon = controles.get_node_or_null("JoystickArpon")
		if joystick_arpon:
			if joystick_arpon.has_signal("disparar_arpon"):
				joystick_arpon.disparar_arpon.connect(_on_joystick_disparar)
			elif joystick_arpon.has_signal("disparar_arpón"):
				joystick_arpon.disparar_arpón.connect(_on_joystick_disparar)

	# Cargar partida si venimos del botón "Cargar" o de Reintentar
	if SaveManager.has_meta("cargar_al_iniciar") and SaveManager.get_meta("cargar_al_iniciar"):
		SaveManager.cargar(self)
		SaveManager.remove_meta("cargar_al_iniciar")
	else:
		SaveManager._contando_tiempo = true
		if not SaveManager.existe_partida(SaveManager.ranura_actual):
			SaveManager.programar_autoguardado(1.2)

func _on_slash_terminado() -> void:
	if slash_visual:
		slash_visual.visible = false

func _on_joystick_disparar(dir: Vector2) -> void:
	# El joystick de apuntado lanza el arpón/gancho en la dirección elegida
	if muerto or dir.length_squared() <= 0.001:
		return
	if gancho and gancho.has_method("lanzar_en_direccion"):
		gancho.lanzar_en_direccion(dir)
	elif gancho and gancho.has_method("lanzar"):
		gancho.lanzar(gancho.global_position + dir.normalized() * 1400.0)
	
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
	agregar_boton_mouse("atacar", MOUSE_BUTTON_LEFT)
	agregar_tecla("bloquear", KEY_C)
	agregar_boton_mouse("bloquear", MOUSE_BUTTON_RIGHT)
	if not InputMap.has_action("atacar_tactil"):
		InputMap.add_action("atacar_tactil")
	if not InputMap.has_action("bloquear_tactil"):
		InputMap.add_action("bloquear_tactil")

func _usar_solo_botones_tactiles() -> bool:
	# Solo en móvil real ignoramos el clic emulado en pantalla completa;
	# en PC el clic izquierdo (atacar) y clic derecho / C (bloquear) siempre funcionan.
	return Settings != null and Settings.es_dispositivo_movil()

func agregar_boton_mouse(accion: String, boton: MouseButton) -> void:
	if not InputMap.has_action(accion):
		InputMap.add_action(accion)
	for evento in InputMap.action_get_events(accion):
		if evento is InputEventMouseButton and evento.button_index == boton:
			return
	var nuevo := InputEventMouseButton.new()
	nuevo.button_index = boton
	InputMap.action_add_event(accion, nuevo)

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
	if tiempo_recarga_parry > 0.0:
		tiempo_recarga_parry = maxf(tiempo_recarga_parry - delta, 0.0)
	if tiempo_parry_restante > 0.0:
		tiempo_parry_restante = maxf(tiempo_parry_restante - delta, 0.0)
	if _flash_parry > 0.0:
		_flash_parry = maxf(_flash_parry - delta, 0.0)
		queue_redraw()

	# --- Durante el dash: recto en la dirección elegida, sin gravedad, destruye proyectiles ---
	if esta_haciendo_dash:
		tiempo_dash_restante -= delta
		_eliminar_proyectiles_en_dash()
		velocity = direccion_dash * rapidez_dash
		move_and_slide()
		_eliminar_proyectiles_en_dash()
		var choco: bool = (is_on_wall() and absf(direccion_dash.x) > 0.7) \
				or (is_on_ceiling() and direccion_dash.y < -0.7) \
				or (is_on_floor() and direccion_dash.y > 0.7)
		if tiempo_dash_restante <= 0.0 or choco:
			terminar_dash()
		actualizar_animacion(mirando)
		return

	# --- Durante el retroceso por daño: arrastre acuático suave sin control ---
	if tiempo_retroceso > 0.0:
		tiempo_retroceso -= delta
		velocity.x = move_toward(velocity.x, 0.0, arrastre_agua_retroceso * delta)
		var g_ret: float = grav_subida * 0.85 if velocity.y < 0.0 else grav_caida * 0.85
		velocity.y = minf(velocity.y + g_ret * delta, caida_maxima)
		move_and_slide()
		actualizar_animacion(0.0)
		return

	# --- Jalado por el gancho ---
	if gancho and gancho.esta_enganchado():
		if bloqueando:
			terminar_bloqueo()
		tirar_hacia_gancho(delta)
		return
	enganche_iniciado = false
	modo_columpio = false
	columpio_libre = false

	# --- Control de Bloqueo / Parry (C, Clic Derecho o botón PARRY) ---
	var solo_tactil: bool = _usar_solo_botones_tactiles()
	var bloquear_inicio: bool = Input.is_action_just_pressed("bloquear_tactil") \
			or (not solo_tactil and Input.is_action_just_pressed("bloquear"))
	var bloquear_mantenido: bool = Input.is_action_pressed("bloquear_tactil") \
			or (not solo_tactil and Input.is_action_pressed("bloquear"))
	if bloquear_inicio:
		iniciar_bloqueo()
	elif bloqueando and not bloquear_mantenido:
		terminar_bloqueo()
	if bloqueando:
		queue_redraw()

	# --- Suelo / Pared / Gravedad submarina con flotabilidad en cúspide ---
	var tocando_pared: bool = pared_activa and is_on_wall()
	if is_on_floor():
		contador_coyote = tiempo_coyote
		recargar_habilidades_aereas()
	else:
		if tocando_pared:
			# Tocar una pared cuenta como tocar el suelo para recargar salto y doble salto
			contador_coyote = tiempo_coyote
			recargar_habilidades_aereas()
		else:
			contador_coyote -= delta
		var g: float = grav_subida if velocity.y < 0.0 else grav_caida
		if absf(velocity.y) < 220.0:
			g *= gravedad_cuspide_factor
		velocity.y = minf(velocity.y + g * delta, caida_maxima)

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
			tiempo_bloqueo_control = 0.0
			if direccion != 0.0:
				var vel_obj_aire: float = direccion * velocidad_movimiento * multiplicador_aire
				velocity.x = lerpf(velocity.x, vel_obj_aire, 0.78)
				mirando = signf(direccion)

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
		if bloqueando:
			rapidez *= multiplicador_vel_bloqueo
		var objetivo: float = direccion * rapidez
		if tiempo_impulso > 0.0:
			# Volando por el arpón: conserva el impulso y solo se desvía poco a poco
			tiempo_impulso -= delta
			velocity.x = move_toward(velocity.x, objetivo, control_en_impulso * delta)
		else:
			var tasa: float
			if is_on_floor():
				tasa = aceleracion_suelo if direccion != 0.0 else frenado_suelo
			else:
				tasa = aceleracion_aire if direccion != 0.0 else frenado_aire
			velocity.x = move_toward(velocity.x, objetivo, tasa * delta)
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

	# Ataque con Arpón (en móvil/táctil SOLO con BotonAtacar; en PC con Clic Izquierdo)
	var atacar_presionado: bool = Input.is_action_just_pressed("atacar_tactil") \
			or (not solo_tactil and Input.is_action_just_pressed("atacar"))
	if atacar_presionado:
		atacar()

	# Curación rápida (F) y recarga de tanque manteniendo F durante 2 segundos con vida completa
	_actualizar_curacion_y_tanque(delta)

	# Abrir/Cerrar Inventario (Tecla Tab)
	if Input.is_action_just_pressed("inventario"):
		inventario_alternado.emit()

func tirar_hacia_gancho(delta: float) -> void:
	en_pared = false
	var hacia: Vector2 = gancho.punto_enganche - global_position

	# Primer cuadro enganchado: decide el modo.
	# - Mantener botón/tecla gancho = columpio (se suelta al soltar gancho).
	# - En móvil, apuntar hacia arriba/techo con JoystickArpon = columpio libre
	#   (se suelta con Saltar, Dash o tocando Gancho).
	# - Toque rápido = jalón directo hacia el punto.
	if not enganche_iniciado:
		enganche_iniciado = true
		var desde_joystick: bool = ("lanzado_por_joystick" in gancho) and bool(gancho.lanzado_por_joystick)
		if Input.is_action_pressed("gancho"):
			modo_columpio = true
			columpio_libre = false
		elif desde_joystick and hacia.y < -80.0:
			modo_columpio = true
			columpio_libre = true
		else:
			modo_columpio = false
			columpio_libre = false
		largo_cuerda = maxf(hacia.length(), largo_minimo_columpio * 0.85)
		jalon_pendiente = jalon_inicial
		if modo_columpio and velocity.length() < 350.0:
			velocity += Vector2(mirando * 320.0, 0.0)

	# Cancelar con salto o con dash (en ambos modos)
	if Input.is_action_just_pressed("saltar"):
		var era_columpio: bool = modo_columpio
		soltar_gancho()
		if era_columpio:
			velocity.y = minf(velocity.y - 320.0, vel_salto * 0.88)
			contador_buffer = 0.0
			contador_coyote = 0.0
		else:
			saltar(vel_salto * 0.85)
		return
	if Input.is_action_just_pressed("dash") and tiempo_recarga_dash <= 0.0:
		soltar_gancho()
		ejecutar_dash()
		return

	if modo_columpio:
		if columpio_libre:
			if Input.is_action_just_pressed("gancho"):
				soltar_gancho()
				actualizar_animacion(mirando)
				return
		else:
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
	var desde_ancla: Vector2 = global_position - ancla
	var distancia: float = desde_ancla.length()
	var normal: Vector2 = desde_ancla / distancia if distancia > 0.001 else Vector2.DOWN

	# Gravedad: impulsa el movimiento natural de péndulo
	velocity.y += gravedad_columpio * delta

	# A/D (o joystick izquierdo) bombean el columpio a lo largo de la tangente del arco
	var empuje: float = Input.get_axis("mover_izquierda", "mover_derecha")
	if absf(empuje) > 0.05:
		if normal.y >= 0.15:
			var tangente := Vector2(-normal.y, normal.x)
			if tangente.x < 0.0:
				tangente = -tangente
			velocity += tangente * empuje * fuerza_columpio * delta
		else:
			velocity.x += empuje * fuerza_columpio * delta
	else:
		# Amortiguación submarina muy suave para conservar el balanceo
		velocity *= pow(0.92, delta)
	velocity = velocity.limit_length(velocidad_max_columpio)

	# W / Arriba acorta la cuerda (subes), S / Abajo la alarga (bajas)
	var ajuste: float = Input.get_axis("mover_arriba", "mover_abajo")
	# Jalón breve solo al engancharte para tensar el tentáculo
	var recoger: float = 0.0
	if jalon_pendiente > 0.0:
		recoger = minf(rapidez_jalon_inicial * delta, jalon_pendiente)
		# No te acerca más del largo mínimo, para que quede espacio para columpiarte
		recoger = minf(recoger, maxf(largo_cuerda - largo_minimo_columpio, 0.0))
		jalon_pendiente -= recoger
		if recoger <= 0.0:
			jalon_pendiente = 0.0
	largo_cuerda += ajuste * rapidez_ajuste_cuerda * delta - recoger
	largo_cuerda = clampf(largo_cuerda, maxf(distancia_llegada_gancho, 160.0), gancho.alcance_maximo)

	move_and_slide()

	# La cuerda no se estira: si te pasas del largo, te regresa al círculo del péndulo
	desde_ancla = global_position - ancla
	distancia = desde_ancla.length()
	if distancia > largo_cuerda and distancia > 0.001:
		normal = desde_ancla / distancia
		move_and_collide(ancla + normal * largo_cuerda - global_position)
		# Quita la velocidad radial que te aleja del ancla; queda el balanceo tangencial
		var hacia_afuera: float = velocity.dot(normal)
		if hacia_afuera > 0.0:
			velocity -= normal * hacia_afuera

	if absf(velocity.x) > 50.0:
		mirando = signf(velocity.x)
	actualizar_animacion(0.0)

func soltar_gancho() -> void:
	var era_columpio: bool = modo_columpio
	enganche_iniciado = false
	modo_columpio = false
	columpio_libre = false
	gancho.soltar()                # el brazo regresa a su lugar
	velocity *= impulso_al_soltar  # sales disparado con la velocidad del columpio/jalón
	if era_columpio and velocity.y > -220.0:
		velocity.y -= 220.0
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

	# Cualquier contacto con la pared recarga habilidades aéreas como si tocara el suelo
	recargar_habilidades_aereas()

	if en_pared:
		return

	var normal_x: float = signf(get_wall_normal().x)
	var presiona_hacia_pared: bool = dir != 0.0 and signf(dir) == -normal_x
	if presiona_hacia_pared and velocity.y >= -320.0:
		en_pared = true
		lado_pared = normal_x
		tiempo_bloqueo_control = 0.0

func salto_pared() -> void:
	en_pared = false
	velocity.y = vel_salto * 1.06
	var dir: float = Input.get_axis("mover_izquierda", "mover_derecha")

	if dir != 0.0 and signf(dir) == lado_pared:
		# Hacia afuera: salto ágil alejándote de la pared (fácil de regresar en el aire)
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
		velocity.x = lado_pared * impulso_salto_pared * 0.28
		mirando = lado_pared
		tiempo_bloqueo_control = 0.04

	contador_buffer = 0.0
	contador_coyote = 0.0

func actualizar_animacion(dir: float) -> void:
	if estado_anim == null:
		return

	# Durante el dash se mantiene su animación propia
	if esta_haciendo_dash:
		sprite.flip_h = mirando < 0.0
		if estado_anim.get_current_node() != "dash":
			estado_anim.start("dash")
		return

	# El ataque no se interrumpe ni voltea repentinamente hasta que termine
	if atacando:
		if sprite.rotation != 0.0:
			sprite.rotation = 0.0
		return

	# Voltear el sprite
	sprite.flip_h = mirando < 0.0
	punto_disparo.position.x = abs(punto_disparo.position.x) * mirando
	if zona_ataque:
		zona_ataque.scale = Vector2.ONE
		zona_ataque.rotation = 0.0 if mirando >= 0.0 else PI
	if slash_visual:
		slash_visual.flip_v = mirando < 0.0

	# Inclinación fluida al desplazarse bajo el agua
	var objetivo_rot: float = 0.0
	if absf(velocity.x) > 90.0:
		var factor_vel: float = clampf(velocity.x / maxf(velocidad_movimiento, 1.0), -1.0, 1.0)
		var mult_agua: float = 1.0 if not is_on_floor() else 0.55
		objetivo_rot = factor_vel * inclinacion_max_agua * mult_agua
	sprite.rotation = lerpf(sprite.rotation, objetivo_rot, 0.2)
	if absf(sprite.rotation) < 0.002 and objetivo_rot == 0.0:
		sprite.rotation = 0.0

	var nuevo: String = "walk" if dir != 0.0 else "idle"
	if estado_anim.get_current_node() != nuevo:
		estado_anim.travel(nuevo)

func ejecutar_dash() -> void:
	_cancelar_recarga_tanque()
	if bloqueando:
		terminar_bloqueo()
	if atacando:
		atacando = false
		_desactivar_zona_ataque()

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

	# Animación y orientación del sprite en 8 direcciones
	sprite.flip_h = mirando < 0.0
	punto_disparo.position.x = abs(punto_disparo.position.x) * mirando
	if zona_ataque:
		zona_ataque.scale.x = mirando
	var dir_visual: Vector2 = direccion_dash if mirando >= 0.0 else -direccion_dash
	sprite.rotation = dir_visual.angle()
	if estado_anim != null:
		estado_anim.start("dash")
		if arbol and arbol.active:
			arbol.advance(0.0)

	# Estela de rayos eléctricos, flash cian y sonido del dash
	if is_instance_valid(_efecto_dash_actual):
		_efecto_dash_actual.detener_seguimiento(global_position)
	_efecto_dash_actual = EfectoRayosDash.lanzar(self, global_position, direccion_dash)
	modulate = Color(0.65, 1.35, 1.65, modulate.a)
	sacudir_camara(32.0, 0.1)
	AudioManager.reproducir_sfx("dash", -1.0, 0.08)

func terminar_dash() -> void:
	esta_haciendo_dash = false
	tiempo_recarga_dash = recarga_dash
	velocity *= 0.25   # frena al terminar para que no salga disparado
	sprite.rotation = 0.0
	modulate = Color(1.0, 1.0, 1.0, modulate.a)
	if is_instance_valid(_efecto_dash_actual):
		_efecto_dash_actual.detener_seguimiento(global_position)
	_efecto_dash_actual = null

func _eliminar_proyectiles_en_dash() -> void:
	var arbol_escena: SceneTree = get_tree()
	if arbol_escena == null:
		return
	var radio_mundo: float = radio_elimina_proyectiles_dash * maxf(absf(global_scale.x), 1.0)
	var radio_sq: float = radio_mundo * radio_mundo
	for proj: Node in arbol_escena.get_nodes_in_group("proyectiles_enemigos"):
		if not is_instance_valid(proj) or not (proj is Node2D):
			continue
		if (proj as Node2D).global_position.distance_squared_to(global_position) <= radio_sq:
			if proj.has_method("desintegrar_por_dash"):
				proj.desintegrar_por_dash()
			else:
				proj.queue_free()

func iniciar_bloqueo() -> void:
	if muerto or esta_haciendo_dash or tiempo_retroceso > 0.0:
		return
	if atacando:
		atacando = false
		_desactivar_zona_ataque()
	bloqueando = true
	if tiempo_recarga_parry <= 0.0:
		tiempo_parry_restante = ventana_parry
		tiempo_recarga_parry = recarga_parry
	AudioManager.reproducir_sfx("click_menu", -3.0, 0.12)
	queue_redraw()

func terminar_bloqueo() -> void:
	if not bloqueando:
		return
	bloqueando = false
	tiempo_parry_restante = 0.0
	queue_redraw()

func esta_en_ventana_parry() -> bool:
	return bloqueando and tiempo_parry_restante > 0.0

func ejecutar_parry_proyectil(proyectil: Node) -> void:
	var origen_p: Vector2 = global_position + Vector2(mirando * 120.0, 0.0)
	if is_instance_valid(proyectil) and proyectil is Node2D:
		origen_p = (proyectil as Node2D).global_position
		if proyectil.has_method("reflejar"):
			var dir_devuelta: Vector2 = (origen_p - global_position).normalized()
			if dir_devuelta == Vector2.ZERO:
				dir_devuelta = Vector2(mirando, 0.0)
			proyectil.reflejar(dir_devuelta)
	_ejecutar_parry_exitoso(origen_p, false)

func _ejecutar_parry_exitoso(origen: Vector2, contraatacar_cercanos: bool = true) -> void:
	tiempo_parry_restante = 0.0
	tiempo_recarga_parry = 0.0
	_flash_parry = 0.28
	recuperar_bilis(bilis_por_parry)
	recargar_habilidades_aereas()
	sacudir_camara(95.0, 0.18)
	AudioManager.reproducir_sfx("ataque_jugador", 1.0, 0.06)

	var punto_fx: Vector2 = global_position + Vector2(mirando * 90.0, -40.0)
	if origen != Vector2.INF:
		punto_fx = global_position.lerp(origen, 0.5)
	EfectoImpacto.lanzar(self, punto_fx, "PARRY!!", Color(1.0, 0.92, 0.3), 1.85, Color(0.3, 0.98, 1.0))

	# Contra-knockback y daño de contraataque a enemigos cuerpo a cuerpo cercanos
	if contraatacar_cercanos and get_tree() != null:
		var radio_contra: float = 520.0
		for enemigo: Node in get_tree().get_nodes_in_group("enemigos"):
			if not is_instance_valid(enemigo) or not (enemigo is Node2D):
				continue
			var pos_e: Vector2 = (enemigo as Node2D).global_position
			var dist_e: float = pos_e.distance_to(global_position)
			var dist_orig: float = pos_e.distance_to(origen) if origen != Vector2.INF else INF
			if dist_e <= radio_contra or dist_orig <= 220.0:
				var dir_e: Vector2 = (pos_e - global_position).normalized()
				if dir_e == Vector2.ZERO:
					dir_e = Vector2(mirando, -0.2).normalized()
				if enemigo.has_method("recibir_danio"):
					enemigo.recibir_danio(dano_contra_parry)
				if enemigo.has_method("aplicar_knockback"):
					enemigo.aplicar_knockback(dir_e * 960.0 + Vector2(0.0, -220.0))

	_activar_invulnerabilidad_corta(0.45)
	queue_redraw()

func _activar_invulnerabilidad_corta(duracion: float) -> void:
	invulnerable = true
	await get_tree().create_timer(duracion).timeout
	if is_inside_tree():
		invulnerable = false

func _draw() -> void:
	var centro := Vector2(0.0, 12.0)

	# Anillo de progreso al mantener F por 2s para recuperar un tanque de oxígeno
	if _tiempo_recargando_tanque > 0.0:
		var prog: float = clampf(_tiempo_recargando_tanque / maxf(tiempo_recarga_tanque, 0.01), 0.0, 1.0)
		var radio_carga: float = 108.0
		var pulso_carga: float = 0.85 + 0.15 * sin(_tiempo_recargando_tanque * 10.0)
		draw_circle(centro, radio_carga * 0.85, Color(0.2, 0.95, 0.68, 0.12 * prog * pulso_carga))
		draw_arc(centro, radio_carga, 0.0, TAU, 36, Color(0.05, 0.16, 0.14, 0.65), 11.0, true)
		var col_arco: Color = Color(0.35, 1.0, 0.72, 0.95).lerp(Color(1.0, 0.92, 0.35, 1.0), prog * 0.55)
		draw_arc(centro, radio_carga, -PI * 0.5, -PI * 0.5 + TAU * prog, 36, col_arco, 10.0, true)

	if not bloqueando and _flash_parry <= 0.0:
		return

	var es_parry: bool = esta_en_ventana_parry() or _flash_parry > 0.0
	var radio_base: float = 118.0
	var col_ext: Color = Color(1.0, 0.92, 0.3, 0.45) if es_parry else Color(0.25, 0.88, 1.0, 0.28)
	var col_borde: Color = Color(1.0, 0.96, 0.65, 0.95) if es_parry else Color(0.42, 0.96, 1.0, 0.85)
	var grosor: float = 11.0 if es_parry else 7.0

	# Halo hexagonal submarino alrededor de Walter
	var hex := PackedVector2Array()
	for i: int in 7:
		var ang: float = (TAU * float(i)) / 6.0
		hex.append(centro + Vector2.RIGHT.rotated(ang) * radio_base)
	draw_colored_polygon(hex.slice(0, 6), Color(col_ext.r, col_ext.g, col_ext.b, col_ext.a * 0.45))
	draw_polyline(hex, col_borde, grosor, true)

	# Arco frontal reforzado hacia donde mira Walter
	var ang_frente: float = 0.0 if mirando >= 0.0 else PI
	draw_arc(centro, radio_base + 14.0, ang_frente - 0.95, ang_frente + 0.95, 16, col_borde, grosor * 1.15, true)

func atacar() -> void:
	if tiempo_recarga_ataque > 0.0:
		return
	var dir: Vector2 = _obtener_direccion_ataque()
	_ejecutar_ataque(dir)

func _obtener_direccion_ataque() -> Vector2:
	# 1. En móvil: el joystick de movimiento controla las 8 direcciones al tocar Atacar
	if joystick_movimiento and joystick_movimiento.has_method("get_direction"):
		var dir_joy: Vector2 = joystick_movimiento.get_direction()
		if dir_joy.length() > 0.28:
			return _normalizar_direccion_8(dir_joy)

	# 2. Teclas direccionales (WASD / Flechas): soporta las 8 direcciones (incluidas diagonales)
	var dir_teclado: Vector2 = Input.get_vector("mover_izquierda", "mover_derecha", "mover_arriba", "mover_abajo")
	if dir_teclado.length() > 0.25:
		return _normalizar_direccion_8(dir_teclado)

	# 3. Sin dirección presionada: siempre golpea hacia donde está mirando el personaje (nunca hacia el mouse)
	return Vector2(mirando, 0.0)

func _normalizar_direccion_8(dir: Vector2) -> Vector2:
	if dir.length_squared() <= 0.001:
		return Vector2(mirando, 0.0)
	var paso: float = PI * 0.25 # 45 grados -> 8 direcciones exactas
	var angulo_cuantizado: float = roundf(dir.angle() / paso) * paso
	var res: Vector2 = Vector2.RIGHT.rotated(angulo_cuantizado)
	if absf(res.x) < 0.01:
		res.x = 0.0
	if absf(res.y) < 0.01:
		res.y = 0.0
	return res.normalized()

func _orientar_zona_ataque(dir_8: Vector2) -> void:
	if zona_ataque == null:
		return
	# Siempre escala positiva en la hitbox para evitar problemas de colisión en 8 ángulos
	zona_ataque.scale = Vector2.ONE
	zona_ataque.rotation = dir_8.angle()
	if slash_visual:
		slash_visual.flip_v = dir_8.x < -0.05

func _ejecutar_ataque(dir: Vector2) -> void:
	if tiempo_recarga_ataque > 0.0:
		return
	if bloqueando:
		terminar_bloqueo()

	tiempo_recarga_ataque = recarga_ataque
	var dir_8: Vector2 = _normalizar_direccion_8(dir)
	direccion_ataque_actual = dir_8
	_recoil_aplicado_ataque = false

	if absf(dir_8.x) > 0.05:
		mirando = -1.0 if dir_8.x < 0.0 else 1.0

	sprite.flip_h = mirando < 0.0
	sprite.rotation = 0.0
	enemigos_golpeados_ataque.clear()

	# Activar zona de ataque y slash visual orientados en cualquiera de las 8 direcciones
	if zona_ataque and colision_ataque:
		_orientar_zona_ataque(dir_8)
		colision_ataque.disabled = false
		zona_ataque.monitoring = true
		call_deferred("_aplicar_danio_en_zona")

	if slash_visual:
		slash_visual.visible = true
		slash_visual.frame = 0
		slash_visual.play("slash")

	# Animación del personaje
	atacando = true
	id_ataque += 1
	var mi_id: int = id_ataque
	estado_anim.start("attack")
	if arbol and arbol.active:
		arbol.advance(0.0)
	AudioManager.reproducir_sfx("ataque_jugador", -2.0, 0.1)

	await get_tree().create_timer(duracion_zona_ataque).timeout
	if is_inside_tree() and mi_id == id_ataque:
		_desactivar_zona_ataque()

	var restante: float = maxf(0.42 - duracion_zona_ataque, 0.0)
	if restante > 0.0:
		await get_tree().create_timer(restante).timeout
	if is_inside_tree() and mi_id == id_ataque:
		atacando = false

func _desactivar_zona_ataque() -> void:
	if colision_ataque:
		colision_ataque.set_deferred("disabled", true)
	if zona_ataque:
		zona_ataque.set_deferred("monitoring", false)
	if slash_visual and not slash_visual.is_playing():
		slash_visual.visible = false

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

		# Knockback direccional al enemigo golpeado
		var impulso_enemigo: Vector2 = direccion_ataque_actual * fuerza_knockback_enemigo
		if absf(direccion_ataque_actual.y) < 0.2:
			impulso_enemigo.y = -170.0
		if objetivo.has_method("aplicar_knockback"):
			objetivo.aplicar_knockback(impulso_enemigo)

		# Recoil / Pogo al jugador para un combate con peso físico en el agua (incluye diagonales)
		if not _recoil_aplicado_ataque:
			_recoil_aplicado_ataque = true
			if direccion_ataque_actual.y > 0.5 and not is_on_floor():
				velocity.y = vel_salto * multiplicador_rebote_pogo
				if absf(direccion_ataque_actual.x) > 0.3:
					velocity.x = -direccion_ataque_actual.x * fuerza_recoil_golpe * 0.65
				recargar_habilidades_aereas()
			elif direccion_ataque_actual.y < -0.5 and not is_on_floor():
				velocity.y = maxf(velocity.y, 180.0)
				if absf(direccion_ataque_actual.x) > 0.3:
					velocity.x = -direccion_ataque_actual.x * fuerza_recoil_golpe * 0.55
			elif absf(direccion_ataque_actual.x) > 0.5:
				velocity.x = -direccion_ataque_actual.x * fuerza_recoil_golpe

		recuperar_bilis(ganancia_bilis_por_golpe)
		sacudir_camara(50.0, 0.12)
		var punto_fx: Vector2 = global_position + direccion_ataque_actual * 180.0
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

func _actualizar_curacion_y_tanque(delta: float) -> void:
	if Input.is_action_just_pressed("curar"):
		_tanque_recargado_en_pulsacion = false
		if salud_actual < salud_maxima:
			intentar_curacion()
			_cancelar_recarga_tanque()
			return

	if not Input.is_action_pressed("curar"):
		_tanque_recargado_en_pulsacion = false
		if _tiempo_recargando_tanque > 0.0:
			_cancelar_recarga_tanque()
		return

	if _tanque_recargado_en_pulsacion:
		return

	var puede_recargar: bool = salud_actual >= salud_maxima \
			and tanques_reserva < tanques_maximos \
			and bilis_actual >= costo_recuperar_tanque \
			and not atacando \
			and not bloqueando \
			and not esta_haciendo_dash \
			and tiempo_retroceso <= 0.0

	if not puede_recargar:
		if _tiempo_recargando_tanque > 0.0:
			_cancelar_recarga_tanque()
		return

	_tiempo_recargando_tanque += delta
	queue_redraw()
	if _tiempo_recargando_tanque >= tiempo_recarga_tanque:
		_completar_recarga_tanque()

func _completar_recarga_tanque() -> void:
	bilis_actual = maxf(bilis_actual - costo_recuperar_tanque, 0.0)
	tanques_reserva = mini(tanques_reserva + 1, tanques_maximos)
	_tiempo_recargando_tanque = 0.0
	_tanque_recargado_en_pulsacion = true
	bilis_cambiada.emit(bilis_actual)
	salud_cambiada.emit(salud_actual, tanques_reserva)
	AudioManager.reproducir_sfx("curar", 0.0, 0.04)
	AudioManager.reproducir_sfx("respiracion", -5.0, 0.05)
	sacudir_camara(65.0, 0.16)
	EfectoImpacto.lanzar(self, global_position + Vector2(0.0, -90.0), "+1 TANQUE!", Color(0.35, 1.0, 0.72), 1.6, Color(1.0, 0.92, 0.35))
	queue_redraw()

func _cancelar_recarga_tanque() -> void:
	if _tiempo_recargando_tanque > 0.0:
		_tiempo_recargando_tanque = 0.0
		queue_redraw()

# origen: posición de lo que hizo daño (para saber hacia dónde empujar)
func recibir_danio(cantidad: float, origen: Vector2 = Vector2.INF) -> void:
	if invulnerable or muerto:
		return

	# Parry perfecto: 0 daño, reflejo/contraataque, +bilis y recarga aérea
	if esta_en_ventana_parry():
		_ejecutar_parry_exitoso(origen, true)
		return

	var fue_bloqueado: bool = bloqueando
	var cantidad_final: float = cantidad
	if fue_bloqueado:
		cantidad_final = maxf(cantidad * (1.0 - reduccion_dano_bloqueo), 1.0)
		AudioManager.reproducir_sfx("click_menu", 0.0, 0.08)
	else:
		AudioManager.reproducir_sfx("danio_jugador", -1.0, 0.08)

	var tanque_roto: bool = false
	salud_actual -= cantidad_final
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

	if fue_bloqueado and not tanque_roto:
		sacudir_camara(55.0, 0.12)
		var punto_bloq: Vector2 = global_position + Vector2(mirando * 85.0, -35.0)
		if origen != Vector2.INF:
			punto_bloq = global_position.lerp(origen, 0.4)
		EfectoImpacto.lanzar(self, punto_bloq, "BLOCK!", Color(0.42, 0.92, 1.0), 1.25, Color(0.95, 1.0, 1.0))
		var lado_b: float = -mirando
		if origen != Vector2.INF and absf(global_position.x - origen.x) > 8.0:
			lado_b = signf(global_position.x - origen.x)
		velocity.x = lado_b * 420.0
		_activar_invulnerabilidad_corta(0.25)
		return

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
	if bloqueando:
		terminar_bloqueo()
	_cancelar_recarga_tanque()
	if gancho:
		gancho.soltar()
	atacando = false
	_desactivar_zona_ataque()
	en_pared = false

	var lado: float = -mirando
	var empuje_y: float = fuerza_retroceso.y
	if origen != Vector2.INF:
		var desde_origen: Vector2 = global_position - origen
		if absf(desde_origen.x) > 8.0:
			lado = signf(desde_origen.x)
		if desde_origen.y < -60.0:
			empuje_y = fuerza_retroceso.y * 1.15
	velocity = Vector2(lado * fuerza_retroceso.x, empuje_y)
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
	tiempo_retroceso = 0.0
	velocity = Vector2.ZERO
	if esta_haciendo_dash:
		terminar_dash()
	if bloqueando:
		terminar_bloqueo()
	_cancelar_recarga_tanque()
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
