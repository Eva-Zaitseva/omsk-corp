
extends Node2D
class_name MapThemeController

signal theme_changed(is_day: bool)

enum ThemeMode {
	DAY,
	NIGHT
}

@export_group("Theme")
@export var current_theme: ThemeMode = ThemeMode.NIGHT

@export_group("Scene references")
@export var background_path: NodePath = NodePath("MapBackground")
@export var rivers_path: NodePath = NodePath("RiverMap")
@export var districts_path: NodePath = NodePath("DistrictMap")
@export var roads_path: NodePath = NodePath("RoadMap")

var background: MapBackground
var rivers: RiverMap
var districts: DistrictMap
var roads: RoadMap

var traffic_signals: TrafficSignalsMap

var layers_panel: PanelContainer

var roads_toggle: CheckButton
var rivers_toggle: CheckButton
var signals_toggle: CheckButton
var lights_toggle: CheckButton

var city_lights_visible: bool = true

var theme_button: Button

var district_panel: PanelContainer
var district_name_label: Label
var lighting_label: Label
var streetlights_label: Label
var traffic_lights_label: Label

var traffic_panel: PanelContainer
var traffic_status_label: Label
var traffic_slider: HSlider

var street_panel: PanelContainer
var street_name_label: Label
var street_status_label: Label
var street_slider: HSlider

var selected_district_name: String = ""
var selected_street_name: String = ""

const DAY_PALETTE := {
	"background": Color("#E9EEF0"),
	"grid": Color("#D5DFE3"),
	"border": Color("#9BAEB6"),
	"corner": Color("#648A9A"),

	"river": Color("#6BA9C2"),
	"river_border": Color("#477F99"),
	"river_bank": Color("#A9C9D5"),

	"district_border": Color("#496A78"),
	"district_selection": Color("#087A9B"),
	"district_border_width": 2.5,

	"district_fill": [
		Color("#B6CDD5"),
		Color("#A7C2CC"),
		Color("#C3D6DC"),
		Color("#9FBCC8"),
		Color("#B2CBD4")
	],
	
	"lighting_low": Color(0.95, 0.83, 0.48, 0.25),
	"lighting_medium": Color(0.95, 0.78, 0.30, 0.42),
	"lighting_high": Color(0.98, 0.72, 0.12, 0.62),

	"trunk": Color("#536E7B"),
	"primary": Color("#748C97"),
	"secondary": Color("#A0B0B7"),
	"traffic_low": Color("#2D9B83"),
	"traffic_medium": Color("#D6A52C"),
	"traffic_high": Color("#D45B55")
}


const NIGHT_PALETTE := {
	"background": Color("#101820"),
	"grid": Color("#1B2B35"),
	"border": Color("#496171"),
	"corner": Color("#6C9EB5"),

	"river": Color("#398EAD"),
	"river_border": Color("#173A4B"),
	"river_bank": Color("#24566B"),

	"district_border": Color("#75B8D0"),
	"district_selection": Color("#D8F5FF"),
	"district_border_width": 2.0,

	"district_fill": [
		Color("#345D70"),
		Color("#3D6878"),
		Color("#38576D"),
		Color("#426477"),
		Color("#345264")
	],
	
	"lighting_low": Color(0.95, 0.75, 0.28, 0.25),
	"lighting_medium": Color(0.98, 0.72, 0.20, 0.42),
	"lighting_high": Color(1.0, 0.68, 0.10, 0.62),

	"trunk": Color("#A5C5D2"),
	"primary": Color("#7899A9"),
	"secondary": Color("#526D7B"),
	"traffic_low": Color("#43C6A5"),
	"traffic_medium": Color("#E7B84C"),
	"traffic_high": Color("#F06A67")
}


func _ready() -> void:
	background = get_node_or_null(background_path) as MapBackground
	rivers = get_node_or_null(rivers_path) as RiverMap
	districts = get_node_or_null(districts_path) as DistrictMap
	roads = get_node_or_null(roads_path) as RoadMap
	traffic_signals = get_node_or_null("TrafficSignalsMap") as TrafficSignalsMap

	if districts != null:
		districts.district_selected.connect(_on_district_selected)
		districts.district_deselected.connect(_on_district_deselected)

	if roads != null:
		roads.street_selected.connect(_on_street_selected)
		roads.street_deselected.connect(_on_street_deselected)

	# Убираем отдельную кнопку светофоров:
	# теперь ими управляет общая панель слоёв.
	if traffic_signals != null:
		if traffic_signals.toggle_button != null:
			traffic_signals.toggle_button.hide()

	_create_theme_button()
	_create_district_panel()
	_create_traffic_panel()
	_create_street_panel()
	_create_traffic_legend()
	_create_layers_panel()

	apply_theme()
	_update_layers_panel()


