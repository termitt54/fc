extends Node
## Leaderboards of one tournament: goals from new matches and from saved highlights.
## Run: godot --headless --path . res://tests/game/test_unit_season_stats.tscn

const Stats := preload("res://game/unit_season_stats.gd")

var _failed := 0
var _passed := 0


func _ready() -> void:
	call_deferred("_run")


func _run() -> void:
	print("=== Unit season stats ===")
	_test_leaders_follow_this_unit()
	_test_highlights_fill_goals_once()
	_test_actual_minutes_and_legacy_rows()
	_test_career_totals_span_seasons()
	_test_division_playoff_is_separate()
	_test_saves_and_single_season_records()
	_finish()


func _test_leaders_follow_this_unit() -> void:
	var unit := {"matches": []}
	Stats.record_report(unit, 1, {
		"players": [
			_entry(5, "Альфа", 90, 2, 0, 7.2),
			_entry(6, "Бета", 90, 2, 1, 8.0),
		],
	})
	Stats.record_report(unit, 2, {
		"players": [
			_entry(7, "Гамма", 90, 1, 0, 6.5, true),
		],
	})
	var scorers := Stats.leaders(unit, "goals")
	_assert(scorers.size() == 3, "three scorers")
	_assert(int(scorers[0].get("player_id", 0)) == 6, "assists break a tie on goals")
	_assert(int(scorers[1].get("player_id", 0)) == 5, "the other brace is second")
	_assert(int(scorers[2].get("goals", 0)) == 1, "a single goal is last")
	var assists := Stats.leaders(unit, "assists")
	_assert(assists.size() == 1 and int(assists[0].get("player_id", 0)) == 6, "only the assist maker is listed")
	var contributions := Stats.leaders(unit, "goal_contributions")
	_assert(int(contributions[0].get("player_id", 0)) == 6 and Stats.format_metric(contributions[0], "goal_contributions") == "3", "goals and assists both count in the contribution ranking")
	var sheets := Stats.leaders(unit, "clean_sheets")
	_assert(sheets.size() == 1 and int(sheets[0].get("player_id", 0)) == 7, "clean sheet is counted")
	var rated := Stats.leaders(unit, "rating")
	_assert(str(rated[0].get("name", "")) == "Бета", "highest average rating leads")
	_assert(Stats.format_metric(rated[0], "rating") == "8.00", "rating prints with two decimals")


func _test_highlights_fill_goals_once() -> void:
	var unit := {
		"matches": [{
			"played": true,
			"report": {
				"highlights": [
					{"type": "GOAL", "player_id": 5, "player": "Альфа", "club_id": 1},
					{"type": "GOAL", "player_id": 5, "player": "Альфа", "club_id": 1},
					{"type": "RED", "player_id": 8, "player": "Дельта", "club_id": 2},
				],
			},
		}],
	}
	var first := Stats.leaders(unit, "goals")
	_assert(first.size() == 1 and int(first[0].get("goals", 0)) == 2, "saved goals become the scoring chart")
	var reds := Stats.leaders(unit, "red")
	_assert(reds.size() == 1 and int(reds[0].get("red", 0)) == 1, "saved red cards are listed")
	Stats.record_report(unit, 1, {"players": [_entry(5, "Альфа", 80, 1, 0, 7.0)]})
	var again := Stats.leaders(unit, "goals")
	_assert(int(again[0].get("goals", 0)) == 3, "a later match adds to the backfill instead of replacing it")
	Stats.ensure(unit)
	_assert(int(Stats.leaders(unit, "goals")[0].get("goals", 0)) == 3, "a second read does not count the old match again")


func _test_actual_minutes_and_legacy_rows() -> void:
	var unit := {"matches": []}
	Stats.record_report(unit, 1, {"players": [_entry(5, "Cameo", 1, 0, 0, 7.0)]})
	Stats.record_report(unit, 1, {"players": [_entry(5, "Cameo", 2, 0, 0, 7.0), _entry(6, "Unused", 0, 0, 0, 0.0)]})
	var bag := Stats.ensure(unit)
	_assert(int(bag[5]["minutes"]) == 3, "two cameos store three actual minutes")
	var games := Stats.leaders(unit, "matches")
	_assert(games.size() == 1 and Stats.format_metric(games[0], "matches") == "2", "games count cameos and exclude unused substitutes")
	bag[5].erase("minutes")
	Stats.record_report(unit, 1, {"players": [_entry(5, "Cameo", 1, 0, 0, 7.0)]})
	_assert(not Stats.ensure(unit)[5].has("minutes"), "a legacy row does not pretend partial minutes are a complete total")


