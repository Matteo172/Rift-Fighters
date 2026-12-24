extends Node
## Turns keyboards and controllers into virtual actions for each player.
## Gameplay code reads actions from here, never raw keys or joypad buttons.
##
## Each player is bound to one device: a keyboard half or a controller ID.
## The key and button layout is in control_bindings.gd.

## Sent when a bound controller disconnects. The match pauses on this.
signal player_device_lost(player: int)

const NO_DEVICE: int = -1
## Keyboard halves use negative IDs. Zero and up are Godot joypad IDs.
const KEYBOARD_1: int = -2
const KEYBOARD_2: int = -3
## Not a real device: a CpuController presses the buttons.
const CPU: int = -4
const PLAYER_COUNT: int = 2

const DIRECTIONS: Array[StringName] = [&"up", &"down", &"left", &"right"]
const BUTTONS: Array[StringName] = [
	&"light", &"heavy", &"special", &"block", &"ultimate", &"dash", &"pause",
]

## Menus use fixed controls, so a bad remap can never lock anyone out.
const MENU_ACTIONS: Array[StringName] = [
	&"up", &"down", &"left", &"right", &"confirm", &"back",
]
const MENU_KEYS: Dictionary = {
	KEYBOARD_1: {
		&"up": [KEY_W], &"down": [KEY_S], &"left": [KEY_A], &"right": [KEY_D],
		&"confirm": [KEY_U, KEY_SPACE], &"back": [KEY_J, KEY_ESCAPE],
	},
	KEYBOARD_2: {
		&"up": [KEY_UP], &"down": [KEY_DOWN], &"left": [KEY_LEFT], &"right": [KEY_RIGHT],
		&"confirm": [KEY_KP_4, KEY_ENTER, KEY_KP_ENTER], &"back": [KEY_KP_1, KEY_BACKSPACE],
	},
}
const JOY_DIRECTIONS: Dictionary = {
	&"up": JOY_BUTTON_DPAD_UP, &"down": JOY_BUTTON_DPAD_DOWN,
	&"left": JOY_BUTTON_DPAD_LEFT, &"right": JOY_BUTTON_DPAD_RIGHT,
}

const TRIGGER_THRESHOLD: float = 0.5
## Stick component needed for a direction, giving eight equal 45 degree sectors.
const STICK_SECTOR: float = 0.383

var bindings: ControlBindings = ControlBindings.new()
## Device bound to each player. The defaults let a match scene run on its own.
var player_device: Array[int] = [KEYBOARD_1, KEYBOARD_2]
var buffers: Array[InputBuffer] = [InputBuffer.new(), InputBuffer.new()]

var _joypads: Array[int] = []
## While locked, fighters get no input. Menus can still use raw_just_pressed().
var locked: bool = false

var _raw: Array[Dictionary] = [{}, {}]
var _raw_previous: Array[Dictionary] = [{}, {}]
var _held: Array[Dictionary] = [{}, {}]
var _previous: Array[Dictionary] = [{}, {}]
## Scripted input for the CPU, tests and, later, replays. Null means read devices.
var _scripted: Array = [null, null]


func _ready() -> void:
	bindings.load_from()
	_joypads = Input.get_connected_joypads()
	Input.joy_connection_changed.connect(_on_joy_connection_changed)


## Reads both players once. The match calls this at the start of each logic frame.
## Facing (1 right, -1 left) makes buffered directions relative to the opponent.
func sample(facings: Array[int]) -> void:
	for player: int in PLAYER_COUNT:
		_previous[player] = _held[player]
		_raw_previous[player] = _raw[player]
		_raw[player] = _read_player(player)
		_held[player] = {} if locked else _raw[player]
		var pressed: Array[StringName] = []
		for action: StringName in BUTTONS:
			if just_pressed(player, action):
				pressed.append(action)
		var vertical: int = int(is_pressed(player, &"up")) - int(is_pressed(player, &"down"))
		var numpad: int = 5 + horizontal(player) * facings[player] + 3 * vertical
		buffers[player].push(numpad, pressed)


## Forgets old input and ignores buttons that are already held down.
func prime() -> void:
	for player: int in PLAYER_COUNT:
		_raw[player] = _read_player(player)
		_raw_previous[player] = _raw[player]
		_held[player] = {} if locked else _raw[player]
		_previous[player] = _held[player]
		buffers[player].clear()


func is_pressed(player: int, action: StringName) -> bool:
	return _held[player].get(action, false)


func just_pressed(player: int, action: StringName) -> bool:
	return is_pressed(player, action) and not _previous[player].get(action, false)


## Like just_pressed, but also works while fighters are locked. For menus only.
func raw_just_pressed(player: int, action: StringName) -> bool:
	return _raw[player].get(action, false) and not _raw_previous[player].get(action, false)


