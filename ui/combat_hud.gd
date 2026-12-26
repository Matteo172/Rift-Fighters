class_name CombatHud
extends Control
## Health, meter and combo display. MatchHud adds the timer and rounds.

const BAR_WIDTH: float = 540.0
const COMBO_SHOW_FRAMES: int = 60
const METER_COLOR: Color = Color(0.45, 0.65, 1.0)
const FULL_METER_COLOR: Color = Color(0.98, 0.85, 0.3)
const DENIED_COLOR: Color = Color(1.0, 0.3, 0.25)
## Size of one of the three parts of the meter.
const PART: Vector2 = Vector2(112.0, 14.0)
const PART_GAP: float = 6.0

## Height of the meter bars on screen.
var meter_y: float = 610.0

var _fighters: Array[BaseFighter] = []
var _combat: CombatManager = null
var _delayed_health: Array[float] = [0.0, 0.0]
## Last combo done by each player, kept on screen for a moment.
var _combo_text: Array[String] = ["", ""]
var _combo_age: Array[int] = [0, 0]
var _frame: int = 0


func setup(fighters: Array[BaseFighter], combat: CombatManager) -> void:
	_fighters = fighters
	_combat = combat


func refresh() -> void:
	_frame += 1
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
		_draw_bar(player, 40.0, 24.0, BAR_WIDTH, 1.0, Color(0, 0, 0, 0.5))
		_draw_bar(player, 40.0, 24.0, BAR_WIDTH,
			_delayed_health[player] / fighter.max_health, Color(0.85, 0.2, 0.2))
		_draw_bar(player, 40.0, 24.0, BAR_WIDTH,
			float(fighter.health) / fighter.max_health, Color(0.35, 0.8, 0.4))
		_draw_meter(player, fighter)
		var align: HorizontalAlignment = (
			HORIZONTAL_ALIGNMENT_LEFT if player == 0 else HORIZONTAL_ALIGNMENT_RIGHT)
		draw_string(font, Vector2(40.0, 32.0),
			String(fighter.stats["display_name"]) + ("  (%s CPU)" % Settings.cpu_level_name() if InputManager.is_cpu(player) else ""),
			align, size.x - 80.0, 28)
		if _combo_age[player] < COMBO_SHOW_FRAMES:
			draw_string(font, Vector2(40.0, 250.0), _combo_text[player],
				align, size.x - 80.0, 44, FULL_METER_COLOR)
	_draw_announcement(font)


## Three parts that fill from the outside in. While awakened they run out instead.
func _draw_meter(player: int, fighter: BaseFighter) -> void:
	var full: bool = fighter.meter >= BaseFighter.MAX_METER and not fighter.is_awakened()
	var blink: bool = _frame / 8 % 2 == 0
	for part: int in BaseFighter.METER_PARTS:
		var amount: float = clampf(float(fighter.meter - part * BaseFighter.METER_PART) / BaseFighter.METER_PART, 0.0, 1.0)
		var offset: float = 40.0 + part * (PART.x + PART_GAP)
		var area: Rect2 = Rect2(offset, meter_y, PART.x, PART.y)
		var color: Color = METER_COLOR if amount < 1.0 else FULL_METER_COLOR
		if fighter.is_awakened():
			color = fighter.accent_color.lightened(0.35 if blink else 0.1)
		elif full and blink:
			color = Color.WHITE
		var filled: Rect2 = Rect2(area.position, Vector2(area.size.x * amount, area.size.y))
		if player == 1:
			area.position.x = size.x - area.end.x
			filled.position.x = area.end.x - filled.size.x
		draw_rect(area.grow(2.0), DENIED_COLOR if fighter.denied_frames / 4 % 2 == 1 else Color(0.04, 0.04, 0.1, 0.8))
		draw_rect(filled, color)
	var text: String = ""
	var button: String = "" if InputManager.is_cpu(player) else InputManager.button_name(player, &"awaken") + ":  "
	if fighter.is_awakened():
		text = "AWAKENED  %d" % ceili(fighter.awakened_frames / 60.0)
		if fighter.can_use("skill_3"):
			text += "      %s%s" % [button, fighter.find_move("skill_3")["name"]]
	elif full:
		text = button + "AWAKEN!"
	UiDraw.text(self, Vector2(40.0, meter_y - 10.0), text, 20,
		Color.WHITE if fighter.is_awakened() or not blink else FULL_METER_COLOR,
		HORIZONTAL_ALIGNMENT_LEFT if player == 0 else HORIZONTAL_ALIGNMENT_RIGHT, size.x - 80.0)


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
