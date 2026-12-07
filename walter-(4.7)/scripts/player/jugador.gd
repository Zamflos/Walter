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

# --- Ataque Cargado (mantener clic 2s -> 2.5x daño y rompe escudo del jefe de 1 golpe) ---
@export_group("Ataque Cargado")
@export var tiempo_inicio_carga: float = 0.20
@export var tiempo_carga_ataque: float = 2.0
@export var multiplicador_dano_cargado: float = 2.5
@export var multiplicador_escala_ataque_cargado: float = 1.38
@export_group("")
var _manteniendo_ataque: bool = false
var _tiempo_manteniendo_ataque: float = 0.0
var _cargando_ataque: bool = false
var _progreso_carga_ataque: float = 0.0
var _ataque_cargado_listo: bool = false
var _tiempo_visual_carga: float = 0.0
var _tiempo_carga_lista: float = 0.0
var _flash_carga_lista: float = 0.0
var _ataque_actual_es_cargado: bool = false
var _slash_scale_base: Vector2 = Vector2(0.9857031, 0.75390625)
var _slash_modulate_base: Color = Color(0.88, 1.0, 0.98, 0.95)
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
@export var recarga_parry: float = 0.85
@export var recarga_tras_parry_exitoso: float = 0.34
@export var duracion_fatiga_parry: float = 2.8
@export_range(0.1, 0.95) var reduccion_dano_bloqueo: float = 0.75
@export var bilis_por_parry: float = 30.0
@export var dano_contra_parry: float = 20.0
@export var multiplicador_vel_bloqueo: float = 0.42
var bloqueando: bool = false
var tiempo_parry_restante: float = 0.0
var tiempo_recarga_parry: float = 0.0
var _flash_parry: float = 0.0
var _parry_intento_activo: bool = false
var _fallos_parry_seguidos: int = 0
var _tiempo_reset_spam_parry: float = 0.0
var _tiempo_fatiga_parry: float = 0.0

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

# --- Habilidad Pasiva: Tesoro - Último Aliento ---
const EVENTO_TESORO_OBTENIDO := "tesoro_ultimo_aliento_obtenido"
const EVENTO_TESORO_EQUIPADO := "tesoro_ultimo_aliento_equipado"
@export_group("Tesoro - Último Aliento")
@export var duracion_ultimo_aliento: float = 2.0
@export var cooldown_ultimo_aliento: float = 30.0
var ultimo_aliento_obtenido: bool = false
var ultimo_aliento_equipado: bool = false
var tiempo_ultimo_aliento_activo: float = 0.0
var tiempo_cooldown_ultimo_aliento: float = 0.0
var _tiempo_visual_ultimo_aliento: float = 0.0
var _flash_ultimo_aliento: float = 0.0
var _cooldown_sfx_ultimo_aliento: float = 0.0
@export_group("")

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
var _capa_efectos_frente: Node2D = null
var _tiempo_escudo: float = 0.0
var _flash_parry_duracion: float = 0.34
var _tiempo_caida: float = 0.0
var _en_suelo_previo: bool = true
var _impulso_aterrizaje: float = 0.0
var _sprite_pos_base: Vector2 = Vector2(12.0, 12.0)

# Signals
signal salud_cambiada(salud, tanques)
signal bilis_cambiada(nuevo_valor)
signal inventario_alternado()
signal ultimo_aliento_cambiado()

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
		_slash_scale_base = slash_visual.scale
		_slash_modulate_base = slash_visual.modulate
		slash_visual.visible = false
		slash_visual.animation_finished.connect(_on_slash_terminado)
	if camara:
		_camara_offset_base = camara.offset
	if sprite:
		_sprite_pos_base = sprite.position

	# Capa frontal dedicada para dibujar el escudo/parry y anillo de recarga por delante de Walter
	_capa_efectos_frente = Node2D.new()
	_capa_efectos_frente.name = "CapaEfectosFrente"
	_capa_efectos_frente.z_index = 18
	_capa_efectos_frente.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_capa_efectos_frente)
	_capa_efectos_frente.draw.connect(_dibujar_efectos_frente)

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
		if SaveManager.has_meta("saltar_tutorial_al_iniciar") and SaveManager.get_meta("saltar_tutorial_al_iniciar"):
			SaveManager.remove_meta("saltar_tutorial_al_iniciar")
			global_position = Vector2(-35658.0, 3150.0)
			reset_physics_interpolation()
		SaveManager._contando_tiempo = true
		if not SaveManager.existe_partida(SaveManager.ranura_actual):
			SaveManager.programar_autoguardado(1.2)

	if SaveManager:
		if not SaveManager.estado_cargado.is_connected(sincronizar_tesoros_desde_guardado):
			SaveManager.estado_cargado.connect(sincronizar_tesoros_desde_guardado)
		if not SaveManager.evento_actualizado.is_connected(_on_evento_save_actualizado):
			SaveManager.evento_actualizado.connect(_on_evento_save_actualizado)
	sincronizar_tesoros_desde_guardado()

