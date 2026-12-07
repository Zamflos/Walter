extends CanvasLayer

@onready var barra_salud: TextureRect = $BarraSalud
@onready var barra_bilis: TextureRect = $BarraBilis
@onready var icono_salud: TextureRect = get_node_or_null("IconoSalud")
@onready var icono_bilis: TextureRect = get_node_or_null("IconoBilis")
@onready var valor_salud: Label = get_node_or_null("ValorSalud")
@onready var valor_bilis: Label = get_node_or_null("ValorBilis")
@onready var indicador_tanque: Panel = get_node_or_null("IndicadorTanque")
@onready var barra_carga_tanque: ColorRect = get_node_or_null("IndicadorTanque/BarraCargaTanque")
@onready var label_indicador_tanque: Label = get_node_or_null("IndicadorTanque/LabelIndicadorTanque")
@onready var fondo_inventario: ColorRect = get_node_or_null("FondoInventario")
@onready var panel_inventario: Panel = $PanelInventario
@onready var btn_inventario: Button = get_node_or_null("BtnInventario")
@onready var btn_pausa: Button = $BtnPausa
@onready var menu_pausa: CanvasLayer = $Node2D   # ← nombre real del nodo de pausa

# Exportamos las dos texturas para asignarlas fácilmente desde el Inspector
const TEXTURA_TANQUE_LLENO_DEFAULT: Texture2D = preload("res://assets/sprites/player/tanqueOxigeno.png")
const TEXTURA_TANQUE_ROTO_DEFAULT: Texture2D = preload("res://assets/sprites/player/tanqueOxigenoDañado.png")
const TEXTURA_LLAVE_JEFE: Texture2D = preload("res://assets/sprites/ui/objetos/llave_jefe.png")
const TEXTURA_PANEL_POPUP: Texture2D = preload("res://assets/sprites/ui/tema_abismo/panel_popup.png")
const TEMA_HUD: Theme = preload("res://assets/sprites/ui/menu/tema_menu.tres")
const SHADER_CRISTAL_LIGERO: Shader = preload("res://assets/shaders/cristal_hud_ligero.gdshader")
const TESORO_SCRIPT := preload("res://scripts/levels/tesoro_ultimo_aliento.gd")

@export var textura_tanque_lleno: Texture2D
@export var textura_tanque_roto: Texture2D

@onready var tanque1: TextureRect = $Tanque1
@onready var tanque2: TextureRect = $Tanque2
@onready var tanque3: TextureRect = $Tanque3
@onready var marco_hud: NinePatchRect = get_node_or_null("NinePatchRect")
@onready var fondo_hud: ColorRect = get_node_or_null("NinePatchRect/FondoHUD")

var _jugador: Node = null
var _salud_maxima: float = 100.0
var _bilis_maxima: float = 100.0
var _salud_actual: float = 100.0
var _bilis_actual: float = 0.0
var _tanques_actuales: int = 3
var _costo_curacion: float = 30.0
var _costo_recuperar_tanque: float = 45.0
var _porcentaje_salud: float = 1.0
var _porcentaje_bilis: float = 0.0
var _tween_salud: Tween = null
var _tween_bilis: Tween = null
var _lbl_autoguardado: Label = null
var _tween_autoguardado: Tween = null
var _mat_fondo_alto: Material = null
var _mat_fondo_ligero: ShaderMaterial = null
var _tiempo_hud: float = 0.0
var _insignia_llave: PanelContainer = null
var _insignia_tesoro: PanelContainer = null
var _icono_insignia_tesoro: TextureRect = null
var _lbl_cd_tesoro: Label = null
var _panel_aviso: PanelContainer = null
var _lbl_aviso_titulo: Label = null
var _lbl_aviso_sub: Label = null
var _tween_aviso: Tween = null

# Inventario - Tesoro Último Aliento
var _tex_octagono_dorado: Texture2D = null
var _tex_octagono_gris: Texture2D = null
var _inv_vacio_caja: PanelContainer = null
var _inv_vacio: Label = null
var _inv_tarjeta_tesoro: PanelContainer = null
var _inv_marco_icono: PanelContainer = null
var _inv_icono_tesoro: TextureRect = null
var _inv_lbl_nombre: Label = null
var _inv_lbl_estado: Label = null
var _inv_lbl_tipo: Label = null
var _inv_lbl_desc: Label = null
var _inv_lbl_detalle: Label = null
var _inv_btn_equipar: Button = null
var _tween_inventario: Tween = null

