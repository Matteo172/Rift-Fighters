class_name InputDisplay
extends Control
## Shows each player's direction and last motion, for testing input.
## Display only: nothing here affects gameplay.

const SHOW_FRAMES: int = 60
const DOT_GAP: float = 18.0

var _messages: Array[String] = ["", ""]
var _message_age: Array[int] = [0, 0]


## The match calls this once per logic frame, after input is sampled.
func refresh() -> void:
	for player: int in InputManager.PLAYER_COUNT:
		_message_age[player] += 1
		if _message_age[player] > SHOW_FRAMES:
			_messages[player] = ""
		var message: String = _describe(InputManager.buffers[player])
		if message != "":
			_messages[player] = message
			_message_age[player] = 0
	queue_redraw()


func _describe(buffer: InputBuffer) -> String:
	var buttons: Array = buffer.pressed_now()
	if not buttons.is_empty():
		var names: String = " + ".join(buttons).to_upper()
		var motion: String = String(buffer.motion()).to_upper()
		return motion + " + " + names if motion != "" else names
	var tap: String = buffer.double_tap()
	return "DOUBLE TAP " + tap.to_upper() if tap != "" else ""


func _draw() -> void:
	var font: Font = get_theme_default_font()
	for player: int in InputManager.PLAYER_COUNT:
		var left: float = 40.0 if player == 0 else size.x - 340.0
		draw_string(font, Vector2(left, 100.0),
			InputManager.device_name(InputManager.player_device[player]),
			HORIZONTAL_ALIGNMENT_LEFT, 300.0, 16, Color(1, 1, 1, 0.7))
		var x: int = InputManager.horizontal(player)
		var y: int = (int(InputManager.is_pressed(player, &"down"))
			- int(InputManager.is_pressed(player, &"up")))
		for row: int in range(-1, 2):
			for column: int in range(-1, 2):
				var lit: bool = row == y and column == x
				draw_circle(
					Vector2(left + 26.0 + column * DOT_GAP, 146.0 + row * DOT_GAP),
					7.0 if lit else 3.0, Color.WHITE if lit else Color(1, 1, 1, 0.35))
		draw_string(font, Vector2(left + 74.0, 154.0), _messages[player],
			HORIZONTAL_ALIGNMENT_LEFT, 230.0, 22, Color(0.98, 0.85, 0.3))
