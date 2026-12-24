extends SceneTree
## Draws Riko's lightning and Tavi's music effects in the style of the models:
## flat colors, dark outlines and white cores. The game shows them at half size.
## godot --headless --path . --script res://tools/generate_fighter_effects.gd

const OUTLINE: Color = Color("141023")
const VOLT: Array[Color] = [Color("2fb8c9"), Color("63f0e0"), Color("ffffff")]
const BEAT: Array[Color] = [Color("e8406c"), Color("ff7d9c"), Color("fff0f4")]
const BAR_COLORS: Array[Color] = [Color("ff5f87"), Color("ffc63a"), Color("7a4fe0")]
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
