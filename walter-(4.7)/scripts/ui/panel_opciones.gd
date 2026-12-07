extends VBoxContainer

signal volver_presionado

const FPS_OPCIONES: Array[int] = [30, 60, 120, 0]
const EDITOR_CONTROLES_SCRIPT := preload("res://scripts/ui/editor_controles_tactiles.gd")

@onready var tabs: TabContainer = $Tabs

# Pestaña Gráficos
@onready var opt_calidad: OptionButton = $Tabs/Gráficos/CardRendimiento/VBox/FilaCalidad/OptCalidad
@onready var opt_fps: OptionButton = $Tabs/Gráficos/CardRendimiento/VBox/FilaFPS/OptFPS
@onready var chk_filtro_agua: CheckButton = $Tabs/Gráficos/CardEfectos/VBox/ChkFiltroAgua
@onready var chk_particulas: CheckButton = $Tabs/Gráficos/CardEfectos/VBox/ChkParticulas
@onready var chk_vsync: CheckButton = $Tabs/Gráficos/CardEfectos/VBox/ChkVSync
@onready var chk_fullscreen: CheckButton = $Tabs/Gráficos/CardEfectos/VBox/ChkFullscreen
@onready var chk_mostrar_fps: CheckButton = $Tabs/Gráficos/CardEfectos/VBox/ChkMostrarFPS

# Pestaña Audio
@onready var slider_master: HSlider = $Tabs/Audio/CardMaster/Master/Slider
@onready var lbl_master_val: Label = $Tabs/Audio/CardMaster/Master/Valor
@onready var slider_music: HSlider = $Tabs/Audio/CardMusic/Music/Slider
@onready var lbl_music_val: Label = $Tabs/Audio/CardMusic/Music/Valor
@onready var slider_sfx: HSlider = $Tabs/Audio/CardSFX/SFX/Slider
@onready var lbl_sfx_val: Label = $Tabs/Audio/CardSFX/SFX/Valor

# Pestaña Controles
@onready var lbl_dispositivo: Label = $Tabs/Controles/CardDispositivo/VBox/LblDispositivo
@onready var opt_tactil: OptionButton = $Tabs/Controles/CardDispositivo/VBox/FilaTactil/OptTactil
@onready var opt_tamano_botones: OptionButton = get_node_or_null("Tabs/Controles/CardPersonalizacion/VBox/FilaTamanoBotones/OptTamanoBotones")
@onready var slider_opacidad_botones: HSlider = get_node_or_null("Tabs/Controles/CardPersonalizacion/VBox/FilaOpacidadBotones/Slider")
@onready var lbl_opacidad_botones_val: Label = get_node_or_null("Tabs/Controles/CardPersonalizacion/VBox/FilaOpacidadBotones/Valor")
@onready var btn_personalizar_botones: Button = get_node_or_null("Tabs/Controles/CardPersonalizacion/VBox/BtnPersonalizarBotones")
@onready var chk_ocultar_botones: CheckButton = $Tabs/Controles/CardDispositivo/VBox/ChkOcultarBotones

@onready var btn_volver: Button = $BtnVolver

var _sincronizando: bool = false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_poblar_selectores()
	_conectar_senales()
	sincronizar_desde_settings()

func _poblar_selectores() -> void:
	if opt_calidad.item_count == 0:
		opt_calidad.add_item("Bajo (Ahorro)", Settings.Calidad.BAJO)
		opt_calidad.add_item("Medio (Móvil 60 FPS)", Settings.Calidad.MEDIO)
		opt_calidad.add_item("Alto", Settings.Calidad.ALTO)

	if opt_fps.item_count == 0:
		opt_fps.add_item("30 FPS (Batería)", 0)
		opt_fps.add_item("60 FPS (Recomendado)", 1)
		opt_fps.add_item("120 FPS", 2)
		opt_fps.add_item("Sin límite", 3)

	if opt_tactil.item_count == 0:
		opt_tactil.add_item("Automático (Solo móvil)", Settings.ModoTactil.AUTOMATICO)
		opt_tactil.add_item("Siempre visibles", Settings.ModoTactil.ACTIVADOS)
		opt_tactil.add_item("Desactivados (Ocultar)", Settings.ModoTactil.DESACTIVADOS)

	if opt_tamano_botones and opt_tamano_botones.item_count == 0:
		opt_tamano_botones.add_item("Pequeño", Settings.TamanoBotones.PEQUENO)
		opt_tamano_botones.add_item("Mediano (Recomendado)", Settings.TamanoBotones.MEDIANO)
		opt_tamano_botones.add_item("Grande", Settings.TamanoBotones.GRANDE)

	if Settings.es_dispositivo_movil():
		chk_fullscreen.visible = false
		lbl_dispositivo.text = "Dispositivo detectado: Móvil / Táctil"
	else:
		chk_fullscreen.visible = true
		lbl_dispositivo.text = "Dispositivo detectado: PC"

func _conectar_senales() -> void:
	opt_calidad.item_selected.connect(_on_calidad_selected)
	opt_fps.item_selected.connect(_on_fps_selected)
	chk_filtro_agua.toggled.connect(_on_filtro_agua_toggled)
	chk_particulas.toggled.connect(_on_particulas_toggled)
	chk_vsync.toggled.connect(_on_vsync_toggled)
	chk_fullscreen.toggled.connect(_on_fullscreen_toggled)
	chk_mostrar_fps.toggled.connect(_on_mostrar_fps_toggled)

	slider_master.value_changed.connect(_on_master_changed)
	slider_music.value_changed.connect(_on_music_changed)
	slider_sfx.value_changed.connect(_on_sfx_changed)

	opt_tactil.item_selected.connect(_on_tactil_selected)
	if opt_tamano_botones:
		opt_tamano_botones.item_selected.connect(_on_tamano_botones_selected)
	if slider_opacidad_botones:
		slider_opacidad_botones.value_changed.connect(_on_opacidad_botones_changed)
	if btn_personalizar_botones:
		btn_personalizar_botones.pressed.connect(_on_personalizar_botones_pressed)
	chk_ocultar_botones.toggled.connect(_on_ocultar_botones_toggled)
	btn_volver.pressed.connect(func() -> void: volver_presionado.emit())

