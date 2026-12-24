class_name BaseFighter
extends Node2D
## Shared fighter logic. Stats and moves come from the character's JSON files.
## The origin is between the feet. All timing is in frames at 60 FPS.

## Sent when an ultimate starts, so the match can freeze for a moment.
signal ultimate_started(fighter: BaseFighter)
## Sent on the frame a projectile leaves the fighter.
signal projectile_fired(fighter: BaseFighter, move: Dictionary, percent: int)
## Sent when a character script adds something of its own, such as a decoy.
signal helper_spawned(helper: Projectile)

enum State {
	IDLE, WALK, CROUCH, JUMP, DASH, ATTACK, BLOCK,
	HITSTUN, BLOCKSTUN, KNOCKDOWN, GETUP, KO,
}

const MAX_METER: int = 100
## Pushback is spread over this many frames so a hit slides instead of teleporting.
const PUSHBACK_FRAMES: int = 5
## Airborne pushboxes lose their lower part so fighters can jump over each other.
const AIR_PUSHBOX_LIFT: float = 50.0
const KNOCKDOWN_FRAMES: int = 30
const GETUP_FRAMES: int = 14
const LYING_HEIGHT: float = 40.0
## Upward speed of a fighter who is knocked out while standing.
const KO_LAUNCH: float = 9.0
## A light or heavy can still become a throw this many frames after it starts.
const THROW_LENIENCY: int = 3
## Highest priority first, when several buttons are pressed together.
const ATTACK_INPUTS: Array[String] = ["ultimate", "special", "heavy", "light"]
const ACTIONABLE: Array[State] = [State.IDLE, State.WALK, State.CROUCH, State.BLOCK]

@export_dir var data_folder: String = ""
@export var body_color: Color = Color.WHITE
@export var accent_color: Color = Color.BLACK

var player: int = 0
var facing: int = 1
var state: State = State.IDLE
## Frames spent in the current state. The first frame is 0.
var state_frame: int = 0
var velocity: Vector2 = Vector2.ZERO
var airborne: bool = false
var crouching: bool = false

var health: int = 0
var max_health: int = 0
var meter: int = 0

var current_move: Dictionary = {}
## Damage percent of the current move. Motion inputs raise it.
var move_percent: int = 100
## True once the current attack has connected, so each attack hits only once.
var has_hit: bool = false
## Only one projectile per fighter may be out. Set by CombatManager.
var projectile_active: bool = false
## Changed by unique mechanics such as Overdrive.
var speed_percent: int = 100
var damage_percent: int = 100

## True once the current move's armor has absorbed a hit.
var armor_used: bool = false
## Air movement left before landing. Which fighter has what is in stats.json.
var air_jumps_left: int = 0
var air_dash_left: bool = false

var hits_taken: int = 0
## Hits and damage of the combo this fighter is currently caught in.
var combo_hits: int = 0
var combo_damage: int = 0

var stats: Dictionary = {}
var moves: Array = []
var body_width: float = 0.0
var body_height: float = 0.0

## Art for this character, or null to draw boxes.
var art: FighterSprite = null
## Optional animation shown while idle: "intro" or "victory". Visual only.
var pose: String = ""
var pose_frame: int = 0

var _floor_y: float = 0.0
var _stun_frames: int = 0
var _push_step: float = 0.0
var _push_frames_left: int = 0
var _dash_direction: int = 0
## Frames left of an air dash.
var _air_dash_frames: int = 0
var _queued_move: Dictionary = {}
var _queued_percent: int = 100


func setup(player_index: int, start: Vector2, start_facing: int) -> void:
	player = player_index
	stats = _load_json(data_folder.path_join("stats.json"))
	moves = _load_json(data_folder.path_join("moves.json"))
	body_width = stats["body_width"]
	body_height = stats["body_height"]
	max_health = int(stats["health"])
	art = FighterSprite.load_from(data_folder)
	FighterSprite.smooth(self)
	_floor_y = start.y
	reset(start, start_facing)


