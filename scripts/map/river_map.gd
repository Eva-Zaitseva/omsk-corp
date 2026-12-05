
extends Node2D
class_name RiverMap

@export var map_size: Vector2 = Vector2(2600, 1800)

@export_group("River widths")
@export var irtysh_width: float = 4.5
@export var om_width: float = 2.8

@export_group("River colors")
@export var irtysh_color: Color = Color("#398EAD")
@export var om_color: Color = Color("#398EAD")
@export var river_border_color: Color = Color("#173A4B")
@export var river_bank_color: Color = Color("#24566B")

@export var river_outline_extra: float = 1.5

const DISTRICTS_PATH := "res://data/districts/omsk_districts.geojson"
const RIVERS_PATH := "res://data/water/omsk_rivers.geojson"

var rivers: Array[Dictionary] = []
var river_lines: Array[Line2D] = []


func _ready() -> void:
	load_rivers()


func load_rivers() -> void:
	_clear_river_lines()

	var projection := _get_map_projection()

	if projection.is_empty():
		push_error("RiverMap: не удалось определить проекцию карты")
		return

	if not FileAccess.file_exists(RIVERS_PATH):
		push_error("RiverMap: не найден файл " + RIVERS_PATH)
		return

	var file := FileAccess.open(RIVERS_PATH, FileAccess.READ)

	if file == null:
		push_error("RiverMap: не удалось открыть GeoJSON")
		return

	var parsed = JSON.parse_string(file.get_as_text())

	if not parsed is Dictionary:
		push_error("RiverMap: некорректный GeoJSON")
		return

	var features: Array = parsed.get("features", [])
	rivers.clear()

	var unique_lines: Dictionary = {}

	for feature in features:
		if not feature is Dictionary:
			continue

		var properties: Dictionary = feature.get("properties", {})
		var geometry: Dictionary = feature.get("geometry", {})

		var river_name := str(
			properties.get("name", properties.get("name:ru", ""))
		)

		if not _is_required_river(river_name):
			continue

		var river_data := {
			"name": river_name,
			"lines": [],
			"polygons": [],
			"width": _get_river_width(river_name)
		}

		for line in _get_lines(geometry):
			var projected_line := _project_points(line, projection)

			if projected_line.size() < 2:
				continue

			var line_key := _make_line_key(projected_line)

			if unique_lines.has(line_key):
				continue

			unique_lines[line_key] = true
			river_data["lines"].append(projected_line)

		for polygon in _get_polygons(geometry):
			if polygon.is_empty():
				continue

			var outer_ring := _project_points(
				polygon[0],
				projection
			)

			if outer_ring.size() >= 3:
				river_data["polygons"].append(outer_ring)

		if not river_data["lines"].is_empty() or not river_data["polygons"].is_empty():
			rivers.append(river_data)

	_create_river_lines()
	queue_redraw()

	print("Загружено рек: ", rivers.size())

	for river in rivers:
		print("Река: ", river["name"])


func _clear_river_lines() -> void:
	for river_line in river_lines:
		if is_instance_valid(river_line):
			remove_child(river_line)
			river_line.queue_free()

	river_lines.clear()


func _create_river_lines() -> void:
	for river in rivers:
		var river_name: String = river["name"]
		var width: float = river["width"]

		for line_points in river["lines"]:
			_create_line(
				line_points,
				river_border_color,
				width + river_outline_extra,
				0,
				"border"
			)

			_create_line(
				line_points,
				_get_river_color(river_name),
				width,
				1,
				"water",
				river_name
			)

		for polygon in river["polygons"]:
			var outline: PackedVector2Array = polygon.duplicate()
			outline.append(polygon[0])

			_create_line(
				outline,
				river_border_color,
				2.0,
				0,
				"border"
			)

			_create_line(
				outline,
				_get_river_color(river_name),
				1.0,
				1,
				"water",
				river_name
			)


