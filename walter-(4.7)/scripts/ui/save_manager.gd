extends Node

# Autoload: gestiona 3 ranuras exclusivas e independientes de guardado.
# Cada ranura guarda el estado del jugador, escena, enemigos derrotados (sin respawn),
# salud de enemigos vivos, eventos completados y tiempo jugado sin mezclar progreso entre ranuras.

const NUM_RANURAS: int = 3
const SAVE_PATH := "user://save_slot_1.cfg" # Compatibilidad con referencias directas (ranura 1)
const LEGACY_SAVE_PATH := "user://save.cfg"
const ESCENA_PANTALLA_CARGA := "res://scenes/menus/PantallaCarga.tscn"
const INTERVALO_AUTOGUARDADO: float = 120.0

signal autoguardado_realizado(ranura: int)
signal evento_actualizado(id_evento: String, valor: Variant)
signal estado_cargado()

var ranura_actual: int = 1
var enemigos_derrotados: Dictionary = {} # { scene_path: Array[String] de NodePaths relativos }
var eventos_completados: Dictionary = {} # { id_evento: Variant }
var jefe_derrotado_actual: bool = false
var tiempo_jugado: float = 0.0
var _contando_tiempo: bool = false

var autoguardado_activo: bool = true
var _tiempo_desde_autoguardado: float = 0.0
var _autoguardado_pendiente: float = -1.0
var escena_pendiente_carga: String = "res://scenes/levels/NivelBase.tscn"

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	_migrar_guardado_legacy_si_aplica()

func _process(delta: float) -> void:
	if not _contando_tiempo:
		return
	tiempo_jugado += delta
	if not autoguardado_activo:
		return

	# Autoguardado diferido tras matar enemigo o completar evento (debounce para no saturar disco)
	if _autoguardado_pendiente >= 0.0:
		_autoguardado_pendiente -= delta
		if _autoguardado_pendiente <= 0.0:
			_autoguardado_pendiente = -1.0
			intentar_autoguardado(true)

	# Autoguardado periódico seguro (solo cuando el jugador está apoyado en el suelo)
	_tiempo_desde_autoguardado += delta
	if _tiempo_desde_autoguardado >= INTERVALO_AUTOGUARDADO:
		if intentar_autoguardado(false):
			_tiempo_desde_autoguardado = 0.0

func _notification(what: int) -> void:
	# En móvil o al cerrar ventana: guarda automáticamente si hay partida activa y jugador vivo
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_WM_CLOSE_REQUEST:
		if _contando_tiempo and autoguardado_activo:
			intentar_autoguardado(true)

func programar_autoguardado(retraso: float = 0.45) -> void:
	if not autoguardado_activo or not _contando_tiempo:
		return
	if _autoguardado_pendiente < 0.0 or retraso < _autoguardado_pendiente:
		_autoguardado_pendiente = retraso

func intentar_autoguardado(permitir_en_aire: bool = false) -> bool:
	if not autoguardado_activo or not _contando_tiempo:
		return false
	var arbol: SceneTree = get_tree()
	if arbol == null:
		return false
	var jugador: Node = arbol.get_first_node_in_group("jugadores")
	if not is_instance_valid(jugador):
		return false
	if "muerto" in jugador and jugador.muerto:
		return false
	if not permitir_en_aire and jugador is CharacterBody2D:
		if not (jugador as CharacterBody2D).is_on_floor():
			return false
	var ok: bool = guardar(jugador, ranura_actual)
	if ok:
		_tiempo_desde_autoguardado = 0.0
		autoguardado_realizado.emit(ranura_actual)
	return ok

func cambiar_escena_con_carga(ruta_escena: String) -> void:
	if ruta_escena.is_empty():
		ruta_escena = "res://scenes/levels/NivelBase.tscn"
	escena_pendiente_carga = ruta_escena
	get_tree().paused = false
	if ResourceLoader.exists(ESCENA_PANTALLA_CARGA):
		get_tree().change_scene_to_file(ESCENA_PANTALLA_CARGA)
	else:
		get_tree().change_scene_to_file(ruta_escena)

func _migrar_guardado_legacy_si_aplica() -> void:
	# Si existía un save.cfg viejo y la ranura 1 está vacía, migrarlo una sola vez a ranura 1
	if FileAccess.file_exists(LEGACY_SAVE_PATH) and not FileAccess.file_exists(ruta_ranura(1)):
		var bytes: PackedByteArray = FileAccess.get_file_as_bytes(LEGACY_SAVE_PATH)
		if not bytes.is_empty():
			var f: FileAccess = FileAccess.open(ruta_ranura(1), FileAccess.WRITE)
			if f:
				f.store_buffer(bytes)

