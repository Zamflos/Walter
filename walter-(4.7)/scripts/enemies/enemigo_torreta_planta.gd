extends CharacterBody2D

# Torreta planta carnívora estática: dispara esporas tóxicas constantemente.
# Sus proyectiles pueden devolverse con Parry para destruirla rápidamente.

enum Estado { ESPERA, CARGANDO, RETROCESO, HERIDO }

@export var salud_maxima: float = 90.0
@export var dano_proyectil: float = 20.0
@export var rapidez_proyectil: float = 880.0
@export var cadencia_disparo: float = 1.65
@export var tiempo_carga: float = 0.42
@export var distancia_apuntado: float = 2400.0
@export var disparar_siempre: bool = true
@export var direccion_defecto: float = 1.0
@export var proyectil_scene: PackedScene = preload("res://scenes/enemies/ProyectilTorreta.tscn")

@onready var sprite: Sprite2D = $Sprite2D
@onready var punto_disparo: Marker2D = $PuntoDisparo
@onready var visibilidad: VisibleOnScreenNotifier2D = $VisibleOnScreenNotifier2D

var salud_actual: float = 90.0
var jugador: Node2D = null
var estado: Estado = Estado.ESPERA
var tiempo_estado: float = 0.0
var tiempo_entre_disparos: float = 0.65
var tiempo_respiracion: float = 0.0
var mirando: float = 1.0
var _escala_base_sprite: Vector2 = Vector2.ONE
var _punto_x_base: float = 120.0
var _apuntado_sq: float = 0.0
var _en_pantalla: bool = true

func _ready() -> void:
	add_to_group("enemigos")
	salud_actual = salud_maxima
	mirando = -1.0 if direccion_defecto < 0.0 else 1.0
	tiempo_respiracion = randf_range(0.0, TAU)
	tiempo_entre_disparos = randf_range(0.35, cadencia_disparo * 0.85)
	_apuntado_sq = distancia_apuntado * distancia_apuntado

	if sprite:
		_escala_base_sprite = sprite.scale
		sprite.flip_h = mirando < 0.0
	if punto_disparo:
		_punto_x_base = absf(punto_disparo.position.x)
		punto_disparo.position.x = _punto_x_base * mirando

	if visibilidad:
		visibilidad.screen_entered.connect(_al_entrar_pantalla)
		visibilidad.screen_exited.connect(_al_salir_pantalla)
		if not visibilidad.is_on_screen():
			_al_salir_pantalla()

func _al_entrar_pantalla() -> void:
	_en_pantalla = true
	set_physics_process(salud_actual > 0.0)
	if sprite:
		sprite.visible = true
	queue_redraw()

func _al_salir_pantalla() -> void:
	_en_pantalla = false
	set_physics_process(false)
	if sprite:
		sprite.visible = false

func _physics_process(delta: float) -> void:
	if salud_actual <= 0.0:
		return

	if not is_instance_valid(jugador):
		jugador = get_tree().get_first_node_in_group("jugadores")

	tiempo_respiracion += delta
	tiempo_estado += delta
	velocity = Vector2.ZERO

	var hacia: Vector2 = Vector2(mirando, 0.0)
	var jugador_en_rango: bool = false
	if jugador != null:
		var delta_j: Vector2 = jugador.global_position - global_position
		if delta_j.length_squared() <= _apuntado_sq:
			jugador_en_rango = true
			hacia = delta_j.normalized()
			if absf(delta_j.x) > 40.0:
				_orientar(signf(delta_j.x))

	match estado:
		Estado.ESPERA:
			tiempo_entre_disparos -= delta
			if sprite:
				var resp: float = sin(tiempo_respiracion * 2.6) * 0.045
				sprite.scale = Vector2(_escala_base_sprite.x * (1.0 + resp), _escala_base_sprite.y * (1.0 - resp))
				sprite.modulate = sprite.modulate.lerp(Color.WHITE, minf(delta * 8.0, 1.0))
			if tiempo_entre_disparos <= 0.0 and (disparar_siempre or jugador_en_rango):
				_cambiar_estado(Estado.CARGANDO)

		Estado.CARGANDO:
			var t: float = clampf(tiempo_estado / maxf(tiempo_carga, 0.05), 0.0, 1.0)
			if sprite:
				var squash_x: float = lerpf(1.0, 1.18, t)
				var squash_y: float = lerpf(1.0, 0.84, t)
				sprite.scale = Vector2(_escala_base_sprite.x * squash_x, _escala_base_sprite.y * squash_y)
				sprite.modulate = Color.WHITE.lerp(Color(1.3, 1.85, 1.2, 1.0), t)
			queue_redraw()
			if tiempo_estado >= tiempo_carga:
				var dir_disparo: Vector2 = hacia if jugador_en_rango else Vector2(mirando, -0.05).normalized()
				_disparar_espora(dir_disparo)
				tiempo_entre_disparos = cadencia_disparo
				_cambiar_estado(Estado.RETROCESO)

		Estado.RETROCESO:
			var t_rec: float = clampf(tiempo_estado / 0.24, 0.0, 1.0)
			if sprite:
				var sx: float = lerpf(0.84, 1.0, t_rec)
				var sy: float = lerpf(1.16, 1.0, t_rec)
				sprite.scale = Vector2(_escala_base_sprite.x * sx, _escala_base_sprite.y * sy)
				sprite.modulate = Color(1.2, 1.4, 1.1, 1.0).lerp(Color.WHITE, t_rec)
			if tiempo_estado >= 0.24:
				_cambiar_estado(Estado.ESPERA)

		Estado.HERIDO:
			if sprite:
				var sacudida: float = sin(tiempo_estado * 55.0) * 0.08 * (1.0 - clampf(tiempo_estado / 0.26, 0.0, 1.0))
				sprite.rotation = sacudida
			if tiempo_estado >= 0.26:
				if sprite:
					sprite.rotation = 0.0
					sprite.modulate = Color.WHITE
				_cambiar_estado(Estado.ESPERA)

