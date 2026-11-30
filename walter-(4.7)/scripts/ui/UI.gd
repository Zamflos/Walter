extends CanvasLayer

@onready var barra_salud: ProgressBar = $BarraSalud
@onready var barra_bilis: ProgressBar = $BarraBilis
@onready var panel_inventario: Panel = $PanelInventario
@onready var btn_pausa: Button = $BtnPausa
@onready var menu_pausa: CanvasLayer = $Node2D   # ← nombre real del nodo de pausa

# Exportamos las dos texturas para asignarlas fácilmente desde el Inspector
const TEXTURA_TANQUE_LLENO_DEFAULT: Texture2D = preload("res://assets/sprites/player/tanqueOxigeno.png")
const TEXTURA_TANQUE_ROTO_DEFAULT: Texture2D = preload("res://assets/sprites/player/tanqueOxigenoDañado.png")

@export var textura_tanque_lleno: Texture2D
@export var textura_tanque_roto: Texture2D

# Cambiados de ColorRect a TextureRect
@onready var tanque1: TextureRect = $Tanque1
@onready var tanque2: TextureRect = $Tanque2
@onready var tanque3: TextureRect = $Tanque3

func _ready() -> void:
	if textura_tanque_lleno == null:
		textura_tanque_lleno = TEXTURA_TANQUE_LLENO_DEFAULT
	if textura_tanque_roto == null:
		textura_tanque_roto = TEXTURA_TANQUE_ROTO_DEFAULT

	if panel_inventario:
		panel_inventario.visible = false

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

		if barra_salud and "salud_maxima" in jugador:
			barra_salud.max_value = jugador.salud_maxima
		if barra_bilis and "bilis_maxima" in jugador:
			barra_bilis.max_value = jugador.bilis_maxima
		if "salud_actual" in jugador and "tanques_reserva" in jugador:
			_on_salud_cambiada(jugador.salud_actual, jugador.tanques_reserva)
		if "bilis_actual" in jugador:
			_on_bilis_cambiada(jugador.bilis_actual)

func _on_salud_cambiada(salud: float, tanques: int) -> void:
	if barra_salud:
		barra_salud.value = salud
	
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
	if barra_bilis:
		barra_bilis.value = nuevo_valor

func _on_inventario_alternado() -> void:
	if panel_inventario:
		panel_inventario.visible = not panel_inventario.visible

func _on_pausa_pressed() -> void:
	if menu_pausa:
		menu_pausa.pausar()