func _create_theme_button() -> void:
	var canvas := CanvasLayer.new()
	canvas.name = "ThemeUI"
	canvas.layer = 10
	add_child(canvas)

	theme_button = Button.new()
	theme_button.name = "ThemeButton"

	theme_button.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	theme_button.offset_left = -176
	theme_button.offset_top = 24
	theme_button.offset_right = -24
	theme_button.offset_bottom = 72

	theme_button.text = "ДЕНЬ"
	theme_button.tooltip_text = "Переключить дневную и ночную тему"
	theme_button.focus_mode = Control.FOCUS_NONE
	theme_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND

	# Основной стиль кнопки.
	var normal_style := StyleBoxFlat.new()
	normal_style.bg_color = Color("#203440")
	normal_style.border_color = Color("#52788A")
	normal_style.set_border_width_all(1)
	normal_style.set_corner_radius_all(6)
	normal_style.content_margin_left = 18
	normal_style.content_margin_right = 18
	normal_style.content_margin_top = 8
	normal_style.content_margin_bottom = 8

	# Стиль при наведении.
	var hover_style := StyleBoxFlat.new()
	hover_style.bg_color = Color("#2B4655")
	hover_style.border_color = Color("#75B8D0")
	hover_style.set_border_width_all(1)
	hover_style.set_corner_radius_all(6)

	# Стиль при нажатии.
	var pressed_style := StyleBoxFlat.new()
	pressed_style.bg_color = Color("#142630")
	pressed_style.border_color = Color("#75B8D0")
	pressed_style.set_border_width_all(1)
	pressed_style.set_corner_radius_all(6)

	theme_button.add_theme_stylebox_override("normal", normal_style)
	theme_button.add_theme_stylebox_override("hover", hover_style)
	theme_button.add_theme_stylebox_override("pressed", pressed_style)

	theme_button.add_theme_color_override(
		"font_color",
		Color("#C9DCE5")
	)

	theme_button.add_theme_color_override(
		"font_hover_color",
		Color("#FFFFFF")
	)

	theme_button.add_theme_color_override(
		"font_pressed_color",
		Color("#FFFFFF")
	)

	theme_button.add_theme_font_size_override("font_size", 15)

	theme_button.pressed.connect(_on_theme_button_pressed)

	canvas.add_child(theme_button)


func _on_theme_button_pressed() -> void:
	toggle_theme()


func _update_theme_button() -> void:
	if theme_button == null:
		return

	if is_day_mode():
		theme_button.text = "НОЧЬ"
	else:
		theme_button.text = "ДЕНЬ"


func toggle_theme() -> void:
	if current_theme == ThemeMode.DAY:
		current_theme = ThemeMode.NIGHT
	else:
		current_theme = ThemeMode.DAY

	apply_theme()


func set_day_mode() -> void:
	current_theme = ThemeMode.DAY
	apply_theme()


func set_night_mode() -> void:
	current_theme = ThemeMode.NIGHT
	apply_theme()


func is_day_mode() -> bool:
	return current_theme == ThemeMode.DAY


# Применяет результат игрового часа к карте:
# освещённость распределяется по округам, загруженность — по дорогам.
func apply_simulation(
	illumination: float,
	traffic_jam: float,
	hour: int
) -> void:
	# Освещённость: 0..1 -> уровень округа.
	var lighting_level := "unknown"

	if illumination >= 0.66:
		lighting_level = "high"
	elif illumination >= 0.33:
		lighting_level = "medium"
	elif illumination > 0.01:
		lighting_level = "low"

	if districts != null:
		for i in range(districts.districts.size()):
			var district: Dictionary = districts.districts[i]
			district["lighting_level"] = lighting_level
			districts.districts[i] = district

	# Загруженность: пробки 0..5 -> шкала 0..10.
	if roads != null:
		var jam_level := clampi(roundi(traffic_jam * 2.0), 0, 10)
		roads.set_congestion_level(jam_level)

	# День/ночь по часу: с 9 до 19 — день.
	var should_be_day := hour >= 9 and hour < 19

	if should_be_day != is_day_mode():
		current_theme = ThemeMode.DAY if should_be_day else ThemeMode.NIGHT

	apply_theme()
	_update_layers_panel()


