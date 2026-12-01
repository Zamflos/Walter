extends CharacterBody2D

enum Estado {
	PATRULLA,
	PERSECUCION,
	PREPARANDO_ATAQUE,
	ATAQUE_EMBESTIDA,
	RECUPERACION,
	HERIDO
}

# --- Estadísticas ---
@export var salud_maxima: float = 50.0
var salud_actual: float = 50.0

@export var velocidad: float = 420.0
@export var velocidad_patrulla: float = 220.0
@export var velocidad_ataque: float = 1280.0
@export var dano_contacto: float = 15.0
@export var distancia_deteccion: float = 1800.0
@export var rango_ataque: float = 680.0
@export var distancia_patrulla: float = 650.0
@export var amplitud_flote: float = 65.0
@export var color_original: Color = Color(1, 1, 1, 1)

# --- Referencias ---
@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var area_dano: Area2D = $AreaDano
@onready var colision_area_dano: CollisionShape2D = $AreaDano/CollisionShape2D
@onready var visibilidad: VisibleOnScreenNotifier2D = get_node_or_null("VisibleOnScreenNotifier2D")

var jugador: Node2D = null
var estado: Estado = Estado.PATRULLA
var puede_hacer_dano: bool = true
var tiempo_estado: float = 0.0
var tiempo_flote: float = 0.0
var origen_patrulla: Vector2 = Vector2.ZERO
var dir_patrulla: float = 1.0
var direccion_ataque: Vector2 = Vector2.RIGHT
var _area_dano_x_base: float = 10.0

var _det_sq: float = 0.0
var _fuga_sq: float = 0.0
var _rango_sq: float = 0.0

func _ready() -> void:
	add_to_group("enemigos")
	motion_mode = MOTION_MODE_FLOATING
	salud_actual = salud_maxima
	modulate = color_original
	origen_patrulla = global_position
	tiempo_flote = randf_range(0.0, TAU)
	_det_sq = distancia_deteccion * distancia_deteccion
	_fuga_sq = (distancia_deteccion * 1.35) * (distancia_deteccion * 1.35)
	_rango_sq = rango_ataque * rango_ataque
	_reproducir_anim("idle")

	if colision_area_dano:
		_area_dano_x_base = absf(colision_area_dano.position.x)
	if area_dano:
		area_dano.body_entered.connect(_on_area_dano_body_entered)
		area_dano.collision_mask = 1
		area_dano.monitoring = true

	if visibilidad:
		visibilidad.screen_entered.connect(_al_entrar_pantalla)
		visibilidad.screen_exited.connect(_al_salir_pantalla)
		if not visibilidad.is_on_screen():
			_al_salir_pantalla()

func _al_entrar_pantalla() -> void:
	set_physics_process(salud_actual > 0.0)
	if sprite:
		sprite.visible = true
		if sprite.sprite_frames:
			sprite.play(sprite.animation)

func _al_salir_pantalla() -> void:
	set_physics_process(false)
	if sprite:
		sprite.stop()
		sprite.visible = false

func _physics_process(delta: float) -> void:
	if salud_actual <= 0.0:
		return

	if not is_instance_valid(jugador):
		jugador = get_tree().get_first_node_in_group("jugadores")

	tiempo_flote += delta
	tiempo_estado += delta

	var dist_sq: float = INF
	var hacia_jugador: Vector2 = Vector2.ZERO
	if jugador != null:
		hacia_jugador = jugador.global_position - global_position
		dist_sq = hacia_jugador.length_squared()

	match estado:
		Estado.PATRULLA:
			if jugador != null and dist_sq <= _det_sq:
				_cambiar_estado(Estado.PERSECUCION)
			else:
				_procesar_patrulla()

		Estado.PERSECUCION:
			if jugador == null or dist_sq > _fuga_sq:
				origen_patrulla = global_position
				_cambiar_estado(Estado.PATRULLA)
			elif dist_sq <= _rango_sq:
				direccion_ataque = hacia_jugador.normalized()
				_cambiar_estado(Estado.PREPARANDO_ATAQUE)
			else:
				var dir: Vector2 = hacia_jugador.normalized()
				var flote_y: float = cos(tiempo_flote * 2.5) * amplitud_flote * 0.5
				velocity = dir * velocidad + Vector2(0.0, flote_y)
				_voltear(dir.x)
				_reproducir_anim("walk")

		Estado.PREPARANDO_ATAQUE:
			velocity = velocity.lerp(Vector2.ZERO, minf(delta * 10.0, 1.0))
			if jugador != null:
				direccion_ataque = (jugador.global_position - global_position).normalized()
				_voltear(direccion_ataque.x)
			_reproducir_anim("idle")
			var pulso: float = 0.5 + 0.5 * sin(tiempo_estado * 26.0)
			modulate = color_original.lerp(Color(1.5, 0.5, 0.35, 1.0), pulso)
			if tiempo_estado >= 0.38:
				modulate = color_original
				_cambiar_estado(Estado.ATAQUE_EMBESTIDA)
				AudioManager.reproducir_sfx("ataque_jugador", -6.0, 0.12)

		Estado.ATAQUE_EMBESTIDA:
			velocity = direccion_ataque * velocidad_ataque
			_voltear(direccion_ataque.x)
			_reproducir_anim("attack")
			_verificar_golpe_cuerpo()
			if is_on_wall() or tiempo_estado >= 0.52:
				_cambiar_estado(Estado.RECUPERACION)

		Estado.RECUPERACION:
			velocity = velocity.lerp(Vector2(0.0, sin(tiempo_flote * 2.5) * amplitud_flote), minf(delta * 6.0, 1.0))
			_reproducir_anim("idle")
			if tiempo_estado >= 0.62:
				if jugador != null and dist_sq <= _det_sq:
					_cambiar_estado(Estado.PERSECUCION)
				else:
					origen_patrulla = global_position
					_cambiar_estado(Estado.PATRULLA)

		Estado.HERIDO:
			velocity = velocity.lerp(Vector2.ZERO, minf(delta * 5.2, 1.0))
			_reproducir_anim("damage")
			if tiempo_estado >= 0.30:
				modulate = color_original
				if jugador != null and dist_sq <= _det_sq:
					_cambiar_estado(Estado.PERSECUCION)
				else:
					_cambiar_estado(Estado.PATRULLA)

	move_and_slide()

