class_name CpuController
extends RefCounted
## Plays one fighter by pressing the same virtual buttons as a person.
## It sees the opponent late, like human reactions, and all its choices come from
## a seeded generator, so the same fight always plays out the same way.

## Frames before the CPU notices what the opponent does.
const MIN_REACTION: int = 12
const MAX_REACTION: int = 20
## Pause after its own attacks, which gives the player a turn.
const MIN_REST: int = 4
const MAX_REST: int = 18
## Distances in pixels between the two fighters.
const FAR: float = 330.0
const JUMP_IN: float = 160.0
const ANTI_AIR: float = 190.0
## A jump lasts about 40 frames. The attack is pressed on the way down.
const JUMP_ATTACK_WAIT: int = 23
## Reacts to a shot when it is this many frames away.
const SHOT_WARNING: int = 22

## Chances in percent.
const BLOCK_CHANCE: int = 55
const WAKE_UP_BLOCK_CHANCE: int = 55
const ULTIMATE_CHANCE: int = 40
## Hits back right after blocking.
const PUNISH_CHANCE: int = 60
const UNIQUE_CHANCE: int = 30
const COMBO_CHANCE: int = 60

## What to do at each distance, as weights.
const FAR_PLAN: Dictionary = {"walk": 40, "shoot": 28, "dash": 18, "jump": 8, "guard": 6}
const MIDDLE_PLAN: Dictionary = {
	"poke": 26, "walk": 20, "rush": 16, "jump_attack": 16, "guard": 10, "dash": 6, "retreat": 6,
	"shoot": 4}
const CLOSE_PLAN: Dictionary = {
	"light": 32, "guard": 20, "low_light": 12, "throw": 12, "heavy": 9, "sweep": 8, "retreat": 7}
## Against someone who is guarding. Throws and low attacks get through.
const GUARD_BREAK_PLAN: Dictionary = {"throw": 50, "sweep": 14, "low_light": 14, "light": 12, "retreat": 10}
## Chance to stop at heavy attack range instead of walking into light attacks.
const KEEP_RANGE_CHANCE: int = 75

var player: int = 1

var _me: BaseFighter = null
var _foe: BaseFighter = null
var _combat: CombatManager = null
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()

## What the opponent did on recent frames, oldest first.
var _memory: Array[Dictionary] = []
var _reaction: int = MAX_REACTION
## Button steps still to press: {"hold": Array, "frames": int} and optionally
## "until": stop early once this close.
var _plan: Array[Dictionary] = []
## Buttons to press if the current attack connects.
var _combo: Array[StringName] = []
var _was_down: bool = false
var _was_blocking: bool = false

## Counts attacks and jumps, so each one gets only one chance to be answered.
var _attack_count: int = 0
var _jump_count: int = 0
var _answered_attack: int = 0
var _answered_jump: int = 0
var _shot_age: int = 0
var _answered_shot: bool = false


func _init(me: BaseFighter, foe: BaseFighter, combat: CombatManager, random_seed: int) -> void:
	player = me.player
	_me = me
	_foe = foe
	_combat = combat
	_rng.seed = random_seed


## Call before input is sampled. Nothing is pressed while the round is not running.
func tick(fighting: bool) -> void:
	if not fighting:
		_forget()
		_press([])
		return
	# Hit-stop and ultimate freezes also freeze the CPU's thinking.
	if _combat.freeze > 0:
		return
	_watch()
	match _me.state:
		BaseFighter.State.HITSTUN, BaseFighter.State.KNOCKDOWN, BaseFighter.State.GETUP, BaseFighter.State.KO:
			_plan.clear()
			_combo.clear()
			_was_down = true
			_press([])
		BaseFighter.State.BLOCKSTUN:
			# Keeps guarding for a moment after the last hit.
			_was_blocking = true
			_plan = [_guard_step(3)]
			_press(_plan[0]["hold"])
		BaseFighter.State.ATTACK:
			_continue_combo()
		_:
			if not _me.airborne and _me.state != BaseFighter.State.DASH:
				_react()
			if _plan.is_empty() and not _me.airborne:
				_decide()
			_follow_plan()


# --- Seeing ---

func _watch() -> void:
	var before: Dictionary = {} if _memory.is_empty() else _memory.back()
	var attacking: bool = _foe.state == BaseFighter.State.ATTACK
	if attacking and (not before.get("attacking", false) or _foe.state_frame <= int(before["frame"])):
		_attack_count += 1
	if _foe.airborne and not before.get("airborne", false):
		_jump_count += 1
	_memory.append({
		"x": _foe.position.x, "state": _foe.state, "frame": _foe.state_frame,
		"airborne": _foe.airborne, "crouching": _foe.crouching, "attacking": attacking,
		"move": _foe.current_move if attacking else {},
		"attack": _attack_count, "jump": _jump_count,
	})
	if _memory.size() > MAX_REACTION + 1:
		_memory.pop_front()
	_shot_age = _shot_age + 1 if _foe_shot() != null else 0
	if _shot_age == 0:
		_answered_shot = false


