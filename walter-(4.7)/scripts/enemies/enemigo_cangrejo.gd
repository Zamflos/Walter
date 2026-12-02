extends CharacterBody2D

enum Estado { PATRULLA, PERSECUCION, GOLPE_PINZA, ESCUPIR_ACIDO, RECUPERACION, HERIDO }

@export var salud_maxima: float = 95.0
@export var velocidad: float = 280.0
@export var gravedad: float = 2400.0
@export var caida_maxima: float = 3000.0
@export var distancia_deteccion: float = 1900.0
@export var rango_melee: float = 460.0
@export var dano_pinza: float = 25.0
@export var dano_acido: float = 18.0
@export var recarga_ataque: float = 1.65
@export var proyectil_scene: PackedScene = preload("res://scenes/enemies/ProyectilAcido.tscn")

@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var area_dano: Area2D = $AreaDano
@onready var detector_borde: RayCast2D = $DetectorBorde
@onready var visibilidad: VisibleOnScreenNotifier2D = $VisibleOnScreenNotifier2D

var salud_actual: float = 95.0
var jugador: Node2D = null
var estado: Estado = Estado.PATRULLA
var direccion_x: float = 1.0
var tiempo_estado: float = 0.0
var tiempo_recarga: float = 0.5
var _golpe_emitido: bool = false
var _borde_x_base: float = 170.0
var _area_x_base: float = 185.0

var _det_sq: float = 0.0
var _fuga_sq: float = 0.0
var _melee_sq: float = 0.0

func _ready() -> void:
	add_to_group("enemigos")
	motion_mode = MOTION_MODE_GROUNDED
	salud_actual = salud_maxima
	_det_sq = distancia_deteccion * distancia_deteccion
	_fuga_sq = (distancia_deteccion * 1.35) * (distancia_deteccion * 1.35)
	_melee_sq = rango_melee * rango_melee
	_reproducir_anim("walk")

	if detector_borde:
		_borde_x_base = absf(detector_borde.position.x)
	if area_dano:
		_area_x_base = absf(area_dano.position.x)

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

	tiempo_estado += delta
	if tiempo_recarga > 0.0:
		tiempo_recarga -= delta

	# Gravedad constante
	if is_on_floor() and velocity.y > 0.0:
		velocity.y = 0.0
	else:
		velocity.y = minf(velocity.y + gravedad * delta, caida_maxima)

	var hacia: Vector2 = Vector2.ZERO
	var dist_sq: float = INF
	if jugador != null:
		hacia = jugador.global_position - global_position
		dist_sq = hacia.length_squared()

	match estado:
		Estado.PATRULLA:
			if is_on_wall() or (is_on_floor() and detector_borde and not detector_borde.is_colliding()):
				_voltear(-direccion_x)
			velocity.x = direccion_x * (velocidad * 0.65)
			_reproducir_anim("walk")
			if jugador != null and dist_sq <= _det_sq:
				_cambiar_estado(Estado.PERSECUCION)

		Estado.PERSECUCION:
			if jugador == null or dist_sq > _fuga_sq:
				_cambiar_estado(Estado.PATRULLA)
			else:
				var dir_j: float = signf(hacia.x)
				if dir_j != 0.0:
					_voltear(dir_j)

				if dist_sq <= _melee_sq and absf(hacia.y) < 320.0:
					velocity.x = 0.0
					if tiempo_recarga <= 0.0:
						_cambiar_estado(Estado.GOLPE_PINZA)
					else:
						_reproducir_anim("idle")
				elif tiempo_recarga <= 0.0 and (dist_sq > _melee_sq * 1.4 or hacia.y < -260.0):
					velocity.x = 0.0
					_cambiar_estado(Estado.ESCUPIR_ACIDO)
				elif is_on_floor() and detector_borde and not detector_borde.is_colliding():
					velocity.x = 0.0
					_reproducir_anim("idle")
				else:
					velocity.x = direccion_x * velocidad
					_reproducir_anim("walk")

		Estado.GOLPE_PINZA:
			velocity.x = 0.0
			_reproducir_anim("attack")
			if not _golpe_emitido and tiempo_estado >= 0.25:
				_golpe_emitido = true
				_aplicar_golpe_pinza()
			if tiempo_estado >= 0.55:
				tiempo_recarga = recarga_ataque
				_cambiar_estado(Estado.RECUPERACION)

		Estado.ESCUPIR_ACIDO:
			velocity.x = 0.0
			_reproducir_anim("attack")
			if not _golpe_emitido and tiempo_estado >= 0.28:
				_golpe_emitido = true
				_escupir_proyectil(hacia)
			if tiempo_estado >= 0.55:
				tiempo_recarga = recarga_ataque * 1.15
				_cambiar_estado(Estado.RECUPERACION)

		Estado.RECUPERACION:
			velocity.x = 0.0
			_reproducir_anim("idle")
			if tiempo_estado >= 0.5:
				_cambiar_estado(Estado.PERSECUCION)

		Estado.HERIDO:
			velocity.x = move_toward(velocity.x, 0.0, 1450.0 * delta)
			_reproducir_anim("damage")
			if tiempo_estado >= 0.30:
				modulate = Color(1, 1, 1, 1)
				_cambiar_estado(Estado.PERSECUCION)

	move_and_slide()

