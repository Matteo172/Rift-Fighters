extends Node
## Menu, remapping and settings checks. Run with:
## godot --headless --path . res://tests/menu_test.tscn
## Uses real key events, and its own save files so yours are never touched.

const CONTROLS_FILE: String = "user://test_controls.cfg"
const SETTINGS_FILE: String = "user://test_settings.cfg"
const PAD: int = 0

var _failures: int = 0
var _screen: Node = null


func _ready() -> void:
	Settings.save_path = SETTINGS_FILE
	_test_navigation()
	_test_character_select()
	_test_mirror_match()
	_test_cpu_mode()
	_test_pause()
	_test_pause_disconnect()
	_test_rebind()
	_test_bindings_file()
	_test_controls_screen()
	_test_options()
	_close()
	await _test_full_flow()
	InputManager.reset()
	for path: String in [CONTROLS_FILE, SETTINGS_FILE]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	print("RESULT: %s (%d failed)" % ["PASS" if _failures == 0 else "FAIL", _failures])
	get_tree().quit(mini(_failures, 1))


func _check(label: String, ok: bool) -> void:
	print(("ok    " if ok else "FAIL  ") + label)
	if not ok:
		_failures += 1


func _close() -> void:
	if _screen != null:
		_screen.free()
		_screen = null


func _open(path: String) -> Node:
	_close()
	_screen = (load(path) as PackedScene).instantiate()
	add_child(_screen)
	_screen.set_physics_process(false)
	return _screen


func _send(event: InputEvent) -> void:
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _key(code: Key, pressed: bool) -> void:
	var event: InputEventKey = InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = pressed
	_send(event)


func _pad(button: JoyButton, pressed: bool) -> void:
	var event: InputEventJoypadButton = InputEventJoypadButton.new()
	event.device = PAD
	event.button_index = button
	event.pressed = pressed
	_send(event)


func _advance() -> void:
	if _screen.has_method("step"):
		_screen.step()
	else:
		_screen.tick()


func _tap(code: Key) -> void:
	_key(code, true)
	_advance()
	_key(code, false)
	_advance()


func _tap_pad(button: JoyButton) -> void:
	_pad(button, true)
	_advance()
	_pad(button, false)
	_advance()


func _test_navigation() -> void:
	InputManager.reset()
	var title: MenuScreen = _open(GameSession.TITLE)
	_tap(KEY_S)
	_tap(KEY_DOWN)
	_check("both keyboard sides move the cursor", title.selected == 2)
	_tap(KEY_S)
	_check("the cursor wraps around", title.selected == 0)
	_tap(KEY_SPACE)
	_check("play opens the device screen", title.next_scene == GameSession.DEVICES)
	_key(KEY_J, true)
	title = _open(GameSession.TITLE)
	title.tick()
	_check("a key held from the last screen does nothing", title.next_scene == "")
	_key(KEY_J, false)
	Input.joy_connection_changed.emit(PAD, true)
	_tap_pad(JOY_BUTTON_DPAD_DOWN)
	_tap_pad(JOY_BUTTON_A)
	_check("a controller works in menus", title.next_scene == GameSession.OPTIONS)
	Input.joy_connection_changed.emit(PAD, false)
	title = _open(GameSession.TITLE)
	_key(KEY_S, true)
	for i: int in MenuInput.REPEAT_DELAY - 1:
		title.tick()
	_check("holding does not repeat at once", title.selected == 1)
	title.tick()
	_check("then it repeats", title.selected == 2)
	_key(KEY_S, false)
	var modes: MenuScreen = _open(GameSession.MODE_SELECT)
	_tap(KEY_S)
	_tap(KEY_S)
	_check("modes that are not ready are skipped", modes.items[modes.selected]["id"] == "options")
	_tap(KEY_ESCAPE)
	_check("back returns to the devices", modes.next_scene == GameSession.DEVICES)
	var devices: MenuScreen = _open(GameSession.DEVICES)
	_tap(KEY_ESCAPE)
	_check("back leaves the device screen", devices.next_scene == GameSession.TITLE)


