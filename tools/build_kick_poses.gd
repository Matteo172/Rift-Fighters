extends SceneTree
## Builds kicks, which the 3D renders do not include, from each model's own parts:
## the straight back leg of the lunge is turned at the hip and joined to a standing,
## crouching or jumping body whose front leg is left out.
## Sizes are in art pixels (640 x 640 frames).
## godot --headless --path . --script res://tools/build_kick_poses.gd [-- fighter]

const FRAME: int = 640
const OUTLINE: Color = Color("141023")
## The leg in the lunge frame (heavy:2): its outline and the hip it turns around.
const LEG: PackedVector2Array = [
	Vector2(262, 428), Vector2(338, 428), Vector2(326, 470), Vector2(300, 520),
	Vector2(300, 640), Vector2(120, 640), Vector2(120, 540), Vector2(230, 470)]
const LEG_HIP: Vector2 = Vector2(312, 436)
## Vesper's coat hides her leg, so only the boot is cut out and a sleeve of coat is drawn.
const BOOT: PackedVector2Array = [
	Vector2(170, 528), Vector2(272, 528), Vector2(262, 640), Vector2(120, 640), Vector2(120, 560)]
const COAT_FIGHTER: String = "vesper"
const COAT: Array[Color] = [Color("3a55c8"), Color("2a3a9a"), Color("f0b43c")]

## Pose -> body frame, belt, front leg to leave out, hip of the kicking leg, then three
## frames of [body turn, leg turn] in degrees: windup, hit and follow-through.
const POSES: Dictionary = {
	"kick": ["idle:0", Vector2(282, 402),
		[Vector2(304, 440), Vector2(420, 400), Vector2(420, 640), Vector2(284, 640), Vector2(306, 520)],
		Vector2(296, 424), [[4, -62], [-20, -128], [-10, -104]]],
	"crouch_kick": ["crouch:1", Vector2(280, 468),
		[Vector2(300, 460), Vector2(326, 446), Vector2(440, 452), Vector2(440, 640), Vector2(300, 640)],
		Vector2(292, 512), [[4, -97], [-14, -106], [-8, -101]]],
	"jump_kick": ["jump:2", Vector2(282, 300),
		[Vector2(296, 298), Vector2(330, 282), Vector2(440, 274), Vector2(440, 520), Vector2(330, 520), Vector2(296, 400)],
		Vector2(296, 322), [[0, -60], [-16, -98], [-10, -86]]],
}


func _initialize() -> void:
	var ids: PackedStringArray = OS.get_cmdline_user_args()
	if ids.is_empty():
		ids = ["riko", "tavi", "bram", "vesper"]
	for id: String in ids:
		var leg: Image = _leg_of(id)
		for pose: String in POSES:
			var data: Array = POSES[pose]
			var sheet: Image = Image.create(FRAME * 3, FRAME, false, Image.FORMAT_RGBA8)
			for i: int in 3:
				var image: Image = _kick(id, _frame(id, data[0]), data, leg, data[4][i][0], data[4][i][1])
				sheet.blit_rect(image, Rect2i(0, 0, FRAME, FRAME), Vector2i(FRAME * i, 0))
			sheet.save_png("res://characters/%s/sprites/%s_%s.png" % [id, id, pose])
	quit()


func _kick(id: String, body: Image, data: Array, leg: Image, lean: float, turn: float) -> Image:
	var result: Image = Image.create(FRAME, FRAME, false, Image.FORMAT_RGBA8)
	var belt: Vector2 = data[1]
	_erase_front_leg(id, body, data)
	# The supporting leg, then the kick, then the leaning upper body over the joint.
	for y: int in range(int(belt.y) - 12, FRAME):
		for x: int in FRAME:
			result.set_pixel(x, y, body.get_pixel(x, y))
	_paste(result, leg, LEG_HIP, data[3], deg_to_rad(turn), FRAME)
	_paste(result, body, belt, belt, deg_to_rad(lean), int(belt.y) + 8)
	return result


## The coat keeps its shape, so only what sticks out in front of it goes.
func _erase_front_leg(id: String, body: Image, data: Array) -> void:
	var shape: PackedVector2Array = PackedVector2Array(data[2])
	if id == COAT_FIGHTER and data[0] == "idle:0":
		return
	for y: int in range(int(data[1].y) - 14, FRAME):
		for x: int in range(348 if id == COAT_FIGHTER else 0, FRAME):
			if Geometry2D.is_point_in_polygon(Vector2(x, y), shape):
				body.set_pixel(x, y, Color.TRANSPARENT)


## Draws an image turned around a point. Rows below `bottom` of the source are skipped.
func _paste(target: Image, source: Image, pivot: Vector2, at: Vector2, turn: float, bottom: int) -> void:
	for y: int in FRAME:
		for x: int in FRAME:
			var from: Vector2 = (Vector2(x, y) - at).rotated(-turn) + pivot
			if from.x < 0.0 or from.y < 0.0 or from.x > FRAME - 1.0 or from.y > bottom - 1.0:
				continue
			var color: Color = source.get_pixelv(Vector2i(from))
			if color.a > 0.0:
				target.set_pixel(x, y, target.get_pixel(x, y).blend(color))


func _leg_of(id: String) -> Image:
	var lunge: Image = _frame(id, "heavy:2")
	var shape: PackedVector2Array = BOOT if id == COAT_FIGHTER else LEG
	var result: Image = Image.create(FRAME, FRAME, false, Image.FORMAT_RGBA8)
	if id == COAT_FIGHTER:
		_draw_coat(result, LEG_HIP, Vector2(236, 548))
	for y: int in range(400, FRAME):
		for x: int in FRAME:
			if Geometry2D.is_point_in_polygon(Vector2(x, y), shape):
				var color: Color = lunge.get_pixel(x, y)
				if color.a > 0.0:
					result.set_pixel(x, y, color)
	return result


## A tapered piece of coat with a gold hem, from the hip to the boot.
func _draw_coat(image: Image, from: Vector2, to: Vector2) -> void:
	var along: Vector2 = (to - from).normalized()
	var length: float = from.distance_to(to)
	for y: int in range(380, FRAME):
		for x: int in FRAME:
			var away: Vector2 = Vector2(x, y) - from
			var t: float = away.dot(along) / length
			if t < -0.15 or t > 1.0:
				continue
			var side: float = away.dot(along.orthogonal())
			var half: float = lerpf(38.0, 31.0, t)
			if absf(side) > half:
				continue
			var color: Color = COAT[0] if side < 8.0 else COAT[1]
			if t > 0.9:
				color = COAT[2]
			if absf(side) > half - 5.0 or t > 0.97:
				color = OUTLINE
			image.set_pixel(x, y, color)


func _frame(id: String, key: String) -> Image:
	var path: String = "res://characters/%s/sprites/%s_%s.png" % [id, id, key.get_slice(":", 0)]
	var strip: Image = Image.load_from_file(ProjectSettings.globalize_path(path))
	strip.convert(Image.FORMAT_RGBA8)
	return strip.get_region(Rect2i(int(key.get_slice(":", 1)) * FRAME, 0, FRAME, FRAME))
