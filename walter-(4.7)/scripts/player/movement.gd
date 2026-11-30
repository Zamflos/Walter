extends Node
class_name PlayerMovement

@export_group("Movimiento")
@export var velocidad_movimiento: float = 1200.0
@export var multiplicador_aire: float = 1.25

@export_group("Salto")
@export var altura_salto: float = 420.0
@export var tiempo_subida: float = 0.34
@export var tiempo_caida: float = 0.28
@export var caida_maxima: float = 3500.0
@export_range(0.0, 1.0) var corte_salto: float = 0.25
@export var tiempo_coyote: float = 0.1
@export var tiempo_buffer_salto: float = 0.12

@export_group("Doble Salto")
@export var doble_salto_activo: bool = true
@export var altura_doble_salto: float = 420.0

@export_group("Pared")
@export var pared_activa: bool = true
@export var velocidad_deslizar_pared: float = 300.0
@export var impulso_salto_pared: float = 1800.0
@export var bloqueo_control_salto_pared: float = 0.12

@export_group("Dash")
@export var rapidez_dash: float = 3500.0
@export var tiempo_dash: float = 0.16
@export var recarga_dash: float = 0.4

@export_group("Gancho / Impulso")
@export var rapidez_gancho: float = 2500.0
@export var distancia_llegada_gancho: float = 90.0
@export_range(0.0, 1.5) var impulso_al_soltar: float = 1.0
@export var duracion_impulso: float = 0.4
@export var control_en_impulso: float = 7000.0

@export_group("Columpio")
@export var gravedad_columpio: float = 3000.0
@export var fuerza_columpio: float = 2000.0
@export var velocidad_max_columpio: float = 2200.0
@export var jalon_inicial: float = 3000.0
@export var rapidez_jalon_inicial: float = 2500.0
@export var largo_minimo_columpio: float = 300.0
@export var rapidez_ajuste_cuerda: float = 1200.0

# Estado público (lo lee el jugador principal y la animación)
var esta_haciendo_dash: bool = false
var en_pared: bool = false
var direccion_horizontal: float = 0.0
var mirando: float = 1.0

# Estado interno
var vel_salto: float
var vel_doble_salto: float
var grav_subida: float
var grav_caida: float

var contador_coyote: float = 0.0
var contador_buffer: float = 0.0
var saltos_extra: int = 0
var dash_aereo_disponible: bool = true
var tiempo_dash_restante: float = 0.0
var tiempo_recarga_dash: float = 0.0
var tiempo_bloqueo_control: float = 0.0
var tiempo_impulso: float = 0.0
var tiempo_atascado: float = 0.0

var direccion_dash: Vector2 = Vector2.RIGHT
var lado_pared: float = 0.0

# Gancho / columpio
var jalon_pendiente: float = 0.0
var largo_cuerda: float = 0.0
var modo_columpio: bool = false
var enganche_iniciado: bool = false

@onready var cuerpo: CharacterBody2D = get_parent() as CharacterBody2D

func _ready() -> void:
	calcular_salto()
	recargar_habilidades_aereas()

func calcular_salto() -> void:
	grav_subida = 2.0 * altura_salto / (tiempo_subida * tiempo_subida)
	grav_caida = 2.0 * altura_salto / (tiempo_caida * tiempo_caida)
	vel_salto = -2.0 * altura_salto / tiempo_subida
	vel_doble_salto = -sqrt(2.0 * grav_subida * altura_doble_salto)

# ============================================================
# Llamadas principales (desde jugador.gd)
# ============================================================

