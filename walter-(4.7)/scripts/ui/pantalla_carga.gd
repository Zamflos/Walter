extends Control

const INTERVALO_CONSEJO: float = 4.5
const TIEMPO_MINIMO_VISUAL: float = 0.55

const CONSEJOS: Array[Dictionary] = [
	{
		"titulo": "COMBATE EN 8 DIRECCIONES",
		"texto": "Puedes atacar hacia arriba, abajo, a los lados y en diagonal. En móvil, inclina el joystick de movimiento mientras tocas ATACAR."
	},
	{
		"titulo": "REBOTE POGO SUBMARINO",
		"texto": "Golpea hacia abajo a un enemigo mientras estás en el aire para rebotar hacia arriba y recargar tu dash aéreo y doble salto."
	},
	{
		"titulo": "DASH ELÉCTRICO EN 8 DIRECCIONES",
		"texto": "El dash atraviesa grandes distancias y desintegra proyectiles enemigos y misiles en su camino. Se recarga al tocar el suelo, una pared o al hacer pogo."
	},
	{
		"titulo": "PARRY PERFECTO Y BLOQUEO",
		"texto": "Pulsa C, Clic Derecho o el botón PARRY justo antes de un golpe para hacer un Parry Perfecto (0 daño, +Bilis y refleja proyectiles). Mantenerlo bloquea y reduce el daño en un 75%."
	},
	{
		"titulo": "GANCHO TENTÁCULO Y COLUMPIO",
		"texto": "Un toque rápido al gancho te impulsa directo al objetivo. Mantén presionado el botón de gancho para columpiarte y usa W/S para ajustar la cuerda."
	},
	{
		"titulo": "APUNTADO DEL ARPÓN",
		"texto": "En PC el gancho apunta directamente al cursor del mouse. En móvil arrastra el joystick de ARPÓN para ver la mira y suéltalo para disparar."
	},
	{
		"titulo": "TANQUES DE OXÍGENO",
		"texto": "Tus 3 tanques de reserva te salvan al caer a 0 de salud, rellenando tu vida al máximo. Si se rompen todos, morirás en el abismo."
	},
	{
		"titulo": "ENERGÍA DE BILIS Y CURACIÓN",
		"texto": "Cada golpe cuerpo a cuerpo que conectes recarga tu barra de Bilis. Úsala con F (o el botón CURAR) para recuperar salud en combate."
	},
	{
		"titulo": "GUARDADO AUTOMÁTICO EXCLUSIVO",
		"texto": "Tu progreso se guarda automáticamente en tu ranura activa al derrotar enemigos o explorar. Cada una de las 3 ranuras conserva su propio mundo."
	},
	{
		"titulo": "RENDIMIENTO EN MÓVIL (60 FPS)",
		"texto": "Abre Pausa con Escape (o el botón superior) y entra en Opciones > Gráficos para ajustar Calidad, FPS y el Filtro Submarino según tu dispositivo."
	},
	{
		"titulo": "ENEMIGOS DEL ABISMO",
		"texto": "Los tiburones telegrafían su embestida parpadeando en rojo; las medusas disparan orbes y descargas eléctricas si te acercas demasiado."
	},
	{
		"titulo": "FASE 2 DEL JEFE",
		"texto": "Cuando el jefe baje del 50% de vida saltará con una onda sísmica y aumentará sus misiles. Observa los marcadores rojos en el suelo para esquivarlos."
	},
	{
		"titulo": "BOTONES TÁCTILES OPCIONALES",
		"texto": "Si juegas desde teléfono con mando o quieres pantalla limpia, puedes desactivar los botones en pantalla desde Opciones > Controles."
	}
]

@onready var barra_progreso: ProgressBar = $ContenedorInferior/BarraProgreso
@onready var lbl_estado: Label = $ContenedorInferior/FilaEstado/LblEstado
@onready var lbl_porcentaje: Label = $ContenedorInferior/FilaEstado/LblPorcentaje
@onready var panel_consejo: Panel = $PanelConsejo
@onready var lbl_titulo_consejo: Label = $PanelConsejo/VBox/Encabezado/LblTituloConsejo
@onready var lbl_contador: Label = $PanelConsejo/VBox/Encabezado/LblContador
@onready var lbl_texto_consejo: Label = $PanelConsejo/VBox/LblTextoConsejo
@onready var lbl_ayuda_click: Label = $PanelConsejo/VBox/LblAyudaClick

var ruta_destino: String = ""
var _indice_consejo: int = 0
var _tiempo_consejo: float = 0.0
var _tiempo_en_pantalla: float = 0.0
var _progreso_visual: float = 0.0
var _carga_iniciada: bool = false
var _escena_lista: PackedScene = null
var _cambiando: bool = false
var _tween_consejo: Tween = null

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().paused = false

	_indice_consejo = randi() % CONSEJOS.size()
	_mostrar_consejo(_indice_consejo, false)

	if SaveManager != null and not SaveManager.escena_pendiente_carga.is_empty():
		ruta_destino = SaveManager.escena_pendiente_carga
	else:
		ruta_destino = "res://scenes/levels/NivelBase.tscn"

	# En carga real (cuando está como escena actual) iniciar carga en segundo plano
	if get_tree().current_scene == self:
		iniciar_carga(ruta_destino)

