extends MenuScreen
## Remaps the keyboard halves and controllers. Saved to user://controls.cfg.
## This is the only screen that looks at raw keys, because it has to read any key.

const PROFILES: Array[int] = [
	ControlBindings.KEYBOARD_1, ControlBindings.KEYBOARD_2, ControlBindings.CONTROLLER,
]
const PROFILE_NAMES: Array[String] = ["KEYBOARD: WASD SIDE", "KEYBOARD: ARROWS SIDE", "CONTROLLER"]
## Waiting for a new key gives up after this many frames.
const LISTEN_FRAMES: int = 300
const DEADZONE_STEP: float = 0.05

var save_path: String = ControlBindings.SAVE_PATH
var profile_index: int = 0
var listening: bool = false
var message: String = ""

var _listen_left: int = 0


func _ready() -> void:
	_refresh()


func tick() -> void:
	if not listening:
		super()
		return
	frame += 1
	_listen_left -= 1
	if _listen_left <= 0:
		_stop_listening("Nothing changed")
	queue_redraw()


func _profile() -> int:
	return PROFILES[profile_index]


func _refresh() -> void:
	items = []
	var bindings: ControlBindings = InputManager.bindings
	for action: StringName in bindings.maps[_profile()]:
		items.append({"id": action, "text": ControlBindings.label(action),
			"value": bindings.name_of(_profile(), action)})
	if _profile() == ControlBindings.CONTROLLER:
		items.append({"id": "deadzone", "text": "Stick deadzone", "value": "<  %.2f  >" % bindings.deadzone})
	items.append({"id": "reset", "text": "Reset this page"})
	items.append({"id": "back", "text": "Back"})
	selected = mini(selected, items.size() - 1)


func _choose(id: String) -> void:
	message = ""
	match id:
		"deadzone": pass
		"reset":
			InputManager.bindings.reset_profile(_profile())
			_save("Reset to the defaults")
		"back": _go_back()
		_:
			listening = true
			_listen_left = LISTEN_FRAMES


func _adjust(id: String, step: int) -> void:
	message = ""
	if id == "deadzone":
		var bindings: ControlBindings = InputManager.bindings
		bindings.deadzone = clampf(snappedf(bindings.deadzone + step * DEADZONE_STEP, 0.01),
			ControlBindings.MIN_DEADZONE, ControlBindings.MAX_DEADZONE)
		_save("")
		return
	profile_index = posmod(profile_index + step, PROFILES.size())
	selected = 0
	_refresh()


func _go_back() -> void:
	next_scene = GameSession.OPTIONS


func _input(event: InputEvent) -> void:
	if not listening:
		return
	var code: int = _code_from(event)
	if code < 0:
		return
	if not ControlBindings.can_use(_profile(), code):
		message = "That one is reserved, try another"
		return
	var action: StringName = StringName(items[selected]["id"])
	var swapped: String = InputManager.bindings.rebind(_profile(), action, code)
	_save("Saved" if swapped == "" else "Saved. Swapped with " + swapped)
	_stop_listening(message)


## The key, button or trigger that was pressed, or -1 for anything else.
func _code_from(event: InputEvent) -> int:
	if _profile() != ControlBindings.CONTROLLER:
		var key: InputEventKey = event as InputEventKey
		return key.physical_keycode if key != null and key.pressed and not key.echo else -1
	var button: InputEventJoypadButton = event as InputEventJoypadButton
	if button != null and button.pressed:
		return button.button_index
	var motion: InputEventJoypadMotion = event as InputEventJoypadMotion
	if (motion != null and motion.axis in [JOY_AXIS_TRIGGER_LEFT, JOY_AXIS_TRIGGER_RIGHT]
			and motion.axis_value > InputManager.TRIGGER_THRESHOLD):
		return ControlBindings.TRIGGER_BASE + motion.axis
	return -1


func _stop_listening(text: String) -> void:
	listening = false
	message = text
	# The new key must not also move the cursor.
	input.prime()


func _save(text: String) -> void:
	var saved: bool = InputManager.bindings.save(save_path) == OK
	message = text if saved else "Could not save the controls file"
	_refresh()


func _draw() -> void:
	_draw_background(0.5)
	_draw_heading("CONTROLS", 70.0)
	for i: int in PROFILES.size():
		UiDraw.text(self, Vector2(100.0 + i * 360.0, 120.0), PROFILE_NAMES[i], 22,
			GOLD if i == profile_index else DIMMED, HORIZONTAL_ALIGNMENT_CENTER, 360.0)
	_draw_items(Vector2(390.0, 172.0), 500.0, 36.0, 22)
	var status: String = message
	if listening:
		status = "Press a %s for %s...  %d" % [
			"button" if _profile() == ControlBindings.CONTROLLER else "key",
			items[selected]["text"], ceili(_listen_left / 60.0)]
	UiDraw.text(self, Vector2(0.0, 660.0), status, 22, GOLD, HORIZONTAL_ALIGNMENT_CENTER, size.x)
	_draw_hint("Left / Right: change page      Confirm: set a new key      Menu keys always stay the same")
