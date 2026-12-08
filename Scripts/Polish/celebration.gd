extends CanvasLayer
## Proslave in nagrade (Autoload: Celebration)
##  - planet_completed(id): konfeti + "PLANET OPRAVLJEN!" (GameState.finish_planet jo počaka)
##  - na zaključnem zaslonu doda 1–3 zvezdice glede na število napak in konfete

const UiKit := preload("res://Scripts/Polish/ui_kit.gd")
const StarsView := preload("res://Scripts/Polish/stars_view.gd")
const SUCCESS_SOUND := "res://Assets/Audio/powerUp2.ogg"
const CONFETTI_COLORS := [Color("ffd166"), Color("4cc9f0"), Color("f72585"), Color("80ed99"), Color("b388ff")]

var _sound: AudioStreamPlayer
var _confetti_tex: Texture2D
var _last_scene: Node = null


func _ready() -> void:
	layer = 100
	process_mode = Node.PROCESS_MODE_ALWAYS
	if ResourceLoader.exists(SUCCESS_SOUND):
		_sound = AudioStreamPlayer.new()
		_sound.stream = load(SUCCESS_SOUND)
		_sound.volume_db = -4.0
		add_child(_sound)
	var img := Image.create(8, 4, false, Image.FORMAT_RGBA8)
	img.fill(Color.WHITE)
	_confetti_tex = ImageTexture.create_from_image(img)


func _process(_delta: float) -> void:
	var scene := get_tree().current_scene
	if scene == null or scene == _last_scene:
		return
	_last_scene = scene
	if scene.scene_file_path == GameState.ENDING_SCENE:
		_decorate_ending.call_deferred(scene)


# ---------- planet opravljen ----------

func planet_completed(id: String) -> void:
	_freeze_player()
	var vp := get_viewport().get_visible_rect().size

	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	var dim := ColorRect.new()
	dim.color = Color(0.01, 0.01, 0.05, 1.0)
	dim.modulate.a = 0.0
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(dim)

	# Konfeti: dva "topova" spodaj + dež z vrha
	for side in [-1.0, 1.0]:
		var cannon := _make_confetti(55)
		cannon.position = Vector2(vp.x * 0.5 + side * vp.x * 0.46, vp.y + 10.0)
		cannon.direction = Vector2(-side * 0.35, -1.0)
		cannon.spread = 22.0
		cannon.initial_velocity_min = vp.y * 0.9
		cannon.initial_velocity_max = vp.y * 1.4
		root.add_child(cannon)
		cannon.emitting = true
	var rain := _make_confetti(70)
	rain.position = Vector2(vp.x * 0.5, -20.0)
	rain.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	rain.emission_rect_extents = Vector2(vp.x * 0.5, 10.0)
	rain.direction = Vector2.DOWN
	rain.spread = 15.0
	rain.initial_velocity_min = 80.0
	rain.initial_velocity_max = 220.0
	rain.explosiveness = 0.25
	rain.gravity = Vector2(0, 300)
	root.add_child(rain)
	rain.emitting = true

	# Napis
	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_CENTER)
	box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	box.grow_vertical = Control.GROW_DIRECTION_BOTH
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 4)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(box)

	var caption := UiKit.caption_label("Odlično!", 22)
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(caption)
	var title := UiKit.title_label("PLANET OPRAVLJEN!", 76)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)
	var planet_label := Label.new()
	planet_label.text = GameState.planet_name(id)
	planet_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	planet_label.add_theme_font_override("font", UiKit.display_font(800, 2))
	planet_label.add_theme_font_size_override("font_size", 28)
	box.add_child(planet_label)
	var progress := Label.new()
	progress.text = "Opravljeni planeti: %d / %d" % [GameState.completed_planets.size(), GameState.PLANET_ORDER.size()]
	progress.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	progress.add_theme_font_size_override("font_size", 17)
	progress.modulate = Color(1, 1, 1, 0.75)
	box.add_child(progress)

	if _sound != null:
		_sound.play()

	box.modulate.a = 0.0
	box.scale = Vector2.ONE * 0.6
	await get_tree().process_frame
	box.pivot_offset = box.size / 2.0
	var t := create_tween().set_parallel(true)
	t.tween_property(dim, "modulate:a", 0.45, 0.4)
	t.tween_property(box, "modulate:a", 1.0, 0.25)
	t.tween_property(box, "scale", Vector2.ONE, 0.55).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	await get_tree().create_timer(2.6).timeout

	var out := create_tween().set_parallel(true)
	out.tween_property(box, "modulate:a", 0.0, 0.35)
	out.tween_property(box, "scale", Vector2.ONE * 1.08, 0.35)
	await out.finished
	# Konfeti in zatemnitev ostaneta, dokler se scena ne zamenja
	_cleanup_after_transition(root)


