extends BaseFighter
## Riko's unique mechanic: Overdrive (block + special).
## Faster movement and more damage, but it drains health. Using it again ends it early.

## Her passive is Static Charge: hits she blocks charge her gauntlets. At full
## charge, the next heavy or special does more damage.

const FULL_CHARGE: int = 3

var overdrive_frames: int = 0
var static_charge: int = 0


func reset(start: Vector2, start_facing: int) -> void:
	super(start, start_facing)
	static_charge = 0
	_end_overdrive()


func take_block(move: Dictionary, damage: int) -> void:
	super(move, damage)
	static_charge = mini(FULL_CHARGE, static_charge + 1)


func _begin(move: Dictionary, percent: int = -1) -> void:
	super(move, percent)
	if static_charge == FULL_CHARGE and move.get("input", "") in ["heavy", "special"]:
		static_charge = 0
		move_percent = move_percent * int(stats["static_charge_percent"]) / 100


func _try_unique() -> bool:
	if not InputManager.is_pressed(player, &"block"):
		return false
	if not InputManager.take_press(player, &"special"):
		return false
	if overdrive_frames > 0:
		_end_overdrive()
	else:
		_begin(_find_move("unique"))
	return true


## Not when it is already on, or when the health cost is risky.
func wants_unique(foe_x: float) -> bool:
	return absf(foe_x - position.x) > 330.0 and overdrive_frames == 0 and health * 2 > max_health


func _tick_unique() -> void:
	var data: Dictionary = stats["overdrive"]
	if overdrive_frames > 0:
		overdrive_frames -= 1
		# Overdrive can never knock Riko out by itself.
		if overdrive_frames % int(data["drain_interval"]) == 0 and health > 1:
			health -= 1
		if overdrive_frames == 0:
			_end_overdrive()
	# The boost starts when the pose finishes its startup, so it can be interrupted.
	if (state == State.ATTACK and current_move["input"] == "unique"
			and state_frame == int(current_move["startup"])):
		overdrive_frames = int(data["frames"])
		speed_percent = int(data["speed_percent"])
		damage_percent = int(data["damage_percent"])


func _end_overdrive() -> void:
	overdrive_frames = 0
	speed_percent = 100
	damage_percent = 100


func _draw() -> void:
	if overdrive_frames > 0:
		# The glow flickers faster in the last second.
		var pulse: int = 4 if overdrive_frames < 60 else 10
		var distance: float = 4.0 if overdrive_frames / pulse % 2 == 0 else 8.0
		art.draw_glow(self, Color(1.2, 5.0, 5.0, 0.5), distance)
	elif static_charge == FULL_CHARGE and state_frame / 5 % 2 == 0:
		art.draw_glow(self, Color(0.6, 5.0, 5.0, 0.35), 4.0)
	super()
	# One spark per charge, over her head.
	for i: int in static_charge:
		draw_circle(Vector2(-14.0 + i * 14.0, -body_height - 16.0), 4.0, accent_color)
