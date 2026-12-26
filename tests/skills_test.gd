extends Node
## Checks for the meter, skills and awakening of all fighters. Run with:
## godot --headless --path . res://tests/skills_test.tscn

const ARENA: PackedScene = preload("res://stages/training_ground/training_ground.tscn")
const FULL: int = BaseFighter.MAX_METER

var _arena: Node2D
var _a: BaseFighter
var _b: BaseFighter
var _failures: int = 0


func _ready() -> void:
	_test_cost()
	_test_awakening()
	for id: String in GameSession.roster():
		_test_upgrades(id)
	_test_shots()
	_test_clash()
	_test_volley()
	_test_follow_up()
	_test_power_chord()
	_test_soul_wisps()
	_test_encore()
	_test_living_stone()
	_test_lantern()
	_test_third_skills()
	InputManager.reset()
	print("RESULT: %s (%d failed)" % ["PASS" if _failures == 0 else "FAIL", _failures])
	get_tree().quit(mini(_failures, 1))


func _check(label: String, ok: bool) -> void:
	print(("ok    " if ok else "FAIL  ") + label)
	if not ok:
		_failures += 1


func _start(first: String, second: String, x1: float = 500.0, x2: float = 600.0, meter: int = 0) -> void:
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
	_a.meter = meter


func _run(p1: Array[StringName], p2: Array[StringName], frames: int) -> void:
	InputManager.set_scripted(0, p1)
	InputManager.set_scripted(1, p2)
	for i: int in frames:
		_arena.tick()


## Taps buttons for one frame, then waits. P2 holds its buttons throughout.
func _tap(p1: Array[StringName], wait: int, p2: Array[StringName] = []) -> void:
	_run(p1, p2, 1)
	_run([], p2, wait)


func _test_cost() -> void:
	_start("riko", "tavi", 200.0, 1000.0, 99)
	_tap([&"skill_1"], 2)
	_check("no skill below one part of the bar", _a.state == BaseFighter.State.IDLE)
	_check("the bar blinks", _a.denied_frames > 0)
	_start("riko", "tavi", 200.0, 1000.0, 250)
	_tap([&"skill_1"], 2)
	_check("a skill costs one part", _a.current_move["id"] == "riko_volt_parcel" and _a.meter == 150)
	_start("riko", "tavi", 200.0, 1000.0, 299)
	_tap([&"awaken"], 2)
	_check("no awakening before the bar is full", not _a.is_awakened())
	_start("riko", "tavi", 500.0, 600.0)
	for i: int in 40:
		_a.gain_meter(20)
	_check("the bar stops at three parts", _a.meter == FULL)


func _test_awakening() -> void:
	_start("riko", "tavi", 200.0, 1000.0, FULL)
	_run([&"awaken"], [], 1)
	_check("a full bar awakens", _a.is_awakened() and _arena.combat.freeze > 0)
	_check("it is safe to do", _a.is_invincible())
	_run([], [], CombatManager.ULTIMATE_FREEZE + 40)
	var before: int = _a.meter
	_run([], [], 60)
	_check("the bar runs out", _a.meter < before and _a.meter > 0)
	_a.gain_meter(100)
	_check("and cannot be filled meanwhile", _a.meter <= before)
	_run([&"skill_1"], [], 1)
	_check("skills are upgraded", _a.current_move["id"] == "riko_storm_delivery")
	_run([], [], 60)
	_run([&"skill_1"], [], 1)
	_check("and free", _a.current_move["id"] == "riko_storm_delivery" and _a.meter > 0)
	_run([], [], 60)
	_run([&"awaken"], [], 1)
	_check("the same button now does the third skill", _a.current_move["id"] == "riko_express_thunder")
	_run([], [], 140)
	_tap([&"awaken"], 2)
	_check("only once", _a.state == BaseFighter.State.IDLE and _a.is_awakened())
	_run([], [], _a.awakened_frames)
	_check("then it ends with an empty bar",
		not _a.is_awakened() and _a.meter == 0 and _a.speed_percent == 100 and _a.damage_percent == 100)
	_tap([&"skill_1"], 2)
	_check("so skills need meter again", _a.state == BaseFighter.State.IDLE)


