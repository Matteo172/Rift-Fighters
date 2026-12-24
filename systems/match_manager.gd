class_name MatchManager
extends Node
## Rounds, timer and results. Best of 3, 99 seconds per round.

## The arena puts the fighters back at their starts and keeps this much meter.
signal round_reset(meter_percent: int)

enum Phase { INTRO, FIGHT, ROUND_END, MATCH_END }

const FPS: int = 60
const ROUND_SECONDS: int = 99
const WINS_NEEDED: int = 2
const METER_CARRY: int = 50
## Frame lengths of the parts around a fight.
const INTRO_FRAMES: int = 90
const FIGHT_TEXT_FRAMES: int = 45
const ROUND_END_FRAMES: int = 210
## "K.O." or "TIME" shows this long before the winner is named.
const REASON_FRAMES: int = 90
## The winner's name stays this long, or until Light is pressed after the delay.
const MATCH_END_FRAMES: int = 180
const SKIP_DELAY: int = 45
const DRAW: int = -1

var phase: Phase = Phase.INTRO
var phase_frame: int = 0
var round_number: int = 1
var wins: Array[int] = [0, 0]
var time_left: int = ROUND_SECONDS * FPS
## Player who won the last round, or DRAW.
var round_winner: int = DRAW
var end_reason: String = ""
## Longest combo each player landed in this match.
var best_combo: Array[int] = [0, 0]

var _fighters: Array[BaseFighter] = []
var _combat: CombatManager = null
var _skipped: bool = false


func setup(fighters: Array[BaseFighter], combat: CombatManager) -> void:
	_fighters = fighters
	_combat = combat
	start_match()


func start_match() -> void:
	wins = [0, 0]
	best_combo = [0, 0]
	_skipped = false
	round_number = 1
	_start_round(0)


## Runs once per logic frame, after combat.
func tick() -> void:
	phase_frame += 1
	for player: int in 2:
		best_combo[player] = maxi(best_combo[player], _fighters[1 - player].combo_hits)
	match phase:
		Phase.INTRO:
			if phase_frame >= INTRO_FRAMES:
				_enter(Phase.FIGHT)
		Phase.FIGHT:
			# The clock stops during hit-stop and ultimate freezes.
			if _combat.freeze == 0:
				time_left = maxi(0, time_left - 1)
			_check_round_over()
		Phase.ROUND_END:
			if phase_frame >= REASON_FRAMES and round_winner != DRAW:
				_fighters[round_winner].show_pose("victory")
			if phase_frame >= ROUND_END_FRAMES:
				if is_match_over():
					_enter(Phase.MATCH_END)
				else:
					round_number += 1
					_start_round(METER_CARRY)
		Phase.MATCH_END:
			if phase_frame >= SKIP_DELAY:
				for player: int in 2:
					if InputManager.raw_just_pressed(player, &"light"):
						_skipped = true


## True when it is time to leave for the results screen.
func is_finished() -> bool:
	return phase == Phase.MATCH_END and (_skipped or phase_frame >= MATCH_END_FRAMES)


func seconds_left() -> int:
	return ceili(float(time_left) / FPS)


func is_match_over() -> bool:
	return maxi(wins[0], wins[1]) >= WINS_NEEDED


## Winner of the whole match, or DRAW if both reached enough rounds together.
func match_winner() -> int:
	if wins[0] == wins[1]:
		return DRAW
	return 0 if wins[0] > wins[1] else 1


## Big text in the middle of the screen.
func announcement() -> String:
	match phase:
		Phase.INTRO:
			var final_round: bool = wins[0] == WINS_NEEDED - 1 and wins[1] == WINS_NEEDED - 1
			return "FINAL ROUND" if final_round else "ROUND %d" % round_number
		Phase.FIGHT:
			return "FIGHT!" if phase_frame < FIGHT_TEXT_FRAMES else ""
		Phase.ROUND_END:
			if phase_frame < REASON_FRAMES:
				return end_reason
			return "DRAW" if round_winner == DRAW else _name_of(round_winner) + " TAKES IT"
	return "DRAW GAME" if match_winner() == DRAW else _name_of(match_winner()) + " WINS!"


func _start_round(meter_percent: int) -> void:
	time_left = ROUND_SECONDS * FPS
	round_winner = DRAW
	round_reset.emit(meter_percent)
	_enter(Phase.INTRO)


func _check_round_over() -> void:
	var a: BaseFighter = _fighters[0]
	var b: BaseFighter = _fighters[1]
	if a.health == 0 and b.health == 0:
		_end_round(DRAW, "DOUBLE K.O.")
	elif a.health == 0:
		_end_round(1, "K.O.")
	elif b.health == 0:
		_end_round(0, "K.O.")
	elif time_left == 0:
		# Compares health percentages without rounding.
		var a_share: int = a.health * b.max_health
		var b_share: int = b.health * a.max_health
		if a_share == b_share:
			_end_round(DRAW, "TIME")
		else:
			_end_round(0 if a_share > b_share else 1, "TIME")


func _end_round(winner: int, reason: String) -> void:
	round_winner = winner
	end_reason = reason
	# In a draw both players get the round.
	for player: int in 2:
		if winner == DRAW or winner == player:
			wins[player] += 1
	_combat.hits_enabled = false
	_combat.clear_projectiles()
	_enter(Phase.ROUND_END)


func _enter(next: Phase) -> void:
	phase = next
	phase_frame = 0
	var unlocking: bool = InputManager.locked and next == Phase.FIGHT
	InputManager.locked = next != Phase.FIGHT
	if unlocking:
		# Buttons mashed during the intro must not come out as attacks.
		InputManager.prime()


func _name_of(player: int) -> String:
	if _fighters[0].stats["id"] == _fighters[1].stats["id"]:
		return "CPU" if InputManager.is_cpu(player) else "PLAYER %d" % (player + 1)
	return String(_fighters[player].stats["display_name"]).to_upper()
