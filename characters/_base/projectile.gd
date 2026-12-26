class_name Projectile
extends Node2D
## A moving attack sent out by a fighter. Its data is the move's "projectile" entry.
## CombatManager moves it and decides what it hits.

## Distance past the target before a homing shot turns around.
const TURN_AFTER: float = 90.0

var shooter: BaseFighter = null
var move: Dictionary = {}
var direction: int = 1
var percent: int = 100
## The fighter this can hit. Set by CombatManager.
var target: BaseFighter = null
## Real shots are limited to one move at a time per fighter and destroy each other.
var is_shot: bool = true
var removed: bool = false
## Helpers that stay on stage after hitting get on_hit() instead of being removed.
var stays: bool = false

var _size: Vector2 = Vector2.ZERO
## Pixels per frame.
var _speed: float = 0.0
## Lobbed shots rise, fall and end on the floor. Straight ones have no gravity.
var _rise: float = 0.0
var _gravity: float = 0.0
var _floor_y: float = 0.0
var _frames_left: int = 0
## Pixels per frame a shot steers up or down towards the target. It also turns around.
var _homing: float = 0.0
## Piercing shots hit several times, with a pause in between.
var _hits_left: int = 1
var _hit_every: int = 0
var _hit_pause: int = 0


func setup(from: BaseFighter, source_move: Dictionary, damage_percent: int) -> void:
	shooter = from
	FighterSprite.smooth(self)
	move = source_move
	percent = damage_percent
	direction = from.facing
	var data: Dictionary = move["projectile"]
	_size = Vector2(data["w"], data["h"])
	_speed = float(data["speed"]) + float(data.get("speed_step", 0.0)) * from.shot_index
	_homing = data.get("homing", 0.0)
	_hits_left = int(data.get("hits", 1))
	_hit_every = int(data.get("hit_every", 0))
	stays = _hits_left > 1
	_frames_left = int(data["lifetime"])
	_rise = data.get("rise", 0.0)
	_gravity = data.get("gravity", 0.0)
	_floor_y = from.position.y
	position = from.position + Vector2(direction * float(data["x"]), float(data["y"]))


func tick() -> void:
	position.x += _speed * direction
	position.y -= _rise
	_rise -= _gravity
	if _homing > 0.0:
		_steer()
	_hit_pause = maxi(0, _hit_pause - 1)
	_frames_left -= 1
	queue_redraw()


func _steer() -> void:
	var goal: float = target.position.y - target.body_height * 0.5 - _size.y * 0.5
	position.y = move_toward(position.y, goal, _homing)
	if (position.x - target.position.x) * direction > TURN_AFTER:
		direction = -direction


func is_expired(left_wall: float, right_wall: float) -> bool:
	if _gravity > 0.0 and position.y + _size.y >= _floor_y:
		return true
	return _hits_left <= 0 or _frames_left <= 0 or position.x < left_wall or position.x > right_wall


## The position is the top center of the box.
func get_box() -> Rect2:
	return Rect2(position.x - _size.x * 0.5, position.y, _size.x, _size.y)


func get_boxes() -> Array[Rect2]:
	return [get_box()] if _hit_pause == 0 else []


func on_hit() -> void:
	_hits_left -= 1
	_hit_pause = _hit_every


## Area where enemy attacks can destroy this. Shots cannot be destroyed that way.
func get_body() -> Rect2:
	return Rect2()


func _draw() -> void:
	if shooter.art != null and shooter.art.has_effect(move):
		var box: Rect2 = get_box()
		box.position -= position
		shooter.art.draw_effect(self, move, box, _frames_left)
		return
	# Placeholder: swaying bars.
	var bars: int = 5
	for i: int in bars:
		var width: float = _size.x * (1.0 - 0.15 * i)
		var sway: float = sin(_frames_left * 0.6 + i * 1.3) * 7.0
		draw_rect(Rect2(-width * 0.5 + sway, i * _size.y / bars, width, _size.y / bars - 4.0),
			shooter.accent_color if i % 2 == 0 else shooter.body_color.lightened(0.3))
