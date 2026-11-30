extends Area2D

@export var dano: float = 15.0
@export var gravedad: float = 0.0
@export var tiempo_vida: float = 3.2
@export var rotar_con_velocidad: bool = false
@export var texto_impacto: String = "ZAP!"
@export var color_impacto: Color = Color(0.45, 1.0, 0.72, 1.0)
@export var escala_impacto: float = 1.15

var velocidad: Vector2 = Vector2.ZERO
var _vivo: bool = true

func configurar(nueva_velocidad: Vector2, nuevo_dano: float) -> void:
	velocidad = nueva_velocidad
	dano = nuevo_dano

func _ready() -> void:
	body_entered.connect(_on_body_entered)
	var timer: SceneTreeTimer = get_tree().create_timer(tiempo_vida)
	timer.timeout.connect(_destruir)

func _physics_process(delta: float) -> void:
	if not _vivo:
		return
	if gravedad > 0.0:
		velocidad.y += gravedad * delta
	global_position += velocidad * delta
	if rotar_con_velocidad and velocidad != Vector2.ZERO:
		rotation = velocidad.angle()

func _on_body_entered(body: Node2D) -> void:
	if not _vivo:
		return
	if body.is_in_group("jugadores"):
		EfectoImpacto.lanzar(self, global_position, texto_impacto, color_impacto, escala_impacto)
		if body.has_method("recibir_danio"):
			body.recibir_danio(dano, global_position)
		_destruir()
	elif body is StaticBody2D or body is TileMap or body is TileMapLayer:
		EfectoImpacto.lanzar(self, global_position, texto_impacto, color_impacto, escala_impacto * 0.85)
		_destruir()

func _destruir() -> void:
	if not _vivo:
		return
	_vivo = false
	set_deferred("monitoring", false)
	queue_free()
