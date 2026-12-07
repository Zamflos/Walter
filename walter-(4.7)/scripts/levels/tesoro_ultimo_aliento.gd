extends Area2D
class_name TesoroUltimoAliento

# Reliquia pasiva fija en una plataforma del lado derecho del mapa.
# Se muestra como un octágono dorado con el texto "Tesoro ???" y se recoge con la tecla E.

const ID_EVENTO_OBTENIDO := "tesoro_ultimo_aliento_obtenido"
const ID_EVENTO_EQUIPADO := "tesoro_ultimo_aliento_equipado"

@export var id_evento_obtenido: String = ID_EVENTO_OBTENIDO
@export var id_evento_equipado: String = ID_EVENTO_EQUIPADO
@export var radio_octagono: float = 148.0

@onready var lbl_titulo: Label = get_node_or_null("LblTitulo")
@onready var lbl_interactuar: Label = get_node_or_null("LblInteractuar")

var _tiempo: float = 0.0
var _recogido: bool = false
var _jugador_en_zona: Node2D = null
var _y_titulo_base: float = -345.0
var _y_prompt_base: float = 205.0

static var _cache_tex_dorado: ImageTexture = null
static var _cache_tex_gris: ImageTexture = null

func _ready() -> void:
	collision_layer = 0
	collision_mask = 1
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)

	if lbl_titulo:
		_y_titulo_base = lbl_titulo.position.y
		lbl_titulo.text = "Tesoro ???"
	if lbl_interactuar:
		_y_prompt_base = lbl_interactuar.position.y
		lbl_interactuar.visible = false

	if SaveManager:
		if not SaveManager.estado_cargado.is_connected(_verificar_ya_obtenido):
			SaveManager.estado_cargado.connect(_verificar_ya_obtenido)
		if not SaveManager.evento_actualizado.is_connected(_on_evento_actualizado):
			SaveManager.evento_actualizado.connect(_on_evento_actualizado)
	_verificar_ya_obtenido()

func _on_evento_actualizado(_id: String, _val: Variant) -> void:
	_verificar_ya_obtenido()

func _verificar_ya_obtenido() -> void:
	if _recogido or SaveManager == null:
		return
	if SaveManager.evento_completado(id_evento_obtenido):
		queue_free()

func _process(delta: float) -> void:
	if _recogido:
		return
	_tiempo += delta
	var flotacion: float = sin(_tiempo * 2.5) * 26.0
	if lbl_titulo:
		lbl_titulo.position.y = _y_titulo_base + flotacion * 0.55
	if lbl_interactuar:
		var mostrar_prompt: bool = is_instance_valid(_jugador_en_zona)
		lbl_interactuar.visible = mostrar_prompt
		if mostrar_prompt:
			var pulso_p: float = 0.5 + 0.5 * sin(_tiempo * 5.2)
			lbl_interactuar.position.y = _y_prompt_base + sin(_tiempo * 3.8) * 10.0
			lbl_interactuar.modulate = Color(1.0, 0.96, 0.72, 0.78 + 0.22 * pulso_p)

	queue_redraw()

func _unhandled_input(event: InputEvent) -> void:
	if _recogido or get_tree().paused or not is_instance_valid(_jugador_en_zona):
		return
	if event.is_action_pressed("interactuar"):
		get_viewport().set_input_as_handled()
		_recoger(_jugador_en_zona)

