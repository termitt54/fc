class_name PlayerCard
extends VBoxContainer
## Player profile card embedded in the game hub.


signal closed
signal club_requested(club_id: int)
signal country_requested(country_id: int)

const FLAG_SIZE := Vector2(22, 14)
const CLUB_LOGO_SIZE := 18
const PERSONALITY_MAX := 20
const ATTR_MAX := 20
const CAREER_LOGO_SIZE := 18
const CAREER_COL_SEASON := 36.0
const CAREER_COL_TRANSFER := 16.0
const CAREER_COL_APPS := 64.0
const CAREER_COL_STAT := 42.0
const CAREER_COL_MIN := 56.0
const CAREER_COL_RATING := 48.0
const CaHistoryChartScript := preload("res://scenes/game/ca_history_chart.gd")
const MEDAL_COLORS := [Color("#edc36a"), Color("#c4ced9"), Color("#ca9066")]
const MEDAL_ICON := '<svg xmlns="http://www.w3.org/2000/svg" width="16" height="16" viewBox="0 0 16 16"><path fill="white" opacity=".65" d="M3 1h3l2 5 2-5h3l-3 6H6z"/><circle fill="white" cx="8" cy="10" r="4.5"/><circle fill="none" stroke="#555" cx="8" cy="10" r="2.6"/></svg>'
const TRANSFER_ICON := '<svg xmlns="http://www.w3.org/2000/svg" width="16" height="16" viewBox="0 0 16 16"><path fill="none" stroke="white" stroke-width="1.5" stroke-linecap="round" stroke-linejoin="round" d="M2 5h11m-3-3 3 3-3 3m4 3H3m3-3-3 3 3 3"/></svg>'

@onready var _pos_badge: PanelContainer = %PosBadge
@onready var _pos_label: Label = %PosLabel
@onready var _name_label: Label = %NameLabel
@onready var _meta_host: HBoxContainer = %MetaHost
@onready var _stars_host: Control = %StarsHost
@onready var _ability_label: Label = %AbilityLabel
@onready var _close_button: WeButton = %CloseButton
@onready var _facts_host: HFlowContainer = %FactsHost
@onready var _body_host: Control = %BodyHost

var _player_id: int = 0
var _player: Dictionary = {}
var _stars: ReputationStars
var _title_font: Font
var _career_tab := 0
var _medal_icon: Texture2D
var _transfer_icon: Texture2D


func _ready() -> void:
	_close_button.pressed.connect(close)
	_title_font = WeTokens.font_semibold()
	_medal_icon = _career_icon_texture(MEDAL_ICON)
	_transfer_icon = _career_icon_texture(TRANSFER_ICON)
	if _title_font != null:
		_pos_label.add_theme_font_override("font", _title_font)
	_stars = ReputationStars.new()
	_stars.star_size = 15.0
	_stars.star_gap = 2.0
	_stars_host.add_child(_stars)
	_pos_badge.add_theme_stylebox_override(
		"panel",
		WeTokens.panel(WeTokens.ACCENT_SOFT, WeTokens.BORDER, WeTokens.RADIUS_MD, 0)
	)
	visible = false


func open_for(player_id: int) -> void:
	_career_tab = 0
	_player_id = player_id
	_player = GameSession.get_player_profile(player_id)
	if not _player.is_empty():
		PlayerTypes.migrate_compact(_player)
	_rebuild()
	visible = true


func refresh() -> void:
	if not visible or _player_id < 1:
		return
	_player = GameSession.get_player_profile(_player_id)
	if not _player.is_empty():
		PlayerTypes.migrate_compact(_player)
	_rebuild()


func close() -> void:
	if _player_id < 1:
		visible = false
		return
	visible = false
	_player_id = 0
	_player = {}
	closed.emit()


func is_open() -> bool:
	return visible and _player_id > 0


func get_player_id() -> int:
	return _player_id


func suspend() -> void:
	visible = false


func resume() -> void:
	if _player_id > 0:
		visible = true


func _rebuild() -> void:
	_build_identity()
	_build_header_facts()
	_clear_host(_body_host)
	if _player.is_empty():
		var missing := _hint("Игрок не найден")
		missing.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_body_host.add_child(missing)
		return

	var grid := _build_body_grid()
	grid.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_body_host.add_child(grid)


func _build_identity() -> void:
	var pos_code := str(_player.get("position", ""))
	_pos_label.text = PlayerTypes.position_label(pos_code) if not pos_code.is_empty() else "—"
	_pos_badge.tooltip_text = PlayerTypes.position_full_label(pos_code) if not pos_code.is_empty() else ""

	var player_name := str(_player.get("name", "")).strip_edges()
	if player_name.is_empty():
		player_name = "Игрок #%d" % _player_id if _player_id > 0 else "Игрок"
	_name_label.text = player_name

	_build_meta_row()

	if _stars != null:
		_stars.reputation = int(_player.get("reputation", 0))

	var ca := PlayerTypes.ability_of(_player)
	var pa := int(_player.get("potential_ability", ca))
	_ability_label.text = "CA %d · PA %d" % [ca, pa]


