extends CharacterBody2D

enum Estado {
	DORMIDO,
	ACECHANDO,
	TELEGRAFIA_GIRO,
	EMBESTIDA_GIRO,
	DISPARO_MISILES,
	GOLPE_CERCANO,
	TRANSICION_FASE_2,
	RECUPERACION
}

@export_group("Estadísticas")
@export var vida: float = 350.0
@export var dano_ataque: float = 40.0
@export var dano_misil: float = 35.0
@export var velocidad: float = 560.0
@export var velocidad_giro: float = 2250.0
@export var gravedad: float = 3200.0
@export var caida_maxima: float = 3400.0
@export var salto_fase_2: float = 2500.0
@export var radio_onda_fase_2: float = 950.0
@export var rango_activacion: float = 4800.0
@export var distancia_optima: float = 1500.0
@export var distancia_cercana: float = 920.0

@export_group("Misiles")
@export var misil_scene: PackedScene = preload("res://scenes/enemies/MisilJefe.tscn")
@export var marcador_scene: PackedScene = preload("res://scenes/enemies/MarcadorPeligro.tscn")
@export var cantidad_misiles_fase_1: int = 7
@export var cantidad_misiles_fase_2: int = 12
@export var tiempo_aviso_misil: float = 0.95
@export var ancho_peligro_misil: float = 340.0

# Marca esta casilla en el Inspector si notas que mira al lado contrario al jugador
@export var invertir_mirada: bool = true

@onready var anim: AnimatedSprite2D = $AnimatedSprite2D
@onready var zona_dano: Area2D = $ZonaDano
@onready var colision_dano: CollisionShape2D = $ZonaDano/CollisionShape2D
@onready var barra_hud: CanvasLayer = get_node_or_null("BarraJefe")
@onready var barra_vida: ProgressBar = get_node_or_null("BarraJefe/Marco/BarraVida")

var vida_maxima: float = 200.0
var estado: Estado = Estado.DORMIDO
var fase_2: bool = false
var transicion_fase_2_pendiente: bool = false
var jugador: Node2D = null

var tiempo_estado: float = 0.0
var direccion_giro_x: float = 1.0
var giros_pendientes: int = 0
var ya_golpeo_en_este_ataque: bool = false
var misiles_disparados_en_salva: bool = false
var paso_patron: int = 0
var _color_base: Color = Color(1, 1, 1, 1)

# Variables para el salto de transición a Fase 2 y onda expansiva
var _subfase_salto: int = 0
var _ha_despegado: bool = false
var _tiempo_onda: float = -1.0
const DURACION_ONDA: float = 0.45

func _ready() -> void:
	add_to_group("enemigos")
	motion_mode = MOTION_MODE_GROUNDED
	floor_max_angle = deg_to_rad(50.0)
	vida_maxima = vida
	colision_dano.disabled = true
	anim.play("idle")
	if barra_hud:
		barra_hud.visible = false
	if barra_vida:
		barra_vida.max_value = vida_maxima
		barra_vida.value = vida
	_buscar_jugador()

func _buscar_jugador() -> void:
	jugador = get_tree().get_first_node_in_group("jugadores")
	if jugador:
		add_collision_exception_with(jugador)

