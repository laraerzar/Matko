extends Camera3D

@export var target: Node3D

@export var min_x: float = -10.0
@export var max_x: float = 10.0
@export var min_z: float = -10.0
@export var max_z: float = 10.0

@export var camera_height: float = 8.0
@export var camera_distance: float = 8.0
## Kako hitro kamera dohiti igralca (večje = hitreje, 0 = brez glajenja).
@export var follow_speed: float = 6.0

var _initialized := false
var _look_point := Vector3.ZERO


func _process(delta: float) -> void:
	if target == null:
		return

	var target_pos := target.global_position

	var cam_pos := Vector3(
		clampf(target_pos.x, min_x, max_x),
		target_pos.y + camera_height,
		clampf(target_pos.z + camera_distance, min_z, max_z)
	)

	if not _initialized or follow_speed <= 0.0:
		_initialized = true
		global_position = cam_pos
		_look_point = target_pos
	else:
		var w := 1.0 - exp(-follow_speed * delta)
		global_position = global_position.lerp(cam_pos, w)
		_look_point = _look_point.lerp(target_pos, w)

	look_at(_look_point, Vector3.UP)
