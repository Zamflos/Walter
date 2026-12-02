extends CharacterBody2D

# Monigote de práctica de madera estático e inmortal para practicar Ataque y Parry.
# Dispara estacas de madera constantemente cuando el jugador está en el área de combate del tutorial.

enum Estado { ESPERA, CARGANDO, RETROCESO }

@export var salud_maxima: float = 999999.0
@export var inmortal: bool = true
@export var dano_estaca: float = 12.0
@export var rapidez_estaca: float = 780.0
@export var cadencia_disparo: float = 2.0
@export var tiempo_carga: float = 0.48
@export var distancia_practica: float = 2200.0
@export var direccion_disparo: float = -1.0
@export var estaca_scene: PackedScene = preload("res://scenes/enemies/EstacaMadera.tscn")

@onready var sprite: Sprite2D = $Sprite2D
@onready var punto_disparo: Marker2D = $PuntoDisparo
@onready var visibilidad: VisibleOnScreenNotifier2D = $VisibleOnScreenNotifier2D

var salud_actual: float = 999999.0
var jugador: Node2D = null
var estado: Estado = Estado.ESPERA
var tiempo_estado: float = 0.0
var tiempo_entre_disparos: float = 1.0
var _en_pantalla: bool = true
var _tam_sq: float = 0.0
var _tambaleo_amp: float = 0.0
var _tambaleo_fase: float = 0.0
var _flash_golpe: float = 0.0
var _escala_base: Vector2 = Vector2.ONE

func _ready() -> void:
	add_to_group("enemigos")
	salud_actual = salud_maxima
	_tam_sq = distancia_practica * distancia_practica
	if sprite:
		_escala_base = sprite.scale
		sprite.flip_h = direccion_disparo > 0.0
	if punto_disparo:
		punto_disparo.position.x = absf(punto_disparo.position.x) * signf(direccion_disparo)

	if visibilidad:
		visibilidad.screen_entered.connect(_al_entrar_pantalla)
		visibilidad.screen_exited.connect(_al_salir_pantalla)
		if not visibilidad.is_on_screen():
			_al_salir_pantalla()

func _al_entrar_pantalla() -> void:
	_en_pantalla = true
	set_physics_process(true)
	if sprite:
		sprite.visible = true
	queue_redraw()

func _al_salir_pantalla() -> void:
	_en_pantalla = false
	set_physics_process(false)
	if sprite:
		sprite.visible = false

func _physics_process(delta: float) -> void:
	if not is_instance_valid(jugador):
		jugador = get_tree().get_first_node_in_group("jugadores")

	velocity = Vector2.ZERO
	tiempo_estado += delta

	# Oscilación elástica de madera al recibir golpes o estacas devueltas
	if _tambaleo_amp > 0.001:
		_tambaleo_fase += delta * 26.0
		_tambaleo_amp = maxf(_tambaleo_amp - delta * 0.55, 0.0)
		if sprite:
			sprite.rotation = sin(_tambaleo_fase) * _tambaleo_amp
	elif sprite and absf(sprite.rotation) > 0.001:
		sprite.rotation = 0.0

	if _flash_golpe > 0.0:
		_flash_golpe = maxf(_flash_golpe - delta, 0.0)
		if _flash_golpe <= 0.0 and sprite and estado != Estado.CARGANDO:
			sprite.modulate = Color.WHITE

	var jugador_en_zona: bool = false
	if jugador != null:
		var delta_j: Vector2 = jugador.global_position - global_position
		# Solo dispara si el jugador está en el lado hacia donde apunta el monigote y dentro del rango
		var lado_correcto: bool = (delta_j.x * signf(direccion_disparo)) >= -160.0
		if lado_correcto and delta_j.length_squared() <= _tam_sq:
			jugador_en_zona = true

	match estado:
		Estado.ESPERA:
			if jugador_en_zona:
				tiempo_entre_disparos -= delta
				if tiempo_entre_disparos <= 0.0:
					_cambiar_estado(Estado.CARGANDO)
			else:
				tiempo_entre_disparos = minf(tiempo_entre_disparos, 0.85)

		Estado.CARGANDO:
			var t: float = clampf(tiempo_estado / maxf(tiempo_carga, 0.05), 0.0, 1.0)
			if sprite and _flash_golpe <= 0.0:
				sprite.scale = Vector2(_escala_base.x * lerpf(1.0, 1.08, t), _escala_base.y * lerpf(1.0, 0.94, t))
				sprite.modulate = Color.WHITE.lerp(Color(1.35, 1.22, 0.85, 1.0), t)
			queue_redraw()
			if tiempo_estado >= tiempo_carga:
				_disparar_estaca()
				tiempo_entre_disparos = cadencia_disparo
				_cambiar_estado(Estado.RETROCESO)

		Estado.RETROCESO:
			var t_r: float = clampf(tiempo_estado / 0.22, 0.0, 1.0)
			if sprite:
				sprite.scale = Vector2(_escala_base.x * lerpf(0.92, 1.0, t_r), _escala_base.y * lerpf(1.06, 1.0, t_r))
				if _flash_golpe <= 0.0:
					sprite.modulate = Color(1.18, 1.12, 0.95, 1.0).lerp(Color.WHITE, t_r)
			if tiempo_estado >= 0.22:
				_cambiar_estado(Estado.ESPERA)

