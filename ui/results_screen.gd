extends MenuScreen
## Shows who won, then offers a rematch.

var _portraits: Array[FighterPortrait] = []
var _title: String = ""


func _ready() -> void:
	items = [
		{"id": "rematch", "text": "REMATCH"},
		{"id": "characters", "text": "CHARACTER SELECT"},
		{"id": "title", "text": "MAIN MENU"},
	]
	if InputManager.is_cpu(1):
		items.insert(1, {"id": "level", "text": "DIFFICULTY", "value": Settings.cpu_level_choice()})
	for player: int in 2:
		var won: bool = GameSession.winner == player
		var portrait: FighterPortrait = FighterPortrait.create(
			self, Vector2(220.0 + player * 840.0, 520.0), 2.0, 1 if player == 0 else -1)
		portrait.show_fighter(GameSession.characters[player], "victory" if won else "idle")
		if not won and GameSession.winner >= 0:
			portrait.modulate = Color(0.45, 0.45, 0.6)
		_portraits.append(portrait)
	if GameSession.winner < 0:
		_title = "DRAW GAME"
	elif InputManager.is_cpu(1):
		_title = "YOU WIN!" if GameSession.winner == 0 else "CPU WINS!"
	else:
		_title = "PLAYER %d WINS!" % (GameSession.winner + 1)


func tick() -> void:
	super()
	for portrait: FighterPortrait in _portraits:
		portrait.tick()


func _choose(id: String) -> void:
	match id:
		"rematch": next_scene = GameSession.MATCH
		"characters": next_scene = GameSession.CHARACTER_SELECT
		"title": next_scene = GameSession.TITLE


## The CPU's level can change before a rematch.
func _adjust(id: String, step: int) -> void:
	if id == "level":
		Settings.change_cpu_level(step)
		items[selected]["value"] = Settings.cpu_level_choice()


func _go_back() -> void:
	next_scene = GameSession.CHARACTER_SELECT


func _draw() -> void:
	_draw_background()
	UiDraw.text(self, Vector2(0.0, 120.0), _title, 72, GOLD, HORIZONTAL_ALIGNMENT_CENTER, size.x)
	UiDraw.text(self, Vector2(0.0, 215.0), "%d  -  %d" % [GameSession.wins[0], GameSession.wins[1]],
		64, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, size.x)
	UiDraw.text(self, Vector2(0.0, 248.0), "rounds", 20, Color(1, 1, 1, 0.7),
		HORIZONTAL_ALIGNMENT_CENTER, size.x)
	for player: int in 2:
		var x: float = 30.0 + player * 840.0
		draw_rect(Rect2(x, 532.0, 380.0, 110.0), Color(PLAYER_COLORS[player], 0.55))
		UiDraw.text(self, Vector2(x, 576.0), String(_portraits[player].stats["display_name"]).to_upper(),
			36, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, 380.0)
		UiDraw.text(self, Vector2(x, 616.0), "Best combo: %d hits" % GameSession.best_combo[player],
			20, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, 380.0)
	_draw_items(Vector2(460.0, 360.0), 360.0, 62.0, 34)
	_draw_hint("Back: character select")
