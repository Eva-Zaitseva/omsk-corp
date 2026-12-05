
extends Node2D
class_name DistrictMap

signal district_selected(district_data: Dictionary)
signal district_deselected

@export var map_size: Vector2 = Vector2(2600, 1800)
@export var map_padding: float = 120.0

@export_group("Colors")
@export var background_color: Color = Color("#101820")
@export var border_color: Color = Color("#75B8D0")
@export var border_width: float = 2.0
@export var fill_alpha: float = 0.68
@export var selection_color: Color = Color("#D8F5FF")

var districts: Array[Dictionary] = []
var district_lines: Array[Line2D] = []

var selected_district_name: String = ""
var selected_lines: Array[Line2D] = []

const DISTRICT_COLORS = {
	"Центральный": Color("#345D70"),
	"Кировский": Color("#3D6878"),
	"Ленинский": Color("#38576D"),
	"Октябрьский": Color("#426477"),
	"Советский": Color("#345264")
}

const DISTRICTS_PATH := "res://data/districts/omsk_districts.geojson"


func _ready() -> void:
	load_districts()


func load_districts() -> void:
	_clear_district_lines()

	if not FileAccess.file_exists(DISTRICTS_PATH):
		push_error("DistrictMap: не найден файл округов")
		return

	var file := FileAccess.open(DISTRICTS_PATH, FileAccess.READ)

	if file == null:
		push_error("DistrictMap: не удалось открыть GeoJSON")
		return

	var parsed = JSON.parse_string(file.get_as_text())

	if not parsed is Dictionary:
		push_error("DistrictMap: некорректный формат GeoJSON")
		return

	districts.clear()

	var features: Array = parsed.get("features", [])

	var lat_sum: float = 0.0
	var point_count: int = 0

	for feature in features:
		var geometry: Dictionary = feature.get("geometry", {})

		for polygon in _get_polygons(geometry):
			for ring in polygon:
				for point in ring:
					lat_sum += float(point[1])
					point_count += 1

	if point_count == 0:
		push_error("DistrictMap: в GeoJSON не найдены координаты")
		return

	var center_lat := lat_sum / float(point_count)
	var longitude_correction := cos(deg_to_rad(center_lat))

	var min_x: float = INF
	var max_x: float = -INF
	var min_y: float = INF
	var max_y: float = -INF

	for feature in features:
		var geometry: Dictionary = feature.get("geometry", {})

		for polygon in _get_polygons(geometry):
			for ring in polygon:
				for point in ring:
					var x := float(point[0]) * longitude_correction
					var y := float(point[1])

					min_x = minf(min_x, x)
					max_x = maxf(max_x, x)
					min_y = minf(min_y, y)
					max_y = maxf(max_y, y)

	var source_size := Vector2(
		max_x - min_x,
		max_y - min_y
	)

	if source_size.x <= 0.0 or source_size.y <= 0.0:
		push_error("DistrictMap: некорректные границы геометрии")
		return

	var available_size := map_size - Vector2.ONE * map_padding * 2.0

	var scale_factor := minf(
		available_size.x / source_size.x,
		available_size.y / source_size.y
	)

	var map_offset := (
		map_size - source_size * scale_factor
	) / 2.0

	for feature in features:
		var properties: Dictionary = feature.get("properties", {})
		var geometry: Dictionary = feature.get("geometry", {})

		var district_name := str(
			properties.get("name", "Округ")
		)

		var district_polygons: Array = []

		for polygon in _get_polygons(geometry):
			if polygon.is_empty():
				continue

			var outer_ring := _project_ring(
				polygon[0],
				min_x,
				max_y,
				longitude_correction,
				scale_factor,
				map_offset
			)

			if outer_ring.size() < 3:
				continue

			var inner_rings: Array = []

			for ring_index in range(1, polygon.size()):
				var inner_ring := _project_ring(
					polygon[ring_index],
					min_x,
					max_y,
					longitude_correction,
					scale_factor,
					map_offset
				)

				if inner_ring.size() >= 3:
					inner_rings.append(inner_ring)

			district_polygons.append({
				"outer": outer_ring,
				"inner": inner_rings
			})

		districts.append({
			"name": district_name,
			"polygons": district_polygons,
			"color": _get_district_color(district_name)
		})

	_create_district_lines()
	queue_redraw()

	print("Загружено округов: ", districts.size())


func _clear_district_lines() -> void:
	for district_line in district_lines:
		if is_instance_valid(district_line):
			remove_child(district_line)
			district_line.queue_free()

	district_lines.clear()


