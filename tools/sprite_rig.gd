class_name SpriteRig
extends RefCounted
## Draws simple pixel-art figures from rounded shapes. Used only by the art
## generators in /tools, never by the game itself.

const OUTLINE: Color = Color("141a2b")
const LIGHT: Vector2 = Vector2(0.35, -0.94)

var image: Image
var origin: Vector2


func _init(size: Vector2i, feet: Vector2) -> void:
	image = Image.create(size.x, size.y, false, Image.FORMAT_RGBA8)
	origin = feet


## Draws several [from, to, radius_from, radius_to] parts as one outlined shape.
## The ramp is [shadow, base, highlight].
func shape(parts: Array, ramp: Array, outlined: bool = true) -> void:
	if outlined:
		for part: Array in parts:
			_capsule(part, [OUTLINE, OUTLINE, OUTLINE], 1.0)
	for part: Array in parts:
		_capsule(part, ramp, 0.0)


func dot(at: Vector2, color: Color) -> void:
	_plot(Vector2i((at + origin).floor()), color)


## A tapered curved streak. Angles are in degrees: 0 is forward, -90 is up.
func arc(center: Vector2, radius: Vector2, from: float, to: float, width: float,
		color: Color) -> void:
	var steps: int = 48
	for i: int in steps + 1:
		var t: float = float(i) / steps
		var angle: float = deg_to_rad(lerpf(from, to, t))
		var at: Vector2 = center + Vector2(cos(angle), sin(angle)) * radius
		var size: float = maxf(0.6, width * sin(PI * minf(1.0, t * 0.75 + 0.12)))
		_capsule([at, at, size, size], [color, color, color], 0.0)


## Middle joint of a two-part limb. Bend 1 is a knee, -1 is an elbow.
static func joint(from: Vector2, to: Vector2, upper: float, lower: float, bend: float) -> Vector2:
	var offset: Vector2 = to - from
	var length: float = clampf(offset.length(), 0.01, upper + lower - 0.01)
	var along: float = (upper * upper - lower * lower + length * length) / (2.0 * length)
	var side: float = sqrt(maxf(0.0, upper * upper - along * along))
	var direction: Vector2 = offset.normalized()
	return from + direction * along + Vector2(direction.y, -direction.x) * side * bend


## Pulls a target back so the limb never stretches.
static func reach(from: Vector2, to: Vector2, limit: float) -> Vector2:
	return from + (to - from).limit_length(limit - 0.01)


func _capsule(part: Array, ramp: Array, extra: float) -> void:
	var a: Vector2 = part[0] + origin
	var b: Vector2 = part[1] + origin
	var ra: float = part[2] + extra
	var rb: float = part[3] + extra
	var pad: float = maxf(ra, rb) + 1.0
	var low: Vector2 = a.min(b) - Vector2(pad, pad)
	var high: Vector2 = a.max(b) + Vector2(pad, pad)
	var line: Vector2 = b - a
	var length_squared: float = line.length_squared()
	for y: int in range(floori(low.y), ceili(high.y)):
		for x: int in range(floori(low.x), ceili(high.x)):
			var p: Vector2 = Vector2(x + 0.5, y + 0.5)
			var t: float = 0.0
			if length_squared > 0.0:
				t = clampf((p - a).dot(line) / length_squared, 0.0, 1.0)
			var radius: float = lerpf(ra, rb, t)
			var away: Vector2 = p - (a + line * t)
			if away.length() > radius:
				continue
			var light: float = away.dot(LIGHT) / maxf(radius, 0.1)
			var tone: int = 2 if light > 0.42 else (0 if light < -0.3 else 1)
			_plot(Vector2i(x, y), ramp[tone])


func _plot(at: Vector2i, color: Color) -> void:
	if Rect2i(Vector2i.ZERO, image.get_size()).has_point(at):
		image.set_pixelv(at, image.get_pixelv(at).blend(color))
