class_name Encore
extends Projectile
## Tavi's afterimage. It waits, repeats one attack for less damage, then fades.
## It also disappears if it is hit, if Tavi is hit, or if it waits too long.

const ECHO_TINT: Color = Color(1.5, 0.6, 1.2, 0.7)
const GLOW: Color = Color(1.0, 0.42, 0.62, 0.6)

## Frames until the copied attack starts. Negative means it is attacking.
var _delay: int = 0
var _attack_frame: int = 0
var _age: int = 0


func setup_decoy(from: BaseFighter, data: Dictionary) -> void:
	shooter = from
	FighterSprite.smooth(self)
	position = from.position
	direction = from.facing
	percent = int(data["damage_percent"])
	is_shot = false
	_delay = int(data["delay"])
	_frames_left = int(data["lifetime"])


## Copies ground attacks only. Projectiles, throws and ultimates are ignored.
func copy(source: Dictionary) -> void:
	if not move.is_empty() or source["state"] == "jumping" or source.has("projectile"):
		return
	if source["input"] in ["punch", "kick", "skill_2"]:
		move = source


func tick() -> void:
	_age += 1
	if move.is_empty():
		_frames_left -= 1
		_face_target()
	elif _delay > 0:
		_delay -= 1
		_face_target()
	else:
		_attack_frame += 1
		if move.has("advance"):
			var advance: Dictionary = move["advance"]
			if _attack_frame >= int(advance["from"]) and _attack_frame <= int(advance["to"]):
				position.x += direction * float(advance["speed"])
	queue_redraw()


func is_expired(_left_wall: float, _right_wall: float) -> bool:
	if not shooter.is_awakened() and move.is_empty():
		return true
	if shooter.state in [BaseFighter.State.HITSTUN, BaseFighter.State.KNOCKDOWN, BaseFighter.State.KO]:
		return true
	if move.is_empty():
		return _frames_left <= 0
	return _attack_frame >= int(move["startup"]) + int(move["active"]) + int(move["recovery"])


func get_boxes() -> Array[Rect2]:
	var result: Array[Rect2] = []
	if not move.is_empty() and _delay == 0:
		for box: Rect2 in BaseFighter.active_boxes(move, _attack_frame, direction):
			box.position += position
			result.append(box)
	return result


## Enemy attacks that touch this area pop the decoy.
func get_body() -> Rect2:
	return Rect2(position.x - shooter.body_width * 0.5, position.y - shooter.body_height,
		shooter.body_width, shooter.body_height)


func _face_target() -> void:
	if target != null and target.position.x != position.x:
		direction = 1 if target.position.x > position.x else -1


func _draw() -> void:
	# A spotlight that spreads as the decoy appears.
	var spread: float = minf(1.0, _age / 10.0)
	for i: int in 3:
		draw_rect(Rect2(-(44.0 - i * 10.0) * spread, -2.0 - i * 4.0, (88.0 - i * 20.0) * spread, 6.0), GLOW)
	if shooter.art == null:
		draw_rect(Rect2(-30.0, -150.0 * spread, 60.0, 150.0 * spread), GLOW)
		return
	var attacking: bool = not move.is_empty() and _delay == 0
	var index: int = (
		shooter.art.attack_index(move, _attack_frame) if attacking
		else shooter.art.idle_index(_age))
	shooter.art.draw_copy(self, index, direction, ECHO_TINT)
	if attacking and shooter.art.has_effect(move):
		for box: Rect2 in BaseFighter.active_boxes(move, _attack_frame, direction):
			shooter.art.draw_effect(self, move, box, _attack_frame)
