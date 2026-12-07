extends CharacterBody2D

enum Estado {
	DORMIDO,
	ACECHANDO,
	TELEGRAFIA_GIRO,
	EMBESTIDA_GIRO,
	DISPARO_MISILES,
	GOLPE_CERCANO,
	TRANSICION_FASE_2,
	ARMADURA_INVULNERABLE,
	RECUPERACION,
	MURIENDO
}

const RESTO_JEFE_SCRIPT: GDScript = preload("res://scripts/enemies/resto_jefe.gd")
const TEXTURAS_RESTOS: Array[Texture2D] = [
	preload("res://assets/sprites/enemies/boss1Assets/restos/resto_tenaza_izq.png"),
	preload("res://assets/sprites/enemies/boss1Assets/restos/resto_tenaza_der.png"),
	preload("res://assets/sprites/enemies/boss1Assets/restos/resto_caparazon.png"),
	preload("res://assets/sprites/enemies/boss1Assets/restos/resto_rostro.png"),
	preload("res://assets/sprites/enemies/boss1Assets/restos/resto_pata_1.png"),
	preload("res://assets/sprites/enemies/boss1Assets/restos/resto_pata_2.png"),
]

# 4 umbrales de vida en los que se activa la fase de armadura invulnerable de 20s
const UMBRALES_ARMADURA: Array[float] = [0.80, 0.60, 0.40, 0.20]

@export_group("Estadísticas")
@export var vida: float = 700.0
@export var dano_ataque: float = 120.0
@export var dano_misil: float = 105.0
@export var velocidad: float = 560.0
@export var velocidad_giro: float = 2250.0
@export var gravedad: float = 3200.0
@export var caida_maxima: float = 3400.0
@export var salto_fase_2: float = 2500.0
@export var radio_onda_fase_2: float = 1080.0
@export var rango_activacion: float = 4800.0
@export var distancia_optima: float = 1500.0
@export var distancia_cercana: float = 920.0

@export_group("Fase 2 (Velocidad)")
@export var multiplicador_velocidad_fase_2: float = 1.75
@export var multiplicador_giro_fase_2: float = 1.75
@export var multiplicador_anim_fase_2: float = 1.75
@export var multiplicador_ritmo_ataque_fase_2: float = 1.75

@export_group("Armadura Invulnerable")
@export var duracion_armadura: float = 20.0
@export var radio_onda_armadura: float = 1150.0
@export var golpes_romper_armadura: int = 8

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
@onready var barra_dano: ProgressBar = get_node_or_null("BarraJefe/Marco/BarraDano")
@onready var label_estado_jefe: Label = get_node_or_null("BarraJefe/Marco/EstadoJefe")
@onready var label_hp: Label = get_node_or_null("BarraJefe/Marco/BarraVida/TextoHP")

var vida_maxima: float = 700.0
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

# Capa frontal para dibujar flecha gigante de carga, coraza invulnerable, ondas y explosiones por delante
var _capa_efectos_jefe: Node2D = null

# Variables para el salto de transición a Fase 2 y onda expansiva
var _subfase_salto: int = 0
var _ha_despegado: bool = false
var _tiempo_onda: float = -1.0
var _radio_onda_actual: float = 1080.0
const DURACION_ONDA: float = 0.48

# Variables de las 4 fases de Armadura Invulnerable (20s o rompible tras 8 golpes)
var _indice_armadura: int = 0
var _armadura_pendiente: bool = false
var _flash_rebote_armadura: float = 0.0
var _timer_oleada_armadura: float = 0.0
var _timer_onda_armadura: float = 0.0
var _oleadas_armadura_lanzadas: int = 0
var _recuperacion_tras_armadura: bool = false
var _armadura_quebrada_por_golpes: bool = false
var _golpes_armadura: int = 0
var _grietas_armadura: Array[PackedVector2Array] = []
var _tiempo_estallido_armadura: float = -1.0
var _fill_barra_normal: StyleBoxFlat = null
var _fill_barra_armadura: StyleBoxFlat = null

# Variables de la secuencia dramática de muerte + explosión final
var _muriendo: bool = false
var _explosion_final_hecha: bool = false
var _tiempo_muerte: float = 0.0
var _timer_mini_explosion: float = 0.0
var _tiempo_explosion_final: float = -1.0
var _mini_explosiones: Array[Dictionary] = []
var _anim_pos_base: Vector2 = Vector2.ZERO

func _ready() -> void:
	add_to_group("enemigos")
	motion_mode = MOTION_MODE_GROUNDED
	floor_max_angle = deg_to_rad(50.0)
	vida_maxima = vida
	colision_dano.disabled = true
	if anim:
		_anim_pos_base = anim.position
		anim.play("idle")

	# Capa frontal dedicada para los VFX del jefe
	_capa_efectos_jefe = Node2D.new()
	_capa_efectos_jefe.name = "CapaEfectosJefe"
	_capa_efectos_jefe.z_index = 6
	_capa_efectos_jefe.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_capa_efectos_jefe)
	_capa_efectos_jefe.draw.connect(_dibujar_efectos_frente)

	# Configurar barra de jefe mejorada (normal + estilo blindado dorado)
	if barra_hud:
		barra_hud.visible = false
	if barra_vida:
		barra_vida.max_value = vida_maxima
		barra_vida.value = vida
		var st_actual: StyleBox = barra_vida.get_theme_stylebox("fill")
		if st_actual is StyleBoxFlat:
			_fill_barra_normal = (st_actual as StyleBoxFlat).duplicate() as StyleBoxFlat
		else:
			_fill_barra_normal = StyleBoxFlat.new()
			_fill_barra_normal.bg_color = Color(0.84, 0.19, 0.14, 1.0)
		_fill_barra_armadura = _fill_barra_normal.duplicate() as StyleBoxFlat
		_fill_barra_armadura.bg_color = Color(0.76, 0.66, 0.24, 1.0)
		_fill_barra_armadura.border_color = Color(1.0, 0.96, 0.62, 0.96)
	if barra_dano:
		barra_dano.max_value = vida_maxima
		barra_dano.value = vida
	_actualizar_ui_barra(0.0)
	_buscar_jugador()

func _buscar_jugador() -> void:
	jugador = get_tree().get_first_node_in_group("jugadores")
	if jugador:
		add_collision_exception_with(jugador)

func esta_invulnerable_armadura() -> bool:
	return estado == Estado.ARMADURA_INVULNERABLE or _muriendo

func _redibujar_vfx() -> void:
	if _capa_efectos_jefe != null:
		_capa_efectos_jefe.queue_redraw()

