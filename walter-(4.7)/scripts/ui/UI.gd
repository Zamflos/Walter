extends CanvasLayer

@onready var barra_salud: TextureRect = $BarraSalud
@onready var barra_bilis: TextureRect = $BarraBilis
@onready var panel_inventario: Panel = $PanelInventario
@onready var btn_pausa: Button = $BtnPausa
@onready var menu_pausa: CanvasLayer = $Node2D   # ← nombre real del nodo de pausa

# Exportamos las dos texturas para asignarlas fácilmente desde el Inspector
const TEXTURA_TANQUE_LLENO_DEFAULT: Texture2D = preload("res://assets/sprites/player/tanqueOxigeno.png")
const TEXTURA_TANQUE_ROTO_DEFAULT: Texture2D = preload("res://assets/sprites/player/tanqueOxigenoDañado.png")
const SHADER_CRISTAL_LIGERO: Shader = preload("res://assets/shaders/cristal_hud_ligero.gdshader")

@export var textura_tanque_lleno: Texture2D
@export var textura_tanque_roto: Texture2D

# Cambiados de ColorRect a TextureRect
@onready var tanque1: TextureRect = $Tanque1
@onready var tanque2: TextureRect = $Tanque2
@onready var tanque3: TextureRect = $Tanque3
@onready var marco_hud: NinePatchRect = get_node_or_null("NinePatchRect")
@onready var fondo_hud: ColorRect = get_node_or_null("NinePatchRect/FondoHUD")

var _salud_maxima: float = 100.0
var _bilis_maxima: float = 100.0
var _porcentaje_salud: float = 1.0
var _porcentaje_bilis: float = 0.0
var _tween_salud: Tween = null
var _tween_bilis: Tween = null
var _lbl_autoguardado: Label = null
var _tween_autoguardado: Tween = null
var _mat_fondo_alto: Material = null
var _mat_fondo_ligero: ShaderMaterial = null

func _ready() -> void:
	if textura_tanque_lleno == null:
		textura_tanque_lleno = TEXTURA_TANQUE_LLENO_DEFAULT
	if textura_tanque_roto == null:
		textura_tanque_roto = TEXTURA_TANQUE_ROTO_DEFAULT

	if panel_inventario:
		panel_inventario.visible = false

	# Guardar material original del fondo de cristal y preparar variante sin copia de pantalla
	if fondo_hud:
		_mat_fondo_alto = fondo_hud.material
		_mat_fondo_ligero = ShaderMaterial.new()
		_mat_fondo_ligero.shader = SHADER_CRISTAL_LIGERO
	# El marco metálico NinePatchRect no necesita refracción de pantalla propia (evita 1 copia de pantalla entera cada frame)
	if marco_hud:
		marco_hud.material = null

	# Conectar optimización de shaders del HUD a los ajustes gráficos
	if Settings:
		if not Settings.ajustes_cambiados.is_connected(_aplicar_ajustes_hud):
			Settings.ajustes_cambiados.connect(_aplicar_ajustes_hud)
		_aplicar_ajustes_hud()

	_crear_indicador_autoguardado()
	if SaveManager and SaveManager.has_signal("autoguardado_realizado"):
		if not SaveManager.autoguardado_realizado.is_connected(_on_autoguardado_realizado):
			SaveManager.autoguardado_realizado.connect(_on_autoguardado_realizado)

	# Conectar el botón de pausa siempre (no depende del jugador)
	if btn_pausa and menu_pausa:
		btn_pausa.pressed.connect(_on_pausa_pressed)

	var jugador := get_tree().get_first_node_in_group("jugadores")
	if jugador:
		if jugador.has_signal("salud_cambiada"):
			jugador.salud_cambiada.connect(_on_salud_cambiada)
		if jugador.has_signal("bilis_cambiada"):
			jugador.bilis_cambiada.connect(_on_bilis_cambiada)
		if jugador.has_signal("inventario_alternado"):
			jugador.inventario_alternado.connect(_on_inventario_alternado)

		if "salud_maxima" in jugador:
			_salud_maxima = maxf(float(jugador.salud_maxima), 1.0)
		if "bilis_maxima" in jugador:
			_bilis_maxima = maxf(float(jugador.bilis_maxima), 1.0)
		if "salud_actual" in jugador and "tanques_reserva" in jugador:
			_actualizar_barra_salud(float(jugador.salud_actual), true)
			actualizar_tanques(int(jugador.tanques_reserva))
		if "bilis_actual" in jugador:
			_actualizar_barra_bilis(float(jugador.bilis_actual), true)

func _on_salud_cambiada(salud: float, tanques: int) -> void:
	_actualizar_barra_salud(salud, false)
	# Actualizar visual de los 3 tanques con las imágenes correspondientes
	actualizar_tanques(tanques)

func actualizar_tanques(cantidad: int) -> void:
	# Si la cantidad de tanques es suficiente, se asigna la textura llena; si no, la de tanque roto
	var llena: Texture2D = textura_tanque_lleno if textura_tanque_lleno != null else TEXTURA_TANQUE_LLENO_DEFAULT
	var rota: Texture2D = textura_tanque_roto if textura_tanque_roto != null else TEXTURA_TANQUE_ROTO_DEFAULT
	var tanques: Array[TextureRect] = [tanque1, tanque2, tanque3]
	for i: int in tanques.size():
		var t: TextureRect = tanques[i]
		if t:
			t.texture = llena if cantidad >= (i + 1) else rota

func _on_bilis_cambiada(nuevo_valor: float) -> void:
	_actualizar_barra_bilis(nuevo_valor, false)

func _actualizar_barra_salud(salud: float, inmediato: bool) -> void:
	var objetivo: float = clampf(salud / _salud_maxima, 0.0, 1.0)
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

func _on_inventario_alternado() -> void:
	if panel_inventario:
		panel_inventario.visible = not panel_inventario.visible

func _on_pausa_pressed() -> void:
	if menu_pausa:
		menu_pausa.pausar()

func _aplicar_ajustes_hud() -> void:
	# Evita copias completas del backbuffer por frame en calidad Bajo/Medio (y elimina siempre la copia duplicada del marco)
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
