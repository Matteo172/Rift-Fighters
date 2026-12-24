class_name MenuScreen
extends Control
## Base for all menus: a list of items, one cursor and a shared look.
## Any connected keyboard side or controller can use it.

const QUIT: String = "quit"
const GOLD: Color = Color(0.98, 0.85, 0.3)
const TEAL: Color = Color(0.16, 0.55, 0.6)
const CORAL: Color = Color(0.88, 0.33, 0.42)
const PLAYER_COLORS: Array[Color] = [TEAL, CORAL]
const DIMMED: Color = Color(1, 1, 1, 0.38)
const ORANGE: Color = Color(0.86, 0.29, 0.2)
const BACKGROUND: Texture2D = preload("res://ui/art/menu_background.png")

## Each item: {"id", "text"} and optionally "value" and "enabled".
var items: Array[Dictionary] = []
var selected: int = 0
## Set to leave this screen. The change happens at the end of the frame.
var next_scene: String = ""
var frame: int = 0
var input: MenuInput = MenuInput.new()


func _physics_process(_delta: float) -> void:
	tick()
	if next_scene == QUIT:
		get_tree().quit()
	elif next_scene != "":
		get_tree().change_scene_to_file(next_scene)


## One menu frame.
func tick() -> void:
	frame += 1
	for press: Dictionary in input.poll():
		if next_scene == "":
			MenuSounds.play(press["action"])
			_on_action(press["device"], press["action"])
	queue_redraw()


func _on_action(_device: int, action: StringName) -> void:
	match action:
		&"up": move_cursor(-1)
		&"down": move_cursor(1)
		&"left": _adjust(_selected_id(), -1)
		&"right": _adjust(_selected_id(), 1)
		&"confirm": _choose(_selected_id())
		&"back": _go_back()


func move_cursor(step: int) -> void:
	for i: int in items.size():
		selected = posmod(selected + step, items.size())
		if items[selected].get("enabled", true):
			return


func _selected_id() -> String:
	return "" if items.is_empty() else items[selected]["id"]


## Confirm was pressed on an item.
func _choose(_id: String) -> void:
	pass


## Left (-1) or right (1) was pressed on an item.
func _adjust(_id: String, _step: int) -> void:
	pass


func _go_back() -> void:
	pass


# --- Drawing ---

func _draw_background(darken: float = 0.35) -> void:
	draw_texture_rect(BACKGROUND, Rect2(Vector2.ZERO, size), false)
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.07, 0.07, 0.16, darken))


func _draw_heading(content: String, y: float = 90.0) -> void:
	UiDraw.text(self, Vector2(0.0, y), content, 46, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, size.x)


func _draw_hint(content: String) -> void:
	draw_rect(Rect2(0.0, size.y - 44.0, size.x, 44.0), Color(0.04, 0.04, 0.1, 0.7))
	UiDraw.text(self, Vector2(0.0, size.y - 16.0), content, 16, Color(1, 1, 1, 0.8),
		HORIZONTAL_ALIGNMENT_CENTER, size.x)


## Draws the items downwards. The selected one sits on a slanted orange bar.
func _draw_items(at: Vector2, width: float, row: float, font_size: int) -> void:
	for i: int in items.size():
		var item: Dictionary = items[i]
		var y: float = at.y + i * row
		var color: Color = Color.WHITE if item.get("enabled", true) else DIMMED
		if i == selected:
			var top: float = y - row * 0.74
			draw_colored_polygon(PackedVector2Array([
				Vector2(at.x - 18.0, top), Vector2(at.x + width + 26.0, top),
				Vector2(at.x + width + 10.0, top + row * 0.94), Vector2(at.x - 34.0, top + row * 0.94),
			]), ORANGE.lightened(0.06 + 0.06 * sin(frame * 0.12)))
			draw_colored_polygon(PackedVector2Array([
				Vector2(at.x - 26.0, top), Vector2(at.x - 18.0, top),
				Vector2(at.x - 34.0, top + row * 0.94), Vector2(at.x - 42.0, top + row * 0.94),
			]), GOLD)
		UiDraw.text(self, Vector2(at.x, y), item["text"], font_size, color)
		UiDraw.text(self, Vector2(at.x, y), item.get("value", ""), font_size, color,
			HORIZONTAL_ALIGNMENT_RIGHT, width)
