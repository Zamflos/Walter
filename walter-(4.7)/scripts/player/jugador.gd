extends CharacterBody2D
class_name Jugador

@onready var movement = $PlayerMovement
@onready var combat = $PlayerCombat
@onready var health = $PlayerHealth
@onready var anim_ctrl = $PlayerAnimation
@onready var gancho: Node = get_node_or_null("Gancho")

var mirando: float = 1.0

signal inventario_alternado

func _ready() -> void:
	add_to_group("jugadores")
	
	# Conectar señales de los componentes
	if health.has_signal("salud_cambiada"):
		health.salud_cambiada.connect(_on_salud_cambiada)
	if combat.has_signal("bilis_cambiada"):
		combat.bilis_cambiada.connect(_on_bilis_cambiada)
	if health.has_signal("murio"):
		health.murio.connect(_on_jugador_murio)
	
	# Cargar partida si viene del menú
	if SaveManager.has_meta("cargar_al_iniciar") and SaveManager.get_meta("cargar_al_iniciar"):
		SaveManager.cargar(self)
		SaveManager.remove_meta("cargar_al_iniciar")

func _physics_process(delta: float) -> void:
	if get_tree().paused:
		return
	
	# Prioridad de estados
	if movement.esta_haciendo_dash:
		movement.procesar_dash(delta)
	elif health.en_retroceso:
		health.procesar_retroceso(delta)
	elif gancho and gancho.esta_enganchado():
		movement.procesar_gancho(delta, gancho)
	else:
		movement.procesar_movimiento_normal(delta)
	
	# Sincronizar dirección para animaciones y disparo
	mirando = movement.mirando
	
	# Actualizar animación
	anim_ctrl.actualizar(mirando, movement.direccion_horizontal, combat.atacando)
	
	# Acciones
	if Input.is_action_just_pressed("dash"):
		movement.intentar_dash()
	if Input.is_action_just_pressed("atacar"):
		combat.intentar_atacar()
	if Input.is_action_just_pressed("curar"):
		combat.intentar_curacion()
	if Input.is_action_just_pressed("inventario"):
		inventario_alternado.emit()

# ============================================================
# Callbacks de señales
# ============================================================

func _on_salud_cambiada(salud: float, tanques: int) -> void:
	# Aquí puedes reemitir la señal si tu UI la espera en el jugador,
	# o dejar que la UI se conecte directamente al componente Health.
	# Ejemplo:
	# salud_cambiada.emit(salud, tanques)
	pass

func _on_bilis_cambiada(valor: float) -> void:
	# Igual que arriba
	# bilis_cambiada.emit(valor)
	pass

func _on_jugador_murio() -> void:
	# Aquí cargas la pantalla de muerte o recargas la escena
	get_tree().reload_current_scene()
	# O mejor:
	# var pantalla = load("res://scenes/ui/PantallaMuerte.tscn").instantiate()
	# get_tree().root.add_child(pantalla)