func apply_theme() -> void:
	var palette: Dictionary

	if current_theme == ThemeMode.DAY:
		palette = DAY_PALETTE
	else:
		palette = NIGHT_PALETTE

	_apply_background(palette)
	_apply_rivers(palette)
	_apply_districts(palette)
	_apply_roads(palette)

	_update_theme_button()

	theme_changed.emit(is_day_mode())

	print(
		"Тема карты: ",
		"День" if is_day_mode() else "Ночь"
	)


func _apply_background(palette: Dictionary) -> void:
	if background == null:
		push_warning("MapThemeController: MapBackground не найден")
		return

	background.background_color = palette["background"]
	background.grid_color = palette["grid"]
	background.border_color = palette["border"]
	background.corner_color = palette["corner"]
	background.queue_redraw()


func _apply_rivers(palette: Dictionary) -> void:
	if rivers == null:
		push_warning("MapThemeController: RiverMap не найден")
		return

	rivers.irtysh_color = palette["river"]
	rivers.om_color = palette["river"]
	rivers.river_border_color = palette["river_border"]
	rivers.river_bank_color = palette["river_bank"]

	rivers.update_river_colors()


func _apply_districts(palette: Dictionary) -> void:
	if districts == null:
		push_warning("MapThemeController: DistrictMap не найден")
		return

	districts.background_color = palette["background"]
	districts.border_color = palette["district_border"]
	districts.border_width = palette["district_border_width"]
	districts.selection_color = palette["district_selection"]
	districts.set_lights_enabled(
		city_lights_visible and not is_day_mode()
	)

	var colors: Array = palette["district_fill"]

	var lighting_colors := {
		"low": palette["lighting_low"],
		"medium": palette["lighting_medium"],
		"high": palette["lighting_high"]
	}

	for i in range(districts.districts.size()):
		var district: Dictionary = districts.districts[i]

		var base_color: Color = colors[i % colors.size()]
		district["base_color"] = base_color

		var level := str(district.get("lighting_level", "unknown"))

		if lighting_colors.has(level):
			district["color"] = lighting_colors[level]
		else:
			district["color"] = base_color

		districts.districts[i] = district

	districts.update_district_colors()


func _apply_roads(palette: Dictionary) -> void:
	if roads == null:
		push_warning("MapThemeController: RoadMap не найден")
		return

	roads.trunk_color = palette["trunk"]
	roads.primary_color = palette["primary"]
	roads.secondary_color = palette["secondary"]

	roads.congestion_low_color = palette["traffic_low"]
	roads.congestion_medium_color = palette["traffic_medium"]
	roads.congestion_high_color = palette["traffic_high"]

	roads.update_road_colors()


func _input(event: InputEvent) -> void:
	# Переключение темы клавишей T.
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_T:
			toggle_theme()
		return

	if not event is InputEventMouseButton:
		return

	if event.button_index != MOUSE_BUTTON_LEFT or not event.pressed:
		return

	# Не обрабатываем нажатия на элементы интерфейса.
	if get_viewport().gui_get_hovered_control() != null:
		return

	var mouse_position := get_global_mouse_position()

	if traffic_signals != null and traffic_signals.select_signal_at(mouse_position):
		if districts != null:
			districts._clear_selection()

		get_viewport().set_input_as_handled()
		return

	# Сначала проверяем улицу.
	if roads != null and roads.select_street_at(mouse_position):
		if districts != null:
			districts._clear_selection()

		get_viewport().set_input_as_handled()
		return

	# Если улица не найдена, проверяем округ.
	if districts != null:
		districts.select_district_at(mouse_position)

	get_viewport().set_input_as_handled()


