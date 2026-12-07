extends VBoxContainer

enum Modo { GUARDAR, CARGAR, INICIAR }

signal ranura_elegida(ranura: int, modo: int)
signal ranura_borrada(ranura: int)
signal volver_presionado

@onready var lbl_titulo: Label = $Titulo
@onready var lbl_subtitulo: Label = $Subtitulo
@onready var btn_volver: Button = $BtnVolver

var modo_actual: Modo = Modo.CARGAR
var _filas: Array[Dictionary] = []

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_filas.clear()
	for i: int in range(1, SaveManager.NUM_RANURAS + 1):
		var fila: Node = get_node_or_null("Ranura%d" % i)
		if fila == null:
			continue
		var contenedor: Node = fila.get_node_or_null("HBox")
		if contenedor == null:
			contenedor = fila
		var btn_accion: Button = contenedor.get_node_or_null("BtnAccion") as Button
		var btn_borrar: Button = contenedor.get_node_or_null("BtnBorrar") as Button
		var lbl_info: Label = contenedor.get_node_or_null("Info/Detalle") as Label
		var lbl_nombre: Label = contenedor.get_node_or_null("Info/Nombre") as Label
		var slot_idx: int = i
		if btn_accion:
			btn_accion.pressed.connect(func() -> void: ranura_elegida.emit(slot_idx, modo_actual))
		if btn_borrar:
			btn_borrar.pressed.connect(func() -> void: _borrar_ranura(slot_idx))
		_filas.append({
			"slot": slot_idx,
			"btn_accion": btn_accion,
			"btn_borrar": btn_borrar,
			"lbl_nombre": lbl_nombre,
			"lbl_info": lbl_info
		})

	if btn_volver:
		btn_volver.pressed.connect(func() -> void: volver_presionado.emit())
	actualizar_vista(modo_actual)

func actualizar_vista(nuevo_modo: Modo) -> void:
	modo_actual = nuevo_modo
	if lbl_titulo:
		match modo_actual:
			Modo.GUARDAR:
				lbl_titulo.text = "Guardar Partida"
			Modo.CARGAR:
				lbl_titulo.text = "Cargar Partida"
			Modo.INICIAR:
				lbl_titulo.text = "Seleccionar Partida"

	if lbl_subtitulo:
		match modo_actual:
			Modo.GUARDAR:
				lbl_subtitulo.text = "Cada ranura guarda su propio progreso y enemigos derrotados."
			Modo.CARGAR:
				lbl_subtitulo.text = "Selecciona una ranura guardada para continuar desde ese punto."
			Modo.INICIAR:
				lbl_subtitulo.text = "Continúa una partida guardada o inicia una nueva en una ranura vacía."

	for fila: Dictionary in _filas:
		var slot: int = int(fila["slot"])
		var info: Dictionary = SaveManager.obtener_info_ranura(slot)
		var existe: bool = bool(info.get("existe", false))
		var es_activa: bool = (slot == SaveManager.ranura_actual and SaveManager._contando_tiempo)

		var lbl_nombre: Label = fila["lbl_nombre"] as Label
		var lbl_info: Label = fila["lbl_info"] as Label
		var btn_accion: Button = fila["btn_accion"] as Button
		var btn_borrar: Button = fila["btn_borrar"] as Button

		if lbl_nombre:
			var sufijo: String = "  [EN USO]" if es_activa else ""
			lbl_nombre.text = "Ranura %d%s" % [slot, sufijo]

		if lbl_info:
			if existe:
				var hp: int = int(round(float(info["salud"])))
				var tanq: int = int(info["tanques"])
				var bajas: int = int(info["total_derrotados"])
				var jefe_txt: String = "Derrotado" if bool(info["jefe_derrotado"]) else "Vivo"
				var t_txt: String = SaveManager.formatear_tiempo(float(info["tiempo_jugado"]))
				var fecha: String = str(info["fecha"])
				lbl_info.text = "HP %d | Tanques %d | Bajas %d | Jefe: %s | %s\n%s" % [hp, tanq, bajas, jefe_txt, t_txt, fecha]
			else:
				lbl_info.text = "Vacía — Sin datos guardados"

		if btn_accion:
			match modo_actual:
				Modo.GUARDAR:
					btn_accion.text = "Sobrescribir" if existe else "Guardar aquí"
					btn_accion.disabled = false
				Modo.CARGAR:
					btn_accion.text = "Cargar"
					btn_accion.disabled = not existe
				Modo.INICIAR:
					btn_accion.text = "Continuar" if existe else "Nueva Partida"
					btn_accion.disabled = false

		if btn_borrar:
			btn_borrar.visible = existe
			btn_borrar.disabled = not existe

func _borrar_ranura(slot: int) -> void:
	SaveManager.borrar(slot)
	actualizar_vista(modo_actual)
	ranura_borrada.emit(slot)
