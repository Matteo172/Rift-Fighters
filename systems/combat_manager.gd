class_name CombatManager
extends Node
## Decides what happens when attacks connect: blocks, damage, combos, meter, hit-stop.

## For effects only (sparks, shake, sound). Gameplay does not depend on it.
signal contact(point: Vector2, move: Dictionary, blocked: bool)

const CHIP_PERCENT: int = 10
const METER_WHEN_HIT: int = 12
const METER_WHEN_BLOCKING: int = 8
## Attacks this close make a fighter who holds back stand and guard.
const GUARD_RANGE: float = 260.0
const SHOT_GUARD_RANGE: float = 170.0
## Damage scaling: hits after the 3rd lose 10% each, down to 30%.
const FULL_DAMAGE_HITS: int = 3
const SCALING_STEP: int = 10
const MIN_SCALING: int = 30
## Hitstun decay: hits after the 3rd stun for 2 frames less each.
const STUN_DECAY: int = 2
const MIN_STUN: int = 4
## Hits on an airborne fighter lift them by this much, minus 1 per combo hit.
const JUGGLE_LIFT: float = 6.0
## Both fighters freeze this long when an awakening or a third skill starts.
const ULTIMATE_FREEZE: int = 36

## Frames left before the fighters move again.
var freeze: int = 0
## Fighter whose awakening or third skill is being introduced, or null.
var ultimate_user: BaseFighter = null
var projectiles: Array[Projectile] = []
## Turned off once a round is decided, so nothing can change the result.
var hits_enabled: bool = true

var _fighters: Array[BaseFighter] = []
var _hitboxes: HitboxSystem = null
var _projectile_layer: Node2D = null


func setup(fighters: Array[BaseFighter], hitboxes: HitboxSystem, layer: Node2D) -> void:
	_fighters = fighters
	_hitboxes = hitboxes
	_hitboxes.projectiles = projectiles
	_projectile_layer = layer
	for fighter: BaseFighter in fighters:
		fighter.ultimate_started.connect(_on_ultimate_started)
		fighter.projectile_fired.connect(_on_projectile_fired)
		fighter.helper_spawned.connect(_add_projectile)


func reset() -> void:
	freeze = 0
	ultimate_user = null
	hits_enabled = true
	clear_projectiles()


func clear_projectiles() -> void:
	for projectile: Projectile in projectiles.duplicate():
		_remove_projectile(projectile)


## One frame of combat. Input must already be sampled.
func tick(left_wall: float, right_wall: float) -> void:
	if freeze > 0:
		freeze -= 1
		for fighter: BaseFighter in _fighters:
			fighter.tick_frozen()
		if freeze == 0:
			ultimate_user = null
		return
	for i: int in 2:
		_fighters[i].threatened = _is_threatened(_fighters[i], _fighters[1 - i])
	_fighters[0].tick(_fighters[1])
	_fighters[1].tick(_fighters[0])
	_hitboxes.resolve_push(left_wall, right_wall)
	_tick_projectiles(left_wall, right_wall)
	_resolve_hits(left_wall, right_wall)


func _is_threatened(fighter: BaseFighter, foe: BaseFighter) -> bool:
	if foe.state == BaseFighter.State.ATTACK and absf(foe.position.x - fighter.position.x) <= GUARD_RANGE:
		var move: Dictionary = foe.current_move
		if (not move["hitboxes"].is_empty() and move["guard"] != "throw"
				and foe.state_frame < int(move["startup"]) + int(move["active"])):
			return true
	for projectile: Projectile in projectiles:
		if (projectile.target == fighter and not projectile.get_boxes().is_empty()
				and absf(projectile.position.x - fighter.position.x) <= SHOT_GUARD_RANGE):
			return true
	return false


static func scaled_damage(base: int, percent: int, combo_hit: int) -> int:
	var scaling: int = maxi(
		MIN_SCALING, 100 - maxi(0, combo_hit - FULL_DAMAGE_HITS) * SCALING_STEP)
	return base * percent * scaling / 10000


## Finds both contacts before applying either, so same-frame attacks trade.
func _resolve_hits(left_wall: float, right_wall: float) -> void:
	if not hits_enabled:
		return
	var hits: Array[Dictionary] = []
	for i: int in 2:
		var attacker: BaseFighter = _fighters[i]
		var defender: BaseFighter = _fighters[1 - i]
		var overlap: Rect2 = _find_contact(attacker, defender)
		if overlap.has_area():
			hits.append({
				"attacker": attacker, "defender": defender, "move": attacker.current_move,
				"facing": attacker.facing, "percent": attacker.move_percent,
				"point": overlap.get_center(),
				"blocked": defender.can_block(attacker.current_move["guard"]),
			})
	_add_projectile_hits(hits)
	for hit: Dictionary in hits:
		# A shot only allows cancels while its own move is still going. A decoy never does.
		if hit.get("is_shot", true) and hit["attacker"].current_move == hit["move"]:
			hit["attacker"].has_hit = true
			hit["attacker"].has_landed = not hit["blocked"] and not hit["defender"].absorbs(hit["move"])
	# Two throws at once cancel out.
	if hits.size() == 2 and hits[0]["move"]["guard"] == "throw" and hits[1]["move"]["guard"] == "throw":
		return
	for hit: Dictionary in hits:
		_apply(hit, left_wall, right_wall)


