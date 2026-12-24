extends "res://tools/character_art.gd"
## Draws all of Rin's sprites. Original character design, made for this project.
## Change poses or colors here, then run:
## godot --headless --path . --script res://tools/generate_rin_art.gd

const OUT: String = "res://characters/rin/sprites/"

## Color ramps: shadow, base, highlight.
const JACKET: Array = [Color("a8324c"), Color("e0536a"), Color("ff8a8f")]
const JACKET_FAR: Array = [Color("7f2743"), Color("a8324c"), Color("c9455c")]
const SHIRT: Array = [Color("1d2440"), Color("2b3560"), Color("3d4a80")]
const LEGGINGS: Array = [Color("1f2a4a"), Color("30406e"), Color("4a5f96")]
const LEGGINGS_FAR: Array = [Color("182038"), Color("253256"), Color("30406e")]
const CREAM: Array = [Color("c4b29a"), Color("efe3cf"), Color("fffaf0")]
const CREAM_FAR: Array = [Color("9c8d7c"), Color("c4b29a"), Color("dccdb6")]
const SKIN: Array = [Color("b06f52"), Color("dd9f78"), Color("f3c19a")]
const HAIR: Array = [Color("10221f"), Color("1d3b35"), Color("35645a")]
const LEATHER: Array = [Color("5a3a2c"), Color("8a5b3f"), Color("b57f58")]
const INK: Array = [Color("35209a"), Color("6b4de6"), Color("b9a6ff")]
const INK_FAR: Array = [Color("281a72"), Color("4a35b0"), Color("6b4de6")]
const SPLASH: Color = Color(0.55, 0.42, 1.0, 0.95)
const SPLASH_LIGHT: Color = Color(0.80, 0.73, 1.0, 0.9)

## near = the limb closest to the viewer, far = the other one.
## "bag" moves the satchel from her hip (0) to her near hand (1).
const IDLE: Dictionary = {
	"hip": Vector2(0, -29), "lean": 14.0, "head": -8.0, "tail": 35.0, "bag": 0.0,
	"near_hand": Vector2(7, -37), "far_hand": Vector2(23, -42),
	"near_foot": Vector2(-13, -4), "near_toe": 0.0,
	"far_foot": Vector2(13, -4), "far_toe": 0.0,
}


func _initialize() -> void:
	idle = IDLE
	_movement()
	_reactions()
	_poses()
	_attacks()
	_specials()
	_save_sheet("rin", {
		"rin_ultimate": {"sheet": "sprites/ink_flood.png", "count": 4, "ticks": 3, "fill": true},
		"rin_inkspout": {"sheet": "sprites/inkspout.png", "count": 4, "ticks": 2, "fill": true},
		"rin_express_letter": {"sheet": "sprites/express_letter.png", "count": 4, "ticks": 3},
	})
	_flood_effect()
	_spout_effect()
	_letter_effect()
	quit()


func _draw_character(rig: SpriteRig, pose: Dictionary) -> void:
	var up: Vector2 = Vector2.UP.rotated(deg_to_rad(pose["lean"]))
	var front: Vector2 = Vector2(-up.y, up.x)
	var hip: Vector2 = pose["hip"]
	var neck: Vector2 = hip + up * TORSO
	var near_shoulder: Vector2 = neck - front * 3.0 - up * 1.5
	var far_shoulder: Vector2 = neck + front * 4.0 - up * 1.5
	_draw_braid(rig, neck - front * 4.0 + up * 7.0, pose["tail"])
	_draw_arm(rig, far_shoulder, pose["far_hand"], JACKET_FAR, INK_FAR)
	_draw_leg(rig, hip + front * 2.0, pose["far_foot"], pose["far_toe"], LEGGINGS_FAR, CREAM_FAR)
	_draw_leg(rig, hip - front * 2.0, pose["near_foot"], pose["near_toe"], LEGGINGS, CREAM)
	# Dark shirt and hips, then a cropped jacket with a tall collar.
	rig.shape([
		[hip + up * 1.0, neck - up * 6.0, 4.8, 5.2],
		[hip - front * 1.5, hip + front * 2.0, 4.6, 4.2],
	], SHIRT)
	rig.shape([
		[hip + up * 11.0, neck - up * 3.5, 6.0, 6.2],
		[neck - front * 3.0 - up * 3.0, neck + front * 3.0 - up * 3.0, 3.8, 3.8],
	], JACKET)
	for i: int in range(-5, 7):
		rig.dot(hip + up * 7.5 + front * i, CREAM[1])
	# Satchel strap across the chest.
	for i: int in 17:
		var t: float = i / 16.0
		var at: Vector2 = (neck + front * 5.0 - up * 2.0).lerp(hip - front * 5.0 + up * 3.0, t)
		rig.dot(at, LEATHER[0])
		rig.dot(at + up, LEATHER[1])
	_draw_head(rig, neck, up, pose["head"])
	_draw_bag(rig, hip - front * 5.0, near_shoulder, pose["near_hand"], pose["bag"])
	_draw_arm(rig, near_shoulder, pose["near_hand"], JACKET, INK)