func _create_district_panel() -> void:
	var canvas := get_node_or_null("DistrictInfoUI") as CanvasLayer

	if canvas == null:
		canvas = CanvasLayer.new()
		canvas.name = "DistrictInfoUI"
		canvas.layer = 10
		add_child(canvas)

	district_panel = PanelContainer.new()
	district_panel.name = "DistrictInfoPanel"

	district_panel.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	district_panel.offset_left = 24
	district_panel.offset_top = -430
	district_panel.offset_right = 370
	district_panel.offset_bottom = -24

	var panel_style := StyleBoxFlat.new()
	panel_style.bg_color = Color("#152630")
	panel_style.border_color = Color("#52788A")
	panel_style.set_border_width_all(1)
	panel_style.set_corner_radius_all(8)
	panel_style.content_margin_left = 18
	panel_style.content_margin_right = 18
	panel_style.content_margin_top = 16
	panel_style.content_margin_bottom = 16

	district_panel.add_theme_stylebox_override(
		"panel",
		panel_style
	)

	canvas.add_child(district_panel)

	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 10)
	district_panel.add_child(content)

	var header := Label.new()
	header.text = "ИНФОРМАЦИЯ ОБ ОКРУГЕ"
	header.add_theme_font_size_override("font_size", 11)
	header.add_theme_color_override(
		"font_color",
		Color("#75B8D0")
	)
	content.add_child(header)

	district_name_label = Label.new()
	district_name_label.text = "Округ не выбран"
	district_name_label.add_theme_font_size_override("font_size", 21)
	district_name_label.add_theme_color_override(
		"font_color",
		Color("#E5F0F4")
	)
	content.add_child(district_name_label)

	var separator := HSeparator.new()
	content.add_child(separator)

	lighting_label = _create_info_label(
		"Освещённость: Нет данных"
	)
	content.add_child(lighting_label)
	
	var lighting_title := Label.new()
	
	lighting_title.text = "ИЗМЕНИТЬ УРОВЕНЬ ОСВЕЩЁННОСТИ"
	lighting_title.add_theme_font_size_override("font_size", 11)
	lighting_title.add_theme_color_override(
		"font_color",
		Color("#75B8D0")
)
	content.add_child(lighting_title)

	var lighting_buttons := HBoxContainer.new()
	lighting_buttons.add_theme_constant_override("separation", 6)
	content.add_child(lighting_buttons)

	var low_button := Button.new()
	low_button.text = "НИЗКИЙ"
	low_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	low_button.pressed.connect(_set_selected_lighting.bind("low"))
	lighting_buttons.add_child(low_button)

	var medium_button := Button.new()
	medium_button.text = "СРЕДНИЙ"
	medium_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	medium_button.pressed.connect(_set_selected_lighting.bind("medium"))
	lighting_buttons.add_child(medium_button)

	var high_button := Button.new()
	high_button.text = "ВЫСОКИЙ"
	high_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	high_button.pressed.connect(_set_selected_lighting.bind("high"))
	lighting_buttons.add_child(high_button)

	streetlights_label = _create_info_label(
			"Фонари: Нет данных"
		)
	content.add_child(streetlights_label)

	traffic_lights_label = _create_info_label(
		"Светофоры: Нет данных"
	)
	content.add_child(traffic_lights_label)

	var action_separator := HSeparator.new()
	content.add_child(action_separator)

	# Сброс освещённости выбранного округа.
	var reset_lighting_button := Button.new()
	reset_lighting_button.text = "СБРОСИТЬ ОСВЕЩЁННОСТЬ"
	reset_lighting_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	reset_lighting_button.pressed.connect(_reset_selected_lighting)
	content.add_child(reset_lighting_button)

	# Снятие выделения с округа.
	var deselect_button := Button.new()
	deselect_button.text = "СНЯТЬ ВЫДЕЛЕНИЕ"
	deselect_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	deselect_button.pressed.connect(_clear_district_selection)
	content.add_child(deselect_button)

	# Полный сброс карты.
	var reset_all_button := Button.new()
	reset_all_button.text = "СБРОСИТЬ ВСЁ"
	reset_all_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	reset_all_button.pressed.connect(_reset_all_districts)
	content.add_child(reset_all_button)

	district_panel.hide()


func _create_info_label(label_text: String) -> Label:
	var label := Label.new()
	label.text = label_text
	label.add_theme_font_size_override("font_size", 14)
	label.add_theme_color_override(
		"font_color",
		Color("#B7C9D2")
	)
	return label


func _on_district_selected(district_data: Dictionary) -> void:
	selected_district_name = str(
		district_data.get("name", "Неизвестный округ")
	)

	district_name_label.text = selected_district_name

	_update_selected_district_info()

	streetlights_label.text = "Фонари: Нет данных"
	traffic_lights_label.text = "Светофоры: Нет данных"

	district_panel.show()

	print("Выбран округ: ", selected_district_name)


