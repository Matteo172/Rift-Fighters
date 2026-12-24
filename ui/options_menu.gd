extends MenuScreen
## Controls, volume and fullscreen. Every change is saved right away.


func _ready() -> void:
	_refresh()


func _refresh() -> void:
	items = [
		{"id": "controls", "text": "CONTROLS", "value": ">"},
		{"id": "Music", "text": "MUSIC VOLUME", "value": "<  %d  >" % Settings.volumes["Music"]},
		{"id": "SFX", "text": "SFX VOLUME", "value": "<  %d  >" % Settings.volumes["SFX"]},
		{"id": "fullscreen", "text": "FULLSCREEN", "value": "ON" if Settings.fullscreen else "OFF"},
		{"id": "back", "text": "BACK"},
	]


func _choose(id: String) -> void:
	match id:
		"controls": next_scene = GameSession.CONTROLS
		"fullscreen": Settings.toggle_fullscreen()
		"back": _go_back()
	_refresh()


func _adjust(id: String, step: int) -> void:
	if id in Settings.BUSES:
		Settings.change_volume(id, step)
	elif id == "fullscreen":
		Settings.toggle_fullscreen()
	_refresh()


func _go_back() -> void:
	next_scene = GameSession.options_return


func _draw() -> void:
	_draw_background()
	_draw_heading("OPTIONS", 130.0)
	_draw_items(Vector2(360.0, 260.0), 560.0, 66.0, 34)
	_draw_hint("Left / Right: change      Back: return")