func _test_character_select() -> void:
	InputManager.reset()
	GameSession.characters = ["riko", "tavi"]
	var select: MenuScreen = _open(GameSession.CHARACTER_SELECT)
	_check("the roster comes from the file", select.roster == ["riko", "tavi", "bram", "vesper"])
	_tap(KEY_D)
	_check("each player has their own cursor", select.cursors == [1, 1])
	_tap(KEY_RIGHT)
	_check("the other side moves P2", select.cursors == [1, 2])
	_tap(KEY_J)
	_tap(KEY_D)
	_check("a locked fighter cannot change", select.locked == [true, false] and select.cursors[0] == 1)
	_tap(KEY_K)
	_check("back unlocks first", not select.locked[0] and select.next_scene == "")
	_tap(KEY_J)
	_tap(KEY_ENTER)
	for i: int in 60:
		select.tick()
	_check("both ready starts the match", select.next_scene == GameSession.MATCH
		and GameSession.characters == ["tavi", "bram"])
	select = _open(GameSession.CHARACTER_SELECT)
	InputManager.player_device[1] = InputManager.NO_DEVICE
	select.tick()
	_check("losing a controller goes back to the devices", select.next_scene == GameSession.DEVICES)


func _test_mirror_match() -> void:
	InputManager.reset()
	GameSession.characters = ["tavi", "tavi"]
	var arena: Node = _open(GameSession.MATCH)
	var a: BaseFighter = arena.fighters[0]
	var b: BaseFighter = arena.fighters[1]
	_check("both can pick the same fighter", a.stats["id"] == "tavi" and b.stats["id"] == "tavi")
	_check("the second one has another color", a.modulate != b.modulate)
	arena.rules.wins.assign([0, 2])
	arena.rules._enter(MatchManager.Phase.MATCH_END)
	_check("the winner is named by player", arena.rules.announcement() == "PLAYER 2 WINS!")
	GameSession.characters = ["riko", "tavi"]


func _test_cpu_mode() -> void:
	InputManager.reset()
	InputManager.player_device = [InputManager.KEYBOARD_2, InputManager.NO_DEVICE]
	var modes: MenuScreen = _open(GameSession.MODE_SELECT)
	_check("alone, Versus is off and the cursor starts on VS CPU",
		not modes.items[0]["enabled"] and modes.items[modes.selected]["id"] == "cpu")
	InputManager.player_device = [InputManager.KEYBOARD_1, InputManager.KEYBOARD_2]
	modes = _open(GameSession.MODE_SELECT)
	_tap(KEY_S)
	_tap(KEY_J)
	_check("VS CPU gives P2's place to the CPU",
		modes.next_scene == GameSession.CHARACTER_SELECT and InputManager.is_cpu(1))
	var select: MenuScreen = _open(GameSession.CHARACTER_SELECT)
	_tap(KEY_RIGHT)
	_check("the other keyboard side does nothing", select.cursors == [0, 1])
	_tap(KEY_J)
	_tap(KEY_A)
	_check("P1 then picks for the CPU", select.locked == [true, false] and select.cursors == [0, 0])
	_tap(KEY_K)
	_check("back returns to your own pick", select.locked == [false, false] and select.next_scene == "")
	_tap(KEY_J)
	_tap(KEY_J)
	for i: int in 60:
		select.tick()
	_check("then the match starts", select.next_scene == GameSession.MATCH)
	var arena: Node = _open(GameSession.MATCH)
	_check("the match has a CPU", arena.cpus.size() == 1 and arena.cpus[0].player == 1)
	_press_live(KEY_ESCAPE)
	_check("the pause menu opens", arena.pause_menu.visible)
	GameSession.winner = 1
	var results: MenuScreen = _open(GameSession.RESULTS)
	_check("the results name the CPU", results._title == "CPU WINS!")
	Settings.cpu_level = CpuController.NORMAL
	_tap(KEY_S)
	_tap(KEY_D)
	_check("the level can change before a rematch", Settings.cpu_level_name() == "Hard")
	modes = _open(GameSession.MODE_SELECT)
	modes.selected = 1
	_tap(KEY_D)
	_check("Hard is the last level", Settings.cpu_level_name() == "Hard")
	_tap(KEY_A)
	_tap(KEY_A)
	_check("left makes it easier", Settings.cpu_level_name() == "Easy"
		and "EASY" in modes.items[1]["value"])
	Settings.cpu_level = CpuController.NORMAL
	Settings.load_file()
	_check("the level is saved", Settings.cpu_level_name() == "Easy")
	_check("leaving gives P2's device back",
		InputManager.player_device == [InputManager.KEYBOARD_1, InputManager.KEYBOARD_2])
	GameSession.characters = ["riko", "tavi"]


