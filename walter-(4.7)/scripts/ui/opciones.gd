extends Control

@onready var panel_opciones: VBoxContainer = $Panel/PanelOpciones

func _ready() -> void:
	if panel_opciones and panel_opciones.has_signal("volver_presionado"):
		panel_opciones.volver_presionado.connect(_on_volver_pressed)

func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") or (event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo and (event as InputEventKey).keycode == KEY_ESCAPE):
		get_viewport().set_input_as_handled()
		_on_volver_pressed()

func _on_volver_pressed() -> void:
	get_tree().change_scene_to_file("res://scenes/menus/Main_menu.tscn")
