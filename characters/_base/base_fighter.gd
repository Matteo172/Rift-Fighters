class_name BaseFighter
extends Node2D
## Shared fighter logic. Stats and moves come from the character's JSON files.
## The origin is between the feet. All timing is in frames at 60 FPS.

## Sent when an awakening or a third skill starts, so the match can freeze for a moment.
signal ultimate_started(fighter: BaseFighter)
## Sent on the frame a projectile leaves the fighter.
signal projectile_fired(fighter: BaseFighter, move: Dictionary, percent: int)
## Sent when a character script adds something of its own, such as a decoy.
signal helper_spawned(helper: Projectile)

enum State {
	IDLE, WALK, CROUCH, JUMP, DASH, ATTACK, BLOCK,
	HITSTUN, BLOCKSTUN, KNOCKDOWN, GETUP, KO,
}

## The bar has three parts. A normal skill costs one. Awakening needs all three.
const METER_PARTS: int = 3
const METER_PART: int = 100
const MAX_METER: int = METER_PARTS * METER_PART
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
const ATTACK_INPUTS: Array[String] = ["awaken", "skill_3", "skill_2", "skill_1", "kick", "punch"]
## Moves that share a button with another one. The third skill replaces awakening.
const BUTTON_OF: Dictionary = {"skill_3": &"awaken"}
## How long the bar blinks after a skill was pressed without enough of it. Visual only.
const DENIED_FRAMES: int = 24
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
## Damage percent of the current move.
var move_percent: int = 100
## True once the current attack has connected, so each attack hits only once.
var has_hit: bool = false
## True if that contact was a real hit, not a block. Some moves then continue on their own.
var has_landed: bool = false
## Which shot of a volley is leaving now. The first is 0.
var shot_index: int = 0
## Only one projectile per fighter may be out. Set by CombatManager.
var projectile_active: bool = false
## Frames left of the awakening. 0 when not awakened.
var awakened_frames: int = 0
## The third skill works once per awakening.
var skill_3_used: bool = false
## True while an attack is close enough to guard. Set by CombatManager.
var threatened: bool = false
var denied_frames: int = 0
## Raised while awakened.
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
	if is_awakened():
		_end_awakening()
	_set_state(State.IDLE)
	pose = ""
	show_pose("intro")


## Advances one logic frame.
func tick(opponent: BaseFighter) -> void:
	state_frame += 1
	denied_frames = maxi(0, denied_frames - 1)
	_tick_awakening()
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
## Throws and third skills go through armor.
func absorbs(move: Dictionary) -> bool:
	return is_armored() and move["guard"] != "throw" and move["input"] != "skill_3"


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


## The bar does not fill while awakened, because then it shows the time left.
func gain_meter(amount: int) -> void:
	if not is_awakened():
		meter = clampi(meter + amount, 0, MAX_METER)


## Holding away from the opponent guards. There is no block button.
func is_holding_back() -> bool:
	return InputManager.horizontal(player) == -facing


func can_block(guard: String) -> bool:
	var ready: bool = state in ACTIONABLE and is_holding_back()
	if not ready and state != State.BLOCKSTUN:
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
			# Only the start of a dodge is safe.
			return state_frame < int(stats["dash_invincible" if is_dashing_forward() else "backdash_invincible"])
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
	_check_denied()
	if _wants_throw() and _take_throw_press():
		_begin(find_move("throw"))
		return
	var move: Dictionary = _choose_move(ATTACK_INPUTS)
	if not move.is_empty():
		_begin(move)
	elif _try_dash(direction):
		pass
	elif InputManager.is_pressed(player, &"up"):
		airborne = true
		crouching = false
		air_jumps_left = int(stats.get("air_jumps", 0))
		air_dash_left = stats.has("air_dash_frames")
		_air_dash_frames = 0
		velocity = Vector2(direction * _speed("air_speed"), -float(stats["jump_height"]))
		_set_state(State.JUMP)
	elif threatened and is_holding_back():
		# Stands its ground instead of walking away.
		_enter(State.BLOCK)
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
	elif air_dash_left and InputManager.take_press(player, &"dodge"):
		air_dash_left = false
		_air_dash_frames = int(stats["air_dash_frames"])
		velocity = Vector2((direction if direction != 0 else facing) * _speed("air_dash_speed"), 0.0)
	elif air_jumps_left > 0 and InputManager.just_pressed(player, &"up"):
		air_jumps_left -= 1
		velocity = Vector2(direction * _speed("air_speed"), -float(stats["air_jump_height"]))
	elif stats.has("glide_speed") and InputManager.is_pressed(player, &"up"):
		velocity.y = minf(velocity.y, float(stats["glide_speed"]))