func _to_fight(arena: Node) -> void:
	for i: int in 200:
		if arena.rules.phase != MatchManager.Phase.FIGHT:
			arena.step()


## Pause is read in _physics_process, so these tests call it directly.
func _press_live(code: Key) -> void:
	_key(code, true)
	_screen._physics_process(0.0)
	_key(code, false)
	_screen._physics_process(0.0)


func _test_pause() -> void:
	InputManager.reset()
	var arena: Node = _open(GameSession.MATCH)
	_to_fight(arena)
	_press_live(KEY_ESCAPE)
	_check("Esc pauses", arena.pause_menu.visible)
	var time: int = arena.rules.time_left
	for i: int in 30:
		arena._physics_process(0.0)
	_check("the match is frozen", arena.rules.time_left == time)
	_press_live(KEY_J)
	_check("resume closes the menu", not arena.pause_menu.visible and arena.hud.visible)
	_check("the resume press does not punch", arena.fighters[0].state == BaseFighter.State.IDLE)
	_press_live(KEY_KP_ENTER)
	_check("P2 can pause too", arena.pause_menu.visible)
	_press_live(KEY_ESCAPE)
	_check("Esc closes it without pausing again", not arena.pause_menu.visible)
	arena.fighters[1].health = 400
	arena.fighters[0].meter = 50
	_press_live(KEY_ESCAPE)
	_press_live(KEY_S)
	_press_live(KEY_J)
	_check("restart starts from round 1", arena.rules.phase == MatchManager.Phase.INTRO
		and arena.fighters[1].health == 1000 and arena.fighters[0].meter == 0)


func _test_pause_disconnect() -> void:
	InputManager.reset()
	Input.joy_connection_changed.emit(PAD, true)
	InputManager.player_device = [InputManager.KEYBOARD_1, PAD]
	var arena: Node = _open(GameSession.MATCH)
	_to_fight(arena)
	_press_live(KEY_ESCAPE)
	Input.joy_connection_changed.emit(PAD, false)
	arena._physics_process(0.0)
	_check("a disconnect shows even while paused", arena.disconnect_panel.visible)
	Input.joy_connection_changed.emit(PAD, true)
	arena._physics_process(0.0)
	_pad(JOY_BUTTON_A, true)
	arena._physics_process(0.0)
	arena._physics_process(0.0)
	_check("rejoining goes back to the pause menu",
		not arena.disconnect_panel.visible and arena.pause_menu.visible)
	_pad(JOY_BUTTON_A, false)
	Input.joy_connection_changed.emit(PAD, false)


