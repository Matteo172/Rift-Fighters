extends MenuScreen
## Both players pick a fighter at the same time, each with their own device.
## The fighters to choose from stand in a row at the bottom. The two being picked
## are shown large above it, with their ratings and moves.
## Against the CPU, P1 picks their own fighter first and then the CPU's.

const CARD: Vector2 = Vector2(150.0, 104.0)
const CARD_GAP: float = 14.0
const CARDS_TOP: float = 560.0
## How far the slanted shapes lean.
const CARD_SLANT: float = 18.0
const PANEL_TOP: float = 66.0
const PANEL_BOTTOM: float = 526.0
const PANEL_SLANT: float = 60.0
const PORTRAIT_X: Array[float] = [430.0, 850.0]
const PORTRAIT_ZOOM: float = 2.45
const INFO_WIDTH: float = 270.0
## The part of an art frame that shows the head and shoulders.
const FACE: Rect2 = Rect2(192.0, 192.0, 192.0, 133.0)
## A newly picked fighter slides in for this many frames.
const SLIDE_FRAMES: int = 14
## The panel flashes for this many frames after locking in.
const FLASH_FRAMES: int = 18
## Frames both players see their picks before the match loads.
const START_DELAY: int = 50
const RATINGS: Array[String] = ["power", "speed", "range", "health"]
const TOP_RATING: int = 5

var roster: Array[String] = GameSession.roster()
var cursors: Array[int] = [0, 0]
var locked: Array[bool] = [false, false]

var _start_frames: int = 0
var _portraits: Array[FighterPortrait] = []
## Per roster entry: stats, art and the names of the skills.
var _stats: Array[Dictionary] = []
var _faces: Array[FighterSprite] = []
var _moves: Array[Array] = []
## Frames since each player last changed fighter or locked in.
var _since_change: Array[int] = [0, 0]
var _since_lock: Array[int] = [999, 999]


func _ready() -> void:
	FighterSprite.smooth(self)
	for player: int in 2:
		cursors[player] = maxi(0, roster.find(GameSession.characters[player]))
		_portraits.append(FighterPortrait.create(
			self, Vector2(PORTRAIT_X[player], PANEL_BOTTOM - 14.0), PORTRAIT_ZOOM, 1 - player * 2))
	for id: String in roster:
		_stats.append(GameSession.load_stats(id))
		_faces.append(FighterSprite.load_from(GameSession.folder(id)))
		_moves.append(_move_names(id))
	_refresh_portraits()


## Skills 1 and 2, the awakening, then skill 3.
func _move_names(id: String) -> Array[String]:
	var labels: Dictionary = {"skill_1": "Skill 1", "skill_2": "Skill 2", "awaken": "Awaken", "skill_3": "Skill 3"}
	var names: Array[String] = []
	for input_name: String in labels:
		for move: Dictionary in GameSession.load_moves(id):
			if move["input"] == input_name and not move.get("awakened", false):
				names.append("%s:  %s" % [labels[input_name], move["name"]])
	return names


func tick() -> void:
	super()
	if InputManager.NO_DEVICE in InputManager.player_device:
		next_scene = GameSession.DEVICES
	_start_frames = _start_frames + 1 if locked[0] and locked[1] else 0
	if _start_frames >= START_DELAY and next_scene == "":
		for player: int in 2:
			GameSession.characters[player] = roster[cursors[player]]
		next_scene = GameSession.MATCH
	for player: int in 2:
		_since_change[player] += 1
		_since_lock[player] += 1
		var side: float = -1.0 if player == 0 else 1.0
		var left: float = maxf(0.0, 1.0 - float(_since_change[player]) / SLIDE_FRAMES)
		_portraits[player].position.x = PORTRAIT_X[player] + side * 240.0 * left * left
		_portraits[player].modulate = Color(1.0, 1.0, 1.0, 1.0 - left)
		if _is_waiting(player):
			_portraits[player].modulate = Color(0.35, 0.35, 0.45, 1.0 - left)
		_portraits[player].tick()


## In CPU mode, the CPU's side is dimmed until P1 has picked their own fighter.
func _is_waiting(player: int) -> bool:
	return player == 1 and InputManager.is_cpu(1) and not locked[0]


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
			&"confirm":
				locked[player] = true
				_since_lock[player] = 0
			&"left": _move(player, -1)
			&"right": _move(player, 1)
	_refresh_portraits()