## Every fighter awakens for 12 to 16 seconds and has stronger versions of both skills.
func _test_upgrades(id: String) -> void:
	_start(id, "riko", 200.0, 1000.0)
	var seconds: float = int(_a.stats["awakening"]["frames"]) / 60.0
	_check("%s stays awakened for %d seconds" % [id, seconds], seconds >= 12.0 and seconds <= 16.0)
	var normal: Array[Dictionary] = [_a.find_move("skill_1"), _a.find_move("skill_2")]
	_check("%s has no third skill yet" % id, not _a.can_use("skill_3"))
	_a._start_awakening()
	var upgraded: Array[Dictionary] = [_a.find_move("skill_1"), _a.find_move("skill_2")]
	_check("%s upgrades both skills" % id, normal[0]["id"] != upgraded[0]["id"]
		and normal[1]["id"] != upgraded[1]["id"] and _a.can_use("skill_3"))


## Damage of one button press on someone standing still.
func _damage(id: String, button: StringName, awakened: bool, distance: float) -> int:
	_start(id, "riko", 300.0, 300.0 + distance, FULL)
	if awakened:
		_a._start_awakening()
	_tap([button], 170)
	return 1000 - _b.health


func _test_shots() -> void:
	for id: String in GameSession.roster():
		var normal: int = _damage(id, &"skill_1", false, 400.0)
		var strong: int = _damage(id, &"skill_1", true, 400.0)
		print("      %s skill 1: %d, awakened %d" % [id, normal, strong])
		_check("%s's skill 1 hits from far away, harder when awakened" % id, normal > 0 and strong > normal)
	for id: String in ["riko", "tavi", "bram"]:
		var normal: int = _damage(id, &"skill_2", false, 130.0)
		var strong: int = _damage(id, &"skill_2", true, 130.0)
		print("      %s skill 2: %d, awakened %d" % [id, normal, strong])
		_check("%s's skill 2 rushes in, harder when awakened" % id, normal > 0 and strong > normal)
	_start("bram", "riko", 300.0, 420.0, FULL)
	_tap([&"skill_1"], 90)
	_check("Boulder Toss flies over someone close", _b.health == 1000)
	_start("riko", "tavi", 300.0, 700.0, FULL)
	_tap([&"skill_1"], 42)
	_run([], [&"up"], 1)
	_run([], [], 60)
	_check("Volt Parcel can be jumped over", _b.health == 1000)
	_start("riko", "tavi", 800.0, 1200.0, FULL)
	_tap([&"skill_1"], 100, [&"right"])
	_check("holding away blocks it, with 10% chip", _b.health == 990 and _b.hits_taken == 0)


func _test_clash() -> void:
	_start("riko", "riko", 300.0, 900.0, 100)
	_b.meter = 100
	_run([&"skill_1"], [&"skill_1"], 1)
	_run([], [], 80)
	_check("two shots destroy each other", _arena.combat.projectiles.is_empty()
		and _a.health == 1000 and _b.health == 1000)
	_check("and both can shoot again", not _a.projectile_active and not _b.projectile_active)


func _test_volley() -> void:
	_start("riko", "tavi", 200.0, 1100.0)
	_a._start_awakening()
	_tap([&"skill_1"], 32)
	_check("Storm Delivery sends three shots", _arena.combat.projectiles.size() == 3)
	_start("bram", "riko", 200.0, 1100.0)
	_a._start_awakening()
	_tap([&"skill_1"], 36)
	var speeds: Dictionary = {}
	for boulder: Projectile in _arena.combat.projectiles:
		speeds[boulder._speed] = true
	_check("Avalanche throws three boulders to different places", speeds.size() == 3)


