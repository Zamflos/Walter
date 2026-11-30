extends Node

const SAVE_PATH := "user://save.cfg"

func existe_partida() -> bool:
	return FileAccess.file_exists(SAVE_PATH)

func guardar(jugador: Node) -> bool:
	if not is_instance_valid(jugador):
		return false
	if "muerto" in jugador and jugador.muerto:
		return false
	if jugador.salud_actual <= 0.0 and jugador.tanques_reserva <= 0:
		return false

	var config := ConfigFile.new()
	config.set_value("save", "version", 2)
	config.set_value("save", "position", jugador.global_position)
	config.set_value("save", "salud", clampf(jugador.salud_actual, 1.0, jugador.salud_maxima))
	config.set_value("save", "tanques", clampi(jugador.tanques_reserva, 0, 3))
	if "bilis_actual" in jugador and "bilis_maxima" in jugador:
		config.set_value("save", "bilis", clampf(jugador.bilis_actual, 0.0, jugador.bilis_maxima))

	var jefe_derrotado: bool = false
	var escena: Node = jugador.get_tree().current_scene
	if escena != null:
		config.set_value("save", "scene_path", escena.scene_file_path)
		var jefe: Node = escena.find_child("jefe1", true, false)
		if jefe == null or ("vida" in jefe and jefe.vida <= 0.0):
			jefe_derrotado = true
	config.set_value("save", "jefe_derrotado", jefe_derrotado)

	var err: Error = config.save(SAVE_PATH)
	if err != OK:
		push_warning("Error al guardar partida: %s" % err)
		return false
	print("Partida guardada")
	return true

func cargar(jugador: Node) -> bool:
	if not existe_partida() or not is_instance_valid(jugador):
		return false

	var config := ConfigFile.new()
	if config.load(SAVE_PATH) != OK or not config.has_section("save"):
		return false

	var pos: Variant = config.get_value("save", "position", null)
	if not (pos is Vector2):
		return false

	# Limpiar estados transitorios para evitar bugs al cargar en medio de una acción
	if jugador is CharacterBody2D:
		(jugador as CharacterBody2D).velocity = Vector2.ZERO
	for prop: String in ["esta_haciendo_dash", "en_pared", "atacando", "invulnerable", "muerto"]:
		if prop in jugador:
			jugador.set(prop, false)
	for prop_f: String in ["tiempo_dash_restante", "tiempo_recarga_dash", "tiempo_retroceso", "tiempo_bloqueo_control", "tiempo_impulso"]:
		if prop_f in jugador:
			jugador.set(prop_f, 0.0)
	if jugador is CanvasItem:
		(jugador as CanvasItem).modulate = Color(1, 1, 1, 1)
	if jugador.has_method("_desactivar_zona_ataque"):
		jugador._desactivar_zona_ataque()
	if "gancho" in jugador and jugador.gancho != null and jugador.gancho.has_method("soltar"):
		jugador.gancho.soltar()

	jugador.global_position = pos as Vector2
	jugador.salud_actual = clampf(float(config.get_value("save", "salud", jugador.salud_maxima)), 1.0, jugador.salud_maxima)
	jugador.tanques_reserva = clampi(int(config.get_value("save", "tanques", 3)), 0, 3)

	if "bilis_actual" in jugador and "bilis_maxima" in jugador:
		jugador.bilis_actual = clampf(float(config.get_value("save", "bilis", 0.0)), 0.0, jugador.bilis_maxima)
		if jugador.has_signal("bilis_cambiada"):
			jugador.bilis_cambiada.emit(jugador.bilis_actual)

	if jugador.has_signal("salud_cambiada"):
		jugador.salud_cambiada.emit(jugador.salud_actual, jugador.tanques_reserva)

	var jefe_derrotado: bool = bool(config.get_value("save", "jefe_derrotado", false))
	var escena: Node = jugador.get_tree().current_scene
	if jefe_derrotado and escena != null:
		var jefe: Node = escena.find_child("jefe1", true, false)
		if jefe != null:
			jefe.queue_free()

	print("Partida cargada")
	return true

func borrar() -> void:
	if existe_partida():
		DirAccess.remove_absolute(SAVE_PATH)