func sincronizar_desde_settings() -> void:
	if Settings == null:
		return
	_sincronizando = true

	opt_calidad.select(clampi(Settings.calidad_grafica, 0, 2))

	var idx_fps: int = FPS_OPCIONES.find(Settings.limite_fps)
	if idx_fps < 0:
		idx_fps = 1 # 60 FPS por defecto
	opt_fps.select(idx_fps)

	chk_filtro_agua.button_pressed = Settings.filtro_agua
	chk_particulas.button_pressed = Settings.particulas_activas
	chk_vsync.button_pressed = Settings.vsync
	chk_fullscreen.button_pressed = Settings.pantalla_completa
	chk_mostrar_fps.button_pressed = Settings.mostrar_fps

	slider_master.value = Settings.volumen_master
	slider_music.value = Settings.volumen_musica
	slider_sfx.value = Settings.volumen_sfx
	_actualizar_etiquetas_volumen()

	opt_tactil.select(clampi(Settings.modo_controles_tactiles, 0, 2))
	if opt_tamano_botones:
		opt_tamano_botones.select(clampi(Settings.tamano_botones_tactiles, 0, 2))
	if slider_opacidad_botones:
		slider_opacidad_botones.value = Settings.opacidad_botones_tactiles
	if lbl_opacidad_botones_val:
		lbl_opacidad_botones_val.text = "%d%%" % int(round(Settings.opacidad_botones_tactiles * 100.0))
	chk_ocultar_botones.button_pressed = (Settings.modo_controles_tactiles == Settings.ModoTactil.DESACTIVADOS)

	_sincronizando = false

func _actualizar_etiquetas_volumen() -> void:
	lbl_master_val.text = "%d%%" % int(round(slider_master.value * 100.0))
	lbl_music_val.text = "%d%%" % int(round(slider_music.value * 100.0))
	lbl_sfx_val.text = "%d%%" % int(round(slider_sfx.value * 100.0))

func _on_calidad_selected(idx: int) -> void:
	if _sincronizando:
		return
	Settings.establecer_calidad(idx)

func _on_fps_selected(idx: int) -> void:
	if _sincronizando:
		return
	if idx >= 0 and idx < FPS_OPCIONES.size():
		Settings.establecer_limite_fps(FPS_OPCIONES[idx])

func _on_filtro_agua_toggled(activo: bool) -> void:
	if _sincronizando:
		return
	Settings.establecer_filtro_agua(activo)

func _on_particulas_toggled(activo: bool) -> void:
	if _sincronizando:
		return
	Settings.establecer_particulas(activo)

func _on_vsync_toggled(activo: bool) -> void:
	if _sincronizando:
		return
	Settings.establecer_vsync(activo)

func _on_fullscreen_toggled(activo: bool) -> void:
	if _sincronizando:
		return
	Settings.establecer_pantalla_completa(activo)

func _on_mostrar_fps_toggled(activo: bool) -> void:
	if _sincronizando:
		return
	Settings.establecer_mostrar_fps(activo)

func _on_master_changed(valor: float) -> void:
	_actualizar_etiquetas_volumen()
	if _sincronizando:
		return
	Settings.establecer_volumen_master(valor)

func _on_music_changed(valor: float) -> void:
	_actualizar_etiquetas_volumen()
	if _sincronizando:
		return
	Settings.establecer_volumen_musica(valor)

func _on_sfx_changed(valor: float) -> void:
	_actualizar_etiquetas_volumen()
	if _sincronizando:
		return
	Settings.establecer_volumen_sfx(valor)

func _on_tactil_selected(idx: int) -> void:
	if _sincronizando:
		return
	_sincronizando = true
	chk_ocultar_botones.button_pressed = (idx == Settings.ModoTactil.DESACTIVADOS)
	_sincronizando = false
	Settings.establecer_modo_controles_tactiles(idx)

func _on_tamano_botones_selected(idx: int) -> void:
	if _sincronizando:
		return
	Settings.establecer_tamano_botones_tactiles(idx)

func _on_opacidad_botones_changed(valor: float) -> void:
	if lbl_opacidad_botones_val:
		lbl_opacidad_botones_val.text = "%d%%" % int(round(valor * 100.0))
	if _sincronizando:
		return
	Settings.establecer_opacidad_botones_tactiles(valor)

func _on_personalizar_botones_pressed() -> void:
	var panel_padre: CanvasItem = get_parent() as CanvasItem
	var editor: CanvasLayer = EDITOR_CONTROLES_SCRIPT.abrir(self, panel_padre)
	if editor:
		editor.cerrado.connect(func(_guardado: bool) -> void:
			sincronizar_desde_settings()
		)

func _on_ocultar_botones_toggled(desactivar: bool) -> void:
	if _sincronizando:
		return
	var nuevo_modo: int = Settings.ModoTactil.DESACTIVADOS if desactivar else Settings.ModoTactil.AUTOMATICO
	_sincronizando = true
	opt_tactil.select(nuevo_modo)
	_sincronizando = false
	Settings.establecer_modo_controles_tactiles(nuevo_modo)
