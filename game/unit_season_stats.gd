class_name UnitSeasonStats
extends RefCounted

const MatchTypesScript := preload("res://game/match_types.gd")
const CompetitionTypesScript := preload("res://database/repositories/world/competition_types.gd")
const PlayerTypesScript := preload("res://game/player_types.gd")
## Player leaderboards for one tournament unit.
## Figures come from matches of this unit, not from a player's other competitions.
## A season bag is the current table. combine() adds those bags across seasons.
## Division units keep the regular season and the playoff in separate bags.


const KEY := "season_player_stats"
const KEY_PLAYOFF := "season_player_stats_playoff"
const LIMIT := 12

const BOARDS := [
	{"title": "Снайперы", "field": "goals", "column": "Г", "accent": Color("#9bd6c3")},
	{"title": "Ассистенты", "field": "assists", "column": "Пас", "accent": Color("#a5c9f1")},
	{"title": "Бомбардир", "field": "goal_contributions", "column": "Г+П", "accent": Color("#f1cf9b")},
	{"title": "Средняя оценка", "field": "rating", "column": "Оц.", "accent": Color("#c7b9ef")},
	{"title": "Игры", "field": "matches", "column": "И", "accent": Color("#a5c9d4")},
	{"title": "Сухие матчи", "field": "clean_sheets", "column": "СМ", "accent": Color("#b7d5a5")},
	{"title": "Сейвы", "field": "saves", "column": "СВ", "accent": Color("#8ec8c0")},
	{"title": "Жёлтые карточки", "field": "yellow", "column": "ЖК", "accent": Color("#e7cb7f")},
	{"title": "Красные карточки", "field": "red", "column": "КК", "accent": Color("#eda9a0")},
]

## Best single season in this tournament. Division units keep a regular and a playoff line.
const RECORD_KINDS := [
	{"label": "Голы за сезон", "field": "goals", "column": "Г", "keeper": false, "accent": Color("#9bd6c3")},
	{"label": "Передачи за сезон", "field": "assists", "column": "Пас", "keeper": false, "accent": Color("#a5c9f1")},
	{"label": "Очки за сезон", "field": "goal_contributions", "column": "Очки", "keeper": false, "accent": Color("#f1cf9b")},
	{"label": "Сухие матчи за сезон", "field": "clean_sheets", "column": "СМ", "keeper": true, "accent": Color("#b7d5a5")},
	{"label": "Сейвы за сезон", "field": "saves", "column": "СВ", "keeper": true, "accent": Color("#8ec8c0")},
]


static func empty_bag() -> Dictionary:
	return {}


static func ensure(unit: Dictionary) -> Dictionary:
	if unit.has(KEY) and typeof(unit.get(KEY)) == TYPE_DICTIONARY:
		return unit[KEY]
	var bag := _from_played_matches(unit, false)
	unit[KEY] = bag
	if splits_phases(unit) and typeof(unit.get(KEY_PLAYOFF)) != TYPE_DICTIONARY:
		unit[KEY_PLAYOFF] = _from_played_matches(unit, true)
	return bag


static func splits_phases(unit: Dictionary) -> bool:
	var rules: Variant = unit.get("rules", {})
	var rules_dict: Dictionary = rules if typeof(rules) == TYPE_DICTIONARY else {}
	var kind := str(unit.get("unit_kind", rules_dict.get("unit_kind", "")))
	if kind == CompetitionTypesScript.UNIT_CUP or kind == CompetitionTypesScript.UNIT_SUPER_CUP:
		return false
	if kind == CompetitionTypesScript.UNIT_DIVISION:
		return true
	return str(unit.get("competition_type", rules_dict.get("competition_type", ""))) == CompetitionTypesScript.TYPE_DIVISIONS


