extends Control
class_name Menu


func _set_map_canvases_visible(state: bool) -> void:
	# Карта и её UI живут в отдельных CanvasLayer, поэтому
	# видимость нужно переключать явно, рекурсивно.
	var map_root := $"../Map"

	if map_root == null:
		return

	_set_canvas_layers_visible(map_root, state)


func _set_canvas_layers_visible(node: Node, state: bool) -> void:
	for child in node.get_children():
		if child is CanvasLayer:
			child.visible = state

		_set_canvas_layers_visible(child, state)


func _close_all() -> void:
	$"../Terminal".visible = false
	$"../FileManager".visible = false
	$"../Stats".visible = false
	$"../Map".visible = false

	_set_map_canvases_visible(false)


func _on_computer_btn_pressed() -> void:
	_close_all()
	$"../FileManager".visible = true


func _on_map_btn_pressed() -> void:
	_close_all()
	$"../Map".visible = true

	_set_map_canvases_visible(true)


func _on_analytics_pressed() -> void:
	_close_all()
	$"../Stats".visible = true
	$"../Stats".update()
