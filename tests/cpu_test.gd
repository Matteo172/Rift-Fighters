extends Node
## CPU opponent checks. Run with:
## godot --headless --path . res://tests/cpu_test.tscn

const MATCH: PackedScene = preload("res://stages/match/match.tscn")

var _match: Node2D
var _failures: int = 0


func _ready() -> void:
	# Not saved, so your own choice is never touched.
	Settings.cpu_level = CpuController.NORMAL
	_test_intro()
	_test_reaction_time()
	_test_guard()
	_test_variety()
	_test_levels()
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


func _to_fight() -> void:
	while _match.rules.phase != MatchManager.Phase.FIGHT:
		_match.tick()


func _press(actions: Array[StringName]) -> void:
	InputManager.set_scripted(0, actions)


func _test_intro() -> void:
	_start(1)
	var pressed: bool = false
	for i: int in MatchManager.INTRO_FRAMES - 1:
		_match.tick()
		pressed = pressed or true in InputManager._raw[1].values()
	_check("the CPU waits for FIGHT!", not pressed)


## The CPU must never act on something it could not have seen yet.
func _test_reaction_time() -> void:
	var earliest: int = 999
	var answers: int = 0
	for i: int in 40:
		_start(100 + i)
		_to_fight()
		var cpu: CpuController = _match.cpus[0]
		_match.fighters[1].position.x = _match.fighters[0].position.x + 185.0
		for frame: int in 25:
			cpu._plan = [cpu._step([], 5)]
			_match.tick()
		cpu._plan = [cpu._step([], 200)]
		cpu._reaction = cpu.level["reaction"][0]
		# Close enough to look dangerous, too far to hit.
		_press([&"kick"])
		for frame: int in 40:
			_match.tick()
			_press([])
			if InputManager.is_pressed(1, &"right"):
				answers += 1
				earliest = mini(earliest, frame)
				break
	print("      blocked %d of 40, earliest after %d frames" % [answers, earliest])
	_check("it needs at least 12 frames to react", earliest >= int(CpuController.LEVELS[CpuController.NORMAL]["reaction"][0]))
	_check("it reacts sometimes, not always", answers >= 8 and answers <= 35)


func _test_levels() -> void:
	var slowest: int = 0
	for i: int in CpuController.LEVELS.size():
		Settings.cpu_level = i
		_start(1)
		_check("%s is used in the match" % Settings.cpu_level_name(),
			_match.cpus[0].level == CpuController.LEVELS[i])
		slowest = maxi(slowest, int(CpuController.LEVELS[i]["reaction"][1]))
	_check("its memory covers the slowest reaction", slowest <= CpuController.MEMORY)
	Settings.cpu_level = CpuController.NORMAL


func _test_guard() -> void:
	_start(3)
	_to_fight()
	var cpu: CpuController = _match.cpus[0]
	cpu._memory = [{"x": 0.0, "airborne": true, "move": {}}]
	_check("it stands up to block jump attacks", &"down" not in cpu._guard_step(9)["hold"])
	cpu._memory = [{"x": 0.0, "airborne": false, "move": {"guard": "low"}}]
	_check("it crouches to block sweeps", &"down" in cpu._guard_step(9)["hold"])


## Both fighters must use their whole move list.
func _test_variety() -> void:
	for id: String in GameSession.roster():
		var used: Dictionary = {}
		var states: Dictionary = {}
		var total: int = 0
		for i: int in 10:
			_start(500 + i, true, [id, id])
			total = _match.fighters[1].moves.size()
			for frame: int in 2500:
				if used.size() == total and states.size() >= 11:
					break
				_match.tick()
				for fighter: BaseFighter in _match.fighters:
					# Meters rarely fill in such a short fight.
					if frame % 900 == 300 and not fighter.is_awakened():
						fighter.meter = BaseFighter.MAX_METER
					elif frame % 900 == 700 and not fighter.is_awakened():
						fighter.meter = BaseFighter.METER_PART
					states[fighter.state] = true
					if fighter.state == BaseFighter.State.ATTACK:
						used[fighter.current_move["id"]] = true
		print("      %s used %d of %d moves" % [id, used.size(), total])
		for move: Dictionary in _match.fighters[1].moves:
			if not used.has(move["id"]):
				print("      never used: ", move["id"])
		_check("%s uses every move" % id, used.size() == total)
		_check("%s walks, jumps, dashes and blocks" % id, states.has_all([
			BaseFighter.State.WALK, BaseFighter.State.JUMP, BaseFighter.State.DASH, BaseFighter.State.BLOCK]))
