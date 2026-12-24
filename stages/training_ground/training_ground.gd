extends Node2D
## Practice arena: one screen wide, no rounds or timer. Also the base for real
## matches (stages/match/match.gd), and used by the tests.

const FLOOR_Y: float = 600.0
const PAUSE_EXIT: String = "res://ui/mode_select.tscn"
## After a K.O. the practice arena resets itself.
const KO_RESET_FRAMES: int = 120
const KO_METER_CARRY: int = 50

var left_wall: float = 0.0
var right_wall: float = 1280.0
var starts: Array[Vector2] = [Vector2(440.0, FLOOR_Y), Vector2(840.0, FLOOR_Y)]

## Set while a player has no device. The match is frozen until they rejoin.
var _rejoin: DeviceAssignment = null
var _ko_frames: int = 0

var fighters: Array[BaseFighter] = []
## Set before adding the arena to use other fighters than the ones in the scene.
var fighter_ids: Array[String] = []

@onready var hitbox_system: HitboxSystem = $HitboxSystem
@onready var combat: CombatManager = $CombatManager
@onready var effects: HitEffects = $HitEffects
@onready var hud: CombatHud = %CombatHud
@onready var input_display: InputDisplay = %InputDisplay
@onready var disconnect_panel: ColorRect = %DisconnectPanel
@onready var disconnect_label: Label = %DisconnectLabel


func _ready() -> void:
	fighters = _create_fighters()
	fighters[0].setup(0, starts[0], 1)
	fighters[1].setup(1, starts[1], -1)
	hitbox_system.setup(fighters)
	combat.setup(fighters, hitbox_system, $Projectiles)
	combat.contact.connect(effects.add_contact)
	hud.setup(fighters, combat)
	InputManager.player_device_lost.connect(_on_player_device_lost)
	InputManager.prime()


func _physics_process(_delta: float) -> void:
	step()
	for player: int in InputManager.PLAYER_COUNT:
		if not is_paused() and InputManager.raw_just_pressed(player, &"pause"):
			_on_pause_pressed()
			return


func _create_fighters() -> Array[BaseFighter]:
	if fighter_ids.is_empty():
		return [$Riko as BaseFighter, $Tavi as BaseFighter]
	$Riko.free()
	$Tavi.free()
	return _load_fighters(fighter_ids)


func _load_fighters(ids: Array[String]) -> Array[BaseFighter]:
	var result: Array[BaseFighter] = []
	for player: int in 2:
		var scene: PackedScene = load(GameSession.scene_path(ids[player]))
		var fighter: BaseFighter = scene.instantiate()
		add_child(fighter)
		# Behind projectiles, effects and the hitbox view.
		move_child(fighter, $Projectiles.get_index())
		result.append(fighter)
	return result


func _on_pause_pressed() -> void:
	get_tree().change_scene_to_file(PAUSE_EXIT)


func is_paused() -> bool:
	return _rejoin != null


## Runs one logic frame, or waits for a device if a controller was lost.
func step() -> void:
	if not is_paused():
		tick()
	elif _rejoin.rejoin():
		_rejoin = null
		disconnect_panel.hide()
		# The button used to rejoin must not also attack.
		InputManager.prime()
	else:
		_update_disconnect_text()


## One logic frame, always in the same order so results are deterministic.
func tick() -> void:
	var facings: Array[int] = [fighters[0].facing, fighters[1].facing]
	InputManager.sample(facings)
	input_display.refresh()
	var walls: Vector2 = _current_walls()
	combat.tick(walls.x, walls.y)
	_after_combat()
	_draw_attacker_in_front()
	hitbox_system.queue_redraw()
	hud.refresh()
	_apply_shake(effects.refresh())


func reset_fighters(meter_percent: int) -> void:
	combat.reset()
	for i: int in 2:
		fighters[i].reset(starts[i], 1 if i == 0 else -1)
		fighters[i].meter = fighters[i].meter * meter_percent / 100


## Left and right limits for this frame.
func _current_walls() -> Vector2:
	return Vector2(left_wall, right_wall)


## Fighter positions are local, so shaking the arena never affects gameplay.
func _apply_shake(offset: Vector2) -> void:
	position = offset


func _after_combat() -> void:
	if fighters[0].state != BaseFighter.State.KO and fighters[1].state != BaseFighter.State.KO:
		return
	_ko_frames += 1
	for fighter: BaseFighter in fighters:
		if fighter.state != BaseFighter.State.KO:
			fighter.show_pose("victory")
	if _ko_frames >= KO_RESET_FRAMES:
		_ko_frames = 0
		reset_fighters(KO_METER_CARRY)


## Drawing order only. Fighters always update in player order.
func _draw_attacker_in_front() -> void:
	for i: int in 2:
		var other: BaseFighter = fighters[1 - i]
		if (fighters[i].state == BaseFighter.State.ATTACK
				and other.state != BaseFighter.State.ATTACK
				and fighters[i].get_index() < other.get_index()):
			move_child(fighters[i], other.get_index())


func _on_player_device_lost(_player: int) -> void:
	if _rejoin == null:
		_rejoin = DeviceAssignment.new()
	disconnect_panel.show()
	_update_disconnect_text()


func _update_disconnect_text() -> void:
	var player: int = InputManager.player_device.find(InputManager.NO_DEVICE)
	disconnect_label.text = (
		"PLAYER %d DISCONNECTED\n\nReconnect and press a button,\nor press a button on a free device"
		% (player + 1)
	)


func _unhandled_key_input(event: InputEvent) -> void:
	var key: InputEventKey = event as InputEventKey
	if not key.pressed or key.echo:
		return
	if key.physical_keycode == KEY_F1:
		hitbox_system.toggle_debug()
	elif key.physical_keycode == KEY_F2:
		_on_fill_meters()


## Practice shortcut: fill both meters.
func _on_fill_meters() -> void:
	for fighter: BaseFighter in fighters:
		fighter.gain_meter(BaseFighter.MAX_METER)
