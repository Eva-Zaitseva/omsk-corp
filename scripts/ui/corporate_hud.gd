extends Control
class_name CorporateHUD

const PANEL_COLOR := Color("#17232c")
const BORDER_COLOR := Color("#354b59")
const TEXT_COLOR := Color("#d5e1e8")
const MUTED_COLOR := Color("#8196a3")
const ACCENT_COLOR := Color("#72a9c2")


func _ready() -> void:
	_build_interface()


func _build_interface() -> void:
	# Верхняя панель
	var header := PanelContainer.new()
	header.position = Vector2(24, 24)
	header.size = Vector2(440, 82)
	header.add_theme_stylebox_override(
		"panel",
		_create_panel_style()
	)
	add_child(header)

	var header_layout := HBoxContainer.new()
	header_layout.add_theme_constant_override("separation", 18)
	header.add_child(header_layout)

	var title_layout := VBoxContainer.new()
	title_layout.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header_layout.add_child(title_layout)

	var company_label := Label.new()
	company_label.text = "OMSK CORPORATE"
	company_label.add_theme_font_size_override("font_size", 22)
	company_label.add_theme_color_override("font_color", TEXT_COLOR)
	title_layout.add_child(company_label)

	var subtitle := Label.new()
	subtitle.text = "CITY INFRASTRUCTURE CONTROL"
	subtitle.add_theme_font_size_override("font_size", 10)
	subtitle.add_theme_color_override("font_color", MUTED_COLOR)
	title_layout.add_child(subtitle)

	var status_layout := VBoxContainer.new()
	status_layout.alignment = BoxContainer.ALIGNMENT_CENTER
	header_layout.add_child(status_layout)

	var status_label := Label.new()
	status_label.text = "● ONLINE"
	status_label.add_theme_font_size_override("font_size", 13)
	status_label.add_theme_color_override(
		"font_color",
		Color("#80b99b")
	)
	status_layout.add_child(status_label)

	var version_label := Label.new()
	version_label.text = "BUILD 0.1"
	version_label.add_theme_font_size_override("font_size", 10)
	version_label.add_theme_color_override("font_color", MUTED_COLOR)
	status_layout.add_child(version_label)

	# Нижняя служебная подпись
	var footer := Label.new()
	footer.text = "OCS // OMSK CITY SYSTEM // DEVELOPMENT BUILD 0.1"
	footer.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	footer.position = Vector2(24, -32)
	footer.add_theme_font_size_override("font_size", 11)
	footer.add_theme_color_override("font_color", MUTED_COLOR)
	add_child(footer)


func _create_panel_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = PANEL_COLOR
	style.border_color = BORDER_COLOR
	style.set_border_width_all(1)
	style.set_corner_radius_all(4)
	style.content_margin_left = 16
	style.content_margin_right = 16
	style.content_margin_top = 10
	style.content_margin_bottom = 10
	return style
