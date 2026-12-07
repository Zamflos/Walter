extends CanvasLayer
class_name ControlesTactilesUI

# Layout ergonómico unificado (en coordenadas lógicas base 1280x720) con soporte completo
# para personalización libre (posición, tamaño individual y opacidad) por botón y joystick.

const ANCHO_REF := 1280.0
const ALTO_REF := 720.0

const IDS_CONTROLES: Array[String] = [
	"JoystickMovimiento",
	"JoystickArpon",
	"BotonAtacar",
	"BotonSaltar",
	"BotonDash",
	"BotonCurar",
	"BotonBloquear",
]

const ETIQUETAS_CONTROLES := {
	"JoystickMovimiento": "Joystick Mover",
	"JoystickArpon": "Joystick Arpón",
	"BotonAtacar": "ATACAR",
	"BotonSaltar": "SALTAR",
	"BotonDash": "DASH",
	"BotonCurar": "CURAR",
	"BotonBloquear": "PARRY",
}

const COLORES_BASE := {
	"JoystickMovimiento": Color(1.0, 1.0, 1.0, 1.0),
	"JoystickArpon": Color(1.0, 1.0, 1.0, 1.0),
	"BotonAtacar": Color(1.0, 1.0, 1.0, 1.0),
	"BotonSaltar": Color(1.0, 1.0, 1.0, 1.0),
	"BotonDash": Color(1.0, 1.0, 1.0, 1.0),
	"BotonCurar": Color(1.0, 1.0, 1.0, 1.0),
	"BotonBloquear": Color(1.0, 1.0, 1.0, 1.0),
}

# Layout predeterminado: desplazamiento del centro desde la esquina inferior derecha (safe_rect.end)
# y tamaño objetivo en px base (1280x720).
const LAYOUT_BOTONES := {
	"BotonAtacar":   {"offset_br": Vector2(-121.0,  -85.5), "tamano": Vector2(156.0, 98.0), "fuente": 18},
	"BotonSaltar":   {"offset_br": Vector2( -84.0, -195.0), "tamano": Vector2( 88.0, 88.0), "fuente": 16},
	"BotonDash":     {"offset_br": Vector2(-413.0,  -69.5), "tamano": Vector2(116.0, 58.0), "fuente": 18},
	"BotonCurar":    {"offset_br": Vector2(-252.0, -191.0), "tamano": Vector2( 84.0, 84.0), "fuente": 16},
	"BotonBloquear": {"offset_br": Vector2(-173.0, -267.0), "tamano": Vector2( 86.0, 86.0), "fuente": 16},
}

func _ready() -> void:
	if Settings:
		if not Settings.ajustes_cambiados.is_connected(_on_ajustes_cambiados):
			Settings.ajustes_cambiados.connect(_on_ajustes_cambiados)
	var vp: Viewport = get_viewport()
	if vp and not vp.size_changed.is_connected(_actualizar_layout):
		vp.size_changed.connect(_actualizar_layout)
	_aplicar_visibilidad()
	call_deferred("_actualizar_layout")

func _on_ajustes_cambiados() -> void:
	_aplicar_visibilidad()
	_actualizar_layout()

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
		for joy: Node in [get_node_or_null("JoystickMovimiento"), get_node_or_null("JoystickArpon")]:
			if joy and joy.has_method("reiniciar"):
				joy.reiniciar()

static func obtener_rect_seguro(vp_size: Vector2) -> Rect2:
	if vp_size.x <= 1.0 or vp_size.y <= 1.0:
		return Rect2(Vector2.ZERO, Vector2(ANCHO_REF, ALTO_REF))
	var safe_left: float = 0.0
	var safe_right: float = 0.0
	var safe_top: float = 0.0
	var safe_bottom: float = 0.0

	if DisplayServer.get_name() != "headless":
		var es_movil: bool = OS.has_feature("mobile") or OS.has_feature("android") or OS.has_feature("ios")
		if es_movil:
			var win_size: Vector2 = Vector2(DisplayServer.window_get_size())
			var safe: Rect2i = DisplayServer.get_display_safe_area()
			if win_size.x > 1.0 and win_size.y > 1.0 and safe.size.x > 0 and safe.size.y > 0:
				var sx: float = vp_size.x / win_size.x
				var sy: float = vp_size.y / win_size.y
				safe_left = clampf(float(safe.position.x) * sx, 0.0, vp_size.x * 0.12)
				safe_top = clampf(float(safe.position.y) * sy, 0.0, vp_size.y * 0.12)
				safe_right = clampf(float(win_size.x - safe.end.x) * sx, 0.0, vp_size.x * 0.12)
				safe_bottom = clampf(float(win_size.y - safe.end.y) * sy, 0.0, vp_size.y * 0.12)

	return Rect2(
		Vector2(safe_left, safe_top),
		Vector2(maxf(vp_size.x - safe_left - safe_right, 200.0), maxf(vp_size.y - safe_top - safe_bottom, 200.0))
	)

