extends SceneTree
## Shared poses and helpers for the character art generators in this folder.
## Each character script adds its own design, attacks and effects.
##
## Sizes are in sprite pixels. The game shows them at 2x, so 75 here is 150 on screen.
## Poses face right. The origin is between the feet and up is negative.

const CELL: Vector2i = Vector2i(160, 136)
const FEET: Vector2 = Vector2(66, 126)
const COLUMNS: int = 12

const TORSO: float = 20.0
const ARM: float = 11.0
const THIGH: float = 17.0
const SHIN: float = 15.0

## The character's standing pose. Set it before drawing anything.
var idle: Dictionary = {}

var _frames: Array[Image] = []
var _data: Dictionary = {}


## Each character draws itself here.
func _draw_character(_rig: SpriteRig, _pose_data: Dictionary) -> void:
	pass


## A copy of a pose with some parts changed.
func _pose(base: Dictionary, changes: Dictionary) -> Dictionary:
	var result: Dictionary = base.duplicate()
	result.merge(changes, true)
	return result


func _mix(a: Dictionary, b: Dictionary, t: float) -> Dictionary:
	var result: Dictionary = {}
	for key: String in a:
		result[key] = lerp(a[key], b[key], t)
	return result


func _add(pose: Dictionary, effects: Callable = Callable()) -> void:
	var rig: SpriteRig = SpriteRig.new(CELL, FEET)
	_draw_character(rig, pose)
	if effects.is_valid():
		effects.call(rig)
	_frames.append(rig.image)


## Records an animation made of every frame added since `start`.
func _record(id: String, start: int, ticks: int) -> void:
	_data[id] = {"start": start, "count": _frames.size() - start, "ticks": ticks}


## Tweens through key poses. Each key is [pose, frames until the next key].
func _tween(id: String, keys: Array, ticks: int) -> void:
	var start: int = _frames.size()
	for i: int in keys.size():
		var next: Dictionary = keys[mini(i + 1, keys.size() - 1)][0]
		for step: int in int(keys[i][1]):
			_add(_mix(keys[i][0], next, float(step) / int(keys[i][1])))
	_record(id, start, ticks)


## 3 startup, 2 active and 4 recovery drawings. The game stretches them over
## the timing in moves.json, so changing frame data needs no new art.
func _attack(id: String, base: Dictionary, windup: Dictionary, hit: Dictionary,
		effects: Callable = Callable(), hit_end: Dictionary = {}) -> void:
	var start: int = _frames.size()
	var last: Dictionary = hit if hit_end.is_empty() else hit_end
	_add(_mix(base, windup, 0.6))
	_add(windup)
	_add(_mix(windup, hit, 0.45))
	for i: int in 2:
		_add(hit if i == 0 else last, effects.bind(i) if effects.is_valid() else Callable())
	for t: float in [0.15, 0.45, 0.75, 0.92]:
		_add(_mix(last, base, t))
	_data[id] = {"start": start, "startup": 3, "active": 2, "recovery": 4}


func _draw_leg(rig: SpriteRig, hip: Vector2, target: Vector2, toe: float, cloth: Array,
		boot: Array) -> void:
	var foot: Vector2 = SpriteRig.reach(hip, target, THIGH + SHIN)
	var knee: Vector2 = SpriteRig.joint(hip, foot, THIGH, SHIN, 1.0)
	# A kneeling knee rests on the floor instead of sinking into it.
	knee.y = minf(knee.y, -5.0)
	var toes: Vector2 = foot + Vector2.RIGHT.rotated(deg_to_rad(toe)) * 6.0
	rig.shape([[hip, knee, 5.2, 4.2], [knee, knee.lerp(foot, 0.6), 4.2, 3.4]], cloth)
	rig.shape([[knee.lerp(foot, 0.5), foot, 4.0, 3.2], [foot, toes, 3.0, 2.3]], boot)


func _draw_arm(rig: SpriteRig, shoulder: Vector2, target: Vector2, sleeve: Array,
		wraps: Array) -> void:
	var hand: Vector2 = SpriteRig.reach(shoulder, target, ARM * 2.0)
	var elbow: Vector2 = SpriteRig.joint(shoulder, hand, ARM, ARM, -1.0)
	elbow.y = minf(elbow.y, -4.0)
	rig.shape([[shoulder, elbow, 4.0, 3.3], [elbow, elbow.lerp(hand, 0.35), 3.4, 3.4]], sleeve)
	rig.shape([[elbow.lerp(hand, 0.5), hand, 2.5, 2.8], [hand, hand, 3.5, 3.5]], wraps)


