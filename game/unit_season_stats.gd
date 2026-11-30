class_name UnitSeasonStats
extends RefCounted

const MatchTypesScript := preload("res://game/match_types.gd")
## Player leaderboards for one tournament unit.
## Figures come from matches of this unit, not from a player's other competitions.
## A season bag is the current table. combine() adds those bags across seasons.


const KEY := "season_player_stats"
const LIMIT := 12

const BOARDS := [
	{"title": "Снайперы", "field": "goals", "column": "Г", "accent": Color("#9bd6c3")},
	{"title": "Ассистенты", "field": "assists", "column": "Пас", "accent": Color("#a5c9f1")},
	{"title": "Бомбардир", "field": "goal_contributions", "column": "Г+П", "accent": Color("#f1cf9b")},
	{"title": "Средняя оценка", "field": "rating", "column": "Оц.", "accent": Color("#c7b9ef")},
	{"title": "Игры", "field": "matches", "column": "И", "accent": Color("#a5c9d4")},
	{"title": "Сухие матчи", "field": "clean_sheets", "column": "СМ", "accent": Color("#b7d5a5")},
	{"title": "Жёлтые карточки", "field": "yellow", "column": "ЖК", "accent": Color("#e7cb7f")},
	{"title": "Красные карточки", "field": "red", "column": "КК", "accent": Color("#eda9a0")},
]


static func empty_bag() -> Dictionary:
	return {}


static func ensure(unit: Dictionary) -> Dictionary:
	if unit.has(KEY) and typeof(unit.get(KEY)) == TYPE_DICTIONARY:
		return unit[KEY]
	var bag := _from_played_matches(unit)
	unit[KEY] = bag
	return bag


static func record_report(unit: Dictionary, club_id: int, report: Dictionary) -> void:
	if report.is_empty():
		return
	var bag := ensure(unit)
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
		row["rating_sum"] = float(row.get("rating_sum", 0.0)) + float(entry.get("rating", 0.0))
		bag[player_id] = row
	unit[KEY] = bag


static func leaders(unit: Dictionary, field: String, limit: int = LIMIT) -> Array:
	return leaders_in(ensure(unit), field, limit)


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
		"rating_sum": 0.0,
	}
	var name := str(extra.get("name", "")).strip_edges()
	if not name.is_empty():
		row["name"] = name
	var position := str(extra.get("position", "")).strip_edges()
	if not position.is_empty():
		row["position"] = position
	for field in ["matches", "goals", "assists", "yellow", "red", "clean_sheets"]:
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


static func _metric(row: Dictionary, field: String) -> float:
	if field == "goal_contributions":
		return float(int(row.get("goals", 0)) + int(row.get("assists", 0)))
	if field == "rating":
		var matches := int(row.get("matches", 0))
		if matches < 1:
			return 0.0
		return float(row.get("rating_sum", 0.0)) / float(matches)
	return float(int(row.get(field, 0)))


static func _from_played_matches(unit: Dictionary) -> Dictionary:
	var bag := {}
	for match_row in unit.get("matches", []):
		if typeof(match_row) != TYPE_DICTIONARY or not bool(match_row.get("played", false)):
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
