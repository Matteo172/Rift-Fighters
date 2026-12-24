class_name FighterPortrait
extends Node2D
## Shows a fighter's sprite in a menu. The origin is between the feet.

var fighter_id: String = ""
var stats: Dictionary = {}

var _art: FighterSprite = null
var _side: int = 1
var _animation: String = "idle"
var _frame: int = 0


static func create(parent: Node, at: Vector2, zoom: float, side: int) -> FighterPortrait:
	var portrait: FighterPortrait = FighterPortrait.new()
	portrait.position = at
	portrait.scale = Vector2(zoom, zoom)
	portrait._side = side
	FighterSprite.smooth(portrait)
	parent.add_child(portrait)
	return portrait


func show_fighter(id: String, animation: String = "idle") -> void:
	if id != fighter_id:
		fighter_id = id
		stats = GameSession.load_stats(id)
		_art = FighterSprite.load_from(GameSession.folder(id))
	elif animation == _animation:
		return
	_animation = animation
	_frame = 0


func tick() -> void:
	_frame += 1
	queue_redraw()


func _draw() -> void:
	if _art != null:
		_art.draw_copy(self, _art.animation_index(_animation, _frame), _side, Color.WHITE)
	elif fighter_id != "":
		draw_rect(Rect2(-30.0, -150.0, 60.0, 150.0), Color.GRAY)
