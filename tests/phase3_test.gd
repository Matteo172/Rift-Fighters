extends Node
## Phase 3 checks. Run with:
## godot --headless --path . res://tests/phase3_test.tscn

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
	_test_move_data()
	_test_damage_and_meter()
	_test_guard_heights()
	_test_chip()
	_test_full_combo(false)
	_test_full_combo(true)
	_test_cancel_rules()
	_test_scaling()
	_test_ultimate_needs_meter()
	_test_throw()
	_test_dash()
	_test_knockdown()
	_test_corner_push()
	_test_motion_bonus()
	_test_ko()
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


func _test_move_data() -> void:
	_start()
	var ok: bool = true
	for fighter: BaseFighter in _arena.fighters:
		ok = ok and fighter.moves.size() >= 10
		for move: Dictionary in fighter.moves:
			if not move["hitboxes"].is_empty():
				ok = ok and int(move["hitboxes"][0]["frame"]) == int(move["startup"])
			ok = ok and int(move["hitstop"]) >= 4 and int(move["hitstop"]) <= 8
	_check("both fighters have valid move data", ok)


func _test_damage_and_meter() -> void:
	_start()
	_tap([&"light"], 10)
	_check("jab does 40 damage", _b.health == 960)
	_check("meter: +5 for hitting, +3 for being hit", _a.meter == 5 and _b.meter == 3)
	_start()
	_tap([&"light"], 10, [&"block"])
	_check("blocked jab does no damage", _b.health == 1000)
	_check("meter: +2 for blocking", _b.meter == 2 and _a.meter == 0)


func _hits(p1: Array[StringName], p2: Array[StringName]) -> bool:
	_start()
	_run([], p2, 2)
	_tap(p1, 30, p2)
	return _b.hits_taken > 0


func _test_guard_heights() -> void:
	_check("standing block stops mid", not _hits([&"heavy"], [&"block"]))
	_check("crouch block stops mid", not _hits([&"heavy"], [&"block", &"down"]))
	_check("crouch block stops low", not _hits([&"down", &"light"], [&"block", &"down"]))
	_check("standing block loses to low", _hits([&"down", &"light"], [&"block"]))
	_check("standing block stops overhead", _jump_in([&"block"]) == 0)
	_check("crouch block loses to overhead", _jump_in([&"block", &"down"]) == 1)


func _jump_in(p2: Array[StringName]) -> int:
	_start(400.0, 600.0)
	_run([&"up", &"right"], p2, 1)
	_run([], p2, 23)
	_run([&"heavy"], p2, 1)
	_run([], p2, 25)
	return _b.hits_taken


func _test_chip() -> void:
	_start()
	_tap([&"special"], 40, [&"block"])
	_check("blocked special chips 10%", _b.health == 988)


## light > light > heavy > special > ultimate, facing either way.
func _test_full_combo(swapped: bool) -> void:
	_start(700.0 if swapped else 500.0, 600.0)
	_run([], [], 1)
	_a.meter = 100
	var best: int = 0
	var buttons: Array[StringName] = [&"light", &"light", &"heavy", &"special", &"ultimate"]
	for button: StringName in buttons:
		var before: int = _b.hits_taken
		_run([button], [], 1)
		for i: int in 80:
			if _b.hits_taken > before:
				break
			_run([], [], 1)
		best = maxi(best, _b.combo_hits)
	print("      combo: %d hits, %d damage" % [best, _b.combo_damage])
	_check("5-hit combo into ultimate facing %s" % ("left" if swapped else "right"), best == 5)
	_check("ultimate spends the meter", _a.meter < 100)


func _test_cancel_rules() -> void:
	_start(200.0, 1000.0)
	_tap([&"light"], 6)
	_run([&"heavy"], [], 1)
	_check("a missed attack cannot be cancelled", _a.current_move["id"] == "kaze_light_1")
	_start()
	_tap([&"heavy"], 12)
	_run([&"light"], [], 1)
	_run([], [], 8)
	_check("heavy does not cancel into light", _a.current_move["id"] == "kaze_heavy")


func _test_scaling() -> void:
	var got: Array[int] = []
	for hit: int in [1, 3, 4, 5, 10, 30]:
		got.append(CombatManager.scaled_damage(100, 100, hit))
	_check("damage scaling is 100, 100, 90, 80, 30, 30", got == [100, 100, 90, 80, 30, 30])