func _test_follow_up() -> void:
	_start("riko", "tavi", 400.0, 600.0)
	_a._start_awakening()
	_tap([&"skill_2"], 60)
	_check("Thunderline continues into Skyhook", _b.combo_hits >= 2 or _b.hits_taken >= 2)
	_start("riko", "tavi", 400.0, 600.0)
	_a._start_awakening()
	_run([&"skill_2"], [&"right"], 1)
	var went_on: bool = false
	for i: int in 60:
		_run([], [&"right"], 1)
		went_on = went_on or _a.current_move["id"] == "riko_skyhook"
	_check("but not if it is blocked", not went_on and _b.hits_taken == 0)


func _test_power_chord() -> void:
	_start("tavi", "riko", 300.0, 700.0)
	_a._start_awakening()
	_a.decoy = null
	_tap([&"skill_1"], 120)
	_check("Power Chord hits three times", _b.hits_taken == 3)


func _test_soul_wisps() -> void:
	_start("vesper", "riko", 300.0, 760.0)
	_a._start_awakening()
	_tap([&"skill_1"], 30)
	_run([], [&"up"], 2)
	_run([], [], 90)
	_check("Soul Wisps hunt someone who jumps", _b.hits_taken >= 1)


func _test_encore() -> void:
	_start("tavi", "riko", 500.0, 580.0)
	_check("no afterimage before awakening", not _a.has_decoy())
	_a._start_awakening()
	_run([], [], 2)
	_check("awakening leaves an afterimage", _a.has_decoy())
	_tap([&"punch"], 50)
	_check("it repeats her attack", _b.hits_taken == 2)
	_a.position.x = 200.0
	_b.position.x = 1000.0
	_run([], [], 80)
	_check("a new one comes back", _a.has_decoy())
	_run([], [], _a.awakened_frames + 2)
	_check("it leaves with the awakening", not _a.has_decoy())


func _test_living_stone() -> void:
	_start("bram", "riko")
	_run([&"punch"], [&"punch"], 1)
	_run([], [], 10)
	_check("normally a faster punch stops Bram", _a.hits_taken == 1 and _b.hits_taken == 0)
	_start("bram", "riko")
	_a._start_awakening()
	_run([&"punch"], [&"punch"], 1)
	_run([], [], 16)
	_check("awakened, he goes through it", _b.hits_taken == 1)


func _test_lantern() -> void:
	_start("vesper", "riko", 500.0, 900.0, 200)
	_tap([&"skill_2"], 30)
	_check("skill 2 plants a lantern for one part", _a.has_lantern() and _a.lantern.lit and _a.meter == 100)
	_tap([&"skill_2"], 30)
	_check("it needs a moment first", _a.lantern.lit)
	_b.position.x = _a.lantern.position.x + 70.0
	_a.position.x = 200.0
	_a.meter = 0
	_tap([&"skill_2"], 40)
	_check("the burst is free and does 110", _b.health == 890 and not _a.lantern.lit)
	_a.meter = 0
	_b.position.x = 900.0
	_run([], [], 30)
	_tap([&"skill_2"], 30)
	_check("lighting it again is not", not _a.lantern.lit)
	_a.meter = 100
	_tap([&"skill_2"], 30)
	_check("with one part it lights up", _a.lantern.lit and _a.meter == 0)
	_b.position.x = _a.lantern.position.x + 70.0
	_run([], [&"punch"], 1)
	_run([], [], 8)
	_check("attacks break it", not _a.has_lantern())
	_start("vesper", "riko", 300.0, 480.0)
	_a._start_awakening()
	_tap([&"skill_2"], 60)
	_tap([&"skill_2"], 30)
	_check("awakened, the burst is larger and stronger", _b.health <= 1000 - 140)
	_run([], [], 40)
	_check("and the lantern relights itself", _a.lantern.lit)
	_arena.combat.reset()
	_check("a new round removes it", not _a.has_lantern())


func _test_third_skills() -> void:
	for id: String in GameSession.roster():
		_start(id, "riko", 300.0, 520.0)
		_a._start_awakening()
		_tap([&"awaken"], 120)
		_check("%s's third skill hits hard" % id, _b.health <= 690)
