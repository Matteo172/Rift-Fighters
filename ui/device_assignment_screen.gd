extends Control
## Screen where each player presses a button to claim a device.
## The rules live in systems/device_assignment.gd.

const MATCH_SCENE: String = "res://stages/training_ground/training_ground.tscn"

var _assignment: DeviceAssignment = DeviceAssignment.new()

@onready var _slot_labels: Array[Label] = [$P1/Label as Label, $P2/Label as Label]
@onready var _hint: Label = $Hint


func _physics_process(_delta: float) -> void:
	if _assignment.update():
		get_tree().change_scene_to_file(MATCH_SCENE)
		return
	for i: int in _slot_labels.size():
		var device: int = _assignment.slots[i]
		var text: String = "Press a button to join"
		if device != InputManager.NO_DEVICE:
			text = InputManager.device_name(device) + "\n\nREADY"
		_slot_labels[i].text = "PLAYER %d\n\n%s" % [i + 1, text]
	_hint.text = (
		"Press Light to start  (U, Numpad 4, or X / Square)" if _assignment.is_full()
		else "Keyboard: WASD side or arrows side.   Controller: any button."
	)
