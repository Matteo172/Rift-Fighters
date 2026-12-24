class_name InputBuffer
extends RefCounted
## Remembers one player's last 15 frames of input and finds motions in them.
## Directions use numpad notation relative to facing: 6 is forward, 4 is back,
## 2 is down, 8 is up and 5 is neutral.

const SIZE: int = 15
## A press still counts this many frames later, so slightly early inputs work.
const PRESS_WINDOW: int = 5

const NEUTRAL: int = 5
const FORWARD: int = 6
const BACK: int = 4
const QCF: Array[int] = [2, 3, 6]
const QCB: Array[int] = [2, 1, 4]

var _directions: Array[int] = []
var _presses: Array[Array] = []


func push(direction: int, pressed: Array[StringName]) -> void:
	_directions.append(direction)
	_presses.append(pressed)
	if _directions.size() > SIZE:
		_directions.pop_front()
		_presses.pop_front()


func clear() -> void:
	_directions.clear()
	_presses.clear()


func size() -> int:
	return _directions.size()


func direction() -> int:
	return _directions.back() if not _directions.is_empty() else NEUTRAL


## Buttons that went down on the newest frame.
func pressed_now() -> Array:
	return _presses.back() if not _presses.is_empty() else []


## &"qcf", &"qcb" or &"". If both are in the buffer, the latest one wins.
func motion() -> StringName:
	var forward_end: int = _motion_end(QCF)
	var back_end: int = _motion_end(QCB)
	if forward_end < 0 and back_end < 0:
		return &""
	return &"qcf" if forward_end > back_end else &"qcb"


## &"forward" or &"back" on the exact frame a double tap completes, else &"".
func double_tap() -> StringName:
	if _is_double_tap(FORWARD):
		return &"forward"
	if _is_double_tap(BACK):
		return &"back"
	return &""


## True if the action was pressed recently. Uses the press up, so it fires once.
func take_press(action: StringName) -> bool:
	for i: int in range(maxi(0, _presses.size() - PRESS_WINDOW), _presses.size()):
		if action in _presses[i]:
			for entry: Array in _presses:
				entry.erase(action)
			return true
	return false


## Index where the motion finished, or -1. Searches backwards, step by step.
func _motion_end(steps: Array[int]) -> int:
	var step: int = steps.size() - 1
	var end: int = -1
	for i: int in range(_directions.size() - 1, -1, -1):
		if _directions[i] != steps[step]:
			continue
		if end < 0:
			end = i
		step -= 1
		if step < 0:
			return end
	return -1


## Looks for: something else, tap, neutral, tap. The first tap must also start
## inside the buffer, so walking and then tapping again is not a dash.
func _is_double_tap(tap: int) -> bool:
	var i: int = _directions.size() - 1
	if i < 0 or _directions[i] != tap:
		return false
	i -= 1
	var neutral_end: int = i
	while i >= 0 and _directions[i] == NEUTRAL:
		i -= 1
	if i == neutral_end:
		return false
	var tap_end: int = i
	while i >= 0 and _directions[i] == tap:
		i -= 1
	return i >= 0 and i < tap_end
