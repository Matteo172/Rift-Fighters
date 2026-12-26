extends Node
## Whole matches with the CPU opponent. Run with:
## godot --headless --path . res://tests/cpu_match_test.tscn

const MATCH: PackedScene = preload("res://stages/match/match.tscn")
const MATCHES: int = 6

var _match: Node2D
var _failures: int = 0


func _ready() -> void:
	# Not saved, so your own choice is never touched.
	Settings.cpu_level = CpuController.NORMAL
	_test_against_idle()
	_test_against_simple_player()
	_test_cpu_against_cpu()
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


func _play(random_seed: int, brain: Callable, both: bool = false) -> int:
	_start(random_seed, both)
	for i: int in 30000:
		if _match.rules.phase == MatchManager.Phase.MATCH_END:
			return _match.rules.match_winner()
		if not both:
			_press(brain.call(i))
		_match.tick()
	return -2


func _test_against_idle() -> void:
	var nothing: Array[StringName] = []
	_check("it beats someone who does nothing", _play(7, func(_i: int) -> Array[StringName]: return nothing) == 1)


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
	var wins: Array[int] = [0, 0]
	for i: int in MATCHES * 2:
		var seen: Array[bool] = []
		var winner: int = _play(900 + i * 10, func(frame: int) -> Array[StringName]:
			return _simple_player(frame, seen))
		if winner >= 0:
			wins[winner] += 1
	print("      simple player %d, CPU %d" % wins)
	_check("a simple player can beat it", wins[0] >= 2)
	_check("and it can win too", wins[1] >= 2)


func _test_cpu_against_cpu() -> void:
	var results: Array[int] = []
	var nobody: Callable = Callable()
	for i: int in MATCHES:
		results.append(_play(40 + i * 10, nobody, true))
	print("      CPU matches: %s" % [results])
	_check("full matches always finish", -2 not in results)
	var first: String = _record(77)
	_check("the same seed gives the same match", first == _record(77))
	_check("another seed gives another match", first != _record(78))


func _record(random_seed: int) -> String:
	_start(random_seed, true)
	var history: Array[String] = []
	for i: int in 3000:
		_match.tick()
		var a: BaseFighter = _match.fighters[0]
		var b: BaseFighter = _match.fighters[1]
		history.append("%s%s%d%d" % [a.position, b.position, a.health, b.health])
	return str(hash(history))
