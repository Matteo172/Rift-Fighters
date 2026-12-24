extends Node
## Checks for Bram, Vesper and what makes the four fighters differ. Run with:
## godot --headless --path . res://tests/fighters_test.tscn

const ARENA: PackedScene = preload("res://stages/training_ground/training_ground.tscn")
const BUTTONS: Array[StringName] = [&"light", &"heavy", &"special"]

var _arena: Node2D
var _a: BaseFighter
var _b: BaseFighter
var _failures: int = 0


func _ready() -> void:
	_test_identity()
	_test_armor()
	_test_stone_grip()
	_test_boulder()
	_test_quake()
	_test_bedrock()
	_test_wisp_and_lob()
	_test_lantern()
	_test_lights_out()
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
			"lightstanding", "lightchain", "heavystanding", "lightcrouching", "heavycrouching",
			"lightjumping", "heavyjumping", "throwstanding", "specialstanding",
			"ultimatestanding", "uniquestanding"]))
	_check("every move has its own name", all_named)
	_check("every move set is different", shapes.size() == GameSession.roster().size())


func _test_armor() -> void:
	_start("bram", "riko")
	_run([&"heavy"], [], 1)
	_run([], [], 6)
	_run([], [&"light"], 1)
	_run([], [], 30)
	_check("Stone Hook goes through a light", _b.hits_taken == 1 and _b.health == 875)
	_check("armor takes half the damage", _a.health == 1150 - 20)
	_start("bram", "riko")
	_run([&"heavy"], [], 1)
	_run([], [], 5)
	_a.absorb(40)
	_run([], [&"light"], 1)
	_run([], [], 7)
	_check("it only takes one hit", _a.state == BaseFighter.State.HITSTUN)
	_start("bram", "riko")
	_b.meter = 100
	_run([&"heavy"], [&"ultimate"], 1)
	_run([], [], 90)
	_check("an ultimate breaks it", _b.hits_taken == 0 and _a.health < 1000)
	_start("bram", "riko")
	_a.health = 5
	_a.absorb(100)
	_check("armor never lets a hit K.O.", _a.health == 1)


func _test_stone_grip() -> void:
	_start("bram", "tavi")
	_tap([&"block", &"special"], 30, [&"block"])
	_check("Stone Grip beats blocking", _b.health == 1000 - 185)
	_start("bram", "tavi", 500.0, 620.0)
	_tap([&"block", &"special"], 40)
	_check("it misses from further away", _b.health == 1000)


func _test_boulder() -> void:
	_start("bram", "riko", 300.0, 620.0)
	_tap([&"left", &"special"], 90)
	_check("Boulder Toss lands on someone far away", _b.health == 900)
	_start("bram", "riko", 300.0, 420.0)
	_tap([&"left", &"special"], 90)
	_check("it flies over someone close", _b.health == 1000)
	_start("bram", "riko", 300.0, 1100.0)
	_tap([&"left", &"special"], 100)
	_check("it breaks on the floor", not _a.projectile_active)


func _test_quake() -> void:
	_start("bram", "riko", 500.0, 630.0)
	_tap([&"down", &"special"], 40, [&"block"])
	_check("Quake hits standing guards", _b.hits_taken == 1)
	_start("bram", "riko", 500.0, 630.0)
	_tap([&"down", &"special"], 40, [&"block", &"down"])
	_check("a crouching guard stops it", _b.hits_taken == 0 and _b.health == 990)


func _test_bedrock() -> void:
	_start("bram", "riko", 300.0, 680.0)
	_a.meter = 100
	_tap([&"ultimate"], 120)
	_check("Bedrock reaches across the ground", _b.health == 650)


func _test_wisp_and_lob() -> void:
	_start("vesper", "riko", 300.0, 800.0)
	_tap([&"special"], 80)
	_check("Wisp hits from far away", _b.health == 930)
	_start("vesper", "riko", 300.0, 640.0)
	_tap([&"left", &"special"], 90, [&"block", &"down"])
	_check("Lamp Lob must be blocked standing", _b.hits_taken == 1)
	_start("vesper", "riko", 300.0, 640.0)
	_tap([&"left", &"special"], 90, [&"block"])
	_check("a standing guard stops it", _b.hits_taken == 0)


