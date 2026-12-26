extends MenuScreen
## Screen where each player presses a button to claim a device.
## The rules live in systems/device_assignment.gd.

var _assignment: DeviceAssignment = DeviceAssignment.new()


func tick() -> void:
	frame += 1
	if _assignment.update():
		next_scene = GameSession.MODE_SELECT
	elif _assignment.wants_back:
		next_scene = GameSession.TITLE
	queue_redraw()


func _draw() -> void:
	_draw_background()
	_draw_heading("CHOOSE YOUR CONTROLS", 120.0)
	for player: int in 2:
		var x: float = 190.0 + player * 480.0
		var device: int = _assignment.slots[player]
		var joined: bool = device != InputManager.NO_DEVICE
		draw_rect(Rect2(x, 190.0, 420.0, 330.0), Color(PLAYER_COLORS[player], 0.75 if joined else 0.35))
		_line(x, 240.0, "PLAYER %d" % (player + 1), 30, Color.WHITE)
		if not joined:
			if player == 1 and _assignment.slots[0] != InputManager.NO_DEVICE:
				_line(x, 420.0, "or play alone against the CPU", 20, Color(1, 1, 1, 0.7))
			_line(x, 370.0, "Press a button to join", 26, Color(1, 1, 1, 0.6 + 0.4 * sin(frame * 0.1)))
			continue
		_line(x, 285.0, InputManager.device_name(device), 22, GOLD)
		var actions: Array[StringName] = [
			&"punch", &"kick", &"dodge", &"skill_1", &"skill_2", &"awaken", &"pause"]
		for i: int in actions.size():
			var y: float = 328.0 + i * 27.0
			UiDraw.text(self, Vector2(x + 60.0, y), ControlBindings.label(actions[i]), 18, Color.WHITE)
			UiDraw.text(self, Vector2(x + 60.0, y), InputManager.bindings.name_of(device, actions[i]),
				18, Color.WHITE, HORIZONTAL_ALIGNMENT_RIGHT, 300.0)
	UiDraw.text(self, Vector2(0.0, 590.0),
		"Press Confirm to start" if _assignment.is_full()
		else "Press Confirm again to play alone" if _anyone_joined()
		else "Keyboard: WASD side or arrows side      Controller: A / Cross",
		26, GOLD if _anyone_joined() else Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, size.x)
	_draw_hint("Confirm: J, Space, Numpad 1, Enter or A / Cross      Leave a slot or go back: K, Esc, Numpad 2, Backspace or B / Circle")


func _anyone_joined() -> bool:
	return _assignment.slots != [InputManager.NO_DEVICE, InputManager.NO_DEVICE]


func _line(x: float, y: float, content: String, font_size: int, color: Color) -> void:
	UiDraw.text(self, Vector2(x, y), content, font_size, color, HORIZONTAL_ALIGNMENT_CENTER, 420.0)