func _on_slash_terminado() -> void:
	if slash_visual:
		slash_visual.visible = false
		slash_visual.scale = _slash_scale_base
		slash_visual.modulate = _slash_modulate_base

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
	if _tiempo_fatiga_parry > 0.0:
		_tiempo_fatiga_parry = maxf(_tiempo_fatiga_parry - delta, 0.0)
	if _tiempo_reset_spam_parry > 0.0:
		_tiempo_reset_spam_parry = maxf(_tiempo_reset_spam_parry - delta, 0.0)
		if _tiempo_reset_spam_parry <= 0.0:
			_fallos_parry_seguidos = 0
	if tiempo_parry_restante > 0.0:
		tiempo_parry_restante = maxf(tiempo_parry_restante - delta, 0.0)
		if tiempo_parry_restante <= 0.0 and _parry_intento_activo:
			_registrar_fallo_parry()
	if _flash_parry > 0.0:
		_flash_parry = maxf(_flash_parry - delta, 0.0)
		_tiempo_escudo += delta
		_redibujar_efectos_frente()
	elif bloqueando:
		_tiempo_escudo += delta
	else:
		_tiempo_escudo = 0.0

	# --- Temporizadores de la pasiva Tesoro - Último Aliento ---
	if _cooldown_sfx_ultimo_aliento > 0.0:
		_cooldown_sfx_ultimo_aliento = maxf(_cooldown_sfx_ultimo_aliento - delta, 0.0)
	if tiempo_ultimo_aliento_activo > 0.0:
		tiempo_ultimo_aliento_activo = maxf(tiempo_ultimo_aliento_activo - delta, 0.0)
		_tiempo_visual_ultimo_aliento += delta
		if _flash_ultimo_aliento > 0.0:
			_flash_ultimo_aliento = maxf(_flash_ultimo_aliento - delta, 0.0)
		if tiempo_ultimo_aliento_activo <= 0.0:
			tiempo_cooldown_ultimo_aliento = cooldown_ultimo_aliento
			_flash_ultimo_aliento = 0.0
			ultimo_aliento_cambiado.emit()
		_redibujar_efectos_frente()
	elif tiempo_cooldown_ultimo_aliento > 0.0:
		tiempo_cooldown_ultimo_aliento = maxf(tiempo_cooldown_ultimo_aliento - delta, 0.0)
		if tiempo_cooldown_ultimo_aliento <= 0.0:
			ultimo_aliento_cambiado.emit()

	# --- Durante el dash: recto en la dirección elegida, sin gravedad, destruye proyectiles ---
	if esta_haciendo_dash:
		tiempo_dash_restante -= delta
		_actualizar_carga_ataque(delta, true)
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
		_actualizar_carga_ataque(delta, true)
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
		_redibujar_efectos_frente()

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

	# Ataque con Arpón y Ataque Cargado (mantener clic/atacar 2s y soltar para 2.5x daño y romper escudo del jefe)
	_actualizar_carga_ataque(delta, false)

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

	var dt: float = get_physics_process_delta_time()
	var en_suelo: bool = is_on_floor()

	# Durante el dash se mantiene su animación propia
	if esta_haciendo_dash:
		_tiempo_caida = 0.0
		_impulso_aterrizaje = 0.0
		sprite.position = _sprite_pos_base
		sprite.flip_h = mirando < 0.0
		if estado_anim.get_current_node() != "dash":
			estado_anim.start("dash")
		return

	# El ataque no se interrumpe ni voltea repentinamente hasta que termine
	if atacando:
		if sprite.rotation != 0.0:
			sprite.rotation = 0.0
		sprite.position = sprite.position.lerp(_sprite_pos_base, 0.35)
		return

	# Detectar aterrizaje tras una caída para un leve amortiguamiento natural
	if en_suelo:
		if not _en_suelo_previo and _tiempo_caida > 0.32:
			_impulso_aterrizaje = clampf(_tiempo_caida * 18.0, 6.0, 18.0)
		_tiempo_caida = 0.0
	else:
		if velocity.y > 140.0 and not en_pared:
			_tiempo_caida += dt
		else:
			_tiempo_caida = maxf(_tiempo_caida - dt * 2.5, 0.0)
	_en_suelo_previo = en_suelo

	# Voltear el sprite
	sprite.flip_h = mirando < 0.0
	punto_disparo.position.x = abs(punto_disparo.position.x) * mirando
	if zona_ataque:
		zona_ataque.scale = Vector2.ONE
		zona_ataque.rotation = 0.0 if mirando >= 0.0 else PI
	if slash_visual:
		slash_visual.flip_v = mirando < 0.0

	# Inclinación fluida bajo el agua + pose estable SOLO tras caer al menos 2 segundos seguidos
	var caida_prolongada: bool = not en_suelo and not en_pared and _tiempo_caida >= 2.0
	var objetivo_rot: float = 0.0
	var factor_vel: float = clampf(velocity.x / maxf(velocidad_movimiento, 1.0), -1.0, 1.0)
	if en_suelo:
		if absf(velocity.x) > 90.0:
			objetivo_rot = factor_vel * inclinacion_max_agua * 0.55
	elif en_pared:
		objetivo_rot = lado_pared * 0.14
	elif caida_prolongada:
		var prog_larga: float = clampf((_tiempo_caida - 2.0) / 0.6, 0.0, 1.0)
		var balanceo_agua: float = sin((_tiempo_caida - 2.0) * 4.2) * 0.045 * prog_larga
		objetivo_rot = factor_vel * inclinacion_max_agua * 0.85 + mirando * (0.09 * prog_larga) + balanceo_agua
	else:
		if absf(velocity.x) > 90.0:
			objetivo_rot = factor_vel * inclinacion_max_agua

	sprite.rotation = lerpf(sprite.rotation, objetivo_rot, 0.16)
	if absf(sprite.rotation) < 0.002 and objetivo_rot == 0.0:
		sprite.rotation = 0.0

	# Leve amortiguación vertical al aterrizar y suave flotación solo tras 2s cayendo
	var offset_y_visual: float = 0.0
	if _impulso_aterrizaje > 0.05:
		offset_y_visual = _impulso_aterrizaje
		_impulso_aterrizaje = lerpf(_impulso_aterrizaje, 0.0, 0.24)
	elif caida_prolongada:
		offset_y_visual = sin((_tiempo_caida - 2.0) * 5.2) * 4.5
	sprite.position = sprite.position.lerp(_sprite_pos_base + Vector2(0.0, offset_y_visual), 0.28)

	# Al saltar y caer menos de 2s se mantiene "walk" al moverse (no cambia de sprite en medio del salto)
	var nuevo: String = "idle" if (caida_prolongada or en_pared or dir == 0.0) else "walk"
	var velocidad_idle: float = 0.8
	if en_pared:
		velocidad_idle = 0.35
	elif caida_prolongada:
		velocidad_idle = lerpf(0.55, 0.24, clampf((_tiempo_caida - 2.0) / 0.6, 0.0, 1.0))
	arbol.set("parameters/idle/TimeScale/scale", velocidad_idle)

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
	_cancelar_carga_ataque()
	if atacando:
		atacando = false
		_desactivar_zona_ataque()
	bloqueando = true
	_tiempo_escudo = 0.0
	if _tiempo_fatiga_parry > 0.0:
		# Durante fatiga por spam de parry, no abre ventana de parry
		tiempo_parry_restante = 0.0
		_parry_intento_activo = false
		AudioManager.reproducir_sfx("click_menu", -7.0, 0.25)
		EfectoImpacto.lanzar(self, global_position + Vector2(0.0, -110.0), "SIN PARRY", Color(0.75, 0.65, 0.55), 1.15, Color(0.9, 0.35, 0.25))
	elif tiempo_recarga_parry <= 0.0:
		var mult_ventana: float = 0.72 if _fallos_parry_seguidos >= 2 else 1.0
		tiempo_parry_restante = ventana_parry * mult_ventana
		tiempo_recarga_parry = recarga_parry
		_parry_intento_activo = true
		AudioManager.reproducir_sfx("click_menu", -3.0, 0.12)
	else:
		# Si intenta spamear el botón antes de que termine el enfriamiento, agrava la fatiga
		_registrar_fallo_parry()
		AudioManager.reproducir_sfx("click_menu", -6.0, 0.22)
	_redibujar_efectos_frente()

