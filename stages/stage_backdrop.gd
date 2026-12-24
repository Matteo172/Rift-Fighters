class_name StageBackdrop
extends Node2D
## Draws parallax layers behind the fighters. Art is shown at 2x.

const SCALE: float = 2.0
## Extra art beyond the walls, so screen shake never shows an edge.
const GROUND_MARGIN: float = 40.0

@export var sky: Texture2D
@export var far: Texture2D
@export var near: Texture2D
@export var ground: Texture2D

var _camera_x: float = 0.0
var _stage_center: float = 0.0
var _floor_y: float = 0.0


func setup(left_wall: float, right_wall: float, floor_y: float) -> void:
	_stage_center = (left_wall + right_wall) * 0.5
	_camera_x = _stage_center
	_floor_y = floor_y


func refresh(camera_x: float) -> void:
	_camera_x = camera_x
	queue_redraw()


func _draw() -> void:
	# The number is how fast a layer scrolls: 0 is stuck to the screen, 1 is the stage.
	_draw_layer(sky, 0.0, _floor_y + 40.0)
	_draw_layer(far, 0.25, _floor_y + 4.0)
	_draw_layer(near, 0.6, _floor_y + 4.0)
	_draw_layer(ground, 1.0, _floor_y + ground.get_height() * SCALE)


func _draw_layer(texture: Texture2D, scroll: float, bottom: float) -> void:
	var size: Vector2 = texture.get_size() * SCALE
	var center: float = _stage_center + (_camera_x - _stage_center) * (1.0 - scroll)
	var corner: Vector2 = Vector2(roundf(center - size.x * 0.5), bottom - size.y)
	draw_texture_rect(texture, Rect2(corner, size), false)
