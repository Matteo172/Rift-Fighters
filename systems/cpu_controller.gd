class_name CpuController
extends RefCounted
## Plays one fighter by pressing the same virtual buttons as a person.
## It sees the opponent late, like human reactions, and all its choices come from
## a seeded generator, so the same fight always plays out the same way.

## Each level only changes how fast and how carefully the CPU plays. Damage, health
## and speed stay equal, and it never reads the player's buttons.
## "reaction": frames before it notices what the opponent does (lowest, highest).
## "rest": frames it pauses after its own attacks, which gives the player a turn.
## The others are chances in percent. "hesitate" is doing nothing for a moment,
## "punish" is hitting back after a block, "combo" is adding one more hit, and
## "keep_range" is stopping at heavy range instead of walking into light attacks.
## "predict" guesses where a moving opponent is now. "middle" and "close" replace
## the plans below.
const LEVELS: Array[Dictionary] = [
	{
		"name": "Easy", "reaction": [20, 30], "rest": [16, 40], "hesitate": 30,
		"block": 25, "wake_up_block": 30, "punish": 20, "combo": 25, "ultimate": 15,
		"keep_range": 40,
	},
	{
		"name": "Normal", "reaction": [12, 20], "rest": [4, 18], "hesitate": 0,
		"block": 55, "wake_up_block": 55, "punish": 60, "combo": 60, "ultimate": 40,
		"keep_range": 75,
	},
	{
		"name": "Hard", "reaction": [9, 14], "rest": [1, 7], "hesitate": 0,
		"block": 85, "wake_up_block": 75, "punish": 90, "combo": 88, "ultimate": 75,
		"keep_range": 90, "predict": true,
		"middle": {"rush": 35, "jump_attack": 30, "poke": 25, "guard": 10},
		"close": {"light": 45, "throw": 30, "guard": 15, "low_light": 10},
	},
]
const NORMAL: int = 1
## The slowest reaction of any level. Older memories are forgotten.
const MEMORY: int = 30
## Movement is judged over this many frames.
const PREDICT_FROM: int = 4
## Distances in pixels between the two fighters.
const FAR: float = 330.0
const JUMP_IN: float = 160.0
const ANTI_AIR: float = 190.0
## A jump lasts about 40 frames. The attack is pressed on the way down.
const JUMP_ATTACK_WAIT: int = 23
## Reacts to a shot when it is this many frames away.
const SHOT_WARNING: int = 22

const UNIQUE_CHANCE: int = 30

## What to do at each distance, as weights.
const FAR_PLAN: Dictionary = {"walk": 40, "shoot": 28, "dash": 18, "jump": 8, "guard": 6}
const MIDDLE_PLAN: Dictionary = {
	"poke": 26, "walk": 20, "rush": 16, "jump_attack": 16, "guard": 10, "dash": 6, "retreat": 6,
	"shoot": 4}
const CLOSE_PLAN: Dictionary = {
	"light": 32, "guard": 20, "low_light": 12, "throw": 12, "heavy": 9, "sweep": 8, "retreat": 7}
## Against someone who is guarding. Throws and low attacks get through.
const GUARD_BREAK_PLAN: Dictionary = {"throw": 50, "sweep": 14, "low_light": 14, "light": 12, "retreat": 10}

var player: int = 1
## One of LEVELS.
var level: Dictionary = LEVELS[NORMAL]

var _me: BaseFighter = null
var _foe: BaseFighter = null
var _combat: CombatManager = null
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()

## What the opponent did on recent frames, oldest first.
var _memory: Array[Dictionary] = []
var _reaction: int = MEMORY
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


func _init(me: BaseFighter, foe: BaseFighter, combat: CombatManager, random_seed: int,
		level_index: int = NORMAL) -> void:
	level = LEVELS[level_index]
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
	if _memory.size() > MEMORY + PREDICT_FROM + 1:
		_memory.pop_front()
	_shot_age = _shot_age + 1 if _foe_shot() != null else 0
	if _shot_age == 0:
		_answered_shot = false


## The opponent as the CPU sees them: some frames ago.
func _seen() -> Dictionary:
	return _memory[maxi(0, _memory.size() - 1 - _reaction)]