func _test_lantern() -> void:
	_start("vesper", "riko", 500.0, 900.0)
	_tap([&"block", &"special"], 30)
	_check("block + special plants a lantern", _a.has_lantern() and _a.lantern.lit)
	_check("she can still throw a wisp", not _a.projectile_active)
	_tap([&"block", &"special"], 30)
	_check("it needs a moment first", _a.lantern.lit)
	_b.position.x = _a.lantern.position.x + 70.0
	_a.position.x = 200.0
	_tap([&"block", &"special"], 40)
	_check("used again, it bursts once for 85", _b.health == 915 and not _a.lantern.lit)
	_b.position.x = 900.0
	_run([], [], 30)
	_tap([&"block", &"special"], 60)
	_check("and once more lights it again", _a.lantern.lit and _b.health == 915)
	_b.position.x = _a.lantern.position.x + 70.0
	_run([], [&"light"], 1)
	_run([], [], 8)
	_check("attacks break it", not _a.has_lantern())
	_start("vesper", "riko", 500.0, 900.0)
	_tap([&"block", &"special"], 30)
	_arena.combat.reset()
	_check("a new round removes it", not _a.has_lantern())


func _test_lights_out() -> void:
	_start("vesper", "riko", 300.0, 740.0)
	_a.meter = 100
	_tap([&"ultimate"], 120)
	_check("Lights Out catches someone far away", _b.hits_taken >= 1 and _b.health <= 690)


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
	_tap([&"right", &"dash"], 13)
	_check("her blink covers a lot of ground", _a.position.x > 470.0)


func _test_riko_air_dash() -> void:
	_start("riko", "tavi", 300.0, 1100.0)
	_run([&"up"], [], 2)
	_run([], [], 14)
	var from: Vector2 = _a.position
	_run([&"right", &"dash"], [], 1)
	_run([], [], 9)
	_check("Riko dashes in the air without falling",
		_a.position.x > from.x + 90.0 and absf(_a.position.y - from.y) < 8.0)
	_check("only once per jump", not _a.air_dash_left)
	_run([&"heavy"], [], 1)
	_check("she can attack out of it", _a.state == BaseFighter.State.ATTACK)
	_run([], [], 80)
	_check("and lands", not _a.airborne)


func _test_static_charge() -> void:
	_start("riko", "tavi")
	for i: int in 3:
		_b.position.x = _a.position.x + 100.0
		_run([&"block"], [&"light"], 1)
		_run([&"block"], [], 40)
	_check("three blocked hits charge the gauntlets", _a.static_charge == 3)
	_run([], [], 10)
	_b.position.x = _a.position.x + 100.0
	_tap([&"heavy"], 30)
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
	_run([&"heavy"], [], 1)
	_check("off the beat, nothing changes", int(_a.current_move["recovery"]) == normal)
	_run([], [], 60)
	while _a.beat_frame % 32 != 31:
		_run([], [], 1)
	_run([&"heavy"], [], 1)
	_check("on the beat, she recovers 4 frames faster",
		int(_a.current_move["recovery"]) == normal - 4 and _a.on_beat)


func _test_triple_chain() -> void:
	_start("tavi", "riko")
	for i: int in 3:
		_tap([&"light"], 11)
	_check("Tavi chains three lights", _b.combo_hits == 3)


func _test_basic_combo(id: String) -> void:
	_start(id, "riko", 520.0, 600.0)
	var best: int = 0
	for button: StringName in [&"light", &"light", &"heavy"]:
		var before: int = best
		_run([button], [], 1)
		for i: int in 40:
			if best == before:
				_run([], [], 1)
				best = maxi(best, _b.combo_hits)
	_check("%s can do light, light, heavy" % id, best == 3)


## Mashes a full move set at a cornered dummy.
func _test_no_infinites(id: String) -> void:
	_start(id, "riko", 1150.0, 1250.0)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 41
	var longest: int = 0
	for i: int in 8000:
		var pressed: Array[StringName] = [BUTTONS[rng.randi() % 3]]
		if rng.randi() % 2 == 0:
			pressed.append([&"down", &"left", &"right", &"block"][rng.randi() % 4])
		_run(pressed, [], 1)
		_run([&"right"], [], 1 + rng.randi() % 4)
		_a.meter = 100 if rng.randi() % 50 == 0 else _a.meter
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
	var all: Array[StringName] = [&"up", &"down", &"left", &"right", &"light", &"heavy",
		&"special", &"block", &"ultimate", &"dash"]
	for i: int in 2000:
		_run([all[rng.randi() % 10], all[rng.randi() % 10]],
			[all[rng.randi() % 10], all[4 + rng.randi() % 4]], 3)
		for fighter: BaseFighter in _arena.fighters:
			lines.append("%s %d %d %d %d" % [
				fighter.position, fighter.state, fighter.state_frame, fighter.health, fighter.meter])
	return lines
