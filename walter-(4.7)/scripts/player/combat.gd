extends Node
class_name PlayerCombat

@export var arpon_scene: PackedScene
@export var recarga_ataque: float = 0.5
@export var ganancia_bilis_por_golpe: float = 15.0
@export var costo_curacion: float = 30.0
@export var curacion_cantidad: float = 25.0

var bilis_actual: float = 0.0
var bilis_maxima: float = 100.0
var atacando: bool = false
var tiempo_recarga_ataque: float = 0.0

signal bilis_cambiada(valor: float)

func intentar_atacar() -> void:
	if tiempo_recarga_ataque > 0.0 or arpon_scene == null:
		return
	# lógica de disparo
	pass

func intentar_curacion() -> void:
	pass

func recuperar_bilis(cantidad: float) -> void:
	bilis_actual = clampf(bilis_actual + cantidad, 0.0, bilis_maxima)
	bilis_cambiada.emit(bilis_actual)