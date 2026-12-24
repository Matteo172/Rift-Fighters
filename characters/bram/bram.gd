extends BaseFighter
## Bram's unique mechanic: Stone Grip (block + special), a grab that cannot be blocked.
## His passive is Stone Arm: heavies and Quarry Charge take one hit without stopping.
## Armor is the "armor" entry in moves.json, handled by BaseFighter.


func _try_unique() -> bool:
	if not InputManager.is_pressed(player, &"block"):
		return false
	if not InputManager.take_press(player, &"special"):
		return false
	_begin(_find_move("unique"))
	return true


func wants_unique(foe_x: float) -> bool:
	return absf(foe_x - position.x) <= float(stats["grip_range"])