func _physics_process(delta: float) -> void:
	_actualizar_ui_barra(delta)

	# Secuencia dramática de muerte (temblor, mini-explosiones, explosión final y restos en el piso)
	if _muriendo:
		_procesar_muerte(delta)
		return

	if vida <= 0.0:
		return

	_sincronizar_velocidad_fase_2()

	if _flash_rebote_armadura > 0.0:
		_flash_rebote_armadura = maxf(_flash_rebote_armadura - delta, 0.0)
		_redibujar_vfx()

	if _tiempo_estallido_armadura >= 0.0:
		_tiempo_estallido_armadura += delta
		if _tiempo_estallido_armadura >= 0.52:
			_tiempo_estallido_armadura = -1.0
		_redibujar_vfx()

	if _tiempo_onda >= 0.0:
		_tiempo_onda += delta
		if _tiempo_onda >= DURACION_ONDA:
			_tiempo_onda = -1.0
		_redibujar_vfx()

	if not is_instance_valid(jugador):
		_buscar_jugador()
		if not jugador:
			_aplicar_gravedad(delta)
			move_and_slide()
			return

	var hacia_jugador: Vector2 = jugador.global_position - global_position
	var dist_sq: float = hacia_jugador.length_squared()

	# Si el jefe está dormido, apoyado en el suelo y lejos de la cámara, evita físicas innecesarias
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
			if _armadura_pendiente:
				_iniciar_fase_armadura()
				return
			if transicion_fase_2_pendiente:
				_iniciar_transicion_fase_2()
				return

			_mirar_hacia(dir_x)
			_aplicar_gravedad(delta)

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

			var espera_acecho: float = (0.68 / maxf(multiplicador_ritmo_ataque_fase_2, 1.0)) if fase_2 else 0.68
			if tiempo_estado >= espera_acecho:
				_elegir_siguiente_ataque(hacia_jugador, distancia)

		Estado.TELEGRAFIA_GIRO:
			velocity.x = 0.0
			_aplicar_gravedad(delta)
			_mirar_hacia(dir_x)
			if anim.animation != "idle":
				anim.play("idle")

			var duracion_telegrafia: float = _duracion_telegrafia_giro()
			var prog: float = clampf(tiempo_estado / duracion_telegrafia, 0.0, 1.0)
			# Parpadeo acelerado hacia amarillo eléctrico conforme se acerca el disparo
			var freq: float = lerpf(10.0, 46.0, prog * prog)
			var parpadeo: float = 0.5 + 0.5 * sin(tiempo_estado * freq)
			var col_aviso: Color = Color(1.5, 0.48, 0.20, 1.0).lerp(Color(1.9, 1.78, 0.32, 1.0), prog)
			modulate = _color_base.lerp(col_aviso, 0.35 + 0.65 * parpadeo)
			_redibujar_vfx()

			if tiempo_estado >= duracion_telegrafia:
				modulate = _color_base
				_iniciar_embestida(dir_x)

		Estado.EMBESTIDA_GIRO:
			var vel_carga: float = velocidad_giro * (multiplicador_giro_fase_2 if fase_2 else 1.0)
			velocity.x = direccion_giro_x * vel_carga
			_aplicar_gravedad(delta)
			move_and_slide()
			_redibujar_vfx()

			var dur_max_giro: float = (1.05 / maxf(multiplicador_giro_fase_2, 1.0)) if fase_2 else 1.05
			if is_on_wall() or tiempo_estado >= dur_max_giro:
				colision_dano.set_deferred("disabled", true)
				if _armadura_pendiente:
					_iniciar_fase_armadura()
					return
				if giros_pendientes > 0 and is_instance_valid(jugador):
					giros_pendientes -= 1
					_cambiar_estado(Estado.TELEGRAFIA_GIRO)
				else:
					_entrar_recuperacion(false)
			return

		Estado.DISPARO_MISILES:
			velocity.x = 0.0
			_aplicar_gravedad(delta)
			if not misiles_disparados_en_salva:
				_mirar_hacia(dir_x)

		Estado.GOLPE_CERCANO:
			velocity.x = 0.0
			_aplicar_gravedad(delta)
			var duracion_aviso_golpe: float = (0.48 / maxf(multiplicador_ritmo_ataque_fase_2, 1.0)) if fase_2 else 0.48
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

		Estado.ARMADURA_INVULNERABLE:
			_procesar_fase_armadura(delta, dir_x)
			move_and_slide()
			return

		Estado.RECUPERACION:
			velocity.x = 0.0
			_aplicar_gravedad(delta)
			if anim.animation != "idle":
				anim.play("idle")
			if _armadura_pendiente and tiempo_estado >= 0.22:
				_iniciar_fase_armadura()
				return
			if transicion_fase_2_pendiente and tiempo_estado >= 0.25:
				_iniciar_transicion_fase_2()
				return
			var rec_normal: float = (1.05 / maxf(multiplicador_ritmo_ataque_fase_2, 1.0)) if fase_2 else 1.05
			var duracion_rec: float = 3.2 if _armadura_quebrada_por_golpes else (2.2 if _recuperacion_tras_armadura else rec_normal)
			if tiempo_estado >= duracion_rec:
				_recuperacion_tras_armadura = false
				_armadura_quebrada_por_golpes = false
				_cambiar_estado(Estado.ACECHANDO)

	move_and_slide()

func _sincronizar_velocidad_fase_2() -> void:
	if _muriendo:
		return
	if fase_2:
		_color_base = Color(1.26, 0.72, 0.70, 1.0)
		if anim and not is_equal_approx(anim.speed_scale, multiplicador_anim_fase_2):
			anim.speed_scale = multiplicador_anim_fase_2
	else:
		if anim and not is_equal_approx(anim.speed_scale, 1.0):
			anim.speed_scale = 1.0

func _duracion_telegrafia_giro() -> float:
	return (1.35 / maxf(multiplicador_ritmo_ataque_fase_2, 1.0)) if fase_2 else 1.35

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
	colision_dano.set_deferred("disabled", true)
	modulate = _color_base
	_redibujar_vfx()

func _velocidad_actual() -> float:
	return velocidad * (multiplicador_velocidad_fase_2 if fase_2 else 1.0)

func _mirar_hacia(dir_x: float) -> void:
	if absf(dir_x) <= 0.05:
		return
	var mirar_izquierda: bool = dir_x < 0.0
	if invertir_mirada:
		mirar_izquierda = not mirar_izquierda
	anim.flip_h = mirar_izquierda
	zona_dano.scale.x = -absf(zona_dano.scale.x) if mirar_izquierda else absf(zona_dano.scale.x)

func _elegir_siguiente_ataque(hacia_jugador: Vector2, distancia: float) -> void:
	if hacia_jugador.y < -450.0:
		paso_patron += 1
		_iniciar_salva_misiles()
		return

	if distancia <= distancia_cercana and paso_patron % 2 == 0:
		paso_patron += 1
		_iniciar_golpe_cercano()
		return

	if paso_patron % 2 == 0:
		_iniciar_salva_misiles()
	else:
		giros_pendientes = 2 if fase_2 else 0
		_cambiar_estado(Estado.TELEGRAFIA_GIRO)
	paso_patron += 1

# ==============================================================================
# FASES DE ARMADURA INVULNERABLE (4 VECES · 20 SEGUNDOS · DIFICULTAD CRECIENTE)
# ==============================================================================
func _iniciar_fase_armadura() -> void:
	_armadura_pendiente = false
	_timer_oleada_armadura = 0.65
	_timer_onda_armadura = 3.2
	_oleadas_armadura_lanzadas = 0
	_golpes_armadura = 0
	_grietas_armadura.clear()
	_armadura_quebrada_por_golpes = false
	_flash_rebote_armadura = 0.35
	_cambiar_estado(Estado.ARMADURA_INVULNERABLE)
	anim.play("idle")
	velocity.x = 0.0

	AudioManager.reproducir_sfx("jefe_2", 2.0, 0.05)
	EfectoImpacto.lanzar(self, global_position + Vector2(0.0, -560.0), "¡CORAZA ACTIVA!", Color(0.96, 0.86, 0.34), 2.3, Color(0.55, 0.92, 0.98))
	if is_instance_valid(jugador):
		if jugador.has_method("sacudir_camara"):
			jugador.sacudir_camara(130.0, 0.32)
		# Si Walter estaba pegado al jefe al blindarse, lo repele limpiamente
		if global_position.distance_to(jugador.global_position) < 950.0:
			_repeler_jugador_armadura()

	if barra_vida and _fill_barra_armadura:
		barra_vida.add_theme_stylebox_override("fill", _fill_barra_armadura)
	_redibujar_vfx()