## Back to a fresh round. Meter is left to the caller.
func reset(start: Vector2, start_facing: int) -> void:
	position = start
	facing = start_facing
	health = max_health
	velocity = Vector2.ZERO
	airborne = false
	crouching = false
	combo_hits = 0
	combo_damage = 0
	_push_frames_left = 0
	_set_state(State.IDLE)
	pose = ""
	show_pose("intro")


## Advances one logic frame.
func tick(opponent: BaseFighter) -> void:
	state_frame += 1
	_tick_unique()
	if not airborne:
		velocity.x = 0.0
	_finish_timed_states()
	if state in ACTIONABLE:
		_face(opponent)
		_ground_control()
	elif state == State.JUMP:
		_air_control()
	elif state == State.ATTACK:
		_attack_control()
	elif state == State.BLOCKSTUN:
		# The guard height can still change between hits.
		crouching = InputManager.is_pressed(player, &"down")
	elif state == State.DASH:
		velocity.x = _dash_direction * _speed("dash_speed")
	_move()
	pose_frame += 1
	if state != State.IDLE:
		pose = ""
	queue_redraw()


## Runs instead of tick() during hit-stop, so cancels pressed then are not lost.
func tick_frozen() -> void:
	_queue_cancel()
	queue_redraw()


func take_hit(damage: int, stun: int, launch: float) -> void:
	hits_taken += 1
	health = maxi(0, health - damage)
	combo_damage += damage
	_stun_frames = stun
	crouching = false
	if health == 0 and not airborne:
		launch = maxf(launch, KO_LAUNCH)
	if launch > 0.0 or airborne:
		airborne = true
		velocity = Vector2(0.0, -launch)
	_set_state(State.HITSTUN)


func take_block(move: Dictionary, damage: int) -> void:
	health = maxi(0, health - damage)
	_stun_frames = int(move["blockstun"])
	_set_state(State.BLOCKSTUN)


## Armored frames of some moves take one hit without stopping.
## Throws and ultimates go through armor.
func absorbs(move: Dictionary) -> bool:
	return is_armored() and move["guard"] != "throw" and move["input"] != "ultimate"


func is_armored() -> bool:
	if state != State.ATTACK or armor_used or not current_move.has("armor"):
		return false
	var armor: Dictionary = current_move["armor"]
	return state_frame >= int(armor["from"]) and state_frame <= int(armor["to"])


## Armor halves the damage and never lets the hit K.O.
func absorb(damage: int) -> void:
	hits_taken += 1
	armor_used = true
	health = maxi(1, health - damage / 2)


## Shows a pose while idle. Anything else the fighter does cancels it.
func show_pose(id: String) -> void:
	if pose != id and state == State.IDLE:
		pose = id
		pose_frame = 0


func is_dashing_forward() -> bool:
	return _dash_direction == facing


## Slides the fighter by this many pixels over the next few frames.
func push(distance: float) -> void:
	_push_step = distance / PUSHBACK_FRAMES
	_push_frames_left = PUSHBACK_FRAMES


func gain_meter(amount: int) -> void:
	meter = clampi(meter + amount, 0, MAX_METER)


func can_block(guard: String) -> bool:
	if state != State.BLOCK and state != State.BLOCKSTUN:
		return false
	match guard:
		"mid": return true
		"high": return not crouching
		"low": return crouching
	return false


func can_be_thrown() -> bool:
	return not airborne and state != State.HITSTUN and state != State.BLOCKSTUN


func is_invincible() -> bool:
	match state:
		State.KNOCKDOWN, State.GETUP, State.KO:
			return true
		State.DASH:
			# Only the start of a back dash is safe.
			return (_dash_direction != facing
				and state_frame < int(stats["backdash_invincible"]))
		State.ATTACK:
			return state_frame < int(current_move.get("invincible", 0))
	return false


func get_hurtbox() -> Rect2:
	var height: float = body_height
	if state == State.KNOCKDOWN or state == State.KO:
		height = LYING_HEIGHT
	elif crouching:
		height = stats["crouch_height"]
	return Rect2(position.x - body_width * 0.5, position.y - height, body_width, height)


func get_pushbox() -> Rect2:
	var box: Rect2 = get_hurtbox()
	if airborne:
		box.size.y -= AIR_PUSHBOX_LIFT
	return box