func _ready() -> void:
	if textura_tanque_lleno == null:
		textura_tanque_lleno = TEXTURA_TANQUE_LLENO_DEFAULT
	if textura_tanque_roto == null:
		textura_tanque_roto = TEXTURA_TANQUE_ROTO_DEFAULT

	if fondo_inventario:
		fondo_inventario.visible = false
	if panel_inventario:
		panel_inventario.visible = false
	if indicador_tanque:
		indicador_tanque.visible = false

	# Guardar material original del fondo de cristal y preparar variante sin copia de pantalla
	if fondo_hud:
		_mat_fondo_alto = fondo_hud.material
		_mat_fondo_ligero = ShaderMaterial.new()
		_mat_fondo_ligero.shader = SHADER_CRISTAL_LIGERO
	if marco_hud:
		marco_hud.material = null

	if Settings:
		if not Settings.ajustes_cambiados.is_connected(_aplicar_ajustes_hud):
			Settings.ajustes_cambiados.connect(_aplicar_ajustes_hud)
		_aplicar_ajustes_hud()

	_crear_indicador_autoguardado()
	_crear_insignia_llave_y_avisos()
	_construir_inventario()
	if SaveManager:
		if SaveManager.has_signal("autoguardado_realizado") and not SaveManager.autoguardado_realizado.is_connected(_on_autoguardado_realizado):
			SaveManager.autoguardado_realizado.connect(_on_autoguardado_realizado)
		if SaveManager.has_signal("evento_actualizado") and not SaveManager.evento_actualizado.is_connected(_on_evento_guardado):
			SaveManager.evento_actualizado.connect(_on_evento_guardado)
		if SaveManager.has_signal("estado_cargado") and not SaveManager.estado_cargado.is_connected(_on_estado_guardado_cargado):
			SaveManager.estado_cargado.connect(_on_estado_guardado_cargado)
	_actualizar_insignia_llave()
	_actualizar_inventario_ui()

	if btn_inventario:
		btn_inventario.focus_mode = Control.FOCUS_NONE
		btn_inventario.pressed.connect(_on_inventario_alternado)
	if btn_pausa and menu_pausa:
		btn_pausa.focus_mode = Control.FOCUS_NONE
		btn_pausa.pressed.connect(_on_pausa_pressed)

	_jugador = get_tree().get_first_node_in_group("jugadores")
	if _jugador:
		if _jugador.has_signal("salud_cambiada"):
			_jugador.salud_cambiada.connect(_on_salud_cambiada)
		if _jugador.has_signal("bilis_cambiada"):
			_jugador.bilis_cambiada.connect(_on_bilis_cambiada)
		if _jugador.has_signal("inventario_alternado"):
			_jugador.inventario_alternado.connect(_on_inventario_alternado)
		if _jugador.has_signal("ultimo_aliento_cambiado"):
			_jugador.ultimo_aliento_cambiado.connect(_actualizar_inventario_ui)

		if "salud_maxima" in _jugador:
			_salud_maxima = maxf(float(_jugador.salud_maxima), 1.0)
		if "bilis_maxima" in _jugador:
			_bilis_maxima = maxf(float(_jugador.bilis_maxima), 1.0)
		if "costo_curacion" in _jugador:
			_costo_curacion = float(_jugador.costo_curacion)
		if "costo_recuperar_tanque" in _jugador:
			_costo_recuperar_tanque = float(_jugador.costo_recuperar_tanque)
		if "salud_actual" in _jugador and "tanques_reserva" in _jugador:
			_salud_actual = float(_jugador.salud_actual)
			_tanques_actuales = int(_jugador.tanques_reserva)
			_actualizar_barra_salud(_salud_actual, true)
			actualizar_tanques(_tanques_actuales)
		if "bilis_actual" in _jugador:
			_bilis_actual = float(_jugador.bilis_actual)
			_actualizar_barra_bilis(_bilis_actual, true)

	_actualizar_alertas_y_tanque(0.0)
	_actualizar_inventario_ui()

func _process(delta: float) -> void:
	_tiempo_hud += delta
	_actualizar_alertas_y_tanque(delta)
	_actualizar_estado_insignia_tesoro()

func _input(event: InputEvent) -> void:
	if panel_inventario == null or not panel_inventario.visible or get_tree().paused:
		return
	if event.is_action_pressed("interactuar"):
		get_viewport().set_input_as_handled()
		_alternar_equipar_tesoro()
		return
	var es_escape: bool = event.is_action_pressed("ui_cancel")
	if not es_escape and event is InputEventKey:
		var kev: InputEventKey = event as InputEventKey
		es_escape = kev.pressed and not kev.echo and kev.keycode == KEY_ESCAPE
	if es_escape:
		get_viewport().set_input_as_handled()
		_establecer_inventario_abierto(false)
		AudioManager.reproducir_sfx("click_menu", -5.0, 0.06)

func _on_salud_cambiada(salud: float, tanques: int) -> void:
	_salud_actual = salud
	_tanques_actuales = tanques
	_actualizar_barra_salud(salud, false)
	actualizar_tanques(tanques)

func actualizar_tanques(cantidad: int) -> void:
	var llena: Texture2D = textura_tanque_lleno if textura_tanque_lleno != null else TEXTURA_TANQUE_LLENO_DEFAULT
	var rota: Texture2D = textura_tanque_roto if textura_tanque_roto != null else TEXTURA_TANQUE_ROTO_DEFAULT
	var tanques: Array[TextureRect] = [tanque1, tanque2, tanque3]
	for i: int in tanques.size():
		var t: TextureRect = tanques[i]
		if t:
			t.texture = llena if cantidad >= (i + 1) else rota
			t.modulate = Color.WHITE

func _on_bilis_cambiada(nuevo_valor: float) -> void:
	_bilis_actual = nuevo_valor
	_actualizar_barra_bilis(nuevo_valor, false)

func _actualizar_barra_salud(salud: float, inmediato: bool) -> void:
	var objetivo: float = clampf(salud / _salud_maxima, 0.0, 1.0)
	if valor_salud:
		valor_salud.text = "%d%%" % int(round(objetivo * 100.0))
	if barra_salud == null or not (barra_salud.material is ShaderMaterial):
		_porcentaje_salud = objetivo
		return
	var mat: ShaderMaterial = barra_salud.material as ShaderMaterial
	if _tween_salud and _tween_salud.is_running():
		_tween_salud.kill()
	if inmediato or not is_inside_tree():
		_porcentaje_salud = objetivo
		mat.set_shader_parameter("porcentaje", objetivo)
		return
	var actual_param: Variant = mat.get_shader_parameter("porcentaje")
	var inicio: float = float(actual_param) if (actual_param is float or actual_param is int) else _porcentaje_salud
	_porcentaje_salud = objetivo
	_tween_salud = create_tween()
	_tween_salud.tween_method(
		func(valor: float) -> void: mat.set_shader_parameter("porcentaje", valor),
		inicio,
		objetivo,
		0.18
	).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)