func _build_meta_row() -> void:
	_clear_host(_meta_host)
	if _player.is_empty():
		return

	if bool(_player.get("is_retired", false)):
		_meta_host.add_child(_meta_text("Завершил карьеру · сезон %d" % int(_player.get("retired_season", 0))))
		_meta_host.add_child(_meta_dot())

	var age := int(_player.get("age", 0))
	if age > 0:
		_meta_host.add_child(_meta_text("%d %s" % [age, _years_word(age)]))
		_meta_host.add_child(_meta_dot())

	var country_id := int(_player.get("nationality_country_id", 0))
	var country := _load_country(country_id)
	var country_name := str(country.get("name", "")).strip_edges()
	if country_name.is_empty() and country_id > 0:
		country_name = "Сборная #%d" % country_id
	if not country_name.is_empty() or country_id > 0:
		_meta_host.add_child(_country_link(country_id, country_name, str(country.get("flag_path", ""))))
		_meta_host.add_child(_meta_dot())

	var club_id := int(_player.get("club_id", 0))
	if club_id < 1:
		_meta_host.add_child(_meta_text("Свободный агент"))
	else:
		var club := _resolve_club(club_id)
		var club_name := str(club.get("name", "")).strip_edges()
		if club_name.is_empty():
			club_name = "Клуб #%d" % club_id
		_meta_host.add_child(_club_link(club_id, club_name, str(club.get("logo_path", ""))))


func _build_header_facts() -> void:
	_clear_host(_facts_host)
	_facts_host.visible = not _player.is_empty()
	if _player.is_empty():
		return
	if bool(_player.get("is_retired", false)):
		_facts_host.add_child(_fact_chip("Карьера", "Завершена · сезон %d" % int(_player.get("retired_season", 0))))
		return

	var years := int(_player.get("contract_years", 0))
	var contract := "Свободный агент"
	if int(_player.get("club_id", 0)) > 0:
		contract = "%d %s" % [years, _years_word(years)]
	var facts := [
		["Стоимость", _format_money(int(_player.get("value", 0)))],
		["Зарплата", "%s/сез" % _format_money(int(_player.get("wage", 0)))],
		["Контракт", contract],
		["Форма", "%s · %d%%" % [
			PlayerCondition.condition_label(_player),
			PlayerCondition.condition_of(_player),
		]],
		["Мораль", PlayerCondition.morale_label(_player)],
	]
	for fact in facts:
		_facts_host.add_child(_fact_chip(str(fact[0]), str(fact[1])))

	var available := PlayerCondition.is_available(_player)
	_facts_host.add_child(_fact_chip(
		"Готовность",
		PlayerCondition.status_label(_player),
		WeTokens.TEXT if available else WeTokens.DANGER
	))


func _fact_chip(caption: String, value: String, value_color: Color = WeTokens.TEXT) -> PanelContainer:
	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.add_theme_stylebox_override("panel", WeTokens.fill(WeTokens.SURFACE, 8, 12, 8))

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 2)
	card.add_child(box)

	var cap := Label.new()
	cap.text = caption
	cap.add_theme_color_override("font_color", WeTokens.TEXT_MUTED)
	cap.add_theme_font_size_override("font_size", 11)
	box.add_child(cap)

	var val := Label.new()
	val.text = value
	val.add_theme_color_override("font_color", value_color)
	val.add_theme_font_size_override("font_size", 14)
	if _title_font != null:
		val.add_theme_font_override("font", _title_font)
	box.add_child(val)
	return card


func _meta_text(text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_color_override("font_color", WeTokens.TEXT_MUTED)
	label.add_theme_font_size_override("font_size", 13)
	label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return label


func _meta_dot() -> Label:
	var label := Label.new()
	label.text = "·"
	label.add_theme_color_override("font_color", WeTokens.TEXT_DIM)
	label.add_theme_font_size_override("font_size", 13)
	label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return label


func _country_link(country_id: int, country_name: String, flag_path: String) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 5)
	row.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.mouse_filter = Control.MOUSE_FILTER_STOP
	row.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if country_id > 0 else Control.CURSOR_ARROW

	var flag := _make_flag(flag_path)
	if flag != null:
		row.add_child(flag)

	var label := Label.new()
	label.text = country_name if not country_name.is_empty() else "—"
	label.add_theme_color_override("font_color", WeTokens.ACCENT)
	label.add_theme_font_size_override("font_size", 13)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if _title_font != null:
		label.add_theme_font_override("font", _title_font)
	row.add_child(label)

	if country_id > 0:
		row.gui_input.connect(func(event: InputEvent) -> void:
			if event is InputEventMouseButton:
				var mb := event as InputEventMouseButton
				if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
					country_requested.emit(country_id)
		)
		row.mouse_entered.connect(func() -> void:
			label.add_theme_color_override("font_color", WeTokens.TEXT)
		)
		row.mouse_exited.connect(func() -> void:
			label.add_theme_color_override("font_color", WeTokens.ACCENT)
		)
	return row


func _club_link(club_id: int, club_name: String, logo_path: String) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 5)
	row.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.mouse_filter = Control.MOUSE_FILTER_STOP
	row.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if club_id > 0 else Control.CURSOR_ARROW

	row.add_child(_make_logo(logo_path, CLUB_LOGO_SIZE))

	var label := Label.new()
	label.text = club_name
	label.add_theme_color_override("font_color", WeTokens.ACCENT)
	label.add_theme_font_size_override("font_size", 13)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if _title_font != null:
		label.add_theme_font_override("font", _title_font)
	row.add_child(label)

	if club_id > 0:
		row.gui_input.connect(func(event: InputEvent) -> void:
			if event is InputEventMouseButton:
				var mb := event as InputEventMouseButton
				if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
					club_requested.emit(club_id)
		)
		row.mouse_entered.connect(func() -> void:
			label.add_theme_color_override("font_color", WeTokens.TEXT)
		)
		row.mouse_exited.connect(func() -> void:
			label.add_theme_color_override("font_color", WeTokens.ACCENT)
		)
	return row