func _procesar_patrulla() -> void:
	if is_on_wall():
		dir_patrulla = -dir_patrulla
	elif global_position.x > origen_patrulla.x + distancia_patrulla:
		dir_patrulla = -1.0
	elif global_position.x < origen_patrulla.x - distancia_patrulla:
		dir_patrulla = 1.0

	var vel_y: float = sin(tiempo_flote * 2.2) * amplitud_flote
	velocity = Vector2(dir_patrulla * velocidad_patrulla, vel_y)
	_voltear(dir_patrulla)
	_reproducir_anim("walk")

func _cambiar_estado(nuevo: Estado) -> void:
	estado = nuevo
	tiempo_estado = 0.0
	if estado != Estado.PREPARANDO_ATAQUE and estado != Estado.HERIDO:
		modulate = color_original

func _voltear(dir_x: float) -> void:
	if absf(dir_x) <= 0.05 or sprite == null:
		return
	var izquierda: bool = dir_x < 0.0
	sprite.flip_h = izquierda
	if colision_area_dano:
		colision_area_dano.position.x = -_area_dano_x_base if izquierda else _area_dano_x_base

func _reproducir_anim(nombre: String) -> void:
	if sprite == null or sprite.sprite_frames == null:
		return
	if sprite.animation != nombre and sprite.sprite_frames.has_animation(nombre):
		sprite.play(nombre)

func _verificar_golpe_cuerpo() -> void:
	if not puede_hacer_dano or area_dano == null:
		return
	for body: Node2D in area_dano.get_overlapping_bodies():
		if body.is_in_group("jugadores"):
			_golpear_jugador(body)
			return

func recibir_danio(cantidad: float) -> void:
	if salud_actual <= 0.0:
		return
	salud_actual -= cantidad
	AudioManager.reproducir_sfx("danio_enemigo", -2.0, 0.1)

	if salud_actual <= 0.0:
		morir()
		return

	if is_instance_valid(jugador):
		var empuje: Vector2 = (global_position - jugador.global_position).normalized()
		velocity = empuje * 680.0

	_cambiar_estado(Estado.HERIDO)
	modulate = Color(3, 3, 3, 1)

func aplicar_knockback(impulso: Vector2) -> void:
	if salud_actual <= 0.0:
		return
	velocity = impulso * 1.05
	_cambiar_estado(Estado.HERIDO)

func morir() -> void:
	SaveManager.registrar_enemigo_derrotado(self)
	EfectoImpacto.lanzar(self, global_position, "K.O.!", Color(0.95, 0.45, 0.3), 1.35, Color(0.4, 0.9, 0.85))
	set_physics_process(false)
	if area_dano:
		area_dano.set_deferred("monitoring", false)
	queue_free()

func _on_area_dano_body_entered(body: Node2D) -> void:
	if not puede_hacer_dano:
		return
	if body.is_in_group("jugadores"):
		_golpear_jugador(body)

func _golpear_jugador(body: Node2D) -> void:
	if not puede_hacer_dano or not body.has_method("recibir_danio"):
		return
	var dano_actual: float = dano_contacto * (1.4 if estado == Estado.ATAQUE_EMBESTIDA else 1.0)
	EfectoImpacto.lanzar(self, body.global_position, "CHOMP!", Color(1.0, 0.35, 0.25), 1.35, Color(0.45, 0.9, 0.85))
	body.recibir_danio(dano_actual, global_position)
	puede_hacer_dano = false
	await get_tree().create_timer(0.7).timeout
	if is_inside_tree():
		puede_hacer_dano = true
