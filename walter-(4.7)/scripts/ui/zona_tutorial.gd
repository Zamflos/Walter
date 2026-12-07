extends Area2D

# Zona interactiva de tutorial: al pasar Walter muestra la pantalla semi-transparente
# con el icono visual del botón correspondiente. También se puede volver a leer con E.

enum TipoTutorial {
	ATAQUE,
	PARRY,
	DASH,
	SALTO,
	SALTO_DOBLE,
	GANCHO,
	CURAR,
	RECUPERAR_TANQUE,
}

const ESCENA_PANTALLA: PackedScene = preload("res://scenes/ui/PantallaTutorial.tscn")

const ICONO_ATAQUE: Texture2D = preload("res://assets/sprites/ui/tutorial/icono_ataque.png")
const ICONO_PARRY: Texture2D = preload("res://assets/sprites/ui/tutorial/icono_parry.png")
const ICONO_DASH: Texture2D = preload("res://assets/sprites/ui/tutorial/icono_dash.png")
const ICONO_SALTO: Texture2D = preload("res://assets/sprites/ui/tutorial/icono_salto.png")
const ICONO_SALTO_DOBLE: Texture2D = preload("res://assets/sprites/ui/tutorial/icono_salto_doble.png")
const ICONO_GANCHO: Texture2D = preload("res://assets/sprites/ui/tutorial/icono_gancho.png")
const ICONO_CURAR: Texture2D = preload("res://assets/sprites/ui/tutorial/icono_curar.png")
const ICONO_TANQUE: Texture2D = preload("res://assets/sprites/ui/tutorial/icono_tanque.png")

@export var tipo: TipoTutorial = TipoTutorial.ATAQUE
@export var solo_una_vez: bool = true

@onready var visibilidad: VisibleOnScreenNotifier2D = get_node_or_null("VisibleOnScreenNotifier2D")

var _mostrado: bool = false
var _jugador_adentro: bool = false
var _tiempo: float = 0.0
var _en_pantalla: bool = true
var _acum_redibujo: float = 0.0

func _ready() -> void:
	add_to_group("zonas_tutorial")
	collision_layer = 0
	collision_mask = 1
	monitoring = true
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	if visibilidad:
		visibilidad.screen_entered.connect(_al_entrar_pantalla)
		visibilidad.screen_exited.connect(_al_salir_pantalla)
		if not visibilidad.is_on_screen():
			_al_salir_pantalla()
	sincronizar_estado_guardado()

func _clave_evento() -> String:
	return "tutorial_visto_%d" % int(tipo)

func sincronizar_estado_guardado() -> void:
	var ya_visto: bool = _mostrado
	if not ya_visto and SaveManager != null and SaveManager.has_method("evento_completado"):
		ya_visto = SaveManager.evento_completado(_clave_evento())
	if ya_visto:
		_desactivar_para_siempre()

func _desactivar_para_siempre() -> void:
	_mostrado = true
	_jugador_adentro = false
	_en_pantalla = false
	set_deferred("monitoring", false)
	set_deferred("monitorable", false)
	set_process(false)
	visible = false

func _al_entrar_pantalla() -> void:
	if _mostrado:
		return
	_en_pantalla = true
	set_process(true)
	queue_redraw()

func _al_salir_pantalla() -> void:
	_en_pantalla = false
	set_process(false)

func _process(delta: float) -> void:
	if _mostrado:
		set_process(false)
		return
	_tiempo += delta
	_acum_redibujo += delta
	# 30 Hz es fluido para la baliza flotante y ahorra la mitad de redibujos en móvil
	if _acum_redibujo >= 0.033:
		_acum_redibujo = 0.0
		queue_redraw()