func _physics_process(delta: float) -> void:
	if vida <= 0.0:
		return

	if _tiempo_onda >= 0.0:
		_tiempo_onda += delta
		if _tiempo_onda >= DURACION_ONDA:
			_tiempo_onda = -1.0
		queue_redraw()

	if not is_instance_valid(jugador):
		_buscar_jugador()
		if not jugador:
			_aplicar_gravedad(delta)
			move_and_slide()
			return

	var hacia_jugador: Vector2 = jugador.global_position - global_position
	var dist_sq: float = hacia_jugador.length_squared()

	# Si el jefe está dormido, apoyado en el suelo y lejos de la cámara, evita físicas y animación innecesarias
	if estado == Estado.DORMIDO:
		var rango_sq: float = rango_activacion * rango_activacion
		if dist_sq <= rango_sq:
			if anim and not anim.is_playing():
				anim.play("idle")
			_activar_combate()
		elif is_on_floor():
			var lejos_sq: float = (rango_activacion + 3500.0) * (rango_activacion + 3500.0)
			if dist_sq > lejos_sq:
				if anim and anim.is_playing():
					anim.stop()
				return
			elif anim and not anim.is_playing():
				anim.play("idle")
			return
		else:
			velocity.x = 0.0
			_aplicar_gravedad(delta)
			move_and_slide()
			return

	var distancia: float = sqrt(dist_sq)
	var dist_x: float = absf(hacia_jugador.x)
	var dir_x: float = signf(hacia_jugador.x)
	if dir_x == 0.0:
		dir_x = 1.0

	tiempo_estado += delta

	match estado:
		Estado.DORMIDO:
			velocity.x = 0.0
			_aplicar_gravedad(delta)
			if anim.animation != "idle":
				anim.play("idle")
			if distancia <= rango_activacion:
				_activar_combate()

		Estado.ACECHANDO:
			if transicion_fase_2_pendiente:
				_iniciar_transicion_fase_2()
				return

			_mirar_hacia(dir_x)
			_aplicar_gravedad(delta)

			# Si el jugador está en una plataforma alta, camina en el piso o dispara misiles sin volar
			if dist_x > distancia_optima + 180.0 and not is_on_wall():
				velocity.x = dir_x * _velocidad_actual()
				if anim.animation != "mover":
					anim.play("mover")
			elif dist_x < distancia_cercana * 0.72 and absf(hacia_jugador.y) < 520.0:
				velocity.x = -dir_x * (_velocidad_actual() * 0.65)
				if anim.animation != "mover":
					anim.play("mover")
			else:
				velocity.x = 0.0
				if anim.animation != "idle":
					anim.play("idle")

			var espera_acecho: float = 0.42 if fase_2 else 0.68
			if tiempo_estado >= espera_acecho:
				_elegir_siguiente_ataque(hacia_jugador, distancia)

		Estado.TELEGRAFIA_GIRO:
			velocity.x = 0.0
			_aplicar_gravedad(delta)
			_mirar_hacia(dir_x)
			if anim.animation != "idle":
				anim.play("idle")
			var pulso: float = 0.5 + 0.5 * sin(tiempo_estado * 28.0)
			modulate = _color_base.lerp(Color(1.6, 0.45, 0.25, 1.0), pulso)
			queue_redraw()

			var duracion_telegrafia: float = 0.38 if fase_2 else 0.54
			if tiempo_estado >= duracion_telegrafia:
				modulate = _color_base
				_iniciar_embestida(dir_x)

		Estado.EMBESTIDA_GIRO:
			var vel_carga: float = velocidad_giro * (1.22 if fase_2 else 1.0)
			velocity.x = direccion_giro_x * vel_carga
			_aplicar_gravedad(delta)
			move_and_slide()
			queue_redraw()

			if is_on_wall() or tiempo_estado >= 1.05:
				colision_dano.disabled = true
				if giros_pendientes > 0 and is_instance_valid(jugador):
					giros_pendientes -= 1
					_cambiar_estado(Estado.TELEGRAFIA_GIRO)
				else:
					_entrar_recuperacion()
			return

		Estado.DISPARO_MISILES:
			velocity.x = 0.0
			_aplicar_gravedad(delta)
			if not misiles_disparados_en_salva:
				_mirar_hacia(dir_x)

		Estado.GOLPE_CERCANO:
			velocity.x = 0.0
			_aplicar_gravedad(delta)
			var duracion_aviso_golpe: float = 0.34 if fase_2 else 0.46
			if anim.animation == "idle":
				_mirar_hacia(dir_x)
				var pulso_g: float = 0.5 + 0.5 * sin(tiempo_estado * 26.0)
				modulate = _color_base.lerp(Color(1.5, 0.55, 0.25, 1.0), pulso_g)
				if tiempo_estado >= duracion_aviso_golpe:
					modulate = _color_base
					ya_golpeo_en_este_ataque = false
					anim.play("ataque")

		Estado.TRANSICION_FASE_2:
			_procesar_transicion_fase_2(delta, dir_x)
			move_and_slide()
			return

		Estado.RECUPERACION:
			velocity.x = 0.0
			_aplicar_gravedad(delta)
			if anim.animation != "idle":
				anim.play("idle")
			if transicion_fase_2_pendiente and tiempo_estado >= 0.25:
				_iniciar_transicion_fase_2()
				return
			var duracion_rec: float = 0.85 if fase_2 else 1.05
			if tiempo_estado >= duracion_rec:
				_cambiar_estado(Estado.ACECHANDO)

	move_and_slide()