func _registrar_fallo_parry() -> void:
	_parry_intento_activo = false
	_fallos_parry_seguidos += 1
	_tiempo_reset_spam_parry = 3.2
	if _fallos_parry_seguidos >= 3:
		_tiempo_fatiga_parry = duracion_fatiga_parry
		tiempo_recarga_parry = duracion_fatiga_parry
		_fallos_parry_seguidos = 0
		EfectoImpacto.lanzar(self, global_position + Vector2(0.0, -130.0), "¡FATIGA PARRY!", Color(0.95, 0.45, 0.25), 1.45, Color(0.85, 0.80, 0.68))
	elif _fallos_parry_seguidos == 2:
		tiempo_recarga_parry = maxf(tiempo_recarga_parry, 1.55)
		EfectoImpacto.lanzar(self, global_position + Vector2(0.0, -115.0), "PARRY CANSADO", Color(0.95, 0.78, 0.35), 1.15, Color(0.6, 0.55, 0.48))

func terminar_bloqueo() -> void:
	if not bloqueando:
		return
	if _parry_intento_activo and tiempo_parry_restante > 0.0:
		# Soltar rápido el botón para intentar reiniciar el parry también cuenta como intento fallido
		_registrar_fallo_parry()
	bloqueando = false
	tiempo_parry_restante = 0.0
	_redibujar_efectos_frente()

func esta_en_ventana_parry() -> bool:
	return bloqueando and tiempo_parry_restante > 0.0 and _tiempo_fatiga_parry <= 0.0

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
	_parry_intento_activo = false
	_fallos_parry_seguidos = 0
	_tiempo_reset_spam_parry = 0.0
	_tiempo_fatiga_parry = 0.0
	tiempo_parry_restante = 0.0
	tiempo_recarga_parry = recarga_tras_parry_exitoso
	_flash_parry = _flash_parry_duracion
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
				if enemigo.has_method("esta_invulnerable_armadura") and enemigo.esta_invulnerable_armadura():
					continue
				var dir_e: Vector2 = (pos_e - global_position).normalized()
				if dir_e == Vector2.ZERO:
					dir_e = Vector2(mirando, -0.2).normalized()
				if enemigo.has_method("recibir_danio"):
					enemigo.recibir_danio(dano_contra_parry)
				if enemigo.has_method("aplicar_knockback"):
					enemigo.aplicar_knockback(dir_e * 960.0 + Vector2(0.0, -220.0))

	_activar_invulnerabilidad_corta(0.45)
	_redibujar_efectos_frente()

func _activar_invulnerabilidad_corta(duracion: float) -> void:
	invulnerable = true
	await get_tree().create_timer(duracion).timeout
	if is_inside_tree():
		invulnerable = false

func _redibujar_efectos_frente() -> void:
	if _capa_efectos_frente != null:
		_capa_efectos_frente.queue_redraw()

