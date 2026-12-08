extends Node
## Nastavitve igre, shranjene v user://settings.cfg.
## Autoload: Settings

signal changed

const PATH := "user://settings.cfg"

var master_volume := 1.0
var mouse_sensitivity := 1.0
var invert_y := false
## "always" = kamera vedno sledi miški (kazalec skrit), "rmb" = samo z desnim klikom
var camera_mode := "always"
var fullscreen := false

# Ni shranjeno – samo za to sejo.
var camera_hint_shown := false
## Navodila za tipke (WASD ...) v dialogih pokažemo samo enkrat
var controls_hint_seen := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var cfg := ConfigFile.new()
	if cfg.load(PATH) == OK:
		master_volume = float(cfg.get_value("audio", "master_volume", master_volume))
		mouse_sensitivity = float(cfg.get_value("controls", "mouse_sensitivity", mouse_sensitivity))
		invert_y = bool(cfg.get_value("controls", "invert_y", invert_y))
		camera_mode = str(cfg.get_value("controls", "camera_mode", camera_mode))
		controls_hint_seen = bool(cfg.get_value("controls", "controls_hint_seen", controls_hint_seen))
		fullscreen = bool(cfg.get_value("display", "fullscreen", fullscreen))
	if fullscreen:
		_apply_display.call_deferred()


func set_master_volume(value: float) -> void:
	master_volume = clampf(value, 0.0, 1.0)
	_save_and_notify()


func set_mouse_sensitivity(value: float) -> void:
	mouse_sensitivity = clampf(value, 0.2, 3.0)
	_save_and_notify()


func mark_controls_hint_seen() -> void:
	if not controls_hint_seen:
		controls_hint_seen = true
		_save_and_notify()


func set_camera_mode(value: String) -> void:
	camera_mode = value
	_save_and_notify()


func set_invert_y(value: bool) -> void:
	invert_y = value
	_save_and_notify()


func set_fullscreen(value: bool) -> void:
	fullscreen = value
	_apply_display()
	_save_and_notify()


func toggle_fullscreen() -> void:
	set_fullscreen(not is_fullscreen())


func is_fullscreen() -> bool:
	var mode := DisplayServer.window_get_mode()
	return mode == DisplayServer.WINDOW_MODE_FULLSCREEN or mode == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN


func _apply_display() -> void:
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED)


func _save_and_notify() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("audio", "master_volume", master_volume)
	cfg.set_value("controls", "mouse_sensitivity", mouse_sensitivity)
	cfg.set_value("controls", "invert_y", invert_y)
	cfg.set_value("controls", "camera_mode", camera_mode)
	cfg.set_value("controls", "controls_hint_seen", controls_hint_seen)
	cfg.set_value("display", "fullscreen", fullscreen)
	cfg.save(PATH)
	changed.emit()