func _actualizar_barra_bilis(bilis: float, inmediato: bool) -> void:
	var objetivo: float = clampf(bilis / _bilis_maxima, 0.0, 1.0)
	if valor_bilis:
		valor_bilis.text = "%d%%" % int(round(objetivo * 100.0))
	if barra_bilis == null or not (barra_bilis.material is ShaderMaterial):
		_porcentaje_bilis = objetivo
		return
	var mat: ShaderMaterial = barra_bilis.material as ShaderMaterial
	if _tween_bilis and _tween_bilis.is_running():
		_tween_bilis.kill()
	if inmediato or not is_inside_tree():
		_porcentaje_bilis = objetivo
		mat.set_shader_parameter("porcentaje", objetivo)
		return
	var actual_param: Variant = mat.get_shader_parameter("porcentaje")
	var inicio: float = float(actual_param) if (actual_param is float or actual_param is int) else _porcentaje_bilis
	_porcentaje_bilis = objetivo
	_tween_bilis = create_tween()
	_tween_bilis.tween_method(
		func(valor: float) -> void: mat.set_shader_parameter("porcentaje", valor),
		inicio,
		objetivo,
		0.18
	).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)

func _actualizar_alertas_y_tanque(_delta: float) -> void:
	var salud_baja: bool = _porcentaje_salud > 0.0 and _porcentaje_salud <= 0.30
	var puede_tanque: bool = false
	var prog_tanque: float = 0.0
	if is_instance_valid(_jugador):
		if _jugador.has_method("puede_recargar_tanque"):
			puede_tanque = bool(_jugador.puede_recargar_tanque())
		if _jugador.has_method("progreso_recarga_tanque"):
			prog_tanque = float(_jugador.progreso_recarga_tanque())

	var puede_curar_salud: bool = _salud_actual < _salud_maxima and _bilis_actual >= _costo_curacion

	# Pulso animado en el shader de Salud (alerta baja vida) y Bilis (lista para curar o restaurar tanque)
	if barra_salud and barra_salud.material is ShaderMaterial:
		(barra_salud.material as ShaderMaterial).set_shader_parameter("pulso_alerta", 1.0 if salud_baja else 0.0)
	if barra_bilis and barra_bilis.material is ShaderMaterial:
		var alerta_bilis: float = 1.0 if puede_tanque else (0.65 if puede_curar_salud else 0.0)
		(barra_bilis.material as ShaderMaterial).set_shader_parameter("pulso_alerta", alerta_bilis)

	# Pequeño brillo vivo en los iconos cuando están activos/en alerta
	var pulso: float = 0.5 + 0.5 * sin(_tiempo_hud * 6.0)
	if icono_salud:
		icono_salud.modulate = Color(1.0, 0.72 + 0.28 * pulso, 0.72 + 0.28 * pulso, 1.0) if salud_baja else Color.WHITE
	if icono_bilis:
		icono_bilis.modulate = Color(1.0 + 0.16 * pulso, 1.0 + 0.12 * pulso, 0.88 + 0.12 * pulso, 1.0) if (puede_tanque or puede_curar_salud) else Color.WHITE

	# Indicador visual cuando se puede recuperar un tanque de oxígeno (en la placa superior derecha del marco)
	var tanques: Array[TextureRect] = [tanque1, tanque2, tanque3]
	for i: int in tanques.size():
		var t: TextureRect = tanques[i]
		if t == null:
			continue
		if puede_tanque and i == _tanques_actuales:
			# Resalta con pulso dorado-turquesa exactamente el siguiente tanque roto recuperable
			t.modulate = Color(0.68 + 0.45 * pulso, 1.0 + 0.22 * pulso, 0.85 + 0.25 * pulso, 1.0)
		else:
			t.modulate = Color.WHITE

	if indicador_tanque == null:
		return

	if not puede_tanque and prog_tanque <= 0.0:
		indicador_tanque.visible = false
		return

	indicador_tanque.visible = true
	var es_movil: bool = Settings != null and Settings.es_dispositivo_movil()
	if prog_tanque > 0.0:
		if label_indicador_tanque:
			label_indicador_tanque.text = "RECARGANDO O₂..."
			label_indicador_tanque.add_theme_color_override("font_color", Color(1.0, 0.96, 0.62, 1.0))
		if barra_carga_tanque:
			barra_carga_tanque.offset_right = 2.0 + 148.0 * clampf(prog_tanque, 0.0, 1.0)
			barra_carga_tanque.color = Color(0.32, 0.98, 0.76, 0.52).lerp(Color(1.0, 0.88, 0.34, 0.68), prog_tanque)
		indicador_tanque.modulate = Color.WHITE
	else:
		if label_indicador_tanque:
			label_indicador_tanque.text = "CURAR 2s · +1 O₂" if es_movil else "[F] 2s · +1 O₂"
			label_indicador_tanque.add_theme_color_override("font_color", Color(0.82, 1.0, 0.92, 1.0).lerp(Color(1.0, 0.95, 0.62, 1.0), pulso * 0.65))
		if barra_carga_tanque:
			barra_carga_tanque.offset_right = 2.0
		indicador_tanque.modulate = Color(0.92 + 0.14 * pulso, 1.0, 0.94 + 0.08 * pulso, 0.82 + 0.18 * pulso)

