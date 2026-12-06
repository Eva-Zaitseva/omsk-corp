
extends Node2D
class_name RoadMap

signal street_selected(street_name: String, level: int)
signal street_deselected

var selected_street_name: String = ""

# Индивидуальные уровни пробок для улиц.
# Если улицы нет в словаре, используется общий уровень.
var street_congestion: Dictionary = {}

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

@export_range(0, 10, 1)
var congestion_level: int = 0

var congestion_low_color: Color = Color("#2D9B83")
var congestion_medium_color: Color = Color("#D6A52C")
var congestion_high_color: Color = Color("#D45B55")

const DISTRICTS_PATH := "res://data/districts/omsk_districts.geojson"
const ROADS_PATH := "res://data/roads/omsk_roads.geojson"

var roads: Array[Dictionary] = []
var road_lines: Array[Line2D] = []

var selected_street_lines: Array[Line2D] = []


func _ready() -> void:
	load_roads()


func select_street_at(global_position: Vector2) -> bool:
	var mouse_position := to_local(global_position)
	var street_name := _find_nearest_street(mouse_position)

	if street_name.is_empty():
		_clear_street_selection()
		return false

	_select_street(street_name)
	return true


func _find_nearest_street(position: Vector2) -> String:
	var nearest_distance := INF
	var nearest_street := ""

	# Подбираем расстояние с учётом масштаба камеры.
	var tolerance := 12.0

	var camera := get_viewport().get_camera_2d()

	if camera != null:
		tolerance = maxf(2.0, 12.0 / camera.zoom.x)

	for road in roads:
		var road_name: String = str(road.get("name", "")).strip_edges()

		# У безымянных участков нет индивидуальной настройки.
		if road_name.is_empty():
			continue

		var points: PackedVector2Array = road["points"]

		for i in range(points.size() - 1):
			var closest_point := Geometry2D.get_closest_point_to_segment(
				position,
				points[i],
				points[i + 1]
			)

			var distance := position.distance_to(closest_point)

			if distance < nearest_distance and distance <= tolerance:
				nearest_distance = distance
				nearest_street = road_name

	return nearest_street


func _select_street(street_name: String) -> void:
	selected_street_name = street_name

	var level := _get_street_congestion_level(street_name)

	_highlight_street(street_name)

	print("Выбрана улица: ", street_name)
	print("Средняя загруженность: ", level, "/10")

	street_selected.emit(street_name, level)


func _get_street_congestion_level(street_name: String) -> int:
	# Индивидуальная настройка всегда имеет приоритет.
	if street_congestion.has(street_name):
		return int(street_congestion[street_name])

	var total_level := 0
	var segment_count := 0

	for road in roads:
		if str(road.get("name", "")).strip_edges() != street_name:
			continue

		total_level += int(road.get("traffic_level", congestion_level))
		segment_count += 1

	if segment_count == 0:
		return congestion_level

	return roundi(float(total_level) / float(segment_count))


func _clear_street_selection() -> void:
	if selected_street_name.is_empty():
		return

	selected_street_name = ""

	_clear_street_highlight()

	print("Выбор улицы сброшен")
	street_deselected.emit()


func _clear_street_highlight() -> void:
	for line in selected_street_lines:
		if is_instance_valid(line):
			line.queue_free()

	selected_street_lines.clear()


func _highlight_street(street_name: String) -> void:
	_clear_street_highlight()

	for road in roads:
		if str(road.get("name", "")) != street_name:
			continue

		var points: PackedVector2Array = road["points"]
		var road_type: String = str(road["type"])

		# Тонкий контур под основной линией.
		var outline := Line2D.new()
		outline.name = "SelectedStreetOutline"
		outline.points = points
		outline.width = _get_road_width(road_type) + 0.7
		outline.default_color = Color("#D5F5FF")

		outline.joint_mode = Line2D.LINE_JOINT_ROUND
		outline.begin_cap_mode = Line2D.LINE_CAP_ROUND
		outline.end_cap_mode = Line2D.LINE_CAP_ROUND
		outline.antialiased = true
		outline.z_index = 100
		outline.z_as_relative = false

		add_child(outline)
		selected_street_lines.append(outline)

		# Основная линия выделения.
		var highlight := Line2D.new()
		highlight.name = "SelectedStreet"
		highlight.points = points
		highlight.width = _get_road_width(road_type)
		highlight.default_color = Color("#54C9E8")

		highlight.joint_mode = Line2D.LINE_JOINT_ROUND
		highlight.begin_cap_mode = Line2D.LINE_CAP_ROUND
		highlight.end_cap_mode = Line2D.LINE_CAP_ROUND
		highlight.antialiased = true
		highlight.z_index = 101
		highlight.z_as_relative = false

		add_child(highlight)
		selected_street_lines.append(highlight)


