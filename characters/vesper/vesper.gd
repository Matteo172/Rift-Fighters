extends BaseFighter
## Vesper's unique mechanic: Lantern (block + special).
## Plants a lantern that stays on stage. Using it again makes the lantern burst,
## and once more lights it again. Attacks from the opponent break it.
## Her dash is a blink, and holding up makes her glide.

var lantern: Lantern = null


func has_lantern() -> bool:
	return is_instance_valid(lantern) and not lantern.removed


func _try_unique() -> bool:
	if not InputManager.is_pressed(player, &"block"):
		return false
	# A lantern that was just lit needs a moment before it can burst.
	var ready: bool = not has_lantern() or lantern.is_ready()
	if not InputManager.take_press(player, &"special") or not ready:
		return false
	_begin(_find_move("unique"))
	return true


func wants_unique(foe_x: float) -> bool:
	var data: Dictionary = stats["lantern"]
	if not has_lantern():
		return absf(foe_x - position.x) > 230.0
	if not lantern.is_ready():
		return false
	if not lantern.lit:
		return absf(foe_x - position.x) > 230.0
	return absf(foe_x - lantern.position.x) < float(data["burst_size"]) * 0.5


func _tick_unique() -> void:
	if (state != State.ATTACK or current_move["input"] != "unique"
			or state_frame != int(current_move["startup"])):
		return
	if has_lantern():
		lantern.use()
	else:
		lantern = Lantern.new()
		lantern.setup_lantern(self, stats["lantern"])
		helper_spawned.emit(lantern)


func _draw() -> void:
	# Nearly invisible in the middle of a blink.
	self_modulate.a = 0.25 if state == State.DASH and state_frame > 1 else 1.0
	super()