func _create_district_lines() -> void:
	for district in districts:
		for polygon in district["polygons"]:
			var outline: PackedVector2Array = polygon["outer"]

			if outline.size() < 2:
				continue

			var closed_outline: PackedVector2Array = outline.duplicate()
			closed_outline.append(outline[0])

			_create_boundary_line(closed_outline)

			for inner_ring in polygon["inner"]:
				if inner_ring.size() < 2:
					continue

				var closed_inner: PackedVector2Array = inner_ring.duplicate()
				closed_inner.append(inner_ring[0])

				_create_boundary_line(closed_inner)


func _create_boundary_line(points: PackedVector2Array) -> void:
	var line := Line2D.new()

	line.points = points
	line.width = border_width
	line.default_color = border_color

	line.joint_mode = Line2D.LINE_JOINT_ROUND
	line.begin_cap_mode = Line2D.LINE_CAP_ROUND
	line.end_cap_mode = Line2D.LINE_CAP_ROUND

	line.antialiased = true
	line.z_index = 1

	add_child(line)
	district_lines.append(line)


func update_district_colors() -> void:
	for line in district_lines:
		if is_instance_valid(line):
			line.default_color = border_color

	queue_redraw()


func _get_polygons(geometry: Dictionary) -> Array:
	var geometry_type := str(geometry.get("type", ""))
	var coordinates = geometry.get("coordinates", [])

	if geometry_type == "Polygon":
		return [coordinates]

	if geometry_type == "MultiPolygon":
		return coordinates

	return []


func _project_ring(
	ring: Array,
	min_x: float,
	max_y: float,
	longitude_correction: float,
	scale_factor: float,
	map_offset: Vector2
) -> PackedVector2Array:
	var result := PackedVector2Array()

	for point in ring:
		var longitude := float(point[0]) * longitude_correction
		var latitude := float(point[1])

		var x := (longitude - min_x) * scale_factor
		var y := (max_y - latitude) * scale_factor

		result.append(Vector2(x, y) + map_offset)

	return result


func _get_district_color(district_name: String) -> Color:
	for known_name in DISTRICT_COLORS:
		if district_name.contains(known_name):
			return DISTRICT_COLORS[known_name]

	return Color("#3B5D70")


func _draw() -> void:
	for district in districts:
		var fill: Color = district["color"]
		fill.a = fill_alpha

		for polygon in district["polygons"]:
			draw_colored_polygon(
				polygon["outer"],
				fill
			)

			for inner_ring in polygon["inner"]:
				draw_colored_polygon(
					inner_ring,
					background_color
				)


# Обработка нажатия мышью.
func _unhandled_input(event: InputEvent) -> void:
	if not event is InputEventMouseButton:
		return

	if event.button_index != MOUSE_BUTTON_LEFT:
		return

	if not event.pressed:
		return

	var mouse_position := to_local(get_global_mouse_position())

	# Проверяем округа в обратном порядке.
	for i in range(districts.size() - 1, -1, -1):
		var district: Dictionary = districts[i]

		if _is_point_in_district(mouse_position, district):
			_select_district(district)
			return

	# Если нажали за пределами округов — снимаем выделение.
	_clear_selection()


# Проверка, находится ли точка внутри округа.
func _is_point_in_district(
	point: Vector2,
	district: Dictionary
) -> bool:
	for polygon in district["polygons"]:
		var outer: PackedVector2Array = polygon["outer"]

		if not Geometry2D.is_point_in_polygon(point, outer):
			continue

		var inside_hole := false

		for inner_ring in polygon["inner"]:
			if Geometry2D.is_point_in_polygon(point, inner_ring):
				inside_hole = true
				break

		if not inside_hole:
			return true

	return false


# Выбор округа.
func _select_district(district: Dictionary) -> void:
	selected_district_name = str(district["name"])

	_clear_selected_lines()

	# Создаём яркую рамку вокруг выбранного округа.
	for polygon in district["polygons"]:
		var points: PackedVector2Array = polygon["outer"]

		if points.size() < 3:
			continue

		var closed_points: PackedVector2Array = points.duplicate()
		closed_points.append(points[0])

		var highlight := Line2D.new()

		highlight.points = closed_points
		highlight.width = 5.0
		highlight.default_color = selection_color

		highlight.joint_mode = Line2D.LINE_JOINT_ROUND
		highlight.begin_cap_mode = Line2D.LINE_CAP_ROUND
		highlight.end_cap_mode = Line2D.LINE_CAP_ROUND

		highlight.antialiased = true
		highlight.z_index = 10

		add_child(highlight)
		selected_lines.append(highlight)

	district_selected.emit(district)

	print("Выбран округ: ", selected_district_name)


# Удаление выделения.
func _clear_selection() -> void:
	if selected_district_name.is_empty():
		return

	selected_district_name = ""

	_clear_selected_lines()
	district_deselected.emit()

	print("Выбор округа сброшен")


# Удаление старых линий выделения.
func _clear_selected_lines() -> void:
	for line in selected_lines:
		if is_instance_valid(line):
			remove_child(line)
			line.queue_free()

	selected_lines.clear()
