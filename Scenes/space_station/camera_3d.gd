extends Camera3D

@export var target: Node3D

# Limits are wide open for now. Tighten them later once it works.
@export var min_x: float = -40.0
@export var max_x: float = 40.0
@export var min_z: float = -40.0
@export var max_z: float = 40.0

@export var camera_height: float = 12.0
@export var camera_distance: float = 12.0
@export var aim_height: float = 3.0
@export_range(-90.0, 90.0) var yaw_degrees: float = 0.0
## Kako hitro kamera dohiti igralca (večje = hitreje, 0 = brez glajenja).
@export var follow_speed: float = 6.0

var _initialized := false
var _look_point := Vector3.ZERO


func _process(delta: float) -> void:
	if target == null:
		return

	var target_pos := target.global_position

	var offset := Vector3(0.0, camera_height, camera_distance)
	offset = offset.rotated(Vector3.UP, deg_to_rad(yaw_degrees))

	var cam_pos := target_pos + offset
	cam_pos.x = clampf(cam_pos.x, min_x, max_x)
	cam_pos.z = clampf(cam_pos.z, min_z, max_z)
	var look := target_pos + Vector3(0.0, aim_height, 0.0)

	if not _initialized or follow_speed <= 0.0:
		_initialized = true
		global_position = cam_pos
		_look_point = look
	else:
		var w := 1.0 - exp(-follow_speed * delta)
		global_position = global_position.lerp(cam_pos, w)
		_look_point = _look_point.lerp(look, w)

	look_at(_look_point, Vector3.UP)