func _on_district_deselected() -> void:
	selected_district_name = ""
	district_panel.hide()

	print("Округ не выбран")
	
func _set_selected_lighting(level: String) -> void:
	if districts == null:
		return

	if selected_district_name.is_empty():
		return

	for i in range(districts.districts.size()):
		var district: Dictionary = districts.districts[i]

		if str(district.get("name", "")) == selected_district_name:
			district["lighting_level"] = level
			districts.districts[i] = district
			break

	apply_theme()
	_update_selected_district_info()


func _update_selected_district_info() -> void:
	if districts == null:
		return

	for district in districts.districts:
		if str(district.get("name", "")) == selected_district_name:
			var level := str(district.get("lighting_level", "unknown"))

			match level:
				"low":
					lighting_label.text = "Освещённость: Низкая"
				"medium":
					lighting_label.text = "Освещённость: Средняя"
				"high":
					lighting_label.text = "Освещённость: Высокая"
				_:
					lighting_label.text = "Освещённость: Нет данных"

			return


# Сброс освещённости только выбранного округа.
func _reset_selected_lighting() -> void:
	if districts == null or selected_district_name.is_empty():
		return

	for i in range(districts.districts.size()):
		var district: Dictionary = districts.districts[i]

		if str(district.get("name", "")) == selected_district_name:
			district["lighting_level"] = "unknown"
			districts.districts[i] = district
			break

	apply_theme()
	_update_selected_district_info()

	print("Освещённость округа сброшена")


# Снятие выделения с выбранного округа.
func _clear_district_selection() -> void:
	if districts == null:
		return

	districts._clear_selection()


# Полный сброс всех округов.
func _reset_all_districts() -> void:
	if districts == null:
		return

	for i in range(districts.districts.size()):
		var district: Dictionary = districts.districts[i]

		district["lighting_level"] = "unknown"
		districts.districts[i] = district

	# Возвращаем исходные цвета и отключаем фонари в дневном режиме.
	apply_theme()

	# Убираем выделение и закрываем панель.
	districts._clear_selection()

	print("Все округа возвращены в исходное состояние")


func _create_traffic_panel() -> void:
	var canvas := get_node_or_null("DistrictInfoUI") as CanvasLayer

	if canvas == null:
		canvas = CanvasLayer.new()
		canvas.name = "DistrictInfoUI"
		canvas.layer = 10
		add_child(canvas)

	traffic_panel = PanelContainer.new()
	traffic_panel.name = "TrafficControlPanel"

	traffic_panel.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	traffic_panel.offset_left = -330
	traffic_panel.offset_top = -170
	traffic_panel.offset_right = -24
	traffic_panel.offset_bottom = -24

	var panel_style := StyleBoxFlat.new()
	panel_style.bg_color = Color("#152630")
	panel_style.border_color = Color("#52788A")
	panel_style.set_border_width_all(1)
	panel_style.set_corner_radius_all(8)
	panel_style.content_margin_left = 14
	panel_style.content_margin_right = 14
	panel_style.content_margin_top = 12
	panel_style.content_margin_bottom = 12

	traffic_panel.add_theme_stylebox_override("panel", panel_style)
	canvas.add_child(traffic_panel)

	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 8)
	traffic_panel.add_child(content)

	var header := Label.new()
	header.text = "ОБЩАЯ ЗАГРУЖЕННОСТЬ ДОРОГ"
	header.add_theme_font_size_override("font_size", 11)
	header.add_theme_color_override(
		"font_color",
		Color("#75B8D0")
	)
	content.add_child(header)

	traffic_status_label = Label.new()
	traffic_status_label.add_theme_font_size_override("font_size", 14)
	traffic_status_label.add_theme_color_override(
		"font_color",
		Color("#E5F0F4")
	)
	content.add_child(traffic_status_label)

	var slider_container := HBoxContainer.new()
	slider_container.add_theme_constant_override("separation", 8)
	content.add_child(slider_container)

	var min_label := Label.new()
	min_label.text = "0"
	min_label.add_theme_color_override(
		"font_color",
		Color("#B7C9D2")
	)
	slider_container.add_child(min_label)

	traffic_slider = HSlider.new()
	traffic_slider.min_value = 0
	traffic_slider.max_value = 10
	traffic_slider.step = 1
	traffic_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	traffic_slider.focus_mode = Control.FOCUS_NONE
	traffic_slider.value_changed.connect(_set_congestion_level)
	slider_container.add_child(traffic_slider)

	var max_label := Label.new()
	max_label.text = "10"
	max_label.add_theme_color_override(
		"font_color",
		Color("#B7C9D2")
	)
	slider_container.add_child(max_label)

	_update_traffic_panel()


