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
@onready var panel_inventario: Panel = $PanelInventario
@onready var btn_pausa: Button = $BtnPausa
@onready var menu_pausa: CanvasLayer = $Node2D   # ← nombre real del nodo de pausa

# Exportamos las dos texturas para asignarlas fácilmente desde el Inspector
const TEXTURA_TANQUE_LLENO_DEFAULT: Texture2D = preload("res://assets/sprites/player/tanqueOxigeno.png")
const TEXTURA_TANQUE_ROTO_DEFAULT: Texture2D = preload("res://assets/sprites/player/tanqueOxigenoDañado.png")
const TEXTURA_LLAVE_JEFE: Texture2D = preload("res://assets/sprites/ui/objetos/llave_jefe.png")
const TEMA_HUD: Theme = preload("res://assets/sprites/ui/menu/tema_menu.tres")
const SHADER_CRISTAL_LIGERO: Shader = preload("res://assets/shaders/cristal_hud_ligero.gdshader")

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
var _panel_aviso: PanelContainer = null
var _lbl_aviso_titulo: Label = null
var _lbl_aviso_sub: Label = null
var _tween_aviso: Tween = null

func _ready() -> void:
	if textura_tanque_lleno == null:
		textura_tanque_lleno = TEXTURA_TANQUE_LLENO_DEFAULT
	if textura_tanque_roto == null:
		textura_tanque_roto = TEXTURA_TANQUE_ROTO_DEFAULT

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
	if SaveManager:
		if SaveManager.has_signal("autoguardado_realizado") and not SaveManager.autoguardado_realizado.is_connected(_on_autoguardado_realizado):
			SaveManager.autoguardado_realizado.connect(_on_autoguardado_realizado)
		if SaveManager.has_signal("evento_actualizado") and not SaveManager.evento_actualizado.is_connected(_on_evento_guardado):
			SaveManager.evento_actualizado.connect(_on_evento_guardado)
		if SaveManager.has_signal("estado_cargado") and not SaveManager.estado_cargado.is_connected(_actualizar_insignia_llave):
			SaveManager.estado_cargado.connect(_actualizar_insignia_llave)
	_actualizar_insignia_llave()

	if btn_pausa and menu_pausa:
		btn_pausa.pressed.connect(_on_pausa_pressed)

	_jugador = get_tree().get_first_node_in_group("jugadores")
	if _jugador:
		if _jugador.has_signal("salud_cambiada"):
			_jugador.salud_cambiada.connect(_on_salud_cambiada)
		if _jugador.has_signal("bilis_cambiada"):
			_jugador.bilis_cambiada.connect(_on_bilis_cambiada)
		if _jugador.has_signal("inventario_alternado"):
			_jugador.inventario_alternado.connect(_on_inventario_alternado)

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

func _process(delta: float) -> void:
	_tiempo_hud += delta
	_actualizar_alertas_y_tanque(delta)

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
		panel_inventario.visible = not panel_inventario.visible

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
	_lbl_autoguardado.offset_right = -78.0
	_lbl_autoguardado.offset_top = 52.0
	_lbl_autoguardado.offset_bottom = 82.0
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

func _actualizar_insignia_llave() -> void:
	if _insignia_llave == null or SaveManager == null:
		return
	var tiene_llave: bool = SaveManager.evento_completado("llave_jefe_obtenida")
	var puerta_abierta: bool = SaveManager.evento_completado("puerta_jefe_abierta") or SaveManager.evento_completado("jefe1_derrotado")
	_insignia_llave.visible = tiene_llave and not puerta_abierta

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
