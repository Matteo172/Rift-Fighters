extends Node
## Match rules, camera and stage checks. Run with:
## godot --headless --path . res://tests/match_test.tscn

const MATCH: PackedScene = preload("res://stages/match/match.tscn")
const ALL: Array[StringName] = [
	&"up", &"down", &"left", &"right", &"punch", &"kick", &"skill_1", &"skill_2",
	&"awaken", &"dodge",
]

var _match: Node2D
var _rules: MatchManager
var _a: BaseFighter
var _b: BaseFighter
var _failures: int = 0


func _ready() -> void:
	_test_intro_lock()
	_test_timer()
	_test_ko_and_next_round()
	_test_time_out()
	_test_double_ko()
	_test_match_end()
	_test_result_is_final()
	_test_stage_and_camera()
	_test_full_match()
	InputManager.reset()
	print("RESULT: %s (%d failed)" % ["PASS" if _failures == 0 else "FAIL", _failures])
	get_tree().quit(mini(_failures, 1))


func _check(label: String, ok: bool) -> void:
	print(("ok    " if ok else "FAIL  ") + label)
	if not ok:
		_failures += 1


func _start(skip_intro: bool = true) -> void:
	if _match:
		_match.free()
	InputManager.reset()
	_match = MATCH.instantiate()
	add_child(_match)
	_match.set_physics_process(false)
	_rules = _match.rules
	_a = _match.fighters[0]
	_b = _match.fighters[1]
	if skip_intro:
		_to_fight()


func _run(p1: Array[StringName], p2: Array[StringName], frames: int) -> void:
	InputManager.set_scripted(0, p1)
	InputManager.set_scripted(1, p2)
	for i: int in frames:
		_match.tick()


func _to_fight() -> void:
	for i: int in 1000:
		if _rules.phase == MatchManager.Phase.FIGHT:
			return
		_run([], [], 1)


## Puts P2 next to P1 with almost no health and lands a jab.
func _knock_out(loser: int = 1) -> void:
	var fighters: Array[BaseFighter] = [_a, _b]
	_b.position.x = _a.position.x + 100.0
	fighters[loser].health = 1
	var jab: Array[StringName] = [&"punch"]
	var nothing: Array[StringName] = []
	if loser == 1:
		_run(jab, nothing, 1)
	else:
		_run(nothing, jab, 1)
	_run([], [], 12)


func _test_intro_lock() -> void:
	_start(false)
	_check("starts with ROUND 1", _rules.announcement() == "ROUND 1")
	_run([&"right", &"punch"], [&"kick"], MatchManager.INTRO_FRAMES - 1)
	_check("nobody can move during the intro",
		_a.position.x == 1400.0 and _a.state == BaseFighter.State.IDLE)
	_run([&"punch"], [], 2)
	_check("FIGHT! starts the round",
		_rules.phase == MatchManager.Phase.FIGHT and _rules.announcement() == "FIGHT!")
	_check("a button held since the intro does not attack", _a.state == BaseFighter.State.IDLE)
	_run([], [], 1)
	_run([&"punch"], [], 1)
	_check("a new press works", _a.state == BaseFighter.State.ATTACK)


func _test_timer() -> void:
	_start()
	_check("timer starts at 99", _rules.seconds_left() == 99)
	_run([], [], 60)
	_check("one second is 60 frames", _rules.time_left == 98 * 60)
	_a.meter = 300
	_run([&"awaken"], [], 1)
	var before: int = _rules.time_left
	_run([], [], 30)
	_check("the timer stops during an awakening freeze", _rules.time_left == before)


func _test_ko_and_next_round() -> void:
	_start()
	_a.meter = 60
	_knock_out()
	_check("a K.O. wins the round", _rules.wins == [1, 0] and _rules.announcement() == "K.O.")
	var meter: int = _a.meter
	_run([], [], 100)
	_check("the winner is named and poses",
		_rules.announcement() == "RIKO VANE TAKES IT" and _a.pose == "victory")
	_check("the loser is down", _b.state == BaseFighter.State.KO)
	_to_fight()
	_check("round 2 resets health, timer and places", _rules.round_number == 2
		and _b.health == 1000 and _rules.seconds_left() == 99 and _a.position.x == 1400.0)
	_check("half the meter carries over", _a.meter == meter / 2)
	_a._start_awakening()
	_knock_out()
	_check("an awakening ends with the round", _rules.round_number == 2)
	_match._on_round_reset(50)
	_check("and leaves the bar empty", not _a.is_awakened() and _a.meter == 0 and _a.speed_percent == 100)


