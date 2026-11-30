extends Control

const SCORE_W := 108

var _card: PanelContainer
var _scroll: ScrollContainer
var _matches: VBoxContainer
var _calendar_rows: Array = []
var _return_focus: Control
var _unit: Dictionary
var _make_logo: Callable


func show_series(unit: Dictionary, series: Dictionary, stage: String, make_logo: Callable) -> void:
	_unit = unit
	_make_logo = make_logo
	_calendar_rows = TournamentHistory.series_matches(unit, series)
	_return_focus = get_viewport().gui_get_focus_owner()
	top_level = true
	z_index = 120
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var dim := ColorRect.new()
	dim.color = Color(0.025, 0.025, 0.025, 0.68)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.gui_input.connect(func(event: InputEvent):
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			_close()
	)
	add_child(dim)
	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	_card = PanelContainer.new()
	_card.add_theme_stylebox_override("panel", WeTokens.panel(WeTokens.INSET, WeTokens.BORDER_STRONG, 16, 16))
	center.add_child(_card)
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 12)
	_card.add_child(body)

	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 12)
	body.add_child(header)
	var title := _label(stage, 22, WeTokens.TEXT, true)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	var close := Button.new()
	close.text = "×"
	close.tooltip_text = "Закрыть результаты"
	close.accessibility_name = close.tooltip_text
	close.custom_minimum_size = Vector2(32, 32)
	close.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	close.add_theme_font_size_override("font_size", 20)
	close.add_theme_stylebox_override("normal", WeTokens.fill(WeTokens.SURFACE_RAISED, 8))
	close.add_theme_stylebox_override("hover", WeTokens.fill(WeTokens.SURFACE_RAISED.lerp(WeTokens.ACCENT, 0.14), 8))
	close.add_theme_stylebox_override("pressed", WeTokens.fill(WeTokens.ACCENT_SOFT_STRONG, 8))
	close.add_theme_stylebox_override("focus", WeTokens.focus_outline(8))
	close.pressed.connect(_close)
	header.add_child(close)
	body.add_child(_summary(series))

	if _calendar_rows.is_empty():
		body.add_child(_label("Матчи пока не назначены", 13, WeTokens.TEXT_MUTED))
	else:
		_scroll = ScrollContainer.new()
		_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_RESERVE
		var bar := _scroll.get_v_scroll_bar()
		bar.custom_minimum_size.x = 8
		bar.add_theme_stylebox_override("scroll", WeTokens.fill(WeTokens.INSET, 4))
		bar.add_theme_stylebox_override("grabber", WeTokens.fill(WeTokens.TEXT_DIM, 4))
		bar.add_theme_stylebox_override("grabber_highlight", WeTokens.fill(WeTokens.TEXT_MUTED, 4))
		bar.add_theme_stylebox_override("grabber_pressed", WeTokens.fill(WeTokens.ACCENT, 4))
		body.add_child(_scroll)
		_matches = VBoxContainer.new()
		_matches.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_matches.add_theme_constant_override("separation", WeTokens.TABLE_ROW_GAP)
		_scroll.add_child(_matches)
		for i in _calendar_rows.size():
			_matches.add_child(_match_card(_calendar_rows[i], i % 2 == 1))

	resized.connect(_fit)
	_fit.call_deferred()
	close.grab_focus()


