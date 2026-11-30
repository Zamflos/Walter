extends CanvasLayer

func _ready() -> void:
	# Esto es lo más importante:
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().paused = true
	var btn_reintentar: Button = get_node_or_null("Panel/Button")
	if btn_reintentar:
		btn_reintentar.grab_focus()

func _on_boton_reintentar_pressed() -> void:
	get_tree().paused = false
	get_tree().reload_current_scene()

func _on_boton_salir_pressed() -> void:
	get_tree().paused = false
	get_tree().quit()