func _test_rebind() -> void:
	InputManager.reset()
	var bindings: ControlBindings = InputManager.bindings
	var one: int = ControlBindings.KEYBOARD_1
	var two: int = ControlBindings.KEYBOARD_2
	bindings.rebind(one, &"punch", KEY_F)
	_key(KEY_F, true)
	_check("a new key works", InputManager.read_device(one)[&"punch"])
	_key(KEY_F, false)
	_key(KEY_J, true)
	_check("the old key stops working", not InputManager.read_device(one)[&"punch"])
	_check("but still confirms in menus", InputManager.read_menu(one)[&"confirm"])
	_key(KEY_J, false)
	bindings.rebind(one, &"punch", KEY_K)
	_check("a used key swaps", bindings.maps[one][&"punch"] == KEY_K
		and bindings.maps[one][&"kick"] == KEY_F)
	bindings.rebind(one, &"dodge", KEY_KP_3)
	_check("it also swaps across the keyboard",
		bindings.maps[one][&"dodge"] == KEY_KP_3 and bindings.maps[two][&"dodge"] == KEY_L)
	bindings.reset_profile(one)
	_check("reset restores one side", bindings.maps[one] == ControlBindings.DEFAULTS[one])
	_check("and never leaves shared keys", not bindings._has_duplicates(one))
	bindings.rebind(ControlBindings.CONTROLLER, &"punch",
		ControlBindings.TRIGGER_BASE + JOY_AXIS_TRIGGER_RIGHT)
	_check("triggers swap with buttons",
		bindings.maps[ControlBindings.CONTROLLER][&"awaken"] == JOY_BUTTON_X)
	_pad(JOY_BUTTON_X, true)
	_check("a remapped controller works", InputManager.read_device(PAD)[&"awaken"])
	_pad(JOY_BUTTON_X, false)


func _test_bindings_file() -> void:
	var saved: ControlBindings = ControlBindings.new()
	saved.rebind(ControlBindings.KEYBOARD_2, &"kick", KEY_M)
	saved.deadzone = 0.45
	saved.save(CONTROLS_FILE)
	var loaded: ControlBindings = ControlBindings.new()
	loaded.load_from(CONTROLS_FILE)
	_check("remapped controls save and load", loaded.maps == saved.maps
		and is_equal_approx(loaded.deadzone, 0.45))
	var file: ConfigFile = ConfigFile.new()
	file.set_value("file", "version", ControlBindings.VERSION)
	file.set_value("keyboard_wasd", "punch", KEY_K)
	file.set_value("keyboard_wasd", "up", "banana")
	file.set_value("controller", "deadzone", 50.0)
	file.save(CONTROLS_FILE)
	loaded.load_from(CONTROLS_FILE)
	_check("a damaged file falls back to the defaults",
		loaded.maps == ControlBindings.DEFAULTS and loaded.deadzone <= ControlBindings.MAX_DEADZONE)
	file.set_value("file", "version", 1)
	file.set_value("keyboard_wasd", "up", KEY_T)
	file.save(CONTROLS_FILE)
	loaded.load_from(CONTROLS_FILE)
	_check("a file from the old controls is ignored", loaded.maps == ControlBindings.DEFAULTS)


func _test_controls_screen() -> void:
	InputManager.reset()
	var menu: MenuScreen = _open(GameSession.CONTROLS)
	menu.save_path = CONTROLS_FILE
	for i: int in 4:
		_tap(KEY_S)
	_tap(KEY_J)
	_check("confirm waits for a key", menu.listening and menu.items[menu.selected]["id"] == &"punch")
	_press_on_menu(menu, KEY_F1)
	_check("F keys are refused", menu.listening)
	_press_on_menu(menu, KEY_S)
	_check("the new key is bound and swapped", not menu.listening
		and InputManager.bindings.maps[ControlBindings.KEYBOARD_1][&"punch"] == KEY_S
		and InputManager.bindings.maps[ControlBindings.KEYBOARD_1][&"down"] == KEY_J)
	_check("the new key does not move the cursor", menu.selected == 4)
	var loaded: ControlBindings = ControlBindings.new()
	loaded.load_from(CONTROLS_FILE)
	_check("it is saved right away", loaded.maps == InputManager.bindings.maps)
	_tap(KEY_J)
	for i: int in 310:
		menu.tick()
	_check("waiting gives up on its own", not menu.listening)
	_tap(KEY_A)
	_check("left opens the controller page", menu._profile() == ControlBindings.CONTROLLER)
	for i: int in 7:
		_tap(KEY_S)
	_tap(KEY_D)
	_check("deadzone can change", is_equal_approx(InputManager.bindings.deadzone, 0.35))
	_tap(KEY_K)
	_check("back returns to the options", menu.next_scene == GameSession.OPTIONS)
	InputManager.reset()


