extends CharacterBody3D
## Igralec (Matko).
## Gibanje: WASD / puščice, Presledek = skok.
## Kamera: krožeča kamera (desni klik + miška), glej Scripts/Polish/camera_rig.gd.
## Javni API ostaja enak: set_frozen(bool), izvoženi parametri, $Matko, $Matko/AnimationPlayer.

const CameraRig := preload("res://Scripts/Polish/camera_rig.gd")

@export var camera_relative_movement: bool = false

@export var speed: float = 6.2
@export var turn_speed: float = 12.0
@export var gravity: float = 20.0
## Kako hitro Matko pospeši / se ustavi (enote/s²) – gladko gibanje.
@export var acceleration: float = 30.0
@export var deceleration: float = 40.0

@export_group("Polish")
## Krožeča kamera okoli igralca (prevzame pogled kamere iz scene).
@export var orbit_camera: bool = true
@export var can_jump: bool = true
@export var jump_velocity: float = 8.0
@export_range(0.0, 1.0) var air_control: float = 0.55

@onready var model: Node3D = $Matko
@onready var anim: AnimationPlayer = $Matko/AnimationPlayer

const COYOTE_TIME := 0.12
const JUMP_BUFFER := 0.12

var idle_anim: String = ""
var run_anim: String = ""
var jump_anim: String = ""

var rig: CameraRig = null

var _coyote := 0.0
var _jump_buffer := 0.0
var _jump_block := 0.0
var _space_was_down := false
var _was_on_floor := true
var _air_time := 0.0
var _lean := 0.0
var _model_base_scale := Vector3.ONE
var _squash_tween: Tween
var _land_dust: CPUParticles3D
var _run_dust: CPUParticles3D

# Zvoki: koraki, skok, pristanek
const STEP_SOUNDS := [
	"res://Assets/Audio/impactMetal_000.ogg",
	"res://Assets/Audio/impactMetal_001.ogg",
	"res://Assets/Audio/impactMetal_002.ogg",
	"res://Assets/Audio/impactMetal_003.ogg",
	"res://Assets/Audio/impactMetal_004.ogg",
]
const STEP_INTERVAL := 0.36
var _step_streams: Array[AudioStream] = []
var _step_player: AudioStreamPlayer
var _jump_player: AudioStreamPlayer
var _land_player: AudioStreamPlayer
var _step_timer := 0.0


func _ready() -> void:
	idle_anim = _find_anim("idle")
	run_anim = _find_anim("run")
	jump_anim = _find_anim("jump")
	for anim_name in [idle_anim, run_anim]:
		if anim_name != "":
			anim.get_animation(anim_name).loop_mode = Animation.LOOP_LINEAR
	_play(idle_anim)

	_model_base_scale = model.scale
	collision_mask = collision_mask | (1 << 4)  # nevidne varnostne stene (plast 5)
	_land_dust = _make_dust(true)
	add_child(_land_dust)
	_run_dust = _make_dust(false)
	add_child(_run_dust)

	_setup_sounds()

	if orbit_camera:
		rig = CameraRig.new()
		rig.player = self
		add_child(rig)


# ---------- vnos ----------

func _read_input() -> Vector2:
	var input := Vector2.ZERO
	if Input.is_action_pressed("ui_left") or Input.is_physical_key_pressed(KEY_A):
		input.x -= 1.0
	if Input.is_action_pressed("ui_right") or Input.is_physical_key_pressed(KEY_D):
		input.x += 1.0
	if Input.is_action_pressed("ui_up") or Input.is_physical_key_pressed(KEY_W):
		input.y -= 1.0
	if Input.is_action_pressed("ui_down") or Input.is_physical_key_pressed(KEY_S):
		input.y += 1.0
	# Gamepad – leva palica
	var stick := Vector2(Input.get_joy_axis(0, JOY_AXIS_LEFT_X), Input.get_joy_axis(0, JOY_AXIS_LEFT_Y))
	if stick.length() > 0.2:
		input += stick
	return input.limit_length(1.0)


## Smer brez kamere (podrazredi, npr. player_rotated, jo lahko prepišejo).
func _input_to_direction(input: Vector2) -> Vector3:
	return Vector3(input.x, 0.0, input.y)