## Whose fighter P1 is choosing. Going back undoes the CPU's pick first.
func _picking(going_back: bool) -> int:
	if going_back:
		return 1 if locked[1] else 0
	return 1 if locked[0] else 0


func _move(player: int, step: int) -> void:
	cursors[player] = posmod(cursors[player] + step, roster.size())
	_since_change[player] = 0


func _refresh_portraits() -> void:
	for player: int in 2:
		_portraits[player].show_fighter(roster[cursors[player]], "victory" if locked[player] else "idle")


func _card_rect(index: int) -> Rect2:
	var width: float = roster.size() * CARD.x + (roster.size() - 1) * CARD_GAP
	return Rect2(Vector2(
		size.x * 0.5 - width * 0.5 + index * (CARD.x + CARD_GAP), CARDS_TOP), CARD)


# --- Drawing ---

func _draw() -> void:
	_draw_background(0.6)
	for player: int in 2:
		_draw_panel(player)
	_draw_middle()
	for player: int in 2:
		_draw_info(player)
	draw_rect(Rect2(0.0, 0.0, size.x, PANEL_TOP), Color(0.04, 0.04, 0.1, 0.85))
	var for_cpu: bool = InputManager.is_cpu(1) and locked[0]
	_draw_heading("CHOOSE THE CPU'S FIGHTER" if for_cpu else "CHOOSE YOUR FIGHTER", 50.0)
	draw_rect(Rect2(0.0, PANEL_BOTTOM, size.x, size.y - PANEL_BOTTOM), Color(0.04, 0.04, 0.1, 0.8))
	for player: int in 2:
		_draw_trait(player)
	for i: int in roster.size():
		_draw_card(i)
	for player: int in 2:
		_draw_cursor(player)
	for player: int in 2:
		_draw_tag(player)
	_draw_hint("Left / Right: browse      Confirm: choose      Back: undo, or return to modes")


func _color(player: int, key: String) -> Color:
	return Color(String(_stats[cursors[player]][key]))


## A slanted half of the screen in the fighter's own colors.
func _draw_panel(player: int) -> void:
	var middle: float = size.x * 0.5
	var edge_top: float = middle + PANEL_SLANT * 0.5
	var edge_bottom: float = middle - PANEL_SLANT * 0.5
	var outer: float = 0.0 if player == 0 else size.x
	var points: PackedVector2Array = [
		Vector2(outer, PANEL_TOP), Vector2(edge_top, PANEL_TOP),
		Vector2(edge_bottom, PANEL_BOTTOM), Vector2(outer, PANEL_BOTTOM)]
	var dim: float = 0.65 if _is_waiting(player) else 0.0
	var main: Color = _color(player, "color").darkened(dim)
	var second: Color = _color(player, "color_2").darkened(dim)
	draw_polygon(points, PackedColorArray([
		Color(second.darkened(0.55), 0.95), Color(main.darkened(0.25), 0.95),
		Color(main.darkened(0.45), 0.95), Color(second.darkened(0.7), 0.95)]))
	# Speed lines drift towards the middle.
	var side: float = 1.0 if player == 0 else -1.0
	for i: int in 9:
		var y: float = PANEL_TOP + 22.0 + i * 50.0
		var travel: float = fposmod(frame * (3.0 + i % 3) + i * 137.0, 760.0) - 160.0
		var from: float = outer + side * clampf(travel, 0.0, 590.0)
		var to: float = outer + side * clampf(travel + 150.0, 0.0, 590.0)
		draw_line(Vector2(from, y), Vector2(to, y), Color(1, 1, 1, 0.07), 6.0)
	# A disc of light behind the fighter.
	var center: Vector2 = Vector2(PORTRAIT_X[player], 300.0)
	draw_circle(center, 176.0 + 5.0 * sin(frame * 0.06), Color(main.lightened(0.25), 0.22))
	draw_circle(center, 140.0, Color(main.lightened(0.5), 0.18))
	# The floor shadow.
	draw_set_transform(Vector2(PORTRAIT_X[player], PANEL_BOTTOM - 14.0), 0.0, Vector2(1.0, 0.13))
	draw_circle(Vector2.ZERO, 120.0, Color(0, 0, 0, 0.4))
	draw_set_transform(Vector2.ZERO)
	if _since_lock[player] < FLASH_FRAMES:
		var fade: float = 1.0 - float(_since_lock[player]) / FLASH_FRAMES
		draw_colored_polygon(points, Color(1.0, 1.0, 1.0, 0.75 * fade))