func _procesar_fase_armadura(delta: float, dir_x: float) -> void:
	# Inmóvil en el sitio mientras dura la armadura de 20s
	velocity.x = 0.0
	_aplicar_gravedad(delta)
	_mirar_hacia(dir_x)
	if anim.animation != "idle":
		anim.play("idle")

	var prog: float = clampf(tiempo_estado / maxf(duracion_armadura, 1.0), 0.0, 1.0)
	var nivel_fase: int = clampi(_indice_armadura, 1, 4)

	# Tinte metálico que se recalienta en los últimos segundos
	var pulso_calor: float = 0.5 + 0.5 * sin(tiempo_estado * lerpf(6.0, 26.0, prog * prog))
	var col_metal := Color(0.76, 0.82, 0.92, 1.0)
	if prog > 0.72:
		col_metal = col_metal.lerp(Color(1.45, 1.15, 0.55, 1.0), (prog - 0.72) / 0.28 * pulso_calor)
	modulate = col_metal
	_redibujar_vfx()

	# Si el jugador intenta quedarse pegado dentro del jefe blindado, lo empuja (pero deja espacio para golpear el escudo)
	if is_instance_valid(jugador):
		var dist_j: float = global_position.distance_to(jugador.global_position)
		if dist_j < 620.0:
			_repeler_jugador_armadura()

	# Oleadas de proyectiles cada vez más rápidas, densas y difíciles a medida que pasan los 20s
	_timer_oleada_armadura -= delta
	if _timer_oleada_armadura <= 0.0:
		_oleadas_armadura_lanzadas += 1
		_lanzar_oleada_armadura(prog, nivel_fase)
		var intervalo: float = lerpf(2.25, 1.08, prog) - float(nivel_fase - 1) * 0.08
		_timer_oleada_armadura = maxf(intervalo, 0.88)

	# Ondas sísmicas periódicas alrededor del jefe (más frecuentes al final de los 20s)
	_timer_onda_armadura -= delta
	if _timer_onda_armadura <= 0.0:
		_activar_onda_impacto(radio_onda_armadura, "¡PULSO!")
		_timer_onda_armadura = lerpf(4.4, 2.35, prog)

	# Fin de los 20 segundos: la coraza cede y el jefe se calma
	if tiempo_estado >= duracion_armadura:
		_terminar_fase_armadura()

func _lanzar_oleada_armadura(prog: float, nivel_fase: int) -> void:
	if not is_instance_valid(jugador) or not is_inside_tree() or _muriendo:
		return

	# Cantidad crece con el tiempo transcurrido (de 3-4 al inicio hasta 8-10 al final de los 20s)
	var cantidad: int = int(round(lerpf(3.0, 8.0, prog))) + (1 if nivel_fase >= 3 else 0)
	var aviso: float = clampf(lerpf(0.95, 0.60, prog) - float(nivel_fase - 1) * 0.03, 0.52, 0.96)
	var cadencia: float = lerpf(0.14, 0.075, prog)
	var escena_destino: Node = get_tree().current_scene if get_tree().current_scene != null else get_parent()

	# Alternar entre persecución directa y barrido en alfombra alrededor del jugador
	var modo_barrido: bool = (_oleadas_armadura_lanzadas % 2 == 0) and prog >= 0.25
	var pos_base_x: float = jugador.global_position.x
	var dir_barrido: float = 1.0 if (_oleadas_armadura_lanzadas % 4 == 0) else -1.0

	AudioManager.reproducir_sfx("jefe_1", -3.0, 0.12)

	for i: int in cantidad:
		if not is_inside_tree() or _muriendo or estado != Estado.ARMADURA_INVULNERABLE or not is_instance_valid(jugador):
			return

		var objetivo_x: float
		if modo_barrido:
			var centro_i: float = float(i) - float(cantidad - 1) * 0.5
			objetivo_x = pos_base_x + dir_barrido * centro_i * lerpf(380.0, 310.0, prog) + randf_range(-70.0, 70.0)
			# Cada 3er misil re-fija sobre el jugador para evitar puntos seguros estáticos
			if i % 3 == 1:
				objetivo_x = jugador.global_position.x + randf_range(-120.0, 120.0)
		else:
			if i == 0:
				objetivo_x = jugador.global_position.x
			elif i == 1:
				var vx: float = jugador.velocity.x if "velocity" in jugador else 0.0
				objetivo_x = jugador.global_position.x + clampf(vx * 0.42, -520.0, 520.0)
			elif i % 2 == 0:
				objetivo_x = jugador.global_position.x + randf_range(-240.0, 240.0)
			else:
				var signo: float = -1.0 if (i % 4 == 1) else 1.0
				objetivo_x = jugador.global_position.x + signo * randf_range(340.0, 820.0)

		var punto_suelo: Vector2 = _buscar_suelo(objetivo_x)
		var marcador: Node2D = marcador_scene.instantiate() as Node2D
		escena_destino.add_child(marcador)
		marcador.global_position = punto_suelo
		if marcador.has_method("configurar"):
			marcador.configurar(ancho_peligro_misil, aviso)

		var lado_tenaza: float = -1.0 if i % 2 == 0 else 1.0
		var boca_tenaza: Vector2 = global_position + Vector2(lado_tenaza * 580.0, -720.0)
		var misil: Area2D = misil_scene.instantiate() as Area2D
		escena_destino.add_child(misil)
		misil.global_position = boca_tenaza
		if misil.has_method("configurar"):
			misil.configurar(punto_suelo, marcador, dano_misil, aviso)

		if i < cantidad - 1:
			await get_tree().create_timer(cadencia).timeout

func _terminar_fase_armadura(quebrada_por_golpes: bool = false) -> void:
	_armadura_quebrada_por_golpes = quebrada_por_golpes
	_grietas_armadura.clear()
	_golpes_armadura = 0
	if barra_vida and _fill_barra_normal:
		barra_vida.add_theme_stylebox_override("fill", _fill_barra_normal)

	if quebrada_por_golpes:
		_tiempo_estallido_armadura = 0.0
		AudioManager.reproducir_sfx("jefe_2", 3.0, 0.05)
		AudioManager.reproducir_sfx("danio_enemigo", 3.0, 0.05)
		EfectoImpacto.lanzar(self, global_position + Vector2(0.0, -560.0), "¡ESCUDO QUEBRADO!", Color(0.38, 1.0, 0.90), 2.55, Color(1.0, 0.92, 0.30))
		if is_instance_valid(jugador) and jugador.has_method("sacudir_camara"):
			jugador.sacudir_camara(175.0, 0.38)
	else:
		AudioManager.reproducir_sfx("danio_enemigo", 2.0, 0.05)
		EfectoImpacto.lanzar(self, global_position + Vector2(0.0, -560.0), "¡CORAZA ROTA!", Color(0.42, 1.0, 0.78), 2.2, Color(1.0, 0.92, 0.38))
		if is_instance_valid(jugador) and jugador.has_method("sacudir_camara"):
			jugador.sacudir_camara(110.0, 0.25)

	_entrar_recuperacion(true)

