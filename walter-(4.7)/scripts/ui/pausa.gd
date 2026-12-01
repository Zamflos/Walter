extends CanvasLayer

enum SubVista { PRINCIPAL, OPCIONES, RANURAS }

@onready var panel: Panel = get_node_or_null("Panel")
@onready var vbox_principal: VBoxContainer = get_node_or_null("Panel/VBox")
@onready var panel_opciones: VBoxContainer = get_node_or_null("Panel/PanelOpciones")
@onready var panel_ranuras: VBoxContainer = get_node_or_null("Panel/PanelRanuras")
@onready var btn_continuar: Button = get_node_or_null("Panel/VBox/BtnContinuar")
@onready var btn_opciones: Button = get_node_or_null("Panel/VBox/BtnOpciones")
@onready var btn_guardar: Button = get_node_or_null("Panel/VBox/BtnGuardar")
@onready var btn_cargar: Button = get_node_or_null("Panel/VBox/BtnCargar")
@onready var btn_menu: Button = get_node_or_null("Panel/VBox/BtnMenu")

var _subvista: SubVista = SubVista.PRINCIPAL

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false

	if btn_continuar:
		btn_continuar.pressed.connect(_on_continuar)
	if btn_opciones:
		btn_opciones.pressed.connect(abrir_opciones)
	if btn_guardar:
		btn_guardar.pressed.connect(_on_guardar)
	if btn_cargar:
		btn_cargar.pressed.connect(_on_cargar)
	if btn_menu:
		btn_menu.pressed.connect(_on_menu)
	if panel_opciones and panel_opciones.has_signal("volver_presionado"):
		panel_opciones.volver_presionado.connect(cerrar_subvista)
	if panel_ranuras:
		if panel_ranuras.has_signal("volver_presionado"):
			panel_ranuras.volver_presionado.connect(cerrar_subvista)
		if panel_ranuras.has_signal("ranura_elegida"):
			panel_ranuras.ranura_elegida.connect(_on_ranura_elegida)
		if panel_ranuras.has_signal("ranura_borrada"):
			panel_ranuras.ranura_borrada.connect(_on_ranura_borrada)

	_aplicar_vista_principal()

func _input(event: InputEvent) -> void:
	var es_escape: bool = event.is_action_pressed("ui_cancel")
	if not es_escape and event is InputEventKey:
		var kev: InputEventKey = event as InputEventKey
		es_escape = kev.pressed and not kev.echo and kev.keycode == KEY_ESCAPE

	if not es_escape:
		return

	if visible:
		get_viewport().set_input_as_handled()
		if _subvista != SubVista.PRINCIPAL:
			cerrar_subvista()
		else:
			despausar()
	elif not get_tree().paused:
		get_viewport().set_input_as_handled()
		pausar()

func pausar() -> void:
	var jugador: Node = get_tree().get_first_node_in_group("jugadores")
	if jugador != null and "muerto" in jugador and jugador.muerto:
		return

	if btn_guardar:
		btn_guardar.disabled = (jugador == null)
	if btn_cargar:
		btn_cargar.disabled = not SaveManager.existe_alguna_partida()

	_aplicar_vista_principal()
	get_tree().paused = true
	visible = true
	if btn_continuar:
		btn_continuar.grab_focus()

func despausar() -> void:
	_subvista = SubVista.PRINCIPAL
	get_tree().paused = false
	visible = false

func abrir_opciones() -> void:
	_subvista = SubVista.OPCIONES
	if vbox_principal:
		vbox_principal.visible = false
	if panel_ranuras:
		panel_ranuras.visible = false
	if panel_opciones:
		panel_opciones.visible = true
		if panel_opciones.has_method("sincronizar_desde_settings"):
			panel_opciones.sincronizar_desde_settings()
	_ajustar_tamano_panel(Vector2(700.0, 560.0))

func abrir_ranuras(modo: int) -> void:
	_subvista = SubVista.RANURAS
	if vbox_principal:
		vbox_principal.visible = false
	if panel_opciones:
		panel_opciones.visible = false
	if panel_ranuras:
		panel_ranuras.visible = true
		if panel_ranuras.has_method("actualizar_vista"):
			panel_ranuras.actualizar_vista(modo)
	_ajustar_tamano_panel(Vector2(740.0, 540.0))

func cerrar_opciones() -> void:
	cerrar_subvista()

func cerrar_subvista() -> void:
	_aplicar_vista_principal()
	if btn_cargar:
		btn_cargar.disabled = not SaveManager.existe_alguna_partida()
	if btn_continuar:
		btn_continuar.grab_focus()

func _aplicar_vista_principal() -> void:
	_subvista = SubVista.PRINCIPAL
	if vbox_principal:
		vbox_principal.visible = true
	if panel_opciones:
		panel_opciones.visible = false
	if panel_ranuras:
		panel_ranuras.visible = false
	_ajustar_tamano_panel(Vector2(460.0, 520.0))

func _ajustar_tamano_panel(tam: Vector2) -> void:
	if panel == null:
		return
	panel.custom_minimum_size = tam
	panel.offset_left = -tam.x * 0.5
	panel.offset_right = tam.x * 0.5
	panel.offset_top = -tam.y * 0.5
	panel.offset_bottom = tam.y * 0.5

func _on_continuar() -> void:
	despausar()

func _on_guardar() -> void:
	if panel_ranuras != null:
		abrir_ranuras(panel_ranuras.Modo.GUARDAR)
	else:
		var jugador: Node = get_tree().get_first_node_in_group("jugadores")
		SaveManager.guardar(jugador)
		despausar()

func _on_cargar() -> void:
	if not SaveManager.existe_alguna_partida():
		return
	if panel_ranuras != null:
		abrir_ranuras(panel_ranuras.Modo.CARGAR)

func _on_ranura_elegida(ranura: int, modo: int) -> void:
	if panel_ranuras != null and modo == panel_ranuras.Modo.GUARDAR:
		var jugador: Node = get_tree().get_first_node_in_group("jugadores")
		SaveManager.guardar(jugador, ranura)
		despausar()
	elif panel_ranuras != null and modo == panel_ranuras.Modo.CARGAR:
		if not SaveManager.preparar_carga_ranura(ranura):
			return
		var ruta: String = SaveManager.obtener_escena_ranura(ranura)
		get_tree().paused = false
		visible = false
		SaveManager.cambiar_escena_con_carga(ruta)

func _on_ranura_borrada(_ranura: int) -> void:
	if btn_cargar:
		btn_cargar.disabled = not SaveManager.existe_alguna_partida()

func _on_menu() -> void:
	SaveManager.intentar_autoguardado(true)
	SaveManager._contando_tiempo = false
	get_tree().paused = false
	get_tree().change_scene_to_file("res://scenes/menus/Main_menu.tscn")
