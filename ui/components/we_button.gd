class_name WeButton
extends Button
## Custom editor button with intentional variants.


enum Kind { PRIMARY, GHOST, DANGER, LINK }

@export var kind: Kind = Kind.GHOST:
	set(value):
		kind = value
		if is_node_ready():
			_apply_kind()


func _ready() -> void:
	if focus_mode == Control.FOCUS_NONE:
		focus_mode = Control.FOCUS_ALL
	if kind != Kind.LINK:
		custom_minimum_size.y = maxf(custom_minimum_size.y, 36.0)
	_apply_kind()


func _apply_kind() -> void:
	if kind == Kind.LINK:
		_apply_link_styles()
		return

	var ink := WeTokens.TEXT
	var normal := WeTokens.SURFACE
	var hover := WeTokens.SURFACE_RAISED
	var pressed := WeTokens.INSET
	var border := WeTokens.BORDER_STRONG
	if kind == Kind.PRIMARY:
		normal = WeTokens.SURFACE_RAISED.lerp(WeTokens.ACCENT, 0.22)
		hover = WeTokens.SURFACE_RAISED.lerp(WeTokens.ACCENT, 0.30)
		pressed = WeTokens.SURFACE_RAISED.lerp(WeTokens.ACCENT, 0.16)
		border = WeTokens.BORDER_FOCUS.darkened(0.30)
	elif kind == Kind.DANGER:
		ink = WeTokens.DANGER
		normal = WeTokens.DANGER_SOFT
		hover = WeTokens.SURFACE_RAISED

	add_theme_stylebox_override("normal", _box(normal, border))
	add_theme_stylebox_override("hover", _box(hover, border))
	add_theme_stylebox_override("pressed", _box(pressed, border))
	add_theme_stylebox_override("hover_pressed", _box(pressed, border))
	add_theme_stylebox_override("focus", WeTokens.focus_outline())
	add_theme_stylebox_override("disabled", _box(WeTokens.INSET, WeTokens.BORDER))
	for role in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
		add_theme_color_override(role, ink)
	add_theme_color_override("font_disabled_color", WeTokens.TEXT_DIM)
	add_theme_font_size_override("font_size", 13)


func _apply_link_styles() -> void:
	flat = true
	var kept_min := custom_minimum_size
	var empty := StyleBoxEmpty.new()
	empty.content_margin_left = 0
	empty.content_margin_right = 4
	empty.content_margin_top = 2
	empty.content_margin_bottom = 2
	add_theme_stylebox_override("normal", empty)
	add_theme_stylebox_override("hover", empty)
	add_theme_stylebox_override("pressed", empty)
	add_theme_stylebox_override("focus", WeTokens.focus_outline(4))
	add_theme_stylebox_override("disabled", empty)
	add_theme_color_override("font_color", WeTokens.TEXT_MUTED)
	add_theme_color_override("font_hover_color", WeTokens.ACCENT)
	add_theme_color_override("font_pressed_color", WeTokens.ACCENT_DIM)
	add_theme_color_override("font_focus_color", WeTokens.ACCENT)
	add_theme_color_override("font_disabled_color", WeTokens.TEXT_DIM)
	add_theme_font_size_override("font_size", 13)
	# Keep ellipsis/clip working for long link labels (e.g. league name).
	text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	if kept_min != Vector2.ZERO:
		custom_minimum_size = kept_min


func _box(bg: Color, border: Color) -> StyleBoxFlat:
	var box := WeTokens.panel(bg, border, WeTokens.RADIUS_SM, 8)
	box.content_margin_left = 12
	box.content_margin_right = 12
	return box
