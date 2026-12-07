extends Control

@onready var btn_iniciar: Button = $Botones/BtnIniciar
@onready var btn_cargar: Button = $Botones/BtnCargar
@onready var btn_opciones: Button = $Botones/BtnOpciones
@onready var btn_salir: Button = $Botones/BtnSalir
@onready var logo_juego: TextureRect = get_node_or_null("LogoJuego")
@onready var telon_entrada: ColorRect = get_node_or_null("TelonEntrada")
@onready var capa_ranuras: ColorRect = get_node_or_null("CapaRanuras")
@onready var panel_ranuras: VBoxContainer = get_node_or_null("CapaRanuras/Panel/PanelRanuras")
@onready var capa_saltar_tutorial: ColorRect = get_node_or_null("CapaSaltarTutorial")
@onready var panel_saltar_tutorial: Panel = get_node_or_null("CapaSaltarTutorial/Panel")
@onready var btn_si_saltar: Button = get_node_or_null("CapaSaltarTutorial/Panel/Margen/VBox/BotonesConfirm/BtnSi")
@onready var btn_no_saltar: Button = get_node_or_null("CapaSaltarTutorial/Panel/Margen/VBox/BotonesConfirm/BtnNo")

var _tiempo_menu: float = 0.0
var _logo_y_base: float = 14.0
var _ranura_nueva_pendiente: int = 1
var _tween_tutorial_modal: Tween = null

func _ready() -> void:
	SaveManager._contando_tiempo = false
	btn_iniciar.pressed.connect(_on_iniciar_pressed)
	btn_cargar.pressed.connect(_on_cargar_pressed)
	btn_opciones.pressed.connect(_on_opciones_pressed)
	btn_salir.pressed.connect(_on_salir_pressed)

	if logo_juego:
		_logo_y_base = logo_juego.offset_top

	if telon_entrada:
		telon_entrada.color = Color(0.01, 0.03, 0.04, 1.0)
		var tw: Tween = create_tween()
		tw.tween_property(telon_entrada, "color:a", 0.0, 0.42).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		tw.finished.connect(func() -> void:
			if is_instance_valid(telon_entrada):
				telon_entrada.visible = false
		)

	if panel_ranuras:
		if panel_ranuras.has_signal("ranura_elegida"):
			panel_ranuras.ranura_elegida.connect(_on_ranura_elegida)
		if panel_ranuras.has_signal("ranura_borrada"):
			panel_ranuras.ranura_borrada.connect(_on_ranura_borrada)
		if panel_ranuras.has_signal("volver_presionado"):
			panel_ranuras.volver_presionado.connect(_cerrar_ranuras)

	if capa_ranuras:
		capa_ranuras.visible = false
	if capa_saltar_tutorial:
		capa_saltar_tutorial.visible = false
	if btn_si_saltar:
		btn_si_saltar.pressed.connect(_on_confirmar_saltar_tutorial.bind(true))
	if btn_no_saltar:
		btn_no_saltar.pressed.connect(_on_confirmar_saltar_tutorial.bind(false))

	_actualizar_boton_cargar()
	btn_iniciar.grab_focus()
	AudioManager.reproducir_musica_exploracion()

func _process(delta: float) -> void:
	_tiempo_menu += delta
	if logo_juego:
		var flote: float = sin(_tiempo_menu * 1.9) * 5.0
		logo_juego.offset_top = _logo_y_base + flote
		logo_juego.offset_bottom = _logo_y_base + 314.0 + flote

func _input(event: InputEvent) -> void:
	var es_escape: bool = event.is_action_pressed("ui_cancel")
	if not es_escape and event is InputEventKey:
		var kev: InputEventKey = event as InputEventKey
		es_escape = kev.pressed and not kev.echo and kev.keycode == KEY_ESCAPE
	if not es_escape:
		return

	if capa_saltar_tutorial != null and capa_saltar_tutorial.visible:
		get_viewport().set_input_as_handled()
		_cerrar_modal_saltar_tutorial()
	elif capa_ranuras != null and capa_ranuras.visible:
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
	if capa_saltar_tutorial:
		capa_saltar_tutorial.visible = false
	_actualizar_boton_cargar()
	btn_iniciar.grab_focus()

func _on_iniciar_pressed() -> void:
	if panel_ranuras != null:
		_abrir_ranuras(panel_ranuras.Modo.INICIAR)
	else:
		_abrir_modal_saltar_tutorial(1)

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
			_abrir_modal_saltar_tutorial(ranura)
	elif panel_ranuras != null and modo == panel_ranuras.Modo.CARGAR:
		if SaveManager.preparar_carga_ranura(ranura):
			var ruta: String = SaveManager.obtener_escena_ranura(ranura)
			SaveManager.cambiar_escena_con_carga(ruta)

func _abrir_modal_saltar_tutorial(ranura: int) -> void:
	_ranura_nueva_pendiente = ranura
	if capa_saltar_tutorial == null:
		SaveManager.iniciar_nueva_partida(ranura)
		SaveManager.cambiar_escena_con_carga("res://scenes/levels/NivelBase.tscn")
		return
	if capa_ranuras:
		capa_ranuras.visible = false
	capa_saltar_tutorial.visible = true
	capa_saltar_tutorial.modulate.a = 0.0
	if panel_saltar_tutorial:
		panel_saltar_tutorial.pivot_offset = panel_saltar_tutorial.size * 0.5
		panel_saltar_tutorial.scale = Vector2(0.92, 0.92)
	if _tween_tutorial_modal and _tween_tutorial_modal.is_running():
		_tween_tutorial_modal.kill()
	_tween_tutorial_modal = create_tween().set_parallel(true)
	_tween_tutorial_modal.tween_property(capa_saltar_tutorial, "modulate:a", 1.0, 0.20).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	if panel_saltar_tutorial:
		_tween_tutorial_modal.tween_property(panel_saltar_tutorial, "scale", Vector2.ONE, 0.24).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if btn_no_saltar:
		btn_no_saltar.grab_focus()

func _cerrar_modal_saltar_tutorial() -> void:
	if capa_saltar_tutorial:
		capa_saltar_tutorial.visible = false
	if panel_ranuras != null and capa_ranuras != null:
		capa_ranuras.visible = true
	else:
		btn_iniciar.grab_focus()

func _on_confirmar_saltar_tutorial(saltar: bool) -> void:
	if capa_saltar_tutorial:
		capa_saltar_tutorial.visible = false
	SaveManager.iniciar_nueva_partida(_ranura_nueva_pendiente)
	if saltar:
		SaveManager.marcar_tutorial_saltado()
	SaveManager.cambiar_escena_con_carga("res://scenes/levels/NivelBase.tscn")

func _on_ranura_borrada(_ranura: int) -> void:
	_actualizar_boton_cargar()

func _on_opciones_pressed() -> void:
	get_tree().change_scene_to_file("res://scenes/menus/Opciones.tscn")

func _on_salir_pressed() -> void:
	get_tree().quit()
