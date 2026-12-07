extends CanvasLayer

# Pantalla de mini tutorial con fondo negro semi-transparente e icono visual del control.
# Se instancia o reutiliza desde cualquier ZonaTutorial del nivel.

signal tutorial_cerrado

@onready var contenedor_raiz: Control = $Raiz
@onready var fondo_oscuro: ColorRect = $Raiz/FondoOscuro
@onready var tarjeta: PanelContainer = $Raiz/Centro/Tarjeta
@onready var lbl_categoria: Label = $Raiz/Centro/Tarjeta/Margen/VBox/LblCategoria
@onready var lbl_titulo: Label = $Raiz/Centro/Tarjeta/Margen/VBox/LblTitulo
@onready var icono_rect: TextureRect = $Raiz/Centro/Tarjeta/Margen/VBox/CentroIcono/IconoBoton
@onready var lbl_tecla: Label = $Raiz/Centro/Tarjeta/Margen/VBox/PanelTecla/LblTecla
@onready var lbl_descripcion: Label = $Raiz/Centro/Tarjeta/Margen/VBox/LblDescripcion
@onready var btn_continuar: Button = $Raiz/Centro/Tarjeta/Margen/VBox/BtnContinuar
@onready var lbl_pie: Label = $Raiz/Centro/Tarjeta/Margen/VBox/LblPie

var _abierto: bool = false
var _tiempo_abierto: float = 0.0
var _pausado_previo: bool = false
var _tween_apertura: Tween = null
var _tiempo_pulso: float = 0.0

func _ready() -> void:
	add_to_group("pantalla_tutorial")
	layer = 25
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	if btn_continuar:
		btn_continuar.pressed.connect(cerrar)

func _process(delta: float) -> void:
	if not _abierto:
		return
	_tiempo_abierto += delta
	_tiempo_pulso += delta
	if icono_rect:
		var esc: float = 1.0 + sin(_tiempo_pulso * 3.2) * 0.035
		icono_rect.scale = Vector2(esc, esc)

func _input(event: InputEvent) -> void:
	if not _abierto or _tiempo_abierto < 0.28:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var k: Key = event.keycode if event.keycode != 0 else event.physical_keycode
		if k == KEY_SPACE or k == KEY_ENTER or k == KEY_KP_ENTER or k == KEY_ESCAPE or k == KEY_E:
			get_viewport().set_input_as_handled()
			cerrar()

func mostrar(datos: Dictionary) -> void:
	if _abierto:
		return
	_abierto = true
	_tiempo_abierto = 0.0
	_tiempo_pulso = 0.0
	_pausado_previo = get_tree().paused

	var categoria: String = str(datos.get("categoria", "TUTORIAL"))
	var titulo: String = str(datos.get("titulo", "CONTROL"))
	var tecla: String = str(datos.get("tecla", ""))
	var descripcion: String = str(datos.get("descripcion", ""))
	var textura: Texture2D = datos.get("icono", null) as Texture2D
	var acento: Color = datos.get("acento", Color(0.35, 0.96, 0.85, 1.0))
	var ancho_tarjeta: float = float(datos.get("ancho_tarjeta", 580.0))

	if tarjeta:
		tarjeta.custom_minimum_size.x = ancho_tarjeta
	if lbl_descripcion:
		lbl_descripcion.custom_minimum_size.x = maxf(ancho_tarjeta - 110.0, 460.0)

	# En móvil adaptamos el texto del botón si existen controles táctiles activos
	var usar_tactil: bool = Settings != null and Settings.debe_mostrar_controles_tactiles()
	if usar_tactil and datos.has("tecla_tactil"):
		tecla = str(datos.get("tecla_tactil", tecla))
	if usar_tactil and datos.has("descripcion_tactil"):
		descripcion = str(datos.get("descripcion_tactil", descripcion))

	if lbl_categoria:
		lbl_categoria.text = categoria
		lbl_categoria.add_theme_color_override("font_color", acento)
	if lbl_titulo:
		lbl_titulo.text = titulo
	if lbl_tecla:
		lbl_tecla.text = tecla
		lbl_tecla.add_theme_color_override("font_color", acento)
	if lbl_descripcion:
		lbl_descripcion.text = descripcion
	if icono_rect:
		icono_rect.texture = textura
		icono_rect.pivot_offset = icono_rect.custom_minimum_size * 0.5
		icono_rect.scale = Vector2.ONE
	if lbl_pie:
		lbl_pie.text = "Toca CONTINUAR para seguir" if usar_tactil else "Pulsa ESPACIO, ENTER o haz clic en CONTINUAR"

	visible = true
	get_tree().paused = true
	AudioManager.reproducir_sfx("click_menu", -3.0, 0.08)

	if contenedor_raiz:
		contenedor_raiz.modulate.a = 0.0
	if tarjeta:
		tarjeta.pivot_offset = tarjeta.size * 0.5
		tarjeta.scale = Vector2(0.92, 0.92)

	if _tween_apertura and _tween_apertura.is_running():
		_tween_apertura.kill()
	_tween_apertura = create_tween()
	_tween_apertura.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_tween_apertura.set_parallel(true)
	if contenedor_raiz:
		_tween_apertura.tween_property(contenedor_raiz, "modulate:a", 1.0, 0.22).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	if tarjeta:
		_tween_apertura.tween_property(tarjeta, "scale", Vector2.ONE, 0.24).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func cerrar() -> void:
	if not _abierto:
		return
	_abierto = false
	AudioManager.reproducir_sfx("click_menu", -5.0, 0.05)

	if _tween_apertura and _tween_apertura.is_running():
		_tween_apertura.kill()
	_tween_apertura = create_tween()
	_tween_apertura.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	if contenedor_raiz:
		_tween_apertura.tween_property(contenedor_raiz, "modulate:a", 0.0, 0.14).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	await _tween_apertura.finished
	if not is_inside_tree():
		return
	visible = false
	get_tree().paused = _pausado_previo
	tutorial_cerrado.emit()
