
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

@export_group("City lights")
@export var lights_enabled: bool = false
@export_range(10, 80, 1) var light_spacing: int = 24
@export_range(1.0, 5.0, 0.5) var light_size: float = 1.8
@export_range(10, 100, 5) var offroad_light_spacing: int = 25

var districts: Array[Dictionary] = []
var district_lines: Array[Line2D] = []

var selected_district_name: String = ""
var selected_lines: Array[Line2D] = []

var lights_overlay: RoadLightsOverlay

const DISTRICT_COLORS = {
	"Центральный": Color("#345D70"),
	"Кировский": Color("#3D6878"),
	"Ленинский": Color("#38576D"),
	"Октябрьский": Color("#426477"),
	"Советский": Color("#345264")
}

const DISTRICTS_PATH := "res://data/districts/omsk_districts.geojson"

const LIGHT_LOW_DENSITY := 0.15
const LIGHT_MEDIUM_DENSITY := 0.50
const LIGHT_HIGH_DENSITY := 0.90

const LIGHT_COLOR := Color("#FFD36A")
const LIGHT_GLOW_COLOR := Color("#FFB83F")


func _ready() -> void:
	lights_overlay = RoadLightsOverlay.new()
	lights_overlay.name = "RoadLightsOverlay"
	lights_overlay.z_index = 20
	lights_overlay.z_as_relative = false
	add_child(lights_overlay)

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
			"color": _get_district_color(district_name),
			"lighting_level": "unknown",
			"lights": []
		})

	# Генерируем постоянные координаты огней.
	_create_district_lines()

# Генерируем огни вдоль дорог после загрузки всех узлов карты.
	call_deferred("_generate_road_lights")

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
		if lights_overlay != null:
			lights_overlay.refresh()
	queue_redraw()


# Генерация огней внутри геометрии одного округа.
func _generate_district_lights(
	district: Dictionary,
	spacing: float = -1.0
) -> Array:
	var result: Array = []

	var polygons: Array = district["polygons"]

	if polygons.is_empty():
		return result

	var min_x: float = INF
	var max_x: float = -INF
	var min_y: float = INF
	var max_y: float = -INF

	for polygon in polygons:
		var outer: PackedVector2Array = polygon["outer"]

		for point in outer:
			min_x = minf(min_x, point.x)
			max_x = maxf(max_x, point.x)
			min_y = minf(min_y, point.y)
			max_y = maxf(max_y, point.y)

	if min_x >= max_x or min_y >= max_y:
		return result

	var rng := RandomNumberGenerator.new()
	rng.seed = hash(str(district["name"]))

	var step := maxf(
		spacing if spacing > 0.0 else float(light_spacing),
		15.0
	)

	var x := min_x
	while x <= max_x:
		var y := min_y

		while y <= max_y:
			var point := Vector2(
				x + rng.randf_range(-step * 0.35, step * 0.35),
				y + rng.randf_range(-step * 0.35, step * 0.35)
			)

			if _is_point_in_district(point, district):
				result.append({
					"position": point,
					"type": "offroad",
					"threshold": rng.randf(),
					"size": rng.randf_range(0.7, 1.3),
					"brightness": rng.randf_range(0.65, 1.0)
				})

			y += step

		x += step

	print(
		"Огней сгенерировано для округа ",
		district["name"],
		": ",
		result.size()
	)

	return result


# Генерация огней вдоль реальной дорожной сети.
func _generate_road_lights() -> void:
	var road_map := get_parent().get_node_or_null("RoadMap") as RoadMap

	if road_map == null:
		push_error("DistrictMap: не найден узел RoadMap")
		return

	if road_map.roads.is_empty():
		push_error("DistrictMap: дорожная сеть пуста")
		return

	# Очищаем старые огни.
	var used_positions: Array[Dictionary] = []

	for i in range(districts.size()):
		var district: Dictionary = districts[i]
		district["lights"] = []
		districts[i] = district
		used_positions.append({})

	var rng := RandomNumberGenerator.new()
	rng.seed = hash("OmskRoadLights")

	var total_lights := 0

	for road in road_map.roads:
		var points: PackedVector2Array = road["points"]
		var road_type: String = str(road["type"])

		if points.size() < 2:
			continue

		var spacing := _get_road_light_spacing(road_type)
		var distance_until_next := spacing

		for point_index in range(1, points.size()):
			var start_point := points[point_index - 1]
			var end_point := points[point_index]

			var segment_length := start_point.distance_to(end_point)

			if segment_length <= 0.001:
				continue

			var travelled := 0.0

			while travelled + distance_until_next <= segment_length:
				travelled += distance_until_next

				var road_position := start_point.lerp(
					end_point,
					travelled / segment_length
				)

				# Переводим координаты из RoadMap в DistrictMap.
				var map_position := to_local(
					road_map.to_global(road_position)
				)

				var district_index := _find_district_index(map_position)

				if district_index >= 0:
					var cell_key := (
						str(roundi(map_position.x / 10.0))
						+ ":"
						+ str(roundi(map_position.y / 10.0))
					)

					var used: Dictionary = used_positions[district_index]

					if not used.has(cell_key):
						used[cell_key] = true
						used_positions[district_index] = used

						var district: Dictionary = districts[district_index]
						var lights: Array = district["lights"]

						lights.append({
							"position": map_position,
							"type": "road",
							"threshold": rng.randf(),
							"size": rng.randf_range(0.7, 1.3),
							"brightness": rng.randf_range(0.65, 1.0)
						})

						district["lights"] = lights
						districts[district_index] = district

						total_lights += 1

				distance_until_next = spacing

			distance_until_next -= segment_length - travelled