func _draw() -> void:
	# Baliza abisal sutil en el escenario para identificar cada estación del tutorial
	var pulso: float = 0.78 + 0.22 * sin(_tiempo * 3.0)
	var col_base: Color = Color(0.32, 0.96, 0.85, 0.75) if not _mostrado else Color(0.35, 0.65, 0.62, 0.32)
	var y_flote: float = -135.0 + sin(_tiempo * 2.4) * 14.0

	# Halo en el suelo
	draw_circle(Vector2(0.0, -8.0), 74.0 * pulso, Color(col_base.r, col_base.g, col_base.b, col_base.a * 0.22))
	draw_line(Vector2(-48.0, 0.0), Vector2(48.0, 0.0), col_base, 6.0, true)

	# Cristal romboidal flotante
	var rombo := PackedVector2Array([
		Vector2(0.0, y_flote - 42.0),
		Vector2(28.0, y_flote),
		Vector2(0.0, y_flote + 42.0),
		Vector2(-28.0, y_flote),
	])
	draw_colored_polygon(rombo, Color(col_base.r, col_base.g, col_base.b, col_base.a * 0.45))
	var borde := PackedVector2Array([rombo[0], rombo[1], rombo[2], rombo[3], rombo[0]])
	draw_polyline(borde, col_base, 5.0, true)

	# Signo "?" / "!" luminoso en el centro del cristal
	draw_circle(Vector2(0.0, y_flote - 8.0), 6.0, Color(0.95, 1.0, 0.98, col_base.a))
	draw_circle(Vector2(0.0, y_flote + 14.0), 4.5, Color(0.95, 1.0, 0.98, col_base.a))

func _on_body_entered(body: Node2D) -> void:
	if _mostrado or not body.is_in_group("jugadores"):
		return
	if SaveManager != null and SaveManager.has_method("evento_completado") and SaveManager.evento_completado(_clave_evento()):
		_desactivar_para_siempre()
		return
	_desactivar_para_siempre()
	if SaveManager != null and SaveManager.has_method("marcar_evento"):
		SaveManager.marcar_evento(_clave_evento(), true)
	_abrir_tutorial()

func _on_body_exited(body: Node2D) -> void:
	if body.is_in_group("jugadores"):
		_jugador_adentro = false

func _abrir_tutorial() -> void:
	var pantalla: CanvasLayer = get_tree().get_first_node_in_group("pantalla_tutorial") as CanvasLayer
	if pantalla == null:
		pantalla = ESCENA_PANTALLA.instantiate() as CanvasLayer
		var destino: Node = get_tree().current_scene if get_tree().current_scene != null else get_tree().root
		destino.add_child(pantalla)
	if pantalla and pantalla.has_method("mostrar"):
		pantalla.mostrar(_obtener_datos_tutorial())

