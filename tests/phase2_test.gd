extends Node
## Phase 2 checks. Run with:
## godot --headless --path . res://tests/phase2_test.tscn

const ARENA: PackedScene = preload("res://stages/training_ground/training_ground.tscn")
const PAD: int = 0
const OTHER_PAD: int = 3

var _arena: Node2D
var _failures: int = 0


func _ready() -> void:
	_test_motions()
	_test_double_tap()
	_test_motion_through_fighter()
	_test_press_buffer()
	_test_assignment()
	_test_controller_claims()
	_test_devices_are_separate()
	_test_disconnect()
	InputManager.reset()
	print("RESULT: %s (%d failed)" % ["PASS" if _failures == 0 else "FAIL", _failures])
	get_tree().quit(mini(_failures, 1))


func _check(label: String, ok: bool) -> void:
	print(("ok    " if ok else "FAIL  ") + label)
	if not ok:
		_failures += 1


func _start() -> void:
	if _arena:
		_arena.free()
	InputManager.reset()
	_arena = ARENA.instantiate()
	add_child(_arena)
	_arena.set_physics_process(false)


func _buffer(directions: Array[int]) -> InputBuffer:
	var buffer: InputBuffer = InputBuffer.new()
	for direction: int in directions:
		buffer.push(direction, [])
	return buffer


func _key(code: Key, pressed: bool) -> void:
	var event: InputEventKey = InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _pad(device: int, button: JoyButton, pressed: bool) -> void:
	var event: InputEventJoypadButton = InputEventJoypadButton.new()
	event.device = device
	event.button_index = button
	event.pressed = pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _stick_x(device: int, value: float) -> void:
	var event: InputEventJoypadMotion = InputEventJoypadMotion.new()
	event.device = device
	event.axis = JOY_AXIS_LEFT_X
	event.axis_value = value
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _connect_pad(device: int, connected: bool) -> void:
	Input.joy_connection_changed.emit(device, connected)


## Presses and releases a key, updating the assignment after each. True if it started.
func _tap(assignment: DeviceAssignment, code: Key) -> bool:
	_key(code, true)
	var started: bool = assignment.update()
	_key(code, false)
	return assignment.update() or started


func _test_motions() -> void:
	_check("QCF detected", _buffer([5, 2, 2, 3, 3, 6]).motion() == &"qcf")
	_check("QCB detected", _buffer([5, 2, 2, 1, 1, 4]).motion() == &"qcb")
	_check("skipping the diagonal is not a QCF", _buffer([5, 2, 2, 6, 6]).motion() == &"")
	_check("reversed order is not a QCF", _buffer([6, 3, 2]).motion() == &"")
	_check("latest motion wins", _buffer([2, 3, 6, 5, 2, 1, 4]).motion() == &"qcb")
	_check("walking is not a motion", _buffer([5, 6, 6, 6, 5]).motion() == &"")
	var slow: Array[int] = [2, 2, 2, 2, 2, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 6]
	_check("motion slower than 15 frames fails", _buffer(slow).motion() == &"")
	_check("buffer holds 15 frames", _buffer(slow).size() == 15)


func _test_double_tap() -> void:
	_check("double tap forward", _buffer([5, 6, 6, 5, 5, 6]).double_tap() == &"forward")
	_check("double tap back", _buffer([5, 4, 5, 4]).double_tap() == &"back")
	_check("double tap fires once", _buffer([5, 6, 5, 6, 6]).double_tap() == &"")
	_check("single tap is not a dash", _buffer([5, 5, 6]).double_tap() == &"")
	var walk: Array[int] = [6, 6, 6, 6, 6, 6, 6, 6, 6, 6, 6, 6, 6, 5, 6]
	_check("walk, release, walk is not a dash", _buffer(walk).double_tap() == &"")


## Plays real left / right input through the arena for both players.
func _test_motion_through_fighter() -> void:
	_start()
	var p1_steps: Array[Array] = [[&"down"], [&"down", &"right"], [&"right"]]
	var p2_steps: Array[Array] = [[&"down"], [&"down", &"left"], [&"left"]]
	for i: int in 3:
		var p1: Array[StringName] = []
		var p2: Array[StringName] = []
		p1.assign(p1_steps[i])
		p2.assign(p2_steps[i])
		InputManager.set_scripted(0, p1)
		InputManager.set_scripted(1, p2)
		for frame: int in 3:
			_arena.tick()
	_check("QCF works facing right", InputManager.buffers[0].motion() == &"qcf")
	_check("QCF works facing left", InputManager.buffers[1].motion() == &"qcf")