## The opponent as the CPU sees them: some frames ago.
func _seen() -> Dictionary:
	return _memory[maxi(0, _memory.size() - 1 - _reaction)]


func _distance() -> float:
	return absf(float(_seen()["x"]) - _me.position.x)


func _foe_shot() -> Projectile:
	for projectile: Projectile in _combat.projectiles:
		if projectile.is_shot and projectile.shooter == _foe:
			return projectile
	return null


func _forget() -> void:
	_memory.clear()
	_plan.clear()
	_combo.clear()
	_was_down = false
	_was_blocking = false
	_answered_attack = _attack_count
	_answered_jump = _jump_count


# --- Reacting ---

## Answers new attacks, jumps and shots, but not every time.
func _react() -> void:
	var seen: Dictionary = _seen()
	if int(seen["attack"]) > _answered_attack and seen["attacking"]:
		_answered_attack = int(seen["attack"])
		if _distance() <= _reach(seen["move"], _me) + 40.0 and _chance(BLOCK_CHANCE):
			_plan = [_guard_step(_between(16, 30))]
			return
	if seen["airborne"] and int(seen["jump"]) > _answered_jump and _distance() < ANTI_AIR:
		_answered_jump = int(seen["jump"])
		match _pick({"anti_air": 32, "guard": 36, "nothing": 32}):
			"anti_air": _plan = _attack([&"down", &"special"])
			"guard": _plan = [_step([&"block"], _between(18, 28))]
		return
	var shot: Projectile = _foe_shot()
	if shot == null or _answered_shot or _shot_age < _reaction:
		return
	var gap: float = absf(shot.position.x - _me.position.x)
	if gap <= float(shot.move["projectile"]["speed"]) * SHOT_WARNING:
		_answered_shot = true
		match _pick({"guard": 45, "jump": 30, "nothing": 25}):
			"guard": _plan = [_step([&"block"], SHOT_WARNING + 4)]
			"jump": _plan = [_step([&"up", &"forward"], 2), _step([], 8)]


## Crouching guard stops most things. Jumping attacks need a standing one.
func _guard_step(frames: int) -> Dictionary:
	var seen: Dictionary = _seen()
	var guard: String = seen["move"].get("guard", "")
	var high: bool = seen["airborne"] or guard == "high"
	var hold: Array[StringName] = [&"block"]
	if not high:
		hold.append(&"down")
	return _step(hold, frames)


func _continue_combo() -> void:
	if _me.has_hit and not _combo.is_empty():
		_press([_combo.pop_front()])
	else:
		_press([])


# --- Deciding ---

func _decide() -> void:
	_reaction = _between(MIN_REACTION, MAX_REACTION)
	_combo.clear()
	var distance: float = _distance()
	var seen: Dictionary = _seen()
	if _was_down:
		_was_down = false
		if _chance(WAKE_UP_BLOCK_CHANCE):
			_plan = [_guard_step(_between(18, 34))]
			return
	if _was_blocking:
		_was_blocking = false
		if distance <= _reach_of("light") and _chance(PUNISH_CHANCE):
			_plan = _plan_for(_pick({"light": 70, "throw": 30}), distance)
			return
	if seen["state"] in [BaseFighter.State.KNOCKDOWN, BaseFighter.State.GETUP, BaseFighter.State.KO]:
		# Lets the opponent stand up. Attacks would go through them.
		var hold: Array[StringName] = []
		if distance < JUMP_IN:
			hold.append(&"back")
		_plan = [_step(hold, _between(10, 22))]
		if distance > JUMP_IN and _me.wants_unique():
			_plan = _attack([&"block", &"special"])
		return
	if distance > FAR and _me.wants_unique() and _chance(UNIQUE_CHANCE):
		_plan = _attack([&"block", &"special"])
		return
	if (_me.meter >= BaseFighter.MAX_METER and _chance(ULTIMATE_CHANCE)
			and distance <= _reach_of("ultimate") * 0.85):
		_plan = _attack([&"ultimate"])
		return
	var options: Dictionary = MIDDLE_PLAN
	if distance > FAR:
		options = FAR_PLAN
	elif distance <= _reach_of("light"):
		options = CLOSE_PLAN
	var guarding: bool = seen["state"] in [BaseFighter.State.BLOCK, BaseFighter.State.BLOCKSTUN]
	if guarding and distance <= _reach_of("light") + 40.0:
		options = GUARD_BREAK_PLAN
	_plan = _plan_for(_pick(options), distance)


