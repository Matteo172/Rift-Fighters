extends "res://stages/training_ground/training_ground.gd"
## A real match: wide stage, camera, rounds, timer and HUD.

const STAGE_WIDTH: float = 3200.0
const START_GAP: float = 200.0
## Fighters cannot get further apart than the zoomed out screen can show.
const MAX_DISTANCE: float = 1480.0

@onready var rules: MatchManager = $MatchManager
@onready var camera: CameraController = $Camera
@onready var backdrop: StageBackdrop = $Backdrop


func _ready() -> void:
	right_wall = STAGE_WIDTH
	var middle: float = STAGE_WIDTH * 0.5
	starts = [Vector2(middle - START_GAP, FLOOR_Y), Vector2(middle + START_GAP, FLOOR_Y)]
	super()
	backdrop.setup(left_wall, right_wall, FLOOR_Y)
	camera.setup(left_wall, right_wall)
	rules.round_reset.connect(_on_round_reset)
	rules.setup(fighters, combat)
	(hud as MatchHud).setup_match(rules)
	hud.refresh()


func _exit_tree() -> void:
	InputManager.locked = false


## The stage walls, or an invisible limit that keeps both fighters on screen.
func _current_walls() -> Vector2:
	var middle: float = (fighters[0].position.x + fighters[1].position.x) * 0.5
	var reach: float = MAX_DISTANCE * 0.5 + fighters[0].body_width * 0.5
	return Vector2(maxf(left_wall, middle - reach), minf(right_wall, middle + reach))


func _after_combat() -> void:
	rules.tick()
	camera.follow(fighters)
	backdrop.refresh(camera.position.x)


func _apply_shake(offset: Vector2) -> void:
	camera.offset = offset


func _on_round_reset(meter_percent: int) -> void:
	reset_fighters(meter_percent)
	camera.follow(fighters, true)
	backdrop.refresh(camera.position.x)


## Only for practice.
func _on_fill_meters() -> void:
	pass
