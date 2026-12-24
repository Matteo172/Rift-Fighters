class_name FighterSprite
extends RefCounted
## Picks and draws the sprite frame that matches a fighter's state.
## Display only. The frames are listed in the character's animations.json.

const FLASH_FRAMES: int = 4

var animations: Dictionary = {}
var columns: int = 1
var cell: Vector2 = Vector2.ZERO

var _sheet: Texture2D = null
var _origin: Vector2 = Vector2.ZERO
var _scale: float = 1.0
var _effects: Dictionary = {}


## Returns null for characters that have no art yet. They are drawn as boxes.
static func load_from(folder: String) -> FighterSprite:
	var path: String = folder.path_join("animations.json")
	if not FileAccess.file_exists(path):
		return null
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	var sprite: FighterSprite = FighterSprite.new()
	sprite.animations = data["animations"]
	sprite.columns = int(data["columns"])
	sprite.cell = Vector2(data["cell"][0], data["cell"][1])
	sprite._origin = Vector2(data["origin"][0], data["origin"][1])
	sprite._scale = data["scale"]
	sprite._sheet = load(folder.path_join(data["sheet"]))
	for id: String in data["effects"]:
		var effect: Dictionary = data["effects"][id]
		effect["texture"] = load(folder.path_join(effect["sheet"]))
		sprite._effects[id] = effect
	return sprite


func draw(fighter: BaseFighter) -> void:
	var tint: Color = Color.WHITE
	if fighter.state == BaseFighter.State.HITSTUN and fighter.state_frame < FLASH_FRAMES:
		tint = Color(2.6, 2.6, 2.6)
	elif fighter.is_invincible():
		tint = Color(1.25, 1.25, 1.35)
	_draw_frame(fighter, Vector2.ZERO, tint)
	if has_effect(fighter.current_move):
		for box: Rect2 in fighter.get_hitboxes():
			box.position -= fighter.position
			draw_effect(fighter, fighter.current_move, box, fighter.state_frame)


## Colored copies behind the fighter, for power-ups.
func draw_glow(fighter: BaseFighter, color: Color, distance: float) -> void:
	for side: Vector2 in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP]:
		_draw_frame(fighter, side * distance, color)


func has_effect(move: Dictionary) -> bool:
	return _effects.has(move.get("id", ""))


## Draws a looping effect on a box, in local coordinates.
func draw_effect(canvas: Node2D, move: Dictionary, box: Rect2, frame: int) -> void:
	var effect: Dictionary = _effects[move["id"]]
	var texture: Texture2D = effect["texture"]
	var count: int = int(effect["count"])
	var size: Vector2 = Vector2(texture.get_width() / float(count), texture.get_height())
	var index: int = frame / int(effect["ticks"]) % count
	if effect.get("fill", false):
		# Shows the top of the drawing, so a growing box looks like rising ink.
		var shown: Vector2 = (box.size / _scale).min(size)
		canvas.draw_texture_rect_region(texture, Rect2(box.position, shown * _scale),
			Rect2(Vector2(index * size.x, 0.0), shown))
		return
	var area: Rect2 = Rect2(
		box.get_center().x - size.x * _scale * 0.5, box.end.y - size.y * _scale,
		size.x * _scale, size.y * _scale)
	canvas.draw_texture_rect_region(texture, area, Rect2(Vector2(index * size.x, 0.0), size))


## The sheet index for the fighter's current state and frame.
func frame_index(fighter: BaseFighter) -> int:
	var frame: int = fighter.state_frame
	match fighter.state:
		BaseFighter.State.IDLE:
			if fighter.pose != "" and not _is_over(fighter.pose, fighter.pose_frame):
				return _play(fighter.pose, fighter.pose_frame)
			return _loop("idle", frame)
		BaseFighter.State.WALK:
			var forward: bool = fighter.velocity.x * fighter.facing >= 0.0
			return _loop("walk" if forward else "walk_back", frame)
		BaseFighter.State.CROUCH:
			return _play("crouch", frame)
		BaseFighter.State.JUMP:
			return _by_speed("jump", fighter)
		BaseFighter.State.DASH:
			var stats: Dictionary = fighter.stats
			if fighter.is_dashing_forward():
				return _stretch("dash", frame, int(stats["dash_frames"]))
			return _stretch("backdash", frame, int(stats["backdash_frames"]))
		BaseFighter.State.ATTACK:
			return attack_index(fighter.current_move, frame)
		BaseFighter.State.BLOCK:
			return _play("block_crouch" if fighter.crouching else "block", frame)
		BaseFighter.State.BLOCKSTUN:
			return _play("blockstun_crouch" if fighter.crouching else "blockstun", frame)
		BaseFighter.State.HITSTUN:
			return _by_speed("hit_air", fighter) if fighter.airborne else _play("hit", frame)
		BaseFighter.State.GETUP:
			return _stretch("getup", frame, BaseFighter.GETUP_FRAMES)
	# Knocked down or K.O.
	return _play("knockdown", frame)


func _draw_frame(fighter: BaseFighter, offset: Vector2, tint: Color) -> void:
	draw_copy(fighter, frame_index(fighter), fighter.facing, tint, offset)


## Draws one frame on any node, such as a decoy.
func draw_copy(canvas: Node2D, index: int, side: int, tint: Color,
		offset: Vector2 = Vector2.ZERO) -> void:
	var source: Rect2 = Rect2(Vector2(index % columns, index / columns) * cell, cell)
	# Negative X scale mirrors the art when facing left.
	canvas.draw_set_transform(offset, 0.0, Vector2(_scale * side, _scale))
	canvas.draw_texture_rect_region(_sheet, Rect2(-_origin, cell), source, tint)
	canvas.draw_set_transform(Vector2.ZERO)


## Spreads each phase's drawings over the frame data from moves.json.
func attack_index(move: Dictionary, frame: int) -> int:
	var entry: Dictionary = animations[move["id"]]
	var index: int = int(entry["start"])
	for phase: String in ["startup", "active", "recovery"]:
		var length: int = int(move[phase])
		var count: int = int(entry[phase])
		if frame < length:
			return index + frame * count / length
		frame -= length
		index += count
	return index - 1


## For menus: idle loops, everything else plays once.
func animation_index(id: String, frame: int) -> int:
	return _loop(id, frame) if id == "idle" else _play(id, frame)


func idle_index(frame: int) -> int:
	return _loop("idle", frame)


func _loop(id: String, frame: int) -> int:
	var entry: Dictionary = animations[id]
	return int(entry["start"]) + frame / int(entry["ticks"]) % int(entry["count"])


## Plays once and holds the last drawing.
func _play(id: String, frame: int) -> int:
	var entry: Dictionary = animations[id]
	return int(entry["start"]) + mini(frame / int(entry["ticks"]), int(entry["count"]) - 1)


func _is_over(id: String, frame: int) -> bool:
	# The winner holds the victory pose until the next round.
	return id != "victory" and frame >= int(animations[id]["ticks"]) * int(animations[id]["count"])


func _stretch(id: String, frame: int, length: int) -> int:
	var entry: Dictionary = animations[id]
	return int(entry["start"]) + clampi(frame * int(entry["count"]) / length, 0, int(entry["count"]) - 1)


## Rising shows the first drawings and falling shows the last ones.
func _by_speed(id: String, fighter: BaseFighter) -> int:
	var entry: Dictionary = animations[id]
	var top_speed: float = float(fighter.stats["jump_height"])
	var progress: float = clampf(fighter.velocity.y / top_speed * 0.5 + 0.5, 0.0, 0.999)
	return int(entry["start"]) + int(progress * int(entry["count"]))
