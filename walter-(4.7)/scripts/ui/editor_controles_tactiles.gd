extends CanvasLayer
class_name EditorControlesTactiles

# Editor interactivo a pantalla completa para mover libremente los botones/joysticks táctiles,
# ajustar su tamaño individual (55% - 180%) y su opacidad (20% - 100%).

signal cerrado(guardado: bool)

const CONTROLES_UI := preload("res://scripts/ui/controles_tactiles.gd")
const TEMA_UNIFICADO: Theme = preload("res://assets/sprites/ui/menu/tema_menu.tres")
const TEX_JOY_MOV_BASE: Texture2D = preload("res://assets/sprites/ui/controles/joy_base_mov.png")
const TEX_JOY_MOV_STICK: Texture2D = preload("res://assets/sprites/ui/controles/joy_stick_mov.png")
const TEX_JOY_ARP_BASE: Texture2D = preload("res://assets/sprites/ui/controles/joy_base_arpon.png")
const TEX_JOY_ARP_STICK: Texture2D = preload("res://assets/sprites/ui/controles/joy_stick_arpon.png")
const TEXTURAS_BOTONES := {
	"BotonAtacar": preload("res://assets/sprites/ui/controles/btn_atacar.png"),
	"BotonSaltar": preload("res://assets/sprites/ui/controles/btn_saltar.png"),
	"BotonDash": preload("res://assets/sprites/ui/controles/btn_dash.png"),
	"BotonCurar": preload("res://assets/sprites/ui/controles/btn_curar.png"),
	"BotonBloquear": preload("res://assets/sprites/ui/controles/btn_parry.png"),
}

var _nodo_oculto: CanvasItem = null
var _controles_juego: CanvasLayer = null
var _controles_juego_estaban_visibles: bool = false

# Estado editable por control: id -> {"pos": Vector2(0..1), "escala": float, "opacidad": float}
var _borrador: Dictionary = {}
var _seleccionado: String = "BotonAtacar"
var _arrastrando: bool = false
var _offset_arrastre: Vector2 = Vector2.ZERO
var _touch_arrastre_id: int = -1
var _barra_abajo: bool = false
var _sincronizando_ui: bool = false

var _lienzo: Control = null
var _barra: PanelContainer = null
var _lbl_seleccion: Label = null
var _slider_escala: HSlider = null
var _lbl_escala: Label = null
var _slider_opacidad: HSlider = null
var _lbl_opacidad: Label = null
var _btn_mover_barra: Button = null

static func abrir(padre: Node, nodo_ocultar: CanvasItem = null) -> EditorControlesTactiles:
	var editor := EditorControlesTactiles.new()
	editor._nodo_oculto = nodo_ocultar
	padre.get_tree().root.add_child(editor)
	return editor

func _ready() -> void:
	layer = 120
	process_mode = Node.PROCESS_MODE_ALWAYS

	if is_instance_valid(_nodo_oculto):
		_nodo_oculto.visible = false

	_controles_juego = get_tree().get_first_node_in_group("controles_tactiles") as CanvasLayer
	if is_instance_valid(_controles_juego):
		_controles_juego_estaban_visibles = _controles_juego.visible
		_controles_juego.visible = false

	_cargar_borrador_actual()
	_construir_ui()

	var vp: Viewport = get_viewport()
	if vp and not vp.size_changed.is_connected(_on_viewport_resized):
		vp.size_changed.connect(_on_viewport_resized)

	_sincronizar_barra()
	_posicionar_barra()

func _exit_tree() -> void:
	if is_instance_valid(_nodo_oculto):
		_nodo_oculto.visible = true
	if is_instance_valid(_controles_juego):
		if _controles_juego.has_method("_on_ajustes_cambiados"):
			_controles_juego._on_ajustes_cambiados()
		else:
			_controles_juego.visible = _controles_juego_estaban_visibles

func _input(event: InputEvent) -> void:
	var es_escape: bool = event.is_action_pressed("ui_cancel")
	if not es_escape and event is InputEventKey:
		var kev: InputEventKey = event as InputEventKey
		es_escape = kev.pressed and not kev.echo and kev.keycode == KEY_ESCAPE
	if es_escape:
		get_viewport().set_input_as_handled()
		_cerrar_editor(false)