func ruta_ranura(ranura: int) -> String:
	var r: int = clampi(ranura, 1, NUM_RANURAS)
	return "user://save_slot_%d.cfg" % r

func existe_partida(ranura: int = -1) -> bool:
	if ranura > 0:
		return FileAccess.file_exists(ruta_ranura(ranura))
	for i: int in range(1, NUM_RANURAS + 1):
		if FileAccess.file_exists(ruta_ranura(i)):
			return true
	return false

func existe_alguna_partida() -> bool:
	return existe_partida(-1)

func limpiar_estado_memoria() -> void:
	enemigos_derrotados.clear()
	eventos_completados.clear()
	jefe_derrotado_actual = false
	tiempo_jugado = 0.0
	_tiempo_desde_autoguardado = 0.0
	_autoguardado_pendiente = -1.0

func iniciar_nueva_partida(ranura: int = 1) -> void:
	ranura_actual = clampi(ranura, 1, NUM_RANURAS)
	limpiar_estado_memoria()
	_contando_tiempo = true
	if has_meta("cargar_al_iniciar"):
		remove_meta("cargar_al_iniciar")
	if has_meta("ranura_a_cargar"):
		remove_meta("ranura_a_cargar")
	if has_meta("saltar_tutorial_al_iniciar"):
		remove_meta("saltar_tutorial_al_iniciar")

func marcar_tutorial_saltado() -> void:
	for i: int in 8:
		eventos_completados["tutorial_visto_%d" % i] = true
	eventos_completados["tutorial_saltado"] = true
	set_meta("saltar_tutorial_al_iniciar", true)

func preparar_carga_ranura(ranura: int) -> bool:
	var r: int = clampi(ranura, 1, NUM_RANURAS)
	if not existe_partida(r):
		return false
	ranura_actual = r
	set_meta("cargar_al_iniciar", true)
	set_meta("ranura_a_cargar", r)
	return true

func obtener_escena_ranura(ranura: int) -> String:
	var info: Dictionary = obtener_info_ranura(ranura)
	var ruta: String = str(info.get("scene_path", ""))
	if ruta.is_empty() or not ResourceLoader.exists(ruta):
		return "res://scenes/levels/NivelBase.tscn"
	return ruta

func registrar_enemigo_derrotado(enemigo: Node) -> void:
	if not is_instance_valid(enemigo) or not enemigo.is_inside_tree():
		return
	var escena: Node = enemigo.get_tree().current_scene
	if escena == null:
		return
	var ruta_escena: String = _clave_escena(escena)
	var ruta_nodo: String = String(escena.get_path_to(enemigo))
	if ruta_nodo.is_empty() or ruta_nodo.begins_with(".."):
		return
	if not enemigos_derrotados.has(ruta_escena):
		enemigos_derrotados[ruta_escena] = []
	var lista: Array = enemigos_derrotados[ruta_escena]
	if ruta_nodo not in lista:
		lista.append(ruta_nodo)
	if enemigo.name == "jefe1" or ruta_nodo.ends_with("jefe1"):
		jefe_derrotado_actual = true
		marcar_evento("jefe1_derrotado", true)
	programar_autoguardado(0.45)

func marcar_evento(id_evento: String, valor: Variant = true) -> void:
	if id_evento.is_empty():
		return
	eventos_completados[id_evento] = valor
	evento_actualizado.emit(id_evento, valor)
	programar_autoguardado(0.45)

func evento_completado(id_evento: String) -> bool:
	return bool(eventos_completados.get(id_evento, false))

func _clave_escena(escena: Node) -> String:
	if escena == null:
		return "default"
	return escena.scene_file_path if not escena.scene_file_path.is_empty() else String(escena.name)

func _duplicar_enemigos_derrotados() -> Dictionary:
	var copia: Dictionary = {}
	for clave: Variant in enemigos_derrotados.keys():
		var arr: Array = enemigos_derrotados[clave]
		var arr_str: Array[String] = []
		for item: Variant in arr:
			arr_str.append(str(item))
		copia[str(clave)] = arr_str
	return copia

