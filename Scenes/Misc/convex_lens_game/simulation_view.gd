extends Panel

var do := 15.0
var f := 10.0
var di := 15.0

const ANSWER_TOLERANCE_CM := 0.1
const CM_TO_PIXELS := 6

func set_state(new_do: float, new_f: float, new_di: float):
	do = new_do
	f = new_f
	di = new_di
	queue_redraw()

func _draw_lens(center: Vector2, h: float, w: float) -> void:
	var points := PackedVector2Array()
	const SEGMENTS := 24

	# Right edge, from top to bottom.
	for i in range(SEGMENTS + 1):
		var t := float(i) / SEGMENTS
		var y := (t - 0.5) * h
		var x := 1.0 + (w * 0.5 - 1.0) * sin(PI * t)
		points.append(center + Vector2(x, y))

	# Mirror the edge and walk back up the left side.
	for i in range(SEGMENTS, -1, -1):
		var point := points[i]
		points.append(Vector2(2.0 * center.x - point.x, point.y))

	draw_colored_polygon(points, Color("#244c72"))
	points.append(points[0])
	draw_polyline(points, Color("#7ec8f4"), 2.0, true)
	
func _draw_screen(center: Vector2, h: float, w: float) -> void:
	draw_line(
		center - Vector2(0, h / 2),
		center + Vector2(0, h / 2),
		Color("#777777"),
		w
	)
	
func _ray_end(start: Vector2, direction: Vector2) -> Vector2:
	var scale := minf(
		(size.x - start.x) / direction.x,
		(size.y - start.y) / direction.y
	)
	return start + direction * scale

func _draw_arrow(start: Vector2, end: Vector2, head_len: float, color: Color, w: float) -> void:
	draw_line(start, end, color, w)
	var vec = (start - end).normalized() * head_len
	draw_line(end, end + vec.rotated(PI / 4), color, w)
	draw_line(end, end + vec.rotated(-PI / 4), color, w)

func _draw() -> void:
	var middle := Vector2(size.x / 2, size.y / 2)
	var LENS_HEIGHT = size.y / 3
	var OBJ_HEIGHT = LENS_HEIGHT * 0.4
	
	var do_pixels = do * CM_TO_PIXELS
	var f_pixels = f * CM_TO_PIXELS
	var di_pixels = di * CM_TO_PIXELS
	
	# draw axis
	draw_dashed_line(
		Vector2(0, size.y / 2),
		Vector2(size.x, size.y / 2),
		Color("#777777", 0.5),
		2.0
	)
	
	# draw lens
	_draw_lens(middle, size.y / 3, 10)
	
	# draw object
	_draw_arrow(
		middle - Vector2(do_pixels, 0),
		middle - Vector2(do_pixels, OBJ_HEIGHT),
		10,
		Color("#000000"),
		3
	)
	
	# draw rays
	var obj_top = middle + Vector2(-do_pixels, -OBJ_HEIGHT)
	var lens_top := middle + Vector2(0, -OBJ_HEIGHT)
	
	# top ray
	draw_dashed_line(
		obj_top,
		lens_top,
		Color("#ffff00"),
		2.0
	)
	
	var lens_top_to_f := Vector2(f_pixels, OBJ_HEIGHT)
	draw_dashed_line(
		lens_top,
		_ray_end(lens_top, lens_top_to_f),
		Color("#ffff00"),
		2.0
	)
	
	# middle ray
	var obj_top_to_mid = middle - obj_top
	
	draw_dashed_line(
		obj_top,
		_ray_end(obj_top, obj_top_to_mid),
		Color("#ffff00"),
		2.0
	)
	
	# draw screen
	_draw_screen(middle + Vector2(di_pixels, 0), LENS_HEIGHT * 2, 3.0)