func _set_congestion_level(value: float) -> void:
	if roads == null:
		push_warning("MapThemeController: RoadMap не найден")
		return

	var level := roundi(value)
	roads.set_congestion_level(level)
	_update_traffic_panel()


func _get_congestion_description(level: int) -> String:
	match level:
		0:
			return "Без пробок"
		1, 2, 3:
			return "Низкая"
		4, 5, 6:
			return "Средняя"
		7, 8:
			return "Высокая"
		9, 10:
			return "Критическая"

	return "Нет данных"


func _update_traffic_panel() -> void:
	if roads == null or traffic_status_label == null:
		return

	var level: int = roads.congestion_level

	traffic_status_label.text = (
		"Загруженность: %d/10 · %s"
		% [level, _get_congestion_description(level)]
	)

	if traffic_slider != null:
		traffic_slider.set_value_no_signal(level)


func _create_street_panel() -> void:
	var canvas := get_node_or_null("DistrictInfoUI") as CanvasLayer

	if canvas == null:
		canvas = CanvasLayer.new()
		canvas.name = "DistrictInfoUI"
		canvas.layer = 10
		add_child(canvas)

	street_panel = PanelContainer.new()
	street_panel.name = "StreetControlPanel"

	street_panel.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	street_panel.offset_left = -330
	street_panel.offset_top = -445
	street_panel.offset_right = -24
	street_panel.offset_bottom = -185

	var panel_style := StyleBoxFlat.new()
	panel_style.bg_color = Color("#152630")
	panel_style.border_color = Color("#52788A")
	panel_style.set_border_width_all(1)
	panel_style.set_corner_radius_all(8)
	panel_style.content_margin_left = 14
	panel_style.content_margin_right = 14
	panel_style.content_margin_top = 12
	panel_style.content_margin_bottom = 12

	street_panel.add_theme_stylebox_override("panel", panel_style)
	canvas.add_child(street_panel)

	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 8)
	street_panel.add_child(content)

	var header := Label.new()
	header.text = "УПРАВЛЕНИЕ УЛИЦЕЙ"
	header.add_theme_font_size_override("font_size", 11)
	header.add_theme_color_override(
		"font_color",
		Color("#75B8D0")
	)
	content.add_child(header)

	street_name_label = Label.new()
	street_name_label.text = "Улица не выбрана"
	street_name_label.add_theme_font_size_override("font_size", 17)
	street_name_label.add_theme_color_override(
		"font_color",
		Color("#E5F0F4")
	)
	street_name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	content.add_child(street_name_label)

	street_status_label = _create_info_label(
		"Загруженность: Нет данных"
	)
	content.add_child(street_status_label)

	var separator := HSeparator.new()
	content.add_child(separator)

	var slider_title := Label.new()
	slider_title.text = "УРОВЕНЬ ЗАГРУЖЕННОСТИ"
	slider_title.add_theme_font_size_override("font_size", 10)
	slider_title.add_theme_color_override(
		"font_color",
		Color("#75B8D0")
	)
	content.add_child(slider_title)

	var slider_container := HBoxContainer.new()
	slider_container.add_theme_constant_override("separation", 8)
	content.add_child(slider_container)

	var min_label := Label.new()
	min_label.text = "0"
	min_label.add_theme_color_override(
		"font_color",
		Color("#B7C9D2")
	)
	slider_container.add_child(min_label)

	street_slider = HSlider.new()
	street_slider.min_value = 0
	street_slider.max_value = 10
	street_slider.step = 1
	street_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	street_slider.focus_mode = Control.FOCUS_NONE
	street_slider.value_changed.connect(
		_set_selected_street_congestion
	)
	slider_container.add_child(street_slider)

	var max_label := Label.new()
	max_label.text = "10"
	max_label.add_theme_color_override(
		"font_color",
		Color("#B7C9D2")
	)
	slider_container.add_child(max_label)

	var reset_button := Button.new()
	reset_button.text = "СБРОСИТЬ НАСТРОЙКУ"
	reset_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	reset_button.clip_text = true
	reset_button.pressed.connect(_reset_selected_street_congestion)
	content.add_child(reset_button)

	var deselect_button := Button.new()
	deselect_button.text = "СНЯТЬ ВЫДЕЛЕНИЕ"
	deselect_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	deselect_button.pressed.connect(_clear_street_selection)
	content.add_child(deselect_button)

	street_panel.hide()