func _on_inventario_alternado() -> void:
	if panel_inventario:
		_establecer_inventario_abierto(not panel_inventario.visible)
		AudioManager.reproducir_sfx("click_menu", -4.0, 0.06)

func _establecer_inventario_abierto(abierto: bool) -> void:
	if panel_inventario == null:
		return
	if _tween_inventario and _tween_inventario.is_running():
		_tween_inventario.kill()
	if abierto:
		_actualizar_inventario_ui()
		if fondo_inventario:
			fondo_inventario.visible = true
			fondo_inventario.modulate.a = 0.0
		panel_inventario.visible = true
		panel_inventario.pivot_offset = panel_inventario.size * 0.5
		panel_inventario.scale = Vector2(0.94, 0.94)
		panel_inventario.modulate.a = 0.0
		_tween_inventario = create_tween().set_parallel(true)
		if fondo_inventario:
			_tween_inventario.tween_property(fondo_inventario, "modulate:a", 1.0, 0.18).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		_tween_inventario.tween_property(panel_inventario, "modulate:a", 1.0, 0.18).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		_tween_inventario.tween_property(panel_inventario, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	else:
		panel_inventario.visible = false
		if fondo_inventario:
			fondo_inventario.visible = false

func _on_pausa_pressed() -> void:
	if menu_pausa:
		menu_pausa.pausar()

func _aplicar_ajustes_hud() -> void:
	var usar_refraccion: bool = Settings != null and Settings.calidad_grafica >= Settings.Calidad.ALTO and Settings.filtro_agua
	if fondo_hud:
		if usar_refraccion and _mat_fondo_alto != null:
			fondo_hud.material = _mat_fondo_alto
			if _mat_fondo_alto is ShaderMaterial:
				var m2: ShaderMaterial = _mat_fondo_alto as ShaderMaterial
				m2.set_shader_parameter("use_screen_refraction", true)
				m2.set_shader_parameter("detail_opacity", 1.0)
		elif _mat_fondo_ligero != null:
			fondo_hud.material = _mat_fondo_ligero

func _crear_indicador_autoguardado() -> void:
	_lbl_autoguardado = Label.new()
	_lbl_autoguardado.name = "IndicadorAutoguardado"
	_lbl_autoguardado.text = "Guardado automático"
	_lbl_autoguardado.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_lbl_autoguardado.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_lbl_autoguardado.offset_left = -360.0
	_lbl_autoguardado.offset_right = -16.0
	_lbl_autoguardado.offset_top = 80.0
	_lbl_autoguardado.offset_bottom = 110.0
	_lbl_autoguardado.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lbl_autoguardado.add_theme_font_size_override("font_size", 18)
	_lbl_autoguardado.add_theme_color_override("font_color", Color(0.55, 0.98, 0.86, 1.0))
	_lbl_autoguardado.add_theme_color_override("font_outline_color", Color(0.02, 0.06, 0.06, 0.95))
	_lbl_autoguardado.add_theme_constant_override("outline_size", 4)
	_lbl_autoguardado.modulate.a = 0.0
	add_child(_lbl_autoguardado)

func _on_autoguardado_realizado(ranura: int) -> void:
	if _lbl_autoguardado == null or not is_inside_tree():
		return
	_lbl_autoguardado.text = "Guardado automático (Ranura %d)" % ranura
	if _tween_autoguardado and _tween_autoguardado.is_running():
		_tween_autoguardado.kill()
	_tween_autoguardado = create_tween()
	_tween_autoguardado.tween_property(_lbl_autoguardado, "modulate:a", 0.95, 0.2)
	_tween_autoguardado.tween_interval(1.1)
	_tween_autoguardado.tween_property(_lbl_autoguardado, "modulate:a", 0.0, 0.45)

func _crear_insignia_llave_y_avisos() -> void:
	# Insignia visible en el HUD mientras Walter lleva la Llave del Coloso
	_insignia_llave = PanelContainer.new()
	_insignia_llave.name = "InsigniaLlave"
	_insignia_llave.offset_left = 398.0
	_insignia_llave.offset_top = 74.0
	_insignia_llave.offset_right = 446.0
	_insignia_llave.offset_bottom = 122.0
	_insignia_llave.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var st_llave := StyleBoxFlat.new()
	st_llave.bg_color = Color(0.05, 0.13, 0.13, 0.90)
	st_llave.border_width_left = 2
	st_llave.border_width_top = 2
	st_llave.border_width_right = 2
	st_llave.border_width_bottom = 2
	st_llave.border_color = Color(0.86, 0.74, 0.32, 0.95)
	st_llave.corner_radius_top_left = 8
	st_llave.corner_radius_top_right = 8
	st_llave.corner_radius_bottom_right = 8
	st_llave.corner_radius_bottom_left = 8
	st_llave.content_margin_left = 4.0
	st_llave.content_margin_top = 4.0
	st_llave.content_margin_right = 4.0
	st_llave.content_margin_bottom = 4.0
	_insignia_llave.add_theme_stylebox_override("panel", st_llave)
	var tex_rect := TextureRect.new()
	tex_rect.texture = TEXTURA_LLAVE_JEFE
	tex_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tex_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tex_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_insignia_llave.add_child(tex_rect)
	_insignia_llave.visible = false
	add_child(_insignia_llave)

	# Banner inferior sutil para pistas de compuerta sellada y obtención de reliquias
	_panel_aviso = PanelContainer.new()
	_panel_aviso.name = "BannerExploracion"
	_panel_aviso.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_panel_aviso.offset_left = -310.0
	_panel_aviso.offset_right = 310.0
	_panel_aviso.offset_top = -126.0
	_panel_aviso.offset_bottom = -50.0
	_panel_aviso.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel_aviso.theme = TEMA_HUD
	var st_aviso := StyleBoxFlat.new()
	st_aviso.bg_color = Color(0.04, 0.11, 0.11, 0.92)
	st_aviso.border_width_left = 2
	st_aviso.border_width_top = 2
	st_aviso.border_width_right = 2
	st_aviso.border_width_bottom = 2
	st_aviso.border_color = Color(0.74, 0.64, 0.30, 0.92)
	st_aviso.corner_radius_top_left = 8
	st_aviso.corner_radius_top_right = 8
	st_aviso.corner_radius_bottom_right = 8
	st_aviso.corner_radius_bottom_left = 8
	st_aviso.content_margin_left = 20.0
	st_aviso.content_margin_top = 10.0
	st_aviso.content_margin_right = 20.0
	st_aviso.content_margin_bottom = 10.0
	_panel_aviso.add_theme_stylebox_override("panel", st_aviso)

	var vbox := VBoxContainer.new()
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_theme_constant_override("separation", 2)
	_panel_aviso.add_child(vbox)

	_lbl_aviso_titulo = Label.new()
	_lbl_aviso_titulo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl_aviso_titulo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lbl_aviso_titulo.add_theme_font_size_override("font_size", 16)
	_lbl_aviso_titulo.add_theme_color_override("font_outline_color", Color(0.02, 0.05, 0.05, 0.98))
	_lbl_aviso_titulo.add_theme_constant_override("outline_size", 4)
	vbox.add_child(_lbl_aviso_titulo)

	_lbl_aviso_sub = Label.new()
	_lbl_aviso_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl_aviso_sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_lbl_aviso_sub.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lbl_aviso_sub.add_theme_font_size_override("font_size", 12)
	_lbl_aviso_sub.add_theme_color_override("font_color", Color(0.84, 0.94, 0.90, 0.95))
	_lbl_aviso_sub.add_theme_color_override("font_outline_color", Color(0.02, 0.05, 0.05, 0.96))
	_lbl_aviso_sub.add_theme_constant_override("outline_size", 3)
	vbox.add_child(_lbl_aviso_sub)

	_panel_aviso.modulate.a = 0.0
	_panel_aviso.visible = false
	add_child(_panel_aviso)

func _on_evento_guardado(_id_evento: String, _valor: Variant) -> void:
	_actualizar_insignia_llave()
	_actualizar_inventario_ui()

func _on_estado_guardado_cargado() -> void:
	_actualizar_insignia_llave()
	_actualizar_inventario_ui()

func _actualizar_insignia_llave() -> void:
	if _insignia_llave == null or SaveManager == null:
		return
	var tiene_llave: bool = SaveManager.evento_completado("llave_jefe_obtenida")
	var puerta_abierta: bool = SaveManager.evento_completado("puerta_jefe_abierta") or SaveManager.evento_completado("jefe1_derrotado")
	_insignia_llave.visible = tiene_llave and not puerta_abierta

func _construir_inventario() -> void:
	_tex_octagono_dorado = TESORO_SCRIPT.crear_textura_octagono(112, true)
	_tex_octagono_gris = TESORO_SCRIPT.crear_textura_octagono(112, false)

	# Insignia discreta en el HUD cuando Último Aliento está equipado
	_insignia_tesoro = PanelContainer.new()
	_insignia_tesoro.name = "InsigniaTesoroUltimoAliento"
	_insignia_tesoro.offset_left = 454.0
	_insignia_tesoro.offset_top = 74.0
	_insignia_tesoro.offset_right = 502.0
	_insignia_tesoro.offset_bottom = 122.0
	_insignia_tesoro.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var st_ins := StyleBoxFlat.new()
	st_ins.bg_color = Color(0.05, 0.13, 0.13, 0.90)
	st_ins.border_width_left = 2
	st_ins.border_width_top = 2
	st_ins.border_width_right = 2
	st_ins.border_width_bottom = 2
	st_ins.border_color = Color(0.96, 0.82, 0.30, 0.95)
	st_ins.corner_radius_top_left = 8
	st_ins.corner_radius_top_right = 8
	st_ins.corner_radius_bottom_right = 8
	st_ins.corner_radius_bottom_left = 8
	st_ins.content_margin_left = 4.0
	st_ins.content_margin_top = 4.0
	st_ins.content_margin_right = 4.0
	st_ins.content_margin_bottom = 4.0
	_insignia_tesoro.add_theme_stylebox_override("panel", st_ins)

	var capa_ins := Control.new()
	capa_ins.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_insignia_tesoro.add_child(capa_ins)

	_icono_insignia_tesoro = TextureRect.new()
	_icono_insignia_tesoro.set_anchors_preset(Control.PRESET_FULL_RECT)
	_icono_insignia_tesoro.texture = _tex_octagono_dorado
	_icono_insignia_tesoro.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_icono_insignia_tesoro.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_icono_insignia_tesoro.mouse_filter = Control.MOUSE_FILTER_IGNORE
	capa_ins.add_child(_icono_insignia_tesoro)

	_lbl_cd_tesoro = Label.new()
	_lbl_cd_tesoro.set_anchors_preset(Control.PRESET_FULL_RECT)
	_lbl_cd_tesoro.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl_cd_tesoro.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_lbl_cd_tesoro.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lbl_cd_tesoro.add_theme_font_size_override("font_size", 13)
	_lbl_cd_tesoro.add_theme_color_override("font_color", Color(1.0, 0.98, 0.82, 1.0))
	_lbl_cd_tesoro.add_theme_color_override("font_outline_color", Color(0.02, 0.05, 0.05, 0.98))
	_lbl_cd_tesoro.add_theme_constant_override("outline_size", 4)
	_lbl_cd_tesoro.visible = false
	capa_ins.add_child(_lbl_cd_tesoro)

	_insignia_tesoro.visible = false
	add_child(_insignia_tesoro)

	if panel_inventario == null:
		return

	# Usar el diseño abisal nativo de tema_menu.tres (panel_opciones.png, panel_subcard.png y panel_popup.png)
	panel_inventario.theme = TEMA_HUD

	var margen := MarginContainer.new()
	margen.set_anchors_preset(Control.PRESET_FULL_RECT)
	margen.add_theme_constant_override("margin_left", 48)
	margen.add_theme_constant_override("margin_top", 40)
	margen.add_theme_constant_override("margin_right", 48)
	margen.add_theme_constant_override("margin_bottom", 38)
	panel_inventario.add_child(margen)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 12)
	margen.add_child(vbox)

	# Encabezado al estilo de Pausa / PantallaTutorial
	var hbox_top := HBoxContainer.new()
	vbox.add_child(hbox_top)

	var vbox_titulo := VBoxContainer.new()
	vbox_titulo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vbox_titulo.add_theme_constant_override("separation", 2)
	hbox_top.add_child(vbox_titulo)

	var lbl_sub := Label.new()
	lbl_sub.text = "RELIQUIAS DEL ABISMO · PASIVAS"
	lbl_sub.add_theme_font_size_override("font_size", 12)
	lbl_sub.add_theme_color_override("font_color", Color(0.42, 0.96, 0.86, 1.0))
	vbox_titulo.add_child(lbl_sub)

	var lbl_titulo := Label.new()
	lbl_titulo.text = "INVENTARIO"
	lbl_titulo.add_theme_font_size_override("font_size", 28)
	lbl_titulo.add_theme_color_override("font_color", Color(0.92, 0.94, 0.78, 1.0))
	lbl_titulo.add_theme_color_override("font_outline_color", Color(0.02, 0.06, 0.07, 0.95))
	lbl_titulo.add_theme_constant_override("outline_size", 5)
	vbox_titulo.add_child(lbl_titulo)

	var pill_cerrar := PanelContainer.new()
	pill_cerrar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	pill_cerrar.theme_type_variation = &"SubTarjeta"
	hbox_top.add_child(pill_cerrar)

	var lbl_cerrar := Label.new()
	lbl_cerrar.text = "[TAB] Cerrar"
	lbl_cerrar.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl_cerrar.add_theme_font_size_override("font_size", 12)
	lbl_cerrar.add_theme_color_override("font_color", Color(0.74, 0.96, 0.90, 0.95))
	pill_cerrar.add_child(lbl_cerrar)

	# Estado vacío antes de encontrar el tesoro (dentro de SubTarjeta del tema abismo)
	_inv_vacio_caja = PanelContainer.new()
	_inv_vacio_caja.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_inv_vacio_caja.theme_type_variation = &"SubTarjeta"
	vbox.add_child(_inv_vacio_caja)

	_inv_vacio = Label.new()
	_inv_vacio.text = "Aún no has encontrado tesoros perdidos.\nExplora las plataformas del lado derecho del mapa."
	_inv_vacio.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_inv_vacio.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_inv_vacio.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_inv_vacio.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_inv_vacio.add_theme_font_size_override("font_size", 16)
	_inv_vacio.add_theme_color_override("font_color", Color(0.76, 0.88, 0.86, 0.90))
	_inv_vacio_caja.add_child(_inv_vacio)

	# Tarjeta del Tesoro - Último aliento usando panel_subcard.png (SubTarjeta)
	_inv_tarjeta_tesoro = PanelContainer.new()
	_inv_tarjeta_tesoro.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_inv_tarjeta_tesoro.theme_type_variation = &"SubTarjeta"
	vbox.add_child(_inv_tarjeta_tesoro)

	var vbox_card := VBoxContainer.new()
	vbox_card.add_theme_constant_override("separation", 14)
	_inv_tarjeta_tesoro.add_child(vbox_card)

	var hbox_item := HBoxContainer.new()
	hbox_item.add_theme_constant_override("separation", 18)
	hbox_item.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vbox_card.add_child(hbox_item)

	# Marco marino del icono con textura panel_popup.png
	_inv_marco_icono = PanelContainer.new()
	_inv_marco_icono.custom_minimum_size = Vector2(118.0, 118.0)
	_inv_marco_icono.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var st_ico := StyleBoxTexture.new()
	st_ico.texture = TEXTURA_PANEL_POPUP
	st_ico.texture_margin_left = 18.0
	st_ico.texture_margin_top = 18.0
	st_ico.texture_margin_right = 18.0
	st_ico.texture_margin_bottom = 18.0
	st_ico.content_margin_left = 10.0
	st_ico.content_margin_top = 10.0
	st_ico.content_margin_right = 10.0
	st_ico.content_margin_bottom = 10.0
	_inv_marco_icono.add_theme_stylebox_override("panel", st_ico)
	hbox_item.add_child(_inv_marco_icono)

	_inv_icono_tesoro = TextureRect.new()
	_inv_icono_tesoro.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_inv_icono_tesoro.custom_minimum_size = Vector2(96.0, 96.0)
	_inv_icono_tesoro.texture = _tex_octagono_gris
	_inv_icono_tesoro.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_inv_icono_tesoro.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_inv_marco_icono.add_child(_inv_icono_tesoro)

	var vbox_info := VBoxContainer.new()
	vbox_info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vbox_info.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	vbox_info.add_theme_constant_override("separation", 6)
	hbox_item.add_child(vbox_info)

	var hbox_nom := HBoxContainer.new()
	hbox_nom.add_theme_constant_override("separation", 8)
	vbox_info.add_child(hbox_nom)

	_inv_lbl_nombre = Label.new()
	_inv_lbl_nombre.text = "Tesoro - Último aliento"
	_inv_lbl_nombre.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_inv_lbl_nombre.add_theme_font_size_override("font_size", 19)
	_inv_lbl_nombre.add_theme_color_override("font_outline_color", Color(0.02, 0.05, 0.05, 0.95))
	_inv_lbl_nombre.add_theme_constant_override("outline_size", 4)
	hbox_nom.add_child(_inv_lbl_nombre)

	_inv_lbl_estado = Label.new()
	_inv_lbl_estado.text = "NO EQUIPADO"
	_inv_lbl_estado.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_inv_lbl_estado.add_theme_font_size_override("font_size", 12)
	hbox_nom.add_child(_inv_lbl_estado)

	_inv_lbl_tipo = Label.new()
	_inv_lbl_tipo.text = "Habilidad pasiva"
	_inv_lbl_tipo.add_theme_font_size_override("font_size", 12)
	_inv_lbl_tipo.add_theme_color_override("font_color", Color(0.48, 0.96, 0.86, 0.95))
	vbox_info.add_child(_inv_lbl_tipo)

	_inv_lbl_desc = Label.new()
	_inv_lbl_desc.text = "Este tesoro te permite un momento de invulnerabilidad cuando estés a punto de morir."
	_inv_lbl_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_inv_lbl_desc.add_theme_font_size_override("font_size", 14)
	_inv_lbl_desc.add_theme_color_override("font_color", Color(0.90, 0.95, 0.93, 0.96))
	vbox_info.add_child(_inv_lbl_desc)

	_inv_lbl_detalle = Label.new()
	_inv_lbl_detalle.text = "Al pasar de 2 a 1 tanque de vida: inmune a todo daño por 2s (Enfriamiento: 30s)."
	_inv_lbl_detalle.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_inv_lbl_detalle.add_theme_font_size_override("font_size", 12)
	_inv_lbl_detalle.add_theme_color_override("font_color", Color(0.96, 0.88, 0.50, 0.95))
	vbox_info.add_child(_inv_lbl_detalle)

	_inv_btn_equipar = Button.new()
	_inv_btn_equipar.custom_minimum_size = Vector2(240.0, 48.0)
	_inv_btn_equipar.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_inv_btn_equipar.theme_type_variation = &"BotonSecundario"
	_inv_btn_equipar.add_theme_font_size_override("font_size", 16)
	_inv_btn_equipar.text = "[E] EQUIPAR"
	_inv_btn_equipar.pressed.connect(_alternar_equipar_tesoro)
	vbox_card.add_child(_inv_btn_equipar)

