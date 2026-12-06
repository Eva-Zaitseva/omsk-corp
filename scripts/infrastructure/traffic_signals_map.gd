extends Node2D
class_name TrafficSignalsMap

signal signal_selected(signal_id: String, longitude: float, latitude: float)
signal signal_deselected
signal signals_visibility_changed(is_visible: bool)

@export var data_path: String = "res://data/infrastructure/omsk_traffic_signals.geojson"
@export var road_map_path: NodePath = NodePath("../RoadMap")

@export_group("Appearance")
@export var signal_color: Color = Color("#F4C95D")
@export var selected_color: Color = Color("#FFFFFF")
@export var outline_color: Color = Color("#263746")
@export var marker_radius: float = 1.0

@export_group("Interface")
@export var signals_visible: bool = true

var road_map: RoadMap
var signals: Array[Dictionary] = []
var selected_signal_id: String = ""

var info_layer: CanvasLayer
var info_panel: PanelContainer
var info_label: Label

var toggle_button: Button


func _ready() -> void:
	z_index = 30
	z_as_relative = false

	road_map = get_node_or_null(road_map_path) as RoadMap

	_create_info_panel()
	_create_toggle_button()

	call_deferred("load_signals")



func load_signals() -> void:
	if road_map == null:
		road_map = get_node_or_null(road_map_path) as RoadMap

	if road_map == null:
		push_error("TrafficSignalsMap: не найден RoadMap")
		return

	if not FileAccess.file_exists(data_path):
		push_error("TrafficSignalsMap: не найден файл " + data_path)
		return

	var file := FileAccess.open(data_path, FileAccess.READ)

	if file == null:
		push_error("TrafficSignalsMap: не удалось открыть файл данных")
		return

	var parsed = JSON.parse_string(file.get_as_text())
	file.close()

	if parsed == null:
		push_error("TrafficSignalsMap: ошибка чтения JSON")
		return

	var source_items: Array = []
	var skipped_count := 0

	# --------------------------------------------------------
	# GEOJSON: FeatureCollection
	# --------------------------------------------------------

	if parsed is Dictionary and parsed.get("type", "") == "FeatureCollection":
		var features = parsed.get("features", [])

		if not features is Array:
			push_error("TrafficSignalsMap: некорректный массив features")
			return

		for feature in features:
			if not feature is Dictionary:
				skipped_count += 1
				continue

			var geometry = feature.get("geometry", {})

			if not geometry is Dictionary:
				skipped_count += 1
				continue

			if geometry.get("type", "") != "Point":
				skipped_count += 1
				continue

			var coordinates = geometry.get("coordinates", [])

			if not coordinates is Array or coordinates.size() < 2:
				skipped_count += 1
				continue

			var properties = feature.get("properties", {})

			if not properties is Dictionary:
				properties = {}

			var signal_id := str(
				properties.get("@id", "")
			)

			if signal_id.is_empty():
				signal_id = str(
					properties.get("osm_id", "")
				)

			if signal_id.is_empty():
				signal_id = str(
					feature.get("id", "")
				)

			var longitude := float(coordinates[0])
			var latitude := float(coordinates[1])

			if signal_id.is_empty():
				signal_id = "signal_%.7f_%.7f" % [
					longitude,
					latitude
				]

			source_items.append({
				"id": signal_id,
				"lon": longitude,
				"lat": latitude
			})

	# --------------------------------------------------------
	# ОДИНОЧНЫЙ GEOJSON FEATURE
	# --------------------------------------------------------

	elif parsed is Dictionary and parsed.get("type", "") == "Feature":
		var geometry = parsed.get("geometry", {})

		if geometry is Dictionary and geometry.get("type", "") == "Point":
			var coordinates = geometry.get("coordinates", [])

			if coordinates is Array and coordinates.size() >= 2:
				var properties = parsed.get("properties", {})

				if not properties is Dictionary:
					properties = {}

				var signal_id := str(properties.get("@id", ""))

				if signal_id.is_empty():
					signal_id = str(properties.get("osm_id", ""))

				if signal_id.is_empty():
					signal_id = str(parsed.get("id", ""))

				var longitude := float(coordinates[0])
				var latitude := float(coordinates[1])

				if signal_id.is_empty():
					signal_id = "signal_%.7f_%.7f" % [
						longitude,
						latitude
					]

				source_items.append({
					"id": signal_id,
					"lon": longitude,
					"lat": latitude
				})
			else:
				skipped_count += 1
		else:
			skipped_count += 1

	# --------------------------------------------------------
	# СТАРЫЕ ФОРМАТЫ: ARRAY И OVERPASS JSON
	# --------------------------------------------------------

	elif parsed is Array:
		source_items = parsed

	elif parsed is Dictionary and parsed.has("elements"):
		var elements = parsed.get("elements", [])

		if elements is Array:
			source_items = elements
		else:
			push_error("TrafficSignalsMap: некорректный массив elements")
			return

	else:
		push_error("TrafficSignalsMap: неподдерживаемый формат GeoJSON/JSON")
		return

	# --------------------------------------------------------
	# ПРОЕКЦИЯ И ЗАГРУЗКА СВЕТОФОРОВ
	# --------------------------------------------------------

	var projection: Dictionary = road_map._get_map_projection()

	signals.clear()

	var seen_ids: Dictionary = {}
	var seen_positions: Dictionary = {}

	for item in source_items:
		if not item is Dictionary:
			skipped_count += 1
			continue

		if item.has("type") and str(item["type"]) != "node":
			continue

		if not item.has("lon") or not item.has("lat"):
			skipped_count += 1
			continue

		var longitude := float(item["lon"])
		var latitude := float(item["lat"])

		var signal_id := str(item.get("id", ""))

		if signal_id.is_empty():
			signal_id = "signal_%.7f_%.7f" % [
				longitude,
				latitude
			]

		# Убираем дубликаты по ID.
		if seen_ids.has(signal_id):
			continue

		# Убираем дубликаты по координатам.
		var position_key := "%.7f_%.7f" % [
			longitude,
			latitude
		]

		if seen_positions.has(position_key):
			continue

		var geographic_point := [[longitude, latitude]]

		var projected := road_map._project_points(
			geographic_point,
			projection
		)

		if projected.is_empty():
			skipped_count += 1
			continue

		seen_ids[signal_id] = true
		seen_positions[position_key] = true

		signals.append({
			"id": signal_id,
			"longitude": longitude,
			"latitude": latitude,
			"position": projected[0]
		})

	_update_toggle_button()
	queue_redraw()

	print("--------------------------------")
	print("Загружено светофоров: ", signals.size())
	print("Пропущено записей: ", skipped_count)
	print("--------------------------------")



