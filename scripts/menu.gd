extends Control
class_name Menu

# Меню лежит внутри CanvasLayer, а панели — на корне сцены.
# Ищем панели от корня текущей сцены, а не по относительному пути.

const PANELS := ["Terminal", "FileManager", "Stats", "Map"]


func _panel(panel_name: String) -> Node:
	var root := get_tree().current_scene

	if root == null:
		return null

	return root.get_node_or_null(panel_name)


func _close_all() -> void:
	for panel_name in PANELS:
		var panel := _panel(panel_name)

		if panel != null:
			panel.visible = false


func _show_panel(panel_name: String) -> void:
	_close_all()

	var panel := _panel(panel_name)

	if panel != null:
		panel.visible = true


func _on_computer_btn_pressed() -> void:
	_show_panel("FileManager")


func _on_map_btn_pressed() -> void:
	_show_panel("Map")


func _on_analytics_pressed() -> void:
	_show_panel("Stats")

	var stats := _panel("Stats")

	if stats != null and stats.has_method("update"):
		stats.update()


func _input(event: InputEvent) -> void:
	# Esc — вернуться из терминала к списку объектов.
	if not event is InputEventKey or not event.pressed or event.echo:
		return

	if event.keycode != KEY_ESCAPE:
		return

	var terminal := _panel("Terminal")

	if terminal != null and terminal.visible:
		_show_panel("FileManager")
		get_viewport().set_input_as_handled()
