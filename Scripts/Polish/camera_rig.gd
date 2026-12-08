extends Node3D
## Kamera, ki kroži okoli igralca (third-person).
##   miška               -> vrtenje (kazalec skrit; v nastavitvah: ali samo z desnim klikom)
##   kolesce miške       -> približaj / oddalji
##   desna palica (gamepad) -> vrtenje
## Ob zagonu prevzame kot, razdaljo in FOV od obstoječe kamere v sceni,
## zato vsaka scena začne s pogledom, kot ga je naredil avtor scene.
## SpringArm3D zazna ovire; kamera se jim hitro (a ne sunkovito) umakne
## in se počasi vrne, ko je pot prosta. Sledenje igralcu je v _physics_process,
## da se lik na monitorjih z več kot 60 Hz ne trese.

const UiKit := preload("res://Scripts/Polish/ui_kit.gd")

var player: CharacterBody3D

var pivot_height := 2.0
var min_distance := 3.5
var max_distance := 18.0
var min_pitch := deg_to_rad(-75.0)
var max_pitch := deg_to_rad(-4.0)
var base_sensitivity := 0.0035
const CAMERA_COLLISION_MASK := 1  # nevidne varnostne stene so na drugi plasti

var yaw := 0.0
var pitch := deg_to_rad(-25.0)
var distance := 10.0
var _target_yaw := 0.0
var _target_pitch := deg_to_rad(-25.0)
var _target_distance := 10.0

var _cam_len := 10.0
var _orbiting := false
var _captured := false  # kazalec smo skrili mi (način "vedno")
var _since_manual := 10.0
var _active := false
var _unfrozen_time := 0.0

var _pitch_node: Node3D
var _arm: SpringArm3D
var camera: Camera3D


func _ready() -> void:
	top_level = true
	_pitch_node = Node3D.new()
	add_child(_pitch_node)

	_arm = SpringArm3D.new()
	var shape := SphereShape3D.new()
	shape.radius = 0.4
	_arm.shape = shape
	_arm.margin = 0.25
	_arm.collision_mask = CAMERA_COLLISION_MASK
	_arm.add_excluded_object(player.get_rid())
	_pitch_node.add_child(_arm)

	# Kamera NI otrok SpringArm-a: razdaljo do ovire gladimo sami
	camera = Camera3D.new()
	_pitch_node.add_child(camera)

	global_position = _pivot()
	_apply()

	# Počakaj, da kamere v sceni dobijo svoj položaj, potem jih prevzemi.
	await get_tree().process_frame
	await get_tree().process_frame
	if is_inside_tree():
		_take_over_scene_camera()


func _pivot() -> Vector3:
	var s := player.global_transform.basis.get_scale().y
	return player.global_position + Vector3.UP * pivot_height * s


func _take_over_scene_camera() -> void:
	var scene_cam := get_viewport().get_camera_3d()
	if scene_cam != null and scene_cam != camera:
		var offset := scene_cam.global_position - _pivot()
		var length := offset.length()
		if length > 0.5:
			distance = clampf(length, min_distance, max_distance)
			yaw = atan2(offset.x, offset.z)
			pitch = clampf(-asin(clampf(offset.y / length, -1.0, 1.0)), min_pitch, max_pitch)
		camera.fov = clampf(scene_cam.fov, 40.0, 70.0)
		camera.near = scene_cam.near
		camera.far = scene_cam.far
		camera.environment = scene_cam.environment
		camera.attributes = scene_cam.attributes
		camera.cull_mask = scene_cam.cull_mask
	_target_yaw = yaw
	_target_pitch = pitch
	_target_distance = distance
	_cam_len = distance
	global_position = _pivot()
	_apply()
	camera.position = Vector3(0.0, 0.0, _cam_len)
	camera.make_current()
	_active = true
	_setup_character_lights()


# ---------- svetloba za lik ----------
# Kot v pravih igrah: dodatni luči, ki svetita SAMO na like (posebna
# "render plast", ki jo ScenePolish da vsem modelom s skeletom – Matku in NPC-jem).
# Ena sveti iz smeri kamere (fill), druga od zadaj (rim) za lep obris.

const CHARACTER_LAYER := 1 << 19

func _setup_character_lights() -> void:
	var model := player.get_node_or_null("Matko")
	if model == null:
		return
	for node in model.find_children("*", "GeometryInstance3D", true, false):
		var gi := node as GeometryInstance3D
		gi.layers = gi.layers | CHARACTER_LAYER

	var fill := DirectionalLight3D.new()
	fill.light_cull_mask = CHARACTER_LAYER
	fill.light_color = Color(1.0, 0.95, 0.88)
	fill.light_energy = 0.45
	fill.light_specular = 0.2
	fill.shadow_enabled = false
	fill.rotation_degrees = Vector3(-25.0, 20.0, 0.0)
	camera.add_child(fill)

	var rim := DirectionalLight3D.new()
	rim.light_cull_mask = CHARACTER_LAYER
	rim.light_color = Color(0.55, 0.85, 1.0)
	rim.light_energy = 0.9
	rim.light_specular = 0.6
	rim.shadow_enabled = false
	rim.rotation_degrees = Vector3(-30.0, 160.0, 0.0)
	camera.add_child(rim)


func _apply() -> void:
	rotation = Vector3(0.0, yaw, 0.0)
	_pitch_node.rotation.x = pitch
	_arm.spring_length = distance


## Smer "naprej" kamere na tleh – za gibanje glede na kamero.
func flat_basis() -> Basis:
	return Basis(Vector3.UP, yaw)


func is_active() -> bool:
	return _active and camera.current


func _is_frozen() -> bool:
	return not player.is_physics_processing()


