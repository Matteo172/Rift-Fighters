extends SceneTree
## Draws every fighter's effects (lightning, music, stone and lantern light) in the style of the models:
## flat colors, dark outlines and white cores. The game shows them at half size.
## godot --headless --path . --script res://tools/generate_fighter_effects.gd

const OUTLINE: Color = Color("141023")
const VOLT: Array[Color] = [Color("2fb8c9"), Color("63f0e0"), Color("ffffff")]
const BEAT: Array[Color] = [Color("e8406c"), Color("ff7d9c"), Color("fff0f4")]
const BAR_COLORS: Array[Color] = [Color("ff5f87"), Color("ffc63a"), Color("7a4fe0")]
const GLOW: Array[Color] = [Color("5fae2c"), Color("b6f25a"), Color("f8ffe0")]
const STONE: Array[Color] = [Color("5d5673"), Color("8f87a3"), Color("c3bcd1")]
const CRACK: Color = Color("ffb13d")
const FRAMES: int = 4


func _initialize() -> void:
	_sheet("riko/sprites/volt_parcel", Vector2i(150, 150), func(image: Image, i: int) -> void:
		_burst(image, Vector2(75, 75), 70.0, 11, i, VOLT))
	_sheet("tavi/sprites/high_note", Vector2i(120, 120), func(image: Image, i: int) -> void:
		_burst(image, Vector2(60, 60), 54.0, 8, i, BEAT))
	_sheet("riko/sprites/express_thunder", Vector2i(280, 620), _thunder)
	_sheet("tavi/sprites/bass_drop", Vector2i(176, 460), func(image: Image, i: int) -> void:
		_equalizer(image, 4, i, 0.72))
	_sheet("tavi/sprites/last_song", Vector2i(720, 200), func(image: Image, i: int) -> void:
		_equalizer(image, 16, i, 0.45))
	_sheet("bram/sprites/boulder", Vector2i(130, 130), _boulder)
	_sheet("bram/sprites/quake", Vector2i(600, 100), func(image: Image, i: int) -> void:
		_spikes(image, 13, i))
	_sheet("bram/sprites/bedrock", Vector2i(260, 400), func(image: Image, i: int) -> void:
		_spikes(image, 4, i))
	_sheet("vesper/sprites/lash", Vector2i(280, 64), _lash)
	_sheet("vesper/sprites/ground_fire", Vector2i(180, 140), func(image: Image, i: int) -> void:
		_flames(image, 4, i))
	_sheet("vesper/sprites/wisp", Vector2i(130, 130), func(image: Image, i: int) -> void:
		_burst(image, Vector2(65, 65), 60.0, 9, i, GLOW))
	_sheet("vesper/sprites/beacon", Vector2i(180, 480), _beacon)
	_sheet("vesper/sprites/lantern_lit", Vector2i(96, 132), func(image: Image, i: int) -> void:
		_lantern(image, i, true))
	_sheet("vesper/sprites/lantern_burst", Vector2i(380, 380), func(image: Image, i: int) -> void:
		_burst(image, Vector2(190, 190), 186.0, 15, i, GLOW))
	var dark: Image = Image.create(96, 132, false, Image.FORMAT_RGBA8)
	_lantern(dark, 0, false)
	dark.save_png("res://characters/vesper/sprites/lantern_dark.png")
	_sheet("riko/sprites/volt_trail", Vector2i(300, 130), func(image: Image, i: int) -> void:
		_trail(image, i, VOLT))
	_sheet("tavi/sprites/power_chord", Vector2i(240, 240), func(image: Image, i: int) -> void:
		_ripple(image, i, BEAT))
	_sheet("vesper/sprites/soul_wisp", Vector2i(150, 150), func(image: Image, i: int) -> void:
		_ripple(image, i, GLOW))
	quit()


func _sheet(path: String, cell: Vector2i, paint: Callable) -> void:
	var sheet: Image = Image.create(cell.x * FRAMES, cell.y, false, Image.FORMAT_RGBA8)
	for i: int in FRAMES:
		var image: Image = Image.create(cell.x, cell.y, false, Image.FORMAT_RGBA8)
		paint.call(image, i)
		sheet.blit_rect(image, Rect2i(Vector2i.ZERO, cell), Vector2i(cell.x * i, 0))
	sheet.save_png("res://characters/" + path + ".png")


## Spiky star like the ones in the renders. It turns a little every frame.
func _burst(image: Image, center: Vector2, radius: float, spikes: int, i: int, colors: Array[Color]) -> void:
	for y: int in range(maxi(0, int(center.y - radius)), mini(image.get_height(), int(center.y + radius))):
		for x: int in range(maxi(0, int(center.x - radius)), mini(image.get_width(), int(center.x + radius))):
			var away: Vector2 = Vector2(x, y) - center
			var turn: float = fposmod(away.angle() / TAU + i * 0.031, 1.0) * spikes
			var length: float = 0.80 + 0.20 * sin(floorf(turn) * 2.4 + i * 1.7)
			var edge: float = radius * lerpf(0.52, length, 1.0 - absf(fposmod(turn, 1.0) - 0.5) * 2.0)
			var reach: float = away.length()
			if reach > edge:
				continue
			var color: Color = OUTLINE
			if reach < edge * 0.38:
				color = colors[2]
			elif reach < edge * 0.66:
				color = colors[1]
			elif reach < edge - 4.0:
				color = colors[0]
			image.set_pixel(x, y, color)


