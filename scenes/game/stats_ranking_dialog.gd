extends Control

const TeamsView := preload("res://scenes/game/teams_view.gd")
const PAGE_SIZE := 20

@onready var _card: PanelContainer = %Card
@onready var _heading: MarginContainer = %Heading
@onready var _scroll: ScrollContainer = %Scroll
@onready var _rows: VBoxContainer = %RankingRows
@onready var _title: Label = %Title
@onready var _period: Label = %Period
@onready var _close: Button = %CloseButton
@onready var _previous: Button = %PreviousPage
@onready var _next: Button = %NextPage
@onready var _page_input: LineEdit = %PageNumber
@onready var _range_label: Label = %PageRange
@onready var _page_total: Label = %PageTotal

var _total := 0
var _page := 1
var _page_count := 1
var _render_rows: Callable
var _return_focus: Control


func _ready() -> void:
	_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_RESERVE
	_close.pressed.connect(close)
	_previous.pressed.connect(func(): _show_page(_page - 1))
	_next.pressed.connect(func(): _show_page(_page + 1))
	_page_input.text_submitted.connect(_submit_page)
	_page_input.focus_exited.connect(func(): _page_input.text = str(_page))
	%Dim.gui_input.connect(_dismiss_on_backdrop)
	resized.connect(_fit_rows)
	_rows.resized.connect(_fit_heading)
	_scroll.resized.connect(_fit_heading)


func show_ranking(
	title: String, period: String, total: int, accent: Color, header: Control, render_rows: Callable
) -> void:
	_return_focus = get_viewport().gui_get_focus_owner()
	_total = total
	_page_count = ceili(float(total) / PAGE_SIZE)
	_render_rows = render_rows
	_title.text = title
	_period.text = period
	_page_total.text = "/ %d" % _page_count
	_heading.add_child(header)
	_style(accent)
	_show_page(1)
	_close.grab_focus()


func close() -> void:
	hide()
	if is_instance_valid(_return_focus) and _return_focus.is_visible_in_tree():
		_return_focus.grab_focus()
	queue_free()


func _dismiss_on_backdrop(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		close()


func _input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close()


func _submit_page(value: String) -> void:
	if value.strip_edges().is_valid_int():
		_show_page(int(value))
	else:
		_page_input.text = str(_page)


func _show_page(requested: int) -> void:
	_page = clampi(requested, 1, _page_count)
	var offset := (_page - 1) * PAGE_SIZE
	var last := mini(offset + PAGE_SIZE, _total)
	_page_input.text = str(_page)
	for row in _rows.get_children():
		_rows.remove_child(row)
		row.queue_free()
	_render_rows.call(_rows, offset, PAGE_SIZE)
	_range_label.text = "%s–%s из %s" % [
		TeamsView.grouped_int(offset + 1), TeamsView.grouped_int(last), TeamsView.grouped_int(_total)
	]
	_previous.disabled = _page == 1
	_next.disabled = _page == _page_count
	var last_control: Control = _page_input if _next.disabled else _next
	_close.focus_previous = _close.get_path_to(last_control)
	_page_input.focus_next = _page_input.get_path_to(last_control if last_control == _next else _close)
	_next.focus_next = _next.get_path_to(_close)
	_scroll.scroll_vertical = 0
	_fit_rows.call_deferred()


func _fit_rows() -> void:
	_card.custom_minimum_size.x = clampf(size.x - 32.0, 0.0, 560.0)
	var chrome := _card.get_combined_minimum_size().y - _scroll.get_combined_minimum_size().y
	_scroll.custom_minimum_size.y = minf(_rows.get_combined_minimum_size().y, maxf(0.0, size.y - chrome - 32.0))


func _fit_heading() -> void:
	_heading.add_theme_constant_override("margin_right", maxi(0, roundi(_scroll.size.x - _rows.size.x)))


func _style(accent: Color) -> void:
	_card.add_theme_stylebox_override("panel", WeTokens.panel(WeTokens.INSET, WeTokens.BORDER_STRONG, 16, 0))
	var header := WeTokens.fill(WeTokens.SURFACE.lerp(accent, 0.07), 16, 16, 12)
	header.corner_radius_bottom_left = 0
	header.corner_radius_bottom_right = 0
	%Masthead.add_theme_stylebox_override("panel", header)
	var footer := WeTokens.fill(WeTokens.SURFACE, 16, 16, 8)
	footer.corner_radius_top_left = 0
	footer.corner_radius_top_right = 0
	%Footer.add_theme_stylebox_override("panel", footer)
	_title.add_theme_font_override("font", WeTokens.font_semibold())
	_title.add_theme_color_override("font_color", WeTokens.TEXT)
	_period.add_theme_color_override("font_color", accent)
	_range_label.add_theme_color_override("font_color", WeTokens.TEXT_MUTED)
	_page_total.add_theme_color_override("font_color", WeTokens.TEXT_MUTED)

	var normal := WeTokens.fill(WeTokens.SURFACE_RAISED, 8)
	var hover := WeTokens.fill(WeTokens.SURFACE_RAISED.lerp(accent, 0.14), 8)
	var pressed := WeTokens.fill(WeTokens.SURFACE_RAISED.lerp(accent, 0.24), 8)
	var disabled := WeTokens.fill(WeTokens.SURFACE, 8)
	var focus := WeTokens.focus_outline(8)
	for button in [_close, _previous, _next]:
		button.add_theme_stylebox_override("normal", normal)
		button.add_theme_stylebox_override("hover", hover)
		button.add_theme_stylebox_override("pressed", pressed)
		button.add_theme_stylebox_override("hover_pressed", pressed)
		button.add_theme_stylebox_override("disabled", disabled)
		button.add_theme_stylebox_override("focus", focus)
		button.add_theme_color_override("font_color", WeTokens.TEXT)
		button.add_theme_color_override("font_hover_color", accent)
		button.add_theme_color_override("font_pressed_color", accent)
		button.add_theme_color_override("font_hover_pressed_color", accent)
		button.add_theme_color_override("font_focus_color", WeTokens.TEXT)
		button.add_theme_color_override("font_disabled_color", WeTokens.TEXT_DIM)

	_page_input.add_theme_stylebox_override("normal", WeTokens.panel(WeTokens.INSET, WeTokens.BORDER, 8, 4))
	_page_input.add_theme_stylebox_override("focus", focus)
	_page_input.add_theme_color_override("font_color", WeTokens.TEXT)
	_page_input.add_theme_color_override("caret_color", accent)
	_page_input.add_theme_color_override("selection_color", WeTokens.ACCENT_SOFT_STRONG)

	var scrollbar := _scroll.get_v_scroll_bar()
	scrollbar.custom_minimum_size.x = 8
	scrollbar.add_theme_stylebox_override("scroll", WeTokens.fill(WeTokens.INSET, 4))
	scrollbar.add_theme_stylebox_override("grabber", WeTokens.fill(WeTokens.SURFACE_RAISED, 4))
	scrollbar.add_theme_stylebox_override("grabber_highlight", WeTokens.fill(WeTokens.TEXT_DIM, 4))
	scrollbar.add_theme_stylebox_override("grabber_pressed", WeTokens.fill(WeTokens.TEXT_MUTED, 4))
