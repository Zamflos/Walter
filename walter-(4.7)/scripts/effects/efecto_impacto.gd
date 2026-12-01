class_name EfectoImpacto
extends Node2D

const ESCENA_PATH: String = "res://scenes/effects/EfectoImpacto.tscn"

@export var texto: String = "PAW!"
@export var color_principal: Color = Color(1.0, 0.85, 0.22, 1.0)
@export var color_secundario: Color = Color(1.0, 0.32, 0.18, 1.0)
@export var escala_efecto: float = 1.0
@export var duracion: float = 0.42

var _tiempo: float = 0.0
var _rotacion_texto: float = 0.0
var _picos_estrella: PackedVector2Array = PackedVector2Array()
var _lineas_cineticas: Array[Dictionary] = []
var _particulas: Array[Dictionary] = []

static func lanzar(
	origen: Node,
	pos_global: Vector2,
	nuevo_texto: String = "PAW!",
	color_pri: Color = Color(1.0, 0.85, 0.22, 1.0),
	nueva_escala: float = 1.0,
	color_sec: Color = Color(1.0, 0.35, 0.18, 1.0)
) -> void:
	if not is_instance_valid(origen) or not origen.is_inside_tree():
		return
	var packed: PackedScene = load(ESCENA_PATH) as PackedScene
	if packed == null:
		return
	var fx: EfectoImpacto = packed.instantiate() as EfectoImpacto
	if fx == null:
		return
	fx.texto = nuevo_texto
	fx.color_principal = color_pri
	fx.color_secundario = color_sec
	fx.escala_efecto = nueva_escala
	var destino: Node = origen.get_tree().current_scene
	if destino == null:
		destino = origen.get_tree().root
	destino.add_child(fx)
	fx.global_position = pos_global

func _ready() -> void:
	z_index = 25
	_rotacion_texto = randf_range(-0.24, 0.24)
	_generar_estrella()
	_generar_lineas()
	_generar_particulas()

func _generar_estrella() -> void:
	var num_picos: int = 10
	var pts: PackedVector2Array = PackedVector2Array()
	for i: int in num_picos * 2:
		var ang: float = (TAU * float(i)) / float(num_picos * 2) + randf_range(-0.08, 0.08)
		var radio: float = randf_range(155.0, 225.0) if i % 2 == 0 else randf_range(58.0, 86.0)
		pts.append(Vector2.RIGHT.rotated(ang) * radio * escala_efecto)
	_picos_estrella = pts

func _generar_lineas() -> void:
	var cantidad: int = 10
	for i: int in cantidad:
		var ang: float = (TAU * float(i)) / float(cantidad) + randf_range(-0.18, 0.18)
		_lineas_cineticas.append({
			"dir": Vector2.RIGHT.rotated(ang),
			"inicio": randf_range(95.0, 145.0) * escala_efecto,
			"largo": randf_range(120.0, 230.0) * escala_efecto,
			"grosor": randf_range(10.0, 20.0) * escala_efecto,
			"oscuro": i % 2 == 0
		})

func _generar_particulas() -> void:
	if Settings and not Settings.particulas_activas:
		return
	var cantidad: int = 14 if (Settings == null or Settings.calidad_grafica >= Settings.Calidad.MEDIO) else 6
	for i: int in cantidad:
		var ang: float = randf_range(0.0, TAU)
		var vel: float = randf_range(420.0, 1180.0) * escala_efecto
		var col: Color
		match i % 3:
			0:
				col = color_principal
			1:
				col = color_secundario
			_:
				col = Color(0.08, 0.09, 0.1, 1.0)  # Tinta negra cómic
		_particulas.append({
			"pos": Vector2.ZERO,
			"vel": Vector2.RIGHT.rotated(ang) * vel,
			"tam": randf_range(16.0, 34.0) * escala_efecto,
			"rot": randf_range(0.0, TAU),
			"color": col,
			"es_diamante": i % 2 == 0
		})

func _process(delta: float) -> void:
	_tiempo += delta
	if _tiempo >= duracion:
		queue_free()
		return

	for p: Dictionary in _particulas:
		p["pos"] = (p["pos"] as Vector2) + (p["vel"] as Vector2) * delta
		p["vel"] = (p["vel"] as Vector2).lerp(Vector2.ZERO, minf(delta * 5.5, 1.0))

	queue_redraw()

