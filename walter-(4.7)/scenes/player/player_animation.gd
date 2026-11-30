extends Node
class_name PlayerAnimation

@onready var jugador: CharacterBody2D = get_parent()
@onready var sprite: Sprite2D = jugador.get_node("Sprite2D")
@onready var arbol: AnimationTree = jugador.get_node("AnimationTree")
@onready var punto_disparo: Marker2D = jugador.get_node("PuntoDisparo")

var estado_anim: AnimationNodeStateMachinePlayback

func _ready() -> void:
	if arbol:
		arbol.active = true
		estado_anim = arbol.get("parameters/playback")

func actualizar(mirando: float, direccion_horizontal: float, atacando: bool) -> void:
	if not estado_anim or not sprite:
		return
	
	# Voltear sprite y punto de disparo
	sprite.flip_h = mirando < 0.0
	if punto_disparo:
		punto_disparo.position.x = abs(punto_disparo.position.x) * mirando
	
	# No interrumpir ataque
	if atacando:
		return
	
	var nuevo: String = "walk" if direccion_horizontal != 0.0 else "idle"
	if estado_anim.get_current_node() != nuevo:
		estado_anim.travel(nuevo)