func _summary(series: Dictionary) -> Control:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", WeTokens.fill(WeTokens.SURFACE.lerp(WeTokens.ACCENT, 0.10), 12, 12, 12))
	var lineup := HBoxContainer.new()
	lineup.add_theme_constant_override("separation", 12)
	panel.add_child(lineup)
	var winner := int(series.get("winner_id", 0))
	lineup.add_child(_summary_team(int(series.get("home_id", 0)), winner))

	var middle := VBoxContainer.new()
	middle.custom_minimum_size.x = 116
	middle.add_theme_constant_override("separation", 2)
	lineup.add_child(middle)
	var playoff: Dictionary = _unit.get("playoff", {})
	var format := PlayoffRules.normalize_format(playoff.get("format", PlayoffRules.FORMAT_DEFAULT))
	var best_of := format == PlayoffRules.FORMAT_BEST_OF
	var score := "— : —"
	if int(series.get("games_played", 0)) > 0:
		score = "%d : %d" % [
			int(series.get("home_wins" if best_of else "home_goals", 0)),
			int(series.get("away_wins" if best_of else "away_goals", 0))
		]
	var metric := "До %d побед" % int(playoff.get("series_wins", 3)) if best_of else (
		"Сумма голов" if format == PlayoffRules.FORMAT_TWO_LEGGED else "Счёт матча"
	)
	var status := "Завершено" if bool(series.get("complete", false)) else "Серия не завершена"
	for label in [_label(score, 32, WeTokens.TEXT, true), _label(metric, 12, WeTokens.ACCENT), _label(status, 11, WeTokens.TEXT_MUTED)]:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		middle.add_child(label)

	lineup.add_child(_summary_team(int(series.get("away_id", 0)), winner))
	return panel


func _summary_team(id: int, winner: int) -> Control:
	var team := VBoxContainer.new()
	team.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	team.alignment = BoxContainer.ALIGNMENT_CENTER
	team.add_theme_constant_override("separation", 8)
	var logo := CenterContainer.new()
	logo.add_child(_make_logo.call(id, 40))
	team.add_child(logo)
	var name := _team_name(id, 14, WeTokens.ACCENT if id == winner else WeTokens.TEXT)
	name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	team.add_child(name)
	return team


func _match_card(match_row: Dictionary, alternate: bool) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", WeTokens.table_row(alternate, false, 8))
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 8)
	panel.add_child(line)
	var day := _label("День %d" % int(match_row.get("season_day", 0)), 12, WeTokens.TEXT_MUTED)
	day.custom_minimum_size.x = 64
	line.add_child(day)
	var home := int(match_row.get("home_id", 0))
	var away := int(match_row.get("away_id", 0))
	var home_name := _team_name(home, 13, WeTokens.TEXT)
	home_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	line.add_child(home_name)
	line.add_child(_make_logo.call(home, 20))

	var score_panel := PanelContainer.new()
	score_panel.custom_minimum_size.x = SCORE_W
	score_panel.add_theme_stylebox_override("panel", WeTokens.fill(WeTokens.INSET, 8, 8, 2))
	line.add_child(score_panel)
	var figures := VBoxContainer.new()
	figures.add_theme_constant_override("separation", 0)
	score_panel.add_child(figures)
	var result := TournamentHistory.score(match_row).split(" (", true, 1)
	var score := _label(result[0], 16, WeTokens.ACCENT, true)
	score.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	figures.add_child(score)
	if result.size() > 1:
		var note := _label(result[1].trim_suffix(")"), 11, WeTokens.TEXT_MUTED)
		note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		figures.add_child(note)

	line.add_child(_make_logo.call(away, 20))
	line.add_child(_team_name(away, 13, WeTokens.TEXT))
	return panel


func _team_name(id: int, font_size: int, color: Color) -> Label:
	var label := _label(GameSession.club_name(_unit, id) if id > 0 else "—", font_size, color)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.clip_text = true
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	label.tooltip_text = label.text
	label.mouse_filter = Control.MOUSE_FILTER_STOP
	return label


func _label(text: String, font_size: int, color: Color, strong: bool = false) -> Label:
	var label := Label.new()
	label.text = text
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	if strong:
		label.add_theme_font_override("font", WeTokens.font_semibold())
	return label


func _fit() -> void:
	_card.custom_minimum_size.x = clampf(size.x - 32.0, 0.0, 720.0)
	if _scroll != null:
		var chrome := _card.get_combined_minimum_size().y - _scroll.get_combined_minimum_size().y
		_scroll.custom_minimum_size.y = minf(_matches.get_combined_minimum_size().y, maxf(0.0, size.y - chrome - 32.0))


func _input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_close()


func _close() -> void:
	hide()
	if is_instance_valid(_return_focus) and _return_focus.is_visible_in_tree():
		_return_focus.grab_focus()
	queue_free()
