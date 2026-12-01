extends WeModal
## Round builder. Each round lists place ranges from divisions; winners carry forward.
## Saved config stays slot-based so the cup engine does not change.

signal saved

var _cup: Dictionary
var _sources: Array = []
var _stages: Array = []
var _list: VBoxContainer
var _active: CheckBox
var _summary: Label
var _next_button: WeButton
var _round_status: Array = []
var _member_counts := {}


func _ready() -> void:
	super._ready()
	close_on_dim = false
	z_index = 120
	set_card_size(1080, 860)
	set_body_separation(10)

	var hint := Label.new()
	hint.text = "Соберите кубок сверху вниз. В раунде нажмите «Добавить места» и укажите дивизион и места: сыграют клубы, которые займут эти места. Победители сами переходят в следующий раунд."
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.add_theme_color_override("font_color", WeTokens.TEXT_MUTED)
	get_body().add_child(hint)

	_active = CheckBox.new()
	_active.text = "Кубок проводится"
	_active.toggled.connect(func(_on: bool) -> void: _refresh_status())
	get_body().add_child(_active)

	_summary = Label.new()
	_summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_summary.add_theme_font_override("font", WeTokens.font_semibold())
	_summary.add_theme_font_size_override("font_size", 15)
	get_body().add_child(_summary)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	get_body().add_child(scroll)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 12)
	scroll.add_child(_list)

	_next_button = WeButton.new()
	_next_button.kind = WeButton.Kind.PRIMARY
	_next_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_next_button.pressed.connect(_on_next_pressed)
	get_body().add_child(_next_button)

	confirmed.connect(_save)
	cancelled.connect(func() -> void: close())


func open_editor(cup: Dictionary, sources: Array) -> void:
	_cup = cup
	var loaded := CompetitionUnitRepository.new().get_by_competition(int(cup.get("competition_id", 0)))
	var available: Array = loaded.get("data", sources) if loaded.get("success", false) else sources
	_sources = available.filter(func(unit) -> bool: return str(unit.get("unit_kind", "")) == "DIVISION")
	_member_counts.clear()
	for source in _sources:
		var members := CompetitionUnitRepository.new().get_club_ids(int(source["id"]))
		_member_counts[int(source["id"])] = members.get("data", []).size()
	var config := CupFormatRepository.new().get_config(int(cup["id"]))
	_stages = config.get("stages", []).duplicate(true)
	_upgrade_slots()
	for stage in _stages:
		_ensure_entries(stage)
	_active.set_pressed_no_signal(not _stages.is_empty())
	clear_error()
	set_title("Конструктор кубка · " + str(cup.get("name", "")))
	set_confirm_text("Сохранить кубок")
	_render()
	open()


func _render() -> void:
	for child in _list.get_children():
		_list.remove_child(child)
		child.queue_free()
	_round_status.clear()
	if _stages.is_empty():
		_list.add_child(_empty_state())
	for index in _stages.size():
		_list.add_child(_round_card(index))
	_refresh_status()


func _empty_state() -> Control:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", WeTokens.panel(WeTokens.INSET, WeTokens.BORDER, WeTokens.RADIUS_MD, 18))
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	panel.add_child(box)
	var title := Label.new()
	title.text = "Раундов пока нет"
	title.add_theme_font_override("font", WeTokens.font_semibold())
	title.add_theme_font_size_override("font_size", 16)
	box.add_child(title)
	var text := Label.new()
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.add_theme_color_override("font_color", WeTokens.TEXT_MUTED)
	text.text = "Нажмите «Добавить первый раунд» внизу. В раунде нажмите «Добавить места», выберите дивизион и укажите места, например с 1 по 4."
	box.add_child(text)
	return panel