func _aplicar_gravedad(delta: float) -> void:
	if is_on_floor() and velocity.y > 0.0:
		velocity.y = 0.0
	else:
		velocity.y = minf(velocity.y + gravedad * delta, caida_maxima)

func _activar_combate() -> void:
	if barra_hud:
		barra_hud.visible = true
	AudioManager.reproducir_musica_jefe()
	AudioManager.reproducir_sfx("jefe_1", 0.0, 0.05)
	_cambiar_estado(Estado.ACECHANDO)

func _cambiar_estado(nuevo: Estado) -> void:
	estado = nuevo
	tiempo_estado = 0.0
	colision_dano.disabled = true
	modulate = _color_base
	queue_redraw()

func _velocidad_actual() -> float:
	return velocidad * (1.3 if fase_2 else 1.0)

func _mirar_hacia(dir_x: float) -> void:
	if absf(dir_x) <= 0.05:
		return
	var mirar_izquierda: bool = dir_x < 0.0
	if invertir_mirada:
		mirar_izquierda = not mirar_izquierda
	anim.flip_h = mirar_izquierda
	zona_dano.scale.x = -absf(zona_dano.scale.x) if mirar_izquierda else absf(zona_dano.scale.x)

func _elegir_siguiente_ataque(hacia_jugador: Vector2, distancia: float) -> void:
	# Si el jugador está en una plataforma elevada (> 450 px arriba), usa misiles para alcanzarlo
	if hacia_jugador.y < -450.0:
		paso_patron += 1
		_iniciar_salva_misiles()
		return

	# Si el jugador está pegado al cuerpo del jefe a nivel del piso, castiga con golpe cercano
	if distancia <= distancia_cercana and paso_patron % 2 == 0:
		paso_patron += 1
		_iniciar_golpe_cercano()
		return

	# Coreografía alternada: lluvia de misiles <-> embestida giratoria
	if paso_patron % 2 == 0:
		_iniciar_salva_misiles()
	else:
		giros_pendientes = 2 if fase_2 else 0
		_cambiar_estado(Estado.TELEGRAFIA_GIRO)
	paso_patron += 1

func _iniciar_transicion_fase_2() -> void:
	transicion_fase_2_pendiente = false
	_subfase_salto = 0
	_ha_despegado = false
	_cambiar_estado(Estado.TRANSICION_FASE_2)
	anim.play("idle")
	AudioManager.reproducir_sfx("jefe_2", 2.0, 0.04)

