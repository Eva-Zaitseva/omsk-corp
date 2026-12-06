extends Control
class_name Menu

func _close_all() -> void:
	$"../Terminal".visible = false
	$"../FileManager".visible = false
	$"../Stats".visible = false
	$"../Map".visible = false
	
func _on_computer_btn_pressed() -> void:
	_close_all()
	$"../FileManager".visible = true


func _on_map_btn_pressed() -> void:
	_close_all()
	$"../Map".visible = true


func _on_analytics_pressed() -> void:
	_close_all()
	$"../Stats".visible = true
	$"../Stats".update()
	