func _round_card(index: int) -> Control:
	var stage: Dictionary = _stages[index]
	_ensure_entries(stage)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", WeTokens.panel(WeTokens.SURFACE, WeTokens.BORDER, WeTokens.RADIUS_MD, 14))
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	panel.add_child(box)

	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 8)
	box.add_child(header)
	header.add_child(_badge(index + 1))
	var name := LineEdit.new()
	name.text = str(stage.get("name", ""))
	name.placeholder_text = "Название раунда"
	name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name.text_changed.connect(_on_name_changed.bind(index))
	header.add_child(name)
	var up := _link_button("Выше")
	up.disabled = index == 0
	up.pressed.connect(_move_round.bind(index, -1))
	header.add_child(up)
	var down := _link_button("Ниже")
	down.disabled = index == _stages.size() - 1
	down.pressed.connect(_move_round.bind(index, 1))
	header.add_child(down)
	var remove := _link_button("Удалить")
	remove.pressed.connect(_remove_round.bind(index))
	header.add_child(remove)

	var status := Label.new()
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status.add_theme_font_size_override("font_size", 13)
	box.add_child(status)
	_round_status.append(status)

	box.add_child(_section("Кто входит"))
	var carry := _carry(index)
	if index > 0:
		var previous := str(_stages[index - 1].get("name", "предыдущего раунда"))
		var carried := _teams(carry) + " из «" + previous + "» уже в этом раунде" if carry > 0 else "Из предыдущего раунда пока никто не переходит"
		box.add_child(_banner(carried, carry < 2 and _entry_count(index) == 0))
	if _sources.is_empty():
		var missing := Label.new()
		missing.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		missing.text = "В этом турнире нет дивизионов. Добавьте дивизион в состав турнира: места берутся из его итоговой таблицы."
		missing.add_theme_color_override("font_color", WeTokens.DANGER)
		box.add_child(missing)

	var entries: Array = stage["entries"]
	for entry_index in entries.size():
		box.add_child(_entry_row(index, entry_index))

	var add_places := WeButton.new()
	add_places.text = "+ Добавить места"
	add_places.kind = WeButton.Kind.PRIMARY if entries.is_empty() and carry == 0 else WeButton.Kind.GHOST
	add_places.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_places.pressed.connect(_add_entry.bind(index))
	box.add_child(add_places)

	box.add_child(_section("Как играют"))
	var play := HBoxContainer.new()
	play.add_theme_constant_override("separation", 10)
	box.add_child(play)
	var kind_items := [["KNOCKOUT", "Плей-офф"], ["GROUPS", "Группы"]]
	var kind_field := _options(kind_items, str(stage.get("kind", "KNOCKOUT")))
	kind_field.item_selected.connect(_on_choice.bind(index, "kind", kind_items, true))
	play.add_child(_column("Формат", kind_field))
	if str(stage.get("kind", "KNOCKOUT")) == "GROUPS":
		var groups := _spin(int(stage.get("groups", 2)), 1, 512)
		groups.value_changed.connect(_on_number.bind(index, "groups"))
		play.add_child(_column("Групп", groups))
		var qualify := _spin(int(stage.get("qualify", 1)), 1, 512)
		qualify.value_changed.connect(_on_number.bind(index, "qualify"))
		play.add_child(_column("Из группы выходят", qualify))
		var rounds := _spin(int(stage.get("legs", 1)), 1, 2)
		rounds.value_changed.connect(_on_number.bind(index, "legs"))
		play.add_child(_column("Кругов", rounds))
	else:
		var advance := _spin(int(stage.get("advance", 1)), 1, 4096)
		advance.value_changed.connect(_on_number.bind(index, "advance"))
		play.add_child(_column("Дальше проходят", advance))
		var legs := _spin(int(stage.get("legs", 1)), 1, 2)
		legs.value_changed.connect(_on_number.bind(index, "legs"))
		play.add_child(_column("Матчей в паре", legs))

	var extra := HBoxContainer.new()
	extra.add_theme_constant_override("separation", 10)
	box.add_child(extra)
	var draw_items := [["RANDOM", "Свободная"], ["ELO", "Корзины по Elo"], ["REPUTATION", "Корзины по репутации"], ["DIVISION", "Корзины по дивизионам"]]
	var draw_field := _options(draw_items, str(stage.get("draw", "RANDOM")))
	draw_field.item_selected.connect(_on_choice.bind(index, "draw", draw_items, false))
	extra.add_child(_column("Жеребьёвка", draw_field))
	var start_day := _spin(int(stage.get("start_day", 1)), 1, 10000)
	start_day.value_changed.connect(_on_number.bind(index, "start_day"))
	extra.add_child(_column("Не раньше дня", start_day))
	var gap := _spin(int(stage.get("gap", 2)), 1, 30)
	gap.value_changed.connect(_on_number.bind(index, "gap"))
	extra.add_child(_column("Дней между матчами", gap))
	var neutral_box := VBoxContainer.new()
	neutral_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	neutral_box.add_child(_section("Поле"))
	var neutral := CheckBox.new()
	neutral.text = "Нейтральное"
	neutral.button_pressed = bool(stage.get("neutral", false))
	neutral.toggled.connect(_on_flag.bind(index, "neutral"))
	neutral_box.add_child(neutral)
	extra.add_child(neutral_box)
	return panel


