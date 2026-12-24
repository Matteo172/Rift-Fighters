extends MenuScreen
## Choose what to play after the players have picked their devices.


func _ready() -> void:
	GameSession.end_cpu_mode()
	var two_players: bool = InputManager.NO_DEVICE not in InputManager.player_device
	items = [
		{"id": "versus", "text": "VERSUS", "enabled": two_players,
			"value": "" if two_players else "needs 2 players"},
		{"id": "cpu", "text": "VS CPU", "value": Settings.cpu_level_choice()},
		# TODO(Phase 8): turn on with training mode.
		{"id": "training", "text": "TRAINING", "value": "coming later", "enabled": false},
		{"id": "options", "text": "OPTIONS"},
	]
	selected = 0 if two_players else 1


func _choose(id: String) -> void:
	match id:
		"versus": next_scene = GameSession.CHARACTER_SELECT
		"cpu":
			GameSession.start_cpu_mode()
			next_scene = GameSession.CHARACTER_SELECT
		"options":
			GameSession.options_return = GameSession.MODE_SELECT
			next_scene = GameSession.OPTIONS


func _adjust(id: String, step: int) -> void:
	if id == "cpu":
		Settings.change_cpu_level(step)
		items[selected]["value"] = Settings.cpu_level_choice()


func _go_back() -> void:
	next_scene = GameSession.DEVICES


func _draw() -> void:
	_draw_background()
	_draw_heading("CHOOSE A MODE", 130.0)
	_draw_items(Vector2(400.0, 280.0), 480.0, 70.0, 40)
	_draw_hint("Left / Right on VS CPU: difficulty      Back: change devices")