func _cleanup_after_transition(root: Control) -> void:
	await get_tree().create_timer(1.5).timeout
	if is_instance_valid(root):
		var t := create_tween()
		t.tween_property(root, "modulate:a", 0.0, 0.4)
		t.tween_callback(root.queue_free)


func _freeze_player() -> void:
	var scene := get_tree().current_scene
	if scene == null:
		return
	for body in scene.find_children("*", "CharacterBody3D", true, false):
		if body.has_method("set_frozen"):
			body.call("set_frozen", true)


func _make_confetti(amount: int) -> CPUParticles2D:
	var p := CPUParticles2D.new()
	p.texture = _confetti_tex
	p.amount = amount
	p.lifetime = 3.0
	p.one_shot = true
	p.explosiveness = 0.9
	p.gravity = Vector2(0, 900)
	p.damping_min = 40.0
	p.damping_max = 120.0
	p.angle_min = 0.0
	p.angle_max = 360.0
	p.angular_velocity_min = -540.0
	p.angular_velocity_max = 540.0
	p.scale_amount_min = 1.0
	p.scale_amount_max = 2.0

	var colors := Gradient.new()
	colors.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CONSTANT
	colors.offsets = PackedFloat32Array([0.0, 0.2, 0.4, 0.6, 0.8])
	colors.colors = PackedColorArray(CONFETTI_COLORS)
	p.color_initial_ramp = colors

	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.8, 1.0])
	fade.colors = PackedColorArray([Color.WHITE, Color.WHITE, Color(1, 1, 1, 0)])
	p.color_ramp = fade
	return p


# ---------- zaključni zaslon ----------

# meje vključujejo fizikalna planeta: tam šteje vsak napačen odgovor, strel in preverjanje (~30 odgovorov)
func stars_for_mistakes(mistakes: int) -> int:
	if mistakes <= 5:
		return 3
	if mistakes <= 15:
		return 2
	return 1


func _decorate_ending(scene: Node) -> void:
	var vbox := scene.get_node_or_null("Center/VBox") as VBoxContainer
	if vbox == null:
		return
	var button := vbox.get_node_or_null("PlayAgainButton")
	var insert_at := button.get_index() if button != null else vbox.get_child_count()

	var stars := StarsView.new()
	stars.count = stars_for_mistakes(GameState.total_mistakes)
	stars.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	vbox.add_child(stars)
	vbox.move_child(stars, insert_at)

	var stats := Label.new()
	stats.text = "Opravljeni planeti: %d / %d     ·     Napake: %d" % [
		GameState.completed_planets.size(), GameState.PLANET_ORDER.size(), GameState.total_mistakes]
	stats.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	stats.add_theme_font_size_override("font_size", 18)
	stats.modulate = Color(1, 1, 1, 0.8)
	vbox.add_child(stats)
	vbox.move_child(stats, insert_at + 1)

	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0, 12)
	vbox.add_child(spacer)
	vbox.move_child(spacer, insert_at + 2)

	await get_tree().create_timer(0.6).timeout
	if not is_instance_valid(stars):
		return
	stars.play()
	if _sound != null:
		_sound.play()

	var vp := get_viewport().get_visible_rect().size
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	for side in [-1.0, 1.0]:
		var cannon := _make_confetti(65)
		cannon.position = Vector2(vp.x * 0.5 + side * vp.x * 0.46, vp.y + 10.0)
		cannon.direction = Vector2(-side * 0.35, -1.0)
		cannon.spread = 22.0
		cannon.initial_velocity_min = vp.y * 0.9
		cannon.initial_velocity_max = vp.y * 1.4
		root.add_child(cannon)
		cannon.emitting = true
	await get_tree().create_timer(3.5).timeout
	if is_instance_valid(root):
		root.queue_free()
