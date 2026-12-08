extends Panel

var n1 := 1.5
var n2 := 1.0
var alpha := 45.0

func set_state(new_n1: float, new_n2: float, new_alpha: float):
	n1 = new_n1
	n2 = new_n2
	alpha = new_alpha
	queue_redraw()
	
func _draw() -> void:
	var sin_beta = sin(deg_to_rad(alpha)) * n1 / n2
	var beta := asin(sin_beta)
	
	var border_y = size.y / 2
	
	# draw the border
	draw_line(
		Vector2(0, border_y),
		Vector2(size.x, border_y),
		Color("#0088FF"),
		3.0
	)
	
	# draw the normal
	draw_dashed_line(
		Vector2(size.x / 2, 0),
		Vector2(size.x / 2, size.y),
		Color("#777777", 0.5),
		3.0,
	)
	
	var middle = Vector2(size.x / 2, size.y / 2)
	
	# draw the incoming laser
	var laser_incoming = Vector2(0, size.y / 2).rotated(deg_to_rad(alpha))
	var laser_incoming_start = middle + laser_incoming
	
	draw_line(
		laser_incoming_start,
		middle,
		Color("#FF0000"),
		2.0
	)
	
	# draw the reflected laser
	var laser_reflected = Vector2(0, size.y / 2).rotated(deg_to_rad(-alpha))
	var laser_reflected_start = middle + laser_reflected
	if sin_beta <= 1.0:
		draw_dashed_line(
			laser_reflected_start,
			middle,
			Color("#FF0000", 0.5),
			2.0
		)
	else:
		draw_line(
			laser_reflected_start,
			middle,
			Color("#FF0000", 0.5),
			2.0
		)
	
	# draw refracted laser
	if sin_beta <= 1.0:
		var laser_refracted = Vector2(0, -size.y / 2).rotated(beta)
		var laser_refracted_start = middle + laser_refracted
		draw_dashed_line(
			laser_refracted_start,
			middle,
			Color("#FF0000", 0.5),
			2.0
		)
	