func _on_street_selected(street_name: String, level: int) -> void:
	selected_street_name = street_name

	_update_street_panel(level)
	street_panel.show()

	print("Панель улицы открыта: ", street_name)


func _on_street_deselected() -> void:
	selected_street_name = ""

	if street_panel != null:
		street_panel.hide()


func _update_street_panel(level: int) -> void:
	if roads == null or street_name_label == null:
		return

	street_name_label.text = selected_street_name

	var is_individual: bool = roads.street_congestion.has(
		selected_street_name
	)

	var source_text := "Индивидуальная" if is_individual else "Общая"

	street_status_label.text = (
		"Загруженность: %d/10 · %s · %s"
		% [
			level,
			_get_congestion_description(level),
			source_text
		]
	)

	if street_slider != null:
		street_slider.set_value_no_signal(level)


func _set_selected_street_congestion(value: float) -> void:
	if roads == null or selected_street_name.is_empty():
		return

	var level := roundi(value)

	roads.set_street_congestion_level(
		selected_street_name,
		level
	)

	_update_street_panel(level)


func _reset_selected_street_congestion() -> void:
	if roads == null or selected_street_name.is_empty():
		return

	roads.reset_street_congestion(selected_street_name)

	_update_street_panel(roads.congestion_level)


func _clear_street_selection() -> void:
	if roads == null:
		return

	roads._clear_street_selection()


func _create_traffic_legend() -> void:
	var canvas := get_node_or_null("DistrictInfoUI") as CanvasLayer

	if canvas == null:
		canvas = CanvasLayer.new()
		canvas.name = "DistrictInfoUI"
		canvas.layer = 10
		add_child(canvas)

	var panel := PanelContainer.new()
	panel.name = "TrafficLegend"

	# Закрепляем панель в правом верхнем углу окна.
	panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	panel.offset_left = -245
	panel.offset_top = 140
	panel.offset_right = -20
	panel.offset_bottom = 330

	panel.custom_minimum_size = Vector2(225, 190)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.z_index = 100

	var style := StyleBoxFlat.new()
	style.bg_color = Color("#15232D", 0.96)
	style.border_color = Color("#426273")
	style.set_border_width_all(1)
	style.set_corner_radius_all(8)
	style.content_margin_left = 14
	style.content_margin_right = 14
	style.content_margin_top = 12
	style.content_margin_bottom = 12
	panel.add_theme_stylebox_override("panel", style)

	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation", 9)
	panel.add_child(layout)

	var title := Label.new()
	title.text = "ЗАГРУЖЕННОСТЬ ДОРОГ"
	title.add_theme_color_override("font_color", Color("#D8EAF2"))
	title.add_theme_font_size_override("font_size", 13)
	layout.add_child(title)

	_add_traffic_legend_item(layout, Color("#2D9B83"), "0–2 · Свободно")
	_add_traffic_legend_item(layout, Color("#8BAF55"), "3–4 · Низкая")
	_add_traffic_legend_item(layout, Color("#D6A52C"), "5–6 · Средняя")
	_add_traffic_legend_item(layout, Color("#E58A36"), "7–8 · Высокая")
	_add_traffic_legend_item(layout, Color("#D45B55"), "9–10 · Критическая")

	canvas.add_child(panel)


func _add_traffic_legend_item(
	container: VBoxContainer,
	color: Color,
	description: String
) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)

	var color_sample := ColorRect.new()
	color_sample.color = color
	color_sample.custom_minimum_size = Vector2(25, 9)
	color_sample.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(color_sample)

	var label := Label.new()
	label.text = description
	label.add_theme_color_override(
		"font_color",
		Color("#B9CCD5")
	)
	label.add_theme_font_size_override("font_size", 12)
	row.add_child(label)

	container.add_child(row)


# ============================================================
# ПАНЕЛЬ УПРАВЛЕНИЯ СЛОЯМИ КАРТЫ
# ============================================================