func _draw_middle() -> void:
	var middle: float = size.x * 0.5
	draw_line(Vector2(middle + PANEL_SLANT * 0.5, PANEL_TOP),
		Vector2(middle - PANEL_SLANT * 0.5, PANEL_BOTTOM), GOLD, 6.0)
	var center: Vector2 = Vector2(middle, 296.0)
	var both: bool = locked[0] and locked[1]
	var reach: float = 46.0 + (6.0 * sin(frame * 0.4) if both else 0.0)
	draw_colored_polygon(PackedVector2Array([
		center + Vector2(0, -reach - 5), center + Vector2(reach + 5, 0),
		center + Vector2(0, reach + 5), center + Vector2(-reach - 5, 0)]), GOLD)
	draw_colored_polygon(PackedVector2Array([
		center + Vector2(0, -reach), center + Vector2(reach, 0),
		center + Vector2(0, reach), center + Vector2(-reach, 0)]), ORANGE if both else Color(0.1, 0.09, 0.2))
	UiDraw.text(self, center + Vector2(-50.0, 13.0), "VS", 40, Color.WHITE,
		HORIZONTAL_ALIGNMENT_CENTER, 100.0)


func _draw_info(player: int) -> void:
	var stats: Dictionary = _stats[cursors[player]]
	var x: float = 28.0 if player == 0 else size.x - 28.0 - INFO_WIDTH
	var align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT if player == 0 else HORIZONTAL_ALIGNMENT_RIGHT
	var faded: float = 0.45 if _is_waiting(player) else 1.0
	var white: Color = Color(1, 1, 1, faded)
	var soft: Color = Color(1, 1, 1, 0.75 * faded)
	var tag: String = "PLAYER %d" % (player + 1)
	if player == 1 and InputManager.is_cpu(1):
		tag = "CPU"
	draw_rect(Rect2(x, 84.0, INFO_WIDTH, 28.0), Color(PLAYER_COLORS[player], faded))
	UiDraw.text(self, Vector2(x + 10.0, 105.0), tag, 20, white, align, INFO_WIDTH - 20.0)
	UiDraw.text(self, Vector2(x, 158.0), String(stats["display_name"]).to_upper(), 42, white, align, INFO_WIDTH)
	UiDraw.text(self, Vector2(x, 184.0), "%s  -  %s" % [stats["archetype"], stats["world"]], 17,
		Color(GOLD, faded), align, INFO_WIDTH)
	for i: int in RATINGS.size():
		var y: float = 206.0 + i * 24.0
		var bars_x: float = x + 76.0 if player == 0 else x
		UiDraw.text(self, Vector2(x if player == 0 else x + 194.0, y + 13.0),
			RATINGS[i].to_upper(), 16, soft, align, 76.0)
		for step: int in TOP_RATING:
			# P2's bars grow from the right.
			var place: int = step if player == 0 else TOP_RATING - 1 - step
			var filled: bool = step < int(stats["ratings"][RATINGS[i]])
			draw_rect(Rect2(bars_x + place * 38.0, y, 33.0, 13.0),
				Color(_color(player, "color").lightened(0.35), faded) if filled else Color(0, 0, 0, 0.35))
	var names: Array = _moves[cursors[player]]
	for i: int in names.size():
		var is_ultimate: bool = i == names.size() - 1
		UiDraw.text(self, Vector2(x, 334.0 + i * 25.0), names[i], 22 if is_ultimate else 19,
			Color(GOLD, faded) if is_ultimate else white, align, INFO_WIDTH)
	if locked[player]:
		var pop: float = maxf(0.0, 1.0 - _since_lock[player] / 10.0)
		draw_rect(Rect2(x, 464.0, INFO_WIDTH, 44.0).grow(pop * 14.0), ORANGE)
		UiDraw.text(self, Vector2(x, 498.0), "READY!", 36, GOLD, HORIZONTAL_ALIGNMENT_CENTER, INFO_WIDTH)
	else:
		var waiting: bool = _is_waiting(player)
		UiDraw.text(self, Vector2(x, 496.0), "waiting..." if waiting else "choosing...", 20,
			Color(1, 1, 1, 0.35 if waiting else 0.55 + 0.3 * sin(frame * 0.1)), align, INFO_WIDTH)


