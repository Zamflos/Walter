extends CharacterBody2D

# Pez Linterna Abisal: depredador submarino que acecha con su señuelo bioluminiscente
# y lanza embestidas rápidas a mordidas (se pueden bloquear o devolver con Parry).

enum Estado { PATRULLA, ACECHO, TELEGRAFO, EMBESTIDA, RECUPERACION, HERIDO }

@export var salud_maxima: float = 85.0
@export var velocidad_patrulla: float = 280.0
@export var velocidad_acecho: float = 460.0
@export var velocidad_embestida: float = 1480.0
@export var distancia_deteccion: float = 2100.0
@export var distancia_embestida: float = 960.0
@export var dano_mordida: float = 24.0
@export var duracion_telegrafo: float = 0.44
@export var duracion_embestida: float = 0.42
@export var recarga_embestida: float = 1.65

@onready var sprite: Sprite2D = $Sprite2D
@onready var area_mordida: Area2D = $AreaMordida
@onready var visibilidad: VisibleOnScreenNotifier2D = $VisibleOnScreenNotifier2D

var salud_actual: float = 85.0
var jugador: Node2D = null
var estado: Estado = Estado.PATRULLA
var tiempo_estado: float = 0.0
var tiempo_nado: float = 0.0
var tiempo_recarga: float = 0.6
var mirando: float = 1.0
var origen: Vector2 = Vector2.ZERO
var dir_embestida: Vector2 = Vector2.RIGHT
var _mordida_aplicada: bool = false
var _escala_base: Vector2 = Vector2.ONE
var _area_x_base: float = 125.0
var _det_sq: float = 0.0
var _fuga_sq: float = 0.0
var _emb_sq: float = 0.0
var _en_pantalla: bool = true
var _acum_redibujo: float = 0.0

func _ready() -> void:
	add_to_group("enemigos")
	motion_mode = MOTION_MODE_FLOATING
	salud_actual = salud_maxima
	origen = global_position
	tiempo_nado = randf_range(0.0, TAU)
	_det_sq = distancia_deteccion * distancia_deteccion
	_fuga_sq = (distancia_deteccion * 1.35) * (distancia_deteccion * 1.35)
	_emb_sq = distancia_embestida * distancia_embestida

	if sprite:
		_escala_base = sprite.scale
	if area_mordida:
		_area_x_base = absf(area_mordida.position.x)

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

	tiempo_nado += delta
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
			var objetivo := origen + Vector2(sin(tiempo_nado * 0.75) * 420.0, sin(tiempo_nado * 1.5) * 140.0)
			velocity = (objetivo - global_position).limit_length(velocidad_patrulla)
			if absf(velocity.x) > 20.0:
				_orientar(signf(velocity.x))
			_animar_cuerpo(delta, 1.0, 1.0, velocity.y * 0.00035 * mirando)
			if jugador != null and dist_sq <= _det_sq:
				_cambiar_estado(Estado.ACECHO)

		Estado.ACECHO:
			if jugador == null or dist_sq > _fuga_sq:
				origen = global_position
				_cambiar_estado(Estado.PATRULLA)
			else:
				var dir: Vector2 = hacia.normalized()
				var flote_y: float = sin(tiempo_nado * 3.1) * 85.0
				velocity = dir * velocidad_acecho + Vector2(0.0, flote_y)
				if absf(hacia.x) > 24.0:
					_orientar(signf(hacia.x))
				_animar_cuerpo(delta, 1.0, 1.0, clampf(velocity.y / 1200.0, -0.3, 0.3) * mirando)
				if dist_sq <= _emb_sq and tiempo_recarga <= 0.0:
					dir_embestida = dir
					_cambiar_estado(Estado.TELEGRAFO)

		Estado.TELEGRAFO:
			velocity = velocity.lerp(-dir_embestida * 160.0, minf(delta * 9.0, 1.0))
			if jugador != null and hacia.length_squared() > 16.0:
				dir_embestida = hacia.normalized()
				if absf(hacia.x) > 20.0:
					_orientar(signf(hacia.x))
			var t: float = clampf(tiempo_estado / maxf(duracion_telegrafo, 0.05), 0.0, 1.0)
			_animar_cuerpo(delta, lerpf(1.0, 0.85, t), lerpf(1.0, 1.15, t), 0.0)
			if sprite:
				sprite.modulate = Color.WHITE.lerp(Color(1.45, 1.55, 1.15, 1.0), t)
			if tiempo_estado >= duracion_telegrafo:
				AudioManager.reproducir_sfx("ataque_jugador", -2.0, 0.14)
				_cambiar_estado(Estado.EMBESTIDA)

		Estado.EMBESTIDA:
			velocity = dir_embestida * velocidad_embestida
			_animar_cuerpo(delta, 1.18, 0.86, clampf(dir_embestida.y * 0.45, -0.45, 0.45) * mirando)
			if not _mordida_aplicada:
				_comprobar_mordida()
			if tiempo_estado >= duracion_embestida or is_on_wall() or is_on_floor() or is_on_ceiling():
				tiempo_recarga = recarga_embestida
				_cambiar_estado(Estado.RECUPERACION)

		Estado.RECUPERACION:
			velocity = velocity.lerp(Vector2.ZERO, minf(delta * 5.2, 1.0))
			_animar_cuerpo(delta, 1.0, 1.0, 0.0)
			if sprite:
				sprite.modulate = sprite.modulate.lerp(Color.WHITE, minf(delta * 7.0, 1.0))
			if tiempo_estado >= 0.72:
				_cambiar_estado(Estado.ACECHO)

		Estado.HERIDO:
			velocity = velocity.lerp(Vector2.ZERO, minf(delta * 4.5, 1.0))
			if tiempo_estado >= 0.30:
				if sprite:
					sprite.modulate = Color.WHITE
				_cambiar_estado(Estado.ACECHO)

	move_and_slide()
	if estado == Estado.TELEGRAFO or estado == Estado.EMBESTIDA:
		queue_redraw()
	else:
		_acum_redibujo += delta
		if _acum_redibujo >= 0.05:
			_acum_redibujo = 0.0
			queue_redraw()