func _test_career_totals_span_seasons() -> void:
	var season_one := {
		5: {"player_id": 5, "name": "Альфа", "club_id": 1, "matches": 10, "goals": 8, "assists": 1, "yellow": 2, "red": 0, "clean_sheets": 0, "rating_sum": 70.0},
		6: {"player_id": 6, "name": "Бета", "club_id": 2, "matches": 10, "goals": 4, "assists": 6, "yellow": 0, "red": 1, "clean_sheets": 3, "rating_sum": 80.0},
	}
	var season_two := {
		5: {"player_id": 5, "name": "Альфа", "club_id": 2, "matches": 4, "goals": 1, "assists": 0, "yellow": 1, "red": 0, "clean_sheets": 0, "rating_sum": 24.0},
	}
	var history := Stats.combine([season_one, season_two])
	var scorers := Stats.leaders_in(history, "goals")
	var games := Stats.leaders_in(history, "matches")
	_assert(int(games[0]["player_id"]) == 5 and Stats.format_metric(games[0], "matches") == "14", "games accumulate across seasons")
	_assert(scorers.size() == 2 and int(scorers[0].get("player_id", 0)) == 5, "career scoring chart is led by the long-term scorer")
	_assert(int(scorers[0].get("goals", 0)) == 9 and int(scorers[0].get("matches", 0)) == 14, "goals and matches add across seasons")
	_assert(int(scorers[0].get("club_id", 0)) == 1, "the club with more matches is shown")
	_assert(int(scorers[0].get("yellow", 0)) == 3, "cards add across seasons")
	_assert(Stats.format_metric(scorers[0], "rating") == "6.71", "rating is the match-weighted average")
	var contributions := Stats.leaders_in(history, "goal_contributions")
	_assert(Stats.format_metric(contributions[0], "goal_contributions") == "10" and Stats.format_metric(contributions[1], "goal_contributions") == "10", "combined seasons retain both goals and assists")
	_assert(not scorers[0].has("_clubs"), "club split stays out of the visible row")
	_assert(not season_one[5].has("_clubs"), "a stored season is not rewritten while combining")
	var sheets := Stats.leaders_in(history, "clean_sheets")
	_assert(sheets.size() == 1 and int(sheets[0].get("clean_sheets", 0)) == 3, "clean sheets from an earlier season remain")
	var current := {
		5: {"player_id": 5, "name": "Альфа", "club_id": 2, "matches": 20, "goals": 10, "assists": 0, "yellow": 0, "red": 0, "clean_sheets": 0, "rating_sum": 140.0},
	}
	var career := Stats.combine([history, current])
	var again := Stats.leaders_in(career, "goals")
	_assert(int(again[0].get("goals", 0)) == 19 and int(again[0].get("club_id", 0)) == 2, "the live season joins the archive and can change the main club")
	_assert(int(history[5]["_clubs"][1]) == 10 and int(history[5]["_clubs"][2]) == 4, "the archived split is kept for the next season")
	_assert(not Stats.has_leaders_in({}), "an empty career has no leaders")
	_assert(Stats.has_leaders_in(history), "a career with goals has leaders")

