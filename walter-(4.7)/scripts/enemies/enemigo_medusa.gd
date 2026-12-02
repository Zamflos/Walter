extends CharacterBody2D

enum Estado { PATRULLA, MANTENER_DISTANCIA, CARGANDO_ORBES, DESCARGA_RADIAL, HERIDO }

@export var salud_maxima: float = 65.0
@export var velocidad: float = 340.0
@export var distancia_deteccion: float = 2200.0
@export var distancia_preferida: float = 980.0
@export var distancia_minima: float = 520.0
@export var dano_orbe: float = 15.0
@export var dano_pulso: float = 22.0
@export var rapidez_orbe: float = 950.0
@export var recarga_ataque: float = 2.1
@export var orbe_scene: PackedScene = preload("res://scenes/enemies/OrbeMedusa.tscn")

@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var area_pulso: Area2D = $AreaPulso
@onready var visibilidad: VisibleOnScreenNotifier2D = $VisibleOnScreenNotifier2D

var salud_actual: float = 65.0
var jugador: Node2D = null
var estado: Estado = Estado.PATRULLA
var tiempo_estado: float = 0.0
var tiempo_recarga: float = 0.8
var tiempo_flote: float = 0.0
var origen: Vector2 = Vector2.ZERO

var _det_sq: float = 0.0
var _fuga_sq: float = 0.0
var _min_sq: float = 0.0

func _ready() -> void:
	add_to_group("enemigos")
	motion_mode = MOTION_MODE_FLOATING
	salud_actual = salud_maxima
	origen = global_position
	tiempo_flote = randf_range(0.0, TAU)
	_det_sq = distancia_deteccion * distancia_deteccion
	_fuga_sq = (distancia_deteccion * 1.3) * (distancia_deteccion * 1.3)
	_min_sq = distancia_minima * distancia_minima
	_reproducir_anim("idle")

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
	if tiempo_recarga > 0.0:
		tiempo_recarga -= delta

	var hacia: Vector2 = Vector2.ZERO
	var dist_sq: float = INF
	if jugador != null:
		hacia = jugador.global_position - global_position
		dist_sq = hacia.length_squared()

	match estado:
		Estado.PATRULLA:
			var objetivo_flote := origen + Vector2(sin(tiempo_flote * 0.8) * 320.0, cos(tiempo_flote * 1.6) * 140.0)
			velocity = (objetivo_flote - global_position).limit_length(velocidad * 0.65)
			_reproducir_anim("idle")
			if jugador != null and dist_sq <= _det_sq:
				_cambiar_estado(Estado.MANTENER_DISTANCIA)

		Estado.MANTENER_DISTANCIA:
			if jugador == null or dist_sq > _fuga_sq:
				origen = global_position
				_cambiar_estado(Estado.PATRULLA)
			else:
				var dist: float = sqrt(dist_sq)
				var dir: Vector2 = hacia / maxf(dist, 0.001)
				var bob_y: float = sin(tiempo_flote * 2.4) * 90.0
				if dist < distancia_preferida * 0.82:
					velocity = -dir * velocidad + Vector2(0.0, bob_y)
				elif dist > distancia_preferida * 1.15:
					velocity = dir * velocidad + Vector2(0.0, bob_y)
				else:
					velocity = Vector2(0.0, bob_y)

				_reproducir_anim("idle")

				if tiempo_recarga <= 0.0:
					if dist_sq <= _min_sq:
						_cambiar_estado(Estado.DESCARGA_RADIAL)
					else:
						_cambiar_estado(Estado.CARGANDO_ORBES)

		Estado.CARGANDO_ORBES:
			velocity = velocity.lerp(Vector2.ZERO, minf(delta * 8.0, 1.0))
			_reproducir_anim("attack")
			if tiempo_estado >= 0.45:
				_disparar_abanico_orbes(hacia.normalized())
				tiempo_recarga = recarga_ataque
				_cambiar_estado(Estado.MANTENER_DISTANCIA)

		Estado.DESCARGA_RADIAL:
			velocity = Vector2.ZERO
			_reproducir_anim("attack")
			var pulso: float = 0.5 + 0.5 * sin(tiempo_estado * 30.0)
			modulate = Color(1.0, 1.0, 1.0).lerp(Color(1.4, 2.0, 1.5), pulso)
			if tiempo_estado >= 0.42:
				_ejecutar_pulso_electrico()
				tiempo_recarga = recarga_ataque * 0.9
				_cambiar_estado(Estado.MANTENER_DISTANCIA)

		Estado.HERIDO:
			velocity = velocity.lerp(Vector2.ZERO, minf(delta * 4.8, 1.0))
			if tiempo_estado >= 0.30:
				modulate = Color(1, 1, 1, 1)
				_cambiar_estado(Estado.MANTENER_DISTANCIA)

	move_and_slide()

func _cambiar_estado(nuevo: Estado) -> void:
	estado = nuevo
	tiempo_estado = 0.0
	if estado != Estado.HERIDO:
		modulate = Color(1, 1, 1, 1)

func _reproducir_anim(nombre: String) -> void:
	if sprite and sprite.sprite_frames and sprite.animation != nombre and sprite.sprite_frames.has_animation(nombre):
		sprite.play(nombre)

func _disparar_abanico_orbes(dir_base: Vector2) -> void:
	if orbe_scene == null:
		return
	var escena_destino: Node = get_tree().current_scene if get_tree().current_scene != null else get_parent()
	var angulos: Array[float] = [-0.26, 0.0, 0.26]
	for ang: float in angulos:
		var orbe: Area2D = orbe_scene.instantiate() as Area2D
		escena_destino.add_child(orbe)
		orbe.global_position = global_position
		if orbe.has_method("configurar"):
			orbe.configurar(dir_base.rotated(ang) * rapidez_orbe, dano_orbe, self)
	AudioManager.reproducir_sfx("gancho", -6.0, 0.14)

func _ejecutar_pulso_electrico() -> void:
	AudioManager.reproducir_sfx("ataque_jugador", -3.0, 0.12)
	EfectoImpacto.lanzar(self, global_position, "ZAP!", Color(0.45, 1.0, 0.72), 1.65, Color(0.95, 1.0, 0.35))
	if area_pulso == null:
		return
	for body: Node2D in area_pulso.get_overlapping_bodies():
		if body.is_in_group("jugadores") and body.has_method("recibir_danio"):
			body.recibir_danio(dano_pulso, global_position)

func recibir_danio(cantidad: float) -> void:
	if salud_actual <= 0.0:
		return
	salud_actual -= cantidad
	AudioManager.reproducir_sfx("danio_enemigo", -2.0, 0.1)

	if salud_actual <= 0.0:
		morir()
		return

	if is_instance_valid(jugador):
		velocity = (global_position - jugador.global_position).normalized() * 720.0
	_cambiar_estado(Estado.HERIDO)
	modulate = Color(2.5, 2.5, 2.5, 1)

func aplicar_knockback(impulso: Vector2) -> void:
	if salud_actual <= 0.0:
		return
	velocity = impulso * 1.15
	_cambiar_estado(Estado.HERIDO)

func morir() -> void:
	SaveManager.registrar_enemigo_derrotado(self)
	EfectoImpacto.lanzar(self, global_position, "POOF!", Color(0.45, 0.95, 0.82), 1.35)
	set_physics_process(false)
	queue_free()