func _entry_row(round_index: int, entry_index: int) -> Control:
	var entry: Dictionary = _stages[round_index]["entries"][entry_index]
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.add_theme_stylebox_override("panel", WeTokens.fill(WeTokens.INSET, WeTokens.RADIUS_SM, 8, 8))
	panel.add_child(row)

	var source_select := OptionButton.new()
	source_select.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	source_select.custom_minimum_size.x = 220
	source_select.add_item("Выберите дивизион", 0)
	var unit_id := int(entry.get("unit_id", 0))
	for source in _sources:
		var id := int(source["id"])
		source_select.add_item(str(source["name"]), id)
		if id == unit_id:
			source_select.select(source_select.item_count - 1)
	source_select.item_selected.connect(_on_unit_selected.bind(round_index, entry_index, source_select))
	row.add_child(source_select)

	var from_label := Label.new()
	from_label.text = "места с"
	from_label.add_theme_color_override("font_color", WeTokens.TEXT_MUTED)
	row.add_child(from_label)
	var maximum := maxi(int(_member_counts.get(unit_id, 1)), 1)
	var place_from := _spin(int(entry.get("place_from", 1)), 1, maximum)
	place_from.custom_minimum_size.x = 78
	place_from.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	place_from.editable = unit_id > 0
	place_from.value_changed.connect(_set_place.bind(round_index, entry_index, "place_from"))
	row.add_child(place_from)
	var to_label := Label.new()
	to_label.text = "по"
	to_label.add_theme_color_override("font_color", WeTokens.TEXT_MUTED)
	row.add_child(to_label)
	var place_to := _spin(int(entry.get("place_to", 1)), 1, maximum)
	place_to.custom_minimum_size.x = 78
	place_to.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	place_to.editable = unit_id > 0
	place_to.value_changed.connect(_set_place.bind(round_index, entry_index, "place_to"))
	row.add_child(place_to)
	var remove := _link_button("Убрать")
	remove.pressed.connect(_remove_entry.bind(round_index, entry_index))
	row.add_child(remove)
	return panel


func _on_next_pressed() -> void:
	if not _active.button_pressed:
		_active.set_pressed_no_signal(true)
		if not _stages.is_empty():
			_refresh_status()
			return
	_stages.append(_blank_round())
	_render()


func _blank_round() -> Dictionary:
	return {
		"name": "Раунд %d" % (_stages.size() + 1),
		"kind": "KNOCKOUT",
		"draw": "RANDOM",
		"legs": 1,
		"groups": 2,
		"qualify": 1,
		"advance": 1,
		"gap": 2,
		"start_day": 1,
		"neutral": false,
		"entries": [],
		"source_units": [],
	}


func _add_entry(index: int) -> void:
	(_stages[index]["entries"] as Array).append({"unit_id": 0, "place_from": 1, "place_to": 1})
	call_deferred("_render")


func _remove_entry(round_index: int, entry_index: int) -> void:
	(_stages[round_index]["entries"] as Array).remove_at(entry_index)
	call_deferred("_render")


func _remove_round(index: int) -> void:
	_stages.remove_at(index)
	call_deferred("_render")


func _move_round(index: int, direction: int) -> void:
	var target := index + direction
	if target < 0 or target >= _stages.size():
		return
	var current: Variant = _stages[index]
	_stages[index] = _stages[target]
	_stages[target] = current
	call_deferred("_render")


func _on_name_changed(text: String, index: int) -> void:
	_stages[index]["name"] = text
	_refresh_status()


func _on_number(value: float, index: int, key: String) -> void:
	_stages[index][key] = int(value)
	_refresh_status()