func _test_press_buffer() -> void:
	# The jab lasts 15 frames: 0 to 14.
	_check("early press in recovery is kept", _punches_after_press_on(12) == 2)
	_check("press too early is dropped", _punches_after_press_on(7) == 1)


func _punches_after_press_on(frame: int) -> int:
	_start()
	var punches: int = 0
	for i: int in 25:
		var actions: Array[StringName] = []
		if i == 0 or i == frame:
			actions.append(&"light")
		InputManager.set_scripted(0, actions)
		_arena.tick()
		var fighter: BaseFighter = _arena.fighters[0]
		if fighter.state == BaseFighter.State.ATTACK and fighter.state_frame == 0:
			punches += 1
	return punches


func _test_assignment() -> void:
	InputManager.reset()
	_key(KEY_U, true)
	var assignment: DeviceAssignment = DeviceAssignment.new()
	assignment.update()
	_check("a key held on entry does not join", assignment.slots[0] == InputManager.NO_DEVICE)
	_key(KEY_U, false)
	assignment.update()
	_tap(assignment, KEY_UP)
	_check("first press becomes P1", assignment.slots[0] == InputManager.KEYBOARD_2)
	_check("one player can go on alone, without taking both slots",
		_tap(assignment, KEY_KP_4) and assignment.slots[1] == InputManager.NO_DEVICE)
	_tap(assignment, KEY_U)
	_check("second device becomes P2", assignment.slots[1] == InputManager.KEYBOARD_1)
	_tap(assignment, KEY_J)
	_check("block leaves the slot", assignment.slots[1] == InputManager.NO_DEVICE)
	_tap(assignment, KEY_U)
	_check("light starts when both are ready", _tap(assignment, KEY_U))
	_check("bindings reach the input manager",
		InputManager.player_device == [InputManager.KEYBOARD_2, InputManager.KEYBOARD_1])


func _test_controller_claims() -> void:
	InputManager.reset()
	var assignment: DeviceAssignment = DeviceAssignment.new()
	_connect_pad(PAD, true)
	_stick_x(PAD, 1.0)
	assignment.update()
	_check("stick drift does not join", assignment.slots[0] == InputManager.NO_DEVICE)
	_stick_x(PAD, 0.0)
	_pad(PAD, JOY_BUTTON_A, true)
	assignment.update()
	_pad(PAD, JOY_BUTTON_A, false)
	assignment.update()
	_check("controller connected on this screen can join", assignment.slots[0] == PAD)
	_connect_pad(PAD, false)
	assignment.update()
	_check("unplugging frees the slot", assignment.slots[0] == InputManager.NO_DEVICE)


func _test_devices_are_separate() -> void:
	_start()
	_connect_pad(PAD, true)
	InputManager.player_device = [InputManager.KEYBOARD_1, PAD]
	_key(KEY_D, true)
	_stick_x(PAD, -1.0)
	_arena.step()
	_check("keyboard and controller work together",
		_arena.fighters[0].position.x > 440.0 and _arena.fighters[1].position.x < 840.0)
	_key(KEY_D, false)
	_stick_x(PAD, 0.0)
	_key(KEY_LEFT, true)
	var before: float = _arena.fighters[1].position.x
	_arena.step()
	_check("an unassigned device does nothing", _arena.fighters[1].position.x == before)
	_key(KEY_LEFT, false)


func _test_disconnect() -> void:
	_start()
	_connect_pad(PAD, true)
	InputManager.player_device = [InputManager.KEYBOARD_1, PAD]
	_arena.step()
	_connect_pad(PAD, false)
	_check("losing a controller pauses", _arena.is_paused() and _arena.disconnect_panel.visible)
	_key(KEY_D, true)
	for i: int in 10:
		_arena.step()
	_key(KEY_D, false)
	_check("the match is frozen while paused", _arena.fighters[0].position.x == 440.0)
	_check("the other player cannot take the slot",
		InputManager.player_device[1] == InputManager.NO_DEVICE)
	# Windows may hand a reconnected controller a different ID.
	_connect_pad(OTHER_PAD, true)
	_arena.step()
	_pad(OTHER_PAD, JOY_BUTTON_X, true)
	_arena.step()
	_check("reconnected controller resumes the match",
		not _arena.is_paused() and InputManager.player_device[1] == OTHER_PAD)
	_arena.step()
	_check("the rejoin press does not punch", _arena.fighters[1].state == BaseFighter.State.IDLE)
	_pad(OTHER_PAD, JOY_BUTTON_X, false)
	_arena.step()
	_connect_pad(OTHER_PAD, false)
	_key(KEY_UP, true)
	_arena.step()
	_key(KEY_UP, false)
	_check("a free keyboard side can take over",
		not _arena.is_paused() and InputManager.player_device[1] == InputManager.KEYBOARD_2)
