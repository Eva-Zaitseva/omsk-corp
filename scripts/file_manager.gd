extends Control
class_name FileManager


@export var objects: Array[ProgrammbleObject]
@export var buttons: Array[Button]
@onready var terminal: Terminal = $"../Terminal"

func open_file(object: ProgrammbleObject) -> void:
	terminal.object = object
	terminal.visible = true
	visible = false
	terminal.code_edit.text = GameProcess.scripts.get(object.get_class(), object.get_help())

func _ready() -> void:
	for btn in buttons:
		btn.visible = false
		
	var index = 0
	for obj in objects:
		buttons[index].text = obj.name()
		buttons[index].visible = true
		buttons[index].pressed.connect(func(): open_file(obj))
		index += 1