func _resolve_club(club_id: int) -> Dictionary:
	return GameSession.get_club_identity(club_id)


func _make_flag(path: String) -> Control:
	path = path.strip_edges()
	if path.is_empty():
		return null
	var abs_path := path
	if path.begins_with("user://") or path.begins_with("res://"):
		abs_path = ProjectSettings.globalize_path(path)
	var image := Image.new()
	if image.load(abs_path) != OK:
		return null
	var tex := WeTokens.texture_from_image(image)
	if tex == null:
		return null
	var display := WeTokens.fit_size(
		Vector2i(tex.get_width(), tex.get_height()), int(FLAG_SIZE.y), 16, 28
	)
	return WeTokens.make_tex_rect(tex, display)


func _make_logo(path: String, size: int) -> Control:
	path = path.strip_edges()
	if not path.is_empty():
		var abs_path := path
		if path.begins_with("user://") or path.begins_with("res://"):
			abs_path = ProjectSettings.globalize_path(path)
		var image := Image.new()
		if image.load(abs_path) == OK:
			var tex := WeTokens.texture_from_image(image)
			if tex != null:
				return WeTokens.make_tex_rect(tex, Vector2(size, size))
	var placeholder := ColorRect.new()
	placeholder.custom_minimum_size = Vector2(size, size)
	placeholder.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	placeholder.color = Color(1, 1, 1, 0.08)
	placeholder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return placeholder


func _build_body_grid() -> Control:
	var root := HBoxContainer.new()
	root.add_theme_constant_override("separation", 12)

	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.size_flags_stretch_ratio = 1.15
	left.add_theme_constant_override("separation", 12)
	root.add_child(left)

	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 12)
	root.add_child(right)

	var attributes := _profile_panel("Характеристики", _build_characteristics_content())
	attributes.size_flags_stretch_ratio = 1.4
	left.add_child(attributes)
	var development := _profile_panel("История развития", _build_development_content(), false)
	development.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left.add_child(development)
	right.add_child(_profile_panel("Карьера и статистика", _build_statistics_content()))
	right.add_child(_awards_row())
	return root


func _awards_row() -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	row.add_child(_profile_panel("Трофеи", _hint("Трофеи появятся позже"), false))
	row.add_child(_profile_panel("Личные награды", _hint("Личные награды появятся позже"), false))
	return row


func _profile_panel(title: String, content: Control, scrollable: bool = true) -> PanelContainer:
	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.theme_type_variation = &"ProfilePanel"
	if scrollable:
		card.size_flags_vertical = Control.SIZE_EXPAND_FILL

	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", 8)
	card.add_child(box)

	box.add_child(_block_heading(title))
	if not scrollable:
		box.add_child(content)
		return card

	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(scroll)

	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.add_child(content)
	return card


func _build_statistics_content() -> Control:
	var root := VBoxContainer.new()
	root.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root.add_theme_constant_override("separation", 8)

	var club_totals := PlayerStats.career_totals(_player)
	var club_rows := PlayerStats.with_transfer_fees(
		PlayerStats.timeline(_player),
		GameSession.get_player_transfers(_player_id),
		_player_id
	)
	var national_rows: Array = (_player.get("national_stats", []) as Array).duplicate()
	national_rows.reverse()
	var national_totals := PlayerStats.sum_rows(national_rows)
	root.add_child(_block_heading("За всю карьеру"))
	root.add_child(_career_summary(PlayerStats.sum_rows([club_totals, national_totals])))

	var tabs := WeTabBar.new()
	tabs.compact = true
	root.add_child(tabs)
	tabs.set_tabs(PackedStringArray(["Клуб", "Сборная"]))
	tabs.select(_career_tab, false)

	var medals := _career_medals(club_rows + national_rows)
	var clubs := _career_section(club_totals, club_rows, medals, false)
	var national := _career_section(national_totals, national_rows, medals, true)
	root.add_child(clubs)
	root.add_child(national)
	clubs.visible = _career_tab == 0
	national.visible = _career_tab == 1
	tabs.tab_selected.connect(func(index: int) -> void:
		_career_tab = index
		clubs.visible = index == 0
		national.visible = index == 1
	)
	return root


func _career_section(totals: Dictionary, rows: Array, medals: Dictionary, national: bool) -> VBoxContainer:
	var section := VBoxContainer.new()
	section.add_theme_constant_override("separation", 6)
	section.add_child(_block_heading("Всего за сборную" if national else "Всего за клубы"))
	section.add_child(_career_summary(totals))
	section.add_child(_career_history(rows, medals, national))
	return section


func _career_medals(rows: Array) -> Dictionary:
	# History stores team results and the player's season stints separately.
	var medals: Dictionary = {}
	for row in rows:
		if row is Dictionary:
			medals[Vector2i(int(row.get("season", 0)), int(row.get("club_id", 0)))] = []
	for unit in GameSession.units:
		var title := str(unit.get("label", unit.get("name", "Турнир")))
		var cup := CupCompetition.enabled(unit)
		for result in unit.get("winners", []):
			var season := int(result.get("season", 0))
			var playoff: Array = result.get("playoff", [])
			var regular: Array = result.get("regular", [])
			var playoff_title := title if cup else "%s · Плей-офф" % title
			var regular_title := title if playoff.is_empty() else "%s · Регулярный сезон" % title
			for standings in [[playoff, playoff_title], [regular, regular_title]]:
				for placing in standings[0]:
					_add_career_medal(medals, season, placing, standings[1])
			if playoff.is_empty() and regular.is_empty():
				_add_career_medal(medals, season, result, title)
	return medals