func _recolectar_estado_enemigos_vivos(escena: Node) -> Dictionary:
	var vivos: Dictionary = {}
	if escena == null:
		return vivos
	for nodo: Node in escena.get_tree().get_nodes_in_group("enemigos"):
		if not is_instance_valid(nodo) or not escena.is_ancestor_of(nodo):
			continue
		var ruta_nodo: String = String(escena.get_path_to(nodo))
		if ruta_nodo.is_empty() or ruta_nodo.begins_with(".."):
			continue
		var info_e: Dictionary = {}
		if "salud_actual" in nodo:
			if float(nodo.salud_actual) <= 0.0:
				continue
			info_e["salud"] = float(nodo.salud_actual)
		elif "vida" in nodo:
			if float(nodo.vida) <= 0.0:
				continue
			info_e["vida"] = float(nodo.vida)
			if "fase_2" in nodo:
				info_e["fase_2"] = bool(nodo.fase_2)
		if nodo is Node2D:
			info_e["pos"] = (nodo as Node2D).global_position
		if not info_e.is_empty():
			vivos[ruta_nodo] = info_e
	return vivos

func guardar(jugador: Node, ranura: int = -1) -> bool:
	if not is_instance_valid(jugador):
		return false
	if "muerto" in jugador and jugador.muerto:
		return false
	if jugador.salud_actual <= 0.0 and jugador.tanques_reserva <= 0:
		return false

	var r: int = clampi(ranura if ranura > 0 else ranura_actual, 1, NUM_RANURAS)
	ranura_actual = r
	_contando_tiempo = true

	var escena: Node = jugador.get_tree().current_scene
	var ruta_escena: String = _clave_escena(escena)

	var jefe_derrotado: bool = jefe_derrotado_actual
	if escena != null:
		var jefe: Node = escena.find_child("jefe1", true, false)
		if jefe == null or ("vida" in jefe and float(jefe.vida) <= 0.0):
			jefe_derrotado = true
			jefe_derrotado_actual = true
			marcar_evento("jefe1_derrotado", true)

	var derrotados_copia: Dictionary = _duplicar_enemigos_derrotados()
	var vivos_escena: Dictionary = _recolectar_estado_enemigos_vivos(escena)
	var total_derrotados: int = 0
	for lista: Variant in derrotados_copia.values():
		if lista is Array:
			total_derrotados += (lista as Array).size()

	var config := ConfigFile.new()
	config.set_value("save", "version", 3)
	config.set_value("save", "slot", r)
	config.set_value("save", "fecha", Time.get_datetime_string_from_system(false, true))
	config.set_value("save", "tiempo_jugado", tiempo_jugado)
	config.set_value("save", "scene_path", escena.scene_file_path if escena != null else "res://scenes/levels/NivelBase.tscn")
	config.set_value("save", "scene_key", ruta_escena)
	config.set_value("save", "scene_name", String(escena.name) if escena != null else "NivelBase")

	config.set_value("save", "position", jugador.global_position)
	if "mirando" in jugador:
		config.set_value("save", "mirando", float(jugador.mirando))
	config.set_value("save", "salud", clampf(jugador.salud_actual, 1.0, jugador.salud_maxima))
	config.set_value("save", "salud_maxima", float(jugador.salud_maxima))
	config.set_value("save", "tanques", clampi(jugador.tanques_reserva, 0, 3))
	if "bilis_actual" in jugador and "bilis_maxima" in jugador:
		config.set_value("save", "bilis", clampf(jugador.bilis_actual, 0.0, jugador.bilis_maxima))

	config.set_value("save", "jefe_derrotado", jefe_derrotado)
	config.set_value("save", "total_derrotados", total_derrotados)
	config.set_value("progreso", "enemigos_derrotados", derrotados_copia)
	config.set_value("progreso", "enemigos_vivos", { ruta_escena: vivos_escena })
	config.set_value("progreso", "eventos", eventos_completados.duplicate(true))

	var err: Error = config.save(ruta_ranura(r))
	if err != OK:
		push_warning("Error al guardar partida en ranura %d: %s" % [r, err])
		return false
	print("Partida guardada")
	return true

