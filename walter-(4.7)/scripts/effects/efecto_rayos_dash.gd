class_name EfectoRayosDash
extends Node2D

const ESCENA_PATH: String = "res://scenes/effects/EfectoRayosDash.tscn"
const ESCENA_PACKED: PackedScene = preload("res://scenes/effects/EfectoRayosDash.tscn")

static var _efecto_activo_movil: EfectoRayosDash = null

@export var color_glow: Color = Color(0.0, 0.78, 1.0, 0.36)
@export var color_rayo: Color = Color(0.32, 0.98, 1.0, 0.95)
@export var color_nucleo: Color = Color(0.96, 1.0, 1.0, 1.0)
@export var duracion_desvanecido: float = 0.18
@export var max_duracion_seguimiento: float = 0.36
@export var intervalo_chisporroteo: float = 0.032

var _objetivo: Node2D = null
var _direccion: Vector2 = Vector2.RIGHT
var _escala_fx: float = 1.0
var _siguiendo: bool = true
var _destino_local: Vector2 = Vector2.ZERO
var _tiempo_post_dash: float = 0.0
var _tiempo_total: float = 0.0
var _temporizador_recalc: float = 0.0
var _acum_redraw: float = 0.0
var _intervalo_redraw: float = 0.0
var _distancia_ultima_chispa: float = 0.0
var _es_movil_ligero: bool = false
var _es_ultra_ligero: bool = false

var _rayos_principales: Array[PackedVector2Array] = []
var _ramificaciones: Array[PackedVector2Array] = []
var _estallido_origen: PackedVector2Array = PackedVector2Array()
var _estallido_core: PackedVector2Array = PackedVector2Array()
var _chispas: Array[Dictionary] = []

static func lanzar(origen: Node2D, pos_inicio: Vector2, dir: Vector2) -> EfectoRayosDash:
	if not is_instance_valid(origen) or not origen.is_inside_tree():
		return null

	var es_ligero: bool = Settings != null and Settings.es_modo_rendimiento_movil()
	if es_ligero and is_instance_valid(_efecto_activo_movil):
		_efecto_activo_movil.queue_free()
		_efecto_activo_movil = null

	var fx: EfectoRayosDash = ESCENA_PACKED.instantiate() as EfectoRayosDash
	if fx == null:
		return null
	fx.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	fx._objetivo = origen
	fx._direccion = dir.normalized() if dir.length_squared() > 0.001 else Vector2.RIGHT
	fx._escala_fx = clampf(absf(origen.global_scale.x), 1.0, 2.6)
	var destino: Node = origen.get_tree().current_scene
	if destino == null:
		destino = origen.get_tree().root
	fx.position = pos_inicio
	destino.add_child(fx)
	fx.global_position = pos_inicio
	fx.reset_physics_interpolation()
	if es_ligero:
		_efecto_activo_movil = fx
	return fx

func _ready() -> void:
	z_index = 15
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_es_movil_ligero = Settings != null and Settings.es_modo_rendimiento_movil()
	_es_ultra_ligero = Settings != null and Settings.es_modo_ultra_ligero()

	if _es_ultra_ligero:
		intervalo_chisporroteo = 0.075
		_intervalo_redraw = 0.045 # ~22 Hz en gama baja
		duracion_desvanecido = 0.13
	elif _es_movil_ligero:
		intervalo_chisporroteo = 0.055
		_intervalo_redraw = 0.033 # ~30 Hz en móvil
		duracion_desvanecido = 0.15
	else:
		_intervalo_redraw = 0.0

	_generar_estallido_origen()
	_generar_chispas_en(Vector2.ZERO, 0 if _es_ultra_ligero else (4 if _es_movil_ligero else 10))
	_recalcular_rayos()
	queue_redraw()

func _exit_tree() -> void:
	if _efecto_activo_movil == self:
		_efecto_activo_movil = null

func detener_seguimiento(pos_final_global: Vector2 = Vector2.INF) -> void:
	if not _siguiendo:
		return
	var pos_objetivo: Vector2 = pos_final_global
	if pos_objetivo == Vector2.INF and is_instance_valid(_objetivo):
		pos_objetivo = _objetivo.global_position
	if pos_objetivo != Vector2.INF:
		var nuevo_destino: Vector2 = to_local(pos_objetivo)
		if nuevo_destino.length() <= 1900.0:
			_destino_local = nuevo_destino
	_siguiendo = false
	_generar_chispas_en(_destino_local, 0 if _es_ultra_ligero else (3 if _es_movil_ligero else 6))
	_recalcular_rayos()
	queue_redraw()

