extends Control

@onready var btn_iniciar: Button = $Botones/BtnIniciar
@onready var btn_cargar: Button = $Botones/BtnCargar
@onready var btn_opciones: Button = $Botones/BtnOpciones
@onready var btn_salir: Button = $Botones/BtnSalir
@onready var capa_ranuras: ColorRect = get_node_or_null("CapaRanuras")
@onready var panel_ranuras: VBoxContainer = get_node_or_null("CapaRanuras/Panel/PanelRanuras")

func _ready() -> void:
	SaveManager._contando_tiempo = false
	btn_iniciar.pressed.connect(_on_iniciar_pressed)
	btn_cargar.pressed.connect(_on_cargar_pressed)
	btn_opciones.pressed.connect(_on_opciones_pressed)
	btn_salir.pressed.connect(_on_salir_pressed)

	if panel_ranuras:
		if panel_ranuras.has_signal("ranura_elegida"):
			panel_ranuras.ranura_elegida.connect(_on_ranura_elegida)
		if panel_ranuras.has_signal("ranura_borrada"):
			panel_ranuras.ranura_borrada.connect(_on_ranura_borrada)
		if panel_ranuras.has_signal("volver_presionado"):
			panel_ranuras.volver_presionado.connect(_cerrar_ranuras)

	if capa_ranuras:
		capa_ranuras.visible = false

	_actualizar_boton_cargar()
	btn_iniciar.grab_focus()
	AudioManager.reproducir_musica_exploracion()

func _input(event: InputEvent) -> void:
	if capa_ranuras != null and capa_ranuras.visible:
		var es_escape: bool = event.is_action_pressed("ui_cancel")
		if not es_escape and event is InputEventKey:
			var kev: InputEventKey = event as InputEventKey
			es_escape = kev.pressed and not kev.echo and kev.keycode == KEY_ESCAPE
		if es_escape:
			get_viewport().set_input_as_handled()
			_cerrar_ranuras()

func _actualizar_boton_cargar() -> void:
	btn_cargar.visible = SaveManager.existe_alguna_partida()

func _abrir_ranuras(modo: int) -> void:
	if capa_ranuras == null or panel_ranuras == null:
		return
	panel_ranuras.actualizar_vista(modo)
	capa_ranuras.visible = true

func _cerrar_ranuras() -> void:
	if capa_ranuras:
		capa_ranuras.visible = false
	_actualizar_boton_cargar()
	btn_iniciar.grab_focus()

func _on_iniciar_pressed() -> void:
	if panel_ranuras != null:
		_abrir_ranuras(panel_ranuras.Modo.INICIAR)
	else:
		SaveManager.iniciar_nueva_partida(1)
		SaveManager.cambiar_escena_con_carga("res://scenes/levels/NivelBase.tscn")

func _on_cargar_pressed() -> void:
	if not SaveManager.existe_alguna_partida():
		_actualizar_boton_cargar()
		return
	if panel_ranuras != null:
		_abrir_ranuras(panel_ranuras.Modo.CARGAR)

func _on_ranura_elegida(ranura: int, modo: int) -> void:
	if panel_ranuras != null and modo == panel_ranuras.Modo.INICIAR:
		if SaveManager.existe_partida(ranura):
			if SaveManager.preparar_carga_ranura(ranura):
				var ruta_ex: String = SaveManager.obtener_escena_ranura(ranura)
				SaveManager.cambiar_escena_con_carga(ruta_ex)
		else:
			SaveManager.iniciar_nueva_partida(ranura)
			SaveManager.cambiar_escena_con_carga("res://scenes/levels/NivelBase.tscn")
	elif panel_ranuras != null and modo == panel_ranuras.Modo.CARGAR:
		if SaveManager.preparar_carga_ranura(ranura):
			var ruta: String = SaveManager.obtener_escena_ranura(ranura)
			SaveManager.cambiar_escena_con_carga(ruta)

func _on_ranura_borrada(_ranura: int) -> void:
	_actualizar_boton_cargar()

func _on_opciones_pressed() -> void:
	get_tree().change_scene_to_file("res://scenes/menus/Opciones.tscn")

func _on_salir_pressed() -> void:
	get_tree().quit()