func _attack_control() -> void:
	# Punch and kick are rarely pressed on the same frame, so allow a late second one.
	var is_early: bool = state_frame <= THROW_LENIENCY and current_move["state"] == "standing"
	if is_early and current_move["input"] in ["punch", "kick"] and _wants_throw():
		_take_throw_press()
		_begin(find_move("throw"))
	else:
		_queue_cancel()
		if not _queued_move.is_empty():
			_begin(_queued_move)
		elif has_landed and current_move.has("follow_up"):
			_begin(_find_move_by_id(current_move["follow_up"]))
	if current_move.has("advance"):
		var advance: Dictionary = current_move["advance"]
		if state_frame >= int(advance["from"]) and state_frame <= int(advance["to"]):
			velocity.x = facing * float(advance["speed"]) * speed_percent / 100.0
	if current_move.has("projectile"):
		_fire(current_move["projectile"])


## A volley sends several shots, `every` frames apart.
func _fire(data: Dictionary) -> void:
	var since: int = state_frame - int(data["frame"])
	var every: int = int(data.get("every", 1))
	if since < 0 or since % every != 0 or since / every >= int(data.get("volley", 1)):
		return
	shot_index = since / every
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
	if not airborne and _queued_move.is_empty():
		crouching = current_move["state"] == "crouching"


## Takes the best pressed attack from the buffer, or returns {} if there is none.
func _choose_move(allowed: Array[String], chain: String = "") -> Dictionary:
	for input: String in ATTACK_INPUTS:
		if input not in allowed or not can_use(input):
			continue
		var move: Dictionary = find_move(input)
		if input == "punch" and chain != "":
			move = _find_move_by_id(chain)
		if move.has("projectile") and projectile_active:
			continue
		if not move.is_empty() and InputManager.take_press(player, BUTTON_OF.get(input, StringName(input))):
			return move
	return {}


func can_use(input: String) -> bool:
	match input:
		"awaken": return not is_awakened() and meter >= MAX_METER
		"skill_3": return is_awakened() and not skill_3_used
		"skill_1", "skill_2": return meter >= skill_cost(input)
	return true


## Meter needed for a skill. Skills are free while awakened.
func skill_cost(_input: String) -> int:
	return 0 if is_awakened() else METER_PART


func is_awakened() -> bool:
	return awakened_frames > 0


## The move a button would give now. While awakened, upgraded versions come first.
func find_move(input: String) -> Dictionary:
	var stances: Array[String] = ["standing"]
	if airborne:
		stances = ["jumping"]
	elif crouching:
		stances = ["crouching", "standing"]
	var normal: Dictionary = {}
	for stance: String in stances:
		for move: Dictionary in moves:
			if move["input"] != input or move["state"] != stance:
				continue
			if move.get("awakened", false):
				if is_awakened():
					return move
			elif normal.is_empty():
				normal = move
	return normal


func _find_move_by_id(id: String) -> Dictionary:
	for move: Dictionary in moves:
		if move["id"] == id:
			return move
	return {}