func _add_career_medal(medals: Dictionary, season: int, placing: Dictionary, title: String) -> void:
	var place := int(placing.get("place", 1))
	if place < 1 or place > MEDAL_COLORS.size():
		return
	var key := Vector2i(season, int(placing.get("club_id", 0)))
	if medals.has(key):
		var caption := "Победитель" if place == 1 else "%d-е место" % place
		medals[key].append({"place": place, "tooltip": "%s · %s" % [title, caption]})


func _career_summary(totals: Dictionary) -> Control:
	var flow := HFlowContainer.new()
	flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	flow.add_theme_constant_override("h_separation", 6)
	flow.add_theme_constant_override("v_separation", 6)

	var starts := int(totals.get("starts", 0))
	var rating := PlayerStats.average_rating(totals)
	var yellow := int(totals.get("yellow", 0))
	var red := int(totals.get("red", 0))
	flow.add_child(_career_stat_badge(
		"Матчи",
		_apps_text(starts, PlayerStats.substitute_apps(totals)),
		true,
		"Старты (выходы на замену)"
	))
	flow.add_child(_career_stat_badge("Мин", _format_count(int(totals.get("minutes", 0))), false))
	flow.add_child(_career_stat_badge("Оц.", "%.2f" % rating if rating > 0.0 else "—", true))
	if _is_keeper():
		flow.add_child(_career_stat_badge("Сухие", str(int(totals.get("clean_sheets", 0))), true))
		flow.add_child(_career_stat_badge("Сейвы", _format_count(int(totals.get("saves", 0))), false))
		flow.add_child(_career_stat_badge("Проп.", _format_count(int(totals.get("conceded", 0))), false))
		flow.add_child(_career_stat_badge("Пен.", str(int(totals.get("pen_saved", 0))), false))
	else:
		var pens := int(totals.get("pen_scored", 0)) + int(totals.get("pen_missed", 0))
		flow.add_child(_career_stat_badge("Голы", str(int(totals.get("goals", 0))), true))
		flow.add_child(_career_stat_badge("Пас", str(int(totals.get("assists", 0))), false))
		flow.add_child(_career_stat_badge("Пен.", "%d/%d" % [int(totals.get("pen_scored", 0)), pens], false))
	flow.add_child(_career_stat_badge("ЛИ", str(int(totals.get("motm", 0))), false, "Лучший игрок матча"))
	flow.add_child(_career_stat_badge(
		"ЖК/КК",
		"%d · %d" % [yellow, red],
		false,
		"Жёлтые и красные карточки",
		WeTokens.DANGER if red > 0 else WeTokens.TEXT
	))
	flow.add_child(_career_stat_badge("Травмы", str(int(totals.get("injuries", 0))), false))
	return flow


func _career_history(rows: Array, medals: Dictionary, national: bool) -> Control:
	var wrap := VBoxContainer.new()
	wrap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	wrap.add_theme_constant_override("separation", WeTokens.TABLE_ROW_GAP)

	if rows.is_empty():
		wrap.add_child(_hint("Нет матчей"))
		return wrap

	wrap.add_child(_career_header_row(national))
	var previous_season := -1
	for i in rows.size():
		var entry: Variant = rows[i]
		if typeof(entry) != TYPE_DICTIONARY:
			continue
		var row: Dictionary = entry
		var season := int(row.get("season", 0))
		var awards: Array = medals.get(Vector2i(season, int(row.get("club_id", 0))), [])
		wrap.add_child(_career_data_row(row, season != previous_season, i == 0, i % 2 == 1, awards, national))
		previous_season = season
	return wrap


func _career_header_row(national: bool) -> Control:
	var header := PanelContainer.new()
	header.add_theme_stylebox_override("panel", WeTokens.table_header(8, 4))
	var cols := HBoxContainer.new()
	header.add_child(cols)
	cols.add_theme_constant_override("separation", 8)
	cols.add_child(_career_header_label("С", CAREER_COL_SEASON, "Сезон"))
	var club := _career_header_label("Сборная" if national else "Клуб", 0, "")
	club.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cols.add_child(club)
	if not national:
		cols.add_child(_career_header_label("", CAREER_COL_TRANSFER, ""))
	cols.add_child(_career_header_label("И", CAREER_COL_APPS, "Старты (выходы на замену)"))
	if _is_keeper():
		cols.add_child(_career_header_label("СМ", CAREER_COL_STAT, "Сухие матчи"))
		cols.add_child(_career_header_label("Св", CAREER_COL_STAT, "Сейвы"))
		cols.add_child(_career_header_label("Пр", CAREER_COL_STAT, "Пропущено"))
	else:
		cols.add_child(_career_header_label("Г", CAREER_COL_STAT, "Голы"))
		cols.add_child(_career_header_label("П", CAREER_COL_STAT, "Передачи"))
	cols.add_child(_career_header_label("Мин", CAREER_COL_MIN, "Минуты"))
	cols.add_child(_career_header_label("Оц", CAREER_COL_RATING, "Средняя оценка"))
	return header


