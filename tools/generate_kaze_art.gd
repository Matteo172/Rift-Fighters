extends SceneTree
## Draws all of Kaze's sprites. Original character design, made for this project.
## Change poses or colors here, then run:
## godot --headless --path . --script res://tools/generate_kaze_art.gd
##
## Sizes are in sprite pixels. The game shows them at 2x, so 75 here is 150 on screen.
## Poses face right. The origin is between the feet and up is negative.

const OUT: String = "res://characters/kaze/sprites/"
const CELL: Vector2i = Vector2i(160, 136)
const FEET: Vector2 = Vector2(66, 126)
const COLUMNS: int = 12

const TORSO: float = 20.0
const ARM: float = 11.0
const THIGH: float = 17.0
const SHIN: float = 15.0

## Color ramps: shadow, base, highlight.
const COAT: Array = [Color("17525f"), Color("24808c"), Color("43adb0")]
const COAT_FAR: Array = [Color("113f4c"), Color("1a6070"), Color("24808c")]
const TROUSERS: Array = [Color("23263b"), Color("343a55"), Color("4b5474")]
const TROUSERS_FAR: Array = [Color("1b1d2f"), Color("282c43"), Color("343a55")]
const BOOTS: Array = [Color("b77a1c"), Color("f0b92e"), Color("ffe27a")]
const BOOTS_FAR: Array = [Color("8a5a18"), Color("c08f25"), Color("e3b23a")]
const SKIN: Array = [Color("8a5238"), Color("b87650"), Color("d99a6c")]
const WRAPS: Array = [Color("a9b3c4"), Color("dfe5ee"), Color("ffffff")]
const WRAPS_FAR: Array = [Color("828da3"), Color("b4bece"), Color("dfe5ee")]
const HAIR: Array = [Color("241a38"), Color("3a2a55"), Color("5b4580")]
const LENS: Array = [Color("e08a2a"), Color("ffc845"), Color("fff0a8")]
const WIND: Color = Color(0.80, 0.97, 1.0, 0.9)
const WIND_SOFT: Color = Color(0.55, 0.85, 0.92, 0.55)
const SPARK: Color = Color(1.0, 0.92, 0.45, 0.95)

## near = the limb closest to the viewer, far = the other one.
## Foot angles are in degrees: 0 is flat, positive points the toes down.
const IDLE: Dictionary = {
	"hip": Vector2(0, -31), "lean": 6.0, "head": 0.0, "tail": 25.0,
	"near_hand": Vector2(12, -49), "far_hand": Vector2(20, -46),
	"near_foot": Vector2(-11, -4), "near_toe": 0.0,
	"far_foot": Vector2(12, -4), "far_toe": 0.0,
}

var _frames: Array[Image] = []
var _data: Dictionary = {}


func _initialize() -> void:
	_movement()
	_reactions()
	_attacks()
	_specials()
	_save_sheet()
	_storm_effect()
	_dust_devil_effect()
	quit()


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
	_draw_kaze(rig, pose)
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


func _draw_kaze(rig: SpriteRig, pose: Dictionary) -> void:
	var up: Vector2 = Vector2.UP.rotated(deg_to_rad(pose["lean"]))
	var front: Vector2 = Vector2(-up.y, up.x)
	var hip: Vector2 = pose["hip"]
	var neck: Vector2 = hip + up * TORSO
	var near_shoulder: Vector2 = neck - front * 3.0 - up * 1.5
	var far_shoulder: Vector2 = neck + front * 4.0 - up * 1.5
	_draw_tails(rig, hip - front * 3.0 + up * 3.0, pose["tail"])
	_draw_arm(rig, far_shoulder, pose["far_hand"], COAT_FAR, WRAPS_FAR)
	_draw_leg(rig, hip + front * 2.0, pose["far_foot"], pose["far_toe"], TROUSERS_FAR, BOOTS_FAR)
	_draw_leg(rig, hip - front * 2.0, pose["near_foot"], pose["near_toe"], TROUSERS, BOOTS)
	# Hood bunched up behind the neck, then the coat.
	rig.shape([[neck - front * 6.0 + up * 1.0, neck + front * 1.0 + up * 2.0, 3.6, 3.0]], COAT_FAR)
	rig.shape([
		[hip + up * 1.0, neck - up * 4.0, 5.6, 6.6],
		[neck - front * 3.0 - up * 3.0, neck + front * 3.0 - up * 3.0, 4.0, 4.0],
		[hip - front * 3.0 - up * 2.0, hip + front * 3.5 - up * 2.0, 3.6, 3.2],
	], COAT)
	# Reflective stripe and zip.
	var chest: Vector2 = hip + up * 9.0
	for i: int in range(-5, 7):
		rig.dot(chest + front * i, BOOTS[1])
		rig.dot(chest + front * i - up, BOOTS[0])
	for i: int in range(1, 8):
		rig.dot(hip + front * 4.0 + up * i, COAT[0])
	_draw_head(rig, neck, up, pose["head"])
	_draw_arm(rig, near_shoulder, pose["near_hand"], COAT, WRAPS)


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


