extends Control

# Pantalla de inicio (Splash) de "La Bilis Negra":
# Presenta el logo oficial con animación submarina suave y transiciona al menú principal.

const RUTA_MENU_PRINCIPAL := "res://scenes/menus/Main_menu.tscn"
const DURACION_AUTO := 3.6
const TIEMPO_MINIMO_SALTO := 0.55

@onready var fondo: TextureRect = $Fondo
@onready var velo_oscuro: ColorRect = $VeloOscuro
@onready var contenedor_centro: VBoxContainer = $Centro/Contenedor
@onready var logo: TextureRect = $Centro/Contenedor/Logo
@onready var lbl_lema: Label = $Centro/Contenedor/LblLema
@onready var lbl_continuar: Label = $LblContinuar
@onready var telon_fade: ColorRect = $TelonFade

var _tiempo: float = 0.0
var _saliendo: bool = false
var _burbujas: Array[Dictionary] = []
var _acum_redraw: float = 0.0

func _ready() -> void:
	SaveManager._contando_tiempo = false
	AudioManager.reproducir_musica_exploracion()
	_inicializar_burbujas()

	if logo:
		logo.modulate.a = 0.0
		logo.scale = Vector2(0.88, 0.88)
	if lbl_lema:
		lbl_lema.modulate.a = 0.0
	if lbl_continuar:
		lbl_continuar.modulate.a = 0.0
	if telon_fade:
		telon_fade.color = Color(0.01, 0.03, 0.04, 1.0)

	call_deferred("_iniciar_animacion_entrada")

func _iniciar_animacion_entrada() -> void:
	if not is_inside_tree():
		return
	if logo:
		logo.pivot_offset = logo.size * 0.5
	var tw: Tween = create_tween()
	tw.set_parallel(true)
	if telon_fade:
		tw.tween_property(telon_fade, "color:a", 0.0, 0.65).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	if logo:
		tw.tween_property(logo, "modulate:a", 1.0, 0.95).set_delay(0.18).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		tw.tween_property(logo, "scale", Vector2.ONE, 1.05).set_delay(0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if lbl_lema:
		tw.tween_property(lbl_lema, "modulate:a", 0.95, 0.7).set_delay(0.65).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	if lbl_continuar:
		tw.tween_property(lbl_continuar, "modulate:a", 0.85, 0.6).set_delay(1.05).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)

func _inicializar_burbujas() -> void:
	_burbujas.clear()
	if Settings != null and not Settings.particulas_activas:
		return
	var cant: int = 12 if (Settings != null and Settings.es_dispositivo_movil()) else 20
	for i: int in cant:
		_burbujas.append({
			"x": randf(),
			"y": randf(),
			"r": randf_range(2.2, 6.2),
			"vel": randf_range(0.035, 0.095),
			"fase": randf_range(0.0, TAU),
		})

func _process(delta: float) -> void:
	_tiempo += delta

	# Pulso suave en la indicación inferior y flotación sutil del logo
	if logo and not _saliendo and _tiempo > 1.2:
		logo.position.y = sin((_tiempo - 1.2) * 2.1) * 4.5
	if lbl_continuar and not _saliendo and _tiempo > 1.3:
		lbl_continuar.modulate.a = 0.55 + 0.35 * sin(_tiempo * 3.4)

	if not _burbujas.is_empty():
		for b: Dictionary in _burbujas:
			b["y"] = float(b["y"]) - float(b["vel"]) * delta
			if float(b["y"]) < -0.05:
				b["y"] = 1.05
				b["x"] = randf()
		_acum_redraw += delta
		if _acum_redraw >= 0.033:
			_acum_redraw = 0.0
			queue_redraw()

	if not _saliendo and _tiempo >= DURACION_AUTO:
		_ir_al_menu()

func _draw() -> void:
	if _burbujas.is_empty():
		return
	var sz: Vector2 = size
	for b: Dictionary in _burbujas:
		var bx: float = (float(b["x"]) + sin(_tiempo * 1.8 + float(b["fase"])) * 0.008) * sz.x
		var by: float = float(b["y"]) * sz.y
		var r: float = float(b["r"])
		draw_circle(Vector2(bx, by), r, Color(0.58, 0.96, 0.9, 0.14))
		draw_arc(Vector2(bx, by), r, 0.0, TAU, 10, Color(0.75, 1.0, 0.96, 0.34), 1.3)

func _input(event: InputEvent) -> void:
	if _saliendo or _tiempo < TIEMPO_MINIMO_SALTO:
		return
	var saltar: bool = false
	if event is InputEventKey and event.pressed and not event.echo:
		saltar = true
	elif event is InputEventMouseButton and event.pressed:
		saltar = true
	elif event is InputEventScreenTouch and event.pressed:
		saltar = true
	elif event is InputEventJoypadButton and event.pressed:
		saltar = true

	if saltar:
		get_viewport().set_input_as_handled()
		AudioManager.reproducir_sfx("click_menu", -6.0, 0.06)
		_ir_al_menu()

func _ir_al_menu() -> void:
	if _saliendo:
		return
	_saliendo = true
	var tw: Tween = create_tween()
	if telon_fade:
		tw.tween_property(telon_fade, "color:a", 1.0, 0.38).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	await tw.finished
	if is_inside_tree():
		get_tree().change_scene_to_file(RUTA_MENU_PRINCIPAL)