func _obtener_metricas() -> Dictionary:
	var vp_size: Vector2 = get_viewport().get_visible_rect().size
	var safe_rect: Rect2 = CONTROLES_UI.obtener_rect_seguro(vp_size)
	var preset_escala: float = Settings.obtener_escala_botones_tactiles() if Settings else 1.0
	var escala_global: float = CONTROLES_UI.calcular_escala_global(vp_size, safe_rect, preset_escala)
	var defaults: Dictionary = CONTROLES_UI.calcular_defaults(safe_rect, escala_global)
	return {
		"vp_size": vp_size,
		"safe_rect": safe_rect,
		"escala_global": escala_global,
		"defaults": defaults,
	}

func _cargar_borrador_actual() -> void:
	_borrador.clear()
	var m: Dictionary = _obtener_metricas()
	var safe_rect: Rect2 = m["safe_rect"] as Rect2
	var defaults: Dictionary = m["defaults"] as Dictionary
	var op_global: float = Settings.opacidad_botones_tactiles if Settings else 0.88

	for id: String in CONTROLES_UI.IDS_CONTROLES:
		var def_item: Dictionary = defaults[id]
		var centro_def: Vector2 = def_item["centro"] as Vector2
		var pos_norm_def := Vector2(
			clampf((centro_def.x - safe_rect.position.x) / maxf(safe_rect.size.x, 1.0), 0.0, 1.0),
			clampf((centro_def.y - safe_rect.position.y) / maxf(safe_rect.size.y, 1.0), 0.0, 1.0)
		)
		var cfg: Dictionary = Settings.obtener_config_control_tactil(id) if Settings else {}
		_borrador[id] = {
			"pos": cfg.get("pos", pos_norm_def),
			"escala": clampf(float(cfg.get("escala", 1.0)), 0.55, 1.8),
			"opacidad": clampf(float(cfg.get("opacidad", op_global)), 0.2, 1.0),
		}

func _calcular_rect_control(id: String, m: Dictionary) -> Rect2:
	var safe_rect: Rect2 = m["safe_rect"] as Rect2
	var defaults: Dictionary = m["defaults"] as Dictionary
	var def_item: Dictionary = defaults[id]
	var data: Dictionary = _borrador[id]
	var tam: Vector2 = (def_item["tamano"] as Vector2) * float(data["escala"])
	var p_norm: Vector2 = data["pos"] as Vector2
	var centro: Vector2 = safe_rect.position + Vector2(p_norm.x * safe_rect.size.x, p_norm.y * safe_rect.size.y)
	centro = CONTROLES_UI.limitar_centro_en_rect(centro, tam, safe_rect)
	return Rect2(centro - tam * 0.5, tam)

