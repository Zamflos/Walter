extends Area2D
class_name LlaveJefe

# Objeto clave escondido en el mapa que desbloquea la compuerta sellada del Coloso de Mortero.

@export var id_evento_llave: String = "llave_jefe_obtenida"
@export var id_evento_puerta: String = "puerta_jefe_abierta"
@export var nombre_objeto: String = "LLAVE DEL COLOSO"

@onready var sprite: Sprite2D = $Sprite2D

var _tiempo: float = 0.0
var _recogida: bool = false
var _pos_sprite_base: Vector2 = Vector2.ZERO

func _ready() -> void:
	collision_layer = 0
	collision_mask = 1
	if sprite:
		_pos_sprite_base = sprite.position
	body_entered.connect(_on_body_entered)

	if SaveManager:
		if not SaveManager.estado_cargado.is_connected(_verificar_ya_obtenida):
			SaveManager.estado_cargado.connect(_verificar_ya_obtenida)
		if not SaveManager.evento_actualizado.is_connected(_on_evento_actualizado):
			SaveManager.evento_actualizado.connect(_on_evento_actualizado)
	_verificar_ya_obtenida()

func _on_evento_actualizado(_id: String, _val: Variant) -> void:
	_verificar_ya_obtenida()

func _verificar_ya_obtenida() -> void:
	if _recogida or SaveManager == null:
		return
	if SaveManager.evento_completado(id_evento_llave) \
			or SaveManager.evento_completado(id_evento_puerta) \
			or SaveManager.evento_completado("jefe1_derrotado"):
		queue_free()

func _process(delta: float) -> void:
	if _recogida:
		return
	_tiempo += delta
	if sprite:
		sprite.position = _pos_sprite_base + Vector2(0.0, sin(_tiempo * 2.6) * 28.0)
		sprite.rotation = sin(_tiempo * 1.8) * 0.08
	queue_redraw()

func _draw() -> void:
	if _recogida:
		return
	var pulso: float = 0.5 + 0.5 * sin(_tiempo * 3.4)
	var centro: Vector2 = sprite.position if sprite else Vector2.ZERO

	# Haz de luz vertical sutil y aura esmeralda-oro para que se distinga como reliquia
	draw_line(centro + Vector2(0.0, -480.0), centro + Vector2(0.0, 260.0), Color(0.95, 0.88, 0.42, 0.10 + 0.08 * pulso), 130.0)
	draw_circle(centro, 220.0 + 28.0 * pulso, Color(0.28, 0.92, 0.72, 0.14 + 0.08 * pulso))
	draw_circle(centro, 130.0 + 14.0 * pulso, Color(1.0, 0.90, 0.42, 0.18 + 0.10 * pulso))
	draw_arc(centro, 175.0 + 18.0 * pulso, 0.0, TAU, 28, Color(0.96, 0.86, 0.38, 0.48 + 0.25 * pulso), 6.0)

	# 4 motas orbitando alrededor de la llave
	for i: int in 4:
		var ang: float = _tiempo * 1.4 + float(i) * (PI * 0.5)
		var p_mota: Vector2 = centro + Vector2(cos(ang) * 165.0, sin(ang) * 95.0)
		draw_circle(p_mota, 12.0, Color(0.75, 1.0, 0.88, 0.82))

func _on_body_entered(body: Node2D) -> void:
	if _recogida or not body.is_in_group("jugadores"):
		return
	_recogida = true
	set_deferred("monitoring", false)

	if SaveManager:
		SaveManager.marcar_evento(id_evento_llave, true)

	AudioManager.reproducir_sfx("curar", 2.0, 0.03)
	AudioManager.reproducir_sfx("click_menu", 2.0, 0.05)
	if body.has_method("sacudir_camara"):
		body.sacudir_camara(85.0, 0.24)
	EfectoImpacto.lanzar(self, global_position + Vector2(0.0, -140.0), "¡" + nombre_objeto + "!", Color(1.0, 0.92, 0.38), 2.2, Color(0.32, 1.0, 0.78))

	# Mostrar aviso limpio en el HUD si existe
	var hub: Node = get_tree().current_scene.find_child("HUB", true, false) if get_tree().current_scene else null
	if hub and hub.has_method("mostrar_aviso_exploracion"):
		hub.mostrar_aviso_exploracion(
			"¡LLAVE DEL COLOSO OBTENIDA!",
			"Regresa a la compuerta sellada del noroeste para entrar a la guarida del Coloso.",
			Color(0.96, 0.90, 0.48, 1.0),
			4.6
		)

	# Animación rápida de elevación y desvanecimiento al recogerla
	var tw: Tween = create_tween().set_parallel(true)
	if sprite:
		tw.tween_property(sprite, "position:y", sprite.position.y - 180.0, 0.42).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_property(sprite, "scale", sprite.scale * 1.45, 0.42)
	tw.tween_property(self, "modulate:a", 0.0, 0.42)
	tw.chain().tween_callback(queue_free)