func _generar_grieta_armadura(origen_impacto: Vector2) -> void:
	var centro_arm := Vector2(0.0, 40.0)
	var dir_base: Vector2 = (origen_impacto - global_position).normalized()
	if dir_base == Vector2.ZERO:
		dir_base = Vector2.RIGHT.rotated(randf_range(0.0, TAU))
	var ang_impacto: float = dir_base.angle() + randf_range(-0.42, 0.42)
	var desgaste: float = clampf(float(_golpes_armadura) / float(maxi(golpes_romper_armadura, 1)), 0.0, 1.0)
	var largo_grieta: float = lerpf(320.0, 920.0, desgaste)

	# Grieta principal quebrada avanzando desde el borde del escudo hacia el centro
	var p_actual: Vector2 = centro_arm + Vector2.RIGHT.rotated(ang_impacto) * 955.0
	var dir_hacia_centro: Vector2 = (centro_arm - p_actual).normalized()
	var trazo := PackedVector2Array([p_actual])
	var segmentos: int = 4 + int(_golpes_armadura >= 4)
	for s: int in segmentos:
		var ang_desvio: float = dir_hacia_centro.angle() + randf_range(-0.62, 0.62)
		var paso: float = (largo_grieta / float(segmentos)) * randf_range(0.75, 1.25)
		p_actual += Vector2.RIGHT.rotated(ang_desvio) * paso
		trazo.append(p_actual)
	_grietas_armadura.append(trazo)

	# A partir del 3.er golpe salen ramificaciones secundarias más notorias
	if _golpes_armadura >= 3 and trazo.size() >= 3:
		var rama := PackedVector2Array([trazo[2]])
		var ang_r: float = dir_hacia_centro.angle() + (1.05 if _golpes_armadura % 2 == 0 else -1.05) + randf_range(-0.25, 0.25)
		var p_r: Vector2 = trazo[2]
		for _k: int in 2:
			p_r += Vector2.RIGHT.rotated(ang_r + randf_range(-0.4, 0.4)) * randf_range(140.0, 260.0)
			rama.append(p_r)
		_grietas_armadura.append(rama)

func _repeler_jugador_armadura() -> void:
	if not is_instance_valid(jugador):
		return
	var dir_fuera: float = signf(jugador.global_position.x - global_position.x)
	if dir_fuera == 0.0:
		dir_fuera = -1.0
	if "velocity" in jugador:
		jugador.velocity.x = dir_fuera * 1020.0
		jugador.velocity.y = minf(jugador.velocity.y, -340.0)
	if "tiempo_bloqueo_control" in jugador:
		jugador.tiempo_bloqueo_control = maxf(float(jugador.tiempo_bloqueo_control), 0.14)

func _iniciar_transicion_fase_2() -> void:
	transicion_fase_2_pendiente = false
	_subfase_salto = 0
	_ha_despegado = false
	_sincronizar_velocidad_fase_2()
	_cambiar_estado(Estado.TRANSICION_FASE_2)
	anim.play("idle")
	AudioManager.reproducir_sfx("jefe_2", 2.5, 0.04)
	EfectoImpacto.lanzar(self, global_position + Vector2(0.0, -560.0), "¡FASE II!", Color(1.0, 0.30, 0.16), 2.6, Color(1.0, 0.90, 0.30))
	if is_instance_valid(jugador) and jugador.has_method("sacudir_camara"):
		jugador.sacudir_camara(145.0, 0.34)

func _procesar_transicion_fase_2(delta: float, dir_x: float) -> void:
	match _subfase_salto:
		0:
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
				colision_dano.set_deferred("disabled", false)
				ya_golpeo_en_este_ataque = false
		1:
			velocity.y = minf(velocity.y + gravedad * delta, caida_maxima)
			if not is_on_floor():
				_ha_despegado = true
			elif _ha_despegado and velocity.y >= 0.0:
				velocity = Vector2.ZERO
				colision_dano.set_deferred("disabled", true)
				_activar_onda_impacto(radio_onda_fase_2, "SLAM!")
				_iniciar_salva_misiles()

func _activar_onda_impacto(radio_onda: float = -1.0, texto_fx: String = "SLAM!") -> void:
	_radio_onda_actual = radio_onda if radio_onda > 0.0 else radio_onda_fase_2
	_tiempo_onda = 0.0
	_redibujar_vfx()
	AudioManager.reproducir_sfx("jefe_1", 1.0, 0.06)
	EfectoImpacto.lanzar(self, global_position + Vector2(0.0, 520.0), texto_fx, Color(1.0, 0.42, 0.18), 2.35, Color(1.0, 0.88, 0.3))
	if is_instance_valid(jugador):
		if jugador.has_method("sacudir_camara"):
			jugador.sacudir_camara(150.0, 0.35)
		if jugador.has_method("recibir_danio"):
			var dx: float = absf(jugador.global_position.x - global_position.x)
			var dy: float = absf(jugador.global_position.y - (global_position.y + 660.0))
			if dx <= _radio_onda_actual and dy <= 440.0:
				jugador.recibir_danio(dano_ataque, global_position)

func _iniciar_embestida(dir_x: float) -> void:
	direccion_giro_x = dir_x if dir_x != 0.0 else 1.0
	ya_golpeo_en_este_ataque = false
	_cambiar_estado(Estado.EMBESTIDA_GIRO)
	anim.play("giro")
	colision_dano.set_deferred("disabled", false)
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

func _entrar_recuperacion(tras_armadura: bool = false) -> void:
	_recuperacion_tras_armadura = tras_armadura
	_cambiar_estado(Estado.RECUPERACION)
	anim.play("idle")

func _lanzar_salva_misiles() -> void:
	if misiles_disparados_en_salva or not is_instance_valid(jugador):
		return
	misiles_disparados_en_salva = true

	var cantidad: int = cantidad_misiles_fase_2 if fase_2 else cantidad_misiles_fase_1
	var objetivos_x: Array[float] = _calcular_objetivos_misiles(cantidad)
	var aviso: float = tiempo_aviso_misil * (0.74 if fase_2 else 1.0)
	var escena_destino: Node = get_tree().current_scene if get_tree().current_scene != null else get_parent()

	for i: int in objetivos_x.size():
		if not is_inside_tree() or vida <= 0.0 or _muriendo or estado == Estado.ARMADURA_INVULNERABLE or not is_instance_valid(jugador):
			return

		var objetivo_x: float = objetivos_x[i]
		if i > 0 and i % 3 == 0:
			objetivo_x = jugador.global_position.x + randf_range(-140.0, 140.0)
		var punto_suelo: Vector2 = _buscar_suelo(objetivo_x)

		var marcador: Node2D = marcador_scene.instantiate() as Node2D
		escena_destino.add_child(marcador)
		marcador.global_position = punto_suelo
		if marcador.has_method("configurar"):
			marcador.configurar(ancho_peligro_misil, aviso)

		var lado_tenaza: float = -1.0 if i % 2 == 0 else 1.0
		var boca_tenaza: Vector2 = global_position + Vector2(lado_tenaza * 580.0, -720.0)
		var misil: Area2D = misil_scene.instantiate() as Area2D
		escena_destino.add_child(misil)
		misil.global_position = boca_tenaza
		if misil.has_method("configurar"):
			misil.configurar(punto_suelo, marcador, dano_misil, aviso)

		if i < objetivos_x.size() - 1:
			var intervalo_m: float = (0.14 / maxf(multiplicador_ritmo_ataque_fase_2, 1.0)) if fase_2 else 0.14
			await get_tree().create_timer(intervalo_m).timeout

func _calcular_objetivos_misiles(cantidad: int) -> Array[float]:
	var resultado: Array[float] = []
	var pos_x: float = jugador.global_position.x
	var vel_x: float = jugador.velocity.x if "velocity" in jugador else 0.0
	var pred_x: float = pos_x + clampf(vel_x * 0.38, -560.0, 560.0)

	for i: int in cantidad:
		if i == 0:
			resultado.append(pos_x)
		elif i == 1:
			resultado.append(pred_x)
		elif i % 3 == 0 and is_instance_valid(jugador):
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