func set_street_congestion_level(
	street_name: String,
	level: int
) -> void:
	if street_name.is_empty():
		return

	street_congestion[street_name] = clampi(level, 0, 10)

	update_road_colors()

	if selected_street_name == street_name:
		street_selected.emit(
			street_name,
			int(street_congestion[street_name])
		)

	print(
		"Загруженность улицы ",
		street_name,
		": ",
		street_congestion[street_name]
	)


func reset_street_congestion(street_name: String) -> void:
	if not street_congestion.has(street_name):
		return

	street_congestion.erase(street_name)
	update_road_colors()

	if selected_street_name == street_name:
		street_selected.emit(
			street_name,
			_get_street_congestion_level(street_name)
		)

	print("Сброшена загруженность улицы: ", street_name)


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
	# Сначала генерируем загруженность всех участков.
	_generate_traffic_distribution()

	for i in range(roads.size()):
		var road: Dictionary = roads[i]

		var points: PackedVector2Array = road["points"]
		var road_type: String = road["type"]
		var road_name: String = str(road.get("name", ""))
		var traffic_level: int = int(
			road.get("traffic_level", congestion_level)
		)

		var road_line := Line2D.new()

		road_line.name = "Road_" + road_type
		road_line.points = points
		road_line.width = _get_road_width(road_type)
		road_line.default_color = _get_road_color(
			road_type,
			road_name,
			traffic_level
		)

		road_line.joint_mode = Line2D.LINE_JOINT_ROUND
		road_line.begin_cap_mode = Line2D.LINE_CAP_ROUND
		road_line.end_cap_mode = Line2D.LINE_CAP_ROUND

		road_line.antialiased = true
		road_line.z_index = _get_road_priority(road_type)

		road_line.set_meta("road_type", road_type)
		road_line.set_meta("road_name", road_name)
		road_line.set_meta("traffic_level", traffic_level)

		add_child(road_line)
		road_lines.append(road_line)


func update_road_colors() -> void:
	for i in range(road_lines.size()):
		var line := road_lines[i]

		if not is_instance_valid(line):
			continue

		if i >= roads.size():
			continue

		var road: Dictionary = roads[i]

		var road_type := str(road.get("type", "secondary"))
		var road_name := str(road.get("name", ""))
		var traffic_level := int(
			road.get("traffic_level", congestion_level)
		)

		line.default_color = _get_road_color(
			road_type,
			road_name,
			traffic_level
		)

		line.set_meta("traffic_level", traffic_level)

	queue_redraw()


func _draw() -> void:
	for i in range(roads.size()):
		var road: Dictionary = roads[i]
		var traffic_level := int(road.get("traffic_level", 0))

		if traffic_level < 6:
			continue

		var points: PackedVector2Array = road["points"]
		if points.size() < 2:
			continue

		var road_type := str(road.get("type", "secondary"))
		var road_name := str(road.get("name", ""))

		var glow_color := _get_road_color(
			road_type,
			road_name,
			traffic_level
		)

		if traffic_level <= 7:
			glow_color.a = 0.07
		elif traffic_level <= 9:
			glow_color.a = 0.12
		else:
			glow_color.a = 0.18

		var glow_width := _get_road_width(road_type) + 2.0

		draw_polyline(
			points,
			glow_color,
			glow_width,
			true
		)


