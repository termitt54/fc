class_name WeBadge
extends Label
## Compact count label.


func _ready() -> void:
	horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	add_theme_font_size_override("font_size", 11)
	add_theme_color_override("font_color", WeTokens.TEXT_MUTED)
	_refresh()


func set_count(value: int) -> void:
	text = str(value)
	_refresh()


func _refresh() -> void:
	var box := StyleBoxFlat.new()
	box.bg_color = WeTokens.INSET
	box.border_color = WeTokens.BORDER
	box.set_border_width_all(1)
	box.set_corner_radius_all(4)
	box.content_margin_left = 8
	box.content_margin_right = 8
	box.content_margin_top = 2
	box.content_margin_bottom = 2
	add_theme_stylebox_override("normal", WeTokens.polish_style(box))
