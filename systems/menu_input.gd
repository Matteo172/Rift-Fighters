class_name MenuInput
extends RefCounted
## Turns every connected device into menu presses, with repeat for held directions.

const REPEAT_DELAY: int = 24
const REPEAT_EVERY: int = 6

## Device ID -> action -> frames held.
var _held: Dictionary = {}


func _init() -> void:
	prime()


## Ignores buttons that are already down.
func prime() -> void:
	poll()


## Call once per frame. Each entry is {"device": int, "action": StringName}.
func poll() -> Array[Dictionary]:
	var presses: Array[Dictionary] = []
	var held: Dictionary = {}
	for device: int in InputManager.available_devices():
		var now: Dictionary = InputManager.read_menu(device)
		var before: Dictionary = _held.get(device, {})
		held[device] = {}
		for action: StringName in now:
			var frames: int = int(before.get(action, 0)) + 1 if now[action] else 0
			held[device][action] = frames
			var repeating: bool = (action in InputManager.DIRECTIONS and frames >= REPEAT_DELAY
				and (frames - REPEAT_DELAY) % REPEAT_EVERY == 0)
			if frames == 1 or repeating:
				presses.append({"device": device, "action": action})
	_held = held
	return presses