static func record_report(unit: Dictionary, club_id: int, report: Dictionary, playoff: bool = false) -> void:
	if report.is_empty():
		return
	var use_playoff := playoff and splits_phases(unit)
	var bag := _playoff_for_write(unit) if use_playoff else ensure(unit)
	for entry in report.get("players", []):
		if typeof(entry) != TYPE_DICTIONARY:
			continue
		var minutes := int(entry.get("minutes", 0))
		if minutes < 1:
			continue
		var player_id := int(entry.get("player_id", 0))
		if player_id < 1:
			continue
		var row: Dictionary = bag.get(player_id, {})
		row["player_id"] = player_id
		row["club_id"] = club_id
		var name := str(entry.get("name", "")).strip_edges()
		if not name.is_empty():
			row["name"] = name
		var position := str(entry.get("position", "")).strip_edges()
		if not position.is_empty():
			row["position"] = position
		row["matches"] = int(row.get("matches", 0)) + 1
		# Preserve the missing marker in legacy bags until their first season ends;
		# adding a partial minute total would conceal earlier appearances.
		if row.has("minutes") or int(row["matches"]) == 1:
			row["minutes"] = int(row.get("minutes", 0)) + minutes
		row["goals"] = int(row.get("goals", 0)) + int(entry.get("goals", 0))
		row["assists"] = int(row.get("assists", 0)) + int(entry.get("assists", 0))
		row["yellow"] = int(row.get("yellow", 0)) + int(entry.get("yellow", 0))
		row["red"] = int(row.get("red", 0)) + int(entry.get("red", 0))
		row["clean_sheets"] = int(row.get("clean_sheets", 0)) + (1 if bool(entry.get("clean_sheet", false)) else 0)
		row["saves"] = int(row.get("saves", 0)) + int(entry.get("saves", 0))
		row["rating_sum"] = float(row.get("rating_sum", 0.0)) + float(entry.get("rating", 0.0))
		if club_id > 0:
			var clubs: Dictionary = {}
			var stored_clubs: Variant = row.get("_clubs", null)
			if typeof(stored_clubs) == TYPE_DICTIONARY:
				clubs = stored_clubs
			clubs[club_id] = int(clubs.get(club_id, 0)) + 1
			row["_clubs"] = clubs
		bag[player_id] = row
	unit[KEY_PLAYOFF if use_playoff else KEY] = bag


static func leaders(unit: Dictionary, field: String, limit: int = LIMIT) -> Array:
	return leaders_in(ensure(unit), field, limit)


## Regular season plus playoff, for season-end fame. The stored bags stay separate.
static func season_total(unit: Dictionary) -> Dictionary:
	var regular := ensure(unit)
	var playoff := playoff_bag(unit)
	if playoff.is_empty():
		return regular
	return combine([regular, playoff])


## Playoff lines of a division. Empty for cups, and for a legacy season whose
## playoff appearances are already inside the regular bag.
static func playoff_bag(unit: Dictionary) -> Dictionary:
	if not splits_phases(unit):
		return {}
	if typeof(unit.get(KEY_PLAYOFF)) == TYPE_DICTIONARY:
		return unit[KEY_PLAYOFF]
	if typeof(unit.get(KEY)) == TYPE_DICTIONARY and _bag_is_recorded(unit[KEY]):
		return {}
	var bag := _from_played_matches(unit, true)
	unit[KEY_PLAYOFF] = bag
	return bag


## Sum season bags. A player keeps one row; the club is whoever he played the most matches for.
## Later bags win a tie, so the current season can replace an equal earlier club.
static func combine(bags: Array) -> Dictionary:
	var total: Dictionary = {}
	for bag in bags:
		if typeof(bag) != TYPE_DICTIONARY:
			continue
		for player_id in bag.keys():
			var extra: Variant = bag[player_id]
			if typeof(extra) != TYPE_DICTIONARY:
				continue
			_absorb(total, extra)
	return total


static func leaders_in(bag: Dictionary, field: String, limit: int = LIMIT) -> Array:
	var rows: Array = []
	for player_id in bag.keys():
		var source: Variant = bag[player_id]
		if typeof(source) != TYPE_DICTIONARY:
			continue
		var row: Dictionary = (source as Dictionary).duplicate()
		if field == "saves" and not _is_goalkeeper(row):
			continue
		if _metric(row, field) <= 0.0:
			continue
		row["club_id"] = _primary_club(row)
		row.erase("_clubs")
		rows.append(row)
	rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var left := _metric(a, field)
		var right := _metric(b, field)
		if absf(left - right) > 0.001:
			return left > right
		if field == "goals":
			var assist_gap := int(b.get("assists", 0)) - int(a.get("assists", 0))
			if assist_gap != 0:
				return assist_gap < 0
		var left_name := str(a.get("name", ""))
		var right_name := str(b.get("name", ""))
		return left_name < right_name if left_name != right_name else int(a.get("player_id", 0)) < int(b.get("player_id", 0))
	)
	if rows.size() > limit:
		rows = rows.slice(0, limit)
	return rows


