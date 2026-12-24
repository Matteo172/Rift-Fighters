class_name UiDraw
extends RefCounted
## Text drawing shared by the HUD and the menus.

const SHADOW: Color = Color(0.05, 0.06, 0.12, 0.85)


## Text with a dark outline, readable on any background. `at` is the text baseline.
static func text(canvas: Control, at: Vector2, content: String, font_size: int, color: Color,
		align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT, width: float = -1.0) -> void:
	var font: Font = canvas.get_theme_default_font()
	canvas.draw_string_outline(font, at, content, align, width, font_size,
		maxi(6, font_size / 6), SHADOW)
	canvas.draw_string(font, at, content, align, width, font_size, color)
