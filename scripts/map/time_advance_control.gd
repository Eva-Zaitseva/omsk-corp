extends Node2D
class_name TimeAdvanceControl

# Кнопка "ДАЛЕЕ": пропускает час игрового времени и запускает
# пользовательские Lua-скрипты для всех объектов инфраструктуры.

signal hour_advanced(new_hour: int, illumination: float, traffic_jam: float)

@export var map_controller_path: NodePath = NodePath("..")

var _button: Button
var _status_label: Label
var _map_controller: MapThemeController
var _busy := false


func _ready() -> void:
	_map_controller = get_node_or_null(map_controller_path) as MapThemeController
	_create_ui()


func _create_ui() -> void:
	var canvas := CanvasLayer.new()
	canvas.name = "TimeAdvanceUI"
	canvas.layer = 20
	add_child(canvas)

	var panel := PanelContainer.new()
	panel.name = "TimeAdvancePanel"
	panel.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	panel.offset_left = 24
	panel.offset_top = -104
	panel.offset_right = 248
	panel.offset_bottom = -24
	panel.mouse_filter = Control.MOUSE_FILTER_STOP

	var style := StyleBoxFlat.new()
	style.bg_color = Color("#152630", 0.97)
	style.border_color = Color("#52788A")
	style.set_border_width_all(1)
	style.set_corner_radius_all(8)
	style.content_margin_left = 14
	style.content_margin_right = 14
	style.content_margin_top = 10
	style.content_margin_bottom = 10

	panel.add_theme_stylebox_override("panel", style)
	canvas.add_child(panel)

	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation", 6)
	panel.add_child(layout)

	_status_label = Label.new()
	_status_label.name = "TimeStatus"
	_status_label.add_theme_font_size_override("font_size", 11)
	_status_label.add_theme_color_override("font_color", Color("#829BA8"))
	_status_label.text = "ЧАС: --:--  ·  ОСВЕЩЕНИЕ: --"
	layout.add_child(_status_label)

	_button = Button.new()
	_button.name = "NextHourButton"
	_button.text = "ДАЛЕЕ  ▸  +1 ЧАС"
	_button.tooltip_text = "Пропустить час: выполнить все скрипты и обновить город"
	_button.focus_mode = Control.FOCUS_NONE
	_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_button.add_theme_font_size_override("font_size", 14)
	_button.custom_minimum_size = Vector2(0, 38)

	var normal := StyleBoxFlat.new()
	normal.bg_color = Color("#24455A")
	normal.border_color = Color("#75B8D0")
	normal.set_border_width_all(1)
	normal.set_corner_radius_all(6)

	var hover := StyleBoxFlat.new()
	hover.bg_color = Color("#2F6079")
	hover.border_color = Color("#A5DCF0")
	hover.set_border_width_all(1)
	hover.set_corner_radius_all(6)

	var pressed := StyleBoxFlat.new()
	pressed.bg_color = Color("#18303F")
	pressed.border_color = Color("#75B8D0")
	pressed.set_border_width_all(1)
	pressed.set_corner_radius_all(6)

	_button.add_theme_stylebox_override("normal", normal)
	_button.add_theme_stylebox_override("hover", hover)
	_button.add_theme_stylebox_override("pressed", pressed)
	_button.add_theme_color_override("font_color", Color("#D8EAF2"))
	_button.add_theme_color_override("font_hover_color", Color("#FFFFFF"))

	_button.pressed.connect(advance_hour)
	layout.add_child(_button)

	_update_status()


func advance_hour() -> void:
	if _busy:
		return

	_busy = true
	_button.disabled = true

	var hour_before: int = GameProcess.hour

	# Запускаем пользовательские скрипты и получаем новые значения.
	GameProcess.update()

	_apply_to_map()

	var hour_after: int = GameProcess.hour

	_update_status()

	_button.disabled = false
	_busy = false

	print(
		"Час пропущен: ",
		hour_before,
		" -> ",
		hour_after,
		" · освещение ",
		snappedf(GameProcess.illumination, 0.01),
		" · пробки ",
		snappedf(GameProcess.traffic_jam, 0.01)
	)

	hour_advanced.emit(
		hour_after,
		GameProcess.illumination,
		GameProcess.traffic_jam
	)


# Передаём результат скриптов на карту: освещённость округов
# и общую загруженность дорог.
func _apply_to_map() -> void:
	if _map_controller == null:
		_map_controller = get_node_or_null(map_controller_path) as MapThemeController

	if _map_controller == null:
		return

	_map_controller.apply_simulation(
		float(GameProcess.illumination),
		float(GameProcess.traffic_jam),
		int(GameProcess.hour)
	)


func _update_status() -> void:
	if _status_label == null:
		return

	var hour: int = GameProcess.hour
	var minute := 0

	_status_label.text = (
		"ЧАС: %02d:%02d  ·  ОСВЕЩЕНИЕ: %.0f%%"
		% [hour, minute, clampf(GameProcess.illumination, 0.0, 1.0) * 100.0]
	)
