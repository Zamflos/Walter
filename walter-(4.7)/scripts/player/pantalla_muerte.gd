extends CanvasLayer

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().paused = true
	var btn_reintentar: Button = get_node_or_null("Panel/Button")
	if btn_reintentar:
		btn_reintentar.grab_focus()

func _on_boton_reintentar_pressed() -> void:
	get_tree().paused = false
	if SaveManager.existe_partida(SaveManager.ranura_actual):
		SaveManager.preparar_carga_ranura(SaveManager.ranura_actual)
		var ruta: String = SaveManager.obtener_escena_ranura(SaveManager.ranura_actual)
		SaveManager.cambiar_escena_con_carga(ruta)
	else:
		SaveManager.iniciar_nueva_partida(SaveManager.ranura_actual)
		SaveManager.cambiar_escena_con_carga("res://scenes/levels/NivelBase.tscn")

func _on_boton_salir_pressed() -> void:
	get_tree().paused = false
	get_tree().change_scene_to_file("res://scenes/menus/Main_menu.tscn")
