extends BaseFighter
## Tavi's unique mechanic: Encore (block + special).
## Leaves an afterimage that repeats her next ground attack from where it stands.

var decoy: Encore = null


func has_decoy() -> bool:
	return is_instance_valid(decoy) and not decoy.removed


func _try_unique() -> bool:
	if has_decoy() or not InputManager.is_pressed(player, &"block"):
		return false
	if not InputManager.take_press(player, &"special"):
		return false
	_begin(_find_move("unique"))
	return true


func wants_unique() -> bool:
	return not has_decoy()


func _tick_unique() -> void:
	if state != State.ATTACK:
		return
	if current_move["input"] == "unique":
		if state_frame == int(current_move["startup"]):
			decoy = Encore.new()
			decoy.setup_decoy(self, stats["encore"])
			helper_spawned.emit(decoy)
	# Wait until a light or heavy can no longer turn into a throw.
	elif state_frame == THROW_LENIENCY + 1 and has_decoy():
		decoy.copy(current_move)