func _create_line(
	points: PackedVector2Array,
	color: Color,
	width: float,
	layer: int,
	role: String,
	river_name: String = ""
) -> void:
	var line := Line2D.new()

	line.points = points
	line.width = width
	line.default_color = color

	line.joint_mode = Line2D.LINE_JOINT_ROUND
	line.begin_cap_mode = Line2D.LINE_CAP_ROUND
	line.end_cap_mode = Line2D.LINE_CAP_ROUND

	line.antialiased = true
	line.z_index = layer

	line.set_meta("role", role)
	line.set_meta("river_name", river_name)

	add_child(line)
	river_lines.append(line)


func update_river_colors() -> void:
	for line in river_lines:
		if not is_instance_valid(line):
			continue

		var role: String = line.get_meta("role", "water")
		var river_name: String = line.get_meta("river_name", "")

		if role == "border":
			line.default_color = river_border_color
		else:
			line.default_color = _get_river_color(river_name)

	queue_redraw()


func _make_line_key(points: PackedVector2Array) -> String:
	var forward := ""
	var backward := ""

	for i in range(points.size()):
		var point := points[i]
		forward += str(roundi(point.x * 10.0)) + ","
		forward += str(roundi(point.y * 10.0)) + ";"

	for i in range(points.size() - 1, -1, -1):
		var point := points[i]
		backward += str(roundi(point.x * 10.0)) + ","
		backward += str(roundi(point.y * 10.0)) + ";"

	if forward < backward:
		return forward

	return backward


func _is_required_river(river_name: String) -> bool:
	return river_name.contains("Иртыш") or river_name.contains("Омь")


func _get_river_width(river_name: String) -> float:
	if river_name.contains("Иртыш"):
		return irtysh_width

	return om_width


func _get_river_color(river_name: String) -> Color:
	if river_name.contains("Иртыш"):
		return irtysh_color

	return om_color


func _get_map_projection() -> Dictionary:
	if not FileAccess.file_exists(DISTRICTS_PATH):
		return {}

	var file := FileAccess.open(DISTRICTS_PATH, FileAccess.READ)

	if file == null:
		return {}

	var parsed = JSON.parse_string(file.get_as_text())

	if not parsed is Dictionary:
		return {}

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
		return {}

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

	var source_size := Vector2(max_x - min_x, max_y - min_y)

	if source_size.x <= 0.0 or source_size.y <= 0.0:
		return {}

	var available_size := map_size - Vector2(240.0, 240.0)

	var scale_factor := minf(
		available_size.x / source_size.x,
		available_size.y / source_size.y
	)

	var map_offset := (map_size - source_size * scale_factor) / 2.0

	return {
		"min_x": min_x,
		"max_y": max_y,
		"longitude_correction": longitude_correction,
		"scale_factor": scale_factor,
		"map_offset": map_offset
	}


func _get_polygons(geometry: Dictionary) -> Array:
	var geometry_type := str(geometry.get("type", ""))
	var coordinates = geometry.get("coordinates", [])

	if geometry_type == "Polygon":
		return [coordinates]

	if geometry_type == "MultiPolygon":
		return coordinates

	return []


func _get_lines(geometry: Dictionary) -> Array:
	var geometry_type := str(geometry.get("type", ""))
	var coordinates = geometry.get("coordinates", [])

	if geometry_type == "LineString":
		return [coordinates]

	if geometry_type == "MultiLineString":
		return coordinates

	return []


func _project_points(
	points: Array,
	projection: Dictionary
) -> PackedVector2Array:
	var result := PackedVector2Array()

	var min_x: float = projection["min_x"]
	var max_y: float = projection["max_y"]
	var longitude_correction: float = projection["longitude_correction"]
	var scale_factor: float = projection["scale_factor"]
	var map_offset: Vector2 = projection["map_offset"]

	for point in points:
		var longitude := float(point[0]) * longitude_correction
		var latitude := float(point[1])

		var x := (longitude - min_x) * scale_factor
		var y := (max_y - latitude) * scale_factor

		result.append(Vector2(x, y) + map_offset)

	return result


func _draw() -> void:
	for river in rivers:
		for polygon in river["polygons"]:
			draw_colored_polygon(
				polygon,
				river_bank_color
			)