func _construir_ui() -> void:
	# Lienzo a pantalla completa para arrastrar y dibujar todos los controles
	_lienzo = Control.new()
	_lienzo.name = "LienzoEditor"
	_lienzo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_lienzo.mouse_filter = Control.MOUSE_FILTER_STOP
	_lienzo.draw.connect(_dibujar_lienzo)
	_lienzo.gui_input.connect(_on_lienzo_input)
	add_child(_lienzo)

	# Barra flotante de herramientas con el mismo tema abisal/latón del juego
	_barra = PanelContainer.new()
	_barra.name = "BarraHerramientas"
	_barra.theme = TEMA_UNIFICADO
	_barra.theme_type_variation = &"SubTarjeta"
	add_child(_barra)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 8)
	_barra.add_child(vbox)

	# Fila 1: Título / control seleccionado y botones de acción
	var fila1 := HBoxContainer.new()
	fila1.add_theme_constant_override("separation", 8)
	vbox.add_child(fila1)

	_lbl_seleccion = Label.new()
	_lbl_seleccion.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_lbl_seleccion.add_theme_font_size_override("font_size", 17)
	_lbl_seleccion.add_theme_color_override("font_color", Color(0.68, 0.96, 1.0, 1.0))
	fila1.add_child(_lbl_seleccion)

	_btn_mover_barra = Button.new()
	_btn_mover_barra.text = "Barra ↓"
	_btn_mover_barra.theme_type_variation = &"BotonSecundario"
	_btn_mover_barra.custom_minimum_size = Vector2(88, 36)
	_btn_mover_barra.pressed.connect(_alternar_posicion_barra)
	fila1.add_child(_btn_mover_barra)

	var btn_reset := Button.new()
	btn_reset.text = "Restablecer"
	btn_reset.theme_type_variation = &"BotonSecundario"
	btn_reset.custom_minimum_size = Vector2(114, 36)
	btn_reset.pressed.connect(_on_restablecer)
	fila1.add_child(btn_reset)

	var btn_cancelar := Button.new()
	btn_cancelar.text = "Cancelar"
	btn_cancelar.theme_type_variation = &"BotonPeligro"
	btn_cancelar.custom_minimum_size = Vector2(94, 36)
	btn_cancelar.pressed.connect(func() -> void: _cerrar_editor(false))
	fila1.add_child(btn_cancelar)

	var btn_guardar := Button.new()
	btn_guardar.text = "Guardar"
	btn_guardar.theme_type_variation = &"BotonSecundario"
	btn_guardar.custom_minimum_size = Vector2(102, 36)
	btn_guardar.modulate = Color(0.78, 1.0, 0.86, 1.0)
	btn_guardar.pressed.connect(_on_guardar)
	fila1.add_child(btn_guardar)

	# Fila 2: Sliders de Tamaño y Opacidad + Aplicar opacidad a todos
	var fila2 := HBoxContainer.new()
	fila2.add_theme_constant_override("separation", 10)
	vbox.add_child(fila2)

	var lbl_t := Label.new()
	lbl_t.text = "Tamaño:"
	lbl_t.add_theme_font_size_override("font_size", 15)
	fila2.add_child(lbl_t)

	_slider_escala = HSlider.new()
	_slider_escala.min_value = 0.55
	_slider_escala.max_value = 1.80
	_slider_escala.step = 0.05
	_slider_escala.custom_minimum_size = Vector2(130, 26)
	_slider_escala.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_slider_escala.value_changed.connect(_on_escala_cambiada)
	fila2.add_child(_slider_escala)

	_lbl_escala = Label.new()
	_lbl_escala.custom_minimum_size = Vector2(46, 0)
	_lbl_escala.add_theme_font_size_override("font_size", 15)
	fila2.add_child(_lbl_escala)

	var lbl_o := Label.new()
	lbl_o.text = "Opacidad:"
	lbl_o.add_theme_font_size_override("font_size", 15)
	fila2.add_child(lbl_o)

	_slider_opacidad = HSlider.new()
	_slider_opacidad.min_value = 0.20
	_slider_opacidad.max_value = 1.00
	_slider_opacidad.step = 0.02
	_slider_opacidad.custom_minimum_size = Vector2(130, 26)
	_slider_opacidad.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_slider_opacidad.value_changed.connect(_on_opacidad_cambiada)
	fila2.add_child(_slider_opacidad)

	_lbl_opacidad = Label.new()
	_lbl_opacidad.custom_minimum_size = Vector2(46, 0)
	_lbl_opacidad.add_theme_font_size_override("font_size", 15)
	fila2.add_child(_lbl_opacidad)

	var btn_op_todos := Button.new()
	btn_op_todos.text = "Opacidad a todos"
	btn_op_todos.theme_type_variation = &"BotonSecundario"
	btn_op_todos.custom_minimum_size = Vector2(146, 34)
	btn_op_todos.pressed.connect(_on_aplicar_opacidad_todos)
	fila2.add_child(btn_op_todos)

	# Ayuda breve
	var lbl_tip := Label.new()
	lbl_tip.text = "Arrastra cualquier botón o joystick para moverlo libremente. Toca uno para cambiar su tamaño u opacidad."
	lbl_tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl_tip.add_theme_font_size_override("font_size", 13)
	lbl_tip.add_theme_color_override("font_color", Color(0.8, 0.9, 0.95, 0.85))
	vbox.add_child(lbl_tip)

