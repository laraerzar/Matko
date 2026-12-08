extends CanvasLayer
## HUD med igro (Autoload: GameHud)
##   levo zgoraj:  kje si + trenutni cilj ("Pogovori se z delavcem za pultom")
##   desno zgoraj: napredek po planetih (opravljeni / trenutni / še čakajo)
##
## Skrije se med dialogi, ugankami, pavzo in v menijih.
## Nove scene (npr. fizikalni planeti) lahko same povedo svoj cilj:
##     func get_objective() -> String:
##         return "Nastavi dolžino nitke"

const UiKit := preload("res://Scripts/Polish/ui_kit.gd")
const OBJECTIVE_SOUND := "res://Assets/Audio/threeTone1.ogg"
const HIDDEN_SCENES := ["res://Scenes/main_menu/main_menu.tscn"]

var _root: Control
var _objective_panel: PanelContainer
var _place_label: Label
var _objective_label: Label
var _progress_box: VBoxContainer
var _progress_row: HBoxContainer
var _sound: AudioStreamPlayer

var _last_scene: Node = null
var _player: Node = null
var _last_objective := ""
var _last_completed := -1
var _shown := false
var _poll := 0.0
var _ring_tweens: Array[Tween] = []


func _ready() -> void:
	layer = 40
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build()
	_root.modulate.a = 0.0
	if ResourceLoader.exists(OBJECTIVE_SOUND):
		_sound = AudioStreamPlayer.new()
		_sound.stream = load(OBJECTIVE_SOUND)
		_sound.volume_db = -12.0
		add_child(_sound)


func _process(delta: float) -> void:
	_poll -= delta
	if _poll > 0.0:
		return
	_poll = 0.15

	var scene := get_tree().current_scene
	if scene != _last_scene:
		_last_scene = scene
		_last_objective = ""
		_player = _find_player(scene)
		_refresh_progress()

	if GameState.completed_planets.size() != _last_completed:
		_refresh_progress()

	var visible_now := _should_show(scene)
	if visible_now:
		_place_label.text = _place_name(scene).to_upper()
		_place_label.visible = _place_label.text != ""
		var objective := _objective_for(scene)
		if objective != _last_objective:
			var animate := _last_objective != "" and _shown
			_last_objective = objective
			_set_objective(objective, animate)
	_set_shown(visible_now)


# ---------- kdaj je HUD viden ----------

func _should_show(scene: Node) -> bool:
	if scene == null or scene.scene_file_path in HIDDEN_SCENES:
		return false
	if scene.scene_file_path == GameState.ENDING_SCENE:
		return false
	if get_tree().paused or SceneTransition.is_busy():
		return false
	if _player == null or not is_instance_valid(_player):
		return false
	if not _player.is_physics_processing():  # zamrznjen = dialog / uganka / proslava
		return false
	for flag in ["message_active", "intro_active", "puzzle_open"]:
		if scene.get(flag) == true:
			return false
	return true


func _find_player(scene: Node) -> Node:
	if scene == null:
		return null
	for body in scene.find_children("*", "CharacterBody3D", true, false):
		if body.has_method("set_frozen"):
			return body
	return null


func _set_shown(on: bool) -> void:
	if on == _shown:
		return
	_shown = on
	var t := create_tween()
	t.tween_property(_root, "modulate:a", 1.0 if on else 0.0, 0.3 if on else 0.15)


# ---------- cilji po scenah ----------

func _scene_of(id: String) -> String:
	return GameState.PLANETS[id]["scene"]


func _place_name(scene: Node) -> String:
	var path := scene.scene_file_path
	if path == GameState.STATION_SCENE:
		return "Vesoljska postaja"
	for id in GameState.PLANETS:
		if _scene_of(id) == path:
			return GameState.PLANETS[id]["name"]
	return ""


func _objective_for(scene: Node) -> String:
	if scene.has_method("get_objective"):
		return str(scene.call("get_objective"))

	var path := scene.scene_file_path
	if path == _scene_of("stevila"):
		if NumbersGameProgress.has_played_number_blocks:
			return "Pojdi skozi vrata na desni"
		if scene.get("has_spoken_to_character") == true:
			return "Popravi računalnik – pritisni E ob njem"
		return "Pogovori se z delavcem za pultom"

	if path == _scene_of("merske_enote"):
		if MarketGameProgress.all_completed():
			return "Pojdi skozi vrata trgovine"
		var done := int(MarketGameProgress.easy_completed) + int(MarketGameProgress.medium_completed) + int(MarketGameProgress.hard_completed)
		return "Pomagaj strankam pri tehtanju  (%d/3)" % done

	if path == _scene_of("ulomki"):
		return "Pomagaj pekarju razrezati pice – pritisni E pri pultu"

	for id in [["krozenje_nihanje", NihanjeGameProgress], ["elektrika_magnetizem", ElektrikaGameProgress]]:
		if path == _scene_of(id[0]):
			var progress: Node = id[1]
			if progress.all_completed():
				return "Pojdi skozi izhodna vrata"
			var next: int = progress.completed.find(false)
			return "Opravi postajo %s – pritisni E ob njej  (%d/3)" % [progress.titles[next], next]

	if path == GameState.STATION_SCENE:
		if scene.get("solved") == true:
			return "Pojdi do vrat A1 in se vkrcaj (E)"
		return "Na terminalu ugotovi pravi čas odhoda"

	return ""


func _set_objective(text: String, animate: bool) -> void:
	_objective_label.text = text
	_objective_panel.visible = text != "" or _place_label.visible
	_objective_label.visible = text != ""
	if not animate or text == "":
		return
	if _sound != null:
		_sound.play()
	_objective_panel.modulate = Color(1.8, 1.5, 0.8)
	_objective_panel.position.x = 4.0
	var t := create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	t.tween_property(_objective_panel, "modulate", Color.WHITE, 0.8)
	t.tween_property(_objective_panel, "position:x", 24.0, 0.5)