func procesar_movimiento_normal(delta: float) -> void:
	if tiempo_recarga_dash > 0.0:
		tiempo_recarga_dash -= delta

	direccion_horizontal = Input.get_axis("mover_izquierda", "mover_derecha")

	# Gravedad / suelo
	if cuerpo.is_on_floor():
		contador_coyote = tiempo_coyote
		recargar_habilidades_aereas()
		tiempo_impulso = 0.0
	else:
		contador_coyote -= delta
		var g: float = grav_subida if cuerpo.velocity.y < 0.0 else grav_caida
		cuerpo.velocity.y = min(cuerpo.velocity.y + g * delta, caida_maxima)

	# Pared
	if en_pared:
		if direccion_horizontal != 0.0 and signf(direccion_horizontal) == lado_pared:
			en_pared = false
		else:
			cuerpo.velocity.y = min(cuerpo.velocity.y, velocidad_deslizar_pared)
			cuerpo.velocity.x = -lado_pared * 50.0
			mirando = lado_pared

	# Salto (buffer + coyote + doble + pared)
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

	# Variable jump
	if salto_soltado() and cuerpo.velocity.y < 0.0:
		cuerpo.velocity.y *= corte_salto

	# Movimiento horizontal
	if tiempo_bloqueo_control > 0.0:
		tiempo_bloqueo_control -= delta
	elif not en_pared:
		var rapidez: float = velocidad_movimiento
		if not cuerpo.is_on_floor():
			rapidez *= multiplicador_aire
		var objetivo: float = direccion_horizontal * rapidez

		if tiempo_impulso > 0.0:
			tiempo_impulso -= delta
			cuerpo.velocity.x = move_toward(cuerpo.velocity.x, objetivo, control_en_impulso * delta)
		else:
			cuerpo.velocity.x = objetivo

		if direccion_horizontal != 0.0:
			mirando = signf(direccion_horizontal)

	cuerpo.move_and_slide()
	actualizar_pared(direccion_horizontal)

func procesar_dash(delta: float) -> void:
	tiempo_dash_restante -= delta
	cuerpo.velocity = direccion_dash * rapidez_dash
	cuerpo.move_and_slide()

	var choco: bool = (cuerpo.is_on_wall() and absf(direccion_dash.x) > 0.7) \
		or (cuerpo.is_on_ceiling() and direccion_dash.y < -0.7) \
		or (cuerpo.is_on_floor() and direccion_dash.y > 0.7)

	if tiempo_dash_restante <= 0.0 or choco:
		terminar_dash()

func procesar_gancho(delta: float, gancho: Node) -> void:
	en_pared = false
	var hacia: Vector2 = gancho.punto_enganche - cuerpo.global_position

	if not enganche_iniciado:
		enganche_iniciado = true
		modo_columpio = Input.is_action_pressed("gancho")
		largo_cuerda = hacia.length()
		jalon_pendiente = jalon_inicial

	# Cancelar con salto o dash
	if Input.is_action_just_pressed("saltar"):
		soltar_gancho(gancho)
		saltar(vel_salto * 0.8)
		return
	if Input.is_action_just_pressed("dash") and tiempo_recarga_dash <= 0.0:
		soltar_gancho(gancho)
		intentar_dash()
		return

	if modo_columpio:
		if not Input.is_action_pressed("gancho"):
			soltar_gancho(gancho)
			return
		columpiarse(delta, gancho)
		return

	# Jalón directo
	if hacia.length() <= distancia_llegada_gancho:
		soltar_gancho(gancho)
		return

	cuerpo.velocity = hacia.normalized() * rapidez_gancho
	if cuerpo.velocity.x != 0.0:
		mirando = signf(cuerpo.velocity.x)

	var antes: Vector2 = cuerpo.global_position
	cuerpo.move_and_slide()

	if cuerpo.global_position.distance_to(antes) < rapidez_gancho * delta * 0.2:
		tiempo_atascado += delta
		if tiempo_atascado > 0.08:
			soltar_gancho(gancho)
	else:
		tiempo_atascado = 0.0

# ============================================================
# Acciones públicas
# ============================================================

func intentar_dash() -> void:
	if tiempo_recarga_dash > 0.0:
		return
	if not (cuerpo.is_on_floor() or en_pared or dash_aereo_disponible):
		return

	var dir: Vector2 = Input.get_vector("mover_izquierda", "mover_derecha", "mover_arriba", "mover_abajo")

	if en_pared:
		if dir.x == 0.0 or signf(dir.x) == -lado_pared:
			dir.x = lado_pared
		en_pared = false

	if dir == Vector2.ZERO:
		dir = Vector2(mirando, 0.0)

	if cuerpo.is_on_floor() and dir.y > 0.0:
		dir.y = 0.0
		if dir.x == 0.0:
			dir.x = mirando

	direccion_dash = dir.normalized()
	if direccion_dash.x != 0.0:
		mirando = signf(direccion_dash.x)

	esta_haciendo_dash = true
	tiempo_dash_restante = tiempo_dash
	if not cuerpo.is_on_floor():
		dash_aereo_disponible = false

	cuerpo.modulate = Color(0.6, 1.2, 1.5)

