extends Area2D

enum Fase { SUBIENDO, ESPERANDO, CAYENDO, EXPLOTADO }

@export var dano: float = 35.0
@export var radio_horizontal: float = 270.0
@export var altura_explosion_arriba: float = 460.0
@export var altura_explosion_abajo: float = 420.0
@export var velocidad_subida: float = 3600.0
@export var velocidad_caida: float = 3900.0
@export var altura_caida: float = 2800.0

@onready var sprite: Sprite2D = $Sprite2D
@onready var estela: Line2D = $Estela

var fase: Fase = Fase.SUBIENDO
var punto_impacto: Vector2 = Vector2.ZERO
var marcador: Node2D = null
var tiempo_aviso: float = 0.95
var tiempo_subida: float = 0.36
var tiempo_transcurrido: float = 0.0
var velocidad_lateral_subida: float = 0.0
var _puntos_estela: Array[Vector2] = []
var _es_movil_ligero: bool = false
var _usar_estela: bool = true
var _tick_estela: int = 0

func configurar(destino: Vector2, nuevo_marcador: Node2D, nuevo_dano: float, duracion_aviso: float) -> void:
	punto_impacto = destino
	marcador = nuevo_marcador
	dano = nuevo_dano
	tiempo_aviso = duracion_aviso
	velocidad_lateral_subida = randf_range(-340.0, 340.0)

func _ready() -> void:
	add_to_group("proyectiles_enemigos")
	rotation = -PI / 2.0
	body_entered.connect(_on_body_entered)
	_es_movil_ligero = Settings != null and Settings.es_modo_rendimiento_movil()
	_usar_estela = Settings == null or not Settings.es_modo_ultra_ligero()
	if estela:
		estela.top_level = true
		estela.visible = _usar_estela
	AudioManager.reproducir_sfx("gancho", -11.0, 0.2)

func _physics_process(delta: float) -> void:
	if fase == Fase.EXPLOTADO:
		return

	tiempo_transcurrido += delta

	match fase:
		Fase.SUBIENDO:
			global_position += Vector2(velocidad_lateral_subida, -velocidad_subida) * delta
			rotation = Vector2(velocidad_lateral_subida, -velocidad_subida).angle()
			if tiempo_transcurrido >= tiempo_subida:
				fase = Fase.ESPERANDO
				if sprite:
					sprite.visible = false
				global_position = Vector2(punto_impacto.x, punto_impacto.y - altura_caida)
				rotation = PI / 2.0
				_puntos_estela.clear()

		Fase.ESPERANDO:
			var tiempo_para_caer: float = altura_caida / velocidad_caida
			if tiempo_transcurrido >= maxf(tiempo_subida, tiempo_aviso - tiempo_para_caer):
				fase = Fase.CAYENDO
				if sprite:
					sprite.visible = true

		Fase.CAYENDO:
			global_position.y += velocidad_caida * delta
			rotation = PI / 2.0

			for body: Node2D in get_overlapping_bodies():
				if body.is_in_group("jugadores"):
					_manejar_contacto_jugador(body)
					return

			if global_position.y >= punto_impacto.y:
				global_position = punto_impacto
				_explotar()
				return

	_actualizar_estela()

func _actualizar_estela() -> void:
	if estela == null or not _usar_estela:
		return
	if fase == Fase.ESPERANDO:
		if not _puntos_estela.is_empty():
			_puntos_estela.clear()
			estela.clear_points()
		return
	if _es_movil_ligero:
		_tick_estela += 1
		if _tick_estela % 2 != 0:
			return
	_puntos_estela.append(global_position)
	var max_pts: int = 5 if _es_movil_ligero else 10
	if _puntos_estela.size() > max_pts:
		_puntos_estela.pop_front()
	estela.points = PackedVector2Array(_puntos_estela)

func _on_body_entered(body: Node2D) -> void:
	if fase != Fase.CAYENDO:
		return
	if body.is_in_group("jugadores"):
		_manejar_contacto_jugador(body)

func _manejar_contacto_jugador(body: Node2D) -> void:
	if "esta_haciendo_dash" in body and body.esta_haciendo_dash:
		desintegrar_por_dash()
		return
	if body.has_method("esta_en_ventana_parry") and body.esta_en_ventana_parry():
		if body.has_method("ejecutar_parry_proyectil"):
			body.ejecutar_parry_proyectil(self)
		else:
			reflejar(Vector2.UP)
		return
	_explotar(body)

func desintegrar_por_dash() -> void:
	if fase == Fase.EXPLOTADO or fase == Fase.ESPERANDO:
		return
	fase = Fase.EXPLOTADO
	set_deferred("monitoring", false)
	if is_instance_valid(marcador):
		marcador.queue_free()
	AudioManager.reproducir_sfx("dash", -5.0, 0.14)
	EfectoImpacto.lanzar(self, global_position, "SHRED!", Color(0.3, 0.98, 1.0), 1.5, Color(1.0, 1.0, 1.0))
	queue_free()

func reflejar(_nueva_dir: Vector2) -> void:
	if fase == Fase.EXPLOTADO:
		return
	fase = Fase.EXPLOTADO
	set_deferred("monitoring", false)
	if is_instance_valid(marcador):
		marcador.queue_free()
	queue_free()

func _explotar(impacto_directo: Node2D = null) -> void:
	if fase == Fase.EXPLOTADO:
		return
	fase = Fase.EXPLOTADO
	set_deferred("monitoring", false)

	if is_instance_valid(marcador) and marcador.has_method("activar_impacto"):
		marcador.activar_impacto()
	AudioManager.reproducir_sfx("jefe_1", -7.0, 0.16)
	EfectoImpacto.lanzar(self, global_position + Vector2(0.0, -90.0), "BOOM!", Color(1.0, 0.48, 0.18), 2.05, Color(1.0, 0.9, 0.28))

	var ya_danados: Array[Node] = []
	if is_instance_valid(impacto_directo) and impacto_directo.has_method("recibir_danio"):
		impacto_directo.recibir_danio(dano, global_position)
		ya_danados.append(impacto_directo)

	var jugadores: Array[Node] = get_tree().get_nodes_in_group("jugadores")
	for nodo: Node in jugadores:
		if nodo is Node2D and nodo.has_method("sacudir_camara"):
			if (nodo as Node2D).global_position.distance_squared_to(global_position) <= 1800.0 * 1800.0:
				nodo.sacudir_camara(75.0, 0.2)
		if nodo in ya_danados:
			continue
		if nodo is Node2D and nodo.has_method("recibir_danio"):
			var pos_jugador: Vector2 = (nodo as Node2D).global_position
			var dx: float = absf(pos_jugador.x - global_position.x)
			var dy: float = pos_jugador.y - global_position.y
			if dx <= radio_horizontal and dy >= -altura_explosion_arriba and dy <= altura_explosion_abajo:
				nodo.recibir_danio(dano, global_position)

	queue_free()
