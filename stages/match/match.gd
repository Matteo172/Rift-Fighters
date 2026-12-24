extends "res://stages/training_ground/training_ground.gd"
## A real match: wide stage, camera, rounds, timer and HUD.

const STAGE_WIDTH: float = 3200.0
const START_GAP: float = 200.0
## Fighters cannot get further apart than the zoomed out screen can show.
const MAX_DISTANCE: float = 1480.0
## Tells the two players apart when both pick the same fighter.
const MIRROR_TINT: Color = Color(1.0, 0.68, 0.62)

## Set when the match is over or someone leaves from the pause menu.
var next_scene: String = ""

## One for each player the CPU controls.
var cpus: Array[CpuController] = []

@onready var rules: MatchManager = $MatchManager
@onready var camera: CameraController = $Camera
@onready var backdrop: StageBackdrop = $Backdrop
@onready var pause_menu: PauseMenu = %PauseMenu


func _ready() -> void:
	right_wall = STAGE_WIDTH
	var middle: float = STAGE_WIDTH * 0.5
	starts = [Vector2(middle - START_GAP, FLOOR_Y), Vector2(middle + START_GAP, FLOOR_Y)]
	super()
	backdrop.setup(left_wall, right_wall, FLOOR_Y)
	camera.setup(left_wall, right_wall)
	for player: int in 2:
		if InputManager.is_cpu(player):
			cpus.append(CpuController.new(
				fighters[player], fighters[1 - player], combat, GameSession.cpu_seed + player,
				Settings.cpu_level))
	# A rematch should not start the same way.
	GameSession.cpu_seed += 2
	rules.round_reset.connect(_on_round_reset)
	rules.setup(fighters, combat)
	(hud as MatchHud).setup_match(rules)
	hud.refresh()


func _physics_process(delta: float) -> void:
	super(delta)
	if next_scene != "":
		get_tree().change_scene_to_file(next_scene)


## Loads the fighters picked on the character select screen.
func _create_fighters() -> Array[BaseFighter]:
	var result: Array[BaseFighter] = []
	for player: int in 2:
		var scene: PackedScene = load(GameSession.scene_path(GameSession.characters[player]))
		var fighter: BaseFighter = scene.instantiate()
		add_child(fighter)
		# Behind projectiles, effects and the hitbox view.
		move_child(fighter, $Projectiles.get_index())
		result.append(fighter)
	if GameSession.characters[0] == GameSession.characters[1]:
		result[1].modulate = MIRROR_TINT
	return result


## The CPU presses its buttons before input is read, like a person would.
func tick() -> void:
	for cpu: CpuController in cpus:
		cpu.tick(rules.phase == MatchManager.Phase.FIGHT)
	super()


func is_paused() -> bool:
	return super() or pause_menu.visible


func step() -> void:
	if _rejoin != null:
		super()
		if _rejoin == null:
			# The button used to rejoin must not also press a menu item.
			pause_menu.input.prime()
	elif pause_menu.visible:
		pause_menu.tick()
		next_scene = pause_menu.next_scene
		if pause_menu.wants_restart:
			pause_menu.wants_restart = false
			rules.start_match()
	else:
		super()
	# Keeps the round text and timer from showing through the menu.
	hud.visible = not pause_menu.visible


func _on_pause_pressed() -> void:
	if rules.phase != MatchManager.Phase.MATCH_END:
		pause_menu.open(fighters)
		hud.hide()


func _exit_tree() -> void:
	InputManager.locked = false
	for cpu: CpuController in cpus:
		InputManager.clear_scripted(cpu.player)


## The stage walls, or an invisible limit that keeps both fighters on screen.
func _current_walls() -> Vector2:
	var middle: float = (fighters[0].position.x + fighters[1].position.x) * 0.5
	var reach: float = MAX_DISTANCE * 0.5 + fighters[0].body_width * 0.5
	return Vector2(maxf(left_wall, middle - reach), minf(right_wall, middle + reach))


func _after_combat() -> void:
	rules.tick()
	camera.follow(fighters)
	backdrop.refresh(camera.position.x)
	if rules.is_finished() and next_scene == "":
		GameSession.save_result(rules)
		next_scene = GameSession.RESULTS


func _apply_shake(offset: Vector2) -> void:
	camera.offset = offset


func _on_round_reset(meter_percent: int) -> void:
	reset_fighters(meter_percent)
	camera.follow(fighters, true)
	backdrop.refresh(camera.position.x)


## Only for practice.
func _on_fill_meters() -> void:
	pass