## Hitboxes of the current frame in stage coordinates. Empty outside active frames.
func get_hitboxes() -> Array[Rect2]:
	var result: Array[Rect2] = []
	if state == State.ATTACK:
		for box: Rect2 in active_boxes(current_move, state_frame, facing):
			box.position += position
			result.append(box)
	return result


## Hitboxes of a move on one of its frames, relative to the feet.
static func active_boxes(move: Dictionary, frame: int, side: int) -> Array[Rect2]:
	var result: Array[Rect2] = []
	# Frames count from 0: startup, then active, then recovery.
	var first_active: int = int(move["startup"])
	var last_active: int = first_active + int(move["active"]) - 1
	if frame < first_active or frame > last_active:
		return result
	# A box stays out until an entry with a later "frame" replaces it.
	var latest: int = -1
	for box: Dictionary in move["hitboxes"]:
		if int(box["frame"]) <= frame:
			latest = maxi(latest, int(box["frame"]))
	for box: Dictionary in move["hitboxes"]:
		if int(box["frame"]) == latest:
			result.append(_mirrored(box, side))
	return result


func _finish_timed_states() -> void:
	match state:
		State.ATTACK:
			var total: int = (
				int(current_move["startup"]) + int(current_move["active"])
				+ int(current_move["recovery"])
			)
			if state_frame >= total:
				_set_state(State.JUMP if airborne else State.IDLE)
		State.HITSTUN:
			# Airborne hitstun lasts until landing, which is a knockdown.
			if not airborne and state_frame >= _stun_frames:
				_end_combo()
				_set_state(State.IDLE)
		State.BLOCKSTUN:
			if state_frame >= _stun_frames:
				_set_state(State.IDLE)
		State.DASH:
			var forward: bool = _dash_direction == facing
			if state_frame >= int(stats["dash_frames" if forward else "backdash_frames"]):
				_set_state(State.IDLE)
		State.KNOCKDOWN:
			if state_frame >= KNOCKDOWN_FRAMES:
				_end_combo()
				_set_state(State.GETUP)
		State.GETUP:
			if state_frame >= GETUP_FRAMES:
				_set_state(State.IDLE)


func _ground_control() -> void:
	var direction: int = InputManager.horizontal(player)
	crouching = InputManager.is_pressed(player, &"down")
	if _try_unique():
		return
	if _wants_throw() and _take_throw_press():
		_begin(_find_move("throw"))
		return
	var move: Dictionary = _choose_move(ATTACK_INPUTS)
	if not move.is_empty():
		_begin(move)
	elif _try_dash(direction):
		pass
	elif InputManager.is_pressed(player, &"block"):
		_enter(State.BLOCK)
	elif InputManager.is_pressed(player, &"up"):
		airborne = true
		crouching = false
		air_jumps_left = int(stats.get("air_jumps", 0))
		air_dash_left = stats.has("air_dash_frames")
		_air_dash_frames = 0
		velocity = Vector2(direction * _speed("air_speed"), -float(stats["jump_height"]))
		_set_state(State.JUMP)
	elif crouching:
		_enter(State.CROUCH)
	elif direction != 0:
		velocity.x = direction * _speed("walk_speed")
		_enter(State.WALK)
	else:
		_enter(State.IDLE)


## Everyone can attack in the air. Some fighters can also move there.
func _air_control() -> void:
	var direction: int = InputManager.horizontal(player)
	if _air_dash_frames > 0:
		_air_dash_frames -= 1
		velocity.y = 0.0
		if _air_dash_frames == 0:
			velocity.x = signf(velocity.x) * _speed("air_speed")
	var move: Dictionary = _choose_move(ATTACK_INPUTS)
	if not move.is_empty():
		if _air_dash_frames > 0:
			_air_dash_frames = 0
			velocity.x = signf(velocity.x) * _speed("air_speed")
		_begin(move)
	elif air_dash_left and InputManager.take_press(player, &"dash"):
		air_dash_left = false
		_air_dash_frames = int(stats["air_dash_frames"])
		velocity = Vector2((direction if direction != 0 else facing) * _speed("air_dash_speed"), 0.0)
	elif air_jumps_left > 0 and InputManager.just_pressed(player, &"up"):
		air_jumps_left -= 1
		velocity = Vector2(direction * _speed("air_speed"), -float(stats["air_jump_height"]))
	elif stats.has("glide_speed") and InputManager.is_pressed(player, &"up"):
		velocity.y = minf(velocity.y, float(stats["glide_speed"]))


