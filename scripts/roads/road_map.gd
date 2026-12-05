
extends Node2D
class_name RoadMap

@export var map_size: Vector2 = Vector2(2600, 1800)

@export_group("Road widths")
@export var trunk_width: float = 3.2
@export var primary_width: float = 2.2
@export var secondary_width: float = 1.3

@export_group("Road colors")
@export var trunk_color: Color = Color("#A5C5D2")
@export var primary_color: Color = Color("#7899A9")
@export var secondary_color: Color = Color("#526D7B")

@export_group("Traffic")

@export_enum(
	"Без пробок",
	"Низкая",
	"Средняя",
	"Высокая"
)
var congestion_level: int = 0

var congestion_low_color: Color = Color("#2D9B83")
var congestion_medium_color: Color = Color("#D6A52C")
var congestion_high_color: Color = Color("#D45B55")

const DISTRICTS_PATH := "res://data/districts/omsk_districts.geojson"
const ROADS_PATH := "res://data/roads/omsk_roads.geojson"

var roads: Array[Dictionary] = []
var road_lines: Array[Line2D] = []


func _ready() -> void:
	load_roads()


func load_roads() -> void:
	_clear_road_lines()

	var projection := _get_map_projection()

	if projection.is_empty():
		push_error("RoadMap: не удалось определить проекцию карты")
		return

	if not FileAccess.file_exists(ROADS_PATH):
		push_error("RoadMap: не найден файл " + ROADS_PATH)
		return

	var file := FileAccess.open(ROADS_PATH, FileAccess.READ)

	if file == null:
		push_error("RoadMap: не удалось открыть GeoJSON")
		return

	var parsed = JSON.parse_string(file.get_as_text())

	if not parsed is Dictionary:
		push_error("RoadMap: некорректный GeoJSON")
		return

	var features: Array = parsed.get("features", [])
	var unique_roads: Dictionary = {}

	for feature in features:
		if not feature is Dictionary:
			continue

		var properties: Dictionary = feature.get("properties", {})
		var geometry: Dictionary = feature.get("geometry", {})

		var highway_type := str(properties.get("highway", ""))

		var supported_types := [
			"trunk",
			"primary",
			"secondary",
			"tertiary",
			"residential",
			"unclassified",
			"living_street",
			"service"
		]

		if not supported_types.has(highway_type):
			continue

		var road_name := str(properties.get("name", ""))

		for road_points in _get_lines(geometry):
			var projected_line := _project_points(
				road_points,
				projection
			)

			if projected_line.size() < 2:
				continue

			var line_key := _make_line_key(projected_line)

			var road_data := {
				"points": projected_line,
				"type": highway_type,
				"name": road_name,
				"width": _get_road_width(highway_type)
			}

			if not unique_roads.has(line_key):
				unique_roads[line_key] = road_data
			else:
				var existing: Dictionary = unique_roads[line_key]

				if _get_road_priority(highway_type) > _get_road_priority(existing["type"]):
					unique_roads[line_key] = road_data



	roads.clear()

	for road in unique_roads.values():
		roads.append(road)

	roads.sort_custom(
		func(a: Dictionary, b: Dictionary) -> bool:
			return _get_road_priority(a["type"]) < _get_road_priority(b["type"])
	)

	_create_road_lines()

	var road_type_counts := {}

	for road in roads:
		var road_type: String = road["type"]

		if not road_type_counts.has(road_type):
			road_type_counts[road_type] = 0

		road_type_counts[road_type] += 1

	print("Распределение дорог по типам:")

	for road_type in road_type_counts:
		print(road_type, ": ", road_type_counts[road_type])

	print("Загружено дорожных участков: ", roads.size())
	print("Создано линий дорог: ", road_lines.size())


func _clear_road_lines() -> void:
	for road_line in road_lines:
		if is_instance_valid(road_line):
			remove_child(road_line)
			road_line.queue_free()

	road_lines.clear()


func _create_road_lines() -> void:
	for road in roads:
		var points: PackedVector2Array = road["points"]
		var road_type: String = road["type"]

		var road_line := Line2D.new()

		road_line.name = "Road_" + road_type
		road_line.points = points
		road_line.width = _get_road_width(road_type)
		road_line.default_color = _get_road_color(road_type)

		road_line.joint_mode = Line2D.LINE_JOINT_ROUND
		road_line.begin_cap_mode = Line2D.LINE_CAP_ROUND
		road_line.end_cap_mode = Line2D.LINE_CAP_ROUND

		road_line.antialiased = true
		road_line.z_index = _get_road_priority(road_type)

		road_line.set_meta("road_type", road_type)

		add_child(road_line)
		road_lines.append(road_line)


func update_road_colors() -> void:
	for line in road_lines:
		if not is_instance_valid(line):
			continue

		var road_type: String = line.get_meta("road_type", "secondary")
		line.default_color = _get_road_color(road_type)

	queue_redraw()


func set_congestion_level(level: int) -> void:
	congestion_level = clampi(level, 0, 3)
	update_road_colors()

	print("Уровень загруженности дорог: ", congestion_level)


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


func _get_road_priority(highway_type: String) -> int:
	match highway_type:
		"service":
			return 0
		"residential", "unclassified", "living_street":
			return 1
		"tertiary":
			return 2
		"secondary":
			return 3
		"primary":
			return 4
		"trunk":
			return 5

	return 0


func _get_road_width(highway_type: String) -> float:
	match highway_type:
		"trunk":
			return 3.2
		"primary":
			return 2.2
		"secondary":
			return 1.3
		"tertiary":
			return 0.9
		"residential", "unclassified", "living_street":
			return 0.65
		"service":
			return 0.4

	return 0.5


func _get_road_color(highway_type: String) -> Color:
	# Обычный режим без отображения пробок.
	if congestion_level == 0:
		match highway_type:
			"trunk":
				return trunk_color
			"primary":
				return primary_color
			"secondary":
				return secondary_color
			"tertiary":
				return secondary_color.darkened(0.1)
			"residential", "unclassified", "living_street", "service":
				return secondary_color.darkened(0.25)

		return secondary_color

	# Выбираем цвет по уровню загруженности.
	var traffic_color: Color

	match congestion_level:
		1:
			traffic_color = congestion_low_color
		2:
			traffic_color = congestion_medium_color
		3:
			traffic_color = congestion_high_color
		_:
			traffic_color = secondary_color

	# Сохраняем визуальную иерархию дорог.
	match highway_type:
		"trunk":
			return traffic_color
		"primary":
			return traffic_color.darkened(0.07)
		"secondary":
			return traffic_color.darkened(0.15)
		"tertiary":
			return traffic_color.darkened(0.23)
		"residential", "unclassified", "living_street":
			return traffic_color.darkened(0.30)
		"service":
			return traffic_color.darkened(0.38)

	return traffic_color.darkened(0.15)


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

	var source_size := Vector2(
		max_x - min_x,
		max_y - min_y
	)

	if source_size.x <= 0.0 or source_size.y <= 0.0:
		return {}

	var available_size := map_size - Vector2(240.0, 240.0)

	var scale_factor := minf(
		available_size.x / source_size.x,
		available_size.y / source_size.y
	)

	var map_offset := (
		map_size - source_size * scale_factor
	) / 2.0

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
