extends Area2D

# Zona/sección reutilizable para optimizar en móvil y PC:
# Coloca los enemigos de una sección como hijos de este nodo (o asígnalos en `enemigos_extra`).
# Se ajusta automáticamente al área real que ocupan sus enemigos + el campo de visión completo
# de la cámara del jugador, para que nunca aparezcan ni desaparezcan de golpe dentro de pantalla.

@export var enemigos_extra: Array[NodePath] = []
@export var auto_ajustar_a_enemigos: bool = true
@export var margen_camara_x: float = 6800.0
@export var margen_camara_y: float = 4200.0

var _enemigos: Array[Node] = []
var _jugador_adentro: bool = false

func _ready() -> void:
	collision_layer = 0
	collision_mask = 1
	monitoring = true

	for hijo: Node in get_children():
		if hijo is CollisionShape2D or hijo is CollisionPolygon2D:
			continue
		if hijo.is_in_group("enemigos") or hijo is CharacterBody2D:
			_enemigos.append(hijo)

	for ruta: NodePath in enemigos_extra:
		var nodo: Node = get_node_or_null(ruta)
		if nodo != null and nodo not in _enemigos:
			_enemigos.append(nodo)

	if auto_ajustar_a_enemigos:
		_ajustar_zona_al_campo_de_vision()

	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)

	# Desactivar y ocultar al inicio hasta que el jugador entre al alcance de cámara
	call_deferred("_verificar_inicio")

func _ajustar_zona_al_campo_de_vision() -> void:
	var col_shape: CollisionShape2D = get_node_or_null("CollisionShape2D") as CollisionShape2D
	if col_shape == null or _enemigos.is_empty():
		return

	var min_p := Vector2(INF, INF)
	var max_p := Vector2(-INF, -INF)
	var encontrados: int = 0

	for enemigo: Node in _enemigos:
		if not is_instance_valid(enemigo) or not (enemigo is Node2D):
			continue
		var pos_local: Vector2 = to_local((enemigo as Node2D).global_position)
		min_p.x = minf(min_p.x, pos_local.x)
		min_p.y = minf(min_p.y, pos_local.y)
		max_p.x = maxf(max_p.x, pos_local.x)
		max_p.y = maxf(max_p.y, pos_local.y)
		encontrados += 1

	if encontrados == 0:
		return

	# Expande el rectángulo alrededor de todos los enemigos con margen superior al FOV de la cámara
	var centro: Vector2 = (min_p + max_p) * 0.5
	var tamano_min: Vector2 = (max_p - min_p) + Vector2(margen_camara_x * 2.0, margen_camara_y * 2.0)

	var rect := RectangleShape2D.new()
	if col_shape.shape is RectangleShape2D:
		var actual: Vector2 = (col_shape.shape as RectangleShape2D).size
		rect.size = Vector2(maxf(actual.x, tamano_min.x), maxf(actual.y, tamano_min.y))
	else:
		rect.size = tamano_min

	col_shape.shape = rect
	col_shape.position = centro

func _verificar_inicio() -> void:
	for body: Node2D in get_overlapping_bodies():
		if body.is_in_group("jugadores"):
			_activar_seccion(true)
			return
	var jugador: Node2D = get_tree().get_first_node_in_group("jugadores") as Node2D
	if jugador != null and _punto_dentro_zona(jugador.global_position):
		_activar_seccion(true)
		return
	_activar_seccion(false)

func _punto_dentro_zona(pos_global: Vector2) -> bool:
	var col_shape: CollisionShape2D = get_node_or_null("CollisionShape2D") as CollisionShape2D
	if col_shape == null or not (col_shape.shape is RectangleShape2D):
		return false
	var mitad: Vector2 = (col_shape.shape as RectangleShape2D).size * 0.5
	var local_j: Vector2 = to_local(pos_global) - col_shape.position
	return absf(local_j.x) <= mitad.x and absf(local_j.y) <= mitad.y

func _on_body_entered(body: Node2D) -> void:
	if body.is_in_group("jugadores"):
		_activar_seccion(true)

func _on_body_exited(body: Node2D) -> void:
	if not body.is_in_group("jugadores"):
		return
	for otro: Node2D in get_overlapping_bodies():
		if otro != body and otro.is_in_group("jugadores"):
			return
	_activar_seccion(false)

func _activar_seccion(activo: bool) -> void:
	_jugador_adentro = activo
	for enemigo: Node in _enemigos:
		if not is_instance_valid(enemigo):
			continue
		if enemigo is CanvasItem:
			(enemigo as CanvasItem).visible = activo
		enemigo.process_mode = Node.PROCESS_MODE_INHERIT if activo else Node.PROCESS_MODE_DISABLED
