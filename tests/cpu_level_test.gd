extends Node
## Checks that each CPU level is harder than the last. Run with:
## godot --headless --path . res://tests/cpu_level_test.tscn

const MATCH: PackedScene = preload("res://stages/match/match.tscn")
const MATCHES: int = 10

var _match: Node2D
var _failures: int = 0


func _ready() -> void:
	# Not saved, so your own choice is never touched.
	Settings.cpu_level = CpuController.NORMAL
	_test_against_simple_player()
	_test_head_to_head()
	_match.free()
	InputManager.reset()
	print("RESULT: %s (%d failed)" % ["PASS" if _failures == 0 else "FAIL", _failures])
	get_tree().quit(mini(_failures, 1))


func _check(label: String, ok: bool) -> void:
	print(("ok    " if ok else "FAIL  ") + label)
	if not ok:
		_failures += 1


func _start(random_seed: int, both: bool = false, fighters: Array[String] = ["riko", "tavi"]) -> void:
	if _match:
		_match.free()
	InputManager.reset()
	InputManager.player_device[1] = InputManager.CPU
	if both:
		InputManager.player_device[0] = InputManager.CPU
	GameSession.characters = fighters
	GameSession.cpu_seed = random_seed
	_match = MATCH.instantiate()
	add_child(_match)
	_match.set_physics_process(false)


func _press(actions: Array[StringName]) -> void:
	InputManager.set_scripted(0, actions)


func _finish(brain: Callable) -> int:
	for i: int in 30000:
		if _match.rules.phase == MatchManager.Phase.MATCH_END:
			return _match.rules.match_winner()
		if brain.is_valid():
			_press(brain.call(i))
		_match.tick()
	return -2


## A plain player: walks in, blocks when attacked and does short combos.
## Sees attacks 16 frames late, like a person.
func _simple_player(i: int, seen: Array[bool]) -> Array[StringName]:
	var me: BaseFighter = _match.fighters[0]
	var foe: BaseFighter = _match.fighters[1]
	seen.append(foe.state == BaseFighter.State.ATTACK or foe.airborne)
	var threatened: bool = seen[maxi(0, seen.size() - 17)]
	var distance: float = absf(foe.position.x - me.position.x)
	var forward: StringName = &"right" if me.facing > 0 else &"left"
	if me.state == BaseFighter.State.BLOCKSTUN or (threatened and distance < 220.0):
		return [&"left" if me.facing > 0 else &"right"]
	if distance > 115.0:
		return [forward]
	if i % 9 == 0:
		if me.state == BaseFighter.State.ATTACK and me.has_hit:
			return [&"kick"]
		return [&"punch"]
	return []


func _test_against_simple_player() -> void:
	var rounds: Array[int] = []
	var matches_won: Array[int] = []
	for level: int in CpuController.LEVELS.size():
		Settings.cpu_level = level
		var won: int = 0
		var matches: int = 0
		for i: int in MATCHES:
			var seen: Array[bool] = []
			_start(900 + i * 10)
			matches += int(_finish(func(frame: int) -> Array[StringName]:
				return _simple_player(frame, seen)) == 1)
			won += _match.rules.wins[1] - _match.rules.wins[0]
		rounds.append(won)
		matches_won.append(matches)
		print("      %s: %d of %d matches won, %+d rounds" % [
			Settings.cpu_level_name(), matches, MATCHES, won])
	_check("each level does better against the same player",
		rounds[0] < rounds[1] and rounds[1] < rounds[2])
	_check("Easy rarely wins and Hard wins at least half",
		matches_won[0] <= 1 and matches_won[2] >= MATCHES / 2)


## The levels fight each other, swapping sides so neither fighter has an edge.
func _test_head_to_head() -> void:
	for level: int in CpuController.LEVELS.size() - 1:
		var wins: Array[int] = [0, 0]
		for i: int in MATCHES:
			var side: int = i % 2
			_start(300 + i / 2 * 10, true)
			_match.cpus[side].level = CpuController.LEVELS[level]
			_match.cpus[1 - side].level = CpuController.LEVELS[level + 1]
			var winner: int = _finish(Callable())
			if winner >= 0:
				wins[0 if winner == side else 1] += 1
		var names: Array = [CpuController.LEVELS[level]["name"], CpuController.LEVELS[level + 1]["name"]]
		print("      %s %d, %s %d" % [names[0], wins[0], names[1], wins[1]])
		_check("%s beats %s" % [names[1], names[0]], wins[1] > wins[0])