func _career_data_row(
	entry: Dictionary, show_season: bool, featured: bool, zebra: bool, medals: Array, national: bool
) -> PanelContainer:
	var row := PanelContainer.new()
	row.add_theme_stylebox_override("panel", _career_row_style(zebra, featured))
	var cols := HBoxContainer.new()
	cols.alignment = BoxContainer.ALIGNMENT_CENTER
	cols.add_theme_constant_override("separation", 8)
	row.add_child(cols)

	var season := int(entry.get("season", 0))
	var season_text := str(season) if show_season and season > 0 else ""
	cols.add_child(_career_value_label(season_text, CAREER_COL_SEASON, "Сезон"))
	cols.add_child(_career_club_cell(entry, medals))
	if not national:
		var fee := int(entry.get(PlayerStats.TRANSFER_FEE_KEY, 0))
		if fee > 0:
			cols.add_child(_career_marker(_transfer_icon, WeTokens.ACCENT, "Стоимость перехода · %s" % _format_money(fee)))
		else:
			cols.add_child(_career_header_label("", CAREER_COL_TRANSFER, ""))
	cols.add_child(_career_value_label(
		_apps_text(int(entry.get("starts", 0)), PlayerStats.substitute_apps(entry)),
		CAREER_COL_APPS,
		"Старты (выходы на замену)",
	))
	if _is_keeper():
		cols.add_child(_career_value_label(str(int(entry.get("clean_sheets", 0))), CAREER_COL_STAT, "Сухие матчи"))
		cols.add_child(_career_value_label(str(int(entry.get("saves", 0))), CAREER_COL_STAT, "Сейвы"))
		cols.add_child(_career_value_label(str(int(entry.get("conceded", 0))), CAREER_COL_STAT, "Пропущено"))
	else:
		cols.add_child(_career_value_label(str(int(entry.get("goals", 0))), CAREER_COL_STAT, "Голы"))
		cols.add_child(_career_value_label(str(int(entry.get("assists", 0))), CAREER_COL_STAT, "Передачи"))
	cols.add_child(_career_value_label(
		_format_count(int(entry.get("minutes", 0))),
		CAREER_COL_MIN,
		"Минуты",
	))
	var rating := PlayerStats.average_rating(entry)
	cols.add_child(_career_value_label(
		"%.2f" % rating if rating > 0.0 else "—",
		CAREER_COL_RATING,
		"Средняя оценка",
		WeTokens.ACCENT
	))
	return row


func _career_club_cell(entry: Dictionary, medals: Array) -> Control:
	var club_id := int(entry.get("club_id", 0))
	var club := _resolve_club(club_id)
	var club_name := _club_full_name(club_id)
	if club_id < 1:
		var empty := Label.new()
		empty.text = "—"
		empty.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		empty.add_theme_color_override("font_color", WeTokens.TEXT_MUTED)
		empty.add_theme_font_size_override("font_size", 12)
		return empty
	return _career_club_link(
		club_id,
		club_name,
		str(club.get("logo_path", "")),
		medals
	)


func _career_club_link(club_id: int, club_name: String, logo_path: String, medals: Array) -> Control:
	var row := HBoxContainer.new()
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_theme_constant_override("separation", 6)
	row.mouse_filter = Control.MOUSE_FILTER_STOP
	row.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if club_id > 0 else Control.CURSOR_ARROW
	row.add_child(_make_logo(logo_path, CAREER_LOGO_SIZE))

	var label := Label.new()
	label.text = club_name
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.clip_text = true
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	label.add_theme_color_override("font_color", WeTokens.TEXT)
	label.add_theme_font_size_override("font_size", 13)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if _title_font != null:
		label.add_theme_font_override("font", _title_font)
	row.add_child(label)

	for medal in medals:
		row.add_child(_career_marker(_medal_icon, MEDAL_COLORS[int(medal["place"]) - 1], str(medal["tooltip"])))

	if club_id > 0:
		row.gui_input.connect(func(event: InputEvent) -> void:
			if event is InputEventMouseButton:
				var mb := event as InputEventMouseButton
				if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
					if NationalTeams.is_team(club_id):
						country_requested.emit(club_id - NationalTeams.TEAM_ID_BASE)
					else:
						club_requested.emit(club_id)
		)
		row.mouse_entered.connect(func() -> void:
			label.add_theme_color_override("font_color", WeTokens.ACCENT)
		)
		row.mouse_exited.connect(func() -> void:
			label.add_theme_color_override("font_color", WeTokens.TEXT)
		)
	return row


func _career_icon_texture(svg: String) -> Texture2D:
	var image := Image.new()
	image.load_svg_from_string(svg, 2.0)
	return ImageTexture.create_from_image(image)


func _career_marker(icon: Texture2D, color: Color, tip: String) -> TextureRect:
	var marker := WeTokens.make_tex_rect(icon, Vector2(CAREER_COL_TRANSFER, 16))
	marker.modulate = color
	marker.mouse_filter = Control.MOUSE_FILTER_STOP
	marker.tooltip_text = tip
	marker.accessibility_name = tip
	return marker


func _career_stat_badge(
	caption: String,
	value: String,
	accent: bool,
	tip: String = "",
	value_color: Color = WeTokens.TEXT
) -> PanelContainer:
	var chip := PanelContainer.new()
	chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	chip.add_theme_stylebox_override("panel", WeTokens.fill(WeTokens.SURFACE, 6, 8, 4))
	if not tip.is_empty():
		chip.tooltip_text = tip

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 6)
	chip.add_child(row)

	var cap := Label.new()
	cap.text = caption
	cap.add_theme_color_override("font_color", WeTokens.TEXT_MUTED)
	cap.add_theme_font_size_override("font_size", 11)
	row.add_child(cap)

	var val := Label.new()
	val.text = value
	val.add_theme_color_override("font_color", WeTokens.ACCENT if accent and value_color == WeTokens.TEXT else value_color)
	val.add_theme_font_size_override("font_size", 12)
	if _title_font != null:
		val.add_theme_font_override("font", _title_font)
	row.add_child(val)
	return chip