func _process(delta: float) -> void:
	if not _active or not is_instance_valid(player):
		return

	_update_capture()

	var frozen := _is_frozen()
	if frozen:
		_unfrozen_time = 0.0
		if _orbiting:
			_set_orbiting(false)
	else:
		_unfrozen_time += delta
		if _unfrozen_time > 0.8 and not Settings.camera_hint_shown:
			Settings.camera_hint_shown = true
			_show_hint()

	_since_manual += delta

	# Gamepad – desna palica
	if not frozen:
		var stick := Vector2(Input.get_joy_axis(0, JOY_AXIS_RIGHT_X), Input.get_joy_axis(0, JOY_AXIS_RIGHT_Y))
		if stick.length() > 0.2:
			_target_yaw -= stick.x * 2.6 * delta
			_target_pitch = clampf(_target_pitch - stick.y * 1.8 * delta, min_pitch, max_pitch)
			_since_manual = 0.0

	# (Samodejnega poravnavanja za igralcem ni več: ker je gibanje glede na kamero,
	# je pri diagonalni hoji Matka vrtelo v krogu.)

	var w := 1.0 - exp(-18.0 * delta)
	yaw = lerp_angle(yaw, _target_yaw, w)
	pitch = lerpf(pitch, _target_pitch, w)
	distance = lerpf(distance, _target_distance, 1.0 - exp(-8.0 * delta))
	_apply()

	# Ovire: hitro naprej (da ne gremo skozi steno), počasi nazaj
	var hit := minf(_arm.get_hit_length(), distance)
	if hit < _cam_len:
		_cam_len = lerpf(_cam_len, hit, 1.0 - exp(-30.0 * delta))
	else:
		_cam_len = lerpf(_cam_len, hit, 1.0 - exp(-3.0 * delta))
	camera.position = Vector3(0.0, 0.0, maxf(_cam_len, 0.9))


func _physics_process(delta: float) -> void:
	if not _active or not is_instance_valid(player):
		return
	# Sledenje v istem ritmu kot fizika igralca -> brez tresenja.
	# Vodoravno tesno, navpično mehkeje (skoki ne tresejo slike).
	var p := _pivot()
	var gp := global_position
	gp.x = lerpf(gp.x, p.x, 1.0 - exp(-20.0 * delta))
	gp.z = lerpf(gp.z, p.z, 1.0 - exp(-20.0 * delta))
	gp.y = lerpf(gp.y, p.y, 1.0 - exp(-6.0 * delta))
	global_position = gp


# _input (ne _unhandled_input), ker imajo nekatere scene čez cel zaslon UI,
# ki bi sicer "pojedel" desni klik.
func _input(event: InputEvent) -> void:
	if not _active or not camera.current:
		return
	var always := Settings.camera_mode == "always"
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_RIGHT:
			if not always:
				_set_orbiting(mb.pressed and not _is_frozen())
		elif mb.pressed and not _is_frozen():
			if mb.button_index == MOUSE_BUTTON_WHEEL_UP:
				_target_distance = clampf(_target_distance * 0.9, min_distance, max_distance)
			elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
				_target_distance = clampf(_target_distance * 1.1, min_distance, max_distance)
	elif event is InputEventMouseMotion:
		if always:
			if not (_captured and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED):
				return
		else:
			if not _orbiting:
				return
			if not Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):
				_set_orbiting(false)
				return
		var motion := (event as InputEventMouseMotion).relative
		var sens := base_sensitivity * Settings.mouse_sensitivity
		var invert := -1.0 if Settings.invert_y else 1.0
		_target_yaw -= motion.x * sens
		_target_pitch = clampf(_target_pitch - motion.y * sens * invert, min_pitch, max_pitch)
		_since_manual = 0.0


## Način "vedno": med hojo je kazalec skrit in kamera sledi miški.
## Ko se odpre karkoli z vmesnikom (dialog, uganka, tabla, izbira leta,
## pavza, mini igra), je Matko zamrznjen – takrat kazalec spet pokažemo.
func _update_capture() -> void:
	var want := Settings.camera_mode == "always" and _active and camera.current \
		and not _is_frozen() and not get_tree().paused and DisplayServer.window_is_focused()
	if want:
		if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		_captured = true
	elif _captured:
		_captured = false
		if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _exit_tree() -> void:
	# Ob menjavi scene (npr. v mini igro) mora biti kazalec spet viden
	if _captured or _orbiting:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _set_orbiting(on: bool) -> void:
	if on == _orbiting:
		return
	_orbiting = on
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if on else Input.MOUSE_MODE_VISIBLE
	if on:
		_since_manual = 0.0


# ---------- namig za kontrole (enkrat na sejo) ----------

func _show_hint() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 50
	add_child(layer)

	var panel := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.04, 0.05, 0.13, 0.85)
	sb.border_color = Color(0.3, 0.8, 0.95, 0.35)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(12)
	sb.content_margin_left = 18
	sb.content_margin_right = 18
	sb.content_margin_top = 10
	sb.content_margin_bottom = 10
	panel.add_theme_stylebox_override("panel", sb)
	panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	panel.offset_top = -40
	panel.offset_bottom = -40
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(panel)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 22)
	panel.add_child(row)
	row.add_child(UiKit.key_hint("Miška" if Settings.camera_mode == "always" else "Desni klik + miška", "vrtenje kamere"))
	row.add_child(UiKit.key_hint("Kolesce", "približaj"))
	row.add_child(UiKit.key_hint("Presledek", "skok"))

	panel.modulate.a = 0.0
	var t := create_tween()
	t.tween_property(panel, "modulate:a", 1.0, 0.5)
	t.tween_interval(6.0)
	t.tween_property(panel, "modulate:a", 0.0, 0.8)
	t.tween_callback(layer.queue_free)