func set_congestion_level(level: int) -> void:
	congestion_level = clampi(level, 0, 10)

	_generate_traffic_distribution()
	update_road_colors()

	print(
		"Общая загруженность города: ",
		congestion_level,
		"/10"
	)

	# Обновляем информацию в панели, если улица выбрана.
	if not selected_street_name.is_empty():
		street_selected.emit(
			selected_street_name,
			_get_street_congestion_level(selected_street_name)
		)


func _generate_traffic_distribution() -> void:
	for i in range(roads.size()):
		var road: Dictionary = roads[i]
		var road_type := str(road.get("type", "residential"))
		var points: PackedVector2Array = road["points"]

		var traffic_level := 0

		if congestion_level > 0 and not points.is_empty():
			var center := Vector2.ZERO
			for point in points:
				center += point
			center /= float(points.size())

			var noise := _get_spatial_traffic_noise(center)

			var rng := RandomNumberGenerator.new()
			rng.seed = hash(
				_make_line_key(points) + "|" + str(congestion_level)
			)
			var local_variation := rng.randf_range(-0.5, 0.8)

			var road_bias := 0.0
			match road_type:
				"trunk":
					road_bias = 1.5
				"primary":
					road_bias = 1.0
				"secondary":
					road_bias = 0.5
				"tertiary":
					road_bias = 0.0
				"residential", "unclassified", "living_street":
					road_bias = -0.5
				"service":
					road_bias = -0.8

			var base_level := float(congestion_level)

			# При высоком уровне общего трафика сохраняем
			# заметные локальные различия.
			var spatial_effect := noise * lerpf(
				1.8,
				2.8,
				base_level / 10.0
			)

			var generated_level := (
				base_level
				+ spatial_effect
				+ local_variation
				+ road_bias
			)

			traffic_level = clampi(
				roundi(generated_level),
				0,
				10
			)

		road["traffic_level"] = traffic_level
		roads[i] = road


func _get_spatial_traffic_noise(position: Vector2) -> float:
	const CELL_SIZE := 220.0

	var grid_x := position.x / CELL_SIZE
	var grid_y := position.y / CELL_SIZE

	var x0 := floori(grid_x)
	var y0 := floori(grid_y)

	var x1 := x0 + 1
	var y1 := y0 + 1

	var tx := grid_x - float(x0)
	var ty := grid_y - float(y0)

	tx = tx * tx * (3.0 - 2.0 * tx)
	ty = ty * ty * (3.0 - 2.0 * ty)

	var top_left := _get_traffic_noise_point(x0, y0)
	var top_right := _get_traffic_noise_point(x1, y0)
	var bottom_left := _get_traffic_noise_point(x0, y1)
	var bottom_right := _get_traffic_noise_point(x1, y1)

	var top := lerpf(top_left, top_right, tx)
	var bottom := lerpf(bottom_left, bottom_right, tx)

	return lerpf(top, bottom, ty)


func _get_traffic_noise_point(x: int, y: int) -> float:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(str(x) + "_" + str(y) + "_OMSK_TRAFFIC")
	return rng.randf_range(-1.0, 1.0)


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


func _get_road_color(
	highway_type: String,
	road_name: String = "",
	generated_level: int = -1
) -> Color:
	var effective_level := congestion_level

	# Сначала проверяем индивидуальную настройку улицы.
	if not road_name.is_empty() and street_congestion.has(road_name):
		effective_level = int(street_congestion[road_name])

	# Если индивидуальной настройки нет, берём уровень участка.
	elif generated_level >= 0:
		effective_level = generated_level

	effective_level = clampi(effective_level, 0, 10)

	# Нулевой уровень — обычная палитра дорог.
	if effective_level == 0:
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

	var traffic_color: Color

	if effective_level <= 3:
		traffic_color = congestion_low_color.lerp(
			congestion_medium_color,
			float(effective_level - 1) / 2.0
		)
	elif effective_level <= 6:
		traffic_color = congestion_medium_color.lerp(
			Color("#E58A36"),
			float(effective_level - 3) / 3.0
		)
	else:
		traffic_color = Color("#E58A36").lerp(
			congestion_high_color,
			float(effective_level - 6) / 4.0
		)

	# Небольшая визуальная разница между типами дорог.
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
