
@tool
extends Node2D
class_name MapBackground

@export_group("Map")
@export var map_size: Vector2 = Vector2(2600, 1800):
	set(value):
		map_size = value
		queue_redraw()

@export_group("Colors")
@export var background_color: Color = Color("#101820"):
	set(value):
		background_color = value
		queue_redraw()

@export var grid_color: Color = Color("#1b2b35"):
	set(value):
		grid_color = value
		queue_redraw()

@export var border_color: Color = Color("#496171"):
	set(value):
		border_color = value
		queue_redraw()

@export var corner_color: Color = Color("#6c9eb5"):
	set(value):
		corner_color = value
		queue_redraw()

@export_group("Grid")
@export var show_grid: bool = true:
	set(value):
		show_grid = value
		queue_redraw()

@export_range(20, 300, 10) var grid_step: int = 100:
	set(value):
		grid_step = value
		queue_redraw()


func _draw() -> void:
	# Фон карты.
	draw_rect(
		Rect2(Vector2.ZERO, map_size),
		background_color,
		true
	)

	# Координатная сетка.
	if show_grid and grid_step > 0:
		var x := 0

		while x <= int(map_size.x):
			draw_line(
				Vector2(x, 0),
				Vector2(x, map_size.y),
				grid_color,
				1.0
			)
			x += grid_step

		var y := 0

		while y <= int(map_size.y):
			draw_line(
				Vector2(0, y),
				Vector2(map_size.x, y),
				grid_color,
				1.0
			)
			y += grid_step

	# Граница карты.
	draw_rect(
		Rect2(Vector2.ZERO, map_size),
		border_color,
		false,
		3.0
	)

	# Угловые метки.
	var mark_size := 35.0

	_draw_corner(Vector2.ZERO, mark_size, corner_color, 1, 1)
	_draw_corner(Vector2(map_size.x, 0), mark_size, corner_color, -1, 1)
	_draw_corner(Vector2(0, map_size.y), mark_size, corner_color, 1, -1)
	_draw_corner(map_size, mark_size, corner_color, -1, -1)


func _draw_corner(
	point: Vector2,
	mark_size: float,
	color: Color,
	direction_x: float,
	direction_y: float
) -> void:
	draw_line(
		point,
		point + Vector2(mark_size * direction_x, 0),
		color,
		3.0
	)

	draw_line(
		point,
		point + Vector2(0, mark_size * direction_y),
		color,
		3.0
	)