func _get_direction(input: Vector2) -> Vector3:
	if rig != null and rig.is_active():
		return rig.flat_basis() * Vector3(input.x, 0.0, input.y)

	var direction := _input_to_direction(input)
	if camera_relative_movement:
		var camera := get_viewport().get_camera_3d()
		if camera != null:
			var forward := -camera.global_transform.basis.z
			forward.y = 0.0
			forward = forward.normalized()
			var right := camera.global_transform.basis.x
			right.y = 0.0
			right = right.normalized()
			direction = (right * input.x + forward * -input.y).limit_length(1.0)
	return direction


# ---------- fizika ----------

func _physics_process(delta: float) -> void:
	var input := _read_input()
	var direction := _get_direction(input)
	var on_floor := is_on_floor()

	var max_speed := speed

	# Gladko pospeševanje in ustavljanje
	var target_velocity := direction * max_speed
	var rate := acceleration if direction != Vector3.ZERO else deceleration
	if not on_floor:
		rate *= air_control
	velocity.x = move_toward(velocity.x, target_velocity.x, rate * delta)
	velocity.z = move_toward(velocity.z, target_velocity.z, rate * delta)

	# Skok (coyote time + jump buffer)
	var space_down := Input.is_physical_key_pressed(KEY_SPACE) or Input.is_joy_button_pressed(0, JOY_BUTTON_A)
	var jump_pressed := space_down and not _space_was_down
	_space_was_down = space_down
	_jump_block = maxf(_jump_block - delta, 0.0)
	_jump_buffer = JUMP_BUFFER if jump_pressed else maxf(_jump_buffer - delta, 0.0)
	_coyote = COYOTE_TIME if on_floor else maxf(_coyote - delta, 0.0)

	if on_floor:
		velocity.y = 0.0
	else:
		# Hitrejše padanje in krajši skok, če spustiš tipko -> "tesen" občutek
		var g := gravity
		if velocity.y < 0.0:
			g *= 1.5
		elif not space_down:
			g *= 2.0
		velocity.y -= g * delta

	if can_jump and _jump_block <= 0.0 and _jump_buffer > 0.0 and _coyote > 0.0:
		velocity.y = jump_velocity
		_jump_buffer = 0.0
		_coyote = 0.0
		_on_jump()

	var fall_speed := -velocity.y
	move_and_slide()

	on_floor = is_on_floor()
	if on_floor and not _was_on_floor and _air_time > 0.15:
		_on_land(fall_speed)
	_air_time = 0.0 if on_floor else _air_time + delta
	_was_on_floor = on_floor

	_update_visuals(direction, delta)


func _update_visuals(direction: Vector3, delta: float) -> void:
	var planar_speed := Vector2(velocity.x, velocity.z).length()

	# Obračanje + rahel nagib v zavoj
	var turn := 0.0
	if direction != Vector3.ZERO:
		var target_angle := atan2(direction.x, direction.z)
		turn = angle_difference(model.rotation.y, target_angle)
		model.rotation.y = lerp_angle(model.rotation.y, target_angle, 1.0 - exp(-turn_speed * delta))
	var target_lean := clampf(-turn * 0.35, -0.22, 0.22) * clampf(planar_speed / speed, 0.0, 1.0)
	_lean = lerpf(_lean, target_lean, 1.0 - exp(-10.0 * delta))
	model.rotation.z = _lean

	# Animacije. Animacije skoka iz modela NE uporabljamo: premika kosti, ki jih
	# hoja in mirovanje ne poznata, zato je po skoku poza ostala "zataknjena"
	# (pogled navzdol, noge skozi tla). V zraku le upočasnimo hojo.
	var airborne := not is_on_floor() and _air_time > 0.1
	if planar_speed > 0.5:
		_play(run_anim)
		anim.speed_scale = 0.45 if airborne else clampf(planar_speed / speed, 0.6, 1.3)
	else:
		_play(idle_anim)
		anim.speed_scale = 1.0

	# Koraki
	if is_on_floor() and planar_speed > 1.0:
		_step_timer -= delta * clampf(planar_speed / speed, 0.6, 1.3)
		if _step_timer <= 0.0:
			_step_timer = STEP_INTERVAL
			_play_step()
	else:
		_step_timer = 0.08


