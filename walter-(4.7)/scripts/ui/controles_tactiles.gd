extends CanvasLayer

func _ready() -> void:
	if Settings:
		if not Settings.ajustes_cambiados.is_connected(_aplicar_visibilidad):
			Settings.ajustes_cambiados.connect(_aplicar_visibilidad)
	_aplicar_visibilidad()
	call_deferred("_ajustar_tamanos_movil")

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

func _ajustar_tamanos_movil() -> void:
	var vp_size: Vector2 = get_viewport().get_visible_rect().size
	var factor: float = clampf(minf(vp_size.x / 1280.0, vp_size.y / 720.0), 0.85, 1.6)
	
	# Ajustar joysticks
	var joy_mov: Control = get_node_or_null("JoystickMovimiento") as Control
	if joy_mov:
		var new_size: Vector2 = Vector2(200, 200) * factor
		joy_mov.size = new_size
		joy_mov.offset_left = 30.0 * factor
		joy_mov.offset_bottom = -30.0 * factor
		joy_mov.offset_top = joy_mov.offset_bottom - new_size.y
		joy_mov.offset_right = joy_mov.offset_left + new_size.x
	
	var joy_arpon: Control = get_node_or_null("JoystickArpon") as Control
	if joy_arpon:
		var new_size_a: Vector2 = Vector2(160, 160) * factor
		joy_arpon.size = new_size_a
		joy_arpon.offset_right = -40.0 * factor
		joy_arpon.offset_bottom = -40.0 * factor
		joy_arpon.offset_left = joy_arpon.offset_right - new_size_a.x
		joy_arpon.offset_top = joy_arpon.offset_bottom - new_size_a.y
	
	# Ajustar cluster de botones (Control padre)
	var control_botones: Control = get_node_or_null("Control") as Control
	if control_botones:
		var cluster_size: Vector2 = Vector2(340, 340) * factor
		control_botones.offset_left = -cluster_size.x - 20.0 * factor
		control_botones.offset_top = -cluster_size.y - 20.0 * factor
		control_botones.size = cluster_size
	
	# Escalar y reposicionar botones individuales para mejor alcance del pulgar
	var botones = {
		"BotonSaltar": {"pos": Vector2(200, 50), "scale": 1.55},
		"BotonAtacar": {"pos": Vector2(190, 160), "scale": 1.55},
		"BotonDash": {"pos": Vector2(70, 110), "scale": 1.35},
		"BotonCurar": {"pos": Vector2(40, 30), "scale": 1.35},
		"BotonArpon": {"pos": Vector2(50, 200), "scale": 1.35},
		"BotonBloquear": {"pos": Vector2(180, -10), "scale": 1.4}
	}
	
	for nombre: String in botones.keys():
		var btn: TouchScreenButton = control_botones.get_node_or_null(nombre) as TouchScreenButton if control_botones else null
		if btn:
			var info: Dictionary = botones[nombre]
			btn.position = info["pos"] * factor
			btn.scale = Vector2.ONE * info["scale"] * factor