func _process(delta: float) -> void:
	_tiempo_total += delta

	if _siguiendo:
		var sigue_valido: bool = is_instance_valid(_objetivo) and _tiempo_total <= max_duracion_seguimiento
		if sigue_valido and "esta_haciendo_dash" in _objetivo and not _objetivo.esta_haciendo_dash:
			detener_seguimiento(_objetivo.global_position)
		elif sigue_valido:
			var nuevo_local: Vector2 = to_local(_objetivo.global_position)
			if nuevo_local.length() > 1900.0:
				queue_free()
				return
			_destino_local = nuevo_local
			if not _es_ultra_ligero:
				var paso_chispa: float = 190.0 if _es_movil_ligero else 95.0
				var dist_actual: float = _destino_local.length()
				if dist_actual - _distancia_ultima_chispa >= paso_chispa:
					_distancia_ultima_chispa = dist_actual
					_generar_chispas_en(_destino_local, 1 if _es_movil_ligero else 3)
		else:
			detener_seguimiento()
	else:
		_tiempo_post_dash += delta
		if _tiempo_post_dash >= duracion_desvanecido:
			queue_free()
			return

	_temporizador_recalc += delta
	if _temporizador_recalc >= intervalo_chisporroteo:
		_temporizador_recalc = 0.0
		_recalcular_rayos()

	if not _chispas.is_empty():
		var drag: float = minf(delta * 10.0, 1.0)
		for c: Dictionary in _chispas:
			c["vida"] = float(c["vida"]) + delta
			c["pos"] = (c["pos"] as Vector2) + (c["vel"] as Vector2) * delta
			c["vel"] = (c["vel"] as Vector2).lerp(Vector2.ZERO, drag)

	if _intervalo_redraw <= 0.0:
		queue_redraw()
	else:
		_acum_redraw += delta
		if _acum_redraw >= _intervalo_redraw:
			_acum_redraw = 0.0
			queue_redraw()

func _generar_estallido_origen() -> void:
	var picos: int = 5 if _es_ultra_ligero else (6 if _es_movil_ligero else 9)
	var total: int = picos * 2
	_estallido_origen.resize(total)
	_estallido_core.resize(total)
	for i: int in total:
		var ang: float = (TAU * float(i)) / float(total) + randf_range(-0.12, 0.12)
		var radio: float = (randf_range(105.0, 155.0) if i % 2 == 0 else randf_range(34.0, 54.0)) * _escala_fx
		var pt: Vector2 = Vector2.RIGHT.rotated(ang) * radio
		_estallido_origen[i] = pt
		_estallido_core[i] = pt * 0.55

func _generar_chispas_en(centro: Vector2, cantidad: int) -> void:
	if cantidad <= 0 or _es_ultra_ligero or (Settings != null and not Settings.particulas_activas):
		return
	var max_chispas: int = 8 if _es_movil_ligero else 28
	var dir_base: Vector2 = -_direccion
	for i: int in cantidad:
		if _chispas.size() >= max_chispas:
			break
		var ang: float = dir_base.angle() + randf_range(-1.55, 1.55)
		var vel: float = randf_range(90.0, 260.0) * (0.7 + 0.3 * _escala_fx)
		_chispas.append({
			"pos": centro + Vector2(randf_range(-28.0, 28.0), randf_range(-34.0, 34.0)) * _escala_fx,
			"vel": Vector2.RIGHT.rotated(ang) * vel,
			"largo": randf_range(18.0, 42.0) * _escala_fx,
			"grosor": randf_range(4.0, 8.5) * (0.75 + 0.25 * _escala_fx),
			"vida": 0.0,
			"vida_max": randf_range(0.11, 0.19),
			"blanca": i % 2 == 0
		})

func _recalcular_rayos() -> void:
	_rayos_principales.clear()
	_ramificaciones.clear()

	var fin: Vector2 = _destino_local
	if fin.length() < 30.0:
		fin = _direccion * (70.0 * _escala_fx)

	var largo: float = fin.length()
	var dir: Vector2 = fin / largo
	var perp: Vector2 = Vector2(-dir.y, dir.x)
	var max_segs: int = 5 if _es_ultra_ligero else (7 if _es_movil_ligero else 14)
	var segmentos: int = clampi(int(largo / (110.0 if _es_movil_ligero else 58.0)), 3, max_segs)
	var num_arcos: int = 1 if _es_ultra_ligero else (2 if _es_movil_ligero else 3)

	for indice_arco: int in num_arcos:
		var desplazamiento_base: float = (0.0 if indice_arco == 0 else (-38.0 if indice_arco == 1 else 38.0)) * _escala_fx
		var amplitud_zigzag: float = (48.0 if indice_arco == 0 else 40.0) * (0.7 + 0.3 * _escala_fx)
		var pts: PackedVector2Array = PackedVector2Array()
		pts.append(perp * (desplazamiento_base * 0.4))

		for s: int in range(1, segmentos):
			var t: float = float(s) / float(segmentos)
			var base: Vector2 = fin * t
			var offset_perp: float = desplazamiento_base + randf_range(-amplitud_zigzag, amplitud_zigzag)
			var punto: Vector2 = base + perp * offset_perp
			pts.append(punto)

			var prob_rama: float = 0.0 if _es_ultra_ligero else ((0.18 if indice_arco == 0 else 0.0) if _es_movil_ligero else (0.45 if indice_arco == 0 else 0.24))
			if prob_rama > 0.0 and randf() < prob_rama:
				var rama := PackedVector2Array()
				rama.append(punto)
				var lado_rama: float = -1.0 if randf() < 0.5 else 1.0
				var dir_rama: Vector2 = (dir * 0.55 + perp * lado_rama * randf_range(0.65, 1.15)).normalized()
				var p_medio: Vector2 = punto + dir_rama * randf_range(34.0, 68.0) * _escala_fx
				var p_final: Vector2 = p_medio + dir_rama.rotated(randf_range(-0.55, 0.55)) * randf_range(28.0, 62.0) * _escala_fx
				rama.append(p_medio)
				rama.append(p_final)
				_ramificaciones.append(rama)

		pts.append(fin + perp * (desplazamiento_base * 0.3))
		_rayos_principales.append(pts)

