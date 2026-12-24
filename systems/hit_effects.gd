class_name HitEffects
extends Node2D
## Hit sparks and screen shake. Visual only.
## TODO: original or royalty-free hit sounds per strength.

const SPARK_FRAMES: int = 10

var _sparks: Array[Dictionary] = []
var _shake: float = 0.0


func add_contact(point: Vector2, move: Dictionary, blocked: bool) -> void:
	var color: Color = Color(0.6, 0.85, 1.0) if blocked else Color(1.0, 0.9, 0.5)
	_sparks.append({
		"point": point, "age": 0, "color": color, "size": 20.0 + float(move["hitstop"]) * 5.0,
	})
	if not blocked:
		_shake = maxf(_shake, float(move["shake"]))


## Advances one frame and returns how far to offset the screen.
func refresh() -> Vector2:
	for spark: Dictionary in _sparks:
		spark["age"] += 1
	_sparks = _sparks.filter(
		func(spark: Dictionary) -> bool: return spark["age"] < SPARK_FRAMES)
	queue_redraw()
	_shake = -_shake * 0.85
	if absf(_shake) < 0.5:
		_shake = 0.0
	return Vector2(_shake, _shake * 0.5)


func _draw() -> void:
	for spark: Dictionary in _sparks:
		var progress: float = float(spark["age"]) / SPARK_FRAMES
		var reach: float = spark["size"] * (0.4 + progress)
		for i: int in 8:
			var ray: Vector2 = Vector2.RIGHT.rotated(TAU * i / 8.0 + 0.2)
			draw_line(spark["point"] + ray * reach * progress, spark["point"] + ray * reach,
				Color(spark["color"], 1.0 - progress), 5.0)