func _test_division_playoff_is_separate() -> void:
	var unit := {"competition_type": "DIVISIONS", "unit_kind": "DIVISION", "matches": []}
	Stats.record_report(unit, 1, {"players": [_entry(5, "Регулярный", 90, 3, 1, 7.0)]}, false)
	Stats.record_report(unit, 1, {"players": [_entry(5, "Регулярный", 90, 2, 0, 8.0)]}, true)
	Stats.record_report(unit, 2, {"players": [_entry(6, "Плей-офф", 90, 4, 0, 7.5)]}, true)
	var regular := Stats.leaders(unit, "goals")
	_assert(regular.size() == 1 and int(regular[0].get("goals", 0)) == 3, "regular chart ignores playoff goals")
	var playoff := Stats.leaders_in(Stats.playoff_bag(unit), "goals")
	_assert(playoff.size() == 2 and int(playoff[0].get("player_id", 0)) == 6, "playoff chart has its own leader")
	_assert(int(playoff[1].get("goals", 0)) == 2, "a regular scorer's playoff goals stay on the playoff chart")
	var total: Dictionary = Stats.season_total(unit)
	_assert(int(total[5].get("goals", 0)) == 5 and int(total[5].get("matches", 0)) == 2, "season fame still adds both phases")
	_assert(int(total[6].get("goals", 0)) == 4, "a playoff-only player stays in the season total")
	_assert(int(Stats.leaders(unit, "goals")[0].get("goals", 0)) == 3, "reading the season total does not pour playoff goals back into the regular chart")

	var saved := {
		"competition_type": "DIVISIONS",
		"matches": [
			{"played": true, "stage": "REGULAR", "report": {"highlights": [{"type": "GOAL", "player_id": 5, "player": "Альфа", "club_id": 1}]}},
			{"played": true, "stage": "PLAYOFF", "report": {"highlights": [
				{"type": "GOAL", "player_id": 5, "player": "Альфа", "club_id": 1},
				{"type": "RED", "player_id": 8, "player": "Дельта", "club_id": 2},
			]}},
		],
	}
	var from_regular := Stats.leaders(saved, "goals")
	var from_playoff := Stats.leaders_in(Stats.playoff_bag(saved), "red")
	_assert(from_regular.size() == 1 and int(from_regular[0].get("goals", 0)) == 1, "saved regular goals stay on the regular chart")
	_assert(from_playoff.size() == 1 and int(from_playoff[0].get("player_id", 0)) == 8, "saved playoff red cards stay on the playoff chart")

	var cup := {"competition_type": "CUP", "unit_kind": "CUP", "matches": []}
	Stats.record_report(cup, 1, {"players": [_entry(5, "Кубок", 90, 2, 0, 7.0)]}, true)
	_assert(Stats.playoff_bag(cup).is_empty() and int(Stats.leaders(cup, "goals")[0].get("goals", 0)) == 2, "a cup keeps every match in its single chart")

	var legacy := {
		"competition_type": "DIVISIONS",
		"unit_kind": "DIVISION",
		"season_player_stats": {5: {"player_id": 5, "name": "Архив", "club_id": 1, "matches": 4, "goals": 9, "assists": 0, "yellow": 0, "red": 0, "clean_sheets": 0, "rating_sum": 28.0}},
	}
	_assert(Stats.playoff_bag(legacy).is_empty() and not legacy.has("season_player_stats_playoff"), "an already mixed season is not rewritten on read")
	Stats.record_report(legacy, 1, {"players": [_entry(5, "Архив", 90, 1, 0, 7.0)]}, true)
	_assert(int(Stats.leaders(legacy, "goals")[0].get("goals", 0)) == 9, "a new playoff match does not add to the legacy regular chart")
	_assert(int(Stats.leaders_in(Stats.playoff_bag(legacy), "goals")[0].get("goals", 0)) == 1, "a new playoff match opens the playoff chart")