func _plan_for(choice: String, distance: float) -> Array[Dictionary]:
	match choice:
		"dash":
			return [_step([&"forward", &"dash"], 1), _step([], 17)]
		"jump":
			return [_step([&"up", &"forward"], 2), _step([], 4)]
		"jump_attack":
			if distance >= JUMP_IN:
				return [_step([&"up", &"forward"], 2), _step([], JUMP_ATTACK_WAIT),
					_step([&"heavy" if _chance(70) else &"light"], 1), _step([], 2)]
		"poke":
			if distance <= _reach_of("heavy"):
				_plan_combo([&"special"])
				return _attack([&"heavy"])
		"shoot":
			if not _me.projectile_active:
				return _attack([&"back", &"special"])
		"rush":
			if distance <= _reach_of("special"):
				_plan_combo([])
				return _attack([&"forward", &"special"])
		"retreat":
			return [_step([&"back"], _between(12, 26))]
		"guard":
			return [_guard_step(_between(16, 36))]
		"light":
			_plan_combo([&"light", &"heavy", &"special"])
			return _attack([&"light"])
		"low_light":
			_plan_combo([&"heavy", &"special"])
			return _attack([&"down", &"light"])
		"heavy":
			_plan_combo([&"special"])
			return _attack([&"heavy"])
		"sweep":
			return _attack([&"down", &"heavy"])
		"throw":
			if distance <= _reach_of("throw"):
				return _attack([&"forward", &"light", &"heavy"])
			var closer: Dictionary = _step([&"forward"], 12)
			closer["until"] = _reach_of("throw")
			var throw_plan: Array[Dictionary] = [closer]
			throw_plan.append_array(_attack([&"forward", &"light", &"heavy"]))
			return throw_plan
	var walk: Dictionary = _step([&"forward"], _between(14, 34))
	var keep_range: bool = distance > _reach_of("heavy") and _chance(KEEP_RANGE_CHANCE)
	walk["until"] = _reach_of("heavy") if keep_range else _reach_of("light") - 15.0
	return [walk]


## Each next hit is less likely, so most combos stay short.
func _plan_combo(buttons: Array[StringName]) -> void:
	for button: StringName in buttons:
		if not _chance(COMBO_CHANCE):
			return
		_combo.append(button)
	if _me.meter >= BaseFighter.MAX_METER and _chance(ULTIMATE_CHANCE):
		_combo.append(&"ultimate")


## One press, a release, then a rest once the attack is over.
func _attack(buttons: Array[StringName]) -> Array[Dictionary]:
	return [_step(buttons, 1), _step([], _between(MIN_REST, MAX_REST))]


## How far away a move can hit, taken from the move data so new fighters just work.
func _reach(move: Dictionary, defender: BaseFighter) -> float:
	if move.has("projectile"):
		return 0.0
	var result: float = 0.0
	for box: Dictionary in move["hitboxes"]:
		result = maxf(result, float(box["x"]) + float(box["w"]))
	if move.has("advance"):
		var advance: Dictionary = move["advance"]
		var last: int = mini(int(advance["to"]), int(move["startup"]) + int(move["active"]) - 1)
		result += (last - int(advance["from"]) + 1) * float(advance["speed"])
	return result + defender.body_width * 0.5


## Reach of the main standing move of this kind.
func _reach_of(input: String) -> float:
	for move: Dictionary in _me.moves:
		if move["input"] == input and move["state"] == "standing" and not move.has("direction"):
			return _reach(move, _foe)
	return 0.0


# --- Pressing ---

func _step(hold: Array[StringName], frames: int) -> Dictionary:
	return {"hold": hold, "frames": frames}


func _follow_plan() -> void:
	if _plan.is_empty():
		_press([])
		return
	var step: Dictionary = _plan[0]
	_press(step["hold"])
	step["frames"] = int(step["frames"]) - 1
	if int(step["frames"]) <= 0 or _distance() <= float(step.get("until", -1.0)):
		_plan.pop_front()


## Turns forward and back into left and right.
func _press(hold: Array[StringName]) -> void:
	var actions: Array[StringName] = []
	for action: StringName in hold:
		match action:
			&"forward": actions.append(&"right" if _me.facing > 0 else &"left")
			&"back": actions.append(&"left" if _me.facing > 0 else &"right")
			_: actions.append(action)
	InputManager.set_scripted(player, actions)


# --- Chance ---

func _between(low: int, high: int) -> int:
	return _rng.randi_range(low, high)


func _chance(percent: int) -> bool:
	return _rng.randi_range(1, 100) <= percent


## Picks a key. Higher weights come up more often.
func _pick(weights: Dictionary) -> String:
	var total: int = 0
	for key: String in weights:
		total += int(weights[key])
	var roll: int = _rng.randi_range(1, total)
	for key: String in weights:
		roll -= int(weights[key])
		if roll <= 0:
			return key
	return ""
