extends "res://Scenes/player.gd"
## Igralec za planet števil. Kamera tu gleda iz nasprotne smeri,
## zato je smer brez krožeče kamere obrnjena. S krožečo kamero
## (orbit_camera = true) se gibanje samodejno ravna po kameri.


func _input_to_direction(input: Vector2) -> Vector3:
	return Vector3(-input.x, 0.0, -input.y)