func _draw() -> void:
	if not _en_pantalla or estado != Estado.CARGANDO or punto_disparo == null:
		return
	var t: float = clampf(tiempo_estado / maxf(tiempo_carga, 0.05), 0.0, 1.0)
	var pos_boca: Vector2 = punto_disparo.position
	var radio: float = lerpf(18.0, 56.0, t)
	draw_circle(pos_boca, radio, Color(0.35, 1.0, 0.42, 0.35 * t))
	draw_circle(pos_boca, radio * 0.55, Color(0.82, 1.0, 0.55, 0.78 * t))

func _orientar(nueva_dir: float) -> void:
	if absf(nueva_dir) < 0.1:
		return
	mirando = signf(nueva_dir)
	if sprite:
		sprite.flip_h = mirando < 0.0
	if punto_disparo:
		punto_disparo.position.x = _punto_x_base * mirando

func _cambiar_estado(nuevo: Estado) -> void:
	estado = nuevo
	tiempo_estado = 0.0
	if estado != Estado.CARGANDO:
		queue_redraw()
	if estado != Estado.HERIDO and sprite:
		sprite.rotation = 0.0

func _disparar_espora(dir_base: Vector2) -> void:
	if proyectil_scene == null:
		return
	var escena_destino: Node = get_tree().current_scene if get_tree().current_scene != null else get_parent()
	var espora: Area2D = proyectil_scene.instantiate() as Area2D
	escena_destino.add_child(espora)
	var origen_disparo: Vector2 = punto_disparo.global_position if punto_disparo != null else global_position + Vector2(mirando * 120.0, -90.0)
	espora.global_position = origen_disparo
	var dir_norm: Vector2 = dir_base.normalized() if dir_base.length_squared() > 0.001 else Vector2(mirando, 0.0)
	if espora.has_method("configurar"):
		espora.configurar(dir_norm * rapidez_proyectil, dano_proyectil, self)
	AudioManager.reproducir_sfx("gancho", -6.0, 0.16)

func recibir_danio(cantidad: float) -> void:
	if salud_actual <= 0.0:
		return
	salud_actual -= cantidad
	AudioManager.reproducir_sfx("danio_enemigo", -2.0, 0.1)
	if salud_actual <= 0.0:
		morir()
		return
	_cambiar_estado(Estado.HERIDO)
	if sprite:
		sprite.modulate = Color(2.4, 2.4, 2.4, 1.0)

func aplicar_knockback(_impulso: Vector2) -> void:
	# La torreta está enraizada: solo se sacude en el lugar
	if salud_actual <= 0.0:
		return
	_cambiar_estado(Estado.HERIDO)

func morir() -> void:
	SaveManager.registrar_enemigo_derrotado(self)
	EfectoImpacto.lanzar(self, global_position + Vector2(0.0, -90.0), "SPLASH!", Color(0.45, 1.0, 0.42), 1.55, Color(1.0, 0.92, 0.35))
	set_physics_process(false)
	queue_free()