func _draw() -> void:
	var factor_fade: float = 1.0
	if not _siguiendo:
		var t_fade: float = clampf(_tiempo_post_dash / maxf(duracion_desvanecido, 0.001), 0.0, 1.0)
		factor_fade = 1.0 - pow(t_fade, 1.45)

	if factor_fade <= 0.01:
		return

	var usar_aa: bool = not _es_movil_ligero

	# 1. Destello eléctrico inicial escalado en GPU (cero copias de arreglos)
	if _tiempo_total < 0.16 and _estallido_origen.size() >= 6:
		var t_est: float = _tiempo_total / 0.16
		var esc: float = lerpf(0.45, 1.2, sqrt(t_est))
		var alpha_est: float = (1.0 - t_est) * 0.9 * factor_fade
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE * esc)
		draw_colored_polygon(_estallido_origen, Color(color_glow.r, color_glow.g, color_glow.b, alpha_est * 0.55))
		draw_colored_polygon(_estallido_core, Color(color_nucleo.r, color_nucleo.g, color_nucleo.b, alpha_est * 0.9))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	var col_glow_f := Color(color_glow.r, color_glow.g, color_glow.b, color_glow.a * factor_fade)
	var col_rayo_f := Color(color_rayo.r, color_rayo.g, color_rayo.b, color_rayo.a * factor_fade)
	var col_nuc_f := Color(color_nucleo.r, color_nucleo.g, color_nucleo.b, color_nucleo.a * factor_fade)

	var esc_grosor: float = 0.75 + 0.25 * _escala_fx
	for rama: PackedVector2Array in _ramificaciones:
		if rama.size() >= 2:
			if not _es_movil_ligero:
				draw_polyline(rama, col_glow_f, 18.0 * esc_grosor * factor_fade, usar_aa)
			draw_polyline(rama, col_rayo_f, 7.5 * esc_grosor * factor_fade, usar_aa)
			draw_polyline(rama, col_nuc_f, 3.0 * esc_grosor * factor_fade, usar_aa)

	for i: int in _rayos_principales.size():
		var pts: PackedVector2Array = _rayos_principales[i]
		if pts.size() < 2:
			continue
		var es_principal: bool = i == 0
		var w_glow: float = (34.0 if es_principal else 20.0) * esc_grosor * (0.45 + 0.55 * factor_fade)
		var w_rayo: float = (14.0 if es_principal else 8.5) * esc_grosor * (0.45 + 0.55 * factor_fade)
		var w_nuc: float = (5.5 if es_principal else 3.2) * esc_grosor * (0.45 + 0.55 * factor_fade)
		if not _es_ultra_ligero and (not _es_movil_ligero or es_principal):
			draw_polyline(pts, col_glow_f, w_glow, usar_aa)
		draw_polyline(pts, col_rayo_f, w_rayo, usar_aa)
		draw_polyline(pts, col_nuc_f, w_nuc, usar_aa)

	for c: Dictionary in _chispas:
		var vida: float = float(c["vida"])
		var vida_max: float = float(c["vida_max"])
		if vida >= vida_max:
			continue
		var tc: float = vida / maxf(vida_max, 0.001)
		var ac: float = (1.0 - tc) * factor_fade
		var pos: Vector2 = c["pos"]
		var vel: Vector2 = c["vel"]
		var dir_c: Vector2 = vel.normalized() if vel.length_squared() > 1.0 else _direccion
		var largo_c: float = float(c["largo"]) * (1.0 - tc * 0.65)
		var grosor_c: float = float(c["grosor"]) * (1.0 - tc * 0.55)
		var p_fin: Vector2 = pos - dir_c * largo_c
		var col_c: Color = color_nucleo if c["blanca"] else color_rayo
		if not _es_movil_ligero:
			draw_line(pos, p_fin, Color(color_glow.r, color_glow.g, color_glow.b, ac * 0.55), grosor_c * 2.1, usar_aa)
		draw_line(pos, p_fin, Color(col_c.r, col_c.g, col_c.b, ac), grosor_c, usar_aa)