func _cambiar_estado(nuevo: Estado) -> void:
	estado = nuevo
	tiempo_estado = 0.0
	_golpe_emitido = false
	if estado != Estado.HERIDO:
		modulate = Color(1, 1, 1, 1)

func _voltear(nueva_dir: float) -> void:
	if absf(nueva_dir) < 0.1:
		return
	direccion_x = signf(nueva_dir)
	if sprite:
		sprite.flip_h = direccion_x < 0.0
	if detector_borde:
		detector_borde.position.x = _borde_x_base * direccion_x
	if area_dano:
		area_dano.position.x = _area_x_base * direccion_x

func _reproducir_anim(nombre: String) -> void:
	if sprite and sprite.sprite_frames and sprite.animation != nombre and sprite.sprite_frames.has_animation(nombre):
		sprite.play(nombre)

func _aplicar_golpe_pinza() -> void:
	AudioManager.reproducir_sfx("ataque_jugador", -3.0, 0.1)
	if area_dano == null:
		return
	EfectoImpacto.lanzar(self, area_dano.global_position, "CLACK!", Color(1.0, 0.65, 0.22), 1.45, Color(0.95, 0.25, 0.18))
	for body: Node2D in area_dano.get_overlapping_bodies():
		if body.is_in_group("jugadores") and body.has_method("recibir_danio"):
			body.recibir_danio(dano_pinza, global_position)
			return

func _escupir_proyectil(hacia: Vector2) -> void:
	if proyectil_scene == null:
		return
	var escena_destino: Node = get_tree().current_scene if get_tree().current_scene != null else get_parent()
	var glob: Area2D = proyectil_scene.instantiate() as Area2D
	escena_destino.add_child(glob)
	var boca: Vector2 = global_position + Vector2(direccion_x * 120.0, -70.0)
	glob.global_position = boca

	# Tiro parabólico hacia la posición del jugador
	var g_proj: float = glob.gravedad if "gravedad" in glob else 1600.0
	var tiempo_vuelo: float = clampf(absf(hacia.x) / 950.0, 0.45, 1.05)
	var vx: float = hacia.x / tiempo_vuelo
	var vy: float = (hacia.y - 0.5 * g_proj * tiempo_vuelo * tiempo_vuelo) / tiempo_vuelo
	if glob.has_method("configurar"):
		glob.configurar(Vector2(vx, vy), dano_acido, self)
	AudioManager.reproducir_sfx("gancho", -5.0, 0.15)

func recibir_danio(cantidad: float) -> void:
	if salud_actual <= 0.0:
		return
	salud_actual -= cantidad
	AudioManager.reproducir_sfx("danio_enemigo", -2.0, 0.1)

	if salud_actual <= 0.0:
		morir()
		return

	if is_instance_valid(jugador):
		velocity.x = signf(global_position.x - jugador.global_position.x) * 520.0
		if is_on_floor():
			velocity.y = -240.0
	_cambiar_estado(Estado.HERIDO)
	modulate = Color(2.5, 2.5, 2.5, 1)

func aplicar_knockback(impulso: Vector2) -> void:
	if salud_actual <= 0.0:
		return
	velocity.x = impulso.x * 0.72
	velocity.y = minf(velocity.y, -260.0 if impulso.y <= 0.0 else impulso.y * 0.45)
	_cambiar_estado(Estado.HERIDO)

func morir() -> void:
	SaveManager.registrar_enemigo_derrotado(self)
	EfectoImpacto.lanzar(self, global_position, "CRUSH!", Color(0.95, 0.55, 0.25), 1.4)
	set_physics_process(false)
	queue_free()