## Like just_pressed, but also accepts a press from the last few frames.
func take_press(player: int, action: StringName) -> bool:
	return buffers[player].take_press(action)


## -1 for left, 1 for right, 0 for neutral. Left + right cancel out.
func horizontal(player: int) -> int:
	return int(is_pressed(player, &"right")) - int(is_pressed(player, &"left"))


func available_devices() -> Array[int]:
	var devices: Array[int] = [KEYBOARD_1, KEYBOARD_2]
	devices.append_array(_joypads)
	return devices


func device_name(device: int) -> String:
	match device:
		CPU: return "CPU"
		NO_DEVICE: return "No device"
		KEYBOARD_1: return "Keyboard (WASD side)"
		KEYBOARD_2: return "Keyboard (arrows side)"
	var joy_name: String = Input.get_joy_name(device)
	return joy_name if joy_name != "" else "Controller %d" % (device + 1)


## Every virtual action of a device, mapped to whether it is held.
func read_device(device: int) -> Dictionary:
	var result: Dictionary = {}
	for action: StringName in DIRECTIONS + BUTTONS:
		if device == CPU:
			result[action] = false
		elif device < NO_DEVICE:
			result[action] = Input.is_physical_key_pressed(bindings.code_for(device, action) as Key)
		else:
			result[action] = _joy_pressed(device, action)
	return result


## Every menu action of a device, mapped to whether it is held.
func read_menu(device: int) -> Dictionary:
	var result: Dictionary = {}
	for action: StringName in MENU_ACTIONS:
		if device >= 0:
			if action in DIRECTIONS:
				result[action] = _joy_direction(device, action)
			else:
				result[action] = Input.is_joy_button_pressed(
					device, JOY_BUTTON_A if action == &"confirm" else JOY_BUTTON_B)
		else:
			result[action] = false
			for key: Key in MENU_KEYS.get(device, {}).get(action, []):
				result[action] = result[action] or Input.is_physical_key_pressed(key)
	return result


func is_cpu(player: int) -> bool:
	return player_device[player] == CPU


## The key or button a player uses for an action, for on-screen help.
## The CPU has no buttons, so its moves are shown with the other player's.
func button_name(player: int, action: StringName) -> String:
	var device: int = player_device[1 - player if is_cpu(player) else player]
	return bindings.name_of(device, action)


func set_scripted(player: int, actions: Array[StringName]) -> void:
	_scripted[player] = actions.duplicate()


## Goes back to reading the player's device.
func clear_scripted(player: int) -> void:
	_scripted[player] = null


## Back to defaults. Used by tests.
func reset() -> void:
	bindings.reset_all()
	player_device = [KEYBOARD_1, KEYBOARD_2]
	_scripted = [null, null]
	locked = false
	_raw = [{}, {}]
	_raw_previous = [{}, {}]
	_held = [{}, {}]
	_previous = [{}, {}]
	for buffer: InputBuffer in buffers:
		buffer.clear()


func _read_player(player: int) -> Dictionary:
	if _scripted[player] == null:
		return read_device(player_device[player])
	var result: Dictionary = {}
	for action: StringName in DIRECTIONS + BUTTONS:
		result[action] = action in _scripted[player]
	return result


func _joy_pressed(device: int, action: StringName) -> bool:
	if device < 0:
		return false
	if action in DIRECTIONS:
		return _joy_direction(device, action)
	var code: int = bindings.code_for(device, action)
	if code >= ControlBindings.TRIGGER_BASE:
		var axis: JoyAxis = (code - ControlBindings.TRIGGER_BASE) as JoyAxis
		return Input.get_joy_axis(device, axis) > TRIGGER_THRESHOLD
	return Input.is_joy_button_pressed(device, code as JoyButton)


func _joy_direction(device: int, action: StringName) -> bool:
	if Input.is_joy_button_pressed(device, JOY_DIRECTIONS[action]):
		return true
	var stick: Vector2 = Vector2(
		Input.get_joy_axis(device, JOY_AXIS_LEFT_X), Input.get_joy_axis(device, JOY_AXIS_LEFT_Y)
	)
	if stick.length() < bindings.deadzone:
		return false
	var direction: Vector2 = stick.normalized()
	match action:
		&"left": return direction.x < -STICK_SECTOR
		&"right": return direction.x > STICK_SECTOR
		&"up": return direction.y < -STICK_SECTOR
		&"down": return direction.y > STICK_SECTOR
	return false


func _on_joy_connection_changed(device: int, connected: bool) -> void:
	if connected:
		if device not in _joypads:
			_joypads.append(device)
		return
	_joypads.erase(device)
	var player: int = player_device.find(device)
	if player >= 0:
		player_device[player] = NO_DEVICE
		player_device_lost.emit(player)
