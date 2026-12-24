extends SceneTree
## Draws the Training Ground backdrop: a hilltop weather station at dusk.
## Original design, made for this project. Sizes are half of what the game shows.
## godot --headless --path . --script res://tools/generate_training_ground_art.gd

const OUT: String = "res://stages/training_ground/art/"
const SKY: Array = [
	Color("1c2146"), Color("272a58"), Color("38336b"), Color("51407c"),
	Color("705089"), Color("93648f"), Color("b57d92"), Color("d09a96"),
]
const CLOUD: Array = [Color("5c4a82"), Color("7a5c90"), Color("a07a9c")]
const HILL_FAR: Color = Color("4b4379")
const HILL_MID: Color = Color("3a3868")
const HILL_NEAR: Color = Color("2c2f58")
const STEEL: Array = [Color("3f4672"), Color("59628f"), Color("7f89b0")]
const WOOD: Array = [Color("2e2740"), Color("453852"), Color("5f4d68")]
const LEAF: Array = [Color("1f2b48"), Color("2a3d59"), Color("3b5570")]
const STONE: Array = [Color("3c3f5c"), Color("565a78"), Color("767b98")]
const LAMP: Array = [Color("d08a4a"), Color("ffc978"), Color("ffeec0")]

var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _initialize() -> void:
	_rng.seed = 172
	_sky()
	_far()
	_near()
	_ground()
	quit()


func _canvas(width: int, height: int) -> SpriteRig:
	return SpriteRig.new(Vector2i(width, height), Vector2.ZERO)


func _block(rig: SpriteRig, x: int, y: int, width: int, height: int, color: Color) -> void:
	rig.image.fill_rect(Rect2i(x, y, width, height), color)


func _sky() -> void:
	var rig: SpriteRig = _canvas(840, 430)
	var band: int = ceili(430.0 / SKY.size())
	for i: int in SKY.size():
		_block(rig, 0, i * band, 840, band, SKY[i])
		if i == 0:
			continue
		# Checker rows soften the step between two colors.
		for row: int in 6:
			for x: int in range(row % 2, 840, 2 if row < 3 else 4):
				rig.dot(Vector2(x, i * band - 1 - row), SKY[i])
	for i: int in 90:
		var star: Vector2 = Vector2(_rng.randi_range(0, 839), _rng.randi_range(0, 230))
		rig.dot(star, Color(1, 1, 1, _rng.randf_range(0.3, 0.9)))
	rig.shape([[Vector2(590, 208), Vector2(590, 208), 24, 24]], [Color("e6c9a8"), Color("f6e3c0"), Color("fff6dc")], false)
	for crater: Vector2 in [Vector2(583, 204), Vector2(597, 215), Vector2(594, 198)]:
		rig.shape([[crater, crater, 3, 3]], [Color("e6c9a8"), Color("e6c9a8"), Color("e6c9a8")], false)
	for i: int in 9:
		var at: Vector2 = Vector2(i * 98 + _rng.randi_range(-20, 20), _rng.randi_range(190, 330))
		var puffs: Array = []
		for k: int in 5:
			var x: float = at.x + k * 15
			var radius: float = 5.0 + sin(PI * (k + 0.5) / 5.0) * 7.0
			puffs.append([Vector2(x, at.y - radius * 0.4), Vector2(x + 10, at.y), radius, radius * 0.7])
		rig.shape(puffs, CLOUD, false)
	rig.image.save_png(OUT + "sky.png")


func _hills(rig: SpriteRig, base: float, height: float, stretch: float, shift: float, color: Color) -> void:
	for x: int in rig.image.get_width():
		var top: float = (sin(x / stretch + shift) * 0.6 + sin(x / stretch * 2.3 + shift * 2.0) * 0.4) * height
		var y: int = int(base - top)
		_block(rig, x, y, 1, rig.image.get_height() - y, color)


func _turbine(rig: SpriteRig, x: float, top: float, bottom: float, angle: float) -> void:
	rig.shape([[Vector2(x, top), Vector2(x, bottom), 1.2, 2.2]], STEEL, false)
	for i: int in 3:
		var blade: Vector2 = Vector2.UP.rotated(deg_to_rad(angle + i * 120.0))
		rig.shape([[Vector2(x, top), Vector2(x, top) + blade * 30.0, 1.8, 0.5]], STEEL, false)
	rig.shape([[Vector2(x, top), Vector2(x, top), 2.2, 2.2]], STEEL, false)


## Hills with wind turbines and a small town.
func _far() -> void:
	var rig: SpriteRig = _canvas(1140, 210)
	_hills(rig, 95, 34, 90, 0.4, HILL_FAR)
	for spot: Array in [[120, 42, 10], [205, 56, 50], [610, 40, 80], [905, 48, 25], [1010, 60, 65]]:
		_turbine(rig, spot[0], spot[1], 130, spot[2])
	_hills(rig, 130, 24, 60, 2.1, HILL_MID)
	for i: int in 26:
		var x: int = 330 + i * 9
		var height: int = _rng.randi_range(8, 22)
		_block(rig, x, 158 - height, 8, 60, HILL_NEAR)
		for k: int in 3:
			if _rng.randi() % 2 == 0:
				rig.dot(Vector2(x + 1 + _rng.randi_range(0, 5), 158 - height + 3 + k * 5), LAMP[1])
	_hills(rig, 172, 14, 45, 4.0, HILL_NEAR)
	rig.image.save_png(OUT + "far.png")