func _draw_bag(rig: SpriteRig, rest: Vector2, shoulder: Vector2, target: Vector2, held: float) -> void:
	var hand: Vector2 = SpriteRig.reach(shoulder, target, ARM * 2.0)
	var outward: Vector2 = (hand - shoulder).normalized()
	var center: Vector2 = rest.lerp(hand + outward * 12.0, held)
	if held > 0.3:
		rig.shape([[hand, center, 0.8, 0.8]], LEATHER)
	rig.shape([[center - Vector2(3.5, 0), center + Vector2(3.5, 0), 4.6, 4.6]], LEATHER)
	rig.shape([[center + Vector2(-3.0, -2.2), center + Vector2(3.0, -2.2), 1.8, 1.8]], CREAM, false)


## Long braid that swings with movement, tied with a coral band.
func _draw_braid(rig: SpriteRig, from: Vector2, angle: float) -> void:
	var at: Vector2 = from
	var beads: Array = []
	for i: int in 6:
		var next: Vector2 = at + Vector2.DOWN.rotated(deg_to_rad(angle * (0.7 + i * 0.13))) * 4.2
		# The braid rests on the floor when she is lying down.
		next.y = minf(next.y, -3.0)
		beads.append([at, next, 2.9 - i * 0.22, 2.3 - i * 0.22])
		at = next
	rig.shape(beads, HAIR)
	rig.shape([[at, at, 2.0, 2.0]], JACKET)


func _draw_head(rig: SpriteRig, neck: Vector2, body_up: Vector2, tilt: float) -> void:
	var up: Vector2 = body_up.rotated(deg_to_rad(tilt)).slerp(Vector2.UP, 0.25 if body_up.y < -0.3 else 0.0)
	var front: Vector2 = Vector2(-up.y, up.x)
	var center: Vector2 = neck + body_up * 3.0 + up * 6.5
	rig.shape([[neck, center, 2.6, 2.6]], SKIN)
	rig.shape([[center - front * 2.0 + up * 1.5, center - front * 3.2 - up * 3.5, 5.6, 3.4]], HAIR)
	rig.shape([
		[center + up * 0.5, center + front * 0.8 - up * 1.0, 6.2, 5.6],
		[center + front * 1.5 - up * 4.0, center + front * 2.5 - up * 4.0, 2.8, 2.6],
	], SKIN)
	rig.shape([
		[center - front * 3.6 + up * 1.0, center - front * 3.0 - up * 3.5, 3.0, 2.2],
		[center - front * 1.0 + up * 3.2, center + front * 3.6 + up * 2.6, 2.4, 1.6],
	], HAIR, false)
	# Cloth half-mask over nose and mouth.
	rig.shape([
		[center + front * 1.6 - up * 3.6, center + front * 4.4 - up * 2.8, 2.9, 2.3],
		[center - front * 2.0 - up * 1.6, center + front * 1.0 - up * 3.0, 0.9, 1.6],
	], CREAM, false)
	# Soft cycling cap with a short brim.
	rig.shape([
		[center - front * 3.0 + up * 5.0, center + front * 1.6 + up * 5.4, 4.0, 3.6],
		[center + front * 4.0 + up * 4.2, center + front * 8.0 + up * 4.8, 1.4, 1.0],
	], CREAM)
	for i: int in range(-6, 5):
		rig.dot(center + front * i + up * 4.4, JACKET[1])
	for i: int in 2:
		rig.dot(center + front * 4.0 + up * (0.6 - i), SpriteRig.OUTLINE)
	rig.dot(center + front * 3.0 + up * 0.6, CREAM[2])


