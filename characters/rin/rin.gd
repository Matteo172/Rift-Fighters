extends BaseFighter
## Rin's unique mechanic: Ink Decoy (block + special).
## Leaves an ink copy that repeats her next ground attack from where it stands.

var decoy: InkDecoy = null


func has_decoy() -> bool:
	return is_instance_valid(decoy) and not decoy.removed


func _try_unique() -> bool:
	if has_decoy() or not InputManager.is_pressed(player, &"block"):
		return false
	if not InputManager.take_press(player, &"special"):
		return false
	_begin(_find_move("unique"))
	return true


func _tick_unique() -> void:
	if state != State.ATTACK:
		return
	if current_move["input"] == "unique":
		if state_frame == int(current_move["startup"]):
			decoy = InkDecoy.new()
			decoy.setup_decoy(self, stats["ink_decoy"])
			helper_spawned.emit(decoy)
	# Wait until a light or heavy can no longer turn into a throw.
	elif state_frame == THROW_LENIENCY + 1 and has_decoy():
		decoy.copy(current_move)
