
extends Camera2D
class_name MapCamera

@export_group("Map bounds")
@export var map_size: Vector2 = Vector2(2600, 1800)

@export_group("Zoom")
@export_range(0.2, 1.5, 0.05) var min_zoom: float = 0.45
@export_range(0.5, 3.0, 0.05) var max_zoom: float = 8.0
@export_range(1.01, 1.5, 0.01) var zoom_factor: float = 1.1

@export_group("Movement")
@export var start_zoom: float = 0.75
@export var drag_sensitivity: float = 1.0

var is_dragging := false


func _ready() -> void:
	global_position = map_size / 2.0
	zoom = Vector2.ONE * clampf(start_zoom, min_zoom, max_zoom)

	limit_left = 0
	limit_top = 0
	limit_right = int(map_size.x)
	limit_bottom = int(map_size.y)

	position_smoothing_enabled = false
	make_current()


func _input(event: InputEvent) -> void:

	# Нажатие и отпускание кнопок мыши
	if event is InputEventMouseButton:

		if event.button_index == MOUSE_BUTTON_RIGHT \
		or event.button_index == MOUSE_BUTTON_MIDDLE:
			is_dragging = event.pressed
			get_viewport().set_input_as_handled()
			return

		# Приближение
		if event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_UP:
			_change_zoom(zoom_factor)
			get_viewport().set_input_as_handled()
			return

		# Отдаление
		if event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_change_zoom(1.0 / zoom_factor)
			get_viewport().set_input_as_handled()
			return

	# Перемещение карты
	if event is InputEventMouseMotion and is_dragging:
		global_position -= event.relative / zoom * drag_sensitivity
		get_viewport().set_input_as_handled()


func _change_zoom(multiplier: float) -> void:
	var new_zoom := clampf(
		zoom.x * multiplier,
		min_zoom,
		max_zoom
	)

	zoom = Vector2.ONE * new_zoom