func _dibujar_efectos_frente() -> void:
	if _capa_efectos_frente == null:
		return
	var canvas: Node2D = _capa_efectos_frente
	var aa: bool = Settings == null or not Settings.es_dispositivo_movil()
	var centro_jugador := Vector2(8.0, 10.0)

	# Anillo de progreso al mantener F / CURAR por 2s para recuperar un tanque de oxígeno (por delante)
	if _tiempo_recargando_tanque > 0.0:
		var prog: float = clampf(_tiempo_recargando_tanque / maxf(tiempo_recarga_tanque, 0.01), 0.0, 1.0)
		var radio_carga: float = 148.0
		var pulso_carga: float = 0.88 + 0.12 * sin(_tiempo_recargando_tanque * 10.0)
		canvas.draw_circle(centro_jugador, radio_carga * 0.84, Color(0.18, 0.92, 0.72, 0.14 * prog * pulso_carga))
		canvas.draw_arc(centro_jugador, radio_carga, 0.0, TAU, 32, Color(0.04, 0.14, 0.12, 0.72), 14.0, aa)
		var col_arco: Color = Color(0.32, 0.98, 0.78, 0.98).lerp(Color(1.0, 0.90, 0.36, 1.0), prog * 0.65)
		canvas.draw_arc(centro_jugador, radio_carga, -PI * 0.5, -PI * 0.5 + TAU * prog, 32, col_arco, 11.0, aa)
		var punta_ang: float = -PI * 0.5 + TAU * prog
		canvas.draw_circle(centro_jugador + Vector2.RIGHT.rotated(punta_ang) * radio_carga, 10.0, Color(1.0, 0.98, 0.82, 0.98))

	# Barrera octogonal dorada de la pasiva Tesoro - Último Aliento (estilo parry alrededor del personaje)
	if tiempo_ultimo_aliento_activo > 0.0:
		var entrada_ua: float = lerpf(0.72, 1.0, clampf(_tiempo_visual_ultimo_aliento / 0.12, 0.0, 1.0))
		var pulso_ua: float = 1.0 + 0.045 * sin(_tiempo_visual_ultimo_aliento * 16.0)
		var parpadeo_fin: float = 1.0
		if tiempo_ultimo_aliento_activo < 0.45:
			parpadeo_fin = 0.48 + 0.52 * absf(sin(_tiempo_visual_ultimo_aliento * 24.0))
		var radio_ua: float = 228.0 * entrada_ua * pulso_ua
		var rot_ua_ext: float = _tiempo_visual_ultimo_aliento * 1.15
		var rot_ua_int: float = -_tiempo_visual_ultimo_aliento * 1.65
		var oct_ua_ext := PackedVector2Array()
		var oct_ua_int := PackedVector2Array()
		for i: int in 9:
			var a1: float = rot_ua_ext + (TAU * float(i)) / 8.0
			var a2: float = rot_ua_int + (TAU * float(i)) / 8.0
			oct_ua_ext.append(centro_jugador + Vector2.RIGHT.rotated(a1) * radio_ua)
			oct_ua_int.append(centro_jugador + Vector2.RIGHT.rotated(a2) * (radio_ua * 0.76))

		var col_ua_relleno := Color(1.0, 0.84, 0.22, 0.24 * parpadeo_fin)
		var col_ua_borde := Color(1.0, 0.95, 0.50, 0.98 * parpadeo_fin)
		var col_ua_laton := Color(0.95, 0.72, 0.18, 0.88 * parpadeo_fin)
		var col_ua_tinta := Color(0.10, 0.06, 0.01, 0.68 * parpadeo_fin)

		canvas.draw_colored_polygon(oct_ua_ext.slice(0, 8), col_ua_relleno)
		canvas.draw_polyline(oct_ua_ext, col_ua_tinta, 21.0, aa)
		canvas.draw_polyline(oct_ua_ext, col_ua_borde, 14.0, aa)
		canvas.draw_polyline(oct_ua_int, col_ua_tinta, 12.0, aa)
		canvas.draw_polyline(oct_ua_int, col_ua_laton, 7.2, aa)

		for i: int in 8:
			canvas.draw_circle(oct_ua_ext[i], 8.5, Color(1.0, 0.98, 0.76, 0.96 * parpadeo_fin))

		# Destello inicial expansivo al activarse Último Aliento
		if _flash_ultimo_aliento > 0.0:
			var prog_ua: float = 1.0 - clampf(_flash_ultimo_aliento / 0.42, 0.0, 1.0)
			var fade_ua: float = 1.0 - prog_ua
			var radio_onda_ua: float = lerpf(radio_ua * 0.9, radio_ua * 1.9, prog_ua)
			canvas.draw_circle(centro_jugador, radio_ua * (1.04 + 0.16 * prog_ua), Color(1.0, 0.95, 0.62, 0.26 * fade_ua * fade_ua))
			canvas.draw_arc(centro_jugador, radio_onda_ua, 0.0, TAU, 32, Color(1.0, 0.90, 0.30, 0.92 * fade_ua), 16.0 * fade_ua + 4.0, aa)
			for r: int in 8:
				var ang_r: float = (TAU * float(r)) / 8.0 + prog_ua * 0.4
				var p0: Vector2 = centro_jugador + Vector2.RIGHT.rotated(ang_r) * (radio_ua * (0.7 + 0.4 * prog_ua))
				var p1: Vector2 = centro_jugador + Vector2.RIGHT.rotated(ang_r) * (radio_onda_ua + 44.0 * fade_ua)
				canvas.draw_line(p0, p1, Color(1.0, 0.96, 0.64, 0.9 * fade_ua), 7.5 * fade_ua + 2.0, aa)

	# Indicador de carga del Ataque Cargado (anillo de progreso durante los 2s y tres '!!!' rojos al estar listo)
	if _cargando_ataque and not _ataque_cargado_listo:
		var radio_chg: float = 134.0
		var pulso_chg: float = 0.85 + 0.15 * sin(_tiempo_visual_carga * 12.0)
		var col_prog: Color = Color(1.0, 0.62, 0.22, 0.94).lerp(Color(1.0, 0.20, 0.16, 0.98), _progreso_carga_ataque)
		canvas.draw_circle(centro_jugador, radio_chg * 0.78, Color(1.0, 0.28, 0.18, 0.10 * _progreso_carga_ataque * pulso_chg))
		canvas.draw_arc(centro_jugador, radio_chg, 0.0, TAU, 28, Color(0.12, 0.03, 0.03, 0.56), 11.0, aa)
		canvas.draw_arc(centro_jugador, radio_chg, -PI * 0.5, -PI * 0.5 + TAU * _progreso_carga_ataque, 28, col_prog, 8.5, aa)
		var ang_punta: float = -PI * 0.5 + TAU * _progreso_carga_ataque
		canvas.draw_circle(centro_jugador + Vector2.RIGHT.rotated(ang_punta) * radio_chg, 9.0, Color(1.0, 0.84, 0.62, 0.96))
	elif _ataque_cargado_listo:
		var pulso_listo: float = 0.5 + 0.5 * sin(_tiempo_carga_lista * 14.0)
		var radio_aura_chg: float = 136.0 + 7.0 * pulso_listo
		canvas.draw_circle(centro_jugador, radio_aura_chg * 0.82, Color(1.0, 0.18, 0.14, 0.13 + 0.07 * pulso_listo))
		canvas.draw_arc(centro_jugador, radio_aura_chg, 0.0, TAU, 28, Color(1.0, 0.22, 0.18, 0.72 + 0.24 * pulso_listo), 8.0, aa)

		if _flash_carga_lista > 0.0:
			var prog_fl: float = 1.0 - clampf(_flash_carga_lista / 0.32, 0.0, 1.0)
			var fade_fl: float = 1.0 - prog_fl
			var r_fl: float = lerpf(115.0, 240.0, prog_fl)
			canvas.draw_arc(centro_jugador, r_fl, 0.0, TAU, 28, Color(1.0, 0.32, 0.22, 0.90 * fade_fl), 13.0 * fade_fl + 3.0, aa)

		# Tres signos de exclamación rojos (!!!) proporcionales sobre la cabeza del jugador
		var entrada_excl: float = clampf(_tiempo_carga_lista / 0.14, 0.0, 1.0)
		var esc_excl: float = lerpf(0.55, 1.16, minf(entrada_excl * 1.25, 1.0)) if entrada_excl < 0.8 else lerpf(1.16, 1.0, (entrada_excl - 0.8) / 0.2)
		esc_excl *= (1.0 + 0.045 * sin(_tiempo_carga_lista * 12.0))
		var base_excl := Vector2(8.0, -162.0 + sin(_tiempo_carga_lista * 7.5) * 4.5)
		var offsets_x: Array[float] = [-46.0, 0.0, 46.0]
		var offsets_y: Array[float] = [8.0, 0.0, 8.0]
		var angulos: Array[float] = [-0.15, 0.0, 0.15]
		for k: int in 3:
			var pos_m: Vector2 = base_excl + Vector2(offsets_x[k] * esc_excl, offsets_y[k] * esc_excl)
			_dibujar_signo_exclamacion(canvas, pos_m, angulos[k], esc_excl, aa)

	if not bloqueando and _flash_parry <= 0.0:
		return

	var es_parry: bool = esta_en_ventana_parry() or _flash_parry > 0.0
	var en_flash: bool = _flash_parry > 0.0
	var prog_flash: float = 1.0 - clampf(_flash_parry / maxf(_flash_parry_duracion, 0.01), 0.0, 1.0)
	var escala_entrada: float = lerpf(0.74, 1.0, clampf(_tiempo_escudo / 0.085, 0.0, 1.0)) if bloqueando else 1.0
	var pulso: float = 1.0 + 0.04 * sin(_tiempo_escudo * 18.0)

	# Posicionado ligeramente hacia adelante y mucho más grande, por delante de Walter
	var centro := Vector2(mirando * 32.0, 6.0)
	var radio_base: float = (212.0 if es_parry else 188.0) * escala_entrada * pulso
	var ang_frente: float = 0.0 if mirando >= 0.0 else PI

	var fatigado: bool = _tiempo_fatiga_parry > 0.0 and not es_parry
	var col_relleno: Color = Color(0.55, 0.32, 0.24, 0.14) if fatigado else (Color(1.0, 0.86, 0.28, 0.24) if es_parry else Color(0.22, 0.86, 0.92, 0.16))
	var col_borde: Color = Color(0.72, 0.56, 0.44, 0.72) if fatigado else (Color(1.0, 0.95, 0.62, 0.96) if es_parry else Color(0.45, 0.96, 0.98, 0.88))
	var col_laton: Color = Color(0.52, 0.38, 0.30, 0.55) if fatigado else (Color(0.84, 0.68, 0.30, 0.85) if es_parry else Color(0.32, 0.70, 0.66, 0.78))
	var col_tinta := Color(0.03, 0.07, 0.08, 0.62)
	var grosor: float = 14.0 if es_parry else 9.5

	# 1. Cúpula octogonal translúcida con doble anillo contrarrotante
	var rot_ext: float = _tiempo_escudo * (1.25 if es_parry else 0.55) * mirando
	var rot_int: float = -_tiempo_escudo * (1.8 if es_parry else 0.8) * mirando
	var oct_ext := PackedVector2Array()
	var oct_int := PackedVector2Array()
	for i: int in 9:
		var a1: float = rot_ext + (TAU * float(i)) / 8.0
		var a2: float = rot_int + (TAU * float(i)) / 8.0
		oct_ext.append(centro + Vector2.RIGHT.rotated(a1) * radio_base)
		oct_int.append(centro + Vector2.RIGHT.rotated(a2) * (radio_base * 0.78))

	canvas.draw_colored_polygon(oct_ext.slice(0, 8), col_relleno)
	canvas.draw_polyline(oct_ext, col_tinta, grosor + 6.0, aa)
	canvas.draw_polyline(oct_ext, col_borde, grosor, aa)
	canvas.draw_polyline(oct_int, Color(col_laton.r, col_laton.g, col_laton.b, col_laton.a * 0.7), grosor * 0.48, aa)

	# Remaches/runas en los vértices del escudo
	for i: int in 8:
		var p_vert: Vector2 = oct_ext[i]
		canvas.draw_circle(p_vert, 7.5 if es_parry else 5.5, col_borde)

	# 2. Cresta frontal deflectora reforzada hacia donde mira Walter
	var radio_cresta: float = radio_base + 24.0
	var span: float = 1.22 if es_parry else 1.05
	canvas.draw_arc(centro, radio_cresta, ang_frente - span, ang_frente + span, 22, col_tinta, grosor * 1.65, aa)
	canvas.draw_arc(centro, radio_cresta, ang_frente - span, ang_frente + span, 22, col_borde, grosor * 1.15, aa)
	canvas.draw_arc(centro, radio_cresta + 16.0, ang_frente - span * 0.72, ang_frente + span * 0.72, 16, Color(1.0, 0.99, 0.86, 0.85 if es_parry else 0.55), grosor * 0.52, aa)

	# Destellos frontales en la cresta del parry
	if es_parry:
		for k: int in [-1, 0, 1]:
			var ang_d: float = ang_frente + float(k) * 0.52
			var p_in: Vector2 = centro + Vector2.RIGHT.rotated(ang_d) * (radio_cresta - 14.0)
			var p_out: Vector2 = centro + Vector2.RIGHT.rotated(ang_d) * (radio_cresta + 32.0)
			canvas.draw_line(p_in, p_out, Color(1.0, 0.98, 0.80, 0.92), 6.0, aa)

	# 3. Onda expansiva y rayos de impacto al lograr un PARRY perfecto
	if en_flash:
		var fade: float = 1.0 - prog_flash
		var radio_onda: float = lerpf(radio_base * 0.92, radio_base * 1.95, prog_flash)
		var col_onda_ext := Color(1.0, 0.92, 0.35, 0.92 * fade)
		var col_onda_int := Color(0.35, 1.0, 0.95, 0.85 * fade)
		canvas.draw_circle(centro, radio_base * (1.05 + 0.15 * prog_flash), Color(1.0, 0.98, 0.82, 0.28 * fade * fade))
		canvas.draw_arc(centro, radio_onda, 0.0, TAU, 28, col_onda_ext, 18.0 * fade + 4.0, aa)
		canvas.draw_arc(centro, radio_onda * 0.84, 0.0, TAU, 24, col_onda_int, 10.0 * fade + 2.0, aa)
		for r: int in 8:
			var ang_r: float = (TAU * float(r)) / 8.0 + prog_flash * 0.35
			var r0: float = radio_base * (0.65 + 0.45 * prog_flash)
			var r1: float = radio_onda + 48.0 * fade
			var p0: Vector2 = centro + Vector2.RIGHT.rotated(ang_r) * r0
			var p1: Vector2 = centro + Vector2.RIGHT.rotated(ang_r) * r1
			canvas.draw_line(p0, p1, Color(1.0, 0.97, 0.72, 0.9 * fade), 8.0 * fade + 2.0, aa)

