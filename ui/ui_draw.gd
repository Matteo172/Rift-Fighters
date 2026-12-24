class_name UiDraw
extends RefCounted
## Text drawing shared by the HUD and the menus.

const FONT: Font = preload("res://ui/fonts/jersey_10.woff2")
## Jersey 10 is a narrow font, so it is drawn a little larger than the size asked for.
const FONT_SCALE: float = 1.25
const SHADOW: Color = Color(0.05, 0.06, 0.12, 0.85)


## Text with a dark outline, readable on any background. `at` is the text baseline.
static func text(canvas: Control, at: Vector2, content: String, font_size: int, color: Color,
		align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT, width: float = -1.0) -> void:
	font_size = roundi(font_size * FONT_SCALE)
	canvas.draw_string_outline(FONT, at, content, align, width, font_size,
		maxi(6, font_size / 6), SHADOW)
	canvas.draw_string(FONT, at, content, align, width, font_size, color)
