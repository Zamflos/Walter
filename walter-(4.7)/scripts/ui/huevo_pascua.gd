extends Node

# Huevo de pascua: cada 1 segundo tiene una probabilidad de 1/10000
# de mostrar la imagen secreta en pantalla durante 1 segundo.

const TEXTURA_HUEVO: Texture2D = preload("res://assets/huevo de pascua/huevo_pascua.jpg")
const PROBABILIDAD_DENOMINADOR: int = 10000
const DURACION_SEGUNDOS: float = 1.0

var _capa: CanvasLayer = null
var _temporizador: Timer = null
var _mostrando: bool = false

func _ready() -> void:
	randomize()
	process_mode = Node.PROCESS_MODE_PAUSABLE
	_crear_capa_visual()

	_temporizador = Timer.new()
	_temporizador.name = "TimerHuevoPascua"
	_temporizador.wait_time = 1.0
	_temporizador.one_shot = false
	_temporizador.autostart = true
	_temporizador.timeout.connect(_on_segundo_transcurrido)
	add_child(_temporizador)

func _crear_capa_visual() -> void:
	_capa = CanvasLayer.new()
	_capa.name = "CapaHuevoPascua"
	_capa.layer = 120
	_capa.visible = false

	var fondo := ColorRect.new()
	fondo.set_anchors_preset(Control.PRESET_FULL_RECT)
	fondo.color = Color(0.0, 0.0, 0.0, 1.0)
	fondo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_capa.add_child(fondo)

	var imagen := TextureRect.new()
	imagen.set_anchors_preset(Control.PRESET_FULL_RECT)
	imagen.texture = TEXTURA_HUEVO
	imagen.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	imagen.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	imagen.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	imagen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_capa.add_child(imagen)

	add_child(_capa)

func _on_segundo_transcurrido() -> void:
	if _mostrando or get_tree().paused:
		return
	if randi_range(1, PROBABILIDAD_DENOMINADOR) == 1:
		mostrar_huevo()

func mostrar_huevo() -> void:
	if _mostrando or _capa == null or not is_inside_tree():
		return
	_mostrando = true
	_capa.visible = true
	await get_tree().create_timer(DURACION_SEGUNDOS, false).timeout
	if is_inside_tree() and _capa != null:
		_capa.visible = false
	_mostrando = false
