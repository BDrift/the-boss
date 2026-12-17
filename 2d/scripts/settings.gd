extends Node
## SETTINGS (autoload, available everywhere as "Settings").
## Stores the player's options and saves them to user://settings.cfg.
## Changed in the Settings screen (main menu or pause menu).

const SAVE_PATH := "user://settings.cfg"

var master_volume: float = 0.8
var fullscreen: bool = false
var screen_shake: bool = true
var damage_numbers: bool = true


func _ready() -> void:
	load_settings()
	apply()


func apply() -> void:
	var bus := AudioServer.get_bus_index("Master")
	AudioServer.set_bus_volume_db(bus, linear_to_db(maxf(master_volume, 0.0001)))
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED)


func save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("settings", "master_volume", master_volume)
	cfg.set_value("settings", "fullscreen", fullscreen)
	cfg.set_value("settings", "screen_shake", screen_shake)
	cfg.set_value("settings", "damage_numbers", damage_numbers)
	cfg.save(SAVE_PATH)


func load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) != OK:
		return
	master_volume = cfg.get_value("settings", "master_volume", master_volume)
	fullscreen = cfg.get_value("settings", "fullscreen", fullscreen)
	screen_shake = cfg.get_value("settings", "screen_shake", screen_shake)
	damage_numbers = cfg.get_value("settings", "damage_numbers", damage_numbers)
