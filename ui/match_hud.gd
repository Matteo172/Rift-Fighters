class_name MatchHud
extends CombatHud
## Full match HUD: adds the timer, round markers and announcements.

const LOW_TIME: int = 10
const SHADOW: Color = Color(0.05, 0.06, 0.12, 0.85)
const GOLD: Color = Color(0.98, 0.85, 0.3)

var _rules: MatchManager = null


func setup_match(rules: MatchManager) -> void:
	_rules = rules
	meter_y = 688.0


func _draw() -> void:
	super()
	if _rules == null:
		return
	var font: Font = get_theme_default_font()
	var seconds: int = _rules.seconds_left()
	_draw_text(font, 72.0, str(seconds), 46,
		Color(1.0, 0.4, 0.35) if seconds <= LOW_TIME else Color.WHITE)
	for player: int in 2:
		for i: int in MatchManager.WINS_NEEDED:
			# Markers sit under the inner end of each health bar.
			var offset: float = 80.0 + i * 28.0
			var center: Vector2 = Vector2(
				size.x * 0.5 + (offset if player == 1 else -offset), 82.0)
			draw_circle(center, 10.0, SHADOW)
			draw_circle(center, 7.0, GOLD if i < _rules.wins[player] else Color(1, 1, 1, 0.2))


func _draw_announcement(font: Font) -> void:
	if _rules == null or _combat.ultimate_user != null:
		return
	var text: String = _rules.announcement()
	if text == "":
		return
	# New text pops in slightly larger, then settles.
	var pop: int = maxi(0, 8 - _rules.phase_frame) * 4
	_draw_text(font, 320.0, text, 88 + pop, Color.WHITE)
	if _rules.phase == MatchManager.Phase.MATCH_END:
		_draw_text(font, 390.0, "Light: rematch      Esc / Start: change controls", 26, GOLD)


## Centered text with a dark outline, readable on any background.
func _draw_text(font: Font, y: float, text: String, font_size: int, color: Color) -> void:
	draw_string_outline(font, Vector2(0.0, y), text, HORIZONTAL_ALIGNMENT_CENTER, size.x,
		font_size, maxi(6, font_size / 6), SHADOW)
	draw_string(font, Vector2(0.0, y), text, HORIZONTAL_ALIGNMENT_CENTER, size.x, font_size, color)