func _obtener_estado_tesoro() -> Dictionary:
	var obtenido: bool = false
	var equipado: bool = false
	var activo: float = 0.0
	var cd: float = 0.0
	if is_instance_valid(_jugador) and "ultimo_aliento_obtenido" in _jugador:
		obtenido = bool(_jugador.ultimo_aliento_obtenido)
		equipado = bool(_jugador.ultimo_aliento_equipado)
		activo = float(_jugador.tiempo_ultimo_aliento_activo)
		cd = float(_jugador.tiempo_cooldown_ultimo_aliento)
	elif SaveManager != null:
		obtenido = SaveManager.evento_completado("tesoro_ultimo_aliento_obtenido")
		equipado = obtenido and SaveManager.evento_completado("tesoro_ultimo_aliento_equipado")
	return {"obtenido": obtenido, "equipado": equipado, "activo": activo, "cd": cd}

func _actualizar_inventario_ui() -> void:
	var est: Dictionary = _obtener_estado_tesoro()
	var obtenido: bool = bool(est["obtenido"])
	var equipado: bool = bool(est["equipado"])
	var cd: float = float(est["cd"])
	var activo: float = float(est["activo"])

	if _inv_vacio_caja:
		_inv_vacio_caja.visible = not obtenido
	if _inv_tarjeta_tesoro:
		_inv_tarjeta_tesoro.visible = obtenido

	if obtenido:
		if _inv_icono_tesoro:
			_inv_icono_tesoro.texture = _tex_octagono_dorado if equipado else _tex_octagono_gris
		if _inv_tarjeta_tesoro:
			_inv_tarjeta_tesoro.self_modulate = Color(1.16, 1.08, 0.86, 1.0) if equipado else Color(0.88, 0.92, 0.94, 0.96)
		if _inv_marco_icono:
			_inv_marco_icono.self_modulate = Color(1.25, 1.12, 0.72, 1.0) if equipado else Color(0.76, 0.82, 0.85, 0.92)
		if _inv_lbl_nombre:
			_inv_lbl_nombre.add_theme_color_override("font_color", Color(1.0, 0.92, 0.42, 1.0) if equipado else Color(0.76, 0.80, 0.82, 0.95))
		if _inv_lbl_estado:
			_inv_lbl_estado.text = "EQUIPADO" if equipado else "NO EQUIPADO"
			_inv_lbl_estado.add_theme_color_override("font_color", Color(1.0, 0.90, 0.34, 1.0) if equipado else Color(0.62, 0.66, 0.68, 0.92))
		if _inv_lbl_tipo:
			if not equipado:
				_inv_lbl_tipo.text = "Habilidad pasiva"
			elif activo > 0.0:
				_inv_lbl_tipo.text = "Habilidad pasiva · ACTIVA (%.1fs)" % activo
			elif cd > 0.0:
				_inv_lbl_tipo.text = "Habilidad pasiva · Enfriamiento: %ds" % int(ceil(cd))
			else:
				_inv_lbl_tipo.text = "Habilidad pasiva · Lista"
		if _inv_btn_equipar:
			_inv_btn_equipar.text = "[E] DESEQUIPAR" if equipado else "[E] EQUIPAR"

	_actualizar_estado_insignia_tesoro()