func _attack_control() -> void:
	# Light and heavy are rarely pressed on the same frame, so allow a late second one.
	var is_early: bool = state_frame <= THROW_LENIENCY and current_move["state"] == "standing"
	if is_early and current_move["input"] in ["light", "heavy"] and _wants_throw():
		_take_throw_press()
		_begin(_find_move("throw"))
	else:
		_queue_cancel()
		if not _queued_move.is_empty():
			_begin(_queued_move, _queued_percent)
	if current_move.has("advance"):
		var advance: Dictionary = current_move["advance"]
		if state_frame >= int(advance["from"]) and state_frame <= int(advance["to"]):
			velocity.x = facing * float(advance["speed"]) * speed_percent / 100.0
	if current_move.has("projectile") and state_frame == int(current_move["projectile"]["frame"]):
		projectile_fired.emit(self, current_move, move_percent)


## After a hit or block, a move may be cancelled into the ones it lists.
func _queue_cancel() -> void:
	if state != State.ATTACK or not has_hit or not _queued_move.is_empty():
		return
	var allowed: Array[String] = []
	allowed.assign(current_move["cancel_into"])
	if not airborne:
		crouching = InputManager.is_pressed(player, &"down")
	_queued_move = _choose_move(allowed, current_move.get("chain", ""))
	_queued_percent = move_percent_for(_queued_move)
	if not airborne and _queued_move.is_empty():
		crouching = current_move["state"] == "crouching"


## Takes the best pressed attack from the buffer, or returns {} if there is none.
func _choose_move(allowed: Array[String], chain: String = "") -> Dictionary:
	for input: String in ATTACK_INPUTS:
		if input not in allowed or (input == "ultimate" and meter < MAX_METER):
			continue
		var move: Dictionary = _find_move(input)
		if input == "light" and chain != "":
			move = _find_move_by_id(chain)
		if move.has("projectile") and projectile_active:
			continue
		if not move.is_empty() and InputManager.take_press(player, StringName(input)):
			return move
	return {}


func _find_move(input: String) -> Dictionary:
	var stances: Array[String] = ["standing"]
	if airborne:
		stances = ["jumping"]
	elif crouching:
		stances = ["crouching", "standing"]
	var wanted: String = _move_direction() if input == "special" else ""
	var fallback: Dictionary = {}
	for stance: String in stances:
		for move: Dictionary in moves:
			if move["input"] != input or move["state"] != stance:
				continue
			var direction: String = move.get("direction", "")
			if direction == wanted:
				return move
			if direction == "" and fallback.is_empty():
				fallback = move
	return fallback


func _find_move_by_id(id: String) -> Dictionary:
	for move: Dictionary in moves:
		if move["id"] == id:
			return move
	return {}


## The optional motion for a move adds 10% damage.
func move_percent_for(move: Dictionary) -> int:
	if move.has("motion") and InputManager.buffers[player].motion() == StringName(move["motion"]):
		return 110 * damage_percent / 100
	return damage_percent


func _begin(move: Dictionary, percent: int = -1) -> void:
	if move.is_empty():
		return
	move_percent = percent if percent > 0 else move_percent_for(move)
	current_move = move
	has_hit = false
	armor_used = false
	crouching = move["state"] == "crouching"
	_set_state(State.ATTACK)
	if move["input"] == "ultimate":
		meter -= MAX_METER
		ultimate_started.emit(self)


## Which directional special is held: "back", "down" or "" for the main one.
func _move_direction() -> String:
	var buffer: InputBuffer = InputManager.buffers[player]
	match buffer.direction():
		1, 2, 3: return "down"
		InputBuffer.BACK: return "back"
		# Letting go right after a quarter circle back still counts.
		InputBuffer.NEUTRAL: return "back" if buffer.motion() == &"qcb" else ""
	return ""