func _career_value_label(
	text: String,
	width: float,
	tip: String,
	color: Color = WeTokens.TEXT
) -> Label:
	var label := Label.new()
	label.text = text
	label.custom_minimum_size.x = width
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	label.add_theme_color_override("font_color", color)
	label.add_theme_font_size_override("font_size", 12)
	if not text.is_empty():
		label.tooltip_text = tip
		label.mouse_filter = Control.MOUSE_FILTER_STOP
	return label


func _career_header_label(text: String, width: float, tip: String) -> Label:
	var label := Label.new()
	label.text = text
	if width > 0.0:
		label.custom_minimum_size.x = width
		label.size_flags_horizontal = Control.SIZE_SHRINK_END
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	label.add_theme_color_override("font_color", WeTokens.TEXT_MUTED)
	label.add_theme_font_size_override("font_size", 11)
	if _title_font != null:
		label.add_theme_font_override("font", _title_font)
	if not tip.is_empty():
		label.tooltip_text = tip
		label.mouse_filter = Control.MOUSE_FILTER_STOP
	return label


func _career_row_style(zebra: bool, featured: bool) -> StyleBoxFlat:
	var box := WeTokens.table_row(zebra)
	if featured:
		box.bg_color = box.bg_color.lerp(WeTokens.ACCENT, 0.10)
	return box


func _apps_text(starts: int, subs: int) -> String:
	return "%d (%d)" % [starts, subs]


func _club_full_name(club_id: int) -> String:
	if club_id < 1:
		return "—"
	var club := _resolve_club(club_id)
	var full_name := str(club.get("name", "")).strip_edges()
	if not full_name.is_empty():
		return full_name
	return _club_short_name(club_id)


func _club_short_name(club_id: int) -> String:
	if club_id < 1:
		return "—"
	var club := _resolve_club(club_id)
	var short_name := str(club.get("short_name", "")).strip_edges()
	if not short_name.is_empty():
		return short_name
	var full_name := str(club.get("name", "")).strip_edges()
	return full_name if not full_name.is_empty() else "#%d" % club_id


func _is_keeper() -> bool:
	return PlayerTypes.normalize_position(str(_player.get("position", ""))) == PlayerTypes.POS_GK


func _build_characteristics_content() -> Control:
	var root := VBoxContainer.new()
	root.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root.add_theme_constant_override("separation", 8)
	var reserve_delta := _shows_attribute_deltas()
	var note := ""
	if reserve_delta:
		note = "изменения к сезону %d" % _latest_development_season()
	root.add_child(_build_character_strip(note))
	root.add_child(_build_attributes_block(reserve_delta))
	return root


func _shows_attribute_deltas() -> bool:
	return _player.has("development_deltas") and _latest_development_season() > 0


func _build_character_strip(note: String) -> Control:
	var characters: Array = PlayerTypes.characters_of(_player)
	if characters.is_empty():
		return _hint("Нет данных о характере")

	var wrap := VBoxContainer.new()
	wrap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	wrap.add_theme_constant_override("separation", 8)
	for i in characters.size():
		wrap.add_child(_character_chip(str(characters[i]), note if i == 0 else ""))
	return wrap


func _character_chip(code: String, note: String) -> Control:
	var effect_text := PlayerTypes.character_effect(code)
	var chip := PanelContainer.new()
	chip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	chip.tooltip_text = effect_text
	chip.add_theme_stylebox_override(
		"panel",
		WeTokens.fill(WeTokens.SURFACE, 8, 8, 8)
	)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 2)
	chip.add_child(box)

	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 8)
	box.add_child(head)

	var kicker := Label.new()
	kicker.text = "Характер"
	kicker.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	kicker.add_theme_color_override("font_color", WeTokens.TEXT_DIM)
	kicker.add_theme_font_size_override("font_size", 11)
	head.add_child(kicker)

	var name_label := Label.new()
	name_label.text = PlayerTypes.character_label(code)
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_label.clip_text = true
	name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	name_label.add_theme_color_override("font_color", WeTokens.ACCENT)
	name_label.add_theme_font_size_override("font_size", 15)
	if _title_font != null:
		name_label.add_theme_font_override("font", _title_font)
	head.add_child(name_label)

	if not note.is_empty():
		var note_label := Label.new()
		note_label.text = note
		note_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		note_label.add_theme_color_override("font_color", WeTokens.TEXT_DIM)
		note_label.add_theme_font_size_override("font_size", 11)
		head.add_child(note_label)

	if not effect_text.is_empty():
		var effect := Label.new()
		effect.text = effect_text
		effect.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		effect.add_theme_color_override("font_color", WeTokens.TEXT_MUTED)
		effect.add_theme_font_size_override("font_size", 12)
		box.add_child(effect)
	return chip


func _build_development_content() -> Control:
	var chart := CaHistoryChartScript.new()
	chart.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	chart.size_flags_vertical = Control.SIZE_EXPAND_FILL
	chart.set_points(_development_points())
	return chart