func _crouch() -> Dictionary:
	return _pose(idle, {
		"hip": Vector2(-1, -14), "lean": 20.0, "head": -10.0, "tail": 60.0,
		"near_hand": Vector2(15, -31), "far_hand": Vector2(22, -28),
		"near_foot": Vector2(-11, -4), "near_toe": 0.0, "far_foot": Vector2(12, -4),
	})


func _air() -> Dictionary:
	return _pose(idle, {
		"hip": Vector2(0, -36), "lean": 10.0, "tail": 50.0,
		"near_hand": Vector2(12, -50), "far_hand": Vector2(20, -50),
		"near_foot": Vector2(-7, -15), "near_toe": 40.0,
		"far_foot": Vector2(8, -18), "far_toe": 20.0,
	})


func _lying() -> Dictionary:
	return _pose(idle, {
		"hip": Vector2(6, -7), "lean": -88.0, "tail": 60.0,
		"near_hand": Vector2(-4, -4), "far_hand": Vector2(-30, -5),
		"near_foot": Vector2(36, -5), "near_toe": -70.0,
		"far_foot": Vector2(32, -5), "far_toe": -55.0,
	})


func _movement() -> void:
	var start: int = _frames.size()
	for i: int in 8:
		var wave: float = sin(TAU * i / 8.0)
		var late: float = sin(TAU * i / 8.0 - 0.9)
		_add(_pose(idle, {
			"hip": idle["hip"] + Vector2(0, 0.4 + wave * 0.9), "tail": 28.0 + late * 11.0,
			"near_hand": idle["near_hand"] + Vector2(0, late * 1.2),
			"far_hand": idle["far_hand"] + Vector2(0, late * 1.4),
		}))
	_record("idle", start, 6)
	for backward: bool in [false, true]:
		start = _frames.size()
		for i: int in 8:
			var phase: float = TAU * i / 8.0 * (-1.0 if backward else 1.0)
			_add(_pose(idle, {
				"hip": Vector2(0, -30.5 - absf(sin(phase)) * 1.2),
				"lean": 0.0 if backward else 10.0,
				"tail": (8.0 if backward else 42.0) + sin(phase) * 8.0,
				"near_foot": Vector2(-9 - cos(phase) * 8, -4 - maxf(0, sin(phase)) * 6),
				"near_toe": maxf(0, sin(phase)) * 25.0,
				"far_foot": Vector2(10 + cos(phase) * 8, -4 - maxf(0, -sin(phase)) * 6),
				"far_toe": maxf(0, -sin(phase)) * 25.0,
				"near_hand": idle["near_hand"] + Vector2(sin(phase) * 2, 0),
				"far_hand": idle["far_hand"] - Vector2(sin(phase) * 2, 0),
			}))
		_record("walk_back" if backward else "walk", start, 5)
	_tween("crouch", [[_mix(idle, _crouch(), 0.5), 2], [_crouch(), 1]], 2)
	var rise: Dictionary = _pose(_air(), {
		"near_foot": Vector2(-9, -6), "far_foot": Vector2(6, -12), "tail": 5.0,
		"near_hand": Vector2(8, -40), "far_hand": Vector2(16, -44)})
	var tuck: Dictionary = _pose(_air(), {
		"near_foot": Vector2(-4, -20), "far_foot": Vector2(9, -23), "tail": 70.0})
	var fall: Dictionary = _pose(_air(), {
		"near_foot": Vector2(-8, -7), "far_foot": Vector2(8, -10), "lean": 4.0, "tail": 140.0,
		"near_hand": Vector2(-12, -58), "far_hand": Vector2(21, -58)})
	_tween("jump", [[rise, 3], [tuck, 3], [fall, 1]], 1)
	var dash: Dictionary = _pose(idle, {
		"hip": Vector2(4, -27), "lean": 34.0, "head": -18.0, "tail": 82.0,
		"near_hand": Vector2(-6, -30), "far_hand": Vector2(26, -36),
		"near_foot": Vector2(-22, -9), "near_toe": 45.0, "far_foot": Vector2(16, -5)})
	_tween("dash", [[_mix(idle, dash, 0.6), 1], [dash, 3], [_mix(dash, idle, 0.6), 1]], 1)
	var hop: Dictionary = _pose(idle, {
		"hip": Vector2(-5, -33), "lean": -16.0, "head": 10.0, "tail": -35.0,
		"near_foot": Vector2(-14, -10), "near_toe": 25.0,
		"far_foot": Vector2(13, -13), "far_toe": -20.0})
	_tween("backdash", [[_mix(idle, hop, 0.6), 1], [hop, 3], [_mix(hop, idle, 0.6), 1]], 1)


