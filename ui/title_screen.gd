extends MenuScreen
## First screen: the logo lands, then the menu can be used right away.

const LOGO: Texture2D = preload("res://ui/art/logo.png")
const LOGO_AREA: Rect2 = Rect2(14.0, 2.0, 600.0, 372.0)
## Frames for the logo to land, and for the flash to fade afterwards.
const LAND_FRAMES: int = 14
const FLASH_FRAMES: int = 22

var _portraits: Array[FighterPortrait] = []


func _ready() -> void:
	items = [
		{"id": "play", "text": "PLAY"},
		{"id": "options", "text": "OPTIONS"},
		{"id": "quit", "text": "QUIT"},
	]
	_portraits = [
		FighterPortrait.create(self, Vector2(770.0, 652.0), 2.4, 1),
		FighterPortrait.create(self, Vector2(1088.0, 652.0), 2.4, -1),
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
	_draw_background(0.0)
	var landing: float = clampf(float(frame) / LAND_FRAMES, 0.0, 1.0)
	var grow: float = lerpf(2.2, 1.0, landing * landing)
	var area: Rect2 = Rect2(
		LOGO_AREA.get_center() - LOGO_AREA.size * grow * 0.5, LOGO_AREA.size * grow)
	draw_texture_rect(LOGO, area, false, Color(1, 1, 1, landing))
	_draw_items(Vector2(150.0, 446.0), 260.0, 66.0, 42)
	_draw_hint("Move: WASD / arrows / D-pad      Confirm: U, Space, Enter or A / Cross      Back: J, Esc, Backspace or B / Circle")
	var flash: float = 1.0 - float(frame - LAND_FRAMES) / FLASH_FRAMES
	if frame >= LAND_FRAMES and flash > 0.0:
		draw_rect(Rect2(Vector2.ZERO, size), Color(1, 0.96, 0.86, 0.7 * flash))