func terminar_dash() -> void:
	esta_haciendo_dash = false
	tiempo_recarga_dash = recarga_dash
	cuerpo.velocity *= 0.25
	cuerpo.modulate = Color(1, 1, 1)

# ============================================================
# Funciones internas
# ============================================================

func saltar(fuerza: float) -> void:
	cuerpo.velocity.y = fuerza
	contador_buffer = 0.0
	contador_coyote = 0.0

func salto_pared() -> void:
	en_pared = false
	cuerpo.velocity.y = vel_salto * 0.9
	var dir: float = Input.get_axis("mover_izquierda", "mover_derecha")

	if dir != 0.0 and signf(dir) == lado_pared:
		cuerpo.velocity.x = lado_pared * impulso_salto_pared
		mirando = lado_pared
		tiempo_bloqueo_control = bloqueo_control_salto_pared
	elif dir != 0.0:
		cuerpo.velocity.x = 0.0
		mirando = -lado_pared
		tiempo_bloqueo_control = 0.0
	else:
		cuerpo.velocity.x = lado_pared * impulso_salto_pared * 0.3
		mirando = lado_pared
		tiempo_bloqueo_control = 0.06

	contador_buffer = 0.0
	contador_coyote = 0.0

func actualizar_pared(dir: float) -> void:
	if not pared_activa or cuerpo.is_on_floor() or not cuerpo.is_on_wall():
		en_pared = false
		return

	if en_pared:
		return

	var normal_x: float = signf(cuerpo.get_wall_normal().x)
	var presiona_hacia_pared: bool = dir != 0.0 and signf(dir) == -normal_x
	if presiona_hacia_pared and cuerpo.velocity.y >= 0.0:
		en_pared = true
		lado_pared = normal_x
		tiempo_bloqueo_control = 0.0
		recargar_habilidades_aereas()

func columpiarse(delta: float, gancho: Node) -> void:
	var ancla: Vector2 = gancho.punto_enganche

	cuerpo.velocity.y += gravedad_columpio * delta

	var empuje: float = Input.get_axis("mover_izquierda", "mover_derecha")
	cuerpo.velocity.x += empuje * fuerza_columpio * delta
	cuerpo.velocity = cuerpo.velocity.limit_length(velocidad_max_columpio)

	var ajuste: float = Input.get_axis("mover_arriba", "mover_abajo")
	var recoger: float = 0.0
	if jalon_pendiente > 0.0:
		recoger = minf(rapidez_jalon_inicial * delta, jalon_pendiente)
		recoger = minf(recoger, maxf(largo_cuerda - largo_minimo_columpio, 0.0))
		jalon_pendiente -= recoger
		if recoger <= 0.0:
			jalon_pendiente = 0.0

	largo_cuerda += ajuste * rapidez_ajuste_cuerda * delta - recoger
	largo_cuerda = clampf(largo_cuerda, distancia_llegada_gancho, gancho.alcance_maximo)

	cuerpo.move_and_slide()

	var desde_ancla: Vector2 = cuerpo.global_position - ancla
	var distancia: float = desde_ancla.length()
	if distancia > largo_cuerda and distancia > 0.0:
		var normal: Vector2 = desde_ancla / distancia
		cuerpo.move_and_collide(ancla + normal * largo_cuerda - cuerpo.global_position)
		var hacia_afuera: float = cuerpo.velocity.dot(normal)
		if hacia_afuera > 0.0:
			cuerpo.velocity -= normal * hacia_afuera

	if absf(cuerpo.velocity.x) > 50.0:
		mirando = signf(cuerpo.velocity.x)

func soltar_gancho(gancho: Node) -> void:
	enganche_iniciado = false
	gancho.soltar()
	cuerpo.velocity *= impulso_al_soltar
	tiempo_impulso = duracion_impulso
	tiempo_atascado = 0.0
	recargar_habilidades_aereas()

func recargar_habilidades_aereas() -> void:
	dash_aereo_disponible = true
	saltos_extra = 1 if doble_salto_activo else 0

func salto_presionado() -> bool:
	return Input.is_action_just_pressed("saltar") or Input.is_action_just_pressed("saltar_alterno")

func salto_soltado() -> bool:
	var solto: bool = Input.is_action_just_released("saltar") or Input.is_action_just_released("saltar_alterno")
	var sigue: bool = Input.is_action_pressed("saltar") or Input.is_action_pressed("saltar_alterno")
	return solto and not sigue