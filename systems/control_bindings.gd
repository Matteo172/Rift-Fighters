class_name ControlBindings
extends RefCounted
## Which key or button does what, for each keyboard half and for controllers.
## All controllers share one layout. Saved to user://controls.cfg.

const SAVE_PATH: String = "user://controls.cfg"
const VERSION: int = 1
## Profiles. The keyboard halves match InputManager's device IDs.
const KEYBOARD_1: int = -2
const KEYBOARD_2: int = -3
const CONTROLLER: int = 0
const SECTIONS: Dictionary = {
	KEYBOARD_1: "keyboard_wasd", KEYBOARD_2: "keyboard_arrows", CONTROLLER: "controller",
}
## Triggers are axes, so they are stored as this number plus the axis.
const TRIGGER_BASE: int = 1000
const DEFAULT_DEADZONE: float = 0.3
const MIN_DEADZONE: float = 0.1
const MAX_DEADZONE: float = 0.9

## Physical keys, so the keyboard layout does not matter.
const DEFAULTS: Dictionary = {
	KEYBOARD_1: {
		&"up": KEY_W, &"down": KEY_S, &"left": KEY_A, &"right": KEY_D,
		&"light": KEY_U, &"heavy": KEY_I, &"special": KEY_O, &"block": KEY_J,
		&"ultimate": KEY_K, &"dash": KEY_L, &"pause": KEY_ESCAPE,
	},
	KEYBOARD_2: {
		&"up": KEY_UP, &"down": KEY_DOWN, &"left": KEY_LEFT, &"right": KEY_RIGHT,
		&"light": KEY_KP_4, &"heavy": KEY_KP_5, &"special": KEY_KP_6, &"block": KEY_KP_1,
		&"ultimate": KEY_KP_2, &"dash": KEY_KP_3, &"pause": KEY_KP_ENTER,
	},
	# Controllers always move with the D-pad and the left stick.
	CONTROLLER: {
		&"light": JOY_BUTTON_X, &"heavy": JOY_BUTTON_Y, &"special": JOY_BUTTON_B,
		&"block": JOY_BUTTON_A, &"ultimate": TRIGGER_BASE + JOY_AXIS_TRIGGER_RIGHT,
		&"dash": JOY_BUTTON_RIGHT_SHOULDER, &"pause": JOY_BUTTON_START,
	},
}
const JOY_NAMES: Dictionary = {
	JOY_BUTTON_A: "A / Cross", JOY_BUTTON_B: "B / Circle",
	JOY_BUTTON_X: "X / Square", JOY_BUTTON_Y: "Y / Triangle",
	JOY_BUTTON_BACK: "Back / Share", JOY_BUTTON_START: "Start / Options",
	JOY_BUTTON_LEFT_STICK: "L3", JOY_BUTTON_RIGHT_STICK: "R3",
	JOY_BUTTON_LEFT_SHOULDER: "LB / L1", JOY_BUTTON_RIGHT_SHOULDER: "RB / R1",
	TRIGGER_BASE + JOY_AXIS_TRIGGER_LEFT: "LT / L2",
	TRIGGER_BASE + JOY_AXIS_TRIGGER_RIGHT: "RT / R2",
}
const RESERVED_JOY_BUTTONS: Array[int] = [
	JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_RIGHT,
	JOY_BUTTON_GUIDE,
]

var maps: Dictionary = DEFAULTS.duplicate(true)
var deadzone: float = DEFAULT_DEADZONE


static func profile_of(device: int) -> int:
	return device if device < 0 else CONTROLLER


static func can_use(profile: int, code: int) -> bool:
	if profile == CONTROLLER:
		return code >= 0 and code not in RESERVED_JOY_BUTTONS
	# F1 to F12 are kept for debug views.
	return code != KEY_NONE and (code < KEY_F1 or code > KEY_F12)


func code_for(device: int, action: StringName) -> int:
	return maps[profile_of(device)].get(action, -1)


## Binds a code. If something else used it, the two swap, so nothing is left unbound.
## Returns the name of the swapped action, or "" if there was none.
func rebind(profile: int, action: StringName, code: int) -> String:
	var old_code: int = maps[profile][action]
	var swapped: String = ""
	for other: int in _shared_profiles(profile):
		for other_action: StringName in maps[other]:
			if maps[other][other_action] == code and (other != profile or other_action != action):
				maps[other][other_action] = old_code
				swapped = String(other_action).capitalize()
				if other != profile:
					swapped += " on the other keyboard side"
	maps[profile][action] = code
	return swapped


## Resets one profile. The other keyboard half gives up any key this one needs.
func reset_profile(profile: int) -> void:
	for action: StringName in DEFAULTS[profile]:
		rebind(profile, action, DEFAULTS[profile][action])
	if profile == CONTROLLER:
		deadzone = DEFAULT_DEADZONE


func reset_all() -> void:
	maps = DEFAULTS.duplicate(true)
	deadzone = DEFAULT_DEADZONE


func name_of(device: int, action: StringName) -> String:
	var code: int = code_for(device, action)
	if profile_of(device) == CONTROLLER:
		return JOY_NAMES.get(code, "Button %d" % code)
	var key: int = code
	# Letters and symbols follow the keyboard layout. Numpad and arrow keys keep their own names.
	if DisplayServer.get_name() != "headless" and code < KEY_SPECIAL:
		var printed: int = DisplayServer.keyboard_get_keycode_from_physical(code)
		key = printed if printed != KEY_NONE else code
	return OS.get_keycode_string(key).replace("Kp ", "Numpad ").replace("Escape", "Esc")


func save(path: String = SAVE_PATH) -> Error:
	var file: ConfigFile = ConfigFile.new()
	file.set_value("file", "version", VERSION)
	for profile: int in maps:
		for action: StringName in maps[profile]:
			file.set_value(SECTIONS[profile], action, maps[profile][action])
	file.set_value("controller", "deadzone", deadzone)
	return file.save(path)


## Missing or broken files fall back to the defaults.
func load_from(path: String = SAVE_PATH) -> void:
	reset_all()
	var file: ConfigFile = ConfigFile.new()
	if not FileAccess.file_exists(path) or file.load(path) != OK:
		return
	for profile: int in maps:
		for action: StringName in maps[profile]:
			var code: Variant = file.get_value(SECTIONS[profile], action, -1)
			if code is int and can_use(profile, code):
				maps[profile][action] = code
	var saved: Variant = file.get_value("controller", "deadzone", DEFAULT_DEADZONE)
	if saved is float:
		deadzone = clampf(saved, MIN_DEADZONE, MAX_DEADZONE)
	if _has_duplicates(KEYBOARD_1) or _has_duplicates(CONTROLLER):
		maps = DEFAULTS.duplicate(true)


## Both halves are one physical keyboard, so they cannot share keys.
func _shared_profiles(profile: int) -> Array[int]:
	if profile == CONTROLLER:
		return [CONTROLLER]
	return [KEYBOARD_1, KEYBOARD_2]


func _has_duplicates(profile: int) -> bool:
	var seen: Array[int] = []
	for shared: int in _shared_profiles(profile):
		for action: StringName in maps[shared]:
			if maps[shared][action] in seen:
				return true
			seen.append(maps[shared][action])
	return false
