class_name GameSession
extends RefCounted
## What carries over between screens: chosen fighters and the last result.

const TITLE: String = "res://ui/title_screen.tscn"
const DEVICES: String = "res://ui/device_assignment_screen.tscn"
const MODE_SELECT: String = "res://ui/mode_select.tscn"
const CHARACTER_SELECT: String = "res://ui/character_select.tscn"
const MATCH: String = "res://stages/match/match.tscn"
const RESULTS: String = "res://ui/results_screen.tscn"
const OPTIONS: String = "res://ui/options_menu.tscn"
const CONTROLS: String = "res://ui/controls_menu.tscn"

## Character folder names for P1 and P2.
static var characters: Array[String] = ["riko", "tavi"]
## Screen that opened the options.
static var options_return: String = TITLE
static var winner: int = -1
static var wins: Array[int] = [0, 0]
static var best_combo: Array[int] = [0, 0]


static func roster() -> Array[String]:
	var result: Array[String] = []
	result.assign(JSON.parse_string(FileAccess.get_file_as_string("res://characters/roster.json")))
	return result


static func folder(id: String) -> String:
	return "res://characters/" + id


static func scene_path(id: String) -> String:
	return folder(id).path_join(id + ".tscn")


static func load_stats(id: String) -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(folder(id).path_join("stats.json")))


static func load_moves(id: String) -> Array:
	return JSON.parse_string(FileAccess.get_file_as_string(folder(id).path_join("moves.json")))


static func save_result(rules: MatchManager) -> void:
	winner = rules.match_winner()
	wins = rules.wins.duplicate()
	best_combo = rules.best_combo.duplicate()