func _dibujar_signo_exclamacion(canvas: Node2D, pos: Vector2, angulo: float, escala: float, aa: bool) -> void:
	var col_glow := Color(1.0, 0.14, 0.12, 0.26)
	var col_borde := Color(0.18, 0.01, 0.02, 0.96)
	var col_rojo := Color(1.0, 0.16, 0.14, 1.0)
	var col_brillo := Color(1.0, 0.68, 0.56, 0.85)

	# Halo suave detrás de cada signo para legibilidad instantánea
	canvas.draw_circle(pos + Vector2(0.0, -4.0).rotated(angulo) * escala, 26.0 * escala, col_glow)

	# Barra superior estilizada (más ancha arriba, más fina abajo)
	var pts_borde := PackedVector2Array([
		pos + Vector2(-10.5, -33.0).rotated(angulo) * escala,
		pos + Vector2(10.5, -33.0).rotated(angulo) * escala,
		pos + Vector2(7.0, 12.0).rotated(angulo) * escala,
		pos + Vector2(-7.0, 12.0).rotated(angulo) * escala,
	])
	var pts_rojo := PackedVector2Array([
		pos + Vector2(-7.5, -29.5).rotated(angulo) * escala,
		pos + Vector2(7.5, -29.5).rotated(angulo) * escala,
		pos + Vector2(4.4, 9.0).rotated(angulo) * escala,
		pos + Vector2(-4.4, 9.0).rotated(angulo) * escala,
	])
	canvas.draw_colored_polygon(pts_borde, col_borde)
	canvas.draw_colored_polygon(pts_rojo, col_rojo)
	canvas.draw_line(
		pos + Vector2(-1.8, -24.0).rotated(angulo) * escala,
		pos + Vector2(-1.0, 4.0).rotated(angulo) * escala,
		col_brillo,
		2.8 * escala,
		aa
	)

	# Punto inferior del signo de exclamación
	var centro_punto: Vector2 = pos + Vector2(0.0, 23.0).rotated(angulo) * escala
	canvas.draw_circle(centro_punto, 9.6 * escala, col_borde)
	canvas.draw_circle(centro_punto, 6.8 * escala, col_rojo)
	canvas.draw_circle(centro_punto + Vector2(-1.8, -1.8).rotated(angulo) * escala, 2.2 * escala, col_brillo)