func _on_choice(selected: int, index: int, key: String, items: Array, rebuild: bool) -> void:
	_stages[index][key] = items[selected][0]
	if rebuild:
		call_deferred("_render")
	else:
		_refresh_status()


func _on_flag(on: bool, index: int, key: String) -> void:
	_stages[index][key] = on


func _on_unit_selected(selected_index: int, round_index: int, entry_index: int, button: OptionButton) -> void:
	var entry: Dictionary = _stages[round_index]["entries"][entry_index]
	var unit_id := int(button.get_item_id(selected_index))
	entry["unit_id"] = unit_id
	var count := int(_member_counts.get(unit_id, 0))
	entry["place_from"] = 1
	entry["place_to"] = mini(4, count) if count > 0 else 1
	call_deferred("_render")


func _set_place(value: float, round_index: int, entry_index: int, key: String) -> void:
	_stages[round_index]["entries"][entry_index][key] = int(value)
	_refresh_status()


func _refresh_status() -> void:
	if _summary == null or _next_button == null:
		return
	var headline := _headline()
	_summary.text = headline["text"]
	_summary.add_theme_color_override("font_color", headline["color"])
	for index in _round_status.size():
		var label: Label = _round_status[index]
		var issue := _round_issue(index)
		if issue.is_empty():
			label.text = _round_ok_text(index)
			label.add_theme_color_override("font_color", WeTokens.SUCCESS)
		else:
			label.text = issue
			label.add_theme_color_override("font_color", WeTokens.DANGER if _round_blocking(index) else WeTokens.ACCENT)
	if not _active.button_pressed and _stages.is_empty():
		_next_button.text = "Добавить первый раунд"
	elif not _active.button_pressed:
		_next_button.text = "Включить кубок"
	elif _stages.is_empty():
		_next_button.text = "Добавить первый раунд"
	else:
		_next_button.text = "Добавить следующий раунд"


func _headline() -> Dictionary:
	if not _active.button_pressed and not _stages.is_empty():
		return {"text": "Кубок выключен. Если сохранить так, собранные раунды будут стёрты.", "color": WeTokens.DANGER}
	if not _active.button_pressed:
		return {"text": "Кубок не проводится.", "color": WeTokens.TEXT_MUTED}
	if _stages.is_empty():
		return {"text": "Дальше: добавьте первый раунд.", "color": WeTokens.ACCENT}
	var issue := _first_issue()
	if not issue.is_empty():
		var guidance := issue.contains("Добавьте места")
		return {"text": issue, "color": WeTokens.ACCENT if guidance else WeTokens.DANGER}
	return {"text": "%d %s. В последнем раунде остаётся один победитель." % [_stages.size(), _rounds(_stages.size())], "color": WeTokens.SUCCESS}


func _round_ok_text(index: int) -> String:
	var entrants := _entrant_count(index)
	var stage: Dictionary = _stages[index]
	if str(stage.get("kind", "KNOCKOUT")) == "GROUPS":
		var groups := int(stage.get("groups", 1))
		var qualify := int(stage.get("qualify", 1))
		return "В раунде %s, групп %d. Из каждой выходят %d, дальше %s." % [_teams(entrants), groups, qualify, _teams(groups * qualify)]
	var advance := int(stage.get("advance", 1))
	if advance == 1:
		return "В раунде %s. Они играют, пока не останется победитель." % _teams(entrants)
	return "В раунде %s. Дальше проходят %s." % [_teams(entrants), _teams(advance)]