func _test_saves_and_single_season_records() -> void:
	var unit := {"competition_type": "DIVISIONS", "unit_kind": "DIVISION", "matches": []}
	Stats.record_report(unit, 1, {"players": [_entry(9, "Вратарь", 90, 0, 0, 7.0, true, 4, "GK")]})
	Stats.record_report(unit, 1, {"players": [_entry(9, "Вратарь", 90, 0, 0, 7.2, false, 2, "GK")]})
	Stats.record_report(unit, 2, {"players": [_entry(8, "Полевой", 90, 1, 0, 6.0, false, 9, "ST")]})
	var saves := Stats.leaders(unit, "saves")
	_assert(saves.size() == 1 and int(saves[0].get("player_id", 0)) == 9 and Stats.format_metric(saves[0], "saves") == "6", "saves board counts the goalkeeper and skips an outfield save")
	var season_one := {
		"season": 1,
		"regular": {
			5: {"player_id": 5, "name": "Альфа", "position": "ST", "club_id": 1, "matches": 10, "goals": 12, "assists": 2, "saves": 0, "clean_sheets": 0, "rating_sum": 70.0},
			8: {"player_id": 8, "name": "Полевой", "position": "ST", "club_id": 2, "matches": 10, "goals": 1, "assists": 0, "saves": 30, "clean_sheets": 0, "rating_sum": 60.0},
			9: {"player_id": 9, "name": "Вратарь", "position": "GK", "club_id": 3, "matches": 10, "goals": 0, "assists": 0, "saves": 40, "clean_sheets": 8, "rating_sum": 75.0},
		},
		"playoff": {
			5: {"player_id": 5, "name": "Альфа", "position": "ST", "club_id": 1, "matches": 4, "goals": 5, "assists": 1, "saves": 0, "clean_sheets": 0, "rating_sum": 32.0},
			9: {"player_id": 9, "name": "Вратарь", "position": "GK", "club_id": 3, "matches": 4, "goals": 0, "assists": 0, "saves": 11, "clean_sheets": 2, "rating_sum": 30.0},
		},
	}
	var season_two := {
		"season": 4,
		"regular": {
			5: {"player_id": 5, "name": "Альфа", "position": "ST", "club_id": 2, "matches": 8, "goals": 4, "assists": 9, "saves": 0, "clean_sheets": 0, "rating_sum": 90.0, "_clubs": {2: 5, 4: 3}},
			6: {"player_id": 6, "name": "Бета", "position": "ST", "club_id": 2, "matches": 8, "goals": 12, "assists": 1, "saves": 0, "clean_sheets": 0, "rating_sum": 60.0},
		},
		"playoff": {},
	}
	var boards: Array = Stats.record_boards(true)
	_assert(boards.size() == 10, "a division lists ten season records")
	var goals: Array = Stats.record_holders([season_one, season_two], boards[0])
	_assert(goals.size() == 3 and int(goals[0].get("player_id", 0)) == 5 and int(goals[0].get("season", 0)) == 1 and int(goals[0].get("club_id", 0)) == 1, "regular goal record is the best season and keeps that club")
	_assert(int(goals[1].get("player_id", 0)) == 6 and int(goals[1].get("season", 0)) == 4, "a tied season is listed with its own season")
	_assert(int(goals[2].get("player_id", 0)) == 5 and int(goals[2].get("season", 0)) == 4, "the same player can occupy another place with a different season")
	var playoff_goals: Array = Stats.record_holders([season_one, season_two], boards[1])
	_assert(playoff_goals.size() == 1 and int(playoff_goals[0].get("goals", 0)) == 5, "playoff goal record ignores the regular season")
	var assists: Array = Stats.record_holders([season_one, season_two], boards[2])
	_assert(int(assists[0].get("player_id", 0)) == 5 and int(assists[0].get("season", 0)) == 4 and int(assists[0].get("club_id", 0)) == 2, "assist record shows the season and the club with more matches")
	var points: Array = Stats.record_holders([season_one, season_two], boards[4])
	_assert(points.size() == 3 and int(points[0].get("player_id", 0)) == 5 and Stats.format_metric(points[0], "goal_contributions") == "14" and int(points[1].get("player_id", 0)) == 5, "points add goals and assists, and a second season of the same player can rank")
	var sheets: Array = Stats.record_holders([season_one, season_two], boards[6])
	_assert(sheets.size() == 1 and int(sheets[0].get("player_id", 0)) == 9 and int(sheets[0].get("clean_sheets", 0)) == 8, "clean-sheet record belongs to the goalkeeper")
	var keeper_saves: Array = Stats.record_holders([season_one, season_two], boards[8])
	_assert(keeper_saves.size() == 1 and int(keeper_saves[0].get("saves", 0)) == 40 and int(keeper_saves[0].get("season", 0)) == 1, "save record ignores an outfield player and uses one season")
	var playoff_saves: Array = Stats.record_holders([season_one, season_two], boards[9])
	_assert(playoff_saves.size() == 1 and int(playoff_saves[0].get("saves", 0)) == 11, "playoff saves are a separate record")
	_assert(Stats.record_boards(false).size() == 5, "a cup keeps one record per category")


func _entry(
	player_id: int,
	player_name: String,
	minutes: int,
	goals: int,
	assists: int,
	rating: float,
	clean_sheet: bool = false,
	saves: int = 0,
	position: String = "ST"
) -> Dictionary:
	return {
		"player_id": player_id,
		"name": player_name,
		"position": position,
		"minutes": minutes,
		"goals": goals,
		"assists": assists,
		"saves": saves,
		"yellow": 0,
		"red": 0,
		"clean_sheet": clean_sheet,
		"rating": rating,
	}


func _assert(condition: bool, label: String) -> void:
	if condition:
		_passed += 1
		print("PASS: %s" % label)
	else:
		_failed += 1
		print("FAIL: %s" % label)


func _finish() -> void:
	print("=== Result: %d passed, %d failed ===" % [_passed, _failed])
	get_tree().quit(1 if _failed > 0 else 0)