func _tree(rig: SpriteRig, x: float, height: float) -> void:
	rig.shape([[Vector2(x, 180), Vector2(x + 2, 180 - height * 0.6), 3.5, 2.2]], WOOD, false)
	var puffs: Array = []
	for i: int in 6:
		var at: Vector2 = Vector2(x + sin(i * 2.1) * 13.0, 180 - height * (0.62 + 0.07 * i))
		puffs.append([at, at + Vector2(5, 0), 11.0 - i * 0.8, 10.0 - i * 0.8])
	rig.shape(puffs, LEAF, false)


func _lantern(rig: SpriteRig, x: float) -> void:
	rig.shape([[Vector2(x, 180), Vector2(x, 112), 1.8, 1.4], [Vector2(x, 113), Vector2(x + 9, 113), 1.3, 1.1]], WOOD, false)
	rig.shape([[Vector2(x + 9, 121), Vector2(x + 9, 121), 13, 13]], [Color(1, 0.75, 0.4, 0.10), Color(1, 0.75, 0.4, 0.10), Color(1, 0.75, 0.4, 0.10)], false)
	rig.shape([[Vector2(x + 9, 118), Vector2(x + 9, 124), 3.6, 3.6]], LAMP, false)


## Padded training post with worn rope wraps.
func _post(rig: SpriteRig, x: float) -> void:
	rig.shape([[Vector2(x, 180), Vector2(x, 138), 4.5, 4.5]], WOOD, false)
	for i: int in 3:
		rig.shape([[Vector2(x - 5, 146 + i * 8), Vector2(x + 5, 146 + i * 8), 2.0, 2.0]], STONE, false)
	rig.shape([[Vector2(x - 13, 152), Vector2(x + 13, 149), 1.8, 1.8]], WOOD, false)


## The weather station: dome, instrument mast and slatted box.
func _station(rig: SpriteRig, x: int) -> void:
	_block(rig, x, 126, 96, 54, STEEL[0])
	_block(rig, x, 126, 96, 3, STEEL[2])
	for i: int in 6:
		_block(rig, x + 8 + i * 15, 140, 8, 11, LAMP[1] if i in [1, 2, 4] else HILL_NEAR)
	_block(rig, x + 42, 158, 12, 22, HILL_NEAR)
	for y: int in range(-24, 0):
		var half: int = int(sqrt(24.0 * 24.0 - y * y))
		_block(rig, x + 30 - half, 126 + y, half * 2, 1, STEEL[1] if y > -16 else STEEL[2])
	_block(rig, x + 27, 103, 6, 23, HILL_NEAR)
	var mast: float = x + 78
	rig.shape([[Vector2(mast, 126), Vector2(mast, 50), 1.6, 1.1]], STEEL, false)
	rig.shape([[Vector2(mast - 14, 62), Vector2(mast + 14, 58), 0.9, 0.9]], STEEL, false)
	for cup: Vector2 in [Vector2(-14, 62), Vector2(14, 58), Vector2(3, 50)]:
		rig.shape([[Vector2(mast + cup.x, cup.y), Vector2(mast + cup.x, cup.y), 3.2, 3.2]], STEEL, false)
	# Windsock.
	rig.shape([[Vector2(mast, 76), Vector2(mast + 26, 81), 4.2, 2.0]], [Color("8f4d5e"), Color("bb6b72"), Color("d99088")], false)


func _near() -> void:
	var rig: SpriteRig = _canvas(1460, 182)
	for x: int in [40, 150, 365, 480, 905, 1080, 1290, 1400]:
		_tree(rig, x, _rng.randi_range(78, 112))
	_station(rig, 660)
	# Low stone wall running behind the arena.
	for row: int in 3:
		for i: int in 75:
			var x: int = i * 20 - (10 if row % 2 == 1 else 0)
			_block(rig, x, 158 + row * 8, 19, 7, STONE[0] if (i * 7 + row * 3) % 5 else Color("46496a"))
	_block(rig, 0, 154, 1460, 4, STONE[1])
	_block(rig, 0, 154, 1460, 1, STONE[2])
	for x: int in [95, 420, 600, 840, 1010, 1345]:
		_lantern(rig, x)
	for x: int in [250, 285, 540, 960, 1180, 1215]:
		_post(rig, x)
	rig.image.save_png(OUT + "near.png")


## Stone courtyard floor, with heavy pillars marking the stage ends.
func _ground() -> void:
	var rig: SpriteRig = _canvas(1640, 72)
	_block(rig, 0, 0, 1640, 72, Color("4a4d68"))
	_block(rig, 0, 0, 1640, 2, Color("8d92ad"))
	_block(rig, 0, 2, 1640, 2, Color("6a6f8c"))
	var y: int = 4
	var height: int = 9
	for row: int in 5:
		var width: int = 46 + row * 12
		var tones: Array = [Color("555974"), Color("5b5f7b"), Color("50546e")]
		for i: int in ceili(1640.0 / width) + 1:
			var x: int = i * width - (row % 2) * width / 2
			_block(rig, x, y, width - 1, height - 1, tones[(i * 5 + row * 2) % 3])
			_block(rig, x, y, width - 1, 1, Color("666b88"))
		y += height
		height += 3
	for x: int in [0, 1620]:
		_block(rig, x, 0, 20, 72, STONE[0])
		_block(rig, x + (19 if x == 0 else 0), 0, 1, 72, STONE[2])
	rig.image.save_png(OUT + "ground.png")