func _find_contact(attacker: BaseFighter, defender: BaseFighter) -> Rect2:
	if attacker.has_hit or defender.is_invincible():
		return Rect2()
	var boxes: Array[Rect2] = attacker.get_hitboxes()
	if boxes.is_empty():
		return Rect2()
	if attacker.current_move["guard"] == "throw" and not defender.can_be_thrown():
		return Rect2()
	for box: Rect2 in boxes:
		if box.intersects(defender.get_hurtbox()):
			return box.intersection(defender.get_hurtbox())
	return Rect2()


func _apply(hit: Dictionary, left_wall: float, right_wall: float) -> void:
	var attacker: BaseFighter = hit["attacker"]
	var defender: BaseFighter = hit["defender"]
	var move: Dictionary = hit["move"]
	var blocked: bool = hit["blocked"]
	var base: int = int(move["damage"])
	if not blocked and defender.absorbs(move):
		defender.absorb(base * hit["percent"] / 100)
		attacker.gain_meter(int(move["meter_gain"]))
		freeze = maxi(freeze, int(move["hitstop"]))
		contact.emit(hit["point"], move, true)
		return
	if blocked:
		var chips: bool = move["input"] in ["skill_1", "skill_2", "skill_3"]
		var chip: int = base * CHIP_PERCENT / 100 if chips else 0
		defender.gain_meter(METER_WHEN_BLOCKING)
		if chip >= defender.health:
			defender.take_hit(chip, MIN_STUN, 0.0)
		else:
			defender.take_block(move, chip)
	else:
		defender.combo_hits += 1
		var extra_hits: int = maxi(0, defender.combo_hits - FULL_DAMAGE_HITS)
		var stun: int = maxi(MIN_STUN, int(move["hitstun"]) - extra_hits * STUN_DECAY)
		var launch: float = float(move["launch"])
		if defender.airborne:
			launch = maxf(0.0, maxf(launch, JUGGLE_LIFT) - defender.combo_hits)
		defender.take_hit(
			scaled_damage(base, hit["percent"], defender.combo_hits), stun, launch)
		attacker.gain_meter(int(move["meter_gain"]))
		defender.gain_meter(METER_WHEN_HIT)
	var distance: float = float(move["pushback"]) * hit["facing"]
	if hit.get("remote", false):
		defender.push(distance)
	else:
		_push_apart(attacker, defender, distance, left_wall, right_wall)
	freeze = maxi(freeze, int(move["hitstop"]))
	contact.emit(hit["point"], move, blocked)


## A defender against the wall cannot slide, so the attacker slides back instead.
func _push_apart(attacker: BaseFighter, defender: BaseFighter, distance: float,
		left_wall: float, right_wall: float) -> void:
	var half: float = defender.body_width * 0.5
	var at_wall: bool = (
		(distance > 0.0 and defender.position.x >= right_wall - half)
		or (distance < 0.0 and defender.position.x <= left_wall + half)
	)
	if not at_wall:
		defender.push(distance)
	elif not attacker.airborne:
		attacker.push(-distance)


func _tick_projectiles(left_wall: float, right_wall: float) -> void:
	var shots: Array[Projectile] = []
	for projectile: Projectile in projectiles.duplicate():
		projectile.tick()
		if projectile.is_expired(left_wall, right_wall) or _is_struck(projectile):
			_remove_projectile(projectile)
		elif projectile.is_shot:
			shots.append(projectile)
	# Shots from opposite sides destroy each other.
	for a: Projectile in shots:
		for b: Projectile in shots:
			if (a.shooter.player < b.shooter.player and not a.removed and not b.removed
					and a.get_box().intersects(b.get_box())):
				_remove_projectile(a)
				_remove_projectile(b)


func _is_struck(projectile: Projectile) -> bool:
	var body: Rect2 = projectile.get_body()
	if not body.has_area():
		return false
	for box: Rect2 in projectile.target.get_hitboxes():
		if box.intersects(body):
			return true
	return false


func _add_projectile_hits(hits: Array[Dictionary]) -> void:
	for projectile: Projectile in projectiles.duplicate():
		var defender: BaseFighter = projectile.target
		if defender.is_invincible():
			continue
		for box: Rect2 in projectile.get_boxes():
			if not box.intersects(defender.get_hurtbox()):
				continue
			hits.append({
				"attacker": projectile.shooter, "defender": defender, "move": projectile.move,
				"facing": projectile.direction, "percent": projectile.percent,
				"point": box.intersection(defender.get_hurtbox()).get_center(),
				"blocked": defender.can_block(projectile.move["guard"]),
				"remote": true, "is_shot": projectile.is_shot,
			})
			if projectile.stays:
				projectile.on_hit()
			else:
				_remove_projectile(projectile)
			break


func _remove_projectile(projectile: Projectile) -> void:
	projectiles.erase(projectile)
	projectile.removed = true
	if projectile.is_shot:
		projectile.shooter.projectile_active = projectiles.any(func(other: Projectile) -> bool:
			return other.is_shot and other.shooter == projectile.shooter)
	projectile.queue_free()


func _on_projectile_fired(fighter: BaseFighter, move: Dictionary, percent: int) -> void:
	var projectile: Projectile = Projectile.new()
	projectile.setup(fighter, move, percent)
	fighter.projectile_active = true
	_add_projectile(projectile)


func _add_projectile(projectile: Projectile) -> void:
	projectile.target = _fighters[1 - projectile.shooter.player]
	projectile.modulate = projectile.shooter.modulate
	projectiles.append(projectile)
	_projectile_layer.add_child(projectile)


func _on_ultimate_started(fighter: BaseFighter) -> void:
	freeze = ULTIMATE_FREEZE
	ultimate_user = fighter