# ---------- napredek po planetih ----------

func _refresh_progress() -> void:
	_last_completed = GameState.completed_planets.size()
	for t in _ring_tweens:
		if t != null and t.is_valid():
			t.kill()
	_ring_tweens.clear()
	for child in _progress_row.get_children():
		child.queue_free()

	var order: Array = GameState.PLANET_ORDER
	var current := GameState.next_planet()
	for i in order.size():
		var id: String = order[i]
		if i > 0:
			var line := ColorRect.new()
			line.custom_minimum_size = Vector2(18, 3)
			line.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			line.color = Color(UiKit.WARM, 0.8) if GameState.is_completed(id) else Color(1, 1, 1, 0.2)
			_progress_row.add_child(line)
		_progress_row.add_child(_planet_icon(id, GameState.is_completed(id), id == current))


func _planet_icon(id: String, done: bool, current: bool) -> Control:
	var holder := Control.new()
	holder.custom_minimum_size = Vector2(46, 46)
	holder.tooltip_text = GameState.PLANETS[id]["name"]

	var tex_path: String = GameState.PLANETS[id].get("texture", "")
	if tex_path != "" and ResourceLoader.exists(tex_path):
		var icon := TextureRect.new()
		icon.texture = load(tex_path)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.set_anchors_preset(Control.PRESET_FULL_RECT)
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if not done and not current:
			icon.modulate = Color(0.45, 0.45, 0.55, 0.6)
		holder.add_child(icon)

	if current:
		var ring := Panel.new()
		var sb := StyleBoxFlat.new()
		sb.draw_center = false
		sb.border_color = UiKit.WARM
		sb.set_border_width_all(2)
		sb.set_corner_radius_all(30)
		sb.set_expand_margin_all(4)
		ring.add_theme_stylebox_override("panel", sb)
		ring.set_anchors_preset(Control.PRESET_FULL_RECT)
		ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ring.pivot_offset = Vector2(23, 23)
		holder.add_child(ring)
		var t := ring.create_tween().set_loops()
		t.tween_property(ring, "scale", Vector2.ONE * 1.12, 0.7).set_trans(Tween.TRANS_SINE)
		t.tween_property(ring, "scale", Vector2.ONE, 0.7).set_trans(Tween.TRANS_SINE)
		_ring_tweens.append(t)

	if done:
		var badge := Panel.new()
		var bsb := StyleBoxFlat.new()
		bsb.bg_color = Color("38b26b")
		bsb.border_color = Color(0.02, 0.05, 0.1)
		bsb.set_border_width_all(2)
		bsb.set_corner_radius_all(10)
		badge.add_theme_stylebox_override("panel", bsb)
		badge.position = Vector2(28, 28)
		badge.size = Vector2(20, 20)
		badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var check := Line2D.new()
		check.points = PackedVector2Array([Vector2(5, 10.5), Vector2(8.5, 14), Vector2(15, 6.5)])
		check.width = 2.5
		check.default_color = Color.WHITE
		check.joint_mode = Line2D.LINE_JOINT_ROUND
		check.begin_cap_mode = Line2D.LINE_CAP_ROUND
		check.end_cap_mode = Line2D.LINE_CAP_ROUND
		badge.add_child(check)
		holder.add_child(badge)

	return holder


# ---------- gradnja ----------

func _build() -> void:
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)

	# Levo zgoraj: kje sem + cilj
	_objective_panel = PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.03, 0.04, 0.11, 0.78)
	sb.border_color = UiKit.WARM
	sb.border_width_left = 4
	sb.set_corner_radius_all(10)
	sb.corner_radius_top_left = 4
	sb.corner_radius_bottom_left = 4
	sb.content_margin_left = 16
	sb.content_margin_right = 20
	sb.content_margin_top = 8
	sb.content_margin_bottom = 10
	sb.shadow_color = Color(0, 0, 0, 0.3)
	sb.shadow_size = 8
	_objective_panel.add_theme_stylebox_override("panel", sb)
	_objective_panel.position = Vector2(24, 20)
	_objective_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_objective_panel)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 2)
	_objective_panel.add_child(box)

	_place_label = UiKit.caption_label("", 13)
	box.add_child(_place_label)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	box.add_child(row)

	var bullet_holder := Control.new()
	bullet_holder.custom_minimum_size = Vector2(12, 12)
	bullet_holder.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var bullet := ColorRect.new()
	bullet.color = UiKit.WARM
	bullet.size = Vector2(8, 8)
	bullet.position = Vector2(6, 0.5)
	bullet.rotation = deg_to_rad(45)
	bullet_holder.add_child(bullet)
	row.add_child(bullet_holder)

	_objective_label = Label.new()
	_objective_label.add_theme_font_override("font", UiKit.display_font(700, 0))
	_objective_label.add_theme_font_size_override("font_size", 19)
	row.add_child(_objective_label)

	# Desno zgoraj: napredek
	_progress_box = VBoxContainer.new()
	_progress_box.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_progress_box.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_progress_box.offset_left = 0
	_progress_box.offset_right = -24
	_progress_box.offset_top = 18
	_progress_box.alignment = BoxContainer.ALIGNMENT_END
	_progress_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_progress_box)

	var cap := UiKit.caption_label("Pot do prijatelja", 12)
	cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_progress_box.add_child(cap)

	_progress_row = HBoxContainer.new()
	_progress_row.alignment = BoxContainer.ALIGNMENT_END
	_progress_row.add_theme_constant_override("separation", 6)
	_progress_box.add_child(_progress_row)
