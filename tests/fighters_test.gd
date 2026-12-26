extends Node
## Checks for Bram, Vesper and what makes the four fighters differ. Run with:
## godot --headless --path . res://tests/fighters_test.tscn

const ARENA: PackedScene = preload("res://stages/training_ground/training_ground.tscn")
const BUTTONS: Array[StringName] = [&"punch", &"kick", &"skill_1", &"skill_2", &"awaken"]

var _arena: Node2D
var _a: BaseFighter
var _b: BaseFighter
var _failures: int = 0


func _ready() -> void:
	_test_identity()
	_test_armor()
	_test_vesper_movement()
	_test_riko_air_dash()
	_test_static_charge()
	_test_tavi_double_jump()
	_test_tempo()
	_test_triple_chain()
	for id: String in GameSession.roster():
		_test_basic_combo(id)
		_test_no_infinites(id)
	_check("same inputs give the same result", _replay() == _replay())
	InputManager.reset()
	print("RESULT: %s (%d failed)" % ["PASS" if _failures == 0 else "FAIL", _failures])
	get_tree().quit(mini(_failures, 1))


func _check(label: String, ok: bool) -> void:
	print(("ok    " if ok else "FAIL  ") + label)
	if not ok:
		_failures += 1


func _start(first: String, second: String, x1: float = 500.0, x2: float = 600.0) -> void:
	if _arena:
		_arena.free()
	InputManager.reset()
	_arena = ARENA.instantiate()
	_arena.fighter_ids.assign([first, second])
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


## No two fighters may share a move's timing and reach for all their attacks.
func _test_identity() -> void:
	var shapes: Dictionary = {}
	var names: Dictionary = {}
	var all_named: bool = true
	for id: String in GameSession.roster():
		var shape: Array[String] = []
		var kinds: Dictionary = {}
		for move: Dictionary in GameSession.load_moves(id):
			all_named = all_named and not names.has(move["name"])
			names[move["name"]] = true
			kinds[move["input"] + move["state"]] = true
			shape.append("%s %s %s" % [move["startup"], move["recovery"], move["hitboxes"]])
		shapes[str(shape)] = true
		_check("%s has a full move set" % id, kinds.has_all([
			"punchstanding", "punchchain", "kickstanding", "punchcrouching", "kickcrouching",
			"punchjumping", "kickjumping", "throwstanding", "skill_1standing",
			"skill_2standing", "skill_3standing", "awakenstanding"]))
	_check("every move has its own name", all_named)
	_check("every move set is different", shapes.size() == GameSession.roster().size())


func _test_armor() -> void:
	_start("bram", "riko")
	_run([&"kick"], [], 1)
	_run([], [], 6)
	_run([], [&"punch"], 1)
	_run([], [], 30)
	_check("Quarry Boot goes through a punch", _b.hits_taken == 1 and _b.health == 875)
	_check("armor takes half the damage", _a.health == 1150 - 20)
	_start("bram", "riko")
	_run([&"kick"], [], 1)
	_run([], [], 5)
	_a.absorb(40)
	_run([], [&"punch"], 1)
	_run([], [], 7)
	_check("it only takes one hit", _a.state == BaseFighter.State.HITSTUN)
	_start("bram", "riko")
	_b._start_awakening()
	_run([&"kick"], [&"awaken"], 1)
	_run([], [], 90)
	_check("a third skill breaks it", _b.hits_taken == 0 and _a.health < 1000)
	_start("bram", "riko")
	_a.health = 5
	_a.absorb(100)
	_check("armor never lets a hit K.O.", _a.health == 1)


func _fall_frames(held: Array[StringName]) -> int:
	_start("vesper", "riko", 300.0, 900.0)
	_run([&"up"], [], 2)
	_run([], [], 20)
	for i: int in 200:
		if not _a.airborne:
			return i
		_run(held, [], 1)
	return 200


func _test_vesper_movement() -> void:
	_check("holding up makes Vesper glide", _fall_frames([&"up"]) > _fall_frames([]) + 15)
	_start("vesper", "riko", 300.0, 900.0)
	_tap([&"right", &"dodge"], 13)
	_check("her blink covers a lot of ground", _a.position.x > 470.0)