## The fighter's passive, beside the cards.
func _draw_trait(player: int) -> void:
	var parts: PackedStringArray = String(_stats[cursors[player]]["trait"]).split(": ")
	var x: float = 28.0 if player == 0 else size.x - 28.0 - INFO_WIDTH
	var align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT if player == 0 else HORIZONTAL_ALIGNMENT_RIGHT
	var faded: float = 0.45 if _is_waiting(player) else 1.0
	UiDraw.text(self, Vector2(x, 586.0), parts[0], 20, Color(GOLD, faded), align, INFO_WIDTH)
	var lines: PackedStringArray = parts[1].split("|")
	for i: int in lines.size():
		UiDraw.text(self, Vector2(x, 612.0 + i * 20.0), lines[i], 15, Color(1, 1, 1, 0.8 * faded),
			align, INFO_WIDTH)


func _slanted(area: Rect2) -> PackedVector2Array:
	return PackedVector2Array([
		area.position + Vector2(CARD_SLANT, 0.0), Vector2(area.end.x, area.position.y),
		area.end - Vector2(CARD_SLANT, 0.0), Vector2(area.position.x, area.end.y)])


## A close-up of the fighter, cut to a slanted shape.
func _draw_card(index: int) -> void:
	var area: Rect2 = _card_rect(index)
	var chosen: bool = index in cursors
	if chosen:
		area.position.y -= 6.0
	var shape: PackedVector2Array = _slanted(area)
	var main: Color = Color(String(_stats[index]["color"]))
	var top: Color = main.lightened(0.15) if chosen else main.darkened(0.45)
	draw_polygon(shape, PackedColorArray([top, top, main.darkened(0.6), main.darkened(0.6)]))
	if _faces[index] != null:
		var cell: Dictionary = _faces[index].cells[_faces[index].idle_index(frame if chosen else 0)]
		var texture: Texture2D = cell["texture"]
		var corner: Vector2 = cell["region"].position + FACE.position
		# Some fighters hold their head lower.
		corner.y += float(_stats[index].get("face_drop", 0))
		var uvs: PackedVector2Array = []
		for point: Vector2 in shape:
			uvs.append((corner + (point - area.position) / area.size * FACE.size) / texture.get_size())
		var tint: Color = Color.WHITE if chosen else Color(0.62, 0.62, 0.72)
		draw_polygon(shape, PackedColorArray([tint, tint, tint, tint]), uvs, texture)
	draw_colored_polygon(PackedVector2Array([
		Vector2(area.position.x + 4.0, area.end.y - 24.0), Vector2(area.end.x - 14.0, area.end.y - 24.0),
		shape[2], shape[3]]), Color(0.04, 0.04, 0.1, 0.78))
	var first_name: String = String(_stats[index]["display_name"]).get_slice(" ", 0).to_upper()
	UiDraw.text(self, Vector2(area.position.x, area.end.y - 6.0), first_name, 20, Color.WHITE,
		HORIZONTAL_ALIGNMENT_CENTER, area.size.x - CARD_SLANT)


## A colored frame and a tag. On a shared card, P2's frame is slightly larger.
func _draw_cursor(player: int) -> void:
	var area: Rect2 = _card_rect(cursors[player])
	area.position.y -= 6.0
	var shared: bool = cursors[0] == cursors[1]
	var outline: PackedVector2Array = _slanted(area.grow(3.0 + (5.0 if shared and player == 1 else 0.0)))
	outline.append(outline[0])
	outline.append(outline[1])
	var color: Color = PLAYER_COLORS[player].lightened(0.25)
	if locked[player]:
		color = GOLD
	elif _is_waiting(player):
		color = color.darkened(0.5)
	draw_polyline(outline, color, 5.0)


func _draw_tag(player: int) -> void:
	var area: Rect2 = _card_rect(cursors[player])
	area.position.y -= 6.0
	var tag: Rect2 = Rect2(area.position.x + CARD_SLANT, area.position.y - 26.0, 44.0, 22.0)
	if player == 1:
		tag.position.x = area.end.x - 44.0
	draw_rect(tag, PLAYER_COLORS[player].darkened(0.4 if _is_waiting(player) else 0.0))
	UiDraw.text(self, tag.position + Vector2(0.0, 18.0),
		"CPU" if player == 1 and InputManager.is_cpu(1) else "P%d" % (player + 1), 20, Color.WHITE,
		HORIZONTAL_ALIGNMENT_CENTER, tag.size.x)