func _speed(stat: String) -> float:
	return float(stats[stat]) * speed_percent / 100.0


## Hooks for a character's own script. Return true if the input was used.
func _try_unique() -> bool:
	return false


## True when the unique mechanic is worth using now. The CPU asks this, and
## passes where it last saw the opponent.
func wants_unique(_foe_x: float) -> bool:
	return false


func _tick_unique() -> void:
	pass


## Throw input: forward + light + heavy.
func _wants_throw() -> bool:
	return (
		InputManager.is_pressed(player, &"light") and InputManager.is_pressed(player, &"heavy")
		and InputManager.buffers[player].direction() == InputBuffer.FORWARD
	)


func _take_throw_press() -> bool:
	var light: bool = InputManager.take_press(player, &"light")
	var heavy: bool = InputManager.take_press(player, &"heavy")
	return light or heavy


func _try_dash(direction: int) -> bool:
	var tap: StringName = InputManager.buffers[player].double_tap()
	if InputManager.take_press(player, &"dash"):
		# Neutral dashes forward.
		_dash_direction = direction if direction != 0 else facing
	elif tap != &"":
		_dash_direction = facing if tap == &"forward" else -facing
	else:
		return false
	crouching = false
	velocity.x = _dash_direction * _speed("dash_speed")
	_set_state(State.DASH)
	return true


## Velocity is in pixels per frame, so no delta is involved.
func _move() -> void:
	if _push_frames_left > 0:
		position.x += _push_step
		_push_frames_left -= 1
	position += velocity
	if not airborne:
		return
	velocity.y += float(stats["gravity"])
	if position.y >= _floor_y:
		_land()


func _land() -> void:
	position.y = _floor_y
	airborne = false
	velocity = Vector2.ZERO
	if state != State.HITSTUN:
		_set_state(State.IDLE)
	elif health == 0:
		_set_state(State.KO)
	else:
		_set_state(State.KNOCKDOWN)


func _end_combo() -> void:
	combo_hits = 0
	combo_damage = 0


func _face(opponent: BaseFighter) -> void:
	if opponent.position.x != position.x:
		facing = 1 if opponent.position.x > position.x else -1


## Changes state only if needed, so state_frame keeps counting.
func _enter(next: State) -> void:
	if state != next:
		_set_state(next)


func _set_state(next: State) -> void:
	state = next
	state_frame = 0
	_queued_move = {}


## Move data is written facing right, so mirror it when facing left.
static func _mirrored(box: Dictionary, side: int) -> Rect2:
	var width: float = box["w"]
	var x: float = box["x"]
	if side < 0:
		x = -x - width
	return Rect2(x, float(box["y"]), width, float(box["h"]))


func _load_json(path: String) -> Variant:
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	assert(data != null, "Could not read " + path)
	return data


func _draw() -> void:
	if art != null:
		art.draw(self)
	else:
		_draw_boxes()


## Placeholder for characters without sprites.
func _draw_boxes() -> void:
	var box: Rect2 = get_hurtbox()
	box.position -= position
	if state == State.KNOCKDOWN or state == State.KO:
		box = Rect2(-body_height * 0.5, -LYING_HEIGHT, body_height, LYING_HEIGHT)
	var color: Color = body_color
	if state == State.HITSTUN and state_frame < 4:
		color = Color.WHITE
	elif is_invincible():
		color = body_color.lightened(0.35)
	draw_rect(box, color)
	draw_rect(Rect2(box.position.x, box.position.y + box.size.y * 0.38, box.size.x, 12.0), accent_color)
	# The eye shows which way the fighter is looking.
	var eye_x: float = facing * box.size.x * 0.25 - 6.0
	draw_rect(Rect2(eye_x, box.position.y + 14.0, 12.0, 12.0), accent_color)
	if state == State.BLOCK or state == State.BLOCKSTUN:
		var guard_x: float = facing * (body_width * 0.5 + 10.0) - 5.0
		draw_rect(Rect2(guard_x, box.position.y, 10.0, box.size.y), Color(0.75, 0.9, 1.0))
	for hitbox: Rect2 in get_hitboxes():
		draw_rect(Rect2(hitbox.position - position, hitbox.size), accent_color)
