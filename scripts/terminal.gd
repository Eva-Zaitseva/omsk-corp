extends Control
class_name Terminal

@onready var code_edit: CodeEdit = $CodeEdit
@onready var output: RichTextLabel = $RichTextLabel

@export var object: ProgrammbleObject

@export var max_lines: int = 200

# Последний запуск. Нужен, чтобы повторное нажатие "ЗАПУСК"
# не дублировало вывод.
var _running := false


func _ready() -> void:
	# Пустая тема, чтобы не мешали полосы прокрутки.
	var invisible_theme := Theme.new()
	var empty_style := StyleBoxEmpty.new()

	invisible_theme.set_stylebox("scroll", "VScrollBar", empty_style)

	code_edit.theme = invisible_theme
	output.theme = invisible_theme

	var keyword_color := Color("#A36F5C")
	var lua_keywords := [
		"and", "break", "do", "else", "elseif",
		"end", "false", "for", "function", "goto",
		"if", "in", "local", "nil", "not",
		"or", "repeat", "return", "then", "true",
		"until", "while"
	]

	for kw in lua_keywords:
		code_edit.syntax_highlighter.keyword_colors[kw] = keyword_color

	output.clear()


func _print_smooth(text: String) -> void:
	if text.is_empty():
		return

	var duration := 0.7
	var delay := duration / float(text.length())

	for c in text:
		output.text += c
		await get_tree().create_timer(delay).timeout

	var lines := output.text.split("\n")
	if lines.size() > max_lines:
		output.text = "\n".join(lines.slice(lines.size() - max_lines))


func _append_line(line: String) -> void:
	output.text += line + "\n"

	var lines := output.text.split("\n")
	if lines.size() > max_lines:
		output.text = "\n".join(lines.slice(lines.size() - max_lines))


func _back() -> void:
	visible = false

	var file_manager := get_tree().current_scene.get_node_or_null("FileManager")

	if file_manager != null:
		file_manager.visible = true


func _on_code_edit_text_changed() -> void:
	if object == null:
		return

	GameProcess.scripts[object.get_class()] = code_edit.text


func _on_run_btn_pressed() -> void:
	if object == null or _running:
		return

	_running = true
	output.clear()

	var player_code := code_edit.text

	# Сохраняем код, даже если он не изменился через signal.
	GameProcess.scripts[object.get_class()] = player_code

	_append_line(">>> запуск: " + object.name())

	var lua = GameProcess.get_lua_state()

	if lua == null:
		_append_line("!! Lua недоступен (аддон не загружен)")
		_running = false
		return

	object.prepare()
	object.prepare_lua(lua)

	var result = lua.do_string(player_code)

	if lua.has_method("get_last_error"):
		var err = lua.get_last_error()
		if err != null and str(err) != "":
			_append_line("!! " + str(err))

	_append_line(">>> выполнено")

	if result != null:
		_append_line("result: " + str(result))

	_append_line("")

	_running = false
