extends CanvasLayer
class_name HelpOverlay

# Приветственное окно и постоянная справка.
# Открывается автоматически при запуске и по кнопке "!" внизу слева.

const ACCENT := Color("#75B8D0")
const TEXT := Color("#D5E1E8")
const MUTED := Color("#829BA8")

const STORAGE_PATH := "user://help_seen.cfg"

var _backdrop: ColorRect
var _panel: PanelContainer
var _title: Label
var _content: VBoxContainer
var _start_button: Button
var _help_button: Button

var _opened_first_time := false


func _ready() -> void:
	layer = 60

	_build_help_button()
	_build_window()

	if not _has_seen_help():
		open(true)
		_mark_help_seen()


func _has_seen_help() -> bool:
	var config := ConfigFile.new()

	if config.load(STORAGE_PATH) != OK:
		return false

	return bool(config.get_value("help", "seen", false))


func _mark_help_seen() -> void:
	var config := ConfigFile.new()
	config.set_value("help", "seen", true)
	config.save(STORAGE_PATH)


# ------------------------------------------------------------
# КНОПКА "!" ВНИЗУ СЛЕВА
# ------------------------------------------------------------

func _build_help_button() -> void:
	_help_button = Button.new()
	_help_button.name = "HelpButton"
	_help_button.text = "!"

	_help_button.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_help_button.offset_left = 24
	_help_button.offset_top = -72
	_help_button.offset_right = 72
	_help_button.offset_bottom = -22

	_help_button.tooltip_text = "Справка по игре"
	_help_button.focus_mode = Control.FOCUS_NONE
	_help_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_help_button.add_theme_font_size_override("font_size", 22)

	var normal := StyleBoxFlat.new()
	normal.bg_color = Color("#24455A")
	normal.border_color = Color("#75B8D0")
	normal.set_border_width_all(1)
	normal.set_corner_radius_all(24)

	var hover := StyleBoxFlat.new()
	hover.bg_color = Color("#2F6079")
	hover.border_color = Color("#A5DCF0")
	hover.set_border_width_all(1)
	hover.set_corner_radius_all(24)

	var pressed := StyleBoxFlat.new()
	pressed.bg_color = Color("#18303F")
	pressed.border_color = Color("#75B8D0")
	pressed.set_border_width_all(1)
	pressed.set_corner_radius_all(24)

	_help_button.add_theme_stylebox_override("normal", normal)
	_help_button.add_theme_stylebox_override("hover", hover)
	_help_button.add_theme_stylebox_override("pressed", pressed)
	_help_button.add_theme_color_override("font_color", Color("#D8EAF2"))
	_help_button.add_theme_color_override("font_hover_color", Color.WHITE)

	_help_button.pressed.connect(_on_help_button_pressed)

	add_child(_help_button)


func _on_help_button_pressed() -> void:
	open(false)


# ------------------------------------------------------------
# ОКНО СПРАВКИ
# ------------------------------------------------------------

func _build_window() -> void:
	_backdrop = ColorRect.new()
	_backdrop.name = "HelpBackdrop"
	_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	_backdrop.color = Color(0.02, 0.04, 0.06, 0.72)
	_backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	_backdrop.visible = false
	add_child(_backdrop)

	_panel = PanelContainer.new()
	_panel.name = "HelpPanel"
	_panel.set_anchors_preset(Control.PRESET_CENTER)
	_panel.custom_minimum_size = Vector2(660, 0)
	_panel.offset_left = -330
	_panel.offset_right = 330
	_panel.offset_top = -300
	_panel.offset_bottom = 300
	_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_panel.visible = false

	var style := StyleBoxFlat.new()
	style.bg_color = Color("#0F1C24", 0.98)
	style.border_color = Color("#3F5C6A")
	style.set_border_width_all(1)
	style.set_corner_radius_all(10)
	style.content_margin_left = 32
	style.content_margin_right = 32
	style.content_margin_top = 26
	style.content_margin_bottom = 24
	style.shadow_color = Color(0, 0, 0, 0.45)
	style.shadow_size = 18

	_panel.add_theme_stylebox_override("panel", style)
	add_child(_panel)

	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 14)
	_panel.add_child(root)

	# Заголовок
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 12)
	root.add_child(header)

	var titles := VBoxContainer.new()
	titles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	titles.add_theme_constant_override("separation", 2)
	header.add_child(titles)

	_title = Label.new()
	_title.text = "OMSK CORPORATE"
	_title.add_theme_font_size_override("font_size", 26)
	_title.add_theme_color_override("font_color", TEXT)
	titles.add_child(_title)

	var subtitle := Label.new()
	subtitle.text = "УПРАВЛЕНИЕ ГОРОДСКОЙ ИНФРАСТРУКТУРОЙ"
	subtitle.add_theme_font_size_override("font_size", 11)
	subtitle.add_theme_color_override("font_color", ACCENT)
	titles.add_child(subtitle)

	var close_button := Button.new()
	close_button.text = "✕"
	close_button.focus_mode = Control.FOCUS_NONE
	close_button.custom_minimum_size = Vector2(36, 36)
	close_button.tooltip_text = "Закрыть"
	close_button.pressed.connect(close)
	header.add_child(close_button)

	root.add_child(HSeparator.new())

	# Прокручиваемое содержимое
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root.add_child(scroll)

	_content = VBoxContainer.new()
	_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content.add_theme_constant_override("separation", 16)
	scroll.add_child(_content)

	_fill_content()

	root.add_child(HSeparator.new())

	# Подвал
	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation", 12)
	root.add_child(footer)

	var hint := Label.new()
	hint.text = "Открыть справку снова — кнопка «!» внизу слева"
	hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hint.add_theme_font_size_override("font_size", 11)
	hint.add_theme_color_override("font_color", MUTED)
	hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	footer.add_child(hint)

	_start_button = Button.new()
	_start_button.text = "НАЧАТЬ РАБОТУ"
	_start_button.custom_minimum_size = Vector2(200, 40)
	_start_button.focus_mode = Control.FOCUS_NONE
	_start_button.add_theme_font_size_override("font_size", 14)

	var start_style := StyleBoxFlat.new()
	start_style.bg_color = Color("#2F6079")
	start_style.border_color = Color("#A5DCF0")
	start_style.set_border_width_all(1)
	start_style.set_corner_radius_all(6)

	_start_button.add_theme_stylebox_override("normal", start_style)
	_start_button.add_theme_color_override("font_color", Color.WHITE)
	_start_button.pressed.connect(close)
	footer.add_child(_start_button)


