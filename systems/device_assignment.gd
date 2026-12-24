class_name DeviceAssignment
extends RefCounted
## Lets players claim a keyboard half or a controller by pressing a button on it.
## Used before a match, and again if a controller disconnects during one.

var slots: Array[int] = [InputManager.NO_DEVICE, InputManager.NO_DEVICE]
## True once someone who has not joined presses Back.
var wants_back: bool = false

var _last_read: Dictionary = {}


## Buttons already held when this is created do not count as presses.
func _init() -> void:
	_fresh_presses()


## Runs one frame of the assignment screen. Returns true when it is time to move on.
## One player may continue alone, to fight the CPU.
func update() -> bool:
	var devices: Array[int] = InputManager.available_devices()
	for i: int in slots.size():
		if slots[i] not in devices:
			slots[i] = InputManager.NO_DEVICE
	var presses: Dictionary = _fresh_presses()
	for device: int in presses:
		var slot: int = slots.find(device)
		if slot < 0 and &"back" in presses[device]:
			wants_back = true
		elif slot < 0:
			if _can_claim(device, presses[device]):
				_claim(slots, device)
		elif &"back" in presses[device]:
			slots[slot] = InputManager.NO_DEVICE
		elif _is_start(device, presses[device]):
			if slots[0] == InputManager.NO_DEVICE:
				slots.reverse()
			InputManager.player_device = slots.duplicate()
			return true
	return false


func _is_start(device: int, pressed: Array[StringName]) -> bool:
	return &"confirm" in pressed or (device >= 0 and &"pause" in pressed)


func is_full() -> bool:
	return InputManager.NO_DEVICE not in slots


## Mid-match: gives free devices to players who lost theirs.
## Returns true when both players have a device again.
func rejoin() -> bool:
	var presses: Dictionary = _fresh_presses()
	for device: int in presses:
		if device not in InputManager.player_device and _can_claim(device, presses[device]):
			_claim(InputManager.player_device, device)
	return InputManager.NO_DEVICE not in InputManager.player_device


func _claim(target: Array[int], device: int) -> void:
	var free_slot: int = target.find(InputManager.NO_DEVICE)
	if free_slot >= 0:
		target[free_slot] = device


## A drifting stick must not claim a slot, so controllers need a real button.
func _can_claim(device: int, pressed: Array[StringName]) -> bool:
	for action: StringName in pressed:
		if device < 0 or action not in InputManager.DIRECTIONS:
			return true
	return false


## Device ID -> actions that went down since the last call.
func _fresh_presses() -> Dictionary:
	var result: Dictionary = {}
	var current: Dictionary = {}
	for device: int in InputManager.available_devices():
		current[device] = InputManager.read_device(device)
		# Includes the fixed menu keys, such as Space and Enter.
		current[device].merge(InputManager.read_menu(device), true)
		var before: Dictionary = _last_read.get(device, {})
		var pressed: Array[StringName] = []
		for action: StringName in current[device]:
			if current[device][action] and not before.get(action, false):
				pressed.append(action)
		if not pressed.is_empty():
			result[device] = pressed
	_last_read = current
	return result
