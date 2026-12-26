extends BaseFighter
## Vesper's second skill is Lantern. It plants a lantern that stays on stage. Using the
## skill again makes it burst for free, and once more lights it again for one part of
## the bar. Attacks from the opponent break it.
## Awakened (Long Dusk), the burst is larger and the lantern relights itself.
## Her dodge is a blink, and holding up makes her glide.

var lantern: Lantern = null


func has_lantern() -> bool:
	return is_instance_valid(lantern) and not lantern.removed


## A lantern that was just lit needs a moment before it can burst.
func can_use(input: String) -> bool:
	if input == "skill_2" and has_lantern() and not lantern.is_ready():
		return false
	return super(input)


## Early presses are used up, so they do not come out late.
func _check_denied() -> void:
	super()
	if has_lantern() and not lantern.is_ready():
		InputManager.take_press(player, &"skill_2")


func skill_cost(input: String) -> int:
	if input == "skill_2" and has_lantern() and lantern.lit:
		return 0
	return super(input)


func wants_setup(foe_x: float) -> bool:
	if not has_lantern() or not lantern.lit:
		return absf(foe_x - position.x) > 230.0
	return lantern.is_ready() and absf(foe_x - lantern.position.x) < lantern.burst_size() * 0.5


func _tick_unique() -> void:
	if is_awakened() and has_lantern() and not lantern.lit and lantern.is_ready():
		lantern.use()
	if (state != State.ATTACK or current_move["input"] != "skill_2"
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
