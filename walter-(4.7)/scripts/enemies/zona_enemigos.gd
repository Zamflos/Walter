extends Area2D

# Zona/sección reutilizable para optimizar en móvil:
# Coloca los enemigos de una sección como hijos de este nodo (o asígnalos en `enemigos_extra`).
# Solo se renderizan y procesan mientras el jugador está dentro de esta sección.

@export var enemigos_extra: Array[NodePath] = []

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

	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)

	# Desactivar y ocultar al inicio hasta que entre el jugador
	call_deferred("_verificar_inicio")

func _verificar_inicio() -> void:
	for body: Node2D in get_overlapping_bodies():
		if body.is_in_group("jugadores"):
			_activar_seccion(true)
			return
	_activar_seccion(false)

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