func _create_layers_panel() -> void:
	var canvas := get_node_or_null("DistrictInfoUI") as CanvasLayer

	if canvas == null:
		canvas = CanvasLayer.new()
		canvas.name = "DistrictInfoUI"
		canvas.layer = 10
		add_child(canvas)

	layers_panel = PanelContainer.new()
	layers_panel.name = "MapLayersPanel"

	layers_panel.set_anchors_preset(Control.PRESET_TOP_LEFT)
	layers_panel.offset_left = 24
	layers_panel.offset_top = 24
	layers_panel.offset_right = 280
	layers_panel.offset_bottom = 270

	layers_panel.custom_minimum_size = Vector2(256, 0)

	var panel_style := StyleBoxFlat.new()
	panel_style.bg_color = Color("#152630", 0.97)
	panel_style.border_color = Color("#52788A")
	panel_style.set_border_width_all(1)
	panel_style.set_corner_radius_all(8)
	panel_style.content_margin_left = 16
	panel_style.content_margin_right = 16
	panel_style.content_margin_top = 14
	panel_style.content_margin_bottom = 14

	layers_panel.add_theme_stylebox_override("panel", panel_style)
	canvas.add_child(layers_panel)

	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 9)
	layers_panel.add_child(content)

	var header := Label.new()
	header.text = "СЛОИ КАРТЫ"
	header.add_theme_font_size_override("font_size", 13)
	header.add_theme_color_override(
		"font_color",
		Color("#75B8D0")
	)
	content.add_child(header)

	var separator := HSeparator.new()
	content.add_child(separator)

	roads_toggle = _create_layer_toggle(
		content,
		"Дорожная сеть",
		roads != null and roads.visible
	)
	roads_toggle.toggled.connect(_on_roads_layer_toggled)

	rivers_toggle = _create_layer_toggle(
		content,
		"Реки и водоёмы",
		rivers != null and rivers.visible
	)
	rivers_toggle.toggled.connect(_on_rivers_layer_toggled)

	signals_toggle = _create_layer_toggle(
		content,
		"Светофоры",
		traffic_signals != null and traffic_signals.signals_visible
	)
	signals_toggle.toggled.connect(_on_signals_layer_toggled)

	lights_toggle = _create_layer_toggle(
		content,
		"Городское освещение",
		city_lights_visible
	)
	lights_toggle.toggled.connect(_on_lights_layer_toggled)

	var hint := Label.new()
	hint.text = "Освещение отображается в ночном режиме"
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.add_theme_font_size_override("font_size", 10)
	hint.add_theme_color_override(
		"font_color",
		Color("#829BA8")
	)
	content.add_child(hint)


func _create_layer_toggle(
	container: VBoxContainer,
	title: String,
	initial_state: bool
) -> CheckButton:
	var toggle := CheckButton.new()

	toggle.text = title
	toggle.button_pressed = initial_state
	toggle.focus_mode = Control.FOCUS_NONE
	toggle.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	toggle.add_theme_font_size_override("font_size", 13)

	toggle.add_theme_color_override(
		"font_color",
		Color("#B7C9D2")
	)

	toggle.add_theme_color_override(
		"font_hover_color",
		Color("#FFFFFF")
	)

	toggle.add_theme_color_override(
		"font_pressed_color",
		Color("#FFFFFF")
	)

	toggle.add_theme_color_override(
		"font_focus_color",
		Color("#B7C9D2")
	)

	container.add_child(toggle)

	return toggle


func _update_layers_panel() -> void:
	if roads_toggle != null:
		roads_toggle.set_pressed_no_signal(
			roads != null and roads.visible
		)

	if rivers_toggle != null:
		rivers_toggle.set_pressed_no_signal(
			rivers != null and rivers.visible
		)

	if signals_toggle != null:
		signals_toggle.set_pressed_no_signal(
			traffic_signals != null
			and traffic_signals.signals_visible
		)

	if lights_toggle != null:
		lights_toggle.set_pressed_no_signal(city_lights_visible)


func _on_roads_layer_toggled(enabled: bool) -> void:
	if roads == null:
		return

	roads.visible = enabled


func _on_rivers_layer_toggled(enabled: bool) -> void:
	if rivers == null:
		return

	rivers.visible = enabled


func _on_signals_layer_toggled(enabled: bool) -> void:
	if traffic_signals == null:
		return

	traffic_signals.set_signals_visible(enabled)


func _on_lights_layer_toggled(enabled: bool) -> void:
	city_lights_visible = enabled

	if districts == null:
		return

	districts.set_lights_enabled(
		city_lights_visible and not is_day_mode()
	)
