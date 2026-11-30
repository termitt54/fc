class_name WeTabBar
extends HBoxContainer
## Custom tab strip without TabContainer chrome.


signal tab_selected(index: int)

@export var compact := false

var _tabs: PackedStringArray = PackedStringArray()
var _current: int = 0
var _buttons: Array[Button] = []


func _ready() -> void:
	add_theme_constant_override("separation", 2 if compact else 4)


func set_tabs(titles: PackedStringArray) -> void:
	_tabs = titles
	for child in get_children():
		child.queue_free()
	_buttons.clear()
	for i in _tabs.size():
		var button := Button.new()
		button.text = _tabs[i]
		button.focus_mode = Control.FOCUS_NONE
		button.custom_minimum_size = Vector2(0, 28 if compact else 36)
		button.pressed.connect(_on_pressed.bind(i))
		add_child(button)
		_buttons.append(button)
	select(_current, false)


func select(index: int, emit_signal: bool = true) -> void:
	if _buttons.is_empty():
		_current = index
		return
	_current = clampi(index, 0, _buttons.size() - 1)
	for i in _buttons.size():
		_style_button(_buttons[i], i == _current)
	if emit_signal:
		tab_selected.emit(_current)


func get_current() -> int:
	return _current


func _on_pressed(index: int) -> void:
	select(index, true)


func _style_button(button: Button, selected: bool) -> void:
	button.add_theme_stylebox_override("normal", _tab_surface(selected))
	button.add_theme_stylebox_override("hover", _tab_surface(selected, true))
	button.add_theme_stylebox_override("pressed", _tab_surface(true))
	button.add_theme_stylebox_override("focus", WeTokens.focus_outline())
	button.add_theme_color_override("font_color", WeTokens.TEXT if selected else WeTokens.TEXT_MUTED)
	button.add_theme_color_override("font_hover_color", WeTokens.TEXT)
	button.add_theme_font_size_override("font_size", 12 if compact else 14)


func _tab_surface(selected: bool, hovered: bool = false) -> StyleBoxFlat:
	var style := WeTokens.tab_surface(selected, hovered)
	if compact:
		style.content_margin_left = 8
		style.content_margin_right = 8
		style.set_corner_radius_all(8)
	return style
