extends Node2D
## Test arena: one screen wide, two fighters, no rounds or health yet.
## TODO(Phase 5): full-width stage, camera, HUD, pause menu and match rules.

const LEFT_WALL: float = 0.0
const RIGHT_WALL: float = 1280.0
const FLOOR_Y: float = 600.0
const DEVICE_SCREEN: String = "res://ui/device_assignment_screen.tscn"
const STARTS: Array[Vector2] = [Vector2(440.0, FLOOR_Y), Vector2(840.0, FLOOR_Y)]
## After a K.O. the arena resets itself. TODO(Phase 5): real rounds.
const KO_RESET_FRAMES: int = 120
## Meter kept between rounds, in percent.
const METER_CARRY: int = 50

## Set while a player has no device. The match is frozen until they rejoin.
var _rejoin: DeviceAssignment = null
var _ko_frames: int = 0

@onready var fighters: Array[BaseFighter] = [$Kaze as BaseFighter, $Rin as BaseFighter]
@onready var hitbox_system: HitboxSystem = $HitboxSystem
@onready var combat: CombatManager = $CombatManager
@onready var effects: HitEffects = $HitEffects
@onready var hud: CombatHud = $CombatHud
@onready var input_display: InputDisplay = $InputDisplay
@onready var disconnect_panel: ColorRect = $DisconnectPanel
@onready var disconnect_label: Label = $DisconnectPanel/Label


func _ready() -> void:
	fighters[0].setup(0, STARTS[0], 1)
	fighters[1].setup(1, STARTS[1], -1)
	hitbox_system.setup(fighters)
	combat.setup(fighters, hitbox_system, $Projectiles)
	combat.contact.connect(effects.add_contact)
	hud.setup(fighters, combat)
	InputManager.player_device_lost.connect(_on_player_device_lost)
	InputManager.prime()


func _physics_process(_delta: float) -> void:
	step()
	for player: int in InputManager.PLAYER_COUNT:
		if not is_paused() and InputManager.just_pressed(player, &"pause"):
			get_tree().change_scene_to_file(DEVICE_SCREEN)
			return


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
	combat.tick(LEFT_WALL, RIGHT_WALL)
	_draw_attacker_in_front()
	hitbox_system.queue_redraw()
	hud.refresh()
	# Fighter positions are local, so shaking the arena never affects gameplay.
	position = effects.refresh()
	_check_ko()


## Drawing order only. Fighters always update in player order.
func _draw_attacker_in_front() -> void:
	for i: int in 2:
		var other: BaseFighter = fighters[1 - i]
		if (fighters[i].state == BaseFighter.State.ATTACK
				and other.state != BaseFighter.State.ATTACK
				and fighters[i].get_index() < other.get_index()):
			move_child(fighters[i], other.get_index())


func _check_ko() -> void:
	if fighters[0].state != BaseFighter.State.KO and fighters[1].state != BaseFighter.State.KO:
		return
	_ko_frames += 1
	for fighter: BaseFighter in fighters:
		if fighter.state != BaseFighter.State.KO:
			fighter.show_pose("victory")
	if _ko_frames < KO_RESET_FRAMES:
		return
	_ko_frames = 0
	combat.reset()
	for i: int in 2:
		fighters[i].reset(STARTS[i], 1 if i == 0 else -1)
		fighters[i].meter = fighters[i].meter * METER_CARRY / 100


func _on_player_device_lost(_player: int) -> void:
	if not is_paused():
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
	if key.pressed and not key.echo and key.physical_keycode == KEY_F1:
		hitbox_system.toggle_debug()
	elif key.pressed and not key.echo and key.physical_keycode == KEY_F2:
		# Testing shortcut: fill both meters.
		for fighter: BaseFighter in fighters:
			fighter.gain_meter(BaseFighter.MAX_METER)