func _begin(move: Dictionary) -> void:
	if move.is_empty():
		return
	move_percent = damage_percent
	current_move = move
	has_hit = false
	has_landed = false
	armor_used = false
	crouching = move["state"] == "crouching"
	_set_state(State.ATTACK)
	match move["input"]:
		"skill_1", "skill_2":
			if not is_awakened():
				meter -= skill_cost(move["input"])
		"skill_3":
			skill_3_used = true
			ultimate_started.emit(self)
		"awaken":
			_start_awakening()
			ultimate_started.emit(self)


# --- Awakening ---

func _start_awakening() -> void:
	var data: Dictionary = stats["awakening"]
	awakened_frames = int(data["frames"])
	speed_percent = int(data["speed_percent"])
	damage_percent = int(data["damage_percent"])
	skill_3_used = false


## The bar shows the time left and is empty at the end. Freezes do not use up time.
func _tick_awakening() -> void:
	if not is_awakened():
		return
	awakened_frames -= 1
	meter = MAX_METER * awakened_frames / int(stats["awakening"]["frames"])
	if awakened_frames == 0:
		_end_awakening()


func _end_awakening() -> void:
	awakened_frames = 0
	speed_percent = 100
	damage_percent = 100
	meter = 0


## Makes the bar blink when a skill is pressed without enough meter.
func _check_denied() -> void:
	for input: String in ["skill_1", "skill_2"]:
		if InputManager.just_pressed(player, StringName(input)) and meter < skill_cost(input):
			denied_frames = DENIED_FRAMES
	if (InputManager.just_pressed(player, &"awaken")
			and not can_use("skill_3" if is_awakened() else "awaken")):
		denied_frames = DENIED_FRAMES


func _speed(stat: String) -> float:
	return float(stats[stat]) * speed_percent / 100.0


## Hooks for a character's own script.
## True when its second skill sets something up that is worth doing now. The CPU asks
## this, and passes where it last saw the opponent.
func wants_setup(_foe_x: float) -> bool:
	return false


## Runs every frame, for passives and awakening extras.
func _tick_unique() -> void:
	pass


## Throw input: forward + punch + kick.
func _wants_throw() -> bool:
	return (
		InputManager.is_pressed(player, &"punch") and InputManager.is_pressed(player, &"kick")
		and InputManager.buffers[player].direction() == InputBuffer.FORWARD
	)


func _take_throw_press() -> bool:
	var punch: bool = InputManager.take_press(player, &"punch")
	var kick: bool = InputManager.take_press(player, &"kick")
	return punch or kick


func _try_dash(direction: int) -> bool:
	var tap: StringName = InputManager.buffers[player].double_tap()
	if InputManager.take_press(player, &"dodge"):
		# Neutral steps away from the opponent.
		_dash_direction = direction if direction != 0 else -facing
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
	if is_awakened():
		_draw_aura()
	if art != null:
		art.draw(self)
	else:
		_draw_boxes()


## A glow in the fighter's color that flickers faster in the last two seconds.
func _draw_aura() -> void:
	var pulse: int = 4 if awakened_frames < 120 else 9
	var wide: bool = awakened_frames / pulse % 2 == 0
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.16))
	draw_circle(Vector2.ZERO, 74.0 if wide else 64.0, Color(accent_color, 0.4))
	draw_set_transform(Vector2.ZERO)
	# Sparks rise around the fighter.
	for i: int in 7:
		var height: float = fposmod(awakened_frames * -2.6 + i * 37.0, 170.0)
		var x: float = sin(i * 2.4 + height * 0.03) * 52.0
		draw_circle(Vector2(x, -height), 4.0 * (1.0 - height / 190.0) + 1.0, Color(accent_color, 0.85))
	if art != null:
		var glow: Color = Color(accent_color.r * 3.0, accent_color.g * 3.0, accent_color.b * 3.0, 0.5)
		art.draw_glow(self, glow, 8.0 if wide else 4.0)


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