func _development_points() -> Array:
	var raw: Variant = _player.get("development_history", null)
	var points: Array = []
	if typeof(raw) == TYPE_ARRAY:
		for row in raw:
			if typeof(row) != TYPE_DICTIONARY:
				continue
			points.append({
				"season": int(row.get("season", 0)),
				"ca": int(row.get("ca", 0)),
			})
	if points.is_empty():
		points.append({
			"season": maxi(int(GameSession.season_number), 1),
			"ca": int(_player.get("current_ability", _player.get("overall", 0))),
		})
	return points


func _latest_development_season() -> int:
	var points := _development_points()
	if points.is_empty():
		return 0
	return int((points.back() as Dictionary).get("season", 0))


func _attribute_delta(group: String, key: String) -> int:
	var raw: Variant = _player.get("development_deltas", null)
	if typeof(raw) != TYPE_DICTIONARY:
		return 0
	var group_data: Variant = (raw as Dictionary).get(group, null)
	if typeof(group_data) != TYPE_DICTIONARY:
		return 0
	return int((group_data as Dictionary).get(key, 0))


func _build_attributes_block(reserve_delta: bool) -> Control:
	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", 8)

	var attributes: Dictionary = _player.get("attributes", {})
	if attributes.is_empty():
		box.add_child(_hint("Атрибуты отсутствуют — начните новую игру"))
		return box

	var rows: Array = [
		[PlayerTypes.ATTR_GROUP_TECHNICAL, PlayerTypes.ATTR_GROUP_PHYSICAL],
		[PlayerTypes.ATTR_GROUP_SET_PIECES],
	]
	if _is_keeper():
		rows = [
			[PlayerTypes.ATTR_GROUP_TECHNICAL, PlayerTypes.ATTR_GROUP_GOALKEEPING],
			[PlayerTypes.ATTR_GROUP_PHYSICAL, PlayerTypes.ATTR_GROUP_SET_PIECES],
		]
	box.add_child(_attribute_columns(rows, attributes, reserve_delta))
	return box


func _attribute_columns(rows: Array, attributes: Dictionary, reserve_delta: bool) -> Control:
	var stack := VBoxContainer.new()
	stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stack.add_theme_constant_override("separation", 8)
	for pair in rows:
		var row := HBoxContainer.new()
		row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_theme_constant_override("separation", 8)
		var present: Array[String] = []
		for group in pair:
			var group_data: Variant = attributes.get(group, null)
			if typeof(group_data) == TYPE_DICTIONARY and attributes.has(group):
				present.append(str(group))
		if present.is_empty():
			continue
		var wide := present.size() == 1
		for group in present:
			row.add_child(_attribute_group_panel(
				group,
				attributes.get(group, {}),
				reserve_delta,
				wide
			))
		stack.add_child(row)
	return stack


func _attribute_group_panel(
	group: String,
	group_data: Dictionary,
	reserve_delta: bool,
	wide: bool
) -> Control:
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	panel.add_theme_stylebox_override("panel", WeTokens.fill(WeTokens.SURFACE, 8, 8, 8))

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 4)
	panel.add_child(col)

	var title := Label.new()
	title.text = PlayerTypes.attr_group_label(group)
	title.add_theme_color_override("font_color", WeTokens.TEXT_MUTED)
	title.add_theme_font_size_override("font_size", 12)
	if _title_font != null:
		title.add_theme_font_override("font", _title_font)
	col.add_child(title)

	var keys: Array = PlayerTypes.attribute_keys_for_group(group)
	var shown: Array[String] = []
	var name_width := 64.0
	for key in keys:
		if not group_data.has(key):
			continue
		var label_text := PlayerTypes.attribute_label(str(key))
		shown.append(label_text)
		name_width = maxf(name_width, _text_width(label_text, 13) + 4.0)

	var side_by_side := wide and shown.size() > 1 and shown.size() <= 3
	var list: BoxContainer = HBoxContainer.new() if side_by_side else VBoxContainer.new()
	list.add_theme_constant_override("separation", 12 if side_by_side else 2)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_child(list)
	var index := 0
	for key in keys:
		if not group_data.has(key):
			continue
		var label_text := shown[index]
		index += 1
		var meter := _attribute_meter(
			label_text,
			int(group_data.get(key, 0)),
			_attribute_delta(group, str(key)),
			reserve_delta,
			_text_width(label_text, 13) + 4.0 if side_by_side else name_width
		)
		if side_by_side:
			meter.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		list.add_child(meter)
	return panel


func _attribute_meter(
	label_text: String,
	value: int,
	delta: int,
	reserve_delta: bool,
	name_width: float
) -> Control:
	var level := clampi(value, 0, ATTR_MAX)
	var color := _attr_color(level)
	var row := HBoxContainer.new()
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.custom_minimum_size.y = 24
	row.add_theme_constant_override("separation", 8)
	row.tooltip_text = _attribute_tooltip(label_text, level, delta)
	row.add_child(_attribute_score(level, color))
	if reserve_delta:
		row.add_child(_attribute_delta_label(delta))

	var name := Label.new()
	name.text = label_text
	name.custom_minimum_size.x = name_width
	name.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	name.clip_text = true
	name.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	name.mouse_filter = Control.MOUSE_FILTER_IGNORE
	name.add_theme_color_override("font_color", WeTokens.TEXT)
	name.add_theme_font_size_override("font_size", 13)
	row.add_child(name)

	var meter := AttributeMeter.new()
	meter.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	meter.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	meter.set_level(level, color)
	row.add_child(meter)
	return row


