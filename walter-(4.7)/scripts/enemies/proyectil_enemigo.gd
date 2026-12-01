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
var reflejado: bool = false

func configurar(nueva_velocidad: Vector2, nuevo_dano: float) -> void:
	velocidad = nueva_velocidad
	dano = nuevo_dano

func _ready() -> void:
	add_to_group("proyectiles_enemigos")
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
	if reflejado:
		if body.is_in_group("enemigos") and body.has_method("recibir_danio"):
			EfectoImpacto.lanzar(self, global_position, "CRIT!", Color(1.0, 0.92, 0.28), escala_impacto * 1.25, Color(0.3, 0.98, 1.0))
			body.recibir_danio(dano * 1.8)
			if body.has_method("aplicar_knockback"):
				body.aplicar_knockback(velocidad.normalized() * 680.0)
			_destruir()
		elif body is StaticBody2D or body is TileMap or body is TileMapLayer:
			EfectoImpacto.lanzar(self, global_position, "POW!", Color(1.0, 0.9, 0.35), escala_impacto * 0.9)
			_destruir()
		return

	if body.is_in_group("jugadores"):
		if "esta_haciendo_dash" in body and body.esta_haciendo_dash:
			desintegrar_por_dash()
			return
		if body.has_method("esta_en_ventana_parry") and body.esta_en_ventana_parry():
			if body.has_method("ejecutar_parry_proyectil"):
				body.ejecutar_parry_proyectil(self)
			else:
				reflejar(-velocidad.normalized())
			return
		EfectoImpacto.lanzar(self, global_position, texto_impacto, color_impacto, escala_impacto)
		if body.has_method("recibir_danio"):
			body.recibir_danio(dano, global_position)
		_destruir()
	elif body is StaticBody2D or body is TileMap or body is TileMapLayer:
		EfectoImpacto.lanzar(self, global_position, texto_impacto, color_impacto, escala_impacto * 0.85)
		_destruir()

func desintegrar_por_dash() -> void:
	if not _vivo or reflejado:
		return
	EfectoImpacto.lanzar(self, global_position, "SHRED!", Color(0.3, 0.98, 1.0), escala_impacto * 1.1, Color(1.0, 1.0, 1.0))
	AudioManager.reproducir_sfx("dash", -7.0, 0.16)
	_destruir()

func reflejar(nueva_dir: Vector2) -> void:
	if not _vivo or reflejado:
		return
	reflejado = true
	if is_in_group("proyectiles_enemigos"):
		remove_from_group("proyectiles_enemigos")
	var rapidez: float = maxf(velocidad.length(), 720.0) * 1.6
	var dir_norm: Vector2 = nueva_dir.normalized() if nueva_dir.length_squared() > 0.001 else -velocidad.normalized()
	if dir_norm == Vector2.ZERO:
		dir_norm = Vector2.RIGHT
	velocidad = dir_norm * rapidez
	gravedad *= 0.25
	modulate = Color(1.3, 1.15, 0.45, 1.0)
	collision_layer = 4
	collision_mask = 2 | 8

func _destruir() -> void:
	if not _vivo:
		return
	_vivo = false
	set_deferred("monitoring", false)
	queue_free()