func cargar(jugador: Node, ranura: int = -1) -> bool:
	var r: int = ranura
	if r <= 0:
		if has_meta("ranura_a_cargar"):
			r = int(get_meta("ranura_a_cargar"))
		else:
			r = ranura_actual
	r = clampi(r, 1, NUM_RANURAS)

	if not existe_partida(r) or not is_instance_valid(jugador):
		return false

	var config := ConfigFile.new()
	if config.load(ruta_ranura(r)) != OK or not config.has_section("save"):
		return false

	var pos: Variant = config.get_value("save", "position", null)
	if not (pos is Vector2):
		return false

	# Aislar completamente el estado en memoria respecto a cualquier otra ranura
	limpiar_estado_memoria()
	ranura_actual = r
	_contando_tiempo = true
	if has_meta("ranura_a_cargar"):
		remove_meta("ranura_a_cargar")

	tiempo_jugado = maxf(float(config.get_value("save", "tiempo_jugado", 0.0)), 0.0)
	jefe_derrotado_actual = bool(config.get_value("save", "jefe_derrotado", false))

	var derrotados_cargados: Variant = config.get_value("progreso", "enemigos_derrotados", {})
	if derrotados_cargados is Dictionary:
		enemigos_derrotados = (derrotados_cargados as Dictionary).duplicate(true)

	var eventos_cargados: Variant = config.get_value("progreso", "eventos", {})
	if eventos_cargados is Dictionary:
		eventos_completados = (eventos_cargados as Dictionary).duplicate(true)

	# Limpiar estados transitorios para evitar bugs al cargar en medio de una acción
	if jugador is CharacterBody2D:
		(jugador as CharacterBody2D).velocity = Vector2.ZERO
	for prop: String in ["esta_haciendo_dash", "en_pared", "atacando", "bloqueando", "invulnerable", "muerto"]:
		if prop in jugador:
			jugador.set(prop, false)
	for prop_f: String in ["tiempo_dash_restante", "tiempo_recarga_dash", "tiempo_retroceso", "tiempo_bloqueo_control", "tiempo_impulso", "tiempo_parry_restante", "tiempo_recarga_parry", "tiempo_ultimo_aliento_activo", "tiempo_cooldown_ultimo_aliento"]:
		if prop_f in jugador:
			jugador.set(prop_f, 0.0)
	if jugador is CanvasItem:
		(jugador as CanvasItem).modulate = Color(1, 1, 1, 1)
	if "sprite" in jugador and jugador.sprite is Node2D:
		(jugador.sprite as Node2D).rotation = 0.0
	if jugador.has_method("_desactivar_zona_ataque"):
		jugador._desactivar_zona_ataque()
	if jugador.has_method("_cancelar_carga_ataque"):
		jugador._cancelar_carga_ataque()
	if "gancho" in jugador and jugador.gancho != null and jugador.gancho.has_method("ocultar"):
		jugador.gancho.ocultar()
		if "estado" in jugador.gancho:
			jugador.gancho.estado = 0

	jugador.global_position = pos as Vector2
	if jugador is Node2D:
		(jugador as Node2D).reset_physics_interpolation()
	if "mirando" in jugador:
		var m: float = float(config.get_value("save", "mirando", 1.0))
		jugador.mirando = -1.0 if m < 0.0 else 1.0
	jugador.salud_actual = clampf(float(config.get_value("save", "salud", jugador.salud_maxima)), 1.0, jugador.salud_maxima)
	jugador.tanques_reserva = clampi(int(config.get_value("save", "tanques", 3)), 0, 3)

	if "bilis_actual" in jugador and "bilis_maxima" in jugador:
		jugador.bilis_actual = clampf(float(config.get_value("save", "bilis", 0.0)), 0.0, jugador.bilis_maxima)
		if jugador.has_signal("bilis_cambiada"):
			jugador.bilis_cambiada.emit(jugador.bilis_actual)

	if jugador.has_signal("salud_cambiada"):
		jugador.salud_cambiada.emit(jugador.salud_actual, jugador.tanques_reserva)

	# Aplicar estado del mundo exclusivo de esta ranura (sin respawn de enemigos muertos)
	var escena: Node = jugador.get_tree().current_scene
	if escena != null:
		var clave_escena: String = _clave_escena(escena)
		var vivos_dict_all: Variant = config.get_value("progreso", "enemigos_vivos", {})
		var vivos_escena: Dictionary = {}
		if vivos_dict_all is Dictionary and (vivos_dict_all as Dictionary).has(clave_escena):
			var tmp: Variant = (vivos_dict_all as Dictionary)[clave_escena]
			if tmp is Dictionary:
				vivos_escena = tmp
		_aplicar_estado_mundo(escena, clave_escena, vivos_escena)

	estado_cargado.emit()
	print("Partida cargada")
	return true