func _attribute_score(level: int, color: Color) -> Control:
	var chip := PanelContainer.new()
	chip.custom_minimum_size = Vector2(32, 22)
	chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bg := color
	bg.a = 0.18
	chip.add_theme_stylebox_override("panel", WeTokens.fill(bg, 6, 4, 1))

	var value_label := Label.new()
	value_label.text = str(level)
	value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	value_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	value_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	value_label.add_theme_color_override("font_color", color)
	value_label.add_theme_font_size_override("font_size", 14)
	if _title_font != null:
		value_label.add_theme_font_override("font", _title_font)
	chip.add_child(value_label)
	return chip


func _attribute_delta_label(delta: int) -> Control:
	var label := Label.new()
	label.custom_minimum_size = Vector2(26, 0)
	label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", 12)
	if _title_font != null:
		label.add_theme_font_override("font", _title_font)
	if delta > 0:
		label.text = "+%d" % delta
		label.add_theme_color_override("font_color", WeTokens.SUCCESS)
		label.tooltip_text = "Прирост к сезону %d" % _latest_development_season()
	elif delta < 0:
		label.text = str(delta)
		label.add_theme_color_override("font_color", WeTokens.DANGER)
		label.tooltip_text = "Спад к сезону %d" % _latest_development_season()
	return label


func _text_width(text: String, font_size: int) -> float:
	var font := WeTokens.font()
	if font == null:
		return float(text.length()) * float(font_size) * 0.56
	return font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x


func _attribute_tooltip(label_text: String, level: int, delta: int) -> String:
	var text := "%s · %d из %d" % [label_text, level, ATTR_MAX]
	if delta > 0:
		text += " · +%d к сезону %d" % [delta, _latest_development_season()]
	elif delta < 0:
		text += " · %d к сезону %d" % [delta, _latest_development_season()]
	return text


func _block_heading(text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.theme_type_variation = &"ProfileHeading"
	label.clip_text = true
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	return label


func _attr_color(value: int) -> Color:
	if value >= 16:
		return WeTokens.ACCENT
	if value >= 10:
		return WeTokens.TEXT
	if value >= 7:
		return WeTokens.TEXT_MUTED
	return WeTokens.TEXT_DIM


func _hint(text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_color_override("font_color", WeTokens.TEXT_DIM)
	label.add_theme_font_size_override("font_size", 12)
	return label


func _load_country(country_id: int) -> Dictionary:
	if country_id < 1 or not WorldDatabase.is_ready():
		return {}
	var result: Dictionary = CountryRepository.new().get_by_id(country_id)
	if result.get("success", false):
		return result.get("data", {})
	return {}


func _format_money(amount: int) -> String:
	var value := absi(amount)
	var chunks: Array[String] = []
	if value == 0:
		chunks.append("0")
	else:
		while value > 0:
			var part := value % 1000
			value /= 1000
			if value > 0:
				chunks.push_front("%03d" % part)
			else:
				chunks.push_front(str(part))
	var text := " ".join(chunks)
	if amount < 0:
		return "-%s €" % text
	return "%s €" % text


func _format_count(amount: int) -> String:
	var value := absi(amount)
	var chunks: Array[String] = []
	if value == 0:
		return "0"
	while value > 0:
		var part := value % 1000
		value /= 1000
		if value > 0:
			chunks.push_front("%03d" % part)
		else:
			chunks.push_front(str(part))
	var text := " ".join(chunks)
	return "-%s" % text if amount < 0 else text


func _years_word(years: int) -> String:
	var n := absi(years) % 100
	var n1 := n % 10
	if n > 10 and n < 20:
		return "лет"
	if n1 == 1:
		return "год"
	if n1 >= 2 and n1 <= 4:
		return "года"
	return "лет"


func _clear_host(host: Node) -> void:
	for child in host.get_children():
		host.remove_child(child)
		child.queue_free()


class AttributeMeter extends Control:
	const SEGMENTS := 20

	var level: int = 0
	var _fill_box: StyleBoxFlat
	var _track_box: StyleBoxFlat


	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		custom_minimum_size = Vector2(48, 8)
		_fill_box = WeTokens.fill(Color.WHITE, 4)
		_track_box = WeTokens.fill(Color(1, 1, 1, 0.08), 4)


	func set_level(value: int, color: Color) -> void:
		level = clampi(value, 0, SEGMENTS)
		_fill_box.bg_color = color
		queue_redraw()


	func _draw() -> void:
		var width := size.x
		var height := size.y
		if width < 4.0 or height < 1.0 or _fill_box == null or _track_box == null:
			return
		var radius := int(floor(height / 2.0))
		_track_box.set_corner_radius_all(radius)
		draw_style_box(_track_box, Rect2(0, 0, width, height))
		var filled := width * float(level) / float(SEGMENTS)
		if filled > 0.5:
			var fill_radius := radius if filled >= height else int(floor(filled / 2.0))
			_fill_box.set_corner_radius_all(fill_radius)
			draw_style_box(_fill_box, Rect2(0, 0, filled, height))
		if width < 120.0:
			return
		for i in range(1, SEGMENTS):
			var x := width * float(i) / float(SEGMENTS)
			var major := i % 5 == 0
			var on_fill := float(i) <= float(level)
			var tick := Color(0.03, 0.05, 0.07, 0.42 if major else 0.24)
			if not on_fill:
				tick = Color(1, 1, 1, 0.2 if major else 0.1)
			var inset := 1.0 if major else 2.0
			draw_line(Vector2(x, inset), Vector2(x, height - inset), tick, 1.0)
