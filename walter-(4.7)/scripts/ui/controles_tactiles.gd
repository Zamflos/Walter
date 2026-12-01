extends CanvasLayer

func _ready() -> void:
	if Settings:
		if not Settings.ajustes_cambiados.is_connected(_aplicar_visibilidad):
			Settings.ajustes_cambiados.connect(_aplicar_visibilidad)
	_aplicar_visibilidad()

func _aplicar_visibilidad() -> void:
	var mostrar: bool = Settings.debe_mostrar_controles_tactiles() if Settings else (DisplayServer.is_touchscreen_available() or OS.has_feature("mobile"))
	visible = mostrar
	var forzado_on: bool = Settings != null and Settings.modo_controles_tactiles == Settings.ModoTactil.ACTIVADOS

	for hijo: Node in find_children("*", "TouchScreenButton", true, false):
		var btn: TouchScreenButton = hijo as TouchScreenButton
		if btn:
			btn.visible = mostrar
			btn.process_mode = Node.PROCESS_MODE_INHERIT if mostrar else Node.PROCESS_MODE_DISABLED
			btn.visibility_mode = TouchScreenButton.VISIBILITY_ALWAYS if forzado_on else TouchScreenButton.VISIBILITY_TOUCHSCREEN_ONLY

	if not mostrar:
		# Si se desactivan en mitad de la partida, liberar cualquier stick o tecla retenida
		for joy: Node in [get_node_or_null("JoystickMovimiento"), get_node_or_null("JoystickArpon")]:
			if joy and joy.has_method("reiniciar"):
				joy.reiniciar()