func _poses() -> void:
	var relaxed: Dictionary = _pose(IDLE, {
		"hip": Vector2(0, -33), "lean": 2.0, "head": 0.0, "tail": 15.0,
		"near_hand": Vector2(-7, -31), "far_hand": Vector2(9, -34),
		"near_foot": Vector2(-6, -4), "far_foot": Vector2(6, -4)})
	# Intro: tips her cap, then drops into her stance.
	var tip_cap: Dictionary = _pose(relaxed, {"far_hand": Vector2(12, -62), "head": 14.0, "lean": 8.0})
	_tween("intro", [[relaxed, 3], [tip_cap, 4], [tip_cap, 3], [IDLE, 1]], 6)
	# Victory: spins the satchel up onto her shoulder.
	var spin: Dictionary = _pose(relaxed, {"near_hand": Vector2(18, -50), "bag": 1.0, "tail": 70.0})
	var over: Dictionary = _pose(relaxed, {
		"near_hand": Vector2(-10, -58), "bag": 1.0, "far_hand": Vector2(10, -36),
		"lean": -6.0, "far_foot": Vector2(11, -4), "tail": 40.0})
	_tween("victory", [[relaxed, 2], [spin, 3], [over, 2], [_pose(over, {"tail": 62.0}), 1]], 6)


func _drops(rig: SpriteRig, points: Array[Vector2], size: float) -> void:
	for i: int in points.size():
		var radius: float = size * (1.0 - 0.15 * (i % 4))
		rig.shape([[points[i], points[i], radius, radius]], INK, false)


