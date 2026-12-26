extends BaseFighter
## Bram's passive is Stone Guard: his kick and Quarry Charge take one hit without
## stopping. That is the "armor" entry in moves.json, handled by BaseFighter.
## Awakened (Living Stone), every attack does, until its last active frame.


func is_armored() -> bool:
	if super():
		return true
	return (is_awakened() and state == State.ATTACK and not armor_used
		and current_move["guard"] != "throw"
		and state_frame < int(current_move["startup"]) + int(current_move["active"]))
