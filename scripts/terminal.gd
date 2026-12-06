extends Control
class_name Terminal

@onready var code_edit = $CodeEdit
@onready var output = $RichTextLabel

@export var object: ProgrammbleObject

@export var max_lines = 30

func _ready():
	# Создать пустую тему
	var invisible_theme = Theme.new()
	var empty_style = StyleBoxEmpty.new()
	
	# Установить пустой стиль для полосы прокрутки VScrollBar
	invisible_theme.set_stylebox("scroll", "VScrollBar", empty_style)

	code_edit.theme = invisible_theme
	output.theme = invisible_theme
	
	var keyword_color = Color("#A36F5C")
	var lua_keywords = [
		"and", "break", "do", "else", "elseif",
		"end", "false", "for", "function", "goto",
		"if", "in", "local", "nil", "not",
		"or", "repeat", "return", "then", "true",
		"until", "while"
	]
	
	for kw in lua_keywords:
		code_edit.syntax_highlighter.keyword_colors[kw] = keyword_color

#func _on_run_btn_pressed() -> void:


	#var text_to_print = ""
	#
	#for line in captured_output:
		#text_to_print += ">>>   " +  line + "\n"
		#
	#_print_smooth(text_to_print)
	
func _print_smooth(text: String) -> void:
	if not text:
		return
	var duration = .7
	var delay = duration / len(text) 
	for c in text:
		output.text += c
		await get_tree().create_timer(delay).timeout
	
	var lines = output.text.split("\n")
	if lines.size() > max_lines:
		output.text = "\n".join(lines.slice(lines.size() - max_lines))
	
	
func _back() -> void:
	visible = false
	$"../FileManager".visible = true


func _on_code_edit_text_changed() -> void:
	GameProcess.scripts[object.get_class()] = code_edit.text