static func has_leaders(unit: Dictionary) -> bool:
	return has_leaders_in(ensure(unit))


static func has_leaders_in(bag: Dictionary) -> bool:
	for board in BOARDS:
		if not leaders_in(bag, str(board["field"]), 1).is_empty():
			return true
	return false


static func format_metric(row: Dictionary, field: String) -> String:
	if field == "rating":
		return "%.2f" % _metric(row, field)
	return str(int(_metric(row, field)))


static func record_boards(split: bool) -> Array:
	var boards: Array = []
	for kind in RECORD_KINDS:
		boards.append(_record_board(kind, false, split))
		if split:
			boards.append(_record_board(kind, true, split))
	return boards


const RECORD_LIMIT := 3


## editions: {season, regular, playoff} bags. The same player can hold several seasons.
static func record_holders(editions: Array, board: Dictionary, limit: int = RECORD_LIMIT) -> Array:
	var field := str(board.get("field", ""))
	var playoff := bool(board.get("playoff", false))
	var keeper := bool(board.get("keeper", false))
	var holders: Array = []
	for edition in editions:
		if typeof(edition) != TYPE_DICTIONARY:
			continue
		var bag: Variant = (edition as Dictionary).get("playoff" if playoff else "regular", {})
		if typeof(bag) != TYPE_DICTIONARY:
			continue
		var season := int((edition as Dictionary).get("season", 0))
		for player_id in (bag as Dictionary).keys():
			var source: Variant = (bag as Dictionary)[player_id]
			if typeof(source) != TYPE_DICTIONARY:
				continue
			if keeper and not _is_goalkeeper(source):
				continue
			if _metric(source, field) <= 0.001:
				continue
			var row: Dictionary = (source as Dictionary).duplicate()
			row["club_id"] = _primary_club(row)
			row.erase("_clubs")
			row["season"] = season
			holders.append(row)
	holders.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var left := _metric(a, field)
		var right := _metric(b, field)
		if absf(left - right) > 0.001:
			return left > right
		var left_name := str(a.get("name", ""))
		var right_name := str(b.get("name", ""))
		if left_name != right_name:
			return left_name < right_name
		var season_gap := int(a.get("season", 0)) - int(b.get("season", 0))
		if season_gap != 0:
			return season_gap < 0
		return int(a.get("player_id", 0)) < int(b.get("player_id", 0))
	)
	if holders.size() > limit:
		holders = holders.slice(0, limit)
	return holders


static func _record_board(kind: Dictionary, playoff: bool, split: bool) -> Dictionary:
	var title := str(kind.get("label", ""))
	if split:
		title += ", плей-офф" if playoff else ", регулярка"
	return {
		"title": title,
		"field": str(kind.get("field", "")),
		"column": str(kind.get("column", "")),
		"playoff": playoff,
		"keeper": bool(kind.get("keeper", false)),
		"accent": kind.get("accent", Color.WHITE),
	}


static func _absorb(total: Dictionary, extra: Dictionary) -> void:
	var player_id := int(extra.get("player_id", 0))
	if player_id < 1:
		return
	var existing: Variant = total.get(player_id, null)
	var row: Dictionary = (existing as Dictionary).duplicate() if typeof(existing) == TYPE_DICTIONARY else {
		"player_id": player_id,
		"name": "",
		"position": "",
		"club_id": 0,
		"matches": 0,
		"goals": 0,
		"assists": 0,
		"yellow": 0,
		"red": 0,
		"clean_sheets": 0,
		"saves": 0,
		"rating_sum": 0.0,
	}
	var name := str(extra.get("name", "")).strip_edges()
	if not name.is_empty():
		row["name"] = name
	var position := str(extra.get("position", "")).strip_edges()
	if not position.is_empty():
		row["position"] = position
	for field in ["matches", "goals", "assists", "yellow", "red", "clean_sheets", "saves"]:
		row[field] = int(row.get(field, 0)) + int(extra.get(field, 0))
	row["rating_sum"] = float(row.get("rating_sum", 0.0)) + float(extra.get("rating_sum", 0.0))
	var clubs: Dictionary = {}
	var stored: Variant = row.get("_clubs", null)
	if typeof(stored) == TYPE_DICTIONARY:
		clubs = (stored as Dictionary).duplicate()
	var club_id := int(extra.get("club_id", 0))
	if club_id > 0:
		row["club_id"] = club_id
	var extra_clubs: Variant = extra.get("_clubs", null)
	if typeof(extra_clubs) == TYPE_DICTIONARY and not (extra_clubs as Dictionary).is_empty():
		for raw_id in (extra_clubs as Dictionary).keys():
			var id := int(raw_id)
			clubs[id] = int(clubs.get(id, 0)) + int((extra_clubs as Dictionary)[raw_id])
	elif club_id > 0:
		clubs[club_id] = int(clubs.get(club_id, 0)) + maxi(int(extra.get("matches", 0)), 1)
	row["_clubs"] = clubs
	total[player_id] = row