func _obtener_datos_tutorial() -> Dictionary:
	match tipo:
		TipoTutorial.ATAQUE:
			return {
				"categoria": "TUTORIAL — COMBATE",
				"titulo": "ATAQUE Y ATAQUE CARGADO",
				"tecla": "CLIC IZQ (NORMAL)  ·  MANTÉN 2s (CARGADO)",
				"tecla_tactil": "TOCA ATACAR  ·  MANTÉN 2s (CARGADO)",
				"descripcion": "• Ataque normal: Usa Clic Izquierdo (en 8 direcciones con WASD) para golpear y llenar tu barra de Bilis.\n\n• Ataque cargado: Mantén Clic Izquierdo durante 2 segundos hasta ver los tres signos rojos (!!!) sobre Walter y suelta para infligir 2.5× de daño y romper de un solo golpe la barrera del jefe.",
				"descripcion_tactil": "• Ataque normal: Toca ATACAR en la dirección del stick para golpear y llenar tu barra de Bilis.\n\n• Ataque cargado: Mantén ATACAR durante 2 segundos hasta ver los tres signos rojos (!!!) sobre Walter y suelta para infligir 2.5× de daño y romper de un solo golpe la barrera del jefe.",
				"icono": ICONO_ATAQUE,
				"acento": Color(0.32, 0.96, 0.85, 1.0),
				"ancho_tarjeta": 700.0,
			}
		TipoTutorial.PARRY:
			return {
				"categoria": "TUTORIAL — COMBATE",
				"titulo": "PARRY Y BLOQUEO",
				"tecla": "CLIC DERECHO  o  C",
				"tecla_tactil": "BOTÓN PARRY",
				"descripcion": "Usa Clic Derecho o C justo antes de un golpe o proyectil para hacer un Parry perfecto: anula el daño, gana Bilis y devuelve los disparos de las torretas.",
				"descripcion_tactil": "Toca PARRY justo antes de un impacto para anular el daño y devolver proyectiles enemigos.",
				"icono": ICONO_PARRY,
				"acento": Color(1.0, 0.86, 0.28, 1.0),
			}
		TipoTutorial.DASH:
			return {
				"categoria": "TUTORIAL — MOVIMIENTO",
				"titulo": "DASH SUBMARINO",
				"tecla": "SHIFT IZQ  +  W A S D",
				"tecla_tactil": "BOTÓN DASH",
				"descripcion": "Pulsa Shift Izquierdo junto con WASD para impulsarte rápidamente en 8 direcciones. El Dash atraviesa y destruye proyectiles enemigos.",
				"descripcion_tactil": "Toca DASH mientras apuntas con el stick para impulsarte en 8 direcciones y destruir proyectiles.",
				"icono": ICONO_DASH,
				"acento": Color(0.32, 0.92, 1.0, 1.0),
			}
		TipoTutorial.SALTO:
			return {
				"categoria": "TUTORIAL — MOVIMIENTO",
				"titulo": "SALTO",
				"tecla": "ESPACIO  (o  W)",
				"tecla_tactil": "BOTÓN SALTAR",
				"descripcion": "Pulsa Espacio para saltar sobre obstáculos y plataformas. Mantenlo presionado para saltar más alto o suéltalo antes para un salto corto.",
				"descripcion_tactil": "Toca SALTAR para impulsarte en el agua. Mantenlo para alcanzar mayor altura.",
				"icono": ICONO_SALTO,
				"acento": Color(0.4, 0.88, 1.0, 1.0),
			}
		TipoTutorial.SALTO_DOBLE:
			return {
				"categoria": "TUTORIAL — MOVIMIENTO",
				"titulo": "SALTO DOBLE",
				"tecla": "ESPACIO  ×2  (EN EL AIRE)",
				"tecla_tactil": "SALTAR  ×2",
				"descripcion": "Vuelve a pulsar Espacio mientras estás en el aire para realizar un Salto Doble y alcanzar plataformas elevadas. También se recarga al tocar paredes.",
				"descripcion_tactil": "Toca SALTAR una segunda vez en el aire para alcanzar plataformas altas.",
				"icono": ICONO_SALTO_DOBLE,
				"acento": Color(0.38, 0.98, 0.84, 1.0),
			}
		TipoTutorial.GANCHO:
			return {
				"categoria": "TUTORIAL — MOVIMIENTO",
				"titulo": "GANCHO TENTÁCULO",
				"tecla": "Q   (APUNTA CON EL RATÓN)",
				"tecla_tactil": "STICK APUNTAR ARPÓN / GANCHO",
				"descripcion": "Apunta con el ratón hacia techos o paredes y pulsa Q para lanzar el gancho. Mantén Q presionado para columpiarte y ganar impulso.",
				"descripcion_tactil": "Apunta con el stick del arpón hacia una pared o techo para engancharte y columpiarte.",
				"icono": ICONO_GANCHO,
				"acento": Color(0.96, 0.82, 0.34, 1.0),
			}
		TipoTutorial.CURAR:
			return {
				"categoria": "TUTORIAL — SUPERVIVENCIA",
				"titulo": "CURAR VIDA",
				"tecla": "PULSA   F",
				"tecla_tactil": "TOCA   CURAR",
				"descripcion": "Cuando tu barra de salud (Tubo) haya bajado, pulsa F para gastar Bilis amarilla y recuperar vida al instante.",
				"descripcion_tactil": "Cuando pierdas salud, toca CURAR para gastar Bilis y recuperar vida al instante.",
				"icono": ICONO_CURAR,
				"acento": Color(0.36, 0.96, 0.52, 1.0),
			}
		TipoTutorial.RECUPERAR_TANQUE:
			return {
				"categoria": "TUTORIAL — SUPERVIVENCIA",
				"titulo": "RECUPERAR TANQUE",
				"tecla": "MANTÉN   F   (2 SEGUNDOS)",
				"tecla_tactil": "MANTÉN   CURAR   (2 SEG)",
				"descripcion": "Cuando tengas la vida completa y te falte algún tanque de oxígeno, mantén presionada la tecla F durante 2 segundos para gastar Bilis y restaurar un tanque.",
				"descripcion_tactil": "Con la vida completa, mantén presionado CURAR durante 2 segundos para restaurar un tanque de oxígeno.",
				"icono": ICONO_TANQUE,
				"acento": Color(0.38, 1.0, 0.72, 1.0),
			}
	return {}