func _draw() -> void:
	if _recogido:
		return
	var aa: bool = Settings == null or not Settings.es_dispositivo_movil()
	var pulso: float = 0.5 + 0.5 * sin(_tiempo * 3.2)
	var centro := Vector2(0.0, sin(_tiempo * 2.5) * 26.0)
	var radio_ext: float = radio_octagono * (1.0 + 0.03 * pulso)
	var radio_int: float = radio_ext * 0.64

	# Haz de luz vertical y halo dorado místico
	draw_line(centro + Vector2(0.0, -440.0), centro + Vector2(0.0, 260.0), Color(1.0, 0.88, 0.30, 0.08 + 0.06 * pulso), 150.0)
	draw_circle(centro, radio_ext * 1.48 + 18.0 * pulso, Color(1.0, 0.82, 0.22, 0.14 + 0.08 * pulso))
	draw_circle(centro, radio_ext * 1.02 + 10.0 * pulso, Color(1.0, 0.92, 0.42, 0.20 + 0.10 * pulso))

	# Doble octágono dorado (como la referencia y el escudo del parry)
	var rot_ext: float = PI / 8.0 + sin(_tiempo * 1.1) * 0.06
	var rot_int: float = PI / 8.0 - sin(_tiempo * 1.4) * 0.09
	var oct_ext := PackedVector2Array()
	var oct_int := PackedVector2Array()
	for i: int in 9:
		var a1: float = rot_ext + (TAU * float(i)) / 8.0
		var a2: float = rot_int + (TAU * float(i)) / 8.0
		oct_ext.append(centro + Vector2.RIGHT.rotated(a1) * radio_ext)
		oct_int.append(centro + Vector2.RIGHT.rotated(a2) * radio_int)

	var col_relleno := Color(1.0, 0.82, 0.20, 0.26 + 0.10 * pulso)
	var col_nucleo := Color(1.0, 0.96, 0.68, 0.24 + 0.12 * pulso)
	var col_tinta := Color(0.16, 0.09, 0.01, 0.88)
	var col_oro_ext := Color(1.0, 0.92, 0.34, 0.98)
	var col_oro_int := Color(1.0, 0.80, 0.20, 0.94)

	draw_colored_polygon(oct_ext.slice(0, 8), col_relleno)
	draw_colored_polygon(oct_int.slice(0, 8), col_nucleo)

	# Contorno exterior con trazo oscuro para alto contraste sobre el fondo marino
	draw_polyline(oct_ext, col_tinta, 28.0, aa)
	draw_polyline(oct_ext, col_oro_ext, 17.0, aa)

	# Anillo octogonal interior
	draw_polyline(oct_int, col_tinta, 20.0, aa)
	draw_polyline(oct_int, col_oro_int, 11.5, aa)

	# Vértices luminosos
	for i: int in 8:
		draw_circle(oct_ext[i], 10.5, Color(1.0, 0.98, 0.74, 0.95))

	# Motas doradas orbitando suavemente
	for i: int in 4:
		var ang: float = _tiempo * 1.35 + float(i) * (PI * 0.5)
		var p_mota: Vector2 = centro + Vector2(cos(ang) * (radio_ext * 1.32), sin(ang) * (radio_ext * 0.78))
		draw_circle(p_mota, 12.0, Color(1.0, 0.95, 0.56, 0.85))

func _on_body_entered(body: Node2D) -> void:
	if _recogido or not body.is_in_group("jugadores"):
		return
	_jugador_en_zona = body

func _on_body_exited(body: Node2D) -> void:
	if body == _jugador_en_zona:
		_jugador_en_zona = null

func _recoger(jugador: Node2D) -> void:
	if _recogido:
		return
	_recogido = true
	_jugador_en_zona = null
	set_deferred("monitoring", false)
	if lbl_interactuar:
		lbl_interactuar.visible = false
	if lbl_titulo:
		lbl_titulo.visible = false

	if SaveManager:
		SaveManager.marcar_evento(id_evento_obtenido, true)
		if not SaveManager.eventos_completados.has(id_evento_equipado):
			SaveManager.marcar_evento(id_evento_equipado, false)

	if is_instance_valid(jugador) and jugador.has_method("sincronizar_tesoros_desde_guardado"):
		jugador.sincronizar_tesoros_desde_guardado()

	AudioManager.reproducir_sfx("curar", 2.0, 0.03)
	AudioManager.reproducir_sfx("click_menu", 2.0, 0.05)
	if is_instance_valid(jugador) and jugador.has_method("sacudir_camara"):
		jugador.sacudir_camara(90.0, 0.24)
	EfectoImpacto.lanzar(self, global_position + Vector2(0.0, -140.0), "¡TESORO PERDIDO!", Color(1.0, 0.90, 0.30), 2.1, Color(1.0, 0.98, 0.75))

	_mostrar_ventana_tesoro()

	var tw: Tween = create_tween().set_parallel(true)
	tw.tween_property(self, "position:y", position.y - 160.0, 0.38).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(self, "modulate:a", 0.0, 0.38)
	tw.chain().tween_callback(queue_free)

func _mostrar_ventana_tesoro() -> void:
	var escena: Node = get_tree().current_scene
	var hub: Node = escena.find_child("HUB", true, false) if escena != null else null
	if hub and hub.has_method("mostrar_ventana_tesoro_encontrado"):
		hub.mostrar_ventana_tesoro_encontrado()
		return

	var pantalla: Node = get_tree().get_first_node_in_group("pantalla_tutorial")
	if pantalla == null and escena != null:
		pantalla = escena.find_child("PantallaTutorial", true, false)
	if pantalla and pantalla.has_method("mostrar"):
		pantalla.mostrar({
			"categoria": "TESORO PERDIDO",
			"titulo": "TESORO ???",
			"tecla": "[TAB] ABRIR INVENTARIO",
			"descripcion": "Has encontrado un tesoro perdido, abre tu inventario para más detalles.",
			"icono": crear_textura_octagono(112, true),
			"acento": Color(1.0, 0.88, 0.34, 1.0),
		})