func _test_ultimate_needs_meter() -> void:
	_start()
	_a.meter = 99
	_tap([&"ultimate"], 2)
	_check("no ultimate at 99 meter", _a.state == BaseFighter.State.IDLE)
	_a.meter = 100
	_tap([&"ultimate"], 60)
	_check("ultimate works at 100 meter", _b.health == 680 and _a.meter == 0)


func _test_throw() -> void:
	_start(530.0, 600.0)
	_run([&"right", &"light"], [&"block"], 1)
	_run([&"right", &"light", &"heavy"], [&"block"], 1)
	_run([], [&"block"], 15)
	_check("throw beats block, even 1 frame apart", _b.health == 880)
	_start(400.0, 600.0)
	_run([&"right", &"light", &"heavy"], [], 1)
	_run([], [], 20)
	_check("throw misses from far away", _b.health == 1000)
	_start(540.0, 600.0)
	_run([&"right", &"light", &"heavy"], [&"left", &"light", &"heavy"], 1)
	_run([], [], 20)
	_check("simultaneous throws cancel out", _a.health == 1000 and _b.health == 1000)


func _test_dash() -> void:
	_start(400.0, 900.0)
	_tap([&"dash"], 20)
	_check("dash button goes forward 160 px", is_equal_approx(_a.position.x, 560.0))
	_start(400.0, 900.0)
	_run([&"left"], [], 2)
	_run([], [], 2)
	var before: float = _a.position.x
	_run([&"left"], [], 1)
	_check("double tap back dashes back", _a.state == BaseFighter.State.DASH and _a.position.x < before)
	_check("back dash starts invincible", _a.is_invincible())
	_run([], [], 9)
	_check("back dash invincibility ends", not _a.is_invincible())


func _test_knockdown() -> void:
	_start()
	_tap([&"down", &"heavy"], 45)
	_check("sweep knocks down", _b.state == BaseFighter.State.KNOCKDOWN)
	_check("knocked down fighters cannot be hit", _b.is_invincible())
	_run([], [], 60)
	_check("fighter gets back up", _b.state == BaseFighter.State.IDLE and _b.combo_hits == 0)


func _test_corner_push() -> void:
	_start(1150.0, 1250.0)
	_tap([&"light"], 14)
	_check("hitting a cornered fighter pushes the attacker back",
		is_equal_approx(_a.position.x, 1130.0) and _b.position.x == 1250.0)


func _test_motion_bonus() -> void:
	_start()
	_run([&"down"], [], 2)
	_run([&"down", &"right"], [], 2)
	_run([&"right"], [], 2)
	_run([&"right", &"special"], [], 1)
	_run([], [], 25)
	_check("QCF special does 10% more", _b.health == 1000 - 132)


func _test_ko() -> void:
	_start()
	_b.health = 30
	_tap([&"light"], 40)
	_check("losing all health is a K.O.", _b.health == 0 and _b.state == BaseFighter.State.KO)
	_a.meter = 60
	_run([], [], 130)
	_check("arena resets, keeping half the meter", _b.health == 1000 and _a.meter == 30)
	_start()
	_b.health = 5
	_tap([&"special"], 60, [&"block"])
	_check("chip damage can K.O.", _b.state == BaseFighter.State.KO)


## Mashes random attacks at a cornered dummy for 10 minutes of game time.
func _test_no_infinites() -> void:
	_start(1150.0, 1250.0)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 11
	var longest: int = 0
	for i: int in 12000:
		var p1: Array[StringName] = [ALL[4 + rng.randi() % 3]]
		if rng.randi() % 3 == 0:
			p1.append(ALL[rng.randi() % 4])
		_run(p1, [], 1)
		_run([&"right"], [], 1 + rng.randi() % 4)
		_a.meter = 100 if rng.randi() % 50 == 0 else _a.meter
		_b.health = 1000
		longest = maxi(longest, _b.combo_hits)
	print("      longest random combo: %d hits" % longest)
	_check("no endless combos while mashing", longest >= 3 and longest <= 12)


func _test_determinism() -> void:
	_check("same inputs give the same result", _replay() == _replay())


func _replay() -> Array[String]:
	_start()
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 7
	var lines: Array[String] = []
	for i: int in 2000:
		var p1: Array[StringName] = [ALL[rng.randi() % 10], ALL[rng.randi() % 10]]
		var p2: Array[StringName] = [ALL[rng.randi() % 10], ALL[rng.randi() % 10]]
		_run(p1, p2, 3)
		for fighter: BaseFighter in _arena.fighters:
			lines.append("%s %d %d %d %d" % [
				fighter.position, fighter.state, fighter.state_frame, fighter.health, fighter.meter])
	return lines
