extends Control
## Tri zvezdice za oceno (1–3). Prazne so obrisi, osvojene se ena za drugo "napihnejo".

const WARM := Color("ffd166")
const EMPTY := Color(1, 1, 1, 0.12)
const OUTLINE := Color(1, 1, 1, 0.35)
const POP_SOUND := "res://Assets/Audio/pepSound2.ogg"

var count := 3
var _fill: Array[float] = [0.0, 0.0, 0.0]
var _sound: AudioStreamPlayer


func _ready() -> void:
	custom_minimum_size = Vector2(320, 110)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if ResourceLoader.exists(POP_SOUND):
		_sound = AudioStreamPlayer.new()
		_sound.stream = load(POP_SOUND)
		_sound.volume_db = -6.0
		add_child(_sound)


func play() -> void:
	for i in count:
		await get_tree().create_timer(0.35).timeout
		if not is_inside_tree():
			return
		if _sound != null:
			_sound.pitch_scale = 1.0 + i * 0.15
			_sound.play()
		var t := create_tween()
		t.tween_method(_set_fill.bind(i), 0.0, 1.0, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _set_fill(value: float, index: int) -> void:
	_fill[index] = value
	queue_redraw()


func _draw() -> void:
	var c := size / 2.0
	var spacing := 100.0
	for i in 3:
		var big := i == 1
		var radius := 46.0 if big else 36.0
		var pos := c + Vector2((i - 1) * spacing, -8.0 if big else 6.0)
		var pts := _star_points(radius)
		draw_set_transform(pos, 0.0, Vector2.ONE)
		draw_colored_polygon(pts, EMPTY)
		var closed := pts.duplicate()
		closed.append(pts[0])
		draw_polyline(closed, OUTLINE, 2.0, true)
		if _fill[i] > 0.0:
			draw_set_transform(pos, 0.0, Vector2.ONE * _fill[i])
			draw_colored_polygon(pts, WARM)
			draw_polyline(closed, Color(1.0, 0.95, 0.7), 2.5, true)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _star_points(radius: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for k in 10:
		var r := radius if k % 2 == 0 else radius * 0.46
		var a := -PI / 2.0 + k * PI / 5.0
		pts.append(Vector2(cos(a), sin(a)) * r)
	return pts