func _attacks() -> void:
	_attack("rin_light_1", IDLE,
		_pose(IDLE, {"hip": Vector2(-2, -29), "far_hand": Vector2(6, -40), "lean": 4.0}),
		_pose(IDLE, {"hip": Vector2(10, -27), "lean": 24.0, "far_hand": Vector2(50, -53),
			"near_hand": Vector2(0, -34), "far_foot": Vector2(24, -4), "near_foot": Vector2(-9, -4),
			"near_toe": 15.0, "tail": 60.0}),
		func(rig: SpriteRig, i: int) -> void:
			rig.arc(Vector2(36, -53), Vector2(9, 9), -100, 60, 1.6 - i * 0.6, SPLASH)
			_drops(rig, [Vector2(47, -60 + i * 3), Vector2(50, -50 + i * 3)], 1.4))
	_attack("rin_light_2", IDLE,
		_pose(IDLE, {"near_hand": Vector2(-16, -44), "lean": 2.0}),
		_pose(IDLE, {"hip": Vector2(18, -27), "lean": 28.0, "near_hand": Vector2(60, -46),
			"far_hand": Vector2(18, -28), "far_foot": Vector2(31, -4), "near_foot": Vector2(-3, -5),
			"near_toe": 35.0, "tail": 75.0}),
		func(rig: SpriteRig, i: int) -> void:
			rig.arc(Vector2(34, -46), Vector2(20, 15), 80 - i * 30, -60, 2.2 - i * 0.8, SPLASH)
			_drops(rig, [Vector2(54, -58), Vector2(57, -40 + i * 4), Vector2(49, -34 + i * 4)], 1.6))
	_attack("rin_heavy", IDLE,
		_pose(IDLE, {"hip": Vector2(-3, -29), "lean": -14.0, "near_hand": Vector2(-24, -50),
			"bag": 1.0, "far_hand": Vector2(16, -46), "tail": -20.0}),
		_pose(IDLE, {"hip": Vector2(17, -28), "lean": 24.0, "near_hand": Vector2(60, -52),
			"bag": 1.0, "far_hand": Vector2(12, -34), "far_foot": Vector2(29, -4),
			"near_foot": Vector2(-4, -5), "near_toe": 30.0, "tail": 85.0}),
		func(rig: SpriteRig, i: int) -> void:
			rig.arc(Vector2(18, -46), Vector2(45, 26), -120 + i * 40, 12, 2.6 - i, SPLASH_LIGHT))
	_attack("rin_crouch_light", _crouch(),
		_pose(_crouch(), {"far_foot": Vector2(8, -9)}),
		_pose(_crouch(), {"hip": Vector2(6, -13), "lean": -2.0, "far_foot": Vector2(44, -8),
			"far_toe": -30.0, "near_foot": Vector2(-6, -4), "near_hand": Vector2(-8, -8)}),
		func(rig: SpriteRig, i: int) -> void:
			_drops(rig, [Vector2(46, -13), Vector2(49, -8), Vector2(43 + i * 3, -17)], 1.4))
	_attack("rin_crouch_heavy", _crouch(),
		_pose(_crouch(), {"hip": Vector2(-4, -13), "lean": 30.0}),
		_pose(_crouch(), {"hip": Vector2(16, -9), "lean": -48.0, "head": 24.0,
			"near_foot": Vector2(50, -5), "near_toe": -12.0, "far_foot": Vector2(34, -5),
			"near_hand": Vector2(-10, -5), "far_hand": Vector2(18, -26), "tail": 100.0}),
		func(rig: SpriteRig, i: int) -> void:
			rig.arc(Vector2(16, -4), Vector2(40, 3), 180, 10, 1.8 - i * 0.6, SPLASH)
			_drops(rig, [Vector2(54, -11), Vector2(58, -6), Vector2(4 - i * 4, -7)], 1.6))
	_attack("rin_jump_light", _air(),
		_pose(_air(), {"far_hand": Vector2(2, -52)}),
		_pose(_air(), {"lean": 34.0, "far_hand": Vector2(32, -22), "near_hand": Vector2(-8, -48),
			"tail": 110.0}),
		func(rig: SpriteRig, i: int) -> void:
			rig.arc(Vector2(16, -30), Vector2(18, 18), -70 + i * 40, 75, 2.0 - i * 0.7, SPLASH))
	_attack("rin_jump_heavy", _air(),
		_pose(_air(), {"near_foot": Vector2(2, -24), "far_foot": Vector2(6, -24), "lean": 20.0}),
		_pose(_air(), {"hip": Vector2(6, -32), "lean": -28.0, "head": 16.0,
			"near_foot": Vector2(38, -13), "near_toe": 20.0, "far_foot": Vector2(35, -20),
			"far_toe": 10.0, "near_hand": Vector2(-20, -50), "far_hand": Vector2(12, -62), "tail": 140.0}),
		func(rig: SpriteRig, i: int) -> void:
			rig.arc(Vector2(28, -20), Vector2(15, 14), -70, 80, 2.0 - i * 0.7, SPLASH_LIGHT))
	_attack("rin_throw", IDLE,
		_pose(IDLE, {"near_hand": Vector2(0, -40), "far_hand": Vector2(10, -40)}),
		_pose(IDLE, {"hip": Vector2(9, -28), "lean": 20.0, "near_hand": Vector2(37, -46),
			"far_hand": Vector2(39, -38), "far_foot": Vector2(21, -4), "near_foot": Vector2(-8, -4)}),
		func(rig: SpriteRig, i: int) -> void:
			if i == 1:
				rig.arc(Vector2(16, -44), Vector2(28, 24), 60, -50, 1.8, SPLASH),
		_pose(IDLE, {"hip": Vector2(9, -30), "lean": -14.0, "near_hand": Vector2(24, -60),
			"far_hand": Vector2(12, -56), "bag": 1.0, "tail": 80.0}))


