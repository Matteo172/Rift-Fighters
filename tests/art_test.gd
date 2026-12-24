extends Node
## Checks that sprites cover every move and state. Run with:
## godot --headless --path . res://tests/art_test.tscn

const ARENA: PackedScene = preload("res://stages/training_ground/training_ground.tscn")
const ALL: Array[StringName] = [
	&"up", &"down", &"left", &"right", &"light", &"heavy", &"special", &"block",
	&"ultimate", &"dash",
]

var _failures: int = 0


func _ready() -> void:
	var arena: Node2D = ARENA.instantiate()
	add_child(arena)
	arena.set_physics_process(false)
	for fighter: BaseFighter in arena.fighters:
		print("      %s" % fighter.stats["display_name"])
		var id: String = fighter.stats["id"]
		var texture: Texture2D = load("res://characters/%s/sprites/%s.png" % [id, id])
		var sheet: Image = texture.get_image()
		_check("has art", fighter.art != null)
		_test_moves(fighter)
		_test_frames(fighter, sheet)
		_test_states(arena, fighter, sheet)
	InputManager.reset()
	print("RESULT: %s (%d failed)" % ["PASS" if _failures == 0 else "FAIL", _failures])
	get_tree().quit(mini(_failures, 1))


func _check(label: String, ok: bool) -> void:
	print(("ok    " if ok else "FAIL  ") + label)
	if not ok:
		_failures += 1


func _test_moves(fighter: BaseFighter) -> void:
	var all_animated: bool = true
	var in_phase: bool = true
	for move: Dictionary in fighter.moves:
		if not fighter.art.animations.has(move["id"]):
			all_animated = false
			continue
		var entry: Dictionary = fighter.art.animations[move["id"]]
		var first_active: int = int(entry["start"]) + int(entry["startup"])
		var startup: int = int(move["startup"])
		in_phase = in_phase and fighter.art.attack_index(move, startup) == first_active
		in_phase = in_phase and fighter.art.attack_index(move, startup - 1) == first_active - 1
	_check("every move is animated", all_animated)
	_check("the hit drawing appears exactly on the first active frame", in_phase)


func _test_frames(fighter: BaseFighter, sheet: Image) -> void:
	var cell: Vector2i = Vector2i(fighter.art.cell)
	var last: int = 0
	for id: String in fighter.art.animations:
		var entry: Dictionary = fighter.art.animations[id]
		var count: int = int(entry.get("count", 0))
		for phase: String in ["startup", "active", "recovery"]:
			count += int(entry.get(phase, 0))
		last = maxi(last, int(entry["start"]) + count)
	var empty: int = 0
	var clipped: int = 0
	for i: int in last:
		var at: Vector2i = Vector2i(i % fighter.art.columns, i / fighter.art.columns) * cell
		var used: Rect2i = sheet.get_region(Rect2i(at, cell)).get_used_rect()
		if used.size == Vector2i.ZERO:
			empty += 1
		elif used.position.x == 0 or used.position.y == 0 or used.end.x == cell.x or used.end.y == cell.y:
			clipped += 1
			print("      frame %d touches its cell edge: %s" % [i, used])
	_check("all %d frames are drawn" % last, empty == 0 and last >= 150)
	_check("no drawing is cut off by its cell", clipped == 0)


## Random play must reach every state and never ask for a missing frame.
func _test_states(arena: Node2D, fighter: BaseFighter, sheet: Image) -> void:
	var total: int = sheet.get_width() / int(fighter.art.cell.x) * sheet.get_height() / int(fighter.art.cell.y)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 5
	var seen: Dictionary = {}
	var valid: bool = true
	for i: int in 6000:
		for player: int in 2:
			var actions: Array[StringName] = [ALL[rng.randi() % 10]]
			if rng.randi() % 2 == 0:
				actions.append(ALL[rng.randi() % 10])
			InputManager.set_scripted(player, actions)
		if i % 300 == 299:
			fighter.health = 1
		for frame: int in 3:
			arena.tick()
			seen[fighter.state] = true
			var index: int = fighter.art.frame_index(fighter)
			valid = valid and index >= 0 and index < total
	_check("all %d states were played" % BaseFighter.State.size(), seen.size() == BaseFighter.State.size())
	_check("every state has a valid drawing", valid)
