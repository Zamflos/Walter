extends Node

# Autoload centralizado: gestiona Audio, Gráficos/Rendimiento y Controles táctiles
# con persistencia en user://settings.cfg y aplicación inmediata en toda la escena.

const SETTINGS_PATH := "user://settings.cfg"

enum Calidad { BAJO = 0, MEDIO = 1, ALTO = 2 }
enum ModoTactil { AUTOMATICO = 0, ACTIVADOS = 1, DESACTIVADOS = 2 }

signal ajustes_cambiados

# Audio (0.0 a 1.0)
var volumen_master: float = 1.0
var volumen_musica: float = 1.0
var volumen_sfx: float = 1.0

# Gráficos y rendimiento
var calidad_grafica: int = Calidad.ALTO
var limite_fps: int = 60
var filtro_agua: bool = true
var particulas_activas: bool = true
var vsync: bool = true
var pantalla_completa: bool = false
var mostrar_fps: bool = false

# Controles en pantalla / detección móvil
var modo_controles_tactiles: int = ModoTactil.AUTOMATICO

# Overlay ligero de FPS en tiempo real
var _capa_fps: CanvasLayer = null
var _lbl_fps: Label = null
var _acumulador_fps: float = 0.0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_asegurar_buses()
	_establecer_defaults_por_dispositivo()
	cargar_ajustes()
	_crear_overlay_fps()
	aplicar_todo()
	get_tree().node_added.connect(_on_node_added)
	call_deferred("_optimizar_escena_actual")

func _process(delta: float) -> void:
	if not mostrar_fps or _lbl_fps == null:
		set_process(false)
		return
	_acumulador_fps += delta
	if _acumulador_fps < 0.25:
		return
	_acumulador_fps = 0.0
	var fps: int = int(Engine.get_frames_per_second())
	var ms: float = 1000.0 / float(maxi(fps, 1))
	_lbl_fps.text = "%d FPS  (%.1f ms)" % [fps, ms]
	if fps >= 50:
		_lbl_fps.add_theme_color_override("font_color", Color(0.42, 1.0, 0.62, 1.0))
	elif fps >= 30:
		_lbl_fps.add_theme_color_override("font_color", Color(1.0, 0.86, 0.32, 1.0))
	else:
		_lbl_fps.add_theme_color_override("font_color", Color(1.0, 0.35, 0.32, 1.0))

func _crear_overlay_fps() -> void:
	if _capa_fps != null:
		return
	_capa_fps = CanvasLayer.new()
	_capa_fps.name = "OverlayFPS"
	_capa_fps.layer = 100
	_capa_fps.process_mode = Node.PROCESS_MODE_ALWAYS

	var panel := PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	panel.offset_left = -225.0
	panel.offset_right = -74.0
	panel.offset_top = 12.0
	panel.offset_bottom = 44.0

	var estilo := StyleBoxFlat.new()
	estilo.bg_color = Color(0.02, 0.06, 0.07, 0.78)
	estilo.border_width_left = 1
	estilo.border_width_top = 1
	estilo.border_width_right = 1
	estilo.border_width_bottom = 1
	estilo.border_color = Color(0.32, 0.88, 0.76, 0.55)
	estilo.corner_radius_top_left = 8
	estilo.corner_radius_top_right = 8
	estilo.corner_radius_bottom_left = 8
	estilo.corner_radius_bottom_right = 8
	estilo.content_margin_left = 10.0
	estilo.content_margin_right = 10.0
	estilo.content_margin_top = 4.0
	estilo.content_margin_bottom = 4.0
	panel.add_theme_stylebox_override("panel", estilo)

	_lbl_fps = Label.new()
	_lbl_fps.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lbl_fps.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl_fps.add_theme_font_size_override("font_size", 15)
	_lbl_fps.add_theme_color_override("font_color", Color(0.42, 1.0, 0.62, 1.0))
	_lbl_fps.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.95))
	_lbl_fps.add_theme_constant_override("outline_size", 3)
	_lbl_fps.text = "60 FPS"
	panel.add_child(_lbl_fps)

	_capa_fps.add_child(panel)
	add_child(_capa_fps)
	_actualizar_visibilidad_fps()

func _actualizar_visibilidad_fps() -> void:
	if _capa_fps != null:
		_capa_fps.visible = mostrar_fps
	_acumulador_fps = 0.25
	set_process(mostrar_fps)

func es_dispositivo_movil() -> bool:
	# No usamos DisplayServer.is_touchscreen_available() porque emulate_touch_from_mouse=true
	# hace que devuelva true también en PC de escritorio.
	return OS.has_feature("mobile") \
		or OS.has_feature("android") \
		or OS.has_feature("ios") \
		or OS.has_feature("web_android") \
		or OS.has_feature("web_ios")