func _aplicar_estado_mundo(escena: Node, clave_escena: String, vivos_escena: Dictionary) -> void:
	# 1. Eliminar inmediatamente todos los enemigos ya derrotados en esta ranura
	var lista_muertos: Array = []
	if enemigos_derrotados.has(clave_escena) and enemigos_derrotados[clave_escena] is Array:
		lista_muertos = enemigos_derrotados[clave_escena]

	for ruta_item: Variant in lista_muertos:
		var ruta_str: String = str(ruta_item)
		if ruta_str.is_empty():
			continue
		var nodo_muerto: Node = escena.get_node_or_null(NodePath(ruta_str))
		if is_instance_valid(nodo_muerto):
			nodo_muerto.queue_free()

	# Respaldo explícito para el jefe (compatibilidad con guardados anteriores v2)
	if jefe_derrotado_actual:
		var jefe: Node = escena.find_child("jefe1", true, false)
		if is_instance_valid(jefe):
			jefe.queue_free()

	# 2. Restaurar salud/posición de enemigos vivos que habían quedado dañados al guardar
	for ruta_vivo: Variant in vivos_escena.keys():
		var ruta_str: String = str(ruta_vivo)
		if ruta_str in lista_muertos:
			continue
		var nodo_vivo: Node = escena.get_node_or_null(NodePath(ruta_str))
		if not is_instance_valid(nodo_vivo) or nodo_vivo.is_queued_for_deletion():
			continue
		var datos: Variant = vivos_escena[ruta_vivo]
		if not (datos is Dictionary):
			continue
		var d: Dictionary = datos as Dictionary
		if d.has("salud") and "salud_actual" in nodo_vivo:
			nodo_vivo.salud_actual = float(d["salud"])
		elif d.has("vida") and "vida" in nodo_vivo:
			nodo_vivo.vida = float(d["vida"])
			if "barra_vida" in nodo_vivo and nodo_vivo.barra_vida:
				nodo_vivo.barra_vida.value = nodo_vivo.vida
			if d.has("fase_2") and "fase_2" in nodo_vivo:
				nodo_vivo.fase_2 = bool(d["fase_2"])
		if d.has("pos") and d["pos"] is Vector2 and nodo_vivo is Node2D:
			(nodo_vivo as Node2D).global_position = d["pos"] as Vector2

	# 3. Sincronizar tutoriales ya vistos en esta ranura para que no se vuelvan a activar
	for tut: Node in escena.get_tree().get_nodes_in_group("zonas_tutorial"):
		if is_instance_valid(tut) and tut.has_method("sincronizar_estado_guardado"):
			tut.sincronizar_estado_guardado()

func obtener_info_ranura(ranura: int) -> Dictionary:
	var r: int = clampi(ranura, 1, NUM_RANURAS)
	var resultado: Dictionary = {
		"slot": r,
		"existe": false,
		"fecha": "",
		"tiempo_jugado": 0.0,
		"scene_path": "res://scenes/levels/NivelBase.tscn",
		"scene_name": "NivelBase",
		"salud": 100.0,
		"salud_maxima": 100.0,
		"tanques": 3,
		"jefe_derrotado": false,
		"total_derrotados": 0
	}
	if not existe_partida(r):
		return resultado

	var config := ConfigFile.new()
	if config.load(ruta_ranura(r)) != OK or not config.has_section("save"):
		return resultado

	resultado["existe"] = true
	resultado["fecha"] = str(config.get_value("save", "fecha", ""))
	resultado["tiempo_jugado"] = float(config.get_value("save", "tiempo_jugado", 0.0))
	resultado["scene_path"] = str(config.get_value("save", "scene_path", "res://scenes/levels/NivelBase.tscn"))
	resultado["scene_name"] = str(config.get_value("save", "scene_name", "NivelBase"))
	resultado["salud"] = float(config.get_value("save", "salud", 100.0))
	resultado["salud_maxima"] = float(config.get_value("save", "salud_maxima", 100.0))
	resultado["tanques"] = int(config.get_value("save", "tanques", 3))
	resultado["jefe_derrotado"] = bool(config.get_value("save", "jefe_derrotado", false))
	resultado["total_derrotados"] = int(config.get_value("save", "total_derrotados", 0))
	return resultado

func formatear_tiempo(segundos: float) -> String:
	var total: int = maxi(int(segundos), 0)
	var mins: int = floori(float(total) / 60.0)
	var segs: int = total % 60
	return "%02d:%02d" % [mins, segs]

func borrar(ranura: int = -1) -> void:
	var r: int = clampi(ranura if ranura > 0 else ranura_actual, 1, NUM_RANURAS)
	if existe_partida(r):
		DirAccess.remove_absolute(ruta_ranura(r))
	if r == ranura_actual:
		limpiar_estado_memoria()