## Two coat tails that show the wind.
func _draw_tails(rig: SpriteRig, from: Vector2, angle: float) -> void:
	for i: int in 2:
		var first: Vector2 = Vector2.DOWN.rotated(deg_to_rad(angle + i * 16.0))
		var second: Vector2 = Vector2.DOWN.rotated(deg_to_rad(angle * 1.35 + i * 22.0))
		var middle: Vector2 = from + first * 9.0
		var tip: Vector2 = middle + second * 9.0
		rig.shape([[from, middle, 3.0, 2.8], [middle, tip, 2.8, 1.2]], COAT_FAR)
		rig.shape([[middle.lerp(tip, 0.7), tip, 1.6, 1.0]], BOOTS_FAR, false)


func _draw_head(rig: SpriteRig, neck: Vector2, body_up: Vector2, tilt: float) -> void:
	var up: Vector2 = body_up.rotated(deg_to_rad(tilt)).slerp(Vector2.UP, 0.25 if body_up.y < -0.3 else 0.0)
	var front: Vector2 = Vector2(-up.y, up.x)
	var center: Vector2 = neck + body_up * 3.0 + up * 6.5
	rig.shape([[neck, center, 2.8, 2.8]], SKIN)
	# Short hair, longer at the back, blown backwards.
	rig.shape([
		[center - front * 2.0 + up * 2.0, center - front * 7.5 + up * 4.5, 5.6, 1.6],
		[center - front * 3.0 - up * 1.0, center - front * 8.0 + up * 0.5, 4.6, 1.2],
	], HAIR)
	rig.shape([
		[center + up * 0.5, center + front * 0.8 - up * 1.0, 6.4, 5.8],
		[center + front * 1.5 - up * 4.0, center + front * 2.5 - up * 4.0, 2.8, 2.6],
	], SKIN)
	rig.shape([
		[center - front * 3.6 - up * 0.5, center - front * 2.0 + up * 4.0, 3.2, 3.8],
		[center - front * 1.0 + up * 5.0, center + front * 3.2 + up * 5.0, 2.8, 1.9],
	], HAIR, false)
	# Goggles pushed up on the forehead.
	for i: int in range(-6, 6):
		rig.dot(center + front * i + up * 2.6, SpriteRig.OUTLINE)
	rig.shape([[center + front * 3.6 + up * 3.0, center + front * 5.0 + up * 3.0, 1.7, 1.7]], LENS)
	# Ear, eye, brow and mouth.
	rig.dot(center - front * 1.6 - up * 0.6, SKIN[0])
	rig.dot(center - front * 1.6 - up * 1.6, SKIN[0])
	for i: int in 2:
		rig.dot(center + front * 4.0 - up * (0.2 + i), SpriteRig.OUTLINE)
	rig.dot(center + front * 3.0 - up * 0.2, WRAPS[1])
	rig.dot(center + front * 4.2 - up * 4.4, SKIN[0])
	rig.dot(center + front * 5.2 - up * 4.4, SKIN[0])


func _crouch() -> Dictionary:
	return _pose(IDLE, {
		"hip": Vector2(-1, -14), "lean": 20.0, "head": -10.0, "tail": 60.0,
		"near_hand": Vector2(15, -31), "far_hand": Vector2(22, -28),
		"near_foot": Vector2(-11, -4), "near_toe": 0.0, "far_foot": Vector2(12, -4),
	})


func _air() -> Dictionary:
	return _pose(IDLE, {
		"hip": Vector2(0, -36), "lean": 10.0, "tail": 50.0,
		"near_hand": Vector2(12, -50), "far_hand": Vector2(20, -50),
		"near_foot": Vector2(-7, -15), "near_toe": 40.0,
		"far_foot": Vector2(8, -18), "far_toe": 20.0,
	})