static func _primary_club(row: Dictionary) -> int:
	var clubs: Variant = row.get("_clubs", null)
	if typeof(clubs) != TYPE_DICTIONARY or (clubs as Dictionary).is_empty():
		return int(row.get("club_id", 0))
	var latest := int(row.get("club_id", 0))
	var best_id := latest
	var best_matches := -1
	for club_id in (clubs as Dictionary).keys():
		var id := int(club_id)
		var matches := int((clubs as Dictionary)[club_id])
		if matches > best_matches or (matches == best_matches and id == latest):
			best_matches = matches
			best_id = id
	return best_id


static func _is_goalkeeper(row: Dictionary) -> bool:
	var position := str(row.get("position", "")).strip_edges()
	if position.is_empty():
		return int(row.get("saves", 0)) > 0 or int(row.get("clean_sheets", 0)) > 0
	return PlayerTypesScript.normalize_position(position) == PlayerTypesScript.POS_GK


static func _metric(row: Dictionary, field: String) -> float:
	if field == "goal_contributions":
		return float(int(row.get("goals", 0)) + int(row.get("assists", 0)))
	if field == "rating":
		var matches := int(row.get("matches", 0))
		if matches < 1:
			return 0.0
		return float(row.get("rating_sum", 0.0)) / float(matches)
	return float(int(row.get(field, 0)))


static func _playoff_for_write(unit: Dictionary) -> Dictionary:
	if typeof(unit.get(KEY_PLAYOFF)) == TYPE_DICTIONARY:
		return unit[KEY_PLAYOFF]
	var bag := {}
	if not (typeof(unit.get(KEY)) == TYPE_DICTIONARY and _bag_is_recorded(unit[KEY])):
		bag = _from_played_matches(unit, true)
	unit[KEY_PLAYOFF] = bag
	return bag


static func _bag_is_recorded(bag: Dictionary) -> bool:
	for row in bag.values():
		if typeof(row) == TYPE_DICTIONARY and int(row.get("matches", 0)) > 0:
			return true
	return false


static func _from_played_matches(unit: Dictionary, playoff_only: bool = false) -> Dictionary:
	var bag := {}
	var split := splits_phases(unit)
	for match_row in unit.get("matches", []):
		if typeof(match_row) != TYPE_DICTIONARY or not bool(match_row.get("played", false)):
			continue
		var is_playoff := str(match_row.get("stage", MatchTypesScript.STAGE_REGULAR)) == MatchTypesScript.STAGE_PLAYOFF
		if split and is_playoff != playoff_only:
			continue
		if not split and playoff_only:
			continue
		var report: Variant = match_row.get("report", null)
		if typeof(report) != TYPE_DICTIONARY:
			continue
		for event in (report as Dictionary).get("highlights", []):
			if typeof(event) != TYPE_DICTIONARY:
				continue
			var type := str(event.get("type", ""))
			var player_id := int(event.get("player_id", 0))
			if player_id < 1:
				continue
			var row: Dictionary = bag.get(player_id, {})
			row["player_id"] = player_id
			row["club_id"] = int(event.get("club_id", row.get("club_id", 0)))
			var name := str(event.get("player", "")).strip_edges()
			if not name.is_empty():
				row["name"] = name
			if type == MatchTypesScript.EVENT_GOAL or type == MatchTypesScript.EVENT_PENALTY_GOAL:
				row["goals"] = int(row.get("goals", 0)) + 1
			elif type == MatchTypesScript.EVENT_RED:
				row["red"] = int(row.get("red", 0)) + 1
			bag[player_id] = row
	return bag