func _specials() -> void:
	_attack("rin_special", IDLE,
		_pose(IDLE, {"hip": Vector2(-4, -22), "lean": 34.0, "far_hand": Vector2(4, -24), "tail": 60.0}),
		_pose(IDLE, {"hip": Vector2(8, -23), "lean": 46.0, "head": -28.0,
			"far_hand": Vector2(45, -34), "near_hand": Vector2(-12, -26),
			"near_foot": Vector2(-22, -8), "near_toe": 45.0, "far_foot": Vector2(20, -4), "tail": 88.0}),
		func(rig: SpriteRig, i: int) -> void:
			for k: int in 3:
				rig.arc(Vector2(-14 - i * 5, -10 - k * 12), Vector2(26, 4), 180, 275, 1.5, SPLASH)
			rig.arc(Vector2(30, -34), Vector2(15, 11), -80, 80, 2.4, SPLASH)
			_drops(rig, [Vector2(-34, -20), Vector2(-28 - i * 4, -32), Vector2(44, -46)], 1.8))
	_attack("rin_express_letter", IDLE,
		_pose(IDLE, {"hip": Vector2(-4, -29), "lean": -10.0, "near_hand": Vector2(-22, -54)}),
		_pose(IDLE, {"hip": Vector2(6, -28), "lean": 24.0, "near_hand": Vector2(40, -56),
			"far_hand": Vector2(0, -34), "far_foot": Vector2(19, -4), "tail": 70.0}),
		func(rig: SpriteRig, i: int) -> void:
			rig.arc(Vector2(12, -52), Vector2(24, 14), -140 + i * 50, 0, 1.8 - i * 0.6, SPLASH))
	_attack("rin_inkspout", IDLE,
		_pose(_crouch(), {"far_hand": Vector2(20, -6), "near_hand": Vector2(12, -6), "lean": 44.0}),
		_pose(IDLE, {"hip": Vector2(1, -30), "lean": 0.0, "head": -14.0,
			"near_hand": Vector2(12, -70), "far_hand": Vector2(18, -68), "tail": 5.0}),
		func(rig: SpriteRig, i: int) -> void:
			_drops(rig, [Vector2(6, -80 - i * 5), Vector2(-3, -72), Vector2(-7, -60 - i * 4)], 1.6),
		_pose(IDLE, {"hip": Vector2(0, -32), "lean": -8.0, "head": -16.0,
			"near_hand": Vector2(6, -76), "far_hand": Vector2(14, -74), "tail": -5.0}))
	_attack("rin_ink_decoy", IDLE,
		_pose(IDLE, {"hip": Vector2(0, -24), "lean": 26.0, "near_hand": Vector2(12, -22),
			"far_hand": Vector2(16, -22), "tail": 60.0}),
		_pose(IDLE, {"hip": Vector2(0, -31), "lean": 0.0, "near_hand": Vector2(-20, -40),
			"far_hand": Vector2(24, -44), "tail": 55.0}),
		func(rig: SpriteRig, i: int) -> void:
			rig.arc(Vector2(0, -5), Vector2(28 + i * 6, 5), 180, 0, 2.2, SPLASH)
			_drops(rig, [Vector2(-28, -14 - i * 6), Vector2(-20, -24 - i * 6), Vector2(28, -16 - i * 6),
				Vector2(20, -28 - i * 6)], 2.0))
	_attack("rin_ultimate", IDLE,
		_pose(IDLE, {"hip": Vector2(0, -34), "lean": -14.0, "head": -10.0, "near_hand": Vector2(-6, -74),
			"far_hand": Vector2(8, -72), "bag": 1.0, "tail": 20.0}),
		_pose(_crouch(), {"hip": Vector2(4, -17), "lean": 40.0, "near_hand": Vector2(24, -14),
			"far_hand": Vector2(28, -12), "bag": 1.0, "near_foot": Vector2(-14, -4),
			"far_foot": Vector2(16, -4), "tail": 95.0}),
		func(rig: SpriteRig, i: int) -> void:
			_drops(rig, [Vector2(32, -28 - i * 6), Vector2(20, -36 - i * 6), Vector2(8, -44)], 2.4))