static func calcular_escala_global(vp_size: Vector2, safe_rect: Rect2, preset_escala: float) -> float:
	var escala_base: float = clampf(minf(vp_size.x / ANCHO_REF, vp_size.y / ALTO_REF), 0.72, 1.35)
	var escala: float = escala_base * preset_escala
	escala = minf(escala, safe_rect.size.x / 760.0)
	escala = minf(escala, (safe_rect.size.y * 0.62) / 305.0)
	return maxf(escala, 0.45)

static func calcular_defaults(safe_rect: Rect2, escala: float) -> Dictionary:
	var res: Dictionary = {}

	# 1. Joystick Movimiento (esquina inferior izquierda)
	var diam_mov: float = 184.0 * escala
	var centro_mov := Vector2(
		safe_rect.position.x + 32.0 * escala + diam_mov * 0.5,
		safe_rect.end.y - 40.0 * escala - diam_mov * 0.5
	)
	res["JoystickMovimiento"] = {"centro": centro_mov, "tamano": Vector2(diam_mov, diam_mov)}

	# 2. Botones de acción (arco inferior derecho)
	for nombre: String in LAYOUT_BOTONES.keys():
		var info: Dictionary = LAYOUT_BOTONES[nombre]
		var tam: Vector2 = (info["tamano"] as Vector2) * escala
		var centro: Vector2 = safe_rect.end + (info["offset_br"] as Vector2) * escala
		res[nombre] = {"centro": centro, "tamano": tam}

	# 3. Joystick Arpón compacto (entre DASH y ATACAR, debajo de CURAR)
	var diam_arp: float = 84.0 * escala
	var centro_arp: Vector2 = safe_rect.end + Vector2(-282.0, -77.5) * escala
	res["JoystickArpon"] = {"centro": centro_arp, "tamano": Vector2(diam_arp, diam_arp)}

	return res

static func limitar_centro_en_rect(centro: Vector2, tamano: Vector2, safe_rect: Rect2) -> Vector2:
	var mitad: Vector2 = tamano * 0.5
	var min_x: float = safe_rect.position.x + mitad.x
	var max_x: float = maxf(safe_rect.end.x - mitad.x, min_x)
	var min_y: float = safe_rect.position.y + mitad.y
	var max_y: float = maxf(safe_rect.end.y - mitad.y, min_y)
	return Vector2(clampf(centro.x, min_x, max_x), clampf(centro.y, min_y, max_y))