func _procesar_transicion_fase_2(delta: float, dir_x: float) -> void:
	match _subfase_salto:
		0:
			# Preparación rápida antes de saltar hacia arriba
			velocity.x = 0.0
			_aplicar_gravedad(delta)
			_mirar_hacia(dir_x)
			var pulso: float = 0.5 + 0.5 * sin(tiempo_estado * 32.0)
			modulate = _color_base.lerp(Color(1.8, 0.35, 0.25, 1.0), pulso)
			if tiempo_estado >= 0.35:
				modulate = _color_base
				_subfase_salto = 1
				_ha_despegado = false
				velocity.y = -salto_fase_2
				velocity.x = dir_x * 260.0
				anim.play("giro")
				colision_dano.disabled = false
				ya_golpeo_en_este_ataque = false
		1:
			# En el aire girando: sube alto y cae con gravedad
			velocity.y = minf(velocity.y + gravedad * delta, caida_maxima)
			if not is_on_floor():
				_ha_despegado = true
			elif _ha_despegado and velocity.y >= 0.0:
				# Aterrizaje: onda expansiva en el piso + salva de misiles de Fase 2
				velocity = Vector2.ZERO
				colision_dano.disabled = true
				_activar_onda_impacto()
				_iniciar_salva_misiles()

func _activar_onda_impacto() -> void:
	_tiempo_onda = 0.0
	queue_redraw()
	AudioManager.reproducir_sfx("jefe_1", 1.0, 0.06)
	EfectoImpacto.lanzar(self, global_position + Vector2(0.0, 520.0), "SLAM!", Color(1.0, 0.42, 0.18), 2.35, Color(1.0, 0.88, 0.3))
	if is_instance_valid(jugador):
		if jugador.has_method("sacudir_camara"):
			jugador.sacudir_camara(150.0, 0.35)
		if jugador.has_method("recibir_danio"):
			var dx: float = absf(jugador.global_position.x - global_position.x)
			var dy: float = absf(jugador.global_position.y - (global_position.y + 660.0))
			if dx <= radio_onda_fase_2 and dy <= 420.0:
				jugador.recibir_danio(dano_ataque, global_position)

func _iniciar_embestida(dir_x: float) -> void:
	direccion_giro_x = dir_x if dir_x != 0.0 else 1.0
	ya_golpeo_en_este_ataque = false
	_cambiar_estado(Estado.EMBESTIDA_GIRO)
	anim.play("giro")
	colision_dano.disabled = false
	AudioManager.reproducir_sfx("jefe_2", -1.0, 0.08)

func _iniciar_salva_misiles() -> void:
	misiles_disparados_en_salva = false
	ya_golpeo_en_este_ataque = false
	_cambiar_estado(Estado.DISPARO_MISILES)
	anim.play("ataque")
	AudioManager.reproducir_sfx("jefe_1", -2.0, 0.08)

func _iniciar_golpe_cercano() -> void:
	ya_golpeo_en_este_ataque = false
	_cambiar_estado(Estado.GOLPE_CERCANO)
	anim.play("idle")

func _entrar_recuperacion() -> void:
	_cambiar_estado(Estado.RECUPERACION)
	anim.play("idle")

func _lanzar_salva_misiles() -> void:
	if misiles_disparados_en_salva or not is_instance_valid(jugador):
		return
	misiles_disparados_en_salva = true

	var cantidad: int = cantidad_misiles_fase_2 if fase_2 else cantidad_misiles_fase_1
	var objetivos_x: Array[float] = _calcular_objetivos_misiles(cantidad)
	var aviso: float = tiempo_aviso_misil * (0.84 if fase_2 else 1.0)
	var escena_destino: Node = get_tree().current_scene if get_tree().current_scene != null else get_parent()

	for i: int in objetivos_x.size():
		if not is_inside_tree() or vida <= 0.0 or not is_instance_valid(jugador):
			return

		var objetivo_x: float = objetivos_x[i]
		if i > 0 and i % 3 == 0:
			objetivo_x = jugador.global_position.x + randf_range(-140.0, 140.0)
		var punto_suelo: Vector2 = _buscar_suelo(objetivo_x)

		# Señal de peligro en el piso antes del impacto
		var marcador: Node2D = marcador_scene.instantiate() as Node2D
		escena_destino.add_child(marcador)
		marcador.global_position = punto_suelo
		if marcador.has_method("configurar"):
			marcador.configurar(ancho_peligro_misil, aviso)

		# Misil disparado hacia arriba desde las tenazas-mortero
		var lado_tenaza: float = -1.0 if i % 2 == 0 else 1.0
		var boca_tenaza: Vector2 = global_position + Vector2(lado_tenaza * 580.0, -720.0)
		var misil: Area2D = misil_scene.instantiate() as Area2D
		escena_destino.add_child(misil)
		misil.global_position = boca_tenaza
		if misil.has_method("configurar"):
			misil.configurar(punto_suelo, marcador, dano_misil, aviso)

		if i < objetivos_x.size() - 1:
			await get_tree().create_timer(0.10 if fase_2 else 0.14).timeout

