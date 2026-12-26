extends Node
## Checks that sprites cover every move and state. Run with:
## godot --headless --path . res://tests/art_test.tscn

const ARENA: PackedScene = preload("res://stages/training_ground/training_ground.tscn")
const ALL: Array[StringName] = [
	&"up", &"down", &"left", &"right", &"punch", &"kick", &"skill_1", &"skill_2",
	&"awaken", &"dodge",
]

var _failures: int = 0


func _ready() -> void:
	var arena: Node2D = ARENA.instantiate()
	add_child(arena)
	arena.set_physics_process(false)
	for fighter: BaseFighter in arena.fighters:
		print("      %s" % fighter.stats["display_name"])
		_check("has art", fighter.art != null)
		_test_moves(fighter)
		_test_frames(fighter)
		_test_states(arena, fighter)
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


func _test_frames(fighter: BaseFighter) -> void:
	var images: Dictionary = {}
	var empty: int = 0
	var clipped: int = 0
	var smooth: bool = true
	for i: int in fighter.art.cells.size():
		var cell: Dictionary = fighter.art.cells[i]
		var texture: Texture2D = cell["texture"]
		if not images.has(texture):
			images[texture] = texture.get_image()
			smooth = smooth and images[texture].has_mipmaps()
		var region: Rect2i = Rect2i(cell["region"])
		var used: Rect2i = images[texture].get_region(region).get_used_rect()
		if used.size == Vector2i.ZERO:
			empty += 1
		elif used.position.x == 0 or used.position.y == 0 or used.end.x == region.size.x or used.end.y == region.size.y:
			clipped += 1
			print("      cell %d touches its edge: %s" % [i, used])
	_check("all %d drawings exist" % fighter.art.cells.size(), empty == 0)
	_check("no drawing is cut off", clipped == 0)
	_check("art is imported for smooth scaling", smooth)


## Random play must reach every state and never ask for a missing frame.
func _test_states(arena: Node2D, fighter: BaseFighter) -> void:
	var total: int = fighter.art.cells.size()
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
		# Random players drift into opposite corners.
		if i % 40 == 0:
			arena.fighters[1].position.x = clampf(arena.fighters[0].position.x + 100.0, 100.0, 1200.0)
		if i % 300 == 299:
			fighter.health = 1
		for frame: int in 3:
			arena.tick()
			seen[fighter.state] = true
			var index: int = fighter.art.frame_index(fighter)
			valid = valid and index >= 0 and index < total
	for state: int in BaseFighter.State.size():
		if not seen.has(state):
			print("      never: ", BaseFighter.State.keys()[state])
	_check("all %d states were played" % BaseFighter.State.size(), seen.size() == BaseFighter.State.size())
	_check("every state has a valid drawing", valid)