## Speed lines that thin out backwards, with a bright head in front.
func _trail(image: Image, i: int, colors: Array[Color]) -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 70 + i
	for line: int in 5:
		var y: float = 22.0 + line * 21.0
		var from: Vector2 = Vector2(rng.randf_range(0.0, 90.0), y)
		var to: Vector2 = Vector2(210.0, y + rng.randf_range(-8.0, 8.0))
		for layer: int in 3:
			_line(image, from, to, [9.0, 5.0, 2.0][layer], [OUTLINE, colors[0], colors[1]][layer])
	_burst(image, Vector2(232, 65), 62.0, 11, i, colors)


## A spiky core inside rings that travel outwards.
func _ripple(image: Image, i: int, colors: Array[Color]) -> void:
	var center: Vector2 = Vector2(image.get_size()) * 0.5
	var most: float = center.x - 3.0
	for y: int in image.get_height():
		for x: int in image.get_width():
			var reach: float = Vector2(x, y).distance_to(center)
			if reach > most:
				continue
			var wave: float = fposmod(reach / most * 2.0 - i / 4.0, 1.0)
			if wave < 0.34 or reach > most - 5.0:
				image.set_pixel(x, y, OUTLINE if wave < 0.06 or wave > 0.28 else colors[1 if wave < 0.18 else 0])
	_burst(image, center, most * 0.62, 10, i, colors)


## Three forked bolts striking the ground.
func _thunder(image: Image, i: int) -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 40 + i
	var ground: float = image.get_height() - 46.0
	for layer: int in 4:
		rng.seed = 40 + i
		for bolt: int in 3:
			var at: Vector2 = Vector2(60.0 + bolt * 80.0 + rng.randf_range(-20, 20), 0.0)
			var foot: float = 90.0 + bolt * 50.0
			for step: int in 8:
				var t: float = (step + 1) / 8.0
				var next: Vector2 = Vector2(
					lerpf(at.x, foot, t * 0.5) + rng.randf_range(-34, 34) * (1.0 - t), ground * t)
				var width: float = lerpf(9.0, 15.0, t)
				_line(image, at, next, [width + 5.0, width, width * 0.66, width * 0.3][layer],
					OUTLINE if layer == 0 else VOLT[layer - 1])
				at = next
	_burst(image, Vector2(140, ground), 130.0, 13, i, VOLT)


func _line(image: Image, from: Vector2, to: Vector2, radius: float, color: Color) -> void:
	var steps: int = int(from.distance_to(to) / 3.0) + 1
	for step: int in steps + 1:
		var at: Vector2 = from.lerp(to, float(step) / steps)
		for y: int in range(int(-radius), int(radius) + 1):
			var half: int = int(sqrt(maxf(0.0, radius * radius - y * y)))
			image.fill_rect(Rect2i(int(at.x) - half, int(at.y) + y, half * 2, 1), color)


## Bars of a music equalizer that jump to the beat.
func _equalizer(image: Image, bars: int, i: int, lowest: float) -> void:
	var width: int = image.get_width() / bars
	var block: int = 20
	for bar: int in bars:
		var beat: float = 0.5 + 0.5 * sin(TAU * (i / float(FRAMES) + bar * 0.37))
		var rows: int = int(image.get_height() * lerpf(lowest, 1.0, beat)) / block
		for row: int in rows:
			var y: int = image.get_height() - (row + 1) * block
			var color: Color = BAR_COLORS[bar % 3]
			image.fill_rect(Rect2i(bar * width + 1, y, width - 2, block), OUTLINE)
			image.fill_rect(Rect2i(bar * width + 4, y + 2, width - 8, block - 4), color)
			image.fill_rect(Rect2i(bar * width + 4, y + 2, width - 8, 5), color.lightened(0.45))
			if row == rows - 1:
				image.fill_rect(Rect2i(bar * width + 4, y + 2, width - 8, block - 4), Color.WHITE)


## A lump of rock with glowing cracks, rolling a quarter turn per frame.
func _boulder(image: Image, i: int) -> void:
	var center: Vector2 = Vector2(65, 65)
	for y: int in 130:
		for x: int in 130:
			var away: Vector2 = Vector2(x, y) - center
			var angle: float = away.angle() - i * TAU / 4.0
			var edge: float = 54.0 + 5.0 * sin(angle * 5.0) + 3.0 * cos(angle * 3.0 + 1.0)
			var reach: float = away.length()
			if reach > edge:
				continue
			var spot: Vector2 = Vector2.from_angle(angle) * reach
			var color: Color = STONE[1] if away.y < 14.0 else STONE[0]
			if away.x - away.y > 48.0:
				color = STONE[2]
			if absf(spot.y + 9.0 * sin(spot.x * 0.16)) < 2.6 or (spot.y > 0.0 and absf(spot.x - 8.0 - 6.0 * sin(spot.y * 0.2)) < 2.4):
				color = CRACK
			if reach > edge - 5.0:
				color = OUTLINE
			image.set_pixel(x, y, color)


