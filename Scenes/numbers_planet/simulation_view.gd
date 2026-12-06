extends Control

const PIXELS_PER_METER: float = 40.0
const PIXELS_PER_NEWTON: float = 4.0

var pos_m: float = 0
var force_N: float = 0.0

func set_state(new_pos_m, new_force_N):
	pos_m = new_pos_m
	force_N = new_force_N
	queue_redraw()

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	pass # Replace with function body.

# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(delta: float) -> void:
	pass
	
func _draw() -> void:
	var track_y: float = size.y - 35.0
	var cart_x: float = 40.0 + pos_m * PIXELS_PER_METER
	var force_len: float = force_N * PIXELS_PER_NEWTON
	
	# draw track
	draw_line(
		Vector2(20.0, track_y),
		Vector2(size.x - 20.0, track_y),
		Color("888888"),
		3.0
	)
	
	# draw cart
	var cart_w: float = 20.0
	var cart_h: float = 20.0
	draw_rect(
		Rect2(
			Vector2(cart_x, track_y - cart_h), 
			Vector2(cart_w, cart_h)
		),
		Color("#223355")
	)
	
	# draw force
	draw_line(
		Vector2(cart_x + 0.5 * cart_w, track_y - 0.5 * cart_h),
		Vector2(cart_x + 0.5 * cart_w + force_len, track_y - 0.5 * cart_h),
		Color("#ff0000"),
		2.0
	)
