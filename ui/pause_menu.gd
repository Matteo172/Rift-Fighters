class_name PauseMenu
extends MenuScreen
## Drawn over a frozen match. The match runs it, so it has no loop of its own.

var _move_lists: Array[Array] = [[], []]
var _names: Array[String] = ["", ""]
## Set for one frame when the match should start over.
var wants_restart: bool = false


func _ready() -> void:
	set_physics_process(false)
	items = [
		{"id": "resume", "text": "RESUME"},
		{"id": "restart", "text": "RESTART MATCH"},
		{"id": "characters", "text": "CHARACTER SELECT"},
		{"id": "title", "text": "MAIN MENU"},
	]


func open(fighters: Array[BaseFighter]) -> void:
	for player: int in 2:
		_names[player] = fighters[player].stats["display_name"]
		_move_lists[player] = _move_list(player, fighters[player])
	selected = 0
	wants_restart = false
	input.prime()
	show()
	queue_redraw()


func close() -> void:
	hide()
	# The button that closed the menu must not also attack.
	InputManager.prime()


func _choose(id: String) -> void:
	match id:
		"resume": close()
		"restart":
			wants_restart = true
			close()
		"characters": next_scene = GameSession.CHARACTER_SELECT
		"title": next_scene = GameSession.TITLE


func _go_back() -> void:
	close()


## Special moves with the buttons this player really uses.
func _move_list(player: int, fighter: BaseFighter) -> Array:
	var special: String = InputManager.button_name(player, &"special")
	var block: String = InputManager.button_name(player, &"block")
	var result: Array = []
	for move: Dictionary in fighter.moves:
		if move["input"] == "special":
			var direction: String = move.get("direction", "")
			result.append([move["name"],
				special if direction == "" else "%s + %s" % [direction.capitalize(), special]])
	result.append([String(fighter.stats["unique_mechanic"]).capitalize(), "%s + %s" % [block, special]])
	result.append(fighter.stats["movement"])
	for move: Dictionary in fighter.moves:
		if move["input"] == "ultimate":
			result.append([move["name"], InputManager.button_name(player, &"ultimate") + "  (full meter)"])
	result.append(["Throw", "Forward + %s + %s" % [
		InputManager.button_name(player, &"light"), InputManager.button_name(player, &"heavy")]])
	return result


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.04, 0.04, 0.1, 0.78))
	_draw_heading("PAUSED")
	_draw_items(Vector2(450.0, 165.0), 380.0, 52.0, 32)
	for player: int in 2:
		var x: float = 40.0 + player * 620.0
		draw_rect(Rect2(x, 370.0, 580.0, 290.0), Color(PLAYER_COLORS[player], 0.4))
		UiDraw.text(self, Vector2(x + 20.0, 406.0), "%s  %s" % [
			"CPU" if InputManager.is_cpu(player) else "P%d" % (player + 1), _names[player].to_upper()], 24, GOLD)
		for i: int in _move_lists[player].size():
			var y: float = 444.0 + i * 32.0
			UiDraw.text(self, Vector2(x + 20.0, y), _move_lists[player][i][0], 18, Color.WHITE)
			UiDraw.text(self, Vector2(x + 20.0, y), _move_lists[player][i][1], 18, Color.WHITE,
				HORIZONTAL_ALIGNMENT_RIGHT, 540.0)
	_draw_hint("Back: resume")
