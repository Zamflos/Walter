extends Node2D

# Agrupa los cientos de sprites decorativos del mapa en chunks espaciales
# para ocultar automáticamente lo que está muy lejos de la cámara (sin pop-in).

@export var tamano_chunk: float = 6400.0
@export var radio_visible_x: float = 10800.0
@export var radio_visible_y: float = 7600.0
@export var intervalo_chequeo: float = 0.2

var _chunks: Array[Dictionary] = [] # { "nodo": Node2D, "centro": Vector2, "es_fondo": bool }
var _materiales_vaiven: Array[ShaderMaterial] = []
var _velocidades_base: Array[float] = []
var _jugador: Node2D = null
var _tiempo: float = 0.0
var _ocultar_fondo: bool = false

func _ready() -> void:
	_construir_chunks()
	if Settings:
		if not Settings.ajustes_cambiados.is_connected(_aplicar_calidad):
			Settings.ajustes_cambiados.connect(_aplicar_calidad)
		_aplicar_calidad()
	call_deferred("_actualizar_chunks")

func _construir_chunks() -> void:
	var capas: Array[Node] = get_children()
	for capa: Node in capas:
		if not (capa is Node2D):
			continue
		var capa_2d: Node2D = capa as Node2D
		var es_fondo: bool = (capa_2d.name == "Fondo")
		var hijos: Array[Node] = capa_2d.get_children()
		if hijos.is_empty():
			continue

		var mapa_chunks: Dictionary = {}
		for hijo: Node in hijos:
			if not (hijo is Sprite2D):
				continue
			var spr: Sprite2D = hijo as Sprite2D
			if spr.material is ShaderMaterial:
				var sm: ShaderMaterial = spr.material as ShaderMaterial
				if sm not in _materiales_vaiven:
					_materiales_vaiven.append(sm)
					var vel: Variant = sm.get_shader_parameter("velocidad")
					_velocidades_base.append(float(vel) if (vel is float or vel is int) else 1.35)

			var cx: int = int(floor(spr.position.x / tamano_chunk))
			var cy: int = int(floor(spr.position.y / tamano_chunk))
			var clave: Vector2i = Vector2i(cx, cy)
			if not mapa_chunks.has(clave):
				var contenedor := Node2D.new()
				contenedor.name = "Chunk_%d_%d" % [cx, cy]
				capa_2d.add_child(contenedor)
				var centro := Vector2((float(cx) + 0.5) * tamano_chunk, (float(cy) + 0.5) * tamano_chunk)
				mapa_chunks[clave] = contenedor
				_chunks.append({
					"nodo": contenedor,
					"centro": centro,
					"es_fondo": es_fondo,
				})
			spr.reparent(mapa_chunks[clave], true)

func _aplicar_calidad() -> void:
	var es_bajo: bool = Settings != null and Settings.calidad_grafica == Settings.Calidad.BAJO
	_ocultar_fondo = es_bajo
	for i: int in _materiales_vaiven.size():
		var sm: ShaderMaterial = _materiales_vaiven[i]
		if sm:
			sm.set_shader_parameter("velocidad", 0.0 if es_bajo else _velocidades_base[i])
	_actualizar_chunks()

func _process(delta: float) -> void:
	_tiempo += delta
	if _tiempo < intervalo_chequeo:
		return
	_tiempo = 0.0
	_actualizar_chunks()

func _actualizar_chunks() -> void:
	if not is_instance_valid(_jugador):
		_jugador = get_tree().get_first_node_in_group("jugadores") as Node2D
	if _jugador == null:
		return

	var pos_local: Vector2 = to_local(_jugador.global_position)
	for info: Dictionary in _chunks:
		var nodo: Node2D = info["nodo"] as Node2D
		if not is_instance_valid(nodo):
			continue
		if _ocultar_fondo and bool(info["es_fondo"]):
			nodo.visible = false
			continue
		var centro: Vector2 = info["centro"] as Vector2
		var visible_ahora: bool = absf(pos_local.x - centro.x) <= radio_visible_x \
				and absf(pos_local.y - centro.y) <= radio_visible_y
		if nodo.visible != visible_ahora:
			nodo.visible = visible_ahora
