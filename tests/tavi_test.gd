extends Node
## Checks for Tavi. Run with:
## godot --headless --path . res://tests/tavi_test.tscn

const ARENA: PackedScene = preload("res://stages/training_ground/training_ground.tscn")
const ALL: Array[StringName] = [
	&"up", &"down", &"left", &"right", &"light", &"heavy", &"special", &"block",
	&"ultimate", &"dash",
]

var _arena: Node2D
var _a: BaseFighter
var _b: BaseFighter
var _failures: int = 0


func _ready() -> void:
	_test_note()
	_test_bass_drop()
	_test_special_combos()
	_test_decoy_repeats()
	_test_decoy_limits()
	_test_decoy_rush()
	_test_no_infinites()
	_test_determinism()
	InputManager.reset()
	print("RESULT: %s (%d failed)" % ["PASS" if _failures == 0 else "FAIL", _failures])
	get_tree().quit(mini(_failures, 1))


func _check(label: String, ok: bool) -> void:
	print(("ok    " if ok else "FAIL  ") + label)
	if not ok:
		_failures += 1


func _start(x1: float = 500.0, x2: float = 600.0) -> void:
	if _arena:
		_arena.free()
	InputManager.reset()
	_arena = ARENA.instantiate()
	add_child(_arena)
	_arena.set_physics_process(false)
	_a = _arena.fighters[0]
	_b = _arena.fighters[1]
	_run([], [], 1)
	_a.position.x = x1
	_b.position.x = x2


func _run(p1: Array[StringName], p2: Array[StringName], frames: int) -> void:
	InputManager.set_scripted(0, p1)
	InputManager.set_scripted(1, p2)
	for i: int in frames:
		_arena.tick()


## Taps buttons for one frame, then waits. P2 holds its buttons throughout.
func _tap(p1: Array[StringName], wait: int, p2: Array[StringName] = []) -> void:
	_run(p1, p2, 1)
	_run([], p2, wait)


## Tavi is P2 and faces left, so her "back" is right.
func _tavi(buttons: Array[StringName], wait: int, p1: Array[StringName] = []) -> void:
	_run(p1, buttons, 1)
	_run(p1, [], wait)


func _place_decoy() -> void:
	_tavi([&"block", &"special"], 30)


func _test_note() -> void:
	_start(400.0, 800.0)
	_tavi([&"right", &"special"], 60)
	_check("High Note hits from far away for 60", _a.health == 940)
	_start(400.0, 800.0)
	_tavi([&"right", &"special"], 60, [&"down"])
	_check("it can be ducked", _a.health == 1000)
	_start(400.0, 800.0)
	_tavi([&"right", &"special"], 60, [&"block"])
	_check("blocked, it chips 10%", _a.health == 994)


func _test_bass_drop() -> void:
	_start(620.0, 800.0)
	_run([&"up", &"right"], [], 1)
	_run([], [], 23)
	_run([&"heavy"], [], 1)
	_tavi([&"down", &"special"], 60)
	_check("Bass Drop beats a jump-in", _b.hits_taken == 0 and _a.hits_taken == 1)


func _test_special_combos() -> void:
	_start()
	_b.meter = 95
	_tavi([&"light"], 5)
	_tavi([&"down", &"special"], 16)
	_check("light cancels into Bass Drop", _a.combo_hits == 2 and _a.airborne)
	_tavi([&"ultimate"], 60)
	_check("Bass Drop cancels into the ultimate", _a.combo_hits == 3)


func _test_decoy_repeats() -> void:
	_start(530.0, 600.0)
	_place_decoy()
	_check("block + special leaves a decoy", _b.has_decoy())
	_check("the decoy does not use up her note", not _b.projectile_active)
	_tavi([&"light"], 5)
	_check("Tavi hits first", _a.hits_taken == 1)
	_run([], [], 40)
	_check("the decoy repeats the hit for half damage",
		_a.hits_taken == 2 and _a.health == 1000 - 35 - 17)
	_check("the decoy is gone afterwards", not _b.has_decoy())
	_start(400.0, 600.0)
	_place_decoy()
	_a.position.x = 700.0
	_run([], [], 2)
	_tavi([&"heavy"], 50)
	_check("the decoy turns to face the opponent", _a.hits_taken == 2)


func _test_decoy_limits() -> void:
	_start(200.0, 900.0)
	_place_decoy()
	_tavi([&"right", &"special"], 40)
	_check("notes are not copied", _b.has_decoy() and _b.decoy.move.is_empty())
	_run([], [], 240)
	_check("an unused decoy fades away", not _b.has_decoy())
	_start(500.0, 600.0)
	_place_decoy()
	_b.position.x = 900.0
	_run([&"light"], [], 6)
	_check("attacking the decoy pops it", not _b.has_decoy() and _b.hits_taken == 0)
	_start(200.0, 600.0)
	_place_decoy()
	_b.position.x = 900.0
	_a.position.x = 800.0
	_run([&"light"], [], 1)
	_run([], [], 12)
	_check("hitting Tavi removes her decoy", _b.hits_taken == 1 and not _b.has_decoy())
	_start(500.0, 600.0)
	_place_decoy()
	_arena.combat.reset()
	_check("a new round clears the decoy", not _b.has_decoy() and _arena.combat.projectiles.is_empty())


func _test_decoy_rush() -> void:
	_start(200.0, 900.0)
	_place_decoy()
	_tavi([&"special"], 40)
	_check("the decoy also rushes forward", _b.decoy.position.x < 800.0)


## Mashes Tavi's full moveset at a cornered dummy, placing decoys all the time.
func _test_no_infinites() -> void:
	_start(30.0, 130.0)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 31
	var longest: int = 0
	var decoys: int = 0
	for i: int in 12000:
		var p2: Array[StringName] = [ALL[4 + rng.randi() % 3]]
		if rng.randi() % 2 == 0:
			p2.append([&"down", &"left", &"right", &"block"][rng.randi() % 4])
		_run([], p2, 1)
		_run([], [&"left"], 1 + rng.randi() % 4)
		_b.meter = 100 if rng.randi() % 50 == 0 else _b.meter
		_a.health = 1000
		longest = maxi(longest, _a.combo_hits)
		decoys += int(_b.has_decoy())
	print("      longest random combo: %d hits" % longest)
	_check("no endless combos with decoys", longest >= 3 and longest <= 12 and decoys > 0)


func _test_determinism() -> void:
	_check("same inputs give the same result", _replay() == _replay())


func _replay() -> Array[String]:
	_start()
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 13
	var lines: Array[String] = []
	for i: int in 2000:
		var p1: Array[StringName] = [ALL[rng.randi() % 10], ALL[rng.randi() % 10]]
		var p2: Array[StringName] = [ALL[rng.randi() % 10], ALL[4 + rng.randi() % 4]]
		_run(p1, p2, 3)
		for fighter: BaseFighter in _arena.fighters:
			lines.append("%s %d %d %d %d" % [
				fighter.position, fighter.state, fighter.state_frame, fighter.health, fighter.meter])
	return lines
