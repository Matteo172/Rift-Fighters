extends MenuScreen
## First screen. The name comes from the project settings.

var _portraits: Array[FighterPortrait] = []


func _ready() -> void:
	items = [
		{"id": "play", "text": "PLAY"},
		{"id": "options", "text": "OPTIONS"},
		{"id": "quit", "text": "QUIT"},
	]
	_portraits = [
		FighterPortrait.create(self, Vector2(250.0, 640.0), 2.0, 1),
		FighterPortrait.create(self, Vector2(1030.0, 640.0), 2.0, -1),
	]
	_portraits[0].show_fighter(GameSession.roster()[0])
	_portraits[1].show_fighter(GameSession.roster()[1])


func tick() -> void:
	super()
	for portrait: FighterPortrait in _portraits:
		portrait.tick()


func _choose(id: String) -> void:
	match id:
		"play": next_scene = GameSession.DEVICES
		"options":
			GameSession.options_return = GameSession.TITLE
			next_scene = GameSession.OPTIONS
		"quit": next_scene = QUIT


func _draw() -> void:
	_draw_background(0.2)
	var title: String = String(ProjectSettings.get_setting("application/config/name")).to_upper()
	UiDraw.text(self, Vector2(0.0, 210.0), title, 108, Color.WHITE,
		HORIZONTAL_ALIGNMENT_CENTER, size.x)
	draw_colored_polygon(PackedVector2Array([
		Vector2(440.0, 238.0), Vector2(850.0, 238.0), Vector2(840.0, 246.0), Vector2(430.0, 246.0),
	]), GOLD)
	_draw_items(Vector2(550.0, 400.0), 180.0, 62.0, 40)
	_draw_hint("Move: WASD / arrows / D-pad      Confirm: U, Space, Enter or A / Cross      Back: J, Esc, Backspace or B / Circle")