func _reactions() -> void:
	var guard: Dictionary = _pose(idle, {
		"hip": Vector2(-2, -29), "lean": -2.0, "head": 8.0,
		"near_hand": Vector2(13, -58), "far_hand": Vector2(15, -51)})
	_tween("block", [[_mix(idle, guard, 0.6), 1], [guard, 1]], 2)
	var guard_hit: Dictionary = _pose(guard, {"hip": Vector2(-6, -28), "lean": -12.0, "tail": -10.0})
	_tween("blockstun", [[guard_hit, 3], [guard, 1]], 4)
	var low: Dictionary = _pose(_crouch(), {
		"lean": 8.0, "near_hand": Vector2(13, -41), "far_hand": Vector2(16, -33)})
	_tween("block_crouch", [[_mix(_crouch(), low, 0.6), 1], [low, 1]], 2)
	_tween("blockstun_crouch", [[_pose(low, {"hip": Vector2(-5, -14), "lean": -4.0}), 3], [low, 1]], 4)
	var hurt: Dictionary = _pose(idle, {
		"hip": Vector2(-3, -29), "lean": -24.0, "head": -22.0, "tail": -20.0,
		"near_hand": Vector2(-2, -34), "far_hand": Vector2(12, -38)})
	_tween("hit", [[hurt, 4], [_mix(hurt, idle, 0.8), 1]], 4)
	var up: Dictionary = _pose(idle, {
		"hip": Vector2(2, -36), "lean": -48.0, "head": -20.0, "tail": 10.0,
		"near_hand": Vector2(4, -62), "far_hand": Vector2(12, -60),
		"near_foot": Vector2(24, -22), "near_toe": -20.0,
		"far_foot": Vector2(28, -32), "far_toe": -30.0})
	var down: Dictionary = _pose(up, {
		"hip": Vector2(2, -22), "lean": -78.0, "tail": 130.0,
		"near_hand": Vector2(-14, -42), "far_hand": Vector2(-24, -38),
		"near_foot": Vector2(28, -30), "far_foot": Vector2(24, -40)})
	_tween("hit_air", [[up, 4], [down, 1]], 1)
	var bounce: Dictionary = _pose(_lying(), {
		"hip": Vector2(6, -12), "near_foot": Vector2(32, -18), "far_foot": Vector2(28, -22)})
	_tween("knockdown", [[bounce, 3], [_lying(), 1]], 3)
	var sit: Dictionary = _pose(idle, {
		"hip": Vector2(0, -9), "lean": -26.0, "tail": 70.0,
		"near_hand": Vector2(-15, -5), "far_hand": Vector2(10, -24),
		"near_foot": Vector2(16, -4), "far_foot": Vector2(20, -4)})
	_tween("getup", [[_lying(), 2], [sit, 2], [_crouch(), 2], [idle, 1]], 1)


func _save_sheet(id: String, effects: Dictionary) -> void:
	var rows: int = ceili(float(_frames.size()) / COLUMNS)
	var sheet: Image = Image.create(CELL.x * COLUMNS, CELL.y * rows, false, Image.FORMAT_RGBA8)
	for i: int in _frames.size():
		var at: Vector2i = Vector2i(i % COLUMNS, i / COLUMNS) * CELL
		sheet.blit_rect(_frames[i], Rect2i(Vector2i.ZERO, CELL), at)
	sheet.save_png("res://characters/%s/sprites/%s.png" % [id, id])
	var file: FileAccess = FileAccess.open("res://characters/%s/animations.json" % id, FileAccess.WRITE)
	file.store_string(JSON.stringify({
		"sheet": "sprites/%s.png" % id, "cell": [CELL.x, CELL.y], "origin": [FEET.x, FEET.y],
		"columns": COLUMNS, "scale": 2, "animations": _data,
		"effects": effects,
	}, "  ", false) + "\n")
	print("Saved %d frames" % _frames.size())