func _draw() -> void:
	if not signals_visible:
		return

	for signal_data in signals:
		var position: Vector2 = signal_data["position"]
		var is_selected := str(signal_data["id"]) == selected_signal_id

		draw_circle(
			position,
			marker_radius + 1.0,
			outline_color
		)

		draw_circle(
			position,
			marker_radius,
			selected_color if is_selected else signal_color
		)


func select_signal_at(global_position: Vector2) -> bool:
	if not signals_visible:
		return false

	var local_position := to_local(global_position)
	var camera := get_viewport().get_camera_2d()
	var zoom := 1.0

	if camera != null:
		zoom = maxf(camera.zoom.x, 0.01)

	var hit_radius := 13.0 / zoom
	var nearest_signal: Dictionary = {}
	var nearest_distance := hit_radius

	for signal_data in signals:
		var position: Vector2 = signal_data["position"]
		var distance := local_position.distance_to(position)

		if distance <= nearest_distance:
			nearest_distance = distance
			nearest_signal = signal_data

	if nearest_signal.is_empty():
		clear_signal_selection()
		return false

	selected_signal_id = str(nearest_signal["id"])

	signal_selected.emit(
		selected_signal_id,
		float(nearest_signal["longitude"]),
		float(nearest_signal["latitude"])
	)

	_update_info_panel(nearest_signal)
	queue_redraw()

	return true