func debe_mostrar_controles_tactiles() -> bool:
	match modo_controles_tactiles:
		ModoTactil.ACTIVADOS:
			return true
		ModoTactil.DESACTIVADOS:
			return false
		_:
			return es_dispositivo_movil()

func _establecer_defaults_por_dispositivo() -> void:
	if es_dispositivo_movil():
		# En móvil arrancamos en Medio + 60 FPS para rendimiento fluido sin sobrecalentar
		calidad_grafica = Calidad.MEDIO
		limite_fps = 60
		vsync = true
		pantalla_completa = false
	else:
		calidad_grafica = Calidad.ALTO
		limite_fps = 60
		vsync = true

func _asegurar_buses() -> void:
	if AudioServer.get_bus_index("Music") == -1:
		AudioServer.add_bus()
		AudioServer.set_bus_name(AudioServer.bus_count - 1, "Music")
	if AudioServer.get_bus_index("SFX") == -1:
		AudioServer.add_bus()
		AudioServer.set_bus_name(AudioServer.bus_count - 1, "SFX")

func _aplicar_bus(nombre: String, valor: float) -> void:
	var bus: int = AudioServer.get_bus_index(nombre)
	if bus < 0:
		return
	var v: float = clampf(valor, 0.0, 1.0)
	if v <= 0.001:
		AudioServer.set_bus_mute(bus, true)
		AudioServer.set_bus_volume_db(bus, -80.0)
	else:
		AudioServer.set_bus_mute(bus, false)
		AudioServer.set_bus_volume_db(bus, linear_to_db(v))

func aplicar_audio() -> void:
	_asegurar_buses()
	_aplicar_bus("Master", volumen_master)
	_aplicar_bus("Music", volumen_musica)
	_aplicar_bus("SFX", volumen_sfx)

func aplicar_video() -> void:
	# Límite real de FPS para controlar temperatura y batería
	Engine.max_fps = maxi(limite_fps, 0)

	# En headless no se modifica ventana/VSync para evitar warnings
	if DisplayServer.get_name() != "headless":
		var modo_vsync: DisplayServer.VSyncMode = DisplayServer.VSYNC_ENABLED if vsync else DisplayServer.VSYNC_DISABLED
		DisplayServer.window_set_vsync_mode(modo_vsync)

		if not es_dispositivo_movil():
			var modo_win: DisplayServer.WindowMode = DisplayServer.WINDOW_MODE_FULLSCREEN if pantalla_completa else DisplayServer.WINDOW_MODE_WINDOWED
			if DisplayServer.window_get_mode() != modo_win:
				DisplayServer.window_set_mode(modo_win)

	_actualizar_visibilidad_fps()

func aplicar_todo() -> void:
	aplicar_audio()
	aplicar_video()
	ajustes_cambiados.emit()

func establecer_volumen_master(v: float, guardar: bool = true) -> void:
	volumen_master = clampf(v, 0.0, 1.0)
	_aplicar_bus("Master", volumen_master)
	if guardar:
		guardar_ajustes()
	ajustes_cambiados.emit()

func establecer_volumen_musica(v: float, guardar: bool = true) -> void:
	volumen_musica = clampf(v, 0.0, 1.0)
	_aplicar_bus("Music", volumen_musica)
	if guardar:
		guardar_ajustes()
	ajustes_cambiados.emit()

func establecer_volumen_sfx(v: float, guardar: bool = true) -> void:
	volumen_sfx = clampf(v, 0.0, 1.0)
	_aplicar_bus("SFX", volumen_sfx)
	if guardar:
		guardar_ajustes()
	ajustes_cambiados.emit()

func establecer_calidad(nueva_calidad: int, guardar: bool = true) -> void:
	calidad_grafica = clampi(nueva_calidad, Calidad.BAJO, Calidad.ALTO)
	if guardar:
		guardar_ajustes()
	aplicar_todo()

func establecer_limite_fps(fps: int, guardar: bool = true) -> void:
	limite_fps = maxi(fps, 0)
	if guardar:
		guardar_ajustes()
	aplicar_todo()

func establecer_filtro_agua(activo: bool, guardar: bool = true) -> void:
	filtro_agua = activo
	if guardar:
		guardar_ajustes()
	ajustes_cambiados.emit()

func establecer_particulas(activo: bool, guardar: bool = true) -> void:
	particulas_activas = activo
	if guardar:
		guardar_ajustes()
	ajustes_cambiados.emit()

func establecer_vsync(activo: bool, guardar: bool = true) -> void:
	vsync = activo
	if guardar:
		guardar_ajustes()
	aplicar_todo()