func _round_issue(index: int) -> String:
	var stage: Dictionary = _stages[index]
	var title := str(stage.get("name", "")).strip_edges()
	if title.is_empty():
		return "Дайте раунду название."
	for entry in stage.get("entries", []):
		if int(entry.get("unit_id", 0)) < 1:
			return "Выберите дивизион в строке мест."
		var place_from := int(entry.get("place_from", 0))
		var place_to := int(entry.get("place_to", 0))
		var limit := int(_member_counts.get(int(entry.get("unit_id", 0)), 0))
		if place_from < 1 or place_to < place_from:
			return "Проверьте диапазон мест."
		if limit < 1 or place_to > limit:
			return "В «%s» нет места %d." % [_division_name(int(entry["unit_id"])), place_to]
	var duplicate := _duplicate_place(index)
	if not duplicate.is_empty():
		return duplicate
	var entrants := _entrant_count(index)
	if entrants < 2:
		return "Нужны хотя бы две команды. Добавьте места или дождитесь победителей прошлого раунда." if index > 0 else "Добавьте места: нужны хотя бы две команды."
	if str(stage.get("kind", "")) == "GROUPS":
		var groups := int(stage.get("groups", 1))
		var qualify := int(stage.get("qualify", 1))
		if groups < 1 or entrants < groups * 2 or qualify >= int(entrants / groups):
			return "В каждой группе нужны минимум две команды, и хотя бы одна выбывает."
	elif int(stage.get("advance", 1)) >= entrants:
		return "Дальше должно проходить меньше команд, чем входит в раунд."
	if index == _stages.size() - 1 and _output(index) != 1:
		return "Это последний раунд: дальше должен пройти один победитель. Сейчас проходят %s." % _teams(_output(index))
	return ""


func _round_blocking(index: int) -> bool:
	var issue := _round_issue(index)
	return not issue.is_empty() and not issue.begins_with("Добавьте места")


func _first_issue() -> String:
	for index in _stages.size():
		var issue := _round_issue(index)
		if not issue.is_empty():
			return "Раунд %d. %s" % [index + 1, issue]
	return ""


func _duplicate_place(index: int) -> String:
	var seen := {}
	for round_index in index + 1:
		for entry in _stages[round_index].get("entries", []):
			var unit_id := int(entry.get("unit_id", 0))
			var place_from := int(entry.get("place_from", 1))
			var place_to := int(entry.get("place_to", 0))
			if unit_id < 1 or place_to < place_from:
				continue
			for place in range(place_from, place_to + 1):
				var key := "%d:%d" % [unit_id, place]
				if seen.has(key):
					return "Место %d в «%s» уже стоит в этом кубке." % [place, _division_name(unit_id)]
				seen[key] = true
	return ""


func _save() -> void:
	if not _active.button_pressed:
		_write({})
		return
	var issue := _first_issue()
	if not issue.is_empty():
		show_error(issue)
		return
	var config := _config_for_save()
	var draft := _cup.duplicate(true)
	draft["cup_config"] = config
	var errors := CupCompetition.validate_world(draft, _source_snapshots())
	if not errors.is_empty():
		show_error("\n".join(errors))
		return
	_write(config)


func _write(config: Dictionary) -> void:
	var result := CupFormatRepository.new().save_config(int(_cup["id"]), config)
	if not result["success"]:
		show_error(str(result.get("error", "Ошибка сохранения")))
		return
	saved.emit()
	close()


func _config_for_save() -> Dictionary:
	var stages: Array = []
	for index in _stages.size():
		var stage: Dictionary = _stages[index].duplicate(true)
		var slots: Array = []
		var sources: Array = []
		for entry in stage.get("entries", []):
			var unit_id := int(entry.get("unit_id", 0))
			var place_from := int(entry.get("place_from", 1))
			var place_to := int(entry.get("place_to", 1))
			if unit_id > 0 and unit_id not in sources:
				sources.append(unit_id)
			for place in range(place_from, place_to + 1):
				slots.append({"unit_id": unit_id, "place": place})
		stage["slots"] = slots
		stage["team_count"] = _carry(index) + slots.size()
		stage["source_units"] = sources
		stage.erase("entries")
		stage.erase("club_ids")
		stage.erase("selected_only")
		stage.erase("selection_mode")
		stages.append(stage)
	return {"version": 1, "stages": stages}


func _ensure_entries(stage: Dictionary) -> void:
	if stage.get("entries", null) is Array:
		return
	stage["entries"] = _collapse_slots(stage.get("slots", []))
	stage.erase("slots")


func _collapse_slots(slots: Array) -> Array:
	var entries: Array = []
	for slot in slots:
		var unit_id := int(slot.get("unit_id", 0))
		var place := int(slot.get("place", 0))
		if unit_id < 1 or place < 1:
			continue
		if not entries.is_empty():
			var last: Dictionary = entries.back()
			if int(last["unit_id"]) == unit_id and int(last["place_to"]) + 1 == place:
				last["place_to"] = place
				continue
		entries.append({"unit_id": unit_id, "place_from": place, "place_to": place})
	return entries


