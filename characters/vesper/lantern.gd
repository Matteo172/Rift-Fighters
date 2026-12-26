class_name Lantern
extends Projectile
## Vesper's planted lantern. It stays until it is broken or the round ends.

## The lantern hangs on a post, so standing and crouching attacks can both reach it.
const POST: Rect2 = Rect2(-18.0, -124.0, 36.0, 124.0)

var lit: bool = true

var _age: int = 0
## Frames since the lantern was planted or last used.
var _wait: int = 0
var _ready_after: int = 0
## Frames left of the burst. The burst can hit once.
var _burst_frames: int = 0
var _burst_hit: bool = false
var _burst_length: int = 0
## Size of the burst that is going on.
var _shown_size: float = 0.0
var _data: Dictionary = {}


func setup_lantern(from: BaseFighter, data: Dictionary) -> void:
	shooter = from
	FighterSprite.smooth(self)
	direction = from.facing
	position = from.position + Vector2(direction * float(data["x"]), 0.0)
	move = (data["burst"] as Dictionary).duplicate()
	_data = data
	is_shot = false
	stays = true
	_ready_after = int(data["ready_after"])
	_burst_length = int(data["burst_frames"])


## Larger while Vesper is awakened.
func burst_size() -> float:
	return _data["great_burst_size"] if shooter.is_awakened() else _data["burst_size"]


func is_ready() -> bool:
	return _wait >= _ready_after


## Bursts if lit, lights up again if not.
func use() -> void:
	_wait = 0
	if lit:
		var great: bool = shooter.is_awakened()
		move["damage"] = _data["great_burst_damage"] if great else _data["burst"]["damage"]
		_shown_size = burst_size()
		_burst_frames = _burst_length
		_burst_hit = false
		direction = 1 if target.position.x >= position.x else -1
	lit = not lit


func tick() -> void:
	_age += 1
	_wait += 1
	_burst_frames = maxi(0, _burst_frames - 1)
	queue_redraw()


func is_expired(_left_wall: float, _right_wall: float) -> bool:
	return false


func on_hit() -> void:
	_burst_hit = true


func get_boxes() -> Array[Rect2]:
	if _burst_frames == 0 or _burst_hit:
		return []
	return [_burst_box(position)]


func get_body() -> Rect2:
	return Rect2(position + POST.position, POST.size)


func _burst_box(center: Vector2) -> Rect2:
	return Rect2(center.x - _shown_size * 0.5, center.y - _shown_size, _shown_size, _shown_size)


func _draw() -> void:
	draw_rect(Rect2(-5.0, -70.0, 10.0, 70.0), Color("141023"))
	draw_rect(Rect2(-2.0, -70.0, 4.0, 68.0), Color("8a6330"))
	draw_rect(Rect2(-14.0, -6.0, 28.0, 6.0), Color("141023"))
	var box: Rect2 = Rect2(-24.0, -126.0, 48.0, 66.0)
	if shooter.art == null:
		draw_rect(box, shooter.accent_color if lit else Color.DIM_GRAY)
	else:
		if lit:
			draw_circle(Vector2(0.0, -90.0), 44.0 if is_ready() else 26.0, Color(shooter.accent_color, 0.16))
		shooter.art.draw_effect(self, {"id": "lantern_lit" if lit else "lantern_dark"}, box, _age)
	if _burst_frames > 0:
		if shooter.art == null:
			draw_rect(_burst_box(Vector2.ZERO), Color(shooter.accent_color, 0.6))
		else:
			shooter.art.draw_effect(self, {"id": "lantern_burst"}, _burst_box(Vector2.ZERO), _burst_frames)
