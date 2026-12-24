extends Node
## Volume and fullscreen, saved to user://settings.cfg.
## TODO: nothing plays on the Music and SFX buses until the game has original audio.

const MAX_VOLUME: int = 10
const BUSES: Array[String] = ["Music", "SFX"]

var save_path: String = "user://settings.cfg"
## Volume steps from 0 to 10 for each bus.
var volumes: Dictionary = {"Music": 8, "SFX": 8}
var fullscreen: bool = false


func _ready() -> void:
	for bus: String in BUSES:
		if AudioServer.get_bus_index(bus) < 0:
			AudioServer.add_bus()
			AudioServer.set_bus_name(AudioServer.bus_count - 1, bus)
	load_file()
	if fullscreen:
		_apply_fullscreen()


func change_volume(bus: String, step: int) -> void:
	volumes[bus] = clampi(volumes[bus] + step, 0, MAX_VOLUME)
	_apply_volumes()
	save_file()


func toggle_fullscreen() -> void:
	fullscreen = not fullscreen
	_apply_fullscreen()
	save_file()


func save_file() -> void:
	var file: ConfigFile = ConfigFile.new()
	for bus: String in BUSES:
		file.set_value("volume", bus, volumes[bus])
	file.set_value("display", "fullscreen", fullscreen)
	file.save(save_path)


func load_file() -> void:
	var file: ConfigFile = ConfigFile.new()
	if FileAccess.file_exists(save_path) and file.load(save_path) == OK:
		for bus: String in BUSES:
			var volume: Variant = file.get_value("volume", bus, volumes[bus])
			if volume is int:
				volumes[bus] = clampi(volume, 0, MAX_VOLUME)
		fullscreen = file.get_value("display", "fullscreen", false) == true
	_apply_volumes()


func _apply_volumes() -> void:
	for bus: String in BUSES:
		var index: int = AudioServer.get_bus_index(bus)
		AudioServer.set_bus_mute(index, volumes[bus] == 0)
		AudioServer.set_bus_volume_db(index, linear_to_db(maxf(volumes[bus], 0.1) / MAX_VOLUME))


func _apply_fullscreen() -> void:
	if DisplayServer.get_name() == "headless":
		return
	DisplayServer.window_set_mode(
		DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED)
