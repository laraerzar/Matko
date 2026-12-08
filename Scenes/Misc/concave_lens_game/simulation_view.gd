extends "res://Scenes/Misc/convex_lens_game/simulation_view.gd"

const RAY_COLOR := Color("#ffff00")
const VIRTUAL_COLOR := Color("#7ec8f4")
const MARKER_COLOR := Color("#a3adbf")


func _draw_lens(center: Vector2, height: float, width: float) -> void:
	const SEGMENTS := 24
	var points := PackedVector2Array()
	for i in range(SEGMENTS + 1):
		var t := float(i) / SEGMENTS
		var edge := cos(PI * t)
		var half_width := lerpf(1.5, width * 0.5, edge * edge)
		points.append(center + Vector2(half_width, (t - 0.5) * height))

	for i in range(SEGMENTS, -1, -1):
		var point := points[i]
		points.append(Vector2(2.0 * center.x - point.x, point.y))

	draw_colored_polygon(points, Color("#244c72"))
	points.append(points[0])
	draw_polyline(points, VIRTUAL_COLOR, 2.0, true)


func _draw() -> void:
	var center := size * 0.5
	var lens_height := size.y / 3.0
	var object_height := lens_height * 0.4
	var object_base := center + Vector2(-do * CM_TO_PIXELS, 0)
	var object_tip := object_base + Vector2(0, -object_height)
	var parallel_hit := center + Vector2(0, -object_height)
	var near_focus := center + Vector2(f * CM_TO_PIXELS, 0)
	var ray_length := minf(center.x - 16.0, absf(f) * CM_TO_PIXELS * 1.8)

	var image_distance := 1.0 / (1.0 / f - 1.0 / do)
	var magnification := -image_distance / do
	var image_base := center + Vector2(image_distance * CM_TO_PIXELS, 0)
	var image_tip := image_base + Vector2(0, -object_height * magnification)
	var marker := center + Vector2(di * CM_TO_PIXELS, 0)

	draw_dashed_line(Vector2(0, center.y), Vector2(size.x, center.y), Color("#777777"), 1.0)
	draw_dashed_line(marker - Vector2(0, lens_height * 0.65), marker + Vector2(0, lens_height * 0.65), MARKER_COLOR, 2.0)
	_draw_lens(center, lens_height, 24.0)

	# The parallel ray diverges as if it came from the near focal point.
	var parallel_slope := (parallel_hit.y - near_focus.y) / (parallel_hit.x - near_focus.x)
	var center_slope := (center.y - object_tip.y) / (center.x - object_tip.x)
	draw_line(object_tip, parallel_hit, RAY_COLOR, 2.0, true)
	draw_line(parallel_hit, parallel_hit + Vector2(ray_length, parallel_slope * ray_length), RAY_COLOR, 2.0, true)
	draw_line(object_tip, center + Vector2(ray_length, center_slope * ray_length), RAY_COLOR, 2.0, true)

	# Trace the outgoing rays backwards to the virtual image.
	draw_dashed_line(parallel_hit, image_tip, VIRTUAL_COLOR, 2.0)
	draw_dashed_line(center, image_tip, VIRTUAL_COLOR, 2.0)
	_draw_arrow(object_base, object_tip, 9.0, Color("#eef3ff"), 3.0)
	if is_equal_approx(di, image_distance):
		_draw_arrow(image_base, image_tip, 5.0, VIRTUAL_COLOR, 3.0)
