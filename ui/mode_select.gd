extends MenuScreen
## Choose what to play after both players have picked a device.


func _ready() -> void:
	items = [
		{"id": "versus", "text": "VERSUS"},
		# TODO(Phase 6): turn on with the CPU opponent.
		{"id": "cpu", "text": "VS CPU", "value": "coming later", "enabled": false},
		# TODO(Phase 8): turn on with training mode.
		{"id": "training", "text": "TRAINING", "value": "coming later", "enabled": false},
		{"id": "options", "text": "OPTIONS"},
	]


func _choose(id: String) -> void:
	match id:
		"versus": next_scene = GameSession.CHARACTER_SELECT
		"options":
			GameSession.options_return = GameSession.MODE_SELECT
			next_scene = GameSession.OPTIONS


func _go_back() -> void:
	next_scene = GameSession.DEVICES


func _draw() -> void:
	_draw_background()
	_draw_heading("CHOOSE A MODE", 130.0)
	_draw_items(Vector2(400.0, 280.0), 480.0, 70.0, 40)
	_draw_hint("Back: change devices")
