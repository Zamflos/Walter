extends Node
class_name PlayerHealth

@export var salud_maxima: float = 100.0
@export var tanques_reserva: int = 3
@export var tiempo_invulnerable: float = 1.0
@export var fuerza_retroceso: Vector2 = Vector2(1200, -700)
@export var duracion_retroceso: float = 0.15

var salud_actual: float
var invulnerable: bool = false
var en_retroceso: bool = false

signal salud_cambiada(salud: float, tanques: int)
signal murio

func recibir_danio(cantidad: float, origen: Vector2 = Vector2.INF) -> void:
	if invulnerable:
		return
	# lógica de daño, tanques, retroceso
	if salud_actual <= 0 and tanques_reserva <= 0:
		murio.emit()