func _posicionar_barra() -> void:
	if _barra == null:
		return
	var vp_size: Vector2 = get_viewport().get_visible_rect().size
	var safe_rect: Rect2 = CONTROLES_UI.obtener_rect_seguro(vp_size)
	var ancho: float = minf(760.0, safe_rect.size.x - 24.0)
	_barra.size = Vector2(ancho, 0.0)
	var alto: float = maxf(_barra.get_combined_minimum_size().y, 112.0)
	var x: float = safe_rect.position.x + (safe_rect.size.x - ancho) * 0.5
	var y: float = (safe_rect.end.y - alto - 12.0) if _barra_abajo else (safe_rect.position.y + 12.0)
	_barra.position = Vector2(x, y)
	if _btn_mover_barra:
		_btn_mover_barra.text = "Barra ↑" if _barra_abajo else "Barra ↓"

func _alternar_posicion_barra() -> void:
	_barra_abajo = not _barra_abajo
	_posicionar_barra()

func _on_viewport_resized() -> void:
	_posicionar_barra()
	if _lienzo:
		_lienzo.queue_redraw()

func _sincronizar_barra() -> void:
	if not _borrador.has(_seleccionado):
		return
	_sincronizando_ui = true
	var data: Dictionary = _borrador[_seleccionado]
	var nombre_ui: String = str(CONTROLES_UI.ETIQUETAS_CONTROLES.get(_seleccionado, _seleccionado))
	if _lbl_seleccion:
		_lbl_seleccion.text = "Seleccionado: %s" % nombre_ui
	if _slider_escala:
		_slider_escala.value = float(data["escala"])
	if _lbl_escala:
		_lbl_escala.text = "%d%%" % int(round(float(data["escala"]) * 100.0))
	if _slider_opacidad:
		_slider_opacidad.value = float(data["opacidad"])
	if _lbl_opacidad:
		_lbl_opacidad.text = "%d%%" % int(round(float(data["opacidad"]) * 100.0))
	_sincronizando_ui = false
	if _lienzo:
		_lienzo.queue_redraw()

func _on_escala_cambiada(valor: float) -> void:
	if _lbl_escala:
		_lbl_escala.text = "%d%%" % int(round(valor * 100.0))
	if _sincronizando_ui or not _borrador.has(_seleccionado):
		return
	var data: Dictionary = (_borrador[_seleccionado] as Dictionary).duplicate()
	data["escala"] = clampf(valor, 0.55, 1.8)
	_borrador[_seleccionado] = data
	if _lienzo:
		_lienzo.queue_redraw()

func _on_opacidad_cambiada(valor: float) -> void:
	if _lbl_opacidad:
		_lbl_opacidad.text = "%d%%" % int(round(valor * 100.0))
	if _sincronizando_ui or not _borrador.has(_seleccionado):
		return
	var data: Dictionary = (_borrador[_seleccionado] as Dictionary).duplicate()
	data["opacidad"] = clampf(valor, 0.2, 1.0)
	_borrador[_seleccionado] = data
	if _lienzo:
		_lienzo.queue_redraw()

func _on_aplicar_opacidad_todos() -> void:
	var op: float = clampf(_slider_opacidad.value, 0.2, 1.0) if _slider_opacidad else 0.88
	for id: String in _borrador.keys():
		var data: Dictionary = (_borrador[id] as Dictionary).duplicate()
		data["opacidad"] = op
		_borrador[id] = data
	if _lienzo:
		_lienzo.queue_redraw()

func _on_restablecer() -> void:
	var m: Dictionary = _obtener_metricas()
	var safe_rect: Rect2 = m["safe_rect"] as Rect2
	var defaults: Dictionary = m["defaults"] as Dictionary
	for id: String in CONTROLES_UI.IDS_CONTROLES:
		var centro_def: Vector2 = defaults[id]["centro"] as Vector2
		var pos_norm := Vector2(
			clampf((centro_def.x - safe_rect.position.x) / maxf(safe_rect.size.x, 1.0), 0.0, 1.0),
			clampf((centro_def.y - safe_rect.position.y) / maxf(safe_rect.size.y, 1.0), 0.0, 1.0)
		)
		_borrador[id] = {
			"pos": pos_norm,
			"escala": 1.0,
			"opacidad": 0.88,
		}
	_sincronizar_barra()