func _press_on_menu(menu: MenuScreen, code: Key) -> void:
	var event: InputEventKey = InputEventKey.new()
	event.physical_keycode = code
	event.pressed = true
	_key(code, true)
	if menu.listening:
		menu._input(event)
	menu.tick()
	_key(code, false)
	menu.tick()


func _test_options() -> void:
	GameSession.options_return = GameSession.MODE_SELECT
	Settings.volumes["Music"] = 8
	var menu: MenuScreen = _open(GameSession.OPTIONS)
	_tap(KEY_S)
	_tap(KEY_A)
	_check("volume changes the bus", Settings.volumes["Music"] == 7
		and AudioServer.get_bus_volume_db(AudioServer.get_bus_index("Music")) < 0.0)
	Settings.volumes["Music"] = 1
	Settings.load_file()
	_check("volume is saved", Settings.volumes["Music"] == 7)
	_tap(KEY_K)
	_check("back returns to where it was opened", menu.next_scene == GameSession.MODE_SELECT)


# --- The whole game, with real scene changes ---

func _wait(frames: int) -> void:
	for i: int in frames:
		await get_tree().physics_frame


func _press(code: Key) -> void:
	_key(code, true)
	await _wait(2)
	_key(code, false)
	await _wait(3)
	# Scenes change between drawn frames.
	for i: int in 3:
		await get_tree().process_frame


func _at(path: String) -> bool:
	var scene: Node = get_tree().current_scene
	return scene != null and scene.scene_file_path == path


func _test_full_flow() -> void:
	InputManager.reset()
	GameSession.characters = ["riko", "tavi"]
	# Runs faster than real time and keeps this test alive between scenes.
	Engine.physics_ticks_per_second = 600
	Engine.max_physics_steps_per_frame = 30
	await get_tree().process_frame
	get_tree().current_scene = null
	get_tree().change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))
	await _wait(5)
	_check("the game starts on the title", _at(GameSession.TITLE))
	await _press(KEY_J)
	_check("title > devices", _at(GameSession.DEVICES))
	await _press(KEY_J)
	await _press(KEY_KP_1)
	await _press(KEY_J)
	_check("devices > modes", _at(GameSession.MODE_SELECT))
	await _press(KEY_J)
	_check("modes > character select", _at(GameSession.CHARACTER_SELECT))
	await _press(KEY_J)
	await _press(KEY_KP_1)
	await _wait(70)
	_check("character select > match", _at(GameSession.MATCH))
	var arena: Node = get_tree().current_scene
	arena.rules.wins.assign([1, 0])
	await _wait(100)
	arena.fighters[1].position.x = arena.fighters[0].position.x + 100.0
	arena.fighters[1].health = 1
	await _press(KEY_J)
	await _wait(450)
	_check("match > results", _at(GameSession.RESULTS) and GameSession.winner == 0)
	await _press(KEY_J)
	_check("results > rematch", _at(GameSession.MATCH))
	await _wait(100)
	await _press(KEY_ESCAPE)
	await _press(KEY_W)
	await _press(KEY_J)
	_check("pause > main menu", _at(GameSession.TITLE))
	# One player, from the title to a CPU match.
	for i: int in 3:
		await _press(KEY_J)
	_check("one player can go on alone", _at(GameSession.MODE_SELECT))
	for i: int in 3:
		await _press(KEY_J)
	await _wait(70)
	_check("and reach a match with the CPU", _at(GameSession.MATCH)
		and get_tree().current_scene.cpus.size() == 1)
	var start: float = get_tree().current_scene.fighters[1].position.x
	await _wait(300)
	_check("the CPU fights in it", get_tree().current_scene.fighters[1].position.x != start)