## Jagged rocks breaking out of the ground.
func _spikes(image: Image, count: int, i: int) -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 9
	var width: float = float(image.get_width()) / count
	for spike: int in count:
		var lean: float = rng.randf_range(-0.25, 0.25)
		var tall: float = image.get_height() * rng.randf_range(0.62, 0.98) * (0.86 + 0.14 * sin(i * 1.6 + spike))
		var middle: float = (spike + 0.5) * width
		for y: int in int(tall):
			var t: float = y / tall
			var half: float = width * 0.62 * (1.0 - t)
			var at: float = middle + lean * width * t * 2.0
			for x: int in range(int(at - half), int(at + half) + 1):
				if x < 0 or x >= image.get_width():
					continue
				var side: float = (x - at) / maxf(half, 1.0)
				var color: Color = STONE[2] if side > 0.35 else STONE[1] if side > -0.2 else STONE[0]
				if absf(side - 0.3 * sin(y * 0.11 + spike)) < 0.07 and t < 0.75:
					color = CRACK
				if half - absf(x - at) < 4.0:
					color = OUTLINE
				image.set_pixel(x, image.get_height() - 1 - y, color)


## A streak of lantern light that thins out towards the hand.
func _lash(image: Image, i: int) -> void:
	var middle: float = image.get_height() * 0.5
	for x: int in image.get_width():
		var t: float = float(x) / image.get_width()
		var half: float = 28.0 * sin(PI * pow(t, 1.7)) + 2.0
		var at: float = middle + 5.0 * sin(t * 9.0 + i * 1.6) * t
		for y: int in image.get_height():
			var part: float = absf(y - at) / half
			if part <= 1.0:
				image.set_pixel(x, y, GLOW[2] if part < 0.3 else GLOW[1] if part < 0.6
					else GLOW[0] if absf(y - at) < half - 3.0 else OUTLINE)


func _flames(image: Image, count: int, i: int) -> void:
	var width: float = float(image.get_width()) / count
	for flame: int in count:
		var tall: float = image.get_height() * (0.7 + 0.28 * sin(i * TAU / 4.0 + flame * 2.1))
		for y: int in int(tall):
			var t: float = y / tall
			var half: float = width * 0.56 * sqrt(1.0 - t)
			var at: float = (flame + 0.5) * width + 7.0 * sin(t * 5.0 + i + flame)
			for x: int in range(maxi(0, int(at - half)), mini(image.get_width(), int(at + half) + 1)):
				var part: float = absf(x - at) / maxf(half, 1.0) + t * 0.45
				image.set_pixel(x, image.get_height() - 1 - y, OUTLINE if half - absf(x - at) < 3.0
					else GLOW[2] if part < 0.4 else GLOW[1] if part < 0.75 else GLOW[0])


## A pillar of light with a wavy edge.
func _beacon(image: Image, i: int) -> void:
	var middle: float = image.get_width() * 0.5
	for y: int in image.get_height():
		var half: float = middle * (0.74 + 0.1 * sin(y * 0.045 + i * TAU / 4.0))
		half *= minf(1.0, 0.25 + y / 60.0)
		for x: int in image.get_width():
			var away: float = absf(x - middle)
			if away > half:
				continue
			var part: float = away / half
			var color: Color = GLOW[2] if part < 0.35 else GLOW[1] if part < 0.68 else GLOW[0]
			color.a = 0.88
			image.set_pixel(x, y, OUTLINE if half - away < 4.0 else color)


func _lantern(image: Image, i: int, lit: bool) -> void:
	var metal: Color = Color("d9a441") if lit else Color("7d6a4a")
	for part: Array in [[34, 4, 28, 8], [28, 12, 40, 8], [18, 20, 60, 12], [22, 32, 52, 76], [18, 108, 60, 20]]:
		image.fill_rect(Rect2i(part[0] - 4, part[1] - 4, part[2] + 8, part[3] + 8).intersection(
			Rect2i(0, 0, 96, 132)), OUTLINE)
	for part: Array in [[34, 4, 28, 8], [28, 12, 40, 8], [18, 20, 60, 12], [22, 32, 52, 76], [18, 108, 60, 20]]:
		image.fill_rect(Rect2i(part[0], part[1], part[2], part[3]), metal)
	image.fill_rect(Rect2i(29, 36, 38, 68), GLOW[0] if lit else Color("2a2740"))
	if lit:
		var tall: int = 50 + int(8.0 * sin(i * TAU / 4.0))
		for y: int in tall:
			var half: float = 16.0 * sin(PI * pow(1.0 - float(y) / tall, 0.6) * 0.95)
			image.fill_rect(Rect2i(int(48 - half), 102 - y, int(half * 2.0), 1), GLOW[1])
			image.fill_rect(Rect2i(int(48 - half * 0.5), 102 - y, int(half), 1), GLOW[2])
	image.fill_rect(Rect2i(46, 36, 4, 68), Color(metal, 1.0))