# ==============================================================================
# DIBUJO DE VFX FRONTALES (FLECHA GIGANTE, ARMADURA, ONDAS Y EXPLOSIONES)
# ==============================================================================
func _dibujar_efectos_frente() -> void:
	if _capa_efectos_jefe == null:
		return
	var canvas: Node2D = _capa_efectos_jefe
	var aa: bool = Settings == null or not Settings.es_dispositivo_movil()

	# 1. Onda expansiva en el piso (Fase 2 o pulso de armadura)
	if _tiempo_onda >= 0.0:
		var t_o: float = clampf(_tiempo_onda / DURACION_ONDA, 0.0, 1.0)
		var radio_actual: float = lerpf(240.0, _radio_onda_actual, t_o)
		var alpha_o: float = 1.0 - t_o
		var centro_suelo := Vector2(0.0, 820.0)
		canvas.draw_line(
			centro_suelo + Vector2(-radio_actual, 0.0),
			centro_suelo + Vector2(radio_actual, 0.0),
			Color(1.0, 0.42, 0.14, 0.92 * alpha_o),
			44.0 * alpha_o,
			aa
		)
		canvas.draw_arc(centro_suelo, radio_actual, PI, TAU, 32, Color(1.0, 0.78, 0.25, 0.8 * alpha_o), 28.0 * alpha_o, aa)

	# 2. Coraza / Armadura Invulnerable visible sobre el jefe (con desgaste progresivo por cada golpe 1..8)
	if estado == Estado.ARMADURA_INVULNERABLE:
		var prog_a: float = clampf(tiempo_estado / maxf(duracion_armadura, 1.0), 0.0, 1.0)
		var desgaste: float = clampf(float(_golpes_armadura) / float(maxi(golpes_romper_armadura, 1)), 0.0, 1.0)
		var estres: float = maxf(prog_a, desgaste)
		var pulso_a: float = 0.5 + 0.5 * sin(tiempo_estado * lerpf(5.0, 28.0, estres * estres))
		var flash_hit: float = clampf(_flash_rebote_armadura / 0.25, 0.0, 1.0)

		# Temblor y fatiga estructural del escudo cuanto más dañado está
		var jitter_arm := Vector2.ZERO
		if desgaste >= 0.5 or flash_hit > 0.05:
			var amp_j: float = desgaste * 26.0 + flash_hit * 34.0
			jitter_arm = Vector2(randf_range(-amp_j, amp_j), randf_range(-amp_j, amp_j))
		var centro_arm := Vector2(0.0, 40.0) + jitter_arm
		var radio_arm: float = 980.0 + 24.0 * pulso_a

		# Color del escudo pasa de acero-oro intacto -> bronce estresado -> naranja-rojo crítico al borde de romperse
		var col_fill_sano := Color(0.55, 0.68, 0.76, 0.22)
		var col_fill_roto := Color(0.95, 0.38, 0.16, 0.28)
		var col_escudo_fill: Color = col_fill_sano.lerp(col_fill_roto, desgaste)
		col_escudo_fill.a += 0.18 * flash_hit

		var col_borde_sano := Color(0.86, 0.74, 0.30, 0.94)
		var col_borde_roto := Color(1.0, 0.42, 0.16, 0.96)
		var col_escudo_borde: Color = col_borde_sano.lerp(col_borde_roto, desgaste)
		col_escudo_borde = col_escudo_borde.lerp(Color(1.0, 0.98, 0.84, 1.0), maxf(flash_hit, estres * 0.48 * pulso_a))
		var col_tinta := Color(0.03, 0.05, 0.06, 0.88)

		# Cúpula blindada octogonal + placas metálicas remachadas
		var oct_ext := PackedVector2Array()
		var oct_int := PackedVector2Array()
		var rot_a: float = tiempo_estado * lerpf(0.22, 0.55, desgaste)
		for i: int in 9:
			var ang: float = rot_a + (TAU * float(i)) / 8.0
			# Leve deformación de vértices cuando el escudo ya está muy golpeado
			var abolladura: float = 1.0 - (0.045 * desgaste * sin(float(i) * 2.7 + float(_golpes_armadura)))
			oct_ext.append(centro_arm + Vector2.RIGHT.rotated(ang) * (radio_arm * abolladura))
			oct_int.append(centro_arm + Vector2.RIGHT.rotated(-rot_a * 1.4 + (TAU * float(i)) / 8.0) * (radio_arm * 0.82))

		canvas.draw_colored_polygon(oct_ext.slice(0, 8), col_escudo_fill)
		canvas.draw_polyline(oct_ext, col_tinta, 42.0, aa)
		canvas.draw_polyline(oct_ext, col_escudo_borde, lerpf(26.0, 18.0, desgaste), aa)
		canvas.draw_polyline(oct_int, Color(0.32, 0.76, 0.72, 0.68 * (1.0 - desgaste * 0.55)), 14.0, aa)

		# Costillas de blindaje y remaches (se van desprendiendo / apagando con el desgaste)
		var remaches_intactos: int = maxi(8 - _golpes_armadura, 1)
		for i: int in 8:
			var p_v: Vector2 = oct_ext[i]
			var p_in: Vector2 = centro_arm + (p_v - centro_arm).normalized() * (radio_arm * 0.86)
			canvas.draw_line(p_in, p_v, col_tinta, 28.0, aa)
			if i < remaches_intactos:
				canvas.draw_line(p_in, p_v, col_escudo_borde, 14.0, aa)
				canvas.draw_circle(p_v, 24.0, col_tinta)
				canvas.draw_circle(p_v, 14.0, Color(1.0, 0.92, 0.56, 0.96))
			else:
				# Remache dañado: chispa rojiza / hueco oscuro
				canvas.draw_circle(p_v, 18.0, col_tinta)
				if pulso_a > 0.45:
					canvas.draw_circle(p_v, 9.0, Color(1.0, 0.48, 0.16, 0.92))

		# Grietas progresivas acumuladas por cada golpe al escudo (resplandor incandescente interior)
		if not _grietas_armadura.is_empty():
			var ancho_grieta: float = lerpf(16.0, 32.0, desgaste)
			var col_brillo_grieta: Color = Color(1.0, 0.78, 0.25, 0.88).lerp(Color(1.0, 0.98, 0.72, 1.0), pulso_a * desgaste)
			for trazo: PackedVector2Array in _grietas_armadura:
				var trazo_mov := PackedVector2Array()
				for pt: Vector2 in trazo:
					trazo_mov.append(pt + jitter_arm)
				canvas.draw_polyline(trazo_mov, col_tinta, ancho_grieta + 14.0, aa)
				canvas.draw_polyline(trazo_mov, Color(1.0, 0.42, 0.12, 0.85), ancho_grieta, aa)
				canvas.draw_polyline(trazo_mov, col_brillo_grieta, ancho_grieta * 0.45, aa)

		# Arco de cuenta regresiva de los 20s alrededor del jefe
		var restante: float = 1.0 - prog_a
		canvas.draw_arc(centro_arm, radio_arm + 62.0, -PI * 0.5, -PI * 0.5 + TAU * restante, 40, col_escudo_borde, 18.0, aa)

	# 2b. Estallido de fragmentos al quebrar el escudo con 8 golpes
	if _tiempo_estallido_armadura >= 0.0:
		var t_s: float = clampf(_tiempo_estallido_armadura / 0.52, 0.0, 1.0)
		var fade_s: float = 1.0 - t_s
		var c_s := Vector2(0.0, 40.0)
		var r_s: float = lerpf(920.0, 1780.0, sqrt(t_s))
		canvas.draw_arc(c_s, r_s, 0.0, TAU, 32, Color(0.42, 1.0, 0.92, 0.95 * fade_s), 36.0 * fade_s + 4.0, aa)
		canvas.draw_arc(c_s, r_s * 0.84, 0.0, TAU, 28, Color(1.0, 0.90, 0.34, 0.90 * fade_s), 22.0 * fade_s + 3.0, aa)
		# 8 fragmentos del escudo saliendo despedidos hacia afuera
		for i: int in 8:
			var ang_f: float = (TAU * float(i)) / 8.0 + t_s * 0.45
			var pos_f: Vector2 = c_s + Vector2.RIGHT.rotated(ang_f) * lerpf(940.0, 1650.0, t_s)
			var dir_f: Vector2 = Vector2.RIGHT.rotated(ang_f + t_s * 2.6)
			var perp_f: Vector2 = dir_f.orthogonal()
			var frag := PackedVector2Array([
				pos_f + dir_f * 95.0,
				pos_f + perp_f * 55.0,
				pos_f - dir_f * 85.0,
				pos_f - perp_f * 45.0,
			])
			canvas.draw_colored_polygon(frag, Color(0.95, 0.78, 0.30, 0.92 * fade_s))
			canvas.draw_polyline(frag, Color(0.03, 0.05, 0.06, 0.90 * fade_s), 10.0, aa)

	# 3. Flecha de carga GIGANTE, LARGA y con PARPADEO AMARILLO ACELERADO (TELEGRAFIA_GIRO)
	if estado == Estado.TELEGRAFIA_GIRO and is_instance_valid(jugador):
		var dir_x: float = signf(jugador.global_position.x - global_position.x)
		if dir_x == 0.0:
			dir_x = 1.0
		var dur: float = _duracion_telegrafia_giro()
		var progreso: float = clampf(tiempo_estado / maxf(dur, 0.01), 0.0, 1.0)

		# Parpadeo amarillo cada vez más intenso y rápido conforme se acerca el lanzamiento
		var freq: float = lerpf(8.0, 44.0, progreso * progreso)
		var parpadeo: float = 0.5 + 0.5 * sin(tiempo_estado * freq)
		var col_naranja := Color(1.0, 0.34, 0.10, 0.82 + 0.18 * progreso)
		var col_amarillo := Color(1.0, 0.97, 0.16, 0.98)
		var factor_amarillo: float = clampf(progreso * 0.45 + parpadeo * (0.28 + 0.72 * progreso), 0.0, 1.0)
		var color_flecha: Color = col_naranja.lerp(col_amarillo, factor_amarillo)
		var color_nucleo: Color = Color(1.0, 0.99, 0.78, 0.55 + 0.45 * parpadeo)

		# Flecha mucho más grande y larga (hasta 3,550 px al frente)
		var inicio := Vector2(dir_x * 680.0, 20.0)
		var largo: float = lerpf(1500.0, 2950.0, progreso)
		var fin := Vector2(inicio.x + dir_x * largo, 20.0)
		var grosor_tallo: float = lerpf(64.0, 96.0, progreso)

		# Contorno negro de tinta para máxima legibilidad sobre cualquier fondo
		canvas.draw_line(inicio, fin, Color(0.03, 0.04, 0.04, 0.88), grosor_tallo + 28.0, aa)
		canvas.draw_line(inicio, fin, color_flecha, grosor_tallo, aa)
		canvas.draw_line(inicio + Vector2(dir_x * 20.0, 0.0), fin, color_nucleo, grosor_tallo * 0.36, aa)

		# Chevrones animados deslizándose hacia la punta de la flecha
		var cant_chev: int = 5
		for c: int in cant_chev:
			var t_c: float = fmod(float(c) / float(cant_chev) + tiempo_estado * (1.2 + 2.4 * progreso), 1.0)
			var cx_c: float = lerpf(inicio.x + dir_x * 120.0, fin.x - dir_x * 160.0, t_c)
			var p_c := PackedVector2Array([
				Vector2(cx_c + dir_x * 75.0, 20.0),
				Vector2(cx_c - dir_x * 45.0, 20.0 - grosor_tallo * 0.95),
				Vector2(cx_c - dir_x * 15.0, 20.0),
				Vector2(cx_c - dir_x * 45.0, 20.0 + grosor_tallo * 0.95),
			])
			canvas.draw_colored_polygon(p_c, Color(1.0, 0.99, 0.72, 0.65 * (1.0 - t_c * 0.4)))

		# Punta gigante de flecha con borde de tinta
		var escala_punta: float = lerpf(1.0, 1.32, progreso)
		var punta_ext := PackedVector2Array([
			fin + Vector2(dir_x * 290.0 * escala_punta, 0.0),
			fin + Vector2(-dir_x * 95.0 * escala_punta, -215.0 * escala_punta),
			fin + Vector2(-dir_x * 95.0 * escala_punta, 215.0 * escala_punta)
		])
		var punta_int := PackedVector2Array([
			fin + Vector2(dir_x * 255.0 * escala_punta, 0.0),
			fin + Vector2(-dir_x * 78.0 * escala_punta, -182.0 * escala_punta),
			fin + Vector2(-dir_x * 78.0 * escala_punta, 182.0 * escala_punta)
		])
		canvas.draw_colored_polygon(punta_ext, Color(0.03, 0.04, 0.04, 0.92))
		canvas.draw_colored_polygon(punta_int, color_flecha)

	# 4. Mini-explosiones en cadena y Explosión Final de Muerte
	for ex: Dictionary in _mini_explosiones:
		var t_e: float = clampf(float(ex["t"]) / 0.42, 0.0, 1.0)
		var pos_e: Vector2 = ex["pos"]
		var r_max: float = float(ex["radio"])
		var fade_e: float = 1.0 - t_e
		canvas.draw_circle(pos_e, lerpf(r_max * 0.25, r_max, t_e), Color(1.0, 0.46, 0.14, 0.55 * fade_e))
		canvas.draw_circle(pos_e, lerpf(r_max * 0.12, r_max * 0.62, t_e), Color(1.0, 0.96, 0.46, 0.82 * fade_e))
		canvas.draw_arc(pos_e, lerpf(r_max * 0.35, r_max * 1.25, t_e), 0.0, TAU, 24, Color(1.0, 0.84, 0.28, 0.9 * fade_e), 24.0 * fade_e + 4.0, aa)

	if _tiempo_explosion_final >= 0.0:
		var t_f: float = clampf(_tiempo_explosion_final / 0.72, 0.0, 1.0)
		var fade_f: float = 1.0 - t_f
		var c_exp := Vector2(0.0, 40.0)
		var r_exp: float = lerpf(260.0, 2100.0, sqrt(t_f))
		# Nube de humo oscuro exterior
		canvas.draw_circle(c_exp, r_exp * 0.88, Color(0.10, 0.08, 0.07, 0.42 * fade_f))
		# Bola de fuego principal
		canvas.draw_circle(c_exp, r_exp * 0.68, Color(1.0, 0.40, 0.10, 0.75 * fade_f))
		# Núcleo incandescente blanco-amarillo
		canvas.draw_circle(c_exp, r_exp * 0.42, Color(1.0, 0.98, 0.76, 0.95 * fade_f * fade_f))
		# Doble anillo expansivo de onda de choque
		canvas.draw_arc(c_exp, r_exp, 0.0, TAU, 36, Color(1.0, 0.88, 0.30, 0.95 * fade_f), 46.0 * fade_f + 6.0, aa)
		canvas.draw_arc(c_exp, r_exp * 0.76, 0.0, TAU, 32, Color(1.0, 0.50, 0.14, 0.85 * fade_f), 28.0 * fade_f + 4.0, aa)