static func crear_textura_octagono(tamano: int = 112, dorado: bool = true) -> ImageTexture:
	if tamano == 112:
		if dorado and _cache_tex_dorado != null:
			return _cache_tex_dorado
		if not dorado and _cache_tex_gris != null:
			return _cache_tex_gris
	var img: Image = Image.create_empty(tamano, tamano, false, Image.FORMAT_RGBA8)
	var centro := Vector2(float(tamano) * 0.5, float(tamano) * 0.5)
	var r_ext: float = float(tamano) * 0.40
	var r_int: float = float(tamano) * 0.255
	var grosor_ext: float = float(tamano) * 0.048
	var grosor_int: float = float(tamano) * 0.032

	var col_borde_ext: Color = Color(1.0, 0.90, 0.32, 1.0) if dorado else Color(0.62, 0.66, 0.68, 1.0)
	var col_borde_int: Color = Color(0.96, 0.74, 0.18, 1.0) if dorado else Color(0.46, 0.50, 0.53, 1.0)
	var col_relleno: Color = Color(0.98, 0.78, 0.18, 0.26) if dorado else Color(0.36, 0.40, 0.43, 0.22)
	var col_nucleo: Color = Color(1.0, 0.96, 0.68, 0.30) if dorado else Color(0.56, 0.60, 0.62, 0.18)
	var col_glow: Color = Color(1.0, 0.84, 0.22, 0.34) if dorado else Color(0.45, 0.50, 0.54, 0.12)
	var col_contorno: Color = Color(0.14, 0.08, 0.01, 0.92) if dorado else Color(0.08, 0.10, 0.11, 0.88)

	# Normales de los 8 lados del octágono regular (con lados horizontales/verticales rectos)
	var normales: Array[Vector2] = []
	for i: int in 8:
		var ang: float = (TAU * float(i)) / 8.0
		normales.append(Vector2(cos(ang), sin(ang)))

	for y: int in tamano:
		for x: int in tamano:
			var p := Vector2(float(x) + 0.5, float(y) + 0.5) - centro
			var d_oct: float = -INF
			for n: Vector2 in normales:
				var proy: float = p.dot(n)
				if proy > d_oct:
					d_oct = proy

			var color := Color(0.0, 0.0, 0.0, 0.0)

			# Halo exterior suave
			if d_oct < r_ext + float(tamano) * 0.095:
				var dist_halo: float = maxf(d_oct - r_ext, 0.0) / (float(tamano) * 0.095)
				var a_halo: float = pow(1.0 - clampf(dist_halo, 0.0, 1.0), 2.0) * col_glow.a
				color = Color(col_glow.r, col_glow.g, col_glow.b, a_halo)

			# Relleno interior del octágono exterior
			if d_oct <= r_ext:
				color = color.blend(col_relleno)
			if d_oct <= r_int:
				color = color.blend(col_nucleo)

			# Contorno oscuro + aro exterior
			var dist_ext: float = absf(d_oct - r_ext)
			if dist_ext <= grosor_ext + 2.5:
				var f_cont: float = clampf(1.0 - maxf(dist_ext - (grosor_ext + 1.0), 0.0) / 1.5, 0.0, 1.0)
				color = color.blend(Color(col_contorno.r, col_contorno.g, col_contorno.b, col_contorno.a * f_cont))
			if dist_ext <= grosor_ext:
				var f_ext: float = clampf(1.0 - maxf(dist_ext - (grosor_ext - 1.5), 0.0) / 1.5, 0.0, 1.0)
				var brillo_sup: float = clampf(0.92 - (p.y / maxf(r_ext, 1.0)) * 0.16, 0.78, 1.12)
				var c_e := Color(minf(col_borde_ext.r * brillo_sup, 1.0), minf(col_borde_ext.g * brillo_sup, 1.0), minf(col_borde_ext.b * brillo_sup, 1.0), f_ext)
				color = color.blend(c_e)

			# Contorno oscuro + aro interior
			var dist_int: float = absf(d_oct - r_int)
			if dist_int <= grosor_int + 2.0:
				var f_ci: float = clampf(1.0 - maxf(dist_int - (grosor_int + 0.8), 0.0) / 1.2, 0.0, 1.0)
				color = color.blend(Color(col_contorno.r, col_contorno.g, col_contorno.b, col_contorno.a * f_ci))
			if dist_int <= grosor_int:
				var f_int: float = clampf(1.0 - maxf(dist_int - (grosor_int - 1.3), 0.0) / 1.3, 0.0, 1.0)
				color = color.blend(Color(col_borde_int.r, col_borde_int.g, col_borde_int.b, f_int))

			img.set_pixel(x, y, color)

	var tex: ImageTexture = ImageTexture.create_from_image(img)
	if tamano == 112:
		if dorado:
			_cache_tex_dorado = tex
		else:
			_cache_tex_gris = tex
	return tex
