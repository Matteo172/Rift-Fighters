class_name HitboxSystem
extends Node2D
## Keeps fighters apart with pushboxes, and draws every box in debug view (F1).

const HURTBOX_COLOR: Color = Color(0.2, 0.5, 1.0)
const HITBOX_COLOR: Color = Color(1.0, 0.15, 0.15)
const PUSHBOX_COLOR: Color = Color(0.2, 1.0, 0.3)

var debug_visible: bool = false
## Shared with CombatManager, for the debug view.
var projectiles: Array[Projectile] = []
var _fighters: Array[BaseFighter] = []


func setup(fighters: Array[BaseFighter]) -> void:
	_fighters = fighters


func toggle_debug() -> void:
	debug_visible = not debug_visible
	queue_redraw()


## Keeps fighters inside the walls and stops them from overlapping.
func resolve_push(left_wall: float, right_wall: float) -> void:
	var a: BaseFighter = _fighters[0]
	var b: BaseFighter = _fighters[1]
	_clamp_to_walls(a, left_wall, right_wall)
	_clamp_to_walls(b, left_wall, right_wall)
	if not a.get_pushbox().intersects(b.get_pushbox()):
		return
	# On an exact tie, P1's facing decides the side so the result is deterministic.
	var a_is_left: bool = a.position.x < b.position.x
	if a.position.x == b.position.x:
		a_is_left = a.facing > 0
	var left: BaseFighter = a if a_is_left else b
	var right: BaseFighter = b if a_is_left else a
	var gap: float = (left.body_width + right.body_width) * 0.5
	var overlap: float = gap - (right.position.x - left.position.x)
	left.position.x -= overlap * 0.5
	right.position.x += overlap * 0.5
	_clamp_to_walls(left, left_wall, right_wall)
	_clamp_to_walls(right, left_wall, right_wall)
	# A wall may have eaten half the push: the other fighter takes the rest.
	if right.position.x - left.position.x < gap:
		if left.position.x <= left_wall + left.body_width * 0.5:
			right.position.x = left.position.x + gap
		else:
			left.position.x = right.position.x - gap


func _clamp_to_walls(fighter: BaseFighter, left_wall: float, right_wall: float) -> void:
	var half: float = fighter.body_width * 0.5
	fighter.position.x = clampf(fighter.position.x, left_wall + half, right_wall - half)


func _draw() -> void:
	if not debug_visible:
		return
	for fighter: BaseFighter in _fighters:
		_draw_box(fighter.get_hurtbox(), HURTBOX_COLOR)
		# Drawn slightly smaller so it stays visible inside the hurtbox.
		_draw_box(fighter.get_pushbox().grow(-4.0), PUSHBOX_COLOR)
		for box: Rect2 in fighter.get_hitboxes():
			_draw_box(box, HITBOX_COLOR)
	for projectile: Projectile in projectiles:
		if projectile.get_body().has_area():
			_draw_box(projectile.get_body(), HURTBOX_COLOR)
		for box: Rect2 in projectile.get_boxes():
			_draw_box(box, HITBOX_COLOR)


func _draw_box(box: Rect2, color: Color) -> void:
	draw_rect(box, Color(color, 0.25))
	draw_rect(box, color, false, 2.0)