func _actualizar_carga_ataque(delta: float, solo_progreso: bool) -> void:
	var solo_tactil: bool = _usar_solo_botones_tactiles()
	var sobre_ui: bool = not solo_tactil and get_viewport().gui_get_hovered_control() != null
	var atacar_inicio: bool = Input.is_action_just_pressed("atacar_tactil") \
			or (not solo_tactil and not sobre_ui and Input.is_action_just_pressed("atacar"))
	var atacar_mantenido: bool = Input.is_action_pressed("atacar_tactil") \
			or (not solo_tactil and Input.is_action_pressed("atacar"))

	if atacar_inicio:
		if not solo_progreso and not bloqueando:
			atacar()
		_manteniendo_ataque = true
		_tiempo_manteniendo_ataque = 0.0
		_cargando_ataque = false
		_progreso_carga_ataque = 0.0
		_ataque_cargado_listo = false
		_tiempo_visual_carga = 0.0
		_tiempo_carga_lista = 0.0
		_flash_carga_lista = 0.0
		return

	if not _manteniendo_ataque:
		return

	if bloqueando or tiempo_retroceso > 0.0 or muerto:
		_cancelar_carga_ataque()
		return

	if atacar_mantenido:
		_tiempo_manteniendo_ataque += delta
		if _tiempo_manteniendo_ataque >= tiempo_inicio_carga:
			_cargando_ataque = true
			_tiempo_visual_carga += delta
			var dur_efectiva: float = maxf(tiempo_carga_ataque - tiempo_inicio_carga, 0.05)
			_progreso_carga_ataque = clampf((_tiempo_manteniendo_ataque - tiempo_inicio_carga) / dur_efectiva, 0.0, 1.0)
			if not _ataque_cargado_listo and _tiempo_manteniendo_ataque >= tiempo_carga_ataque:
				_ataque_cargado_listo = true
				_tiempo_carga_lista = 0.0
				_flash_carga_lista = 0.32
				AudioManager.reproducir_sfx("curar", 0.5, 0.08)
				AudioManager.reproducir_sfx("click_menu", 1.5, 0.06)
				sacudir_camara(38.0, 0.12)
			elif _ataque_cargado_listo:
				_tiempo_carga_lista += delta
				if _flash_carga_lista > 0.0:
					_flash_carga_lista = maxf(_flash_carga_lista - delta, 0.0)
			_redibujar_efectos_frente()
	else:
		if _ataque_cargado_listo and not solo_progreso:
			_manteniendo_ataque = false
			_cargando_ataque = false
			_ataque_cargado_listo = false
			_progreso_carga_ataque = 0.0
			_tiempo_manteniendo_ataque = 0.0
			_flash_carga_lista = 0.0
			_redibujar_efectos_frente()
			atacar_cargado()
		elif not _ataque_cargado_listo:
			_cancelar_carga_ataque()