func _test_riko_air_dash() -> void:
	_start("riko", "tavi", 300.0, 1100.0)
	_run([&"up"], [], 2)
	_run([], [], 14)
	var from: Vector2 = _a.position
	_run([&"right", &"dodge"], [], 1)
	_run([], [], 9)
	_check("Riko dashes in the air without falling",
		_a.position.x > from.x + 90.0 and absf(_a.position.y - from.y) < 8.0)
	_check("only once per jump", not _a.air_dash_left)
	_run([&"kick"], [], 1)
	_check("she can attack out of it", _a.state == BaseFighter.State.ATTACK)
	_run([], [], 80)
	_check("and lands", not _a.airborne)


func _test_static_charge() -> void:
	_start("riko", "tavi")
	for i: int in 3:
		_b.position.x = _a.position.x + 100.0
		_run([&"left"], [&"punch"], 1)
		_run([&"left"], [], 20)
	_check("three blocked hits charge the gauntlets", _a.static_charge == 3)
	_run([], [], 10)
	_b.position.x = _a.position.x + 100.0
	_tap([&"kick"], 30)
	var heavy: Dictionary = _a._find_move_by_id("riko_heavy")
	_check("the next heavy does half again more",
		_b.health == 1000 - int(heavy["damage"]) * 150 / 100 and _a.static_charge == 0)


func _test_tavi_double_jump() -> void:
	_start("tavi", "riko", 300.0, 1100.0)
	_run([&"up"], [], 2)
	_run([], [], 20)
	var height: float = _a.position.y
	_run([&"up"], [], 2)
	_run([], [], 10)
	_check("Tavi jumps again in the air", _a.position.y < height - 60.0)
	_run([], [], 4)
	_run([&"up"], [], 1)
	_check("only once", _a.air_jumps_left == 0 and _a.velocity.y > -8.0)


func _test_tempo() -> void:
	_start("tavi", "riko", 300.0, 1100.0)
	var normal: int = int(_a._find_move_by_id("tavi_heavy")["recovery"])
	while _a.beat_frame % 32 != 16:
		_run([], [], 1)
	_run([&"kick"], [], 1)
	_check("off the beat, nothing changes", int(_a.current_move["recovery"]) == normal)
	_run([], [], 60)
	while _a.beat_frame % 32 != 31:
		_run([], [], 1)
	_run([&"kick"], [], 1)
	_check("on the beat, she recovers 4 frames faster",
		int(_a.current_move["recovery"]) == normal - 4 and _a.on_beat)


func _test_triple_chain() -> void:
	_start("tavi", "riko")
	for i: int in 3:
		_tap([&"punch"], 11)
	_check("Tavi chains three punches", _b.combo_hits == 3)


func _test_basic_combo(id: String) -> void:
	_start(id, "riko", 520.0, 600.0)
	var best: int = 0
	for button: StringName in [&"punch", &"punch", &"kick"]:
		var before: int = best
		_run([button], [], 1)
		for i: int in 40:
			if best == before:
				_run([], [], 1)
				best = maxi(best, _b.combo_hits)
	_check("%s can do punch, punch, kick" % id, best == 3)


## Mashes a full move set at a cornered dummy.
func _test_no_infinites(id: String) -> void:
	_start(id, "riko", 1150.0, 1250.0)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 41
	var longest: int = 0
	for i: int in 8000:
		var pressed: Array[StringName] = [BUTTONS[rng.randi() % 5]]
		if rng.randi() % 2 == 0:
			pressed.append([&"down", &"left", &"right"][rng.randi() % 3])
		_run(pressed, [], 1)
		_run([&"right"], [], 1 + rng.randi() % 4)
		_a.meter = 300 if rng.randi() % 50 == 0 and not _a.is_awakened() else _a.meter
		_b.health = 1000
		# Steps back into range between combos.
		if _b.combo_hits == 0 and not _a.airborne:
			_a.position.x = maxf(_a.position.x, 1165.0)
		longest = maxi(longest, _b.combo_hits)
	print("      %s, longest random combo: %d hits" % [id, longest])
	_check("%s has no endless combos" % id, longest >= 2 and longest <= 12)


func _replay() -> Array[String]:
	_start("bram", "vesper")
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 13
	var lines: Array[String] = []
	var all: Array[StringName] = [&"up", &"down", &"left", &"right", &"punch", &"kick",
		&"skill_1", &"skill_2", &"awaken", &"dodge"]
	for i: int in 2000:
		_run([all[rng.randi() % 10], all[rng.randi() % 10]],
			[all[rng.randi() % 10], all[4 + rng.randi() % 4]], 3)
		for fighter: BaseFighter in _arena.fighters:
			lines.append("%s %d %d %d %d" % [
				fighter.position, fighter.state, fighter.state_frame, fighter.health, fighter.meter])
	return lines
