extends MenuScreen
## Both players pick a fighter at the same time, each with their own device.
## Against the CPU, P1 picks their own fighter first and then the CPU's.

const CARD: Vector2 = Vector2(120.0, 130.0)
const CARD_GAP: float = 16.0
const CARD_COLUMNS: int = 2
const CARDS_TOP: float = 190.0
## Frames both players see their picks before the match loads.
const START_DELAY: int = 50

var roster: Array[String] = GameSession.roster()
var cursors: Array[int] = [0, 0]
var locked: Array[bool] = [false, false]

var _start_frames: int = 0
var _portraits: Array[FighterPortrait] = []
var _cards: Array[FighterPortrait] = []


func _ready() -> void:
	_portraits = [
		FighterPortrait.create(self, Vector2(230.0, 500.0), 2.0, 1),
		FighterPortrait.create(self, Vector2(1050.0, 500.0), 2.0, -1),
	]
	for player: int in 2:
		cursors[player] = maxi(0, roster.find(GameSession.characters[player]))
	for i: int in roster.size():
		var area: Rect2 = _card_rect(i)
		var card: FighterPortrait = FighterPortrait.create(
			self, Vector2(area.get_center().x, area.position.y + 95.0), 0.5, 1)
		card.show_fighter(roster[i])
		_cards.append(card)
	_refresh_portraits()


func tick() -> void:
	super()
	if InputManager.NO_DEVICE in InputManager.player_device:
		next_scene = GameSession.DEVICES
	_start_frames = _start_frames + 1 if locked[0] and locked[1] else 0
	if _start_frames >= START_DELAY and next_scene == "":
		for player: int in 2:
			GameSession.characters[player] = roster[cursors[player]]
		next_scene = GameSession.MATCH
	for portrait: FighterPortrait in _portraits + _cards:
		portrait.tick()


func _on_action(device: int, action: StringName) -> void:
	var player: int = InputManager.player_device.find(device)
	if player < 0:
		return
	if InputManager.is_cpu(1):
		player = _picking(action == &"back")
	if action == &"back":
		if locked[player]:
			locked[player] = false
		else:
			next_scene = GameSession.MODE_SELECT
	elif not locked[player]:
		match action:
			&"confirm": locked[player] = true
			&"left": _move(player, -1)
			&"right": _move(player, 1)
			&"up": _move(player, -CARD_COLUMNS)
			&"down": _move(player, CARD_COLUMNS)
	_refresh_portraits()


## Whose fighter P1 is choosing. Going back undoes the CPU's pick first.
func _picking(going_back: bool) -> int:
	if going_back:
		return 1 if locked[1] else 0
	return 1 if locked[0] else 0


func _move(player: int, step: int) -> void:
	var target: int = cursors[player] + step
	if absi(step) == 1:
		target = posmod(target, roster.size())
	if target >= 0 and target < roster.size():
		cursors[player] = target


func _refresh_portraits() -> void:
	for player: int in 2:
		_portraits[player].show_fighter(roster[cursors[player]], "victory" if locked[player] else "idle")


func _card_rect(index: int) -> Rect2:
	var columns: int = mini(CARD_COLUMNS, roster.size())
	var width: float = columns * CARD.x + (columns - 1) * CARD_GAP
	return Rect2(Vector2(
		size.x * 0.5 - width * 0.5 + (index % CARD_COLUMNS) * (CARD.x + CARD_GAP),
		CARDS_TOP + (index / CARD_COLUMNS) * (CARD.y + CARD_GAP)), CARD)


func _draw() -> void:
	_draw_background()
	var against_cpu: bool = InputManager.is_cpu(1)
	_draw_heading("CHOOSE THE CPU'S FIGHTER" if against_cpu and locked[0] else "CHOOSE YOUR FIGHTER")
	for i: int in roster.size():
		var area: Rect2 = _card_rect(i)
		draw_rect(area, Color(0.1, 0.1, 0.22, 0.85))
		UiDraw.text(self, area.position + Vector2(0.0, 120.0), _cards[i].stats["display_name"], 18,
			Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, CARD.x)
	for player: int in 2:
		# P2's frame is slightly larger, so both show on the same card.
		var frame_area: Rect2 = _card_rect(cursors[player]).grow(3.0 + player * 5.0)
		draw_rect(frame_area, PLAYER_COLORS[player].lightened(0.2), false, 5.0)
		var tag_x: float = frame_area.position.x if player == 0 else frame_area.end.x - (46.0 if against_cpu else 30.0)
		UiDraw.text(self, Vector2(tag_x, frame_area.position.y - 8.0), 
			"CPU" if player == 1 and against_cpu else "P%d" % (player + 1), 20,
			PLAYER_COLORS[player].lightened(0.35))
		_draw_player(player)
	_draw_hint("Confirm: choose      Back: undo, or return to modes")


func _draw_player(player: int) -> void:
	var stats: Dictionary = _portraits[player].stats
	var x: float = 30.0 + player * 820.0
	draw_rect(Rect2(x, 512.0, 400.0, 140.0), Color(PLAYER_COLORS[player], 0.55))
	UiDraw.text(self, Vector2(x, 552.0), String(stats["display_name"]).to_upper(), 36, Color.WHITE,
		HORIZONTAL_ALIGNMENT_CENTER, 400.0)
	UiDraw.text(self, Vector2(x, 584.0), stats["concept"], 17, Color.WHITE,
		HORIZONTAL_ALIGNMENT_CENTER, 400.0)
	var waiting: String = "choosing..."
	if player == 1 and InputManager.is_cpu(1):
		waiting = "CPU - pick a fighter" if locked[0] else "CPU"
	UiDraw.text(self, Vector2(x, 630.0), "READY!" if locked[player] else waiting,
		28 if locked[player] else 20, GOLD if locked[player] else Color(1, 1, 1, 0.7),
		HORIZONTAL_ALIGNMENT_CENTER, 400.0)