func iniciar_carga(ruta: String) -> void:
	ruta_destino = ruta
	_progreso_visual = 0.0
	_tiempo_en_pantalla = 0.0
	_escena_lista = null
	_cambiando = false
	if barra_progreso:
		barra_progreso.value = 0.0
	if not ResourceLoader.exists(ruta_destino):
		push_warning("Ruta de carga inexistente: %s" % ruta_destino)
		return
	var err: Error = ResourceLoader.load_threaded_request(ruta_destino, "", false)
	_carga_iniciada = (err == OK)
	if not _carga_iniciada:
		get_tree().call_deferred("change_scene_to_file", ruta_destino)

func _input(event: InputEvent) -> void:
	if _cambiando:
		return
	var cambiar: bool = false
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		cambiar = mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT
	elif event is InputEventScreenTouch:
		cambiar = (event as InputEventScreenTouch).pressed
	elif event is InputEventKey:
		var k: InputEventKey = event as InputEventKey
		cambiar = k.pressed and not k.echo and (k.keycode == KEY_SPACE or k.keycode == KEY_ENTER or k.keycode == KEY_RIGHT)

	if cambiar:
		siguiente_consejo()
		get_viewport().set_input_as_handled()

func siguiente_consejo() -> void:
	_indice_consejo = (_indice_consejo + 1) % CONSEJOS.size()
	_tiempo_consejo = 0.0
	_mostrar_consejo(_indice_consejo, true)

func _mostrar_consejo(indice: int, animar: bool) -> void:
	if CONSEJOS.is_empty():
		return
	var idx: int = posmod(indice, CONSEJOS.size())
	var dato: Dictionary = CONSEJOS[idx]
	if lbl_titulo_consejo:
		lbl_titulo_consejo.text = str(dato["titulo"])
	if lbl_texto_consejo:
		lbl_texto_consejo.text = str(dato["texto"])
	if lbl_contador:
		lbl_contador.text = "Consejo %d / %d" % [idx + 1, CONSEJOS.size()]

	if animar and panel_consejo != null and is_inside_tree():
		if _tween_consejo and _tween_consejo.is_running():
			_tween_consejo.kill()
		lbl_texto_consejo.modulate.a = 0.25
		lbl_titulo_consejo.modulate.a = 0.25
		_tween_consejo = create_tween().set_parallel(true)
		_tween_consejo.tween_property(lbl_texto_consejo, "modulate:a", 1.0, 0.22)
		_tween_consejo.tween_property(lbl_titulo_consejo, "modulate:a", 1.0, 0.22)

func _process(delta: float) -> void:
	_tiempo_en_pantalla += delta
	_tiempo_consejo += delta
	if _tiempo_consejo >= INTERVALO_CONSEJO:
		siguiente_consejo()

	if not _carga_iniciada or _cambiando:
		return

	var progreso_arr: Array = []
	var estado: ResourceLoader.ThreadLoadStatus = ResourceLoader.load_threaded_get_status(ruta_destino, progreso_arr)

	var progreso_real: float = 0.0
	if not progreso_arr.is_empty():
		progreso_real = clampf(float(progreso_arr[0]), 0.0, 1.0)

	if estado == ResourceLoader.THREAD_LOAD_LOADED:
		progreso_real = 1.0
		if _escena_lista == null:
			_escena_lista = ResourceLoader.load_threaded_get(ruta_destino) as PackedScene
	elif estado == ResourceLoader.THREAD_LOAD_FAILED or estado == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
		_cambiando = true
		get_tree().change_scene_to_file(ruta_destino)
		return

	# Suavizar visualmente la barra para que se vea fluida sin saltos bruscos
	var vel_barra: float = 2.8 if _escena_lista != null else 1.8
	_progreso_visual = move_toward(_progreso_visual, progreso_real, delta * vel_barra)
	if barra_progreso:
		barra_progreso.value = _progreso_visual * 100.0
	if lbl_porcentaje:
		lbl_porcentaje.text = "%d%%" % int(round(_progreso_visual * 100.0))
	if lbl_estado:
		var puntos: int = int(_tiempo_en_pantalla * 3.0) % 4
		lbl_estado.text = "Sumergiéndose en el abismo" + ".".repeat(puntos)

	if _escena_lista != null and _progreso_visual >= 0.99 and _tiempo_en_pantalla >= TIEMPO_MINIMO_VISUAL:
		_cambiando = true
		get_tree().change_scene_to_packed(_escena_lista)
