extends StaticBody2D
class_name PuertaJefe

# Compuerta blindada en la entrada del cubículo del jefe.
# Bloquea físicamente el paso hasta que el jugador encuentre la Llave del Coloso explorando el mapa.

@export var id_evento_llave: String = "llave_jefe_obtenida"
@export var id_evento_puerta: String = "puerta_jefe_abierta"

@onready var sprite: Sprite2D = $Sprite2D
@onready var colision_pared: CollisionShape2D = $CollisionShape2D
@onready var zona_detector: Area2D = $ZonaDetector

var _abierta: bool = false
var _abriendo: bool = false
var _tiempo: float = 0.0
var _cooldown_aviso: float = 0.0
var _jugador_cerca: bool = false
var _pos_base_sprite: Vector2 = Vector2.ZERO

func _ready() -> void:
	# Capa 8 = misma capa de terreno sólido que las plataformas y muros del mapa
	collision_layer = 8
	collision_mask = 0
	if sprite:
		_pos_base_sprite = sprite.position
	if zona_detector:
		zona_detector.collision_layer = 0
		zona_detector.collision_mask = 1
		zona_detector.body_entered.connect(_on_detector_body_entered)
		zona_detector.body_exited.connect(_on_detector_body_exited)

	if SaveManager:
		if not SaveManager.estado_cargado.is_connected(_verificar_estado_guardado):
			SaveManager.estado_cargado.connect(_verificar_estado_guardado)
		if not SaveManager.evento_actualizado.is_connected(_on_evento_actualizado):
			SaveManager.evento_actualizado.connect(_on_evento_actualizado)
	_verificar_estado_guardado()

func _on_evento_actualizado(_id: String, _val: Variant) -> void:
	_verificar_estado_guardado()

func _verificar_estado_guardado() -> void:
	if _abierta or SaveManager == null:
		return
	if SaveManager.evento_completado(id_evento_puerta) or SaveManager.evento_completado("jefe1_derrotado"):
		_abierta = true
		queue_free()

func _process(delta: float) -> void:
	_tiempo += delta
	if _cooldown_aviso > 0.0:
		_cooldown_aviso = maxf(_cooldown_aviso - delta, 0.0)
	if _abriendo and sprite:
		sprite.position.x = _pos_base_sprite.x + randf_range(-16.0, 16.0)
	queue_redraw()

func _draw() -> void:
	if _abierta:
		return
	var tiene_llave: bool = SaveManager != null and SaveManager.evento_completado(id_evento_llave)
	var pulso: float = 0.5 + 0.5 * sin(_tiempo * (5.5 if _jugador_cerca else 2.6))
	var centro_sello := Vector2(0.0, sprite.position.y if sprite else 0.0)

	# Resplandor sobre la cerradura central (rojo-ámbar si está sellada, esmeralda-oro si traes la llave)
	var col_sello: Color = Color(0.32, 1.0, 0.74, 0.42 + 0.25 * pulso) if (tiene_llave or _abriendo) else Color(1.0, 0.46, 0.18, 0.26 + 0.20 * pulso)
	draw_circle(centro_sello, 220.0 + 26.0 * pulso, Color(col_sello.r, col_sello.g, col_sello.b, col_sello.a * 0.45))
	draw_arc(centro_sello, 195.0 + 12.0 * pulso, 0.0, TAU, 28, col_sello, 10.0)

func _on_detector_body_entered(body: Node2D) -> void:
	if _abierta or _abriendo or not body.is_in_group("jugadores"):
		return
	_jugador_cerca = true

	var tiene_llave: bool = SaveManager != null and SaveManager.evento_completado(id_evento_llave)
	if tiene_llave:
		_abrir_compuerta(body)
	elif _cooldown_aviso <= 0.0:
		_cooldown_aviso = 3.2
		AudioManager.reproducir_sfx("click_menu", -2.0, 0.25)
		EfectoImpacto.lanzar(self, global_position + Vector2(220.0, -120.0), "SELLADA", Color(1.0, 0.48, 0.22), 1.9, Color(1.0, 0.86, 0.34))
		var hub: Node = get_tree().current_scene.find_child("HUB", true, false) if get_tree().current_scene else null
		if hub and hub.has_method("mostrar_aviso_exploracion"):
			hub.mostrar_aviso_exploracion(
				"COMPUERTA SELLADA",
				"Requiere la Llave del Coloso · Explora las profundidades orientales del mapa.",
				Color(1.0, 0.62, 0.34, 1.0),
				4.2
			)

func _on_detector_body_exited(body: Node2D) -> void:
	if body.is_in_group("jugadores"):
		_jugador_cerca = false

func _abrir_compuerta(jugador: Node2D) -> void:
	_abriendo = true
	if SaveManager:
		SaveManager.marcar_evento(id_evento_puerta, true)

	AudioManager.reproducir_sfx("jefe_2", 0.0, 0.06)
	AudioManager.reproducir_sfx("curar", 1.0, 0.04)
	if jugador.has_method("sacudir_camara"):
		jugador.sacudir_camara(130.0, 0.55)
	EfectoImpacto.lanzar(self, global_position + Vector2(0.0, -180.0), "¡DESBLOQUEADA!", Color(0.42, 1.0, 0.78), 2.3, Color(1.0, 0.92, 0.35))

	var hub: Node = get_tree().current_scene.find_child("HUB", true, false) if get_tree().current_scene else null
	if hub and hub.has_method("mostrar_aviso_exploracion"):
		hub.mostrar_aviso_exploracion(
			"COMPUERTA DEL COLOSO ABIERTA",
			"Has usado la Llave del Coloso · El paso a la guarida está libre.",
			Color(0.48, 1.0, 0.80, 1.0),
			4.0
		)

	# Desactivar el muro físico y retraer la compuerta pesada hacia el techo
	if colision_pared:
		colision_pared.set_deferred("disabled", true)
	if zona_detector:
		zona_detector.set_deferred("monitoring", false)

	var tw: Tween = create_tween().set_parallel(true)
	if sprite:
		tw.tween_property(sprite, "position:y", _pos_base_sprite.y - 2250.0, 1.45).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tw.tween_property(self, "modulate:a", 0.0, 1.45).set_delay(0.35)
	tw.chain().tween_callback(func() -> void:
		_abierta = true
		queue_free()
	)