func _cancelar_carga_ataque() -> void:
	var habia_visual: bool = _cargando_ataque or _ataque_cargado_listo or _flash_carga_lista > 0.0
	_manteniendo_ataque = false
	_tiempo_manteniendo_ataque = 0.0
	_cargando_ataque = false
	_progreso_carga_ataque = 0.0
	_ataque_cargado_listo = false
	_tiempo_visual_carga = 0.0
	_tiempo_carga_lista = 0.0
	_flash_carga_lista = 0.0
	if habia_visual:
		_redibujar_efectos_frente()

func atacar() -> void:
	if tiempo_recarga_ataque > 0.0:
		return
	var dir: Vector2 = _obtener_direccion_ataque()
	_ejecutar_ataque(dir, false)

func atacar_cargado() -> void:
	tiempo_recarga_ataque = 0.0
	var dir: Vector2 = _obtener_direccion_ataque()
	_ejecutar_ataque(dir, true)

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

func _orientar_zona_ataque(dir_8: Vector2, es_cargado: bool = false) -> void:
	if zona_ataque == null:
		return
	# Siempre escala positiva en la hitbox para evitar problemas de colisión en 8 ángulos
	var esc_mult: float = multiplicador_escala_ataque_cargado if es_cargado else 1.0
	zona_ataque.scale = Vector2.ONE * esc_mult
	zona_ataque.rotation = dir_8.angle()
	if slash_visual:
		slash_visual.flip_v = dir_8.x < -0.05
		slash_visual.scale = _slash_scale_base * esc_mult
		slash_visual.modulate = Color(1.55, 0.42, 0.30, 1.0) if es_cargado else _slash_modulate_base

func _ejecutar_ataque(dir: Vector2, es_cargado: bool = false) -> void:
	if not es_cargado and tiempo_recarga_ataque > 0.0:
		return
	if bloqueando:
		terminar_bloqueo()

	_ataque_actual_es_cargado = es_cargado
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
		_orientar_zona_ataque(dir_8, es_cargado)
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
	if es_cargado:
		AudioManager.reproducir_sfx("ataque_jugador", 2.0, 0.04)
		AudioManager.reproducir_sfx("dash", -4.0, 0.06)
		sacudir_camara(70.0, 0.16)
	else:
		AudioManager.reproducir_sfx("ataque_jugador", -2.0, 0.1)

	var dur_zona: float = duracion_zona_ataque * (1.25 if es_cargado else 1.0)
	await get_tree().create_timer(dur_zona).timeout
	if is_inside_tree() and mi_id == id_ataque:
		_desactivar_zona_ataque()

	var restante: float = maxf(0.42 - dur_zona, 0.0)
	if restante > 0.0:
		await get_tree().create_timer(restante).timeout
	if is_inside_tree() and mi_id == id_ataque:
		atacando = false

func _desactivar_zona_ataque() -> void:
	_ataque_actual_es_cargado = false
	if colision_ataque:
		colision_ataque.set_deferred("disabled", true)
	if zona_ataque:
		zona_ataque.set_deferred("monitoring", false)
		zona_ataque.scale = Vector2.ONE
	if slash_visual and not slash_visual.is_playing():
		slash_visual.visible = false
		slash_visual.scale = _slash_scale_base
		slash_visual.modulate = _slash_modulate_base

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
		var es_cargado: bool = _ataque_actual_es_cargado
		var dano_final: float = dano_ataque * (multiplicador_dano_cargado if es_cargado else 1.0)
		var rebotado_por_armadura: bool = objetivo.has_method("esta_invulnerable_armadura") and bool(objetivo.esta_invulnerable_armadura())
		if es_cargado and objetivo.has_method("recibir_ataque_cargado"):
			objetivo.recibir_ataque_cargado(dano_final)
			if rebotado_por_armadura:
				# El ataque cargado rompe la barrera del jefe de un solo golpe
				_recoil_aplicado_ataque = true
				recuperar_bilis(ganancia_bilis_por_golpe * 1.8)
				sacudir_camara(160.0, 0.30)
				return
		else:
			objetivo.recibir_danio(dano_final)
			if rebotado_por_armadura:
				_recoil_aplicado_ataque = true
				return

		# Knockback direccional al enemigo golpeado
		var mult_kb: float = 1.45 if es_cargado else 1.0
		var impulso_enemigo: Vector2 = direccion_ataque_actual * (fuerza_knockback_enemigo * mult_kb)
		if absf(direccion_ataque_actual.y) < 0.2:
			impulso_enemigo.y = -210.0 if es_cargado else -170.0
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
				velocity.x = -direccion_ataque_actual.x * fuerza_recoil_golpe * (1.2 if es_cargado else 1.0)

		recuperar_bilis(ganancia_bilis_por_golpe * (1.5 if es_cargado else 1.0))
		sacudir_camara(115.0 if es_cargado else 50.0, 0.20 if es_cargado else 0.12)
		var punto_fx: Vector2 = global_position + direccion_ataque_actual * 180.0
		if objetivo is Node2D:
			punto_fx = global_position.lerp((objetivo as Node2D).global_position, 0.55)
		if es_cargado:
			var palabras_c: Array[String] = ["¡CRASH!", "¡CARGADO!", "¡BRUTAL!"]
			EfectoImpacto.lanzar(self, punto_fx, palabras_c[randi() % palabras_c.size()], Color(1.0, 0.28, 0.20), 1.85, Color(1.0, 0.90, 0.32))
		else:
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
	_redibujar_efectos_frente()
	if _tiempo_recargando_tanque >= tiempo_recarga_tanque:
		_completar_recarga_tanque()