func _on_jump() -> void:
	_squash(Vector3(0.97, 1.04, 0.97), 0.2)
	# Tih "odriv" z nogami namesto risankastega zvoka
	if _jump_player != null and not _step_streams.is_empty():
		_jump_player.stream = _step_streams[randi() % _step_streams.size()]
		_jump_player.pitch_scale = randf_range(0.72, 0.8)
		_jump_player.play()


func _on_land(fall_speed: float) -> void:
	var k := clampf(fall_speed / 14.0, 0.03, 0.1)
	_squash(Vector3(1.0 + k * 0.5, 1.0 - k, 1.0 + k * 0.5), 0.25)
	if fall_speed > 9.0:
		_land_dust.restart()
	if _land_player != null:
		_land_player.volume_db = lerpf(-22.0, -14.0, (k - 0.03) / 0.07)
		_land_player.pitch_scale = randf_range(0.7, 0.8)
		_land_player.play()


func _setup_sounds() -> void:
	for path in STEP_SOUNDS:
		if ResourceLoader.exists(path):
			_step_streams.append(load(path))
	if not _step_streams.is_empty():
		_step_player = AudioStreamPlayer.new()
		_step_player.volume_db = -24.0
		_step_player.max_polyphony = 2
		add_child(_step_player)
		_land_player = AudioStreamPlayer.new()
		_land_player.stream = _step_streams[2 % _step_streams.size()]
		add_child(_land_player)
		_jump_player = AudioStreamPlayer.new()
		_jump_player.volume_db = -19.0
		add_child(_jump_player)


func _play_step() -> void:
	if _step_player == null:
		return
	_step_player.stream = _step_streams[randi() % _step_streams.size()]
	_step_player.pitch_scale = randf_range(0.85, 1.05)
	_step_player.play()


func _squash(factor: Vector3, time: float) -> void:
	if _squash_tween != null and _squash_tween.is_valid():
		_squash_tween.kill()
	model.scale = _model_base_scale * factor
	_squash_tween = create_tween()
	_squash_tween.tween_property(model, "scale", _model_base_scale, time) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _make_dust(burst: bool) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	var mesh := SphereMesh.new()
	mesh.radius = 0.12
	mesh.height = 0.24
	mesh.radial_segments = 6
	mesh.rings = 3
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mesh.material = mat
	p.mesh = mesh
	p.position = Vector3(0, 0.1, 0)
	p.local_coords = false
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.35
	p.direction = Vector3.UP
	p.spread = 80.0
	p.gravity = Vector3(0, 0.6, 0)
	p.damping_min = 2.0
	p.damping_max = 3.0
	p.scale_amount_min = 0.7
	p.scale_amount_max = 1.4
	var curve := Curve.new()
	curve.add_point(Vector2(0.0, 0.6))
	curve.add_point(Vector2(0.3, 1.0))
	curve.add_point(Vector2(1.0, 0.0))
	p.scale_amount_curve = curve
	var ramp := Gradient.new()
	ramp.set_color(0, Color(0.95, 0.93, 1.0, 0.55))
	ramp.set_color(1, Color(0.95, 0.93, 1.0, 0.0))
	p.color_ramp = ramp
	if burst:
		p.one_shot = true
		p.emitting = false
		p.amount = 14
		p.lifetime = 0.6
		p.explosiveness = 0.95
		p.initial_velocity_min = 1.5
		p.initial_velocity_max = 3.0
	else:
		p.emitting = false
		p.amount = 10
		p.lifetime = 0.5
		p.initial_velocity_min = 0.4
		p.initial_velocity_max = 1.0
	return p


# ---------- animacije ----------

func _play(anim_name: String) -> void:
	if anim_name != "" and anim.current_animation != anim_name:
		anim.play(anim_name, 0.15)


func _find_anim(keyword: String) -> String:
	for anim_name in anim.get_animation_list():
		if String(anim_name).to_lower().ends_with("|" + keyword):
			return anim_name
	return ""


func set_frozen(frozen: bool) -> void:
	set_physics_process(not frozen)
	if frozen:
		velocity = Vector3.ZERO
		anim.speed_scale = 1.0
		_lean = 0.0
		model.rotation.z = 0.0
		if _run_dust != null:
			_run_dust.emitting = false
		_play(idle_anim)
	else:
		# Presledek, ki je zaprl dialog, naj ne sproži skoka.
		_jump_block = 0.25
		_space_was_down = true