func _distance() -> float:
	var x: float = _seen()["x"]
	var index: int = _memory.size() - 1 - _reaction
	if level.get("predict", false) and index >= PREDICT_FROM:
		# Guesses that the opponent kept moving as they were when last seen.
		var speed: float = (x - float(_memory[index - PREDICT_FROM]["x"])) / PREDICT_FROM
		x += speed * _reaction
	return absf(x - _me.position.x)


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
		if _distance() <= _reach(seen["move"], _me) + 40.0 and _chance(level["block"]):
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
	_reaction = _between(level["reaction"][0], level["reaction"][1])
	_combo.clear()
	var distance: float = _distance()
	var seen: Dictionary = _seen()
	if _chance(level["hesitate"]):
		_plan = [_step([], _between(12, 30))]
		return
	if _was_down:
		_was_down = false
		if _chance(level["wake_up_block"]):
			_plan = [_guard_step(_between(18, 34))]
			return
	if _was_blocking:
		_was_blocking = false
		if distance <= _reach_of("light") and _chance(level["punish"]):
			_plan = _plan_for(_pick({"light": 70, "throw": 30}), distance)
			return
	if seen["state"] in [BaseFighter.State.KNOCKDOWN, BaseFighter.State.GETUP, BaseFighter.State.KO]:
		# Lets the opponent stand up. Attacks would go through them.
		var hold: Array[StringName] = []
		if distance < JUMP_IN:
			hold.append(&"back")
		_plan = [_step(hold, _between(10, 22))]
		if distance > JUMP_IN and _me.wants_unique(seen["x"]):
			_plan = _attack([&"block", &"special"])
		return
	if _me.wants_unique(seen["x"]) and _chance(UNIQUE_CHANCE):
		_plan = _attack([&"block", &"special"])
		return
	if (_me.meter >= BaseFighter.MAX_METER and _chance(level["ultimate"])
			and distance <= _reach_of("ultimate") * 0.85):
		_plan = _attack([&"ultimate"])
		return
	# A fighter's stats.json can have its own plans, such as keeping away.
	var style: Dictionary = _me.stats.get("cpu", {})
	var options: Dictionary = style.get("middle", level.get("middle", MIDDLE_PLAN))
	if distance > FAR:
		options = style.get("far", FAR_PLAN)
	elif distance <= _reach_of("light"):
		options = level.get("close", CLOSE_PLAN)
	var guarding: bool = seen["state"] in [BaseFighter.State.BLOCK, BaseFighter.State.BLOCKSTUN]
	if guarding and distance <= _reach_of("light") + 40.0:
		options = GUARD_BREAK_PLAN
	_plan = _plan_for(_pick(options), distance)


func _plan_for(choice: String, distance: float) -> Array[Dictionary]:
	match choice:
		"dash":
			return [_step([&"forward", &"dash"], 1), _step([], 17)]
		"jump":
			return _plan_jump()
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
				return _attack(_shot_buttons())
		"rush":
			if distance <= _reach_of("special"):
				_plan_combo([])
				return _attack([&"forward", &"special"])
		"backdash":
			return [_step([&"back", &"dash"], 1), _step([], 17)]
		"retreat":
			return [_step([&"back"], _between(12, 26))]
		"guard":
			return [_guard_step(_between(16, 36))]
		"light":
			var hits: Array[StringName] = []
			for move: Dictionary in _me.moves:
				if move["input"] == "light" and move["state"] == "chain":
					hits.append(&"light")
			hits.append_array([&"heavy", &"special"])
			_plan_combo(hits)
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
	var keep_range: bool = distance > _reach_of("heavy") and _chance(level["keep_range"])
	walk["until"] = _reach_of("heavy") if keep_range else _reach_of("light") - 15.0
	return [walk]


## Jumps in, using the fighter's own way of moving in the air.
func _plan_jump() -> Array[Dictionary]:
	var plan: Array[Dictionary] = [_step([&"up", &"forward"], 2)]
	if _me.stats.has("air_dash_frames"):
		plan.append_array([_step([], 14), _step([&"forward", &"dash"], 1)])
	elif _me.stats.has("air_jumps"):
		plan.append_array([_step([], 18), _step([&"up", &"forward"], 2)])
	elif _me.stats.has("glide_speed"):
		plan.append(_step([&"up", &"forward"], 45))
	plan.append(_step([], 4))
	return plan


## Buttons for one of the fighter's shots.
func _shot_buttons() -> Array[StringName]:
	var directions: Array[String] = []
	for move: Dictionary in _me.moves:
		if move.has("projectile"):
			directions.append(move.get("direction", ""))
	var buttons: Array[StringName] = [&"special"]
	if directions.is_empty():
		return buttons
	var pick: String = directions[0]
	if directions.size() > 1:
		pick = directions[_between(0, directions.size() - 1)]
	if pick != "":
		buttons.append(StringName(pick))
	return buttons


## Each next hit is less likely, so most combos stay short.
func _plan_combo(buttons: Array[StringName]) -> void:
	for button: StringName in buttons:
		if not _chance(level["combo"]):
			return
		_combo.append(button)
	if _me.meter >= BaseFighter.MAX_METER and _chance(level["ultimate"]):
		_combo.append(&"ultimate")


## One press, a release, then a rest once the attack is over.
func _attack(buttons: Array[StringName]) -> Array[Dictionary]:
	return [_step(buttons, 1), _step([], _between(level["rest"][0], level["rest"][1]))]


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