func _upgrade_slots() -> void:
	var snapshots := _source_snapshots()
	var entered := {}
	var carry := 0
	for stage in _stages:
		if not stage.has("slots"):
			var participants := CupCompetition.participants(stage, _cup, snapshots)
			var slots: Array = []
			for id in participants["ids"]:
				if entered.has(id):
					continue
				entered[id] = true
				var origin := int(participants["origins"].get(id, 0))
				for source in snapshots:
					if int(source["id"]) != origin:
						continue
					var ids: Array = source["divisions"][0]["club_ids"]
					slots.append({"unit_id": origin, "place": ids.find(id) + 1})
			stage["slots"] = slots
			stage["team_count"] = carry + slots.size()
		carry = CupCompetition.output_count(stage)


func _source_snapshots() -> Array:
	var result: Array = []
	for source in _sources:
		var unit: Dictionary = source.duplicate(true)
		var ids := CompetitionUnitRepository.new().get_club_ids(int(unit["id"]))
		unit["divisions"] = [{"club_ids": ids.get("data", [])}]
		unit["clubs_by_id"] = {}
		result.append(unit)
	return result


func _carry(index: int) -> int:
	return CupCompetition.output_count(_stages[index - 1]) if index > 0 else 0


func _output(index: int) -> int:
	return CupCompetition.output_count(_stages[index])


func _entry_count(index: int) -> int:
	var total := 0
	for entry in _stages[index].get("entries", []):
		var unit_id := int(entry.get("unit_id", 0))
		var place_from := int(entry.get("place_from", 0))
		var place_to := int(entry.get("place_to", 0))
		var limit := int(_member_counts.get(unit_id, 0))
		if unit_id < 1 or place_from < 1 or place_to < place_from or place_to > limit:
			continue
		total += place_to - place_from + 1
	return total


func _entrant_count(index: int) -> int:
	return _carry(index) + _entry_count(index)


func _division_name(unit_id: int) -> String:
	for source in _sources:
		if int(source["id"]) == unit_id:
			return str(source["name"])
	return "дивизион"


func _teams(count: int) -> String:
	return "%d %s" % [count, _plural(count, "команда", "команды", "команд")]


func _rounds(count: int) -> String:
	return _plural(count, "раунд", "раунда", "раундов")


func _plural(count: int, one: String, few: String, many: String) -> String:
	var tail := count % 10
	var hundred := count % 100
	if tail == 1 and hundred != 11:
		return one
	if tail >= 2 and tail <= 4 and (hundred < 12 or hundred > 14):
		return few
	return many


func _badge(number: int) -> Control:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", WeTokens.fill(WeTokens.ACCENT_SOFT_STRONG, 8, 10, 4))
	var label := Label.new()
	label.text = str(number)
	label.add_theme_font_override("font", WeTokens.font_semibold())
	label.add_theme_color_override("font_color", WeTokens.ACCENT)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	panel.add_child(label)
	return panel


func _banner(text: String, warning: bool) -> Control:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", WeTokens.fill(WeTokens.DANGER_SOFT if warning else WeTokens.ACCENT_SOFT, WeTokens.RADIUS_SM, 12, 8))
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_color_override("font_color", WeTokens.DANGER if warning else WeTokens.TEXT)
	panel.add_child(label)
	return panel


func _section(text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", 12)
	label.add_theme_color_override("font_color", WeTokens.TEXT_DIM)
	label.add_theme_font_override("font", WeTokens.font_semibold())
	return label


func _column(title: String, control: Control) -> VBoxContainer:
	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", 4)
	box.add_child(_section(title))
	box.add_child(control)
	return box


func _options(items: Array, current: String) -> OptionButton:
	var field := OptionButton.new()
	field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for item in items:
		field.add_item(str(item[1]))
		if current == str(item[0]):
			field.select(field.item_count - 1)
	return field


func _spin(value: int, minimum: int, maximum: int) -> SpinBox:
	var field := SpinBox.new()
	field.min_value = minimum
	field.max_value = maxi(maximum, minimum)
	field.value = clampi(value, minimum, int(field.max_value))
	field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return field


func _link_button(text: String) -> WeButton:
	var button := WeButton.new()
	button.text = text
	button.kind = WeButton.Kind.LINK
	return button
