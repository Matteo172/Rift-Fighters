extends Node
## Phase 4 checks. Run with:
## godot --headless --path . res://tests/phase4_test.tscn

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
	_test_dust_devil()
	_test_projectile_clash()
	_test_updraft()
	_test_special_selection()
	_test_special_combos()
	_test_overdrive()
	_test_no_infinites()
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


func _test_dust_devil() -> void:
	_start(300.0, 700.0)
	_run([&"left", &"special"], [], 1)
	_run([], [], 14)
	_check("Volt Parcel leaves on frame 14", _arena.combat.projectiles.size() == 1)
	_run([], [], 26)
	_run([&"left", &"special"], [], 1)
	_check("only one projectile at a time", _a.state != BaseFighter.State.ATTACK)
	_run([], [], 60)
	_check("it hits from far away for 80", _b.health == 920)
	_check("it disappears after hitting",
		_arena.combat.projectiles.is_empty() and not _a.projectile_active)
	_start(300.0, 700.0)
	_tap([&"left", &"special"], 100, [&"block"])
	_check("blocked, it only chips 10%", _b.health == 992)
	_start(300.0, 700.0)
	_tap([&"left", &"special"], 42)
	_run([], [&"up"], 1)
	_run([], [], 60)
	_check("it can be jumped over", _b.health == 1000)
	_start(1000.0, 1250.0)
	_b.position.x = 500.0
	_run([], [], 2)
	_tap([&"right", &"special"], 100)
	_check("it works facing left", _b.health == 920)


func _test_projectile_clash() -> void:
	_start(300.0, 900.0)
	var move: Dictionary = _a._find_move_by_id("riko_volt_parcel")
	_a.projectile_fired.emit(_a, move, 100)
	_b.projectile_fired.emit(_b, move, 100)
	_run([], [], 60)
	_check("two projectiles destroy each other", _arena.combat.projectiles.is_empty()
		and _a.health == 1000 and _b.health == 1000)


func _test_updraft() -> void:
	_start(600.0, 780.0)
	_run([], [&"up", &"left"], 1)
	_run([], [], 23)
	_run([], [&"heavy"], 1)
	_run([], [], 2)
	_tap([&"down", &"special"], 60)
	_check("Skyhook beats a jump-in", _a.hits_taken == 0 and _b.hits_taken == 1)
	_start()
	_tap([&"down", &"special"], 30, [&"block"])
	_check("a blocked Skyhook can be punished",
		_a.state == BaseFighter.State.ATTACK and _b.state == BaseFighter.State.BLOCK)


func _started_move(before: Array[Array], buttons: Array[StringName]) -> String:
	_start(300.0, 900.0)
	for step: Array in before:
		var held: Array[StringName] = []
		held.assign(step)
		_run(held, [], 2)
	_run(buttons, [], 1)
	return _a.current_move.get("id", "") + " %d" % _a.move_percent


func _test_special_selection() -> void:
	var qcf: Array[Array] = [[&"down"], [&"down", &"right"], [&"right"]]
	var qcb: Array[Array] = [[&"down"], [&"down", &"left"], [&"left"]]
	_check("neutral special is Stormline Rush", _started_move([], [&"special"]) == "riko_special 100")
	_check("QCF special is Stormline Rush +10%",
		_started_move(qcf, [&"right", &"special"]) == "riko_special 110")
	_check("QCB special is Volt Parcel +10%",
		_started_move(qcb, [&"left", &"special"]) == "riko_volt_parcel 110")
	_check("QCB still works after letting go",
		_started_move(qcb, [&"special"]) == "riko_volt_parcel 110")
	_check("down special is Skyhook",
		_started_move([], [&"down", &"special"]) == "riko_skyhook 100")
	_start(300.0, 900.0)
	_run([], [&"down", &"special"], 1)
	_check("Tavi has her own down special", _b.current_move["id"] == "tavi_bass_drop")


func _test_special_combos() -> void:
	_start()
	_a.meter = 95
	_tap([&"light"], 5)
	_tap([&"down", &"special"], 14)
	_check("light cancels into Skyhook", _b.combo_hits == 2 and _b.airborne)
	_tap([&"ultimate"], 60)
	_check("Skyhook cancels into the ultimate", _b.combo_hits == 3)


func _test_overdrive() -> void:
	_start(300.0, 900.0)
	_tap([&"block", &"special"], 17)
	_check("Overdrive has 18 startup frames", _a.speed_percent == 100)
	_run([], [], 8)
	_check("Overdrive is on", _a.speed_percent == 130 and _a.damage_percent == 120)
	var x: float = _a.position.x
	_run([&"right"], [], 10)
	_check("walking is 30% faster", is_equal_approx(_a.position.x - x, 52.0))
	_b.position.x = _a.position.x + 100.0
	_tap([&"light"], 20)
	_check("hits do 20% more damage", _b.health == 1000 - 48)
	_run([], [], 360)
	print("      health left after a full Overdrive: %d" % _a.health)
	_check("it ends by itself", _a.speed_percent == 100 and _a.damage_percent == 100)
	_check("it drains 180 health", _a.health == 820)
	_start(300.0, 900.0)
	_tap([&"block", &"special"], 30)
	_tap([&"block", &"special"], 1)
	_check("using it again ends it early", _a.speed_percent == 100)
	_start(300.0, 900.0)
	_a.health = 20
	_tap([&"block", &"special"], 200)
	_check("the drain cannot K.O.", _a.health == 1 and _a.speed_percent == 130)
	_start()
	_tap([&"block", &"special"], 5, [&"light"])
	_run([], [], 30)
	_check("being hit during startup stops it", _a.hits_taken == 1 and _a.speed_percent == 100)


## Mashes Riko's full moveset at a cornered dummy, with Overdrive always on.
func _test_no_infinites() -> void:
	_start(1150.0, 1250.0)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 23
	var longest: int = 0
	for i: int in 12000:
		var p1: Array[StringName] = [ALL[4 + rng.randi() % 3]]
		if rng.randi() % 2 == 0:
			p1.append(ALL[rng.randi() % 4])
		_run(p1, [], 1)
		_run([&"right"], [], 1 + rng.randi() % 4)
		_a.meter = 100 if rng.randi() % 50 == 0 else _a.meter
		_a.speed_percent = 130
		_b.health = 1000
		longest = maxi(longest, _b.combo_hits)
	print("      longest random combo: %d hits" % longest)
	_check("no endless combos with the full moveset", longest >= 3 and longest <= 12)