func _calcular_objetivos_misiles(cantidad: int) -> Array[float]:
	var resultado: Array[float] = []
	var pos_x: float = jugador.global_position.x
	var vel_x: float = jugador.velocity.x if "velocity" in jugador else 0.0
	var pred_x: float = pos_x + clampf(vel_x * 0.38, -560.0, 560.0)

	# Primeros misiles: persiguen posición actual y futura del jugador; los demás saturan la zona
	for i: int in cantidad:
		if i == 0:
			resultado.append(pos_x)
		elif i == 1:
			resultado.append(pred_x)
		elif i % 3 == 0 and is_instance_valid(jugador):
			# Re-trackea al jugador conforme avanza la ráfaga
			resultado.append(jugador.global_position.x + randf_range(-180.0, 180.0))
		else:
			var paso_lado: float = float(floori((i + 1) * 0.5)) * 390.0
			var signo: float = -1.0 if i % 2 == 0 else 1.0
			resultado.append(pred_x + signo * paso_lado + randf_range(-110.0, 110.0))
	return resultado

func _buscar_suelo(objetivo_x: float) -> Vector2:
	var y_referencia: float = jugador.global_position.y if is_instance_valid(jugador) else global_position.y
	var desde := Vector2(objetivo_x, y_referencia - 80.0)
	var hasta := Vector2(objetivo_x, y_referencia + 2600.0)
	var consulta := PhysicsRayQueryParameters2D.create(desde, hasta, 8)
	consulta.exclude = [get_rid()]
	var choque: Dictionary = get_world_2d().direct_space_state.intersect_ray(consulta)
	if not choque.is_empty():
		return choque.position
	return Vector2(objetivo_x, y_referencia + 240.0)

func _draw() -> void:
	if _tiempo_onda >= 0.0:
		var t_o: float = clampf(_tiempo_onda / DURACION_ONDA, 0.0, 1.0)
		var radio_actual: float = lerpf(220.0, radio_onda_fase_2, t_o)
		var alpha_o: float = 1.0 - t_o
		var centro_suelo := Vector2(0.0, 820.0)
		draw_line(
			centro_suelo + Vector2(-radio_actual, 0.0),
			centro_suelo + Vector2(radio_actual, 0.0),
			Color(1.0, 0.35, 0.15, 0.9 * alpha_o),
			36.0 * alpha_o
		)
		draw_arc(centro_suelo, radio_actual, PI, TAU, 36, Color(1.0, 0.65, 0.25, 0.75 * alpha_o), 24.0 * alpha_o)

	if estado != Estado.TELEGRAFIA_GIRO or not is_instance_valid(jugador):
		return
	var dir_x: float = signf(jugador.global_position.x - global_position.x)
	if dir_x == 0.0:
		dir_x = 1.0
	var progreso: float = clampf(tiempo_estado / (0.48 if fase_2 else 0.68), 0.0, 1.0)
	var inicio := Vector2(dir_x * 650.0, 0.0)
	var fin := Vector2(dir_x * (1200.0 + 500.0 * progreso), 0.0)
	var color_flecha := Color(1.0, 0.3, 0.15, 0.55 + 0.4 * progreso)
	draw_line(inicio, fin, color_flecha, 28.0)
	var punta := PackedVector2Array([
		fin + Vector2(dir_x * 110.0, 0.0),
		fin + Vector2(-dir_x * 70.0, -85.0),
		fin + Vector2(-dir_x * 70.0, 85.0)
	])
	draw_colored_polygon(punta, color_flecha)