func _actualizar_estado_insignia_tesoro() -> void:
	if _insignia_tesoro == null:
		return
	var est: Dictionary = _obtener_estado_tesoro()
	var equipado: bool = bool(est["equipado"])
	var activo: float = float(est["activo"])
	var cd: float = float(est["cd"])
	_insignia_tesoro.visible = equipado
	if not equipado:
		return

	if _icono_insignia_tesoro:
		_icono_insignia_tesoro.texture = _tex_octagono_gris if (cd > 0.0 and activo <= 0.0) else _tex_octagono_dorado
	if _lbl_cd_tesoro:
		if activo > 0.0:
			_lbl_cd_tesoro.visible = true
			_lbl_cd_tesoro.text = "%.1f" % activo
		elif cd > 0.0:
			_lbl_cd_tesoro.visible = true
			_lbl_cd_tesoro.text = "%ds" % int(ceil(cd))
		else:
			_lbl_cd_tesoro.visible = false
	if activo > 0.0:
		var pulso_a: float = 0.5 + 0.5 * sin(_tiempo_hud * 14.0)
		_insignia_tesoro.modulate = Color(1.0 + 0.25 * pulso_a, 1.0 + 0.2 * pulso_a, 0.78 + 0.22 * pulso_a, 1.0)
	elif cd > 0.0:
		_insignia_tesoro.modulate = Color(0.72, 0.76, 0.78, 0.84)
	else:
		_insignia_tesoro.modulate = Color.WHITE

	# Actualizar texto de enfriamiento en vivo si el inventario está abierto
	if panel_inventario and panel_inventario.visible and _inv_lbl_tipo:
		if activo > 0.0:
			_inv_lbl_tipo.text = "Habilidad pasiva · ACTIVA (%.1fs)" % activo
		elif cd > 0.0:
			_inv_lbl_tipo.text = "Habilidad pasiva · Enfriamiento: %ds" % int(ceil(cd))
		else:
			_inv_lbl_tipo.text = "Habilidad pasiva · Lista"

