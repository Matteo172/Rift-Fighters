extends BaseFighter
## Riko's passive is Static Charge: hits she blocks charge her gauntlets. At full
## charge, the next kick or skill does more damage.
## Awakened (Overdrive) she is much faster. That is only a number in stats.json.

const FULL_CHARGE: int = 3

var static_charge: int = 0


func reset(start: Vector2, start_facing: int) -> void:
	super(start, start_facing)
	static_charge = 0


func take_block(move: Dictionary, damage: int) -> void:
	super(move, damage)
	static_charge = mini(FULL_CHARGE, static_charge + 1)


func _begin(move: Dictionary) -> void:
	super(move)
	if static_charge == FULL_CHARGE and move.get("input", "") in ["kick", "skill_1", "skill_2"]:
		static_charge = 0
		move_percent = move_percent * int(stats["static_charge_percent"]) / 100


func _draw() -> void:
	if static_charge == FULL_CHARGE and state_frame / 5 % 2 == 0 and not is_awakened():
		art.draw_glow(self, Color(0.6, 5.0, 5.0, 0.35), 4.0)
	super()
	# One spark per charge, over her head.
	for i: int in static_charge:
		draw_circle(Vector2(-14.0 + i * 14.0, -body_height - 16.0), 4.0, accent_color)