func _draw() -> void:
	var t: float = clampf(_tiempo / duracion, 0.0, 1.0)
	var alpha: float = 1.0 - pow(t, 1.6)

	# 1. Estrella cómic central con borde grueso de tinta (solo primer 65% de duración)
	if t < 0.72 and _picos_estrella.size() >= 6:
		var t_est: float = t / 0.72
		var esc_est: float = lerpf(0.35, 1.28, sqrt(t_est))
		var alpha_est: float = 1.0 - pow(t_est, 1.8)
		var pts_scaled: PackedVector2Array = PackedVector2Array()
		for pt: Vector2 in _picos_estrella:
			pts_scaled.append(pt * esc_est)

		# Sombra/borde negro manga
		var pts_borde: PackedVector2Array = PackedVector2Array()
		for pt: Vector2 in pts_scaled:
			pts_borde.append(pt * 1.12)
		draw_colored_polygon(pts_borde, Color(0.05, 0.06, 0.07, 0.92 * alpha_est))
		draw_colored_polygon(pts_scaled, Color(color_principal.r, color_principal.g, color_principal.b, 0.92 * alpha_est))

		# Núcleo blanco de flash inicial
		if t_est < 0.45:
			var pts_core: PackedVector2Array = PackedVector2Array()
			for pt: Vector2 in pts_scaled:
				pts_core.append(pt * 0.55)
			draw_colored_polygon(pts_core, Color(1.0, 1.0, 1.0, (1.0 - t_est / 0.45) * 0.95))

	# 2. Líneas cinéticas radiales estilo JoJo / manga
	var avance_linea: float = lerpf(0.6, 1.55, t)
	for l: Dictionary in _lineas_cineticas:
		var dir: Vector2 = l["dir"]
		var p1: Vector2 = dir * float(l["inicio"]) * avance_linea
		var p2: Vector2 = p1 + dir * float(l["largo"]) * (1.0 - t * 0.45)
		var perp: Vector2 = Vector2(-dir.y, dir.x) * float(l["grosor"]) * (1.0 - t * 0.7)
		var tri: PackedVector2Array = PackedVector2Array([p1 - perp, p2, p1 + perp])
		var col_l: Color = Color(0.05, 0.06, 0.07, alpha * 0.9) if l["oscuro"] else Color(1.0, 0.97, 0.85, alpha * 0.85)
		draw_colored_polygon(tri, col_l)

	# 3. Partículas de tinta y chispas
	for p: Dictionary in _particulas:
		var pos: Vector2 = p["pos"]
		var tam: float = float(p["tam"]) * (1.0 - t * 0.75)
		var col_p: Color = p["color"]
		col_p.a *= alpha
		if p["es_diamante"]:
			var r: float = float(p["rot"])
			var d1: Vector2 = Vector2.RIGHT.rotated(r) * tam
			var d2: Vector2 = Vector2.DOWN.rotated(r) * (tam * 0.55)
			var rombo: PackedVector2Array = PackedVector2Array([pos + d1, pos + d2, pos - d1, pos - d2])
			draw_colored_polygon(rombo, col_p)
		else:
			draw_circle(pos, tam * 0.55, Color(0.04, 0.05, 0.06, alpha * 0.85))
			draw_circle(pos, tam * 0.4, col_p)

	# 4. Onomatopeya cómic ("PAW!", "BAM!", etc.) con rebote y borde negro grueso
	if not texto.is_empty():
		var fuente: Font = ThemeDB.fallback_font
		if fuente != null:
			var rebote: float = 1.0 + 0.42 * sin(minf(t * 3.2, 1.0) * PI)
			var pos_txt := Vector2(0.0, -110.0 * escala_efecto - t * 140.0 * escala_efecto)
			var font_sz: int = int(round(115.0 * escala_efecto * rebote))
			var ancho_txt: Vector2 = fuente.get_string_size(texto, HORIZONTAL_ALIGNMENT_LEFT, -1, font_sz)
			var origen_txt := Vector2(-ancho_txt.x * 0.5, ancho_txt.y * 0.25)

			draw_set_transform(pos_txt, _rotacion_texto, Vector2.ONE)
			# Sombra desplazada dura estilo cómic
			draw_string(fuente, origen_txt + Vector2(10.0, 12.0) * escala_efecto, texto, HORIZONTAL_ALIGNMENT_LEFT, -1, font_sz, Color(0.03, 0.03, 0.04, 0.9 * alpha))
			# Contorno grueso de tinta negra
			draw_string_outline(fuente, origen_txt, texto, HORIZONTAL_ALIGNMENT_LEFT, -1, font_sz, int(24.0 * escala_efecto), Color(0.04, 0.05, 0.06, alpha))
			# Relleno vibrante
			var col_txt: Color = Color(color_principal.r, color_principal.g, color_principal.b, alpha)
			draw_string(fuente, origen_txt, texto, HORIZONTAL_ALIGNMENT_LEFT, -1, font_sz, col_txt)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