func clear_signal_selection() -> void:
	if selected_signal_id.is_empty():
		return

	selected_signal_id = ""

	if info_panel != null:
		info_panel.visible = false

	signal_deselected.emit()
	queue_redraw()


func set_signals_visible(enabled: bool) -> void:
	if signals_visible == enabled:
		return

	signals_visible = enabled

	if not signals_visible:
		clear_signal_selection()

		if info_panel != null:
			info_panel.visible = false

	_update_toggle_button()
	queue_redraw()

	signals_visibility_changed.emit(signals_visible)


func _create_toggle_button() -> void:
	toggle_button = Button.new()
	toggle_button.name = "TrafficSignalsToggle"

	toggle_button.anchor_left = 1.0
	toggle_button.anchor_right = 1.0
	toggle_button.anchor_top = 0.0
	toggle_button.anchor_bottom = 0.0

	toggle_button.offset_left = -250
	toggle_button.offset_right = -24
	toggle_button.offset_top = 84
	toggle_button.offset_bottom = 128

	toggle_button.add_theme_font_size_override("font_size", 14)
	toggle_button.add_theme_color_override(
		"font_color",
		Color("#E6F2F7")
	)

	var normal_style := StyleBoxFlat.new()
	normal_style.bg_color = Color("#172631")
	normal_style.border_color = Color("#54798A")
	normal_style.set_border_width_all(1)
	normal_style.set_corner_radius_all(5)
	normal_style.content_margin_left = 12
	normal_style.content_margin_right = 12

	var hover_style := normal_style.duplicate() as StyleBoxFlat
	hover_style.bg_color = Color("#243B49")
	hover_style.border_color = Color("#75B8D0")

	var pressed_style := normal_style.duplicate() as StyleBoxFlat
	pressed_style.bg_color = Color("#304D5D")

	toggle_button.add_theme_stylebox_override("normal", normal_style)
	toggle_button.add_theme_stylebox_override("hover", hover_style)
	toggle_button.add_theme_stylebox_override("pressed", pressed_style)

	toggle_button.pressed.connect(_on_toggle_button_pressed)

	info_layer.add_child(toggle_button)

	_update_toggle_button()


func _on_toggle_button_pressed() -> void:
	set_signals_visible(not signals_visible)


func _update_toggle_button() -> void:
	if toggle_button == null:
		return

	var status := "ВКЛ" if signals_visible else "ВЫКЛ"

	toggle_button.text = "СВЕТОФОРЫ  ·  " + status

	if signals_visible:
		toggle_button.modulate = Color.WHITE
	else:
		toggle_button.modulate = Color("#8999A3")


func _create_info_panel() -> void:
	info_layer = CanvasLayer.new()
	info_layer.name = "TrafficSignalInfoLayer"
	info_layer.layer = 10
	add_child(info_layer)

	info_panel = PanelContainer.new()
	info_panel.name = "TrafficSignalInfo"
	info_panel.position = Vector2(24, 300)
	info_panel.custom_minimum_size = Vector2(280, 0)
	info_panel.visible = false
	info_layer.add_child(info_panel)

	var style := StyleBoxFlat.new()
	style.bg_color = Color("#172631")
	style.border_color = Color("#54798A")
	style.set_border_width_all(1)
	style.set_corner_radius_all(6)
	style.content_margin_left = 14
	style.content_margin_right = 14
	style.content_margin_top = 10
	style.content_margin_bottom = 10

	info_panel.add_theme_stylebox_override("panel", style)

	info_label = Label.new()
	info_label.add_theme_color_override(
		"font_color",
		Color("#E6F2F7")
	)
	info_label.add_theme_font_size_override("font_size", 15)

	info_panel.add_child(info_label)


func _update_info_panel(signal_data: Dictionary) -> void:
	var signal_id := str(signal_data["id"])
	var longitude := float(signal_data["longitude"])
	var latitude := float(signal_data["latitude"])

	info_label.text = (
		"СВЕТОФОР\n"
		+ signal_id
		+ "\n\n"
		+ "Долгота: %.7f\n" % longitude
		+ "Широта: %.7f" % latitude
	)

	info_panel.visible = true