func _on_timer_timeout() -> void:
	pass

func _on_animated_sprite_2d_frame_changed() -> void:
	if _muriendo or estado == Estado.ARMADURA_INVULNERABLE:
		colision_dano.set_deferred("disabled", true)
		return
	if anim.animation == "ataque":
		if estado == Estado.DISPARO_MISILES:
			colision_dano.set_deferred("disabled", true)
			if anim.frame == 3:
				_lanzar_salva_misiles()
		elif estado == Estado.GOLPE_CERCANO:
			var ultimo_frame: int = anim.sprite_frames.get_frame_count("ataque") - 1
			colision_dano.set_deferred("disabled", anim.frame < ultimo_frame - 1)
		else:
			colision_dano.set_deferred("disabled", true)
	elif anim.animation == "giro" and (estado == Estado.EMBESTIDA_GIRO or (estado == Estado.TRANSICION_FASE_2 and _subfase_salto == 1)):
		colision_dano.set_deferred("disabled", false)
	else:
		colision_dano.set_deferred("disabled", true)

func _on_animated_sprite_2d_animation_finished() -> void:
	if _muriendo or estado == Estado.ARMADURA_INVULNERABLE:
		return
	if anim.animation == "ataque":
		colision_dano.set_deferred("disabled", true)
		if estado == Estado.DISPARO_MISILES or estado == Estado.GOLPE_CERCANO:
			_entrar_recuperacion(false)