## Rolling wave of ink. The game shows only its top part while it rises.
func _flood_effect() -> void:
	var cell: Vector2i = Vector2i(180, 50)
	var sheet: Image = Image.create(cell.x * 4, cell.y, false, Image.FORMAT_RGBA8)
	for i: int in 4:
		var rig: SpriteRig = SpriteRig.new(cell, Vector2.ZERO)
		var crests: Array = []
		for k: int in 10:
			var top: float = 14.0 + sin(TAU * (i / 4.0 + k / 5.0)) * 5.0
			crests.append([Vector2(k * 20 - 2, top), Vector2(k * 20 + 8, top + 3.0), 9.0, 8.0])
		crests.append([Vector2(-10, 42), Vector2(190, 42), 21.0, 21.0])
		rig.shape(crests, INK)
		# Flat body, so the wave reads as one liquid mass.
		rig.shape([[Vector2(-10, 42), Vector2(190, 42), 21.5, 21.5]], [INK[1], INK[1], INK[1]], false)
		for k: int in 9:
			var x: float = fposmod(k * 41.0 + i * 11.0, 170.0) + 5.0
			var y: float = 24.0 + fposmod(k * 17.0 + i * 5.0, 22.0)
			rig.shape([[Vector2(x, y), Vector2(x + 7, y - 1), 1.0, 0.7]], [INK[2], INK[2], INK[2]], false)
			rig.shape([[Vector2(x, 3 + (k + i) % 4), Vector2(x, 3 + (k + i) % 4), 1.5, 1.5]], INK, false)
		sheet.blit_rect(rig.image, Rect2i(Vector2i.ZERO, cell), Vector2i(cell.x * i, 0))
	sheet.save_png(OUT + "ink_flood.png")


## Ink geyser with a splashing crown.
func _spout_effect() -> void:
	var cell: Vector2i = Vector2i(44, 115)
	var sheet: Image = Image.create(cell.x * 4, cell.y, false, Image.FORMAT_RGBA8)
	for i: int in 4:
		var rig: SpriteRig = SpriteRig.new(cell, Vector2.ZERO)
		# A thick column that widens at the floor, topped by a round splash.
		var column: Array = [
			[Vector2(22, 26), Vector2(22, 90), 9.5, 11.0],
			[Vector2(22, 90), Vector2(22, 114), 11.0, 18.0],
		]
		for k: int in 5:
			var side: float = -12.0 + k * 6.0
			var bob: float = sin(TAU * (i / 4.0 + k * 0.37)) * 3.0
			column.append([Vector2(22 + side, 15 + absf(side) * 0.45 + bob), Vector2(22 + side * 0.6, 26), 6.0, 7.0])
		rig.shape(column, INK)
		rig.shape([[Vector2(22, 24), Vector2(22, 92), 7.5, 9.5]], [INK[1], INK[1], INK[1]], false)
		for k: int in 6:
			var y: float = 22.0 + fposmod(k * 16.0 - i * 6.0, 88.0)
			var x: float = 17.0 + (k * 7) % 11
			rig.shape([[Vector2(x, y), Vector2(x, y + 8), 1.1, 0.6]], [INK[2], INK[2], INK[2]], false)
		_drops(rig, [Vector2(4, 24 + i * 3), Vector2(40, 20 + i * 4), Vector2(38, 34 + i * 2)], 1.8)
		sheet.blit_rect(rig.image, Rect2i(Vector2i.ZERO, cell), Vector2i(cell.x * i, 0))
	sheet.save_png(OUT + "inkspout.png")


## Sealed envelope tumbling through the air with an ink trail.
func _letter_effect() -> void:
	var cell: Vector2i = Vector2i(28, 20)
	var sheet: Image = Image.create(cell.x * 4, cell.y, false, Image.FORMAT_RGBA8)
	for i: int in 4:
		var rig: SpriteRig = SpriteRig.new(cell, Vector2.ZERO)
		var middle: Vector2 = Vector2(14, 10)
		var along: Vector2 = Vector2.RIGHT.rotated(deg_to_rad(i * 45.0 - 20.0))
		var across: Vector2 = Vector2(-along.y, along.x)
		rig.shape([
			[middle - along * 5.0 - across * 2.0, middle + along * 5.0 - across * 2.0, 2.2, 2.2],
			[middle - along * 5.0 + across * 2.0, middle + along * 5.0 + across * 2.0, 2.2, 2.2],
		], CREAM)
		for k: int in 6:
			rig.dot(middle - along * (5.0 - k) - across * (3.0 - k * 0.6), CREAM[0])
			rig.dot(middle + along * (5.0 - k) - across * (3.0 - k * 0.6), CREAM[0])
		rig.shape([[middle, middle, 1.7, 1.7]], INK, false)
		_drops(rig, [Vector2(2 + i, 4 + i * 3), Vector2(25 - i, 16 - i * 2)], 1.4)
		sheet.blit_rect(rig.image, Rect2i(Vector2i.ZERO, cell), Vector2i(cell.x * i, 0))
	sheet.save_png(OUT + "express_letter.png")
