extends SubViewportContainer
class_name MapViewport

# Настройки SubViewport задаются кодом, а не только в сцене:
# Godot при сохранении сцены сбрасывает часть свойств,
# из-за чего карта переставала обновляться и принимать клики.


func _ready() -> void:
	var viewport := get_node_or_null("SubViewport") as SubViewport

	if viewport == null:
		return

	# Клики и обновление картинки — всегда включены.
	viewport.handle_input_locally = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