func _alternar_equipar_tesoro() -> void:
	var est: Dictionary = _obtener_estado_tesoro()
	if not bool(est["obtenido"]):
		return
	var nuevo_estado: bool = false
	if is_instance_valid(_jugador) and _jugador.has_method("alternar_equipar_ultimo_aliento"):
		nuevo_estado = bool(_jugador.alternar_equipar_ultimo_aliento())
	elif SaveManager != null:
		nuevo_estado = not SaveManager.evento_completado("tesoro_ultimo_aliento_equipado")
		SaveManager.marcar_evento("tesoro_ultimo_aliento_equipado", nuevo_estado)
	AudioManager.reproducir_sfx("curar" if nuevo_estado else "click_menu", -2.0, 0.06)
	_actualizar_inventario_ui()

func mostrar_ventana_tesoro_encontrado() -> void:
	var escena: Node = get_tree().current_scene
	var pantalla: Node = get_tree().get_first_node_in_group("pantalla_tutorial")
	if pantalla == null and escena != null:
		pantalla = escena.find_child("PantallaTutorial", true, false)
	if pantalla and pantalla.has_method("mostrar"):
		var tex_ico: Texture2D = _tex_octagono_dorado if _tex_octagono_dorado != null else TESORO_SCRIPT.crear_textura_octagono(112, true)
		pantalla.mostrar({
			"categoria": "TESORO PERDIDO",
			"titulo": "TESORO ???",
			"tecla": "[TAB] ABRIR INVENTARIO",
			"descripcion": "Has encontrado un tesoro perdido, abre tu inventario para más detalles.",
			"icono": tex_ico,
			"acento": Color(1.0, 0.88, 0.34, 1.0),
		})
	else:
		mostrar_aviso_exploracion(
			"TESORO PERDIDO",
			"Has encontrado un tesoro perdido, abre tu inventario (TAB) para más detalles.",
			Color(1.0, 0.88, 0.34, 1.0),
			5.0
		)

func mostrar_aviso_exploracion(titulo: String, subtitulo: String, color_titulo: Color = Color(1.0, 0.92, 0.48, 1.0), duracion: float = 4.0) -> void:
	if _panel_aviso == null or not is_inside_tree():
		return
	if _lbl_aviso_titulo:
		_lbl_aviso_titulo.text = titulo
		_lbl_aviso_titulo.add_theme_color_override("font_color", color_titulo)
	if _lbl_aviso_sub:
		_lbl_aviso_sub.text = subtitulo
	_panel_aviso.visible = true
	if _tween_aviso and _tween_aviso.is_running():
		_tween_aviso.kill()
	_tween_aviso = create_tween()
	_tween_aviso.tween_property(_panel_aviso, "modulate:a", 1.0, 0.22)
	_tween_aviso.tween_interval(maxf(duracion - 0.65, 1.0))
	_tween_aviso.tween_property(_panel_aviso, "modulate:a", 0.0, 0.45)
	_tween_aviso.tween_callback(func() -> void:
		if _panel_aviso:
			_panel_aviso.visible = false
	)