func _on_guardar() -> void:
	if Settings:
		# Calcular promedio de opacidad para reflejarlo en el slider global de Opciones
		var suma_op: float = 0.0
		var cnt: int = 0
		for id: String in _borrador.keys():
			suma_op += float(_borrador[id]["opacidad"])
			cnt += 1
		if cnt > 0:
			Settings.opacidad_botones_tactiles = clampf(suma_op / float(cnt), 0.2, 1.0)
		Settings.establecer_layout_tactil_personalizado(_borrador, true)
	_cerrar_editor(true)

func _cerrar_editor(guardado: bool) -> void:
	cerrado.emit(guardado)
	queue_free()

func _on_lienzo_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.button_index != MOUSE_BUTTON_LEFT:
			return
		if mb.pressed:
			_iniciar_arrastre(mb.position)
		else:
			_arrastrando = false
			_touch_arrastre_id = -1
		_lienzo.accept_event()
	elif event is InputEventMouseMotion and _arrastrando:
		var mm: InputEventMouseMotion = event as InputEventMouseMotion
		_mover_seleccionado(mm.position)
		_lienzo.accept_event()
	elif event is InputEventScreenTouch:
		var st: InputEventScreenTouch = event as InputEventScreenTouch
		if st.pressed and not _arrastrando:
			_touch_arrastre_id = st.index
			_iniciar_arrastre(st.position)
			_lienzo.accept_event()
		elif not st.pressed and st.index == _touch_arrastre_id:
			_arrastrando = false
			_touch_arrastre_id = -1
			_lienzo.accept_event()
	elif event is InputEventScreenDrag and _arrastrando:
		var sd: InputEventScreenDrag = event as InputEventScreenDrag
		if sd.index == _touch_arrastre_id:
			_mover_seleccionado(sd.position)
			_lienzo.accept_event()

func _iniciar_arrastre(pos: Vector2) -> void:
	var m: Dictionary = _obtener_metricas()
	# Buscar primero el seleccionado actual (por si hay solapamiento) y luego el resto de arriba a abajo
	var orden: Array[String] = []
	if _borrador.has(_seleccionado):
		orden.append(_seleccionado)
	for i: int in range(CONTROLES_UI.IDS_CONTROLES.size() - 1, -1, -1):
		var id: String = CONTROLES_UI.IDS_CONTROLES[i]
		if id != _seleccionado:
			orden.append(id)

	for id: String in orden:
		var rect: Rect2 = _calcular_rect_control(id, m)
		if rect.grow(10.0).has_point(pos):
			_seleccionado = id
			_arrastrando = true
			_offset_arrastre = rect.get_center() - pos
			_sincronizar_barra()
			return

func _mover_seleccionado(pos: Vector2) -> void:
	if not _borrador.has(_seleccionado):
		return
	var m: Dictionary = _obtener_metricas()
	var safe_rect: Rect2 = m["safe_rect"] as Rect2
	var defaults: Dictionary = m["defaults"] as Dictionary
	var data: Dictionary = (_borrador[_seleccionado] as Dictionary).duplicate()
	var tam: Vector2 = (defaults[_seleccionado]["tamano"] as Vector2) * float(data["escala"])
	var nuevo_centro: Vector2 = CONTROLES_UI.limitar_centro_en_rect(pos + _offset_arrastre, tam, safe_rect)
	data["pos"] = Vector2(
		clampf((nuevo_centro.x - safe_rect.position.x) / maxf(safe_rect.size.x, 1.0), 0.0, 1.0),
		clampf((nuevo_centro.y - safe_rect.position.y) / maxf(safe_rect.size.y, 1.0), 0.0, 1.0)
	)
	_borrador[_seleccionado] = data
	_lienzo.queue_redraw()

