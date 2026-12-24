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
## Seed for the CPU's choices. Changes every match. A replay would need to save it.
static var cpu_seed: int = 1
## P2's device while the CPU has their place, so Versus can give it back.
static var second_device: int = InputManager.NO_DEVICE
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


## Gives P2's place to the CPU.
static func start_cpu_mode() -> void:
	if not InputManager.is_cpu(1):
		second_device = InputManager.player_device[1]
	InputManager.player_device[1] = InputManager.CPU
	# Only the seed is random. Everything in the fight follows from it.
	cpu_seed = randi()


## Gives the place back to the device that had it, if it is still there.
static func end_cpu_mode() -> void:
	if not InputManager.is_cpu(1):
		return
	var free: bool = (second_device in InputManager.available_devices()
		and second_device != InputManager.player_device[0])
	InputManager.player_device[1] = second_device if free else InputManager.NO_DEVICE


static func save_result(rules: MatchManager) -> void:
	winner = rules.match_winner()
	wins = rules.wins.duplicate()
	best_combo = rules.best_combo.duplicate()