func _actualizar_layout() -> void:
	var vp: Viewport = get_viewport()
	if vp == null:
		return
	var vp_size: Vector2 = vp.get_visible_rect().size
	if vp_size.x <= 1.0 or vp_size.y <= 1.0:
		return

	var safe_rect: Rect2 = obtener_rect_seguro(vp_size)
	var preset_escala: float = Settings.obtener_escala_botones_tactiles() if Settings and Settings.has_method("obtener_escala_botones_tactiles") else 1.0
	var opacidad_global: float = Settings.opacidad_botones_tactiles if Settings else 0.88
	var escala: float = calcular_escala_global(vp_size, safe_rect, preset_escala)
	var defaults: Dictionary = calcular_defaults(safe_rect, escala)

	# Contenedor Control a pantalla completa (sin recortar ni bloquear) para mover botones libremente a cualquier zona
	var control_botones: Control = get_node_or_null("Control") as Control
	if control_botones:
		control_botones.anchor_left = 0.0
		control_botones.anchor_top = 0.0
		control_botones.anchor_right = 1.0
		control_botones.anchor_bottom = 1.0
		control_botones.offset_left = 0.0
		control_botones.offset_top = 0.0
		control_botones.offset_right = 0.0
		control_botones.offset_bottom = 0.0
		control_botones.mouse_filter = Control.MOUSE_FILTER_IGNORE

	# 1. Aplicar joysticks
	for joy_id: String in ["JoystickMovimiento", "JoystickArpon"]:
		var joy: Control = get_node_or_null(joy_id) as Control
		if joy == null:
			continue
		var def_j: Dictionary = defaults[joy_id]
		var cfg: Dictionary = Settings.obtener_config_control_tactil(joy_id) if Settings else {}
		var escala_ind: float = clampf(float(cfg.get("escala", 1.0)), 0.55, 1.8)
		var opacidad: float = clampf(float(cfg.get("opacidad", opacidad_global)), 0.2, 1.0)
		var tam_final: Vector2 = (def_j["tamano"] as Vector2) * escala_ind

		var centro: Vector2 = def_j["centro"] as Vector2
		if cfg.has("pos") and cfg["pos"] is Vector2:
			var p_norm: Vector2 = cfg["pos"] as Vector2
			centro = safe_rect.position + Vector2(p_norm.x * safe_rect.size.x, p_norm.y * safe_rect.size.y)
		centro = limitar_centro_en_rect(centro, tam_final, safe_rect)

		joy.anchor_left = 0.0
		joy.anchor_right = 0.0
		joy.anchor_top = 0.0
		joy.anchor_bottom = 0.0
		joy.offset_left = centro.x - tam_final.x * 0.5
		joy.offset_top = centro.y - tam_final.y * 0.5
		joy.offset_right = centro.x + tam_final.x * 0.5
		joy.offset_bottom = centro.y + tam_final.y * 0.5
		joy.modulate = Color(1.0, 1.0, 1.0, opacidad)

		var margen_base: float = 20.0 if joy_id == "JoystickMovimiento" else 14.0
		_ajustar_joystick_interno(joy, tam_final.x, escala * escala_ind, margen_base)

	# 2. Aplicar los 6 botones táctiles
	if control_botones:
		for nombre: String in LAYOUT_BOTONES.keys():
			var btn: TouchScreenButton = control_botones.get_node_or_null(nombre) as TouchScreenButton
			if btn == null:
				continue
			var info: Dictionary = LAYOUT_BOTONES[nombre]
			var def_b: Dictionary = defaults[nombre]
			var cfg: Dictionary = Settings.obtener_config_control_tactil(nombre) if Settings else {}
			var escala_ind: float = clampf(float(cfg.get("escala", 1.0)), 0.55, 1.8)
			var opacidad: float = clampf(float(cfg.get("opacidad", opacidad_global)), 0.2, 1.0)
			var tam_final: Vector2 = (def_b["tamano"] as Vector2) * escala_ind

			var centro: Vector2 = def_b["centro"] as Vector2
			if cfg.has("pos") and cfg["pos"] is Vector2:
				var p_norm: Vector2 = cfg["pos"] as Vector2
				centro = safe_rect.position + Vector2(p_norm.x * safe_rect.size.x, p_norm.y * safe_rect.size.y)
			centro = limitar_centro_en_rect(centro, tam_final, safe_rect)

			var tex_size: Vector2 = btn.texture_normal.get_size() if btn.texture_normal else Vector2(64.0, 42.0)
			if tex_size.x <= 0.0 or tex_size.y <= 0.0:
				tex_size = Vector2(64.0, 42.0)

			btn.scale = Vector2(tam_final.x / tex_size.x, tam_final.y / tex_size.y)
			btn.position = centro - tam_final * 0.5

			var col_base: Color = COLORES_BASE.get(nombre, Color.WHITE)
			btn.modulate = Color(col_base.r, col_base.g, col_base.b, opacidad)

			var lbl: Label = btn.get_node_or_null("Label") as Label
			if lbl:
				lbl.anchor_left = 0.0
				lbl.anchor_top = 0.0
				lbl.anchor_right = 0.0
				lbl.anchor_bottom = 0.0
				# Micro-etiqueta discreta en el borde inferior para no tapar el icono central de la acción
				lbl.position = Vector2(0.0, tex_size.y * 0.74)
				lbl.size = Vector2(tex_size.x, tex_size.y * 0.24)
				lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
				lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
				lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
				lbl.add_theme_font_size_override("font_size", int(info["fuente"]))

func _ajustar_joystick_interno(joy: Control, diametro: float, escala: float, margen_base: float) -> void:
	if joy.has_method("configurar_dimension"):
		joy.configurar_dimension(diametro, margen_base * escala)
	else:
		var stick: Control = joy.get_node_or_null("Stick") as Control
		if stick:
			stick.size = Vector2.ONE * (diametro * 0.46)
		if joy.has_method("_centrar_stick"):
			joy.call_deferred("_centrar_stick")

	for lbl_nombre: String in ["EtiquetaMov", "EtiquetaArpon"]:
		var lbl: Label = joy.get_node_or_null(lbl_nombre) as Label
		if lbl:
			lbl.add_theme_font_size_override("font_size", maxi(int(round(13.0 * escala)), 10))
			lbl.offset_top = 4.0 * escala
			lbl.offset_bottom = 26.0 * escala