func _fill_content() -> void:
	_add_lead(
		"Вы — оператор городской инфраструктуры Омска. "
		+ "В ваших руках освещение улиц, дорожное движение и светофоры. "
		+ "Город работает по часам: каждый шаг — один час жизни мегаполиса."
	)

	_add_section("ЧТО НУЖНО ДЕЛАТЬ", [
		["Программировать объекты", "В разделе «Компьютер» выберите объект и напишите для него поведение на Lua."],
		["Следить за светом", "Фонари дают освещённость, но расходуют энергию. Если расход выше генерации, город погружается в темноту."],
		["Управлять дорогами", "Загруженность регулируется на карте: общая шкала и индивидуальные настройки улиц."],
		["Пропускать время", "Кнопка «ДАЛЕЕ» на карте прогоняет все ваши скрипты и открывает следующий час."],
	])

	_add_section("РАЗДЕЛЫ", [
		["Компьютер", "Список объектов инфраструктуры и редактор их Lua-скриптов."],
		["Карта", "Слои города: дороги, реки, светофоры, освещение. Здесь же выбор объектов кликом."],
		["Аналитика", "Показатели часа: освещённость, пробки, потребление и генерация энергии, время."],
	])

	_add_section("КАК ИГРАТЬ", [
		["1", "Нажмите «Компьютер» и выберите объект — например, уличный фонарь."],
		["2", "Напишите скрипт: включить фонарь, задать яркость, настроить переход."],
		["3", "Перейдите на «Карту» и нажмите «ДАЛЕЕ», чтобы пропустить час."],
		["4", "Смотрите, как меняются освещённость, пробки и энергия в «Аналитике»."],
	])

	_add_section("ПОДСКАЗКИ", [
		["День и ночь", "С 9:00 до 19:00 город в дневном режиме, затем включается ночная палитра."],
		["Приоритет клика", "Клик по карте сначала проверяет светофор, затем улицу, затем округ."],
		["Справка", "Это окно всегда доступно по кнопке «!» в левом нижнем углу."],
	])


func _add_lead(text: String) -> void:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", 14)
	label.add_theme_color_override("font_color", TEXT)
	_content.add_child(label)


func _add_section(title: String, rows: Array) -> void:
	var section_title := Label.new()
	section_title.text = title
	section_title.add_theme_font_size_override("font_size", 11)
	section_title.add_theme_color_override("font_color", ACCENT)
	_content.add_child(section_title)

	for row in rows:
		_content.add_child(_create_row(str(row[0]), str(row[1])))


func _create_row(title: String, description: String) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)

	var key := Label.new()
	key.text = title
	key.custom_minimum_size = Vector2(170, 0)
	key.add_theme_font_size_override("font_size", 13)
	key.add_theme_color_override("font_color", Color("#A5DCF0"))
	key.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	row.add_child(key)

	var value := Label.new()
	value.text = description
	value.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	value.add_theme_font_size_override("font_size", 13)
	value.add_theme_color_override("font_color", TEXT)
	value.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	row.add_child(value)

	return row


# ------------------------------------------------------------
# УПРАВЛЕНИЕ
# ------------------------------------------------------------

func open(first_time: bool = false) -> void:
	_opened_first_time = first_time

	_backdrop.visible = true
	_panel.visible = true

	if first_time:
		_start_button.text = "НАЧАТЬ РАБОТУ"
	else:
		_start_button.text = "ПОНЯТНО"


func close() -> void:
	_backdrop.visible = false
	_panel.visible = false


func is_open() -> bool:
	return _panel != null and _panel.visible


func _unhandled_input(event: InputEvent) -> void:
	if not is_open():
		return

	if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		close()
		get_viewport().set_input_as_handled()