func _draw() -> void:
	if not _en_pantalla or estado != Estado.CARGANDO or punto_disparo == null:
		return
	var t: float = clampf(tiempo_estado / maxf(tiempo_carga, 0.05), 0.0, 1.0)
	var pos: Vector2 = punto_disparo.position
	var radio: float = lerpf(16.0, 52.0, t)
	draw_circle(pos, radio, Color(1.0, 0.85, 0.3, 0.34 * t))
	draw_circle(pos, radio * 0.5, Color(1.0, 0.96, 0.72, 0.75 * t))

func _cambiar_estado(nuevo: Estado) -> void:
	estado = nuevo
	tiempo_estado = 0.0
	if estado != Estado.CARGANDO:
		queue_redraw()

func _disparar_estaca() -> void:
	if estaca_scene == null:
		return
	var escena_destino: Node = get_tree().current_scene if get_tree().current_scene != null else get_parent()
	var estaca: Area2D = estaca_scene.instantiate() as Area2D
	escena_destino.add_child(estaca)
	var origen: Vector2 = punto_disparo.global_position if punto_disparo != null else global_position + Vector2(signf(direccion_disparo) * 115.0, -195.0)
	estaca.global_position = origen

	var dir: Vector2 = Vector2(signf(direccion_disparo), 0.0)
	if is_instance_valid(jugador):
		# Apunta suavemente hacia la altura del jugador manteniendo trayectoria horizontal cómoda para Parry
		var dy: float = clampf(jugador.global_position.y - origen.y, -260.0, 260.0)
		var dx: float = absf(jugador.global_position.x - origen.x)
		if dx > 120.0:
			dir = Vector2(signf(direccion_disparo) * dx, dy * 0.55).normalized()

	if estaca.has_method("configurar"):
		estaca.configurar(dir * rapidez_estaca, dano_estaca, self)
	_tambaleo_amp = maxf(_tambaleo_amp, 0.09)
	AudioManager.reproducir_sfx("gancho", -7.0, 0.14)

func recibir_danio(cantidad: float) -> void:
	salud_actual -= cantidad
	if inmortal and salud_actual < salud_maxima * 0.5:
		salud_actual = salud_maxima
	_tambaleo_amp = 0.24
	_tambaleo_fase = 0.0
	_flash_golpe = 0.14
	if sprite:
		sprite.modulate = Color(2.1, 1.95, 1.55, 1.0)
	AudioManager.reproducir_sfx("danio_enemigo", -3.0, 0.12)

func aplicar_knockback(_impulso: Vector2) -> void:
	# El monigote está clavado en el suelo: solo se tambalea con el impacto
	_tambaleo_amp = maxf(_tambaleo_amp, 0.26)
	_tambaleo_fase = 0.0
