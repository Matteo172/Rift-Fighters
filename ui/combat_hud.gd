class_name CombatHud
extends Control
## Health, meter and combo display. MatchHud adds the timer and rounds.

const BAR_WIDTH: float = 540.0
const COMBO_SHOW_FRAMES: int = 60
const METER_COLOR: Color = Color(0.45, 0.65, 1.0)
const FULL_METER_COLOR: Color = Color(0.98, 0.85, 0.3)

## Height of the meter bars on screen.
var meter_y: float = 610.0

var _fighters: Array[BaseFighter] = []
var _combat: CombatManager = null
var _delayed_health: Array[float] = [0.0, 0.0]
## Last combo done by each player, kept on screen for a moment.
var _combo_text: Array[String] = ["", ""]
var _combo_age: Array[int] = [0, 0]


func setup(fighters: Array[BaseFighter], combat: CombatManager) -> void:
	_fighters = fighters
	_combat = combat


func refresh() -> void:
	for player: int in 2:
		var fighter: BaseFighter = _fighters[player]
		if fighter.combo_hits == 0 or _delayed_health[player] < fighter.health:
			_delayed_health[player] = maxf(_delayed_health[player] - 8.0, fighter.health)
		_combo_age[player] += 1
		var victim: BaseFighter = _fighters[1 - player]
		if victim.combo_hits >= 2:
			_combo_text[player] = "%d HITS   %d" % [victim.combo_hits, victim.combo_damage]
			_combo_age[player] = 0
	queue_redraw()


func _draw() -> void:
	if _fighters.is_empty():
		return
	var font: Font = UiDraw.FONT
	if _combat.ultimate_user != null:
		draw_rect(Rect2(-40.0, -40.0, size.x + 80.0, size.y + 80.0), Color(0, 0, 0, 0.55))
		draw_string(font, Vector2(0.0, 330.0),
			String(_combat.ultimate_user.current_move["name"]).to_upper(),
			HORIZONTAL_ALIGNMENT_CENTER, size.x, 80, _combat.ultimate_user.accent_color)
	for player: int in 2:
		var fighter: BaseFighter = _fighters[player]
		var full: bool = fighter.meter >= BaseFighter.MAX_METER
		_draw_bar(player, 40.0, 24.0, BAR_WIDTH, 1.0, Color(0, 0, 0, 0.5))
		_draw_bar(player, 40.0, 24.0, BAR_WIDTH,
			_delayed_health[player] / fighter.max_health, Color(0.85, 0.2, 0.2))
		_draw_bar(player, 40.0, 24.0, BAR_WIDTH,
			float(fighter.health) / fighter.max_health, Color(0.35, 0.8, 0.4))
		_draw_bar(player, meter_y, 12.0, 300.0, 1.0, Color(0, 0, 0, 0.5))
		_draw_bar(player, meter_y, 12.0, 300.0, float(fighter.meter) / BaseFighter.MAX_METER,
			FULL_METER_COLOR if full else METER_COLOR)
		var align: HorizontalAlignment = (
			HORIZONTAL_ALIGNMENT_LEFT if player == 0 else HORIZONTAL_ALIGNMENT_RIGHT)
		draw_string(font, Vector2(40.0, 32.0),
			String(fighter.stats["display_name"]) + ("  (%s CPU)" % Settings.cpu_level_name() if InputManager.is_cpu(player) else ""),
			align, size.x - 80.0, 28)
		if _combo_age[player] < COMBO_SHOW_FRAMES:
			draw_string(font, Vector2(40.0, 250.0), _combo_text[player],
				align, size.x - 80.0, 44, FULL_METER_COLOR)
	_draw_announcement(font)


func _draw_announcement(font: Font) -> void:
	for fighter: BaseFighter in _fighters:
		if fighter.state == BaseFighter.State.KO:
			draw_string(font, Vector2(0.0, 330.0), "K.O.",
				HORIZONTAL_ALIGNMENT_CENTER, size.x, 96)
			return


## P1's bars grow from the left edge and P2's from the right edge.
func _draw_bar(player: int, y: float, height: float, width: float, amount: float,
		color: Color) -> void:
	var filled: float = width * clampf(amount, 0.0, 1.0)
	var x: float = 40.0 if player == 0 else size.x - 40.0 - filled
	draw_rect(Rect2(x, y, filled, height), color)
