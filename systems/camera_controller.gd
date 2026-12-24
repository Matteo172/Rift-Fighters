class_name CameraController
extends Camera2D
## Follows the middle point of the fighters and zooms out when they move apart.
## Visual only: gameplay never reads the camera.

const VIEW: Vector2 = Vector2(1280.0, 720.0)
const MIN_ZOOM: float = 0.8
## Space kept around the fighters before zooming out.
const PADDING: float = 420.0
const FOLLOW: float = 0.18

var _left: float = 0.0
var _right: float = 0.0


func setup(left_wall: float, right_wall: float) -> void:
	_left = left_wall
	_right = right_wall


func follow(fighters: Array[BaseFighter], snap: bool = false) -> void:
	var a: float = fighters[0].position.x
	var b: float = fighters[1].position.x
	var speed: float = 1.0 if snap else FOLLOW
	var wanted: float = clampf(VIEW.x / (absf(a - b) + PADDING), MIN_ZOOM, 1.0)
	var level: float = lerpf(zoom.x, wanted, speed)
	zoom = Vector2(level, level)
	var half: float = VIEW.x * 0.5 / level
	var x: float = lerpf(position.x, (a + b) * 0.5, speed)
	# The bottom edge stays put, so zooming out only shows more sky.
	position = Vector2(clampf(x, _left + half, _right - half), VIEW.y - VIEW.y * 0.5 / level)


## The part of the stage that is on screen.
func view_rect() -> Rect2:
	var size: Vector2 = VIEW / zoom.x
	return Rect2(position - size * 0.5, size)