func _lying() -> Dictionary:
	return _pose(IDLE, {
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
		_add(_pose(IDLE, {
			"hip": Vector2(0, -30.6 + wave * 0.9), "tail": 28.0 + late * 11.0,
			"near_hand": Vector2(12, -49 + late * 1.2), "far_hand": Vector2(20, -46 + late * 1.4),
		}))
	_record("idle", start, 6)
	for backward: bool in [false, true]:
		start = _frames.size()
		for i: int in 8:
			var phase: float = TAU * i / 8.0 * (-1.0 if backward else 1.0)
			_add(_pose(IDLE, {
				"hip": Vector2(0, -30.5 - absf(sin(phase)) * 1.2),
				"lean": 0.0 if backward else 10.0,
				"tail": (8.0 if backward else 42.0) + sin(phase) * 8.0,
				"near_foot": Vector2(-9 - cos(phase) * 8, -4 - maxf(0, sin(phase)) * 6),
				"near_toe": maxf(0, sin(phase)) * 25.0,
				"far_foot": Vector2(10 + cos(phase) * 8, -4 - maxf(0, -sin(phase)) * 6),
				"far_toe": maxf(0, -sin(phase)) * 25.0,
				"near_hand": Vector2(12 + sin(phase) * 2, -49),
				"far_hand": Vector2(20 - sin(phase) * 2, -46),
			}))
		_record("walk_back" if backward else "walk", start, 5)
	_tween("crouch", [[_mix(IDLE, _crouch(), 0.5), 2], [_crouch(), 1]], 2)
	var rise: Dictionary = _pose(_air(), {
		"near_foot": Vector2(-9, -6), "far_foot": Vector2(6, -12), "tail": 5.0,
		"near_hand": Vector2(8, -40), "far_hand": Vector2(16, -44)})
	var tuck: Dictionary = _pose(_air(), {
		"near_foot": Vector2(-4, -20), "far_foot": Vector2(9, -23), "tail": 70.0})
	var fall: Dictionary = _pose(_air(), {
		"near_foot": Vector2(-8, -7), "far_foot": Vector2(8, -10), "lean": 4.0, "tail": 140.0,
		"near_hand": Vector2(-12, -58), "far_hand": Vector2(21, -58)})
	_tween("jump", [[rise, 3], [tuck, 3], [fall, 1]], 1)
	var dash: Dictionary = _pose(IDLE, {
		"hip": Vector2(4, -27), "lean": 34.0, "head": -18.0, "tail": 82.0,
		"near_hand": Vector2(-6, -30), "far_hand": Vector2(26, -36),
		"near_foot": Vector2(-22, -9), "near_toe": 45.0, "far_foot": Vector2(16, -5)})
	_tween("dash", [[_mix(IDLE, dash, 0.6), 1], [dash, 3], [_mix(dash, IDLE, 0.6), 1]], 1)
	var hop: Dictionary = _pose(IDLE, {
		"hip": Vector2(-5, -33), "lean": -16.0, "head": 10.0, "tail": -35.0,
		"near_foot": Vector2(-14, -10), "near_toe": 25.0,
		"far_foot": Vector2(13, -13), "far_toe": -20.0})
	_tween("backdash", [[_mix(IDLE, hop, 0.6), 1], [hop, 3], [_mix(hop, IDLE, 0.6), 1]], 1)


func _reactions() -> void:
	var guard: Dictionary = _pose(IDLE, {
		"hip": Vector2(-2, -29), "lean": -2.0, "head": 8.0,
		"near_hand": Vector2(13, -58), "far_hand": Vector2(15, -51)})
	_tween("block", [[_mix(IDLE, guard, 0.6), 1], [guard, 1]], 2)
	var guard_hit: Dictionary = _pose(guard, {"hip": Vector2(-6, -28), "lean": -12.0, "tail": -10.0})
	_tween("blockstun", [[guard_hit, 3], [guard, 1]], 4)
	var low: Dictionary = _pose(_crouch(), {
		"lean": 8.0, "near_hand": Vector2(13, -41), "far_hand": Vector2(16, -33)})
	_tween("block_crouch", [[_mix(_crouch(), low, 0.6), 1], [low, 1]], 2)
	_tween("blockstun_crouch", [[_pose(low, {"hip": Vector2(-5, -14), "lean": -4.0}), 3], [low, 1]], 4)
	var hurt: Dictionary = _pose(IDLE, {
		"hip": Vector2(-3, -29), "lean": -24.0, "head": -22.0, "tail": -20.0,
		"near_hand": Vector2(-2, -34), "far_hand": Vector2(12, -38)})
	_tween("hit", [[hurt, 4], [_mix(hurt, IDLE, 0.8), 1]], 4)
	var up: Dictionary = _pose(IDLE, {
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
	var sit: Dictionary = _pose(IDLE, {
		"hip": Vector2(0, -9), "lean": -26.0, "tail": 70.0,
		"near_hand": Vector2(-15, -5), "far_hand": Vector2(10, -24),
		"near_foot": Vector2(16, -4), "far_foot": Vector2(20, -4)})
	_tween("getup", [[_lying(), 2], [sit, 2], [_crouch(), 2], [IDLE, 1]], 1)
	var relaxed: Dictionary = _pose(IDLE, {
		"hip": Vector2(0, -33), "lean": 0.0, "tail": 55.0,
		"near_hand": Vector2(-5, -30), "far_hand": Vector2(8, -31),
		"near_foot": Vector2(-6, -4), "far_foot": Vector2(6, -4)})
	var goggles: Dictionary = _pose(relaxed, {"near_hand": Vector2(9, -62), "head": -6.0, "tail": 80.0})
	_tween("intro", [[relaxed, 3], [goggles, 4], [goggles, 3], [IDLE, 1]], 6)
	var cheer: Dictionary = _pose(relaxed, {
		"near_hand": Vector2(3, -76), "far_hand": Vector2(10, -33), "lean": -4.0, "head": -8.0,
		"far_foot": Vector2(10, -4), "tail": 60.0})
	_tween("victory", [[relaxed, 3], [_pose(cheer, {"hip": Vector2(0, -35)}), 2],
		[cheer, 2], [_pose(cheer, {"tail": 85.0}), 1]], 6)


func _attacks() -> void:
	_attack("kaze_light_1", IDLE,
		_pose(IDLE, {"hip": Vector2(-2, -30), "lean": 0.0, "far_hand": Vector2(8, -46)}),
		_pose(IDLE, {"hip": Vector2(9, -29), "lean": 16.0, "far_hand": Vector2(48, -54),
			"near_hand": Vector2(17, -45), "far_foot": Vector2(22, -4), "near_foot": Vector2(-9, -4),
			"near_toe": 15.0, "tail": 50.0}),
		func(rig: SpriteRig, i: int) -> void:
			rig.arc(Vector2(38, -53), Vector2(7, 6), -80, 80, 1.2 - i * 0.4, WIND))
	_attack("kaze_light_2", IDLE,
		_pose(IDLE, {"hip": Vector2(2, -30), "lean": -4.0, "near_hand": Vector2(-8, -44)}),
		_pose(IDLE, {"hip": Vector2(17, -29), "lean": 24.0, "near_hand": Vector2(58, -50),
			"far_hand": Vector2(26, -40), "far_foot": Vector2(29, -4), "near_foot": Vector2(-4, -5),
			"near_toe": 35.0, "tail": 65.0}),
		func(rig: SpriteRig, i: int) -> void:
			rig.arc(Vector2(44, -50), Vector2(10, 8), -80, 80, 1.6 - i * 0.5, WIND)
			rig.arc(Vector2(30, -50), Vector2(12, 11), -60, -10, 1.0, WIND_SOFT))
	_attack("kaze_heavy", IDLE,
		_pose(IDLE, {"hip": Vector2(4, -33), "lean": 8.0, "near_foot": Vector2(2, -17),
			"near_toe": 40.0, "near_hand": Vector2(16, -46), "tail": 10.0}),
		_pose(IDLE, {"hip": Vector2(18, -35), "lean": -30.0, "head": 14.0,
			"near_foot": Vector2(56, -51), "near_toe": -35.0, "far_foot": Vector2(16, -4),
			"near_hand": Vector2(-10, -36), "far_hand": Vector2(22, -58), "tail": 75.0}),
		func(rig: SpriteRig, i: int) -> void:
			rig.arc(Vector2(18, -40), Vector2(46, 24), 65 - i * 30, -30, 2.4 - i, WIND)
			rig.arc(Vector2(18, -40), Vector2(41, 20), 60 - i * 25, -10, 1.4, WIND_SOFT))
	_attack("kaze_crouch_light", _crouch(),
		_pose(_crouch(), {"far_foot": Vector2(8, -9), "lean": 10.0}),
		_pose(_crouch(), {"hip": Vector2(6, -13), "lean": -4.0, "far_foot": Vector2(44, -8),
			"far_toe": -35.0, "near_foot": Vector2(-6, -4)}),
		func(rig: SpriteRig, i: int) -> void:
			rig.arc(Vector2(38, -9), Vector2(9, 7), -80, 70, 1.2 - i * 0.4, WIND))
	_attack("kaze_crouch_heavy", _crouch(),
		_pose(_crouch(), {"lean": 32.0, "near_foot": Vector2(-20, -5), "near_hand": Vector2(12, -8)}),
		_pose(_crouch(), {"hip": Vector2(15, -12), "lean": -30.0, "head": 14.0,
			"near_foot": Vector2(52, -5), "near_toe": -10.0, "far_foot": Vector2(16, -4),
			"near_hand": Vector2(-10, -5), "far_hand": Vector2(22, -30), "tail": 85.0}),
		func(rig: SpriteRig, i: int) -> void:
			rig.arc(Vector2(14, -8), Vector2(47, 9), 150 - i * 60, -15, 2.2 - i * 0.8, WIND))
	_attack("kaze_jump_light", _air(),
		_pose(_air(), {"far_foot": Vector2(2, -14)}),
		_pose(_air(), {"hip": Vector2(6, -33), "lean": -8.0, "far_foot": Vector2(16, -13),
			"far_toe": 60.0, "near_hand": Vector2(-4, -44), "far_hand": Vector2(18, -54), "tail": 90.0}),
		func(rig: SpriteRig, i: int) -> void:
			rig.arc(Vector2(18, -26), Vector2(15, 14), -60, 60, 1.6 - i * 0.6, WIND))
	_attack("kaze_jump_heavy", _air(),
		_pose(_air(), {"near_foot": Vector2(26, -60), "near_toe": -70.0, "lean": -20.0}),
		_pose(_air(), {"hip": Vector2(8, -33), "lean": 14.0, "near_foot": Vector2(36, -12),
			"near_toe": -10.0, "near_hand": Vector2(-10, -50), "far_hand": Vector2(20, -58), "tail": 130.0}),
		func(rig: SpriteRig, i: int) -> void:
			rig.arc(Vector2(8, -32), Vector2(36, 34), -65 + i * 35, 42, 2.4 - i, WIND))
	_attack("kaze_throw", IDLE,
		_pose(IDLE, {"near_hand": Vector2(4, -44), "far_hand": Vector2(12, -40), "lean": 0.0}),
		_pose(IDLE, {"hip": Vector2(8, -29), "lean": 18.0, "near_hand": Vector2(36, -46),
			"far_hand": Vector2(38, -38), "far_foot": Vector2(20, -4), "near_foot": Vector2(-8, -4)}),
		func(rig: SpriteRig, i: int) -> void:
			if i == 1:
				rig.arc(Vector2(16, -50), Vector2(24, 22), 40, -60, 1.6, WIND),
		_pose(IDLE, {"hip": Vector2(4, -31), "lean": -10.0, "near_hand": Vector2(22, -70),
			"far_hand": Vector2(28, -62), "tail": 70.0}))


func _specials() -> void:
	_attack("kaze_special", IDLE,
		_pose(IDLE, {"hip": Vector2(-2, -24), "lean": 26.0, "near_hand": Vector2(-4, -34), "tail": 70.0}),
		_pose(IDLE, {"hip": Vector2(6, -38), "lean": -38.0, "head": 20.0,
			"near_foot": Vector2(42, -43), "near_toe": -45.0, "far_foot": Vector2(8, -22), "far_toe": 60.0,
			"near_hand": Vector2(-22, -44), "far_hand": Vector2(10, -60), "tail": 95.0}),
		func(rig: SpriteRig, i: int) -> void:
			rig.arc(Vector2(28, -42), Vector2(19, 17), -75, 75, 2.2, WIND)
			for k: int in 3:
				rig.arc(Vector2(-14 - i * 6, -26 - k * 12), Vector2(22, 3), 180, 270, 1.0, WIND_SOFT))
	_attack("kaze_dust_devil", IDLE,
		_pose(IDLE, {"hip": Vector2(-3, -29), "lean": 18.0, "near_foot": Vector2(-20, -8),
			"near_toe": 45.0, "far_hand": Vector2(22, -36)}),
		_pose(IDLE, {"hip": Vector2(3, -32), "lean": -16.0, "head": 8.0,
			"near_foot": Vector2(30, -11), "near_toe": -35.0, "near_hand": Vector2(-20, -40),
			"far_hand": Vector2(18, -60), "far_foot": Vector2(6, -4), "tail": 65.0}),
		func(rig: SpriteRig, i: int) -> void:
			rig.arc(Vector2(10, -14), Vector2(28, 11), 160 - i * 50, -20, 2.0, WIND))
	_attack("kaze_updraft", IDLE,
		_pose(_crouch(), {"lean": 28.0, "near_hand": Vector2(6, -14)}),
		_pose(IDLE, {"hip": Vector2(8, -34), "lean": -44.0, "head": 16.0,
			"near_foot": Vector2(32, -56), "near_toe": -80.0, "far_foot": Vector2(5, -4),
			"near_hand": Vector2(-24, -30), "far_hand": Vector2(-2, -58), "tail": 60.0}),
		func(rig: SpriteRig, i: int) -> void:
			for k: int in 2 + i * 2:
				rig.arc(Vector2(23, -52 - k * 17), Vector2(24 - k * 2, 7), 200, -20 - k * 12, 2.2, WIND if k % 2 == 0 else WIND_SOFT),
		_pose(IDLE, {"hip": Vector2(8, -35), "lean": -52.0, "head": 20.0,
			"near_foot": Vector2(16, -72), "near_toe": -85.0, "far_foot": Vector2(6, -4), "far_toe": 10.0,
			"near_hand": Vector2(-28, -28), "far_hand": Vector2(-6, -58), "tail": 120.0}))
	_attack("kaze_overdrive", IDLE,
		_pose(IDLE, {"hip": Vector2(0, -25), "lean": 22.0, "head": 16.0,
			"near_hand": Vector2(18, -38), "far_hand": Vector2(14, -36), "tail": 10.0}),
		_pose(IDLE, {"hip": Vector2(0, -31), "lean": -8.0, "head": -14.0,
			"near_hand": Vector2(-18, -36), "far_hand": Vector2(25, -38), "near_foot": Vector2(-13, -4),
			"far_foot": Vector2(14, -4), "tail": 100.0}),
		func(rig: SpriteRig, i: int) -> void:
			rig.arc(Vector2(0, -34), Vector2(34, 40), -160, -20, 1.6, SPARK)
			rig.arc(Vector2(0, -6), Vector2(36 + i * 4, 6), 180, 0, 1.6, SPARK))
	_attack("kaze_ultimate", IDLE,
		_pose(IDLE, {"hip": Vector2(-2, -34), "lean": -14.0, "near_foot": Vector2(12, -38),
			"near_toe": 10.0, "near_hand": Vector2(-14, -58), "far_hand": Vector2(16, -62), "tail": 90.0}),
		_pose(IDLE, {"hip": Vector2(8, -34), "lean": -20.0, "near_foot": Vector2(42, -34),
			"near_toe": -60.0, "far_foot": Vector2(4, -4), "near_hand": Vector2(-18, -46),
			"far_hand": Vector2(20, -60), "tail": 110.0}),
		func(rig: SpriteRig, i: int) -> void:
			rig.arc(Vector2(16, -34), Vector2(30, 28), 70, -70, 2.4 - i * 0.6, SPARK),
		_pose(IDLE, {"hip": Vector2(10, -26), "lean": 24.0, "near_foot": Vector2(24, -4),
			"far_foot": Vector2(-10, -4), "near_hand": Vector2(-8, -34), "far_hand": Vector2(34, -46),
			"tail": 85.0}))


func _save_sheet() -> void:
	var rows: int = ceili(float(_frames.size()) / COLUMNS)
	var sheet: Image = Image.create(CELL.x * COLUMNS, CELL.y * rows, false, Image.FORMAT_RGBA8)
	for i: int in _frames.size():
		var at: Vector2i = Vector2i(i % COLUMNS, i / COLUMNS) * CELL
		sheet.blit_rect(_frames[i], Rect2i(Vector2i.ZERO, CELL), at)
	sheet.save_png(OUT + "kaze.png")
	var file: FileAccess = FileAccess.open("res://characters/kaze/animations.json", FileAccess.WRITE)
	file.store_string(JSON.stringify({
		"sheet": "sprites/kaze.png", "cell": [CELL.x, CELL.y], "origin": [FEET.x, FEET.y],
		"columns": COLUMNS, "scale": 2, "animations": _data,
		"effects": {
			"kaze_ultimate": {"sheet": "sprites/thunderhead.png", "count": 4, "ticks": 3},
			"kaze_dust_devil": {"sheet": "sprites/dust_devil.png", "count": 4, "ticks": 3},
		},
	}, "  ", false) + "\n")
	print("Saved %d frames" % _frames.size())


## Rolling storm front: a dark cloud bank, rain and forked lightning.
func _storm_effect() -> void:
	var cell: Vector2i = Vector2i(77, 104)
	var sheet: Image = Image.create(cell.x * 4, cell.y, false, Image.FORMAT_RGBA8)
	var cloud: Array = [Color("2a3150"), Color("4b5880"), Color("8b9cc4")]
	var forks: Array = [
		[[36, 28], [28, 46], [38, 60], [30, 78], [36, 99]],
		[[48, 28], [54, 44], [44, 62], [52, 80], [46, 99]],
		[[26, 28], [34, 48], [24, 64], [32, 82], [22, 99]],
		[[52, 28], [42, 50], [54, 66], [44, 84], [54, 99]],
	]
	for i: int in 4:
		var rig: SpriteRig = SpriteRig.new(cell, Vector2.ZERO)
		for k: int in 14:
			var x: float = 5.0 + k * 4.8
			var y: float = 34.0 + fposmod(k * 32.4 + i * 14.0, 54.0)
			rig.shape([[Vector2(x, y), Vector2(x + 3, y + 9), 0.6, 0.6]], [WIND_SOFT, WIND_SOFT, WIND_SOFT], false)
		for pass_index: int in 2:
			var points: Array = forks[i]
			var glow: Color = SPARK if pass_index == 0 else Color.WHITE
			for p: int in points.size() - 1:
				var from: Vector2 = Vector2(points[p][0], points[p][1])
				var to: Vector2 = Vector2(points[p + 1][0], points[p + 1][1])
				var size: float = 2.6 if pass_index == 0 else 1.0
				rig.shape([[from, to, size, size]], [glow, glow, glow], false)
		var puffs: Array = []
		for k: int in 6:
			var angle: float = TAU * (i / 4.0 + k / 6.0)
			puffs.append([Vector2(13 + k * 10, 19 + sin(angle) * 3), Vector2(13 + k * 10, 20), 10.0 + cos(angle), 10.0])
		rig.shape(puffs, cloud)
		rig.arc(Vector2(38, 96), Vector2(32, 5), 180, 0, 2.0, WIND)
		sheet.blit_rect(rig.image, Rect2i(Vector2i.ZERO, cell), Vector2i(cell.x * i, 0))
	sheet.save_png(OUT + "thunderhead.png")


## Small ground whirlwind: stacked spinning rings with dust at the bottom.
func _dust_devil_effect() -> void:
	var cell: Vector2i = Vector2i(38, 44)
	var sheet: Image = Image.create(cell.x * 4, cell.y, false, Image.FORMAT_RGBA8)
	for i: int in 4:
		var rig: SpriteRig = SpriteRig.new(cell, Vector2.ZERO)
		for k: int in 7:
			var y: float = 39.0 - k * 5.4
			var wide: float = 4.5 + k * 1.7
			var center: Vector2 = Vector2(19 + sin(TAU * i / 4.0 + k * 0.8) * 2.2, y)
			var spin: float = i * 90.0 + k * 50.0
			rig.arc(center, Vector2(wide, 2.6), 0, 360, 1.5, Color(COAT[1], 0.75))
			rig.arc(center, Vector2(wide, 2.6), spin, spin + 170.0, 1.5, WIND)
		for k: int in 4:
			var x: float = 6.0 + float((k * 9 + i * 5) % 28)
			rig.shape([[Vector2(x, 40), Vector2(x, 40), 1.6, 1.6]], BOOTS_FAR, false)
		sheet.blit_rect(rig.image, Rect2i(Vector2i.ZERO, cell), Vector2i(cell.x * i, 0))
	sheet.save_png(OUT + "dust_devil.png")
