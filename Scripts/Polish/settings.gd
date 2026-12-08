extends Node
## Nastavitve igre, shranjene v user://settings.cfg.
## Autoload: Settings

signal changed
## Spremenila se je kakovost grafike (ScenePolish in scene s svojim SubViewportom
## se poslušajo in ponovno nastavijo okolje).
signal graphics_changed

const PATH := "user://settings.cfg"

var master_volume := 1.0
var mouse_sensitivity := 1.0
var invert_y := false
## "always" = kamera vedno sledi miški (kazalec skrit), "rmb" = samo z desnim klikom
var camera_mode := "always"
var fullscreen := false
## Kakovost grafike: "low", "medium", "high". Ob prvem zagonu izberemo samodejno.
var graphics := ""

const GRAPHICS_LEVELS := ["low", "medium", "high"]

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
		graphics = str(cfg.get_value("display", "graphics", graphics))
	if not graphics in GRAPHICS_LEVELS:
		graphics = _detect_graphics()
	_apply_graphics()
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


# ---------- grafika ----------

func set_graphics(value: String) -> void:
	if not value in GRAPHICS_LEVELS or value == graphics:
		return
	graphics = value
	_apply_graphics()
	_save_and_notify()
	graphics_changed.emit()


## Vrednost glede na kakovost: q(nizka, srednja, visoka)
func q(low: Variant, medium: Variant, high: Variant) -> Variant:
	match graphics:
		"low":
			return low
		"medium":
			return medium
	return high


## Integrirana grafika (šolski računalniki, prenosniki) → nizka, sicer visoka.
func _detect_graphics() -> String:
	match RenderingServer.get_video_adapter_type():
		RenderingDevice.DEVICE_TYPE_DISCRETE_GPU:
			return "high"
		RenderingDevice.DEVICE_TYPE_INTEGRATED_GPU, RenderingDevice.DEVICE_TYPE_CPU:
			return "low"
	return "medium"


## Globalne nastavitve upodabljanja + glavni viewport.
##            nizka            srednja           visoka
## ločljivost 77 % (FSR 1)      100 %             100 %
## glajenje   FXAA              MSAA 2x           MSAA 4x
## sence      2048, trde-mehke  4096, mehke       4096, zelo mehke
## SSAO       izklop            pol ločljivosti   polna ločljivost
## SSIL       izklop            izklop            vklop
func _apply_graphics() -> void:
	apply_viewport(get_tree().root)
	RenderingServer.directional_shadow_atlas_set_size(q(2048, 4096, 4096), true)
	RenderingServer.directional_soft_shadow_filter_set_quality(q(
		RenderingServer.SHADOW_QUALITY_SOFT_VERY_LOW,
		RenderingServer.SHADOW_QUALITY_SOFT_LOW,
		RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM))
	RenderingServer.positional_soft_shadow_filter_set_quality(q(
		RenderingServer.SHADOW_QUALITY_HARD,
		RenderingServer.SHADOW_QUALITY_SOFT_LOW,
		RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM))
	RenderingServer.environment_set_ssao_quality(q(
		RenderingServer.ENV_SSAO_QUALITY_VERY_LOW,
		RenderingServer.ENV_SSAO_QUALITY_MEDIUM,
		RenderingServer.ENV_SSAO_QUALITY_HIGH), graphics != "high", 0.5, 2, 50.0, 300.0)
	RenderingServer.environment_set_ssil_quality(RenderingServer.ENV_SSIL_QUALITY_MEDIUM, true, 0.5, 2, 50.0, 300.0)
	RenderingServer.environment_glow_set_use_bicubic_upscale(graphics != "low")


## Nastavitve za posamezen viewport (glavno okno ali SubViewport, npr. v glavnem meniju).
func apply_viewport(vp: Viewport) -> void:
	if vp == null:
		return
	vp.msaa_3d = q(Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X)
	vp.screen_space_aa = q(Viewport.SCREEN_SPACE_AA_FXAA, Viewport.SCREEN_SPACE_AA_DISABLED, Viewport.SCREEN_SPACE_AA_DISABLED)
	vp.scaling_3d_mode = q(Viewport.SCALING_3D_MODE_FSR, Viewport.SCALING_3D_MODE_BILINEAR, Viewport.SCALING_3D_MODE_BILINEAR)
	vp.scaling_3d_scale = q(0.77, 1.0, 1.0)
	vp.mesh_lod_threshold = q(4.0, 1.5, 1.0)


func _save_and_notify() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("audio", "master_volume", master_volume)
	cfg.set_value("controls", "mouse_sensitivity", mouse_sensitivity)
	cfg.set_value("controls", "invert_y", invert_y)
	cfg.set_value("controls", "camera_mode", camera_mode)
	cfg.set_value("controls", "controls_hint_seen", controls_hint_seen)
	cfg.set_value("display", "fullscreen", fullscreen)
	cfg.set_value("display", "graphics", graphics)
	cfg.save(PATH)
	changed.emit()