func establecer_pantalla_completa(activo: bool, guardar: bool = true) -> void:
	if es_dispositivo_movil():
		return
	pantalla_completa = activo
	if guardar:
		guardar_ajustes()
	aplicar_todo()

func establecer_mostrar_fps(activo: bool, guardar: bool = true) -> void:
	mostrar_fps = activo
	_actualizar_visibilidad_fps()
	if guardar:
		guardar_ajustes()
	ajustes_cambiados.emit()

func establecer_modo_controles_tactiles(modo: int, guardar: bool = true) -> void:
	modo_controles_tactiles = clampi(modo, ModoTactil.AUTOMATICO, ModoTactil.DESACTIVADOS)
	if guardar:
		guardar_ajustes()
	ajustes_cambiados.emit()

func guardar_ajustes() -> void:
	var config := ConfigFile.new()
	config.set_value("audio", "master", volumen_master)
	config.set_value("audio", "music", volumen_musica)
	config.set_value("audio", "sfx", volumen_sfx)

	config.set_value("video", "calidad_grafica", calidad_grafica)
	config.set_value("video", "limite_fps", limite_fps)
	config.set_value("video", "filtro_agua", filtro_agua)
	config.set_value("video", "particulas_activas", particulas_activas)
	config.set_value("video", "vsync", vsync)
	config.set_value("video", "fullscreen", pantalla_completa)
	config.set_value("video", "mostrar_fps", mostrar_fps)

	config.set_value("controles", "modo_tactil", modo_controles_tactiles)
	config.save(SETTINGS_PATH)

func cargar_ajustes() -> void:
	var config := ConfigFile.new()
	if config.load(SETTINGS_PATH) != OK:
		return

	volumen_master = clampf(float(config.get_value("audio", "master", volumen_master)), 0.0, 1.0)
	volumen_musica = clampf(float(config.get_value("audio", "music", volumen_musica)), 0.0, 1.0)
	volumen_sfx = clampf(float(config.get_value("audio", "sfx", volumen_sfx)), 0.0, 1.0)

	calidad_grafica = clampi(int(config.get_value("video", "calidad_grafica", calidad_grafica)), Calidad.BAJO, Calidad.ALTO)
	limite_fps = maxi(int(config.get_value("video", "limite_fps", limite_fps)), 0)
	filtro_agua = bool(config.get_value("video", "filtro_agua", filtro_agua))
	particulas_activas = bool(config.get_value("video", "particulas_activas", particulas_activas))
	vsync = bool(config.get_value("video", "vsync", vsync))
	pantalla_completa = bool(config.get_value("video", "fullscreen", pantalla_completa))
	mostrar_fps = bool(config.get_value("video", "mostrar_fps", mostrar_fps))

	modo_controles_tactiles = clampi(int(config.get_value("controles", "modo_tactil", modo_controles_tactiles)), ModoTactil.AUTOMATICO, ModoTactil.DESACTIVADOS)

# Optimiza automáticamente sprites animados decorativos del mapa (ej. plantas de 80 frames)
# pausándolos fuera de pantalla para ahorrar CPU/GPU en móvil.
func _on_node_added(nodo: Node) -> void:
	if nodo is AnimatedSprite2D:
		call_deferred("_adjuntar_culling_decorativo", nodo)

func _optimizar_escena_actual() -> void:
	var raiz: Node = get_tree().current_scene
	if raiz == null:
		return
	for nodo: Node in raiz.find_children("*", "AnimatedSprite2D", true, false):
		_adjuntar_culling_decorativo(nodo)

func _adjuntar_culling_decorativo(nodo: Node) -> void:
	if not is_instance_valid(nodo) or not (nodo is AnimatedSprite2D):
		return
	# Solo decoraciones del mapa (sin tocar jugador, enemigos, gancho ni efectos)
	var padre: Node = nodo.get_parent()
	if padre == null or padre.name != "Mapa":
		return
	if nodo.has_meta("culling_decorativo"):
		return
	nodo.set_meta("culling_decorativo", true)
	var notifier := VisibleOnScreenNotifier2D.new()
	notifier.rect = Rect2(-420.0, -420.0, 840.0, 840.0)
	var spr: AnimatedSprite2D = nodo as AnimatedSprite2D
	notifier.screen_entered.connect(func() -> void:
		if is_instance_valid(spr):
			spr.visible = true
			if spr.sprite_frames:
				spr.play(spr.animation)
	)
	notifier.screen_exited.connect(func() -> void:
		if is_instance_valid(spr):
			spr.stop()
			spr.visible = false
	)
	spr.add_child(notifier)