func _on_zona_dano_body_entered(body: Node2D) -> void:
	if _muriendo or estado == Estado.ARMADURA_INVULNERABLE or ya_golpeo_en_este_ataque:
		return

	if body.is_in_group("jugadores") and body.has_method("recibir_danio"):
		EfectoImpacto.lanzar(self, body.global_position + Vector2(0.0, -80.0), "SMASH!", Color(1.0, 0.35, 0.2), 1.9, Color(1.0, 0.85, 0.25))
		body.recibir_danio(dano_ataque, global_position)
		ya_golpeo_en_este_ataque = true

func recibir_ataque_cargado(cantidad: float) -> void:
	if vida <= 0.0 or _muriendo:
		return
	if estado == Estado.DORMIDO:
		_activar_combate()

	# Un solo ataque cargado rompe instantáneamente la barrera de 8 golpes
	if estado == Estado.ARMADURA_INVULNERABLE:
		_golpes_armadura = maxi(golpes_romper_armadura, 1)
		_flash_rebote_armadura = 0.35
		var pos_fx: Vector2 = global_position + Vector2(0.0, -220.0)
		if is_instance_valid(jugador):
			pos_fx = global_position.lerp(jugador.global_position, 0.5)
		EfectoImpacto.lanzar(self, pos_fx, "¡ROMPE-ESCUDO!", Color(1.0, 0.30, 0.20), 2.35, Color(1.0, 0.92, 0.32))
		_terminar_fase_armadura(true)
		_redibujar_vfx()
		return

	recibir_danio(cantidad)

func recibir_danio(cantidad: float) -> void:
	if vida <= 0.0 or _muriendo:
		return
	if estado == Estado.DORMIDO:
		_activar_combate()

	# Durante las 4 fases de Armadura Invulnerable: 0 daño a la vida, pero cada golpe desgasta el escudo y a los 8 golpes se quiebra
	if estado == Estado.ARMADURA_INVULNERABLE:
		_golpes_armadura += 1
		_flash_rebote_armadura = 0.25
		var pos_fx: Vector2 = global_position + Vector2(0.0, -180.0)
		var pos_origen: Vector2 = global_position + Vector2(1.0, 0.0)
		if is_instance_valid(jugador):
			pos_origen = jugador.global_position
			pos_fx = global_position.lerp(jugador.global_position, 0.55)
			_repeler_jugador_armadura()
			if jugador.has_method("sacudir_camara"):
				jugador.sacudir_camara(65.0 + float(_golpes_armadura) * 8.0, 0.14)

		if _golpes_armadura >= maxi(golpes_romper_armadura, 1):
			_terminar_fase_armadura(true)
			_redibujar_vfx()
			return

		_generar_grieta_armadura(pos_origen)
		AudioManager.reproducir_sfx("click_menu", 2.0 + float(_golpes_armadura) * 0.4, 0.18)
		var restantes: int = maxi(golpes_romper_armadura - _golpes_armadura, 1)
		var texto_desgaste: String = "¡CASI ROTO! (%d/%d)" % [_golpes_armadura, golpes_romper_armadura] if restantes == 1 else "GRIETA (%d/%d)" % [_golpes_armadura, golpes_romper_armadura]
		var col_desgaste: Color = Color(1.0, 0.48, 0.18) if restantes <= 2 else Color(0.92, 0.94, 0.78)
		EfectoImpacto.lanzar(self, pos_fx, texto_desgaste, col_desgaste, 1.75, Color(1.0, 0.86, 0.30))
		_redibujar_vfx()
		return

	vida = maxf(vida - cantidad, 0.0)
	AudioManager.reproducir_sfx("danio_enemigo", -1.0, 0.08)

	# Verificar los 4 umbrales de Armadura Invulnerable (80%, 60%, 40%, 20% de vida)
	if vida > 0.0 and _indice_armadura < UMBRALES_ARMADURA.size():
		var umbral_vida: float = vida_maxima * UMBRALES_ARMADURA[_indice_armadura]
		if vida <= umbral_vida:
			# Fija la vida en el umbral para que el jugador nunca salte fases de un golpe
			vida = maxf(vida, umbral_vida)
			_indice_armadura += 1
			_armadura_pendiente = true
			if estado != Estado.TRANSICION_FASE_2:
				_iniciar_fase_armadura()

	if not fase_2 and vida > 0.0 and vida <= vida_maxima * 0.5:
		fase_2 = true
		transicion_fase_2_pendiente = true
		_sincronizar_velocidad_fase_2()
		if estado == Estado.ACECHANDO or estado == Estado.RECUPERACION:
			_iniciar_transicion_fase_2()

	if barra_vida:
		barra_vida.value = vida

	if vida <= 0.0:
		morir()
		return

	if estado != Estado.ARMADURA_INVULNERABLE:
		modulate = Color(3, 3, 3, 1)
		await get_tree().create_timer(0.1).timeout
		if is_inside_tree() and not _muriendo and estado != Estado.TELEGRAFIA_GIRO and estado != Estado.ARMADURA_INVULNERABLE:
			modulate = _color_base

func aplicar_knockback(impulso: Vector2) -> void:
	if vida <= 0.0 or _muriendo or estado == Estado.ARMADURA_INVULNERABLE:
		return
	if estado == Estado.ACECHANDO or estado == Estado.RECUPERACION:
		velocity.x += impulso.x * 0.24

# ==============================================================================
# ACTUALIZACIÓN DE LA BARRA DE VIDA MEJORADA DEL JEFE
# ==============================================================================
func _actualizar_ui_barra(delta: float) -> void:
	if barra_vida:
		barra_vida.value = vida
	if barra_dano:
		if barra_dano.value > vida:
			barra_dano.value = move_toward(barra_dano.value, vida, vida_maxima * 0.42 * maxf(delta, 0.016))
		else:
			barra_dano.value = vida
	if label_hp:
		label_hp.text = "%d / %d" % [int(ceil(vida)), int(round(vida_maxima))]
	if label_estado_jefe:
		if _muriendo:
			label_estado_jefe.text = "¡COLOSO DESTRUIDO!"
			label_estado_jefe.add_theme_color_override("font_color", Color(1.0, 0.86, 0.32, 1.0))
		elif estado == Estado.ARMADURA_INVULNERABLE:
			var seg_rest: int = maxi(int(ceil(duracion_armadura - tiempo_estado)), 0)
			var resistencia_rest: int = maxi(golpes_romper_armadura - _golpes_armadura, 0)
			label_estado_jefe.text = "CORAZA (%d/4) · %ds · ESCUDO %d/%d" % [_indice_armadura, seg_rest, resistencia_rest, golpes_romper_armadura]
			var col_bar_est: Color = Color(1.0, 0.50, 0.24, 1.0) if resistencia_rest <= 2 else Color(1.0, 0.90, 0.36, 1.0)
			label_estado_jefe.add_theme_color_override("font_color", col_bar_est)
		elif fase_2:
			label_estado_jefe.text = "FASE II · FURIA ABISAL"
			label_estado_jefe.add_theme_color_override("font_color", Color(1.0, 0.56, 0.38, 0.96))
		else:
			label_estado_jefe.text = "GUARDIÁN ABISAL DE ARTILLERÍA"
			label_estado_jefe.add_theme_color_override("font_color", Color(0.74, 0.88, 0.82, 0.9))