func _dibujar_lienzo() -> void:
	var m: Dictionary = _obtener_metricas()
	var vp_size: Vector2 = m["vp_size"] as Vector2
	var safe_rect: Rect2 = m["safe_rect"] as Rect2
	var font: Font = ThemeDB.fallback_font

	# Fondo translúcido para ver la escena detrás mientras editas
	_lienzo.draw_rect(Rect2(Vector2.ZERO, vp_size), Color(0.02, 0.06, 0.1, 0.56), true)

	# Cuadrícula de alineación sutil
	var paso: float = 64.0
	var col_grid := Color(0.55, 0.85, 0.95, 0.1)
	var x: float = safe_rect.position.x
	while x <= safe_rect.end.x:
		_lienzo.draw_line(Vector2(x, safe_rect.position.y), Vector2(x, safe_rect.end.y), col_grid, 1.0)
		x += paso
	var y: float = safe_rect.position.y
	while y <= safe_rect.end.y:
		_lienzo.draw_line(Vector2(safe_rect.position.x, y), Vector2(safe_rect.end.x, y), col_grid, 1.0)
		y += paso

	# Línea central vertical y borde seguro
	var centro_x: float = safe_rect.position.x + safe_rect.size.x * 0.5
	_lienzo.draw_line(Vector2(centro_x, safe_rect.position.y), Vector2(centro_x, safe_rect.end.y), Color(0.4, 0.9, 1.0, 0.22), 2.0)
	_lienzo.draw_rect(safe_rect, Color(0.4, 0.9, 1.0, 0.25), false, 2.0)

	# Dibujar todos los controles (el seleccionado al final para que quede encima)
	var orden_dibujo: Array[String] = []
	for id: String in CONTROLES_UI.IDS_CONTROLES:
		if id != _seleccionado:
			orden_dibujo.append(id)
	if _borrador.has(_seleccionado):
		orden_dibujo.append(_seleccionado)

	for id: String in orden_dibujo:
		var rect: Rect2 = _calcular_rect_control(id, m)
		var data: Dictionary = _borrador[id]
		var op: float = float(data["opacidad"])
		var tinte := Color(1.0, 1.0, 1.0, op)

		if id == "JoystickMovimiento" or id == "JoystickArpon":
			var tex_base: Texture2D = TEX_JOY_MOV_BASE if id == "JoystickMovimiento" else TEX_JOY_ARP_BASE
			var tex_stick: Texture2D = TEX_JOY_MOV_STICK if id == "JoystickMovimiento" else TEX_JOY_ARP_STICK
			_lienzo.draw_texture_rect(tex_base, rect, false, tinte)
			var stick_sz: Vector2 = rect.size * 0.46
			var stick_rect := Rect2(rect.get_center() - stick_sz * 0.5, stick_sz)
			_lienzo.draw_texture_rect(tex_stick, stick_rect, false, tinte)
		else:
			var tex: Texture2D = TEXTURAS_BOTONES.get(id, TEXTURAS_BOTONES["BotonAtacar"]) as Texture2D
			_lienzo.draw_texture_rect(tex, rect, false, tinte)

		# Micro-etiqueta discreta en el borde inferior (sin tapar el icono de acción)
		var texto: String = str(CONTROLES_UI.ETIQUETAS_CONTROLES.get(id, id))
		if id == "JoystickMovimiento":
			texto = "MOVER"
		elif id == "JoystickArpon":
			texto = "ARPÓN"
		var fsize: int = clampi(int(round(minf(rect.size.x * 0.14, rect.size.y * 0.22))), 9, 16)
		var ts: Vector2 = font.get_string_size(texto, HORIZONTAL_ALIGNMENT_CENTER, -1, fsize)
		var pos_txt := Vector2(rect.get_center().x - ts.x * 0.5, rect.end.y - fsize * 0.35)
		_lienzo.draw_string_outline(font, pos_txt, texto, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, 4, Color(0.02, 0.05, 0.08, op))
		_lienzo.draw_string(font, pos_txt, texto, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, Color(0.95, 0.98, 0.96, minf(op + 0.12, 1.0)))

		# Marco de selección resaltado
		if id == _seleccionado:
			var marco: Rect2 = rect.grow(4.0)
			_lienzo.draw_rect(marco, Color(0.25, 0.96, 1.0, 0.95), false, 3.0)
			for esquina: Vector2 in [
				marco.position,
				Vector2(marco.end.x, marco.position.y),
				Vector2(marco.position.x, marco.end.y),
				marco.end,
			]:
				_lienzo.draw_circle(esquina, 5.5, Color(1.0, 0.95, 0.45, 1.0))
