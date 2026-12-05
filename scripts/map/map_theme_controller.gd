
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

var theme_button: Button

var district_panel: PanelContainer
var district_name_label: Label
var lighting_label: Label
var streetlights_label: Label
var traffic_lights_label: Label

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

	"trunk": Color("#536E7B"),
	"primary": Color("#748C97"),
	"secondary": Color("#A0B0B7")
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

	"trunk": Color("#A5C5D2"),
	"primary": Color("#7899A9"),
	"secondary": Color("#526D7B")
}


func _ready() -> void:
	background = get_node_or_null(background_path) as MapBackground
	rivers = get_node_or_null(rivers_path) as RiverMap
	districts = get_node_or_null(districts_path) as DistrictMap
	if districts != null:
		districts.district_selected.connect(_on_district_selected)
		districts.district_deselected.connect(_on_district_deselected)
	roads = get_node_or_null(roads_path) as RoadMap

	_create_theme_button()
	_create_district_panel()
	apply_theme()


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

	var colors: Array = palette["district_fill"]

	for i in range(districts.districts.size()):
		var district: Dictionary = districts.districts[i]
		district["color"] = colors[i % colors.size()]

	districts.update_district_colors()


func _apply_roads(palette: Dictionary) -> void:
	if roads == null:
		push_warning("MapThemeController: RoadMap не найден")
		return

	roads.trunk_color = palette["trunk"]
	roads.primary_color = palette["primary"]
	roads.secondary_color = palette["secondary"]

	roads.update_road_colors()


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_T:
			toggle_theme()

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
	district_panel.offset_top = -250
	district_panel.offset_right = 340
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

	streetlights_label = _create_info_label(
		"Фонари: Нет данных"
	)
	content.add_child(streetlights_label)

	traffic_lights_label = _create_info_label(
		"Светофоры: Нет данных"
	)
	content.add_child(traffic_lights_label)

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
	var district_name := str(district_data.get("name", "Неизвестный округ"))

	district_name_label.text = district_name

	lighting_label.text = "Освещённость: Нет данных"
	streetlights_label.text = "Фонари: Нет данных"
	traffic_lights_label.text = "Светофоры: Нет данных"

	district_panel.show()

	print("Выбран округ: ", district_name)


func _on_district_deselected() -> void:
	district_panel.hide()
	print("Округ не выбран")