# ==============================================================================
# SECUENCIA DRAMÁTICA DE MUERTE + EXPLOSIÓN + RESTOS DESTRUIDOS EN EL PISO
# ==============================================================================
func morir() -> void:
	if _muriendo:
		return
	_muriendo = true
	_explosion_final_hecha = false
	_tiempo_muerte = 0.0
	_timer_mini_explosion = 0.08
	_tiempo_explosion_final = -1.0
	_mini_explosiones.clear()
	estado = Estado.MURIENDO

	SaveManager.registrar_enemigo_derrotado(self)
	colision_dano.set_deferred("disabled", true)
	velocity = Vector2.ZERO
	if anim:
		anim.play("idle")
		anim.speed_scale = 0.25

	if barra_vida and _fill_barra_normal:
		barra_vida.add_theme_stylebox_override("fill", _fill_barra_normal)

	AudioManager.reproducir_sfx("jefe_2", 2.0, 0.04)
	EfectoImpacto.lanzar(self, global_position + Vector2(0.0, -450.0), "¡SOBRECARGA!", Color(1.0, 0.72, 0.22), 2.4, Color(1.0, 0.32, 0.14))
	if is_instance_valid(jugador) and jugador.has_method("sacudir_camara"):
		jugador.sacudir_camara(140.0, 0.45)

func _procesar_muerte(delta: float) -> void:
	_tiempo_muerte += delta
	_aplicar_gravedad(delta)
	velocity.x = 0.0
	move_and_slide()

	# Actualizar mini-explosiones activas
	for i: int in range(_mini_explosiones.size() - 1, -1, -1):
		_mini_explosiones[i]["t"] = float(_mini_explosiones[i]["t"]) + delta
		if float(_mini_explosiones[i]["t"]) >= 0.42:
			_mini_explosiones.remove_at(i)

	if not _explosion_final_hecha:
		var prog: float = clampf(_tiempo_muerte / 1.85, 0.0, 1.0)
		# Temblor violento creciente e inclinación inestable del cuerpo
		var amp: float = lerpf(24.0, 96.0, prog * prog)
		if anim:
			anim.position = _anim_pos_base + Vector2(randf_range(-amp, amp), randf_range(-amp * 0.6, amp * 0.6))
			anim.rotation = sin(_tiempo_muerte * 24.0) * 0.14 * prog
		var parp: float = 0.5 + 0.5 * sin(_tiempo_muerte * lerpf(16.0, 52.0, prog))
		modulate = Color(1.4, 0.55, 0.25, 1.0).lerp(Color(3.2, 2.8, 1.6, 1.0), parp)

		# Cadena de mini-explosiones recorriendo el caparazón
		_timer_mini_explosion -= delta
		if _timer_mini_explosion <= 0.0:
			var offset_ex := Vector2(randf_range(-620.0, 620.0), randf_range(-420.0, 380.0))
			_mini_explosiones.append({
				"pos": offset_ex,
				"radio": randf_range(240.0, 440.0),
				"t": 0.0,
			})
			AudioManager.reproducir_sfx("jefe_1", -3.0, 0.18)
			if is_instance_valid(jugador) and jugador.has_method("sacudir_camara"):
				jugador.sacudir_camara(85.0, 0.15)
			var palabras: Array[String] = ["CRACK!", "BOOM!", "KRAK!"]
			EfectoImpacto.lanzar(self, global_position + offset_ex, palabras[randi() % palabras.size()], Color(1.0, 0.58, 0.18), 1.85, Color(1.0, 0.94, 0.32))
			_timer_mini_explosion = lerpf(0.32, 0.13, prog)

		if _tiempo_muerte >= 1.85:
			_detonar_explosion_final()
	else:
		_tiempo_explosion_final += delta
		if _tiempo_explosion_final >= 0.72:
			if barra_hud:
				barra_hud.visible = false
			queue_free()
			return

	_redibujar_vfx()

func _detonar_explosion_final() -> void:
	_explosion_final_hecha = true
	_tiempo_explosion_final = 0.0

	if anim:
		anim.visible = false
	var col_cuerpo: CollisionShape2D = get_node_or_null("CollisionShape2D")
	if col_cuerpo:
		col_cuerpo.set_deferred("disabled", true)

	AudioManager.reproducir_sfx("jefe_2", 3.0, 0.04)
	AudioManager.reproducir_sfx("jefe_1", 2.0, 0.06)
	AudioManager.reproducir_musica_exploracion()
	EfectoImpacto.lanzar(self, global_position + Vector2(0.0, -280.0), "¡COLOSO DESTRUIDO!", Color(1.0, 0.92, 0.28), 2.9, Color(1.0, 0.34, 0.14))
	if is_instance_valid(jugador) and jugador.has_method("sacudir_camara"):
		jugador.sacudir_camara(260.0, 0.65)

	_generar_restos_destruidos()

func _generar_restos_destruidos() -> void:
	var escena_destino: Node = get_tree().current_scene if get_tree().current_scene != null else get_parent()
	if escena_destino == null:
		return

	# Configuración de lanzamiento de las 6 piezas reales destruidas del Coloso
	# (tenaza izq, tenaza der, caparazón, rostro, patas izq, patas der)
	var specs: Array[Dictionary] = [
		{"off": Vector2(-520.0, -140.0), "vel": Vector2(-920.0, -1180.0), "giro": -3.8},
		{"off": Vector2(520.0, -140.0),  "vel": Vector2(940.0, -1220.0),  "giro": 3.6},
		{"off": Vector2(0.0, -280.0),    "vel": Vector2(180.0, -1420.0),  "giro": 2.4},
		{"off": Vector2(-60.0, 20.0),    "vel": Vector2(-280.0, -960.0),  "giro": -2.8},
		{"off": Vector2(-340.0, 240.0),  "vel": Vector2(-640.0, -780.0),  "giro": -5.2},
		{"off": Vector2(340.0, 240.0),   "vel": Vector2(680.0, -820.0),   "giro": 5.0},
	]

	var escala_jefe: Vector2 = anim.scale if anim else Vector2(5.0, 5.0)
	for i: int in mini(TEXTURAS_RESTOS.size(), specs.size()):
		var tex: Texture2D = TEXTURAS_RESTOS[i]
		if tex == null:
			continue
		var sp: Dictionary = specs[i]
		var resto: Node2D = RESTO_JEFE_SCRIPT.new() as Node2D
		escena_destino.add_child(resto)
		resto.global_position = global_position + (sp["off"] as Vector2)
		var vel: Vector2 = (sp["vel"] as Vector2) + Vector2(randf_range(-120.0, 120.0), randf_range(-100.0, 100.0))
		resto.configurar(tex, escala_jefe, vel, float(sp["giro"]), randf_range(-0.25, 0.25))
