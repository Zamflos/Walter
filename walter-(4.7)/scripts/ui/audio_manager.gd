extends Node

# Autoload: gestiona música (OST) y efectos de sonido (SFX) en todo el juego.

const MUSICA_EXPLORACION: AudioStream = preload("res://assets/audio/ost/The_Weight_of_the_Sea.mp3")
const MUSICA_JEFE: AudioStream = preload("res://assets/audio/ost/Tide_of_Cold_Iron.mp3")

const SONIDOS: Dictionary = {
	"click_menu": preload("res://assets/audio/sfx/click_soundmenu.mp3"),
	"ataque_jugador": preload("res://assets/audio/sfx/Attacking_Claws.mp3"),
	"gancho": preload("res://assets/audio/sfx/Harpon_Sound.mp3"),
	"dash": preload("res://assets/audio/sfx/Dashes_Effects.mp3"),
	"pasos": preload("res://assets/audio/sfx/Steps.mp3"),
	"pasos_arena": preload("res://assets/audio/sfx/Walking on Sand Sound Effect 100% Royalty Free No Copyright.mp3"),
	"danio_jugador": preload("res://assets/audio/sfx/Player_Damage_Sound.mp3"),
	"curar": preload("res://assets/audio/sfx/Health _Sound_Effects.mp3"),
	"vida_baja": preload("res://assets/audio/sfx/Low_HP_sound.mp3"),
	"respiracion": preload("res://assets/audio/sfx/Respiracion.mp3"),
	"danio_enemigo": preload("res://assets/audio/sfx/Damage_Sound_Effects.mp3"),
	"jefe_1": preload("res://assets/audio/sfx/Boss_Sound.mp3"),
	"jefe_2": preload("res://assets/audio/sfx/Boss_Sound_2.mp3"),
}

const POOL_SFX_SIZE: int = 12

var _musica_player: AudioStreamPlayer
var _sfx_pool: Array[AudioStreamPlayer] = []
var _sfx_indice: int = 0
var _musica_actual: AudioStream = null
var _tween_musica: Tween = null

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_asegurar_buses()

	_musica_player = AudioStreamPlayer.new()
	_musica_player.bus = &"Music"
	_musica_player.volume_db = -6.0
	_musica_player.finished.connect(_on_musica_terminada)
	add_child(_musica_player)

	for i: int in POOL_SFX_SIZE:
		var p := AudioStreamPlayer.new()
		p.bus = &"SFX"
		add_child(p)
		_sfx_pool.append(p)

	# Conectar automáticamente todos los botones de la UI al sonido de clic
	get_tree().node_added.connect(_on_node_added)
	_conectar_botones_recursivo(get_tree().root)

	reproducir_musica_exploracion()

func _asegurar_buses() -> void:
	if AudioServer.get_bus_index("Music") == -1:
		AudioServer.add_bus()
		AudioServer.set_bus_name(AudioServer.bus_count - 1, "Music")
	if AudioServer.get_bus_index("SFX") == -1:
		AudioServer.add_bus()
		AudioServer.set_bus_name(AudioServer.bus_count - 1, "SFX")

func _on_node_added(nodo: Node) -> void:
	if nodo is BaseButton:
		_conectar_boton(nodo as BaseButton)

func _conectar_botones_recursivo(raiz: Node) -> void:
	if raiz is BaseButton:
		_conectar_boton(raiz as BaseButton)
	for hijo: Node in raiz.get_children():
		_conectar_botones_recursivo(hijo)

func _conectar_boton(boton: BaseButton) -> void:
	if not boton.pressed.is_connected(_on_boton_presionado):
		boton.pressed.connect(_on_boton_presionado)

func _on_boton_presionado() -> void:
	reproducir_sfx("click_menu", -2.0, 0.04)

func reproducir_musica_exploracion() -> void:
	reproducir_musica(MUSICA_EXPLORACION, -6.0)

func reproducir_musica_jefe() -> void:
	reproducir_musica(MUSICA_JEFE, -4.0)

func reproducir_musica(stream: AudioStream, volumen_db: float = -6.0) -> void:
	if stream == null:
		return
	if _musica_actual == stream and _musica_player.playing:
		return

	_musica_actual = stream
	if stream is AudioStreamMP3:
		(stream as AudioStreamMP3).loop = true

	if _tween_musica and _tween_musica.is_running():
		_tween_musica.kill()

	if _musica_player.playing:
		_tween_musica = create_tween()
		_tween_musica.tween_property(_musica_player, "volume_db", -40.0, 0.45)
		_tween_musica.tween_callback(func() -> void:
			_musica_player.stream = stream
			_musica_player.play()
		)
		_tween_musica.tween_property(_musica_player, "volume_db", volumen_db, 0.55)
	else:
		_musica_player.stream = stream
		_musica_player.volume_db = volumen_db
		_musica_player.play()

func _on_musica_terminada() -> void:
	if _musica_actual != null:
		_musica_player.play()

func reproducir_sfx(nombre: String, volumen_db: float = 0.0, variacion_pitch: float = 0.06, desde_seg: float = 0.0) -> void:
	var stream: AudioStream = SONIDOS.get(nombre, null)
	if stream == null or _sfx_pool.is_empty():
		return

	var player: AudioStreamPlayer = _sfx_pool[_sfx_indice]
	_sfx_indice = (_sfx_indice + 1) % _sfx_pool.size()

	player.stream = stream
	player.volume_db = volumen_db
	if variacion_pitch > 0.0:
		player.pitch_scale = randf_range(1.0 - variacion_pitch, 1.0 + variacion_pitch)
	else:
		player.pitch_scale = 1.0
	player.play(desde_seg)