func puede_recargar_tanque() -> bool:
	return not muerto \
			and salud_actual >= salud_maxima \
			and tanques_reserva < tanques_maximos \
			and bilis_actual >= costo_recuperar_tanque

func progreso_recarga_tanque() -> float:
	if _tiempo_recargando_tanque <= 0.0:
		return 0.0
	return clampf(_tiempo_recargando_tanque / maxf(tiempo_recarga_tanque, 0.01), 0.0, 1.0)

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
	_redibujar_efectos_frente()

func _cancelar_recarga_tanque() -> void:
	if _tiempo_recargando_tanque > 0.0:
		_tiempo_recargando_tanque = 0.0
		_redibujar_efectos_frente()

func _on_evento_save_actualizado(id_evento: String, _valor: Variant) -> void:
	if id_evento == EVENTO_TESORO_OBTENIDO or id_evento == EVENTO_TESORO_EQUIPADO:
		sincronizar_tesoros_desde_guardado()

func sincronizar_tesoros_desde_guardado() -> void:
	if SaveManager == null:
		return
	ultimo_aliento_obtenido = SaveManager.evento_completado(EVENTO_TESORO_OBTENIDO)
	ultimo_aliento_equipado = ultimo_aliento_obtenido and SaveManager.evento_completado(EVENTO_TESORO_EQUIPADO)
	ultimo_aliento_cambiado.emit()

func alternar_equipar_ultimo_aliento() -> bool:
	if not ultimo_aliento_obtenido:
		return false
	ultimo_aliento_equipado = not ultimo_aliento_equipado
	if SaveManager:
		SaveManager.marcar_evento(EVENTO_TESORO_EQUIPADO, ultimo_aliento_equipado)
	ultimo_aliento_cambiado.emit()
	return ultimo_aliento_equipado

func esta_inmune_ultimo_aliento() -> bool:
	return tiempo_ultimo_aliento_activo > 0.0

func _activar_ultimo_aliento() -> void:
	tiempo_ultimo_aliento_activo = duracion_ultimo_aliento
	_tiempo_visual_ultimo_aliento = 0.0
	_flash_ultimo_aliento = 0.42
	_cooldown_sfx_ultimo_aliento = 0.25
	AudioManager.reproducir_sfx("curar", 1.5, 0.04)
	AudioManager.reproducir_sfx("ataque_jugador", 0.5, 0.08)
	sacudir_camara(110.0, 0.22)
	EfectoImpacto.lanzar(self, global_position + Vector2(0.0, -135.0), "¡ÚLTIMO ALIENTO!", Color(1.0, 0.92, 0.32), 1.9, Color(1.0, 0.72, 0.18))
	_redibujar_efectos_frente()
	ultimo_aliento_cambiado.emit()

# origen: posición de lo que hizo daño (para saber hacia dónde empujar)
func recibir_danio(cantidad: float, origen: Vector2 = Vector2.INF) -> void:
	if invulnerable or tiempo_ultimo_aliento_activo > 0.0 or muerto:
		if tiempo_ultimo_aliento_activo > 0.0 and not muerto and _cooldown_sfx_ultimo_aliento <= 0.0:
			_cooldown_sfx_ultimo_aliento = 0.25
			AudioManager.reproducir_sfx("click_menu", -2.0, 0.12)
			EfectoImpacto.lanzar(self, global_position + Vector2(0.0, -90.0), "INMUNE", Color(1.0, 0.94, 0.42), 1.25, Color(1.0, 0.78, 0.18))
		return

	# Parry perfecto: 0 daño, reflejo/contraataque, +bilis y recarga aérea
	if esta_en_ventana_parry():
		_ejecutar_parry_exitoso(origen, true)
		return

	var fue_bloqueado: bool = bloqueando
	var cantidad_final: float = cantidad
	if fue_bloqueado:
		var red_bloqueo: float = 0.30 if _tiempo_fatiga_parry > 0.0 else reduccion_dano_bloqueo
		cantidad_final = maxf(cantidad * (1.0 - red_bloqueo), 1.0)
		AudioManager.reproducir_sfx("click_menu", 0.0, 0.08)
	else:
		AudioManager.reproducir_sfx("danio_jugador", -1.0, 0.08)

	var tanques_antes: int = tanques_reserva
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

	var activar_ultimo_aliento: bool = tanque_roto \
			and tanques_antes == 2 \
			and tanques_reserva == 1 \
			and ultimo_aliento_equipado \
			and tiempo_ultimo_aliento_activo <= 0.0 \
			and tiempo_cooldown_ultimo_aliento <= 0.0
	if activar_ultimo_aliento:
		_activar_ultimo_aliento()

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
	_cancelar_carga_ataque()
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

	if not activar_ultimo_aliento:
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
	tiempo_ultimo_aliento_activo = 0.0
	_flash_ultimo_aliento = 0.0
	_redibujar_efectos_frente()
	tiempo_retroceso = 0.0
	velocity = Vector2.ZERO
	if esta_haciendo_dash:
		terminar_dash()
	if bloqueando:
		terminar_bloqueo()
	_cancelar_recarga_tanque()
	_cancelar_carga_ataque()
	if gancho:
		gancho.soltar()
	atacando = false
	_desactivar_zona_ataque()

	if pantalla_muerte_scene == null:
		get_tree().reload_current_scene()
		return

	var pantalla: Node = pantalla_muerte_scene.instantiate()
	var destino: Node = get_tree().current_scene if get_tree().current_scene != null else get_tree().root
	destino.add_child.call_deferred(pantalla)
