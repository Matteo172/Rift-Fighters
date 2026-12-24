extends Node
## Phase 1 checks. Run with:
## godot --headless --path . res://tests/phase1_test.tscn

const ARENA: PackedScene = preload("res://stages/training_ground/training_ground.tscn")

var _arena: Node2D
var _failures: int = 0


func _ready() -> void:
	_test_walk_and_walls()
	_test_jump()
	_test_punch_timing()
	_test_punch_facing_left()
	_test_trade()
	_test_cross_over()
	_test_air_punch()
	_test_controller()
	_test_determinism()
	InputManager.reset()
	print("RESULT: %s (%d failed)" % ["PASS" if _failures == 0 else "FAIL", _failures])
	get_tree().quit(mini(_failures, 1))


func _start() -> void:
	if _arena:
		_arena.free()
	InputManager.reset()
	_arena = ARENA.instantiate()
	add_child(_arena)
	_arena.set_physics_process(false)
	_run([], [], 1)


func _run(p1: Array[StringName], p2: Array[StringName], frames: int) -> void:
	InputManager.set_scripted(0, p1)
	InputManager.set_scripted(1, p2)
	for i: int in frames:
		_arena.tick()


func _check(label: String, ok: bool) -> void:
	print(("ok    " if ok else "FAIL  ") + label)
	if not ok:
		_failures += 1


func _place(x1: float, x2: float) -> void:
	_arena.fighters[0].position.x = x1
	_arena.fighters[1].position.x = x2


func _test_walk_and_walls() -> void:
	_start()
	_run([&"right"], [], 10)
	_check("walk moves 4 px per frame", is_equal_approx(_arena.fighters[0].position.x, 480.0))
	_run([&"right"], [], 600)
	var a: BaseFighter = _arena.fighters[0]
	var b: BaseFighter = _arena.fighters[1]
	_check("fighters never overlap", b.position.x - a.position.x >= 59.99)
	_check("right wall holds", b.position.x <= 1250.0)
	_run([&"left"], [&"left"], 900)
	_check("left wall holds", a.position.x >= 30.0 and b.position.x - a.position.x >= 59.99)


func _test_jump() -> void:
	_start()
	var a: BaseFighter = _arena.fighters[0]
	_run([&"up"], [], 1)
	var peak: float = a.position.y
	var frames: int = 1
	while a.airborne and frames < 200:
		_run([], [], 1)
		peak = minf(peak, a.position.y)
		frames += 1
	print("      jump: %d frames, %d px high" % [frames, 600.0 - peak])
	_check("jump rises and lands on the floor", peak < 440.0 and a.position.y == 600.0)
	_check("lands in idle", a.state == BaseFighter.State.IDLE)


func _test_punch_timing() -> void:
	_start()
	_place(500.0, 600.0)
	var a: BaseFighter = _arena.fighters[0]
	var b: BaseFighter = _arena.fighters[1]
	_run([&"light"], [], 4)
	_check("no hit during 4 startup frames", b.hits_taken == 0)
	_run([&"light"], [], 1)
	_check("hits on the first active frame", b.hits_taken == 1)
	_run([&"light"], [], 14) # 4 hit-stop + 10
	_check("busy for all 15 frames", a.state == BaseFighter.State.ATTACK)
	_run([&"light"], [], 1)
	_check("free after 15 frames", a.state == BaseFighter.State.IDLE)
	_check("one punch hits once, holding does not repeat", b.hits_taken == 1)
	_check("pushback is 20 px", is_equal_approx(b.position.x, 620.0))
	_run([], [], 10)
	_check("defender recovers from hitstun", b.state == BaseFighter.State.IDLE)


func _test_punch_facing_left() -> void:
	_start()
	_place(500.0, 600.0)
	_run([], [&"light"], 5)
	_check("P2 punch works facing left", _arena.fighters[0].hits_taken == 1)
	_start()
	_run([&"light"], [], 20)
	_check("punch misses from far away", _arena.fighters[1].hits_taken == 0)


func _test_trade() -> void:
	_start()
	_place(500.0, 600.0)
	_run([&"light"], [&"light"], 5)
	_check("same-frame punches trade",
		_arena.fighters[0].hits_taken == 1 and _arena.fighters[1].hits_taken == 1)


func _test_cross_over() -> void:
	_start()
	_place(500.0, 600.0)
	_run([&"up", &"right"], [], 1)
	_run([], [], 60)
	var a: BaseFighter = _arena.fighters[0]
	var b: BaseFighter = _arena.fighters[1]
	_check("can jump over the opponent", a.position.x > b.position.x)
	_check("both turn around", a.facing == -1 and b.facing == 1)


func _test_air_punch() -> void:
	_start()
	_place(400.0, 600.0)
	_run([&"up", &"right"], [], 1)
	_run([], [], 23)
	_run([&"light"], [], 12)
	_check("jumping punch hits", _arena.fighters[1].hits_taken == 1)


## Simulated controller events. A real pad still needs a hands-on check.
func _test_controller() -> void:
	_start()
	InputManager.reset()
	InputManager.player_device[1] = 0
	var stick: InputEventJoypadMotion = InputEventJoypadMotion.new()
	stick.device = 0
	stick.axis = JOY_AXIS_LEFT_X
	stick.axis_value = -1.0
	Input.parse_input_event(stick)
	Input.flush_buffered_events()
	var before: float = _arena.fighters[1].position.x
	_arena.tick()
	_check("controller stick walks P2", _arena.fighters[1].position.x < before)
	_check("controller does not move P1", _arena.fighters[0].position.x == 440.0)
	stick = stick.duplicate()
	stick.axis_value = 0.0
	Input.parse_input_event(stick)
	var button: InputEventJoypadButton = InputEventJoypadButton.new()
	button.device = 0
	button.button_index = JOY_BUTTON_X
	button.pressed = true
	Input.parse_input_event(button)
	Input.flush_buffered_events()
	_arena.tick()
	_check("controller X punches", _arena.fighters[1].state == BaseFighter.State.ATTACK)


func _test_determinism() -> void:
	_check("same inputs give the same result", _replay() == _replay())


func _replay() -> Array[String]:
	_start()
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 7
	var log_lines: Array[String] = []
	var choices: Array[StringName] = [&"left", &"right", &"up", &"light"]
	for i: int in 300:
		var p1: Array[StringName] = [choices[rng.randi() % 4], choices[rng.randi() % 4]]
		var p2: Array[StringName] = [choices[rng.randi() % 4], choices[rng.randi() % 4]]
		_run(p1, p2, 4)
		for fighter: BaseFighter in _arena.fighters:
			log_lines.append("%s %s %d %d" % [
				fighter.position, fighter.state, fighter.state_frame, fighter.hits_taken
			])
	return log_lines