func _test_time_out() -> void:
	_start()
	_a.health = 500
	_b.health = 501
	_rules.time_left = 3
	_run([], [], 3)
	_check("time out: more health wins", _rules.wins == [0, 1] and _rules.announcement() == "TIME")
	_to_fight()
	_rules.time_left = 3
	_run([], [], 3)
	_check("time out: equal health gives both a round", _rules.wins == [1, 2])
	_check("that can end the match", _rules.is_match_over() and _rules.match_winner() == 1)


func _test_double_ko() -> void:
	_start()
	_b.position.x = _a.position.x + 100.0
	_a.health = 1
	_b.health = 1
	_run([&"punch"], [&"punch"], 1)
	_run([], [], 8)
	_check("double K.O. gives both a round",
		_rules.wins == [1, 1] and _rules.announcement() == "DOUBLE K.O.")
	_run([], [], 215)
	_check("at 1-1 it is the final round", _rules.announcement() == "FINAL ROUND")


func _test_match_end() -> void:
	_start()
	_knock_out(0)
	_to_fight()
	_knock_out(0)
	_run([&"punch"], [], 1)
	_run([], [], 215)
	_check("two rounds win the match", _rules.phase == MatchManager.Phase.MATCH_END
		and _rules.announcement() == "TAVI CROSS WINS!")
	_run([&"punch"], [], 1)
	_check("mashing does not skip the result", _rules.phase == MatchManager.Phase.MATCH_END)
	_check("no results screen yet", _match.next_scene == "")
	_run([], [], 60)
	_run([&"punch"], [], 1)
	_check("punch moves on to the results", _match.next_scene == GameSession.RESULTS)
	_check("the result is saved", GameSession.winner == 1 and GameSession.wins == [0, 2])


func _test_result_is_final() -> void:
	_start()
	_b.position.x = _a.position.x + 400.0
	_a.meter = 100
	_run([&"skill_1"], [], 1)
	_run([], [], 20)
	_rules.time_left = 1
	_run([], [], 120)
	_check("nothing can hit after the round is over",
		_b.health == 1000 and _match.combat.projectiles.is_empty())


func _on_screen(fighter: BaseFighter) -> bool:
	var view: Rect2 = _match.camera.view_rect()
	return (fighter.position.x - 30.0 >= view.position.x - 0.01
		and fighter.position.x + 30.0 <= view.end.x + 0.01)


func _test_stage_and_camera() -> void:
	_start()
	_run([&"left"], [&"right"], 400)
	_check("fighters cannot leave the shared screen",
		is_equal_approx(_b.position.x - _a.position.x, 1480.0) and _on_screen(_a) and _on_screen(_b))
	_check("camera zooms out when they are far apart",
		is_equal_approx(_match.camera.zoom.x, CameraController.MIN_ZOOM))
	_run([&"left"], [&"left"], 900)
	_check("the left wall holds", _a.position.x == 30.0)
	_check("camera stops at the stage edge", _match.camera.view_rect().position.x >= -0.01)
	_run([&"right"], [&"right"], 1000)
	_check("the right wall holds", _b.position.x == 3170.0)
	_check("camera stops at the other edge", _match.camera.view_rect().end.x <= 3200.01)


## Two random players fight whole matches. The camera must never lose them.
func _test_full_match() -> void:
	var first: String = _play_match()
	_check("a random match plays to the end", _rules.phase == MatchManager.Phase.MATCH_END)
	_check("both fighters stayed on screen", first.ends_with("true"))
	_check("the same inputs give the same match", first == _play_match())


func _play_match() -> String:
	_start(false)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 17
	var visible_always: bool = true
	var history: Array[String] = []
	for i: int in 12000:
		if _rules.phase == MatchManager.Phase.MATCH_END:
			break
		var p1: Array[StringName] = [ALL[rng.randi() % 10], ALL[rng.randi() % 10]]
		var p2: Array[StringName] = [ALL[rng.randi() % 10], ALL[rng.randi() % 10]]
		_run(p1, p2, 4)
		visible_always = visible_always and _on_screen(_a) and _on_screen(_b)
		history.append("%s%s%d%d" % [_a.position, _b.position, _a.health, _b.health])
	print("      match: %s in %d rounds" % [_rules.wins, _rules.round_number])
	return "%d %s %s" % [hash(history), _rules.wins, visible_always]
