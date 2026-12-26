extends SceneTree
## Builds the crouching and jumping punches that the 3D renders do not include.
## Each one joins the model's own punching upper body to its own crouching or
## jumping legs, turned at the belt. Sizes are in art pixels (640 x 640 frames).
## godot --headless --path . --script res://tools/build_model_poses.gd

const FRAME: int = 640
## Belt position in each frame that is used. All models share one rig.
const BELTS: Dictionary = {
	"light:0": Vector2(280, 392), "light:1": Vector2(294, 392), "light:2": Vector2(294, 392),
	"heavy:1": Vector2(292, 400), "heavy:2": Vector2(320, 416), "heavy:3": Vector2(320, 416),
	"crouch:1": Vector2(280, 468), "jump:2": Vector2(282, 300), "jump:3": Vector2(280, 335),
}
## Legs, then [upper body, turn in degrees] for windup, hit and follow-through.
const POSES: Dictionary = {
	"crouch_light": ["crouch:1", [["light:0", 12], ["light:1", 46], ["light:2", 40]]],
	"crouch_heavy": ["crouch:1", [["heavy:1", 10], ["heavy:2", 40], ["heavy:3", 36]]],
	"jump_light": ["jump:2", [["light:0", 10], ["light:1", 46], ["light:2", 38]]],
}


func _initialize() -> void:
	for id: String in ["riko", "tavi", "bram", "vesper"]:
		for pose: String in POSES:
			# Only Bram slams the ground with his fist. The others kick there.
			if pose == "crouch_heavy" and id != "bram":
				continue
			var sheet: Image = Image.create(FRAME * 3, FRAME, false, Image.FORMAT_RGBA8)
			var legs_key: String = POSES[pose][0]
			var legs: Image = _frame(id, legs_key)
			var hip: Vector2 = BELTS[legs_key]
			for i: int in 3:
				var body_key: String = POSES[pose][1][i][0]
				var joined: Image = _join(legs, hip, _frame(id, body_key), BELTS[body_key],
					deg_to_rad(POSES[pose][1][i][1]))
				sheet.blit_rect(joined, Rect2i(0, 0, FRAME, FRAME), Vector2i(FRAME * i, 0))
			sheet.save_png("res://characters/%s/sprites/%s_%s.png" % [id, id, pose])
	quit()


func _frame(id: String, key: String) -> Image:
	var path: String = "res://characters/%s/sprites/%s_%s.png" % [id, id, key.get_slice(":", 0)]
	var strip: Image = Image.load_from_file(ProjectSettings.globalize_path(path))
	strip.convert(Image.FORMAT_RGBA8)
	return strip.get_region(Rect2i(int(key.get_slice(":", 1)) * FRAME, 0, FRAME, FRAME))


func _join(legs: Image, hip: Vector2, body: Image, belt: Vector2, turn: float) -> Image:
	var result: Image = Image.create(FRAME, FRAME, false, Image.FORMAT_RGBA8)
	var top: int = int(hip.y) - 10
	result.blit_rect(legs, Rect2i(0, top, FRAME, FRAME - top), Vector2i(0, top))
	for y: int in FRAME:
		for x: int in FRAME:
			var from: Vector2 = (Vector2(x, y) - hip).rotated(-turn) + belt
			# Only the part above the belt belongs to the upper body.
			if from.y > belt.y - 2.0 or from.y < 0.0 or from.x < 0.0 or from.x > FRAME - 1.0:
				continue
			var color: Color = body.get_pixelv(Vector2i(from))
			if color.a > 0.0:
				result.set_pixel(x, y, result.get_pixel(x, y).blend(color))
	return result
