extends Node
## Plays menu sounds on the SFX bus. Lives outside the menus, so a sound is not
## cut off when the screen changes.

const SOUNDS: Dictionary = {
	&"move": preload("res://audio/sfx/menu_move.wav"),
	&"confirm": preload("res://audio/sfx/menu_accept.wav"),
	&"back": preload("res://audio/sfx/menu_back.wav"),
}

var _players: Dictionary = {}


func _ready() -> void:
	for id: StringName in SOUNDS:
		var player: AudioStreamPlayer = AudioStreamPlayer.new()
		player.stream = SOUNDS[id]
		player.bus = &"SFX"
		add_child(player)
		_players[id] = player


## Accepts menu actions. Every direction uses the "move" sound.
func play(action: StringName) -> void:
	_players.get(action, _players[&"move"]).play()