func _draw() -> void:
	if not _en_pantalla:
		return
	# Halo bioluminiscente sobre el señuelo de la linterna
	var pos_senuelo := Vector2(188.0 * mirando, -28.0)
	var pulso: float = 0.85 + 0.15 * sin(tiempo_nado * 4.2)
	var extra_tel: float = 1.65 if estado == Estado.TELEGRAFO else (1.3 if estado == Estado.EMBESTIDA else 1.0)
	var r_ext: float = 72.0 * pulso * extra_tel
	draw_circle(pos_senuelo, r_ext, Color(0.35, 0.96, 0.92, 0.18 * extra_tel))
	draw_circle(pos_senuelo, r_ext * 0.46, Color(1.0, 0.96, 0.58, 0.42 * extra_tel))

func _animar_cuerpo(delta: float, mult_x: float, mult_y: float, rot_obj: float) -> void:
	if sprite == null:
		return
	var onda: float = sin(tiempo_nado * 6.0) * 0.035
	var esc_obj := Vector2(_escala_base.x * (mult_x + onda), _escala_base.y * (mult_y - onda))
	sprite.scale = sprite.scale.lerp(esc_obj, minf(delta * 12.0, 1.0))
	sprite.rotation = lerpf(sprite.rotation, rot_obj, minf(delta * 10.0, 1.0))

func _orientar(nueva_dir: float) -> void:
	if absf(nueva_dir) < 0.1:
		return
	mirando = signf(nueva_dir)
	if sprite:
		sprite.flip_h = mirando < 0.0
	if area_mordida:
		area_mordida.position.x = _area_x_base * mirando

func _cambiar_estado(nuevo: Estado) -> void:
	estado = nuevo
	tiempo_estado = 0.0
	_mordida_aplicada = false
	if estado != Estado.HERIDO and estado != Estado.TELEGRAFO and sprite:
		sprite.modulate = Color.WHITE

func _comprobar_mordida() -> void:
	if area_mordida == null:
		return
	for body: Node2D in area_mordida.get_overlapping_bodies():
		if body.is_in_group("jugadores") and body.has_method("recibir_danio"):
			_mordida_aplicada = true
			EfectoImpacto.lanzar(self, area_mordida.global_position, "CHOMP!", Color(0.95, 0.85, 0.32), 1.45, Color(0.3, 0.95, 0.95))
			body.recibir_danio(dano_mordida, global_position)
			velocity = -dir_embestida * 320.0
			tiempo_recarga = recarga_embestida
			_cambiar_estado(Estado.RECUPERACION)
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
		velocity = (global_position - jugador.global_position).normalized() * 680.0
	_cambiar_estado(Estado.HERIDO)
	if sprite:
		sprite.modulate = Color(2.5, 2.5, 2.5, 1.0)

func aplicar_knockback(impulso: Vector2) -> void:
	if salud_actual <= 0.0:
		return
	velocity = impulso * 1.05
	_cambiar_estado(Estado.HERIDO)

func morir() -> void:
	SaveManager.registrar_enemigo_derrotado(self)
	EfectoImpacto.lanzar(self, global_position, "CRUNCH!", Color(0.35, 0.95, 0.92), 1.45, Color(1.0, 0.92, 0.38))
	set_physics_process(false)
	queue_free()