# Добавляем дополнительные огни внутри кварталов.

	# Добавляем дополнительные огни внутри кварталов.
	var offroad_total := 0

	for i in range(districts.size()):
		var district: Dictionary = districts[i]

		var extra_lights := _generate_district_lights(
			district,
			float(offroad_light_spacing)
		)

		var combined_lights: Array = district["lights"]

		for light in extra_lights:
			var position: Vector2 = light["position"]
			var too_close := false

			# Не размещаем дополнительные фонари непосредственно возле дорог.
			if _is_near_road(position, road_map, 12.0):
				continue

			# Проверяем, нет ли рядом другого фонаря.
			for existing_light in combined_lights:
				var existing_position: Vector2 = existing_light["position"]

				if position.distance_to(existing_position) < 14.0:
					too_close = true
					break

			if too_close:
				continue

			var extra_light: Dictionary = light.duplicate()

			# Дополнительные огни немного слабее основных.
			extra_light["size"] = float(extra_light["size"]) * 0.85
			extra_light["brightness"] = float(extra_light["brightness"]) * 0.85

			combined_lights.append(extra_light)
			offroad_total += 1

		district["lights"] = combined_lights
		districts[i] = district

	print("Дополнительных огней вне дорог: ", offroad_total)



	for district in districts:
		print(
			"Огней вдоль дорог для округа ",
			district["name"],
			": ",
			district["lights"].size()
		)

	print("Всего огней вдоль дорог: ", total_lights)

	if lights_overlay != null:
		lights_overlay.configure(
			districts,
			lights_enabled,
			light_size
	)
	
	queue_redraw()


# Проверяем, находится ли точка слишком близко к любой дороге.
func _is_near_road(
	point: Vector2,
	road_map: RoadMap,
	min_distance: float
) -> bool:
	# Переводим координату в локальную систему RoadMap.
	var road_point := road_map.to_local(to_global(point))
	var min_distance_squared := min_distance * min_distance

	for road in road_map.roads:
		var points: PackedVector2Array = road["points"]

		for i in range(1, points.size()):
			var start_point: Vector2 = points[i - 1]
			var end_point: Vector2 = points[i]

			var segment := end_point - start_point
			var segment_length_squared := segment.length_squared()

			if segment_length_squared <= 0.001:
				continue

			var t := clampf(
				(road_point - start_point).dot(segment)
				/ segment_length_squared,
				0.0,
				1.0
			)

			var closest_point := start_point + segment * t

			if road_point.distance_squared_to(closest_point) < min_distance_squared:
				return true

	return false


# Расстояние между огнями в зависимости от типа дороги.
func _get_road_light_spacing(road_type: String) -> float:
	match road_type:
		"trunk":
			return float(light_spacing) * 1.35
		"primary":
			return float(light_spacing) * 1.15
		"secondary":
			return float(light_spacing)
		"tertiary":
			return float(light_spacing) * 0.85
		"residential", "unclassified", "living_street":
			return float(light_spacing) * 0.75
		"service":
			return float(light_spacing) * 0.65

	return float(light_spacing)


# Определяем округ, которому принадлежит точка.
func _find_district_index(point: Vector2) -> int:
	for i in range(districts.size()):
		var district: Dictionary = districts[i]

		if _is_point_in_district(point, district):
			return i

	return -1


func _get_light_density(level: String) -> float:
	match level:
		"low":
			return LIGHT_LOW_DENSITY
		"medium":
			return LIGHT_MEDIUM_DENSITY
		"high":
			return LIGHT_HIGH_DENSITY
		_:
			return 0.0


func set_lights_enabled(enabled: bool) -> void:
	lights_enabled = enabled

	if lights_overlay != null:
		lights_overlay.configure(
			districts,
			lights_enabled,
			light_size
		)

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
	# Сначала рисуем заливки округов.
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

	for i in range(districts.size() - 1, -1, -1):
		var district: Dictionary = districts[i]

		if _is_point_in_district(mouse_position, district):
			_select_district(district)
			return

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