func _on_timer_timeout() -> void:
	pass

func _on_animated_sprite_2d_frame_changed() -> void:
	if anim.animation == "ataque":
		if estado == Estado.DISPARO_MISILES:
			colision_dano.disabled = true
			if anim.frame == 3:
				_lanzar_salva_misiles()
		elif estado == Estado.GOLPE_CERCANO:
			var ultimo_frame: int = anim.sprite_frames.get_frame_count("ataque") - 1
			colision_dano.disabled = (anim.frame < ultimo_frame - 1)
		else:
			colision_dano.disabled = true
	elif anim.animation == "giro" and (estado == Estado.EMBESTIDA_GIRO or (estado == Estado.TRANSICION_FASE_2 and _subfase_salto == 1)):
		colision_dano.disabled = false
	else:
		colision_dano.disabled = true

func _on_animated_sprite_2d_animation_finished() -> void:
	if anim.animation == "ataque":
		colision_dano.disabled = true
		if estado == Estado.DISPARO_MISILES or estado == Estado.GOLPE_CERCANO:
			_entrar_recuperacion()

func _on_zona_dano_body_entered(body: Node2D) -> void:
	if ya_golpeo_en_este_ataque:
		return

	if body.is_in_group("jugadores") and body.has_method("recibir_danio"):
		EfectoImpacto.lanzar(self, body.global_position + Vector2(0.0, -80.0), "SMASH!", Color(1.0, 0.35, 0.2), 1.9, Color(1.0, 0.85, 0.25))
		body.recibir_danio(dano_ataque, global_position)
		ya_golpeo_en_este_ataque = true

func recibir_danio(cantidad: float) -> void:
	if vida <= 0.0:
		return
	if estado == Estado.DORMIDO:
		_activar_combate()
	vida = maxf(vida - cantidad, 0.0)
	AudioManager.reproducir_sfx("danio_enemigo", -1.0, 0.08)
	if barra_vida:
		barra_vida.value = vida

	if not fase_2 and vida > 0.0 and vida <= vida_maxima * 0.5:
		fase_2 = true
		transicion_fase_2_pendiente = true
		_color_base = Color(1.22, 0.78, 0.78, 1.0)
		if estado == Estado.ACECHANDO or estado == Estado.RECUPERACION:
			_iniciar_transicion_fase_2()

	if vida <= 0.0:
		morir()
		return

	modulate = Color(3, 3, 3, 1)
	await get_tree().create_timer(0.1).timeout
	if is_inside_tree() and estado != Estado.TELEGRAFIA_GIRO:
		modulate = _color_base

func aplicar_knockback(impulso: Vector2) -> void:
	if vida <= 0.0:
		return
	# El jefe es pesado: solo cede un pequeño retroceso cuando no embiste ni salta
	if estado == Estado.ACECHANDO or estado == Estado.RECUPERACION:
		velocity.x += impulso.x * 0.28

func morir() -> void:
	SaveManager.registrar_enemigo_derrotado(self)
	EfectoImpacto.lanzar(self, global_position, "K.O.!!", Color(1.0, 0.88, 0.25), 2.8, Color(1.0, 0.35, 0.2))
	if is_instance_valid(jugador) and jugador.has_method("sacudir_camara"):
		jugador.sacudir_camara(185.0, 0.45)
	set_physics_process(false)
	colision_dano.set_deferred("disabled", true)
	if barra_hud:
		barra_hud.visible = false
	AudioManager.reproducir_sfx("jefe_2", 1.0, 0.05)
	AudioManager.reproducir_musica_exploracion()
	queue_free()
