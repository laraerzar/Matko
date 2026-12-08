extends Node
## Lepši dialogi in 3D napisi (Autoload: DialogPolish) – brez spreminjanja scen.
##
## Dialogi (scene z "IntroLayer/Margin/Box/VBox/IntroText"):
##   - besedilo se izpisuje črko po črko (s tihim "tipkanjem"),
##   - prvi Presledek/Enter le dokonča izpis, šele naslednji gre naprej,
##   - "Matko: ..." pokaže ime govorca in živo 3D sličico Matka,
##   - vrstice brez govorca so označene kot NAMIG,
##   - spodaj desno utripa namig [Presledek] ▶.
## 3D napisi (Label3D): obroba in pisava, vedno vidni, rahlo lebdijo,
##   ob pojavu "poskočijo".

const UiKit := preload("res://Scripts/Polish/ui_kit.gd")
const MATKO_SCENE := "res://Scenes/matko.tscn"
const TYPE_SOUND := "res://Assets/Audio/tone1.ogg"
const CHARS_PER_SECOND := 55.0
const SKIP_SCENES := ["res://Scenes/main_menu/main_menu.tscn"]

const MASK_SHADER := """
shader_type canvas_item;
void fragment() {
	vec4 c = texture(TEXTURE, UV);
	float d = length(UV - 0.5);
	c.a *= 1.0 - smoothstep(0.47, 0.5, d);
	COLOR = c;
}
"""

class DialogUi:
	var layer: CanvasLayer
	var text: Label
	var vbox: VBoxContainer
	var name_tag: Label
	var continue_row: HBoxContainer
	var portrait: Control
	var portrait_vp: SubViewport
	var last_text := ""
	var typing := false
	var shown := 0.0
	var was_visible := false


var _dialogs: Array[DialogUi] = []
var _labels: Array[Label3D] = []
var _label_base: Dictionary = {}     # Label3D -> Vector3 (izhodiščni položaj)
var _label_scale: Dictionary = {}    # Label3D -> Vector3
var _label_visible: Dictionary = {}  # Label3D -> bool
var _last_scene: Node = null
var _time := 0.0
var _type_sound: AudioStreamPlayer
var _type_count := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if ResourceLoader.exists(TYPE_SOUND):
		_type_sound = AudioStreamPlayer.new()
		_type_sound.stream = load(TYPE_SOUND)
		_type_sound.volume_db = -26.0
		add_child(_type_sound)


func _process(delta: float) -> void:
	_time += delta
	var scene := get_tree().current_scene
	if scene != _last_scene:
		_last_scene = scene
		_dialogs.clear()
		_labels.clear()
		_label_base.clear()
		_label_scale.clear()
		_label_visible.clear()
		if scene != null and not (scene.scene_file_path in SKIP_SCENES):
			_setup_scene.call_deferred(scene)
		return

	for d in _dialogs:
		_update_dialog(d, delta)
	_update_labels()


func _setup_scene(scene: Node) -> void:
	if not is_instance_valid(scene):
		return
	for node in scene.find_children("IntroText", "Label", true, false):
		var d := _build_dialog(node as Label)
		if d != null:
			_dialogs.append(d)
	for node in scene.find_children("*", "Label3D", true, false):
		_style_label(node as Label3D)


# ---------- dialogi ----------

func _build_dialog(text: Label) -> DialogUi:
	var vbox := text.get_parent() as VBoxContainer
	var box := vbox.get_parent() if vbox != null else null
	var layer := _find_layer(text)
	if vbox == null or box == null or layer == null:
		return null

	var d := DialogUi.new()
	d.layer = layer
	d.text = text
	d.vbox = vbox

	# Okvir
	if box is PanelContainer:
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.04, 0.05, 0.13, 0.92)
		sb.border_color = Color(UiKit.ACCENT, 0.45)
		sb.set_border_width_all(2)
		sb.border_width_top = 3
		sb.set_corner_radius_all(18)
		sb.shadow_color = Color(0, 0, 0, 0.45)
		sb.shadow_size = 16
		sb.content_margin_left = 150
		sb.content_margin_right = 28
		sb.content_margin_top = 16
		sb.content_margin_bottom = 14
		(box as PanelContainer).add_theme_stylebox_override("panel", sb)

	text.add_theme_font_override("font", UiKit.display_font(600, 0))
	text.add_theme_constant_override("line_spacing", 4)

	# Ime govorca (prvi v VBox)
	d.name_tag = Label.new()
	d.name_tag.add_theme_font_override("font", UiKit.display_font(900, 3))
	d.name_tag.add_theme_font_size_override("font_size", 18)
	d.name_tag.add_theme_color_override("font_color", UiKit.WARM)
	vbox.add_child(d.name_tag)
	vbox.move_child(d.name_tag, 0)

	# Namesto starega "Pritisni preslednico ..." – animiran namig
	var old_hint := vbox.get_node_or_null("ContinueHint")
	if old_hint != null:
		(old_hint as CanvasItem).visible = false
		old_hint.set("custom_minimum_size", Vector2.ZERO)
	d.continue_row = HBoxContainer.new()
	d.continue_row.alignment = BoxContainer.ALIGNMENT_END
	d.continue_row.add_theme_constant_override("separation", 8)
	d.continue_row.add_child(UiKit.key_hint("Presledek", "naprej"))
	d.continue_row.add_child(_make_arrow())
	vbox.add_child(d.continue_row)

	# Portret Matka (levo, "štrli" iz okvirja)
	d.portrait = _make_portrait(d, box)
	return d


func _find_layer(node: Node) -> CanvasLayer:
	var p := node.get_parent()
	while p != null:
		if p is CanvasLayer:
			return p
		p = p.get_parent()
	return null


func _update_dialog(d: DialogUi, delta: float) -> void:
	if not is_instance_valid(d.text) or not is_instance_valid(d.layer):
		return
	var on := d.layer.visible and d.text.is_visible_in_tree()
	if d.portrait_vp != null:
		d.portrait_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS if on else SubViewport.UPDATE_DISABLED
	if not on:
		d.was_visible = false
		return

	if d.text.text != d.last_text or not d.was_visible:
		_new_line(d)
	d.was_visible = true

	if d.typing:
		d.shown += CHARS_PER_SECOND * delta
		var total := d.text.get_total_character_count()
		var n := int(d.shown)
		if n >= total:
			_finish_typing(d)
		else:
			if n > d.text.visible_characters:
				_type_count += n - maxi(d.text.visible_characters, 0)
				if _type_count >= 3 and _type_sound != null:
					_type_count = 0
					_type_sound.pitch_scale = randf_range(1.8, 2.2)
					_type_sound.play()
			d.text.visible_characters = n

	# Utripajoča puščica
	var arrow := d.continue_row.get_child(1) as Control
	if arrow != null:
		arrow.position.x = sin(_time * 6.0) * 3.0


func _new_line(d: DialogUi) -> void:
	var raw := d.text.text
	var speaker := ""
	var colon := raw.find(":")
	if colon > 0 and colon <= 14 and raw.substr(0, colon).strip_edges().split(" ").size() == 1:
		speaker = raw.substr(0, colon).strip_edges()
		raw = raw.substr(colon + 1).strip_edges()
		d.text.text = raw
	d.last_text = d.text.text

	var is_matko := speaker.to_lower() == "matko"
	d.name_tag.text = speaker.to_upper() if speaker != "" else "NAMIG"
	d.name_tag.add_theme_color_override("font_color", UiKit.WARM if speaker != "" else UiKit.ACCENT)
	d.portrait.visible = is_matko or speaker == ""
	if d.portrait.has_meta("info"):
		(d.portrait.get_meta("info") as CanvasItem).visible = speaker == ""
		(d.portrait.get_meta("face") as CanvasItem).visible = is_matko

	d.typing = true
	d.shown = 0.0
	d.text.visible_characters = 0
	d.continue_row.modulate.a = 0.0


func _finish_typing(d: DialogUi) -> void:
	d.typing = false
	d.text.visible_characters = -1
	create_tween().tween_property(d.continue_row, "modulate:a", 1.0, 0.2)


func _input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed and not event.echo):
		return
	var key := (event as InputEventKey).physical_keycode
	if key != KEY_SPACE and key != KEY_ENTER:
		return
	for d in _dialogs:
		if d.typing and is_instance_valid(d.layer) and d.layer.visible:
			# Prvi pritisk samo dokonča izpis – scena ga ne dobi
			_finish_typing(d)
			get_viewport().set_input_as_handled()
			return


func _make_arrow() -> Control:
	var holder := Control.new()
	holder.custom_minimum_size = Vector2(14, 20)
	holder.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var tri := Polygon2D.new()
	tri.polygon = PackedVector2Array([Vector2(2, 3), Vector2(12, 10), Vector2(2, 17)])
	tri.color = UiKit.WARM
	holder.add_child(tri)
	return holder


func _make_portrait(d: DialogUi, box: Node) -> Control:
	var root := Control.new()
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(root)  # najprej v drevo, da 3D sličica lahko izračuna kader
	# root je v PanelContainerju, zato se postavi na začetek vsebine
	# (150 px od levega roba, 16 px od vrha). Okvir portreta zamaknemo nazaj
	# v levi rob, malo nad okvir dialoga, da "štrli" ven.

	var frame := Panel.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.12, 0.16, 0.36)
	sb.border_color = UiKit.WARM
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(70)
	sb.shadow_color = Color(0, 0, 0, 0.4)
	sb.shadow_size = 10
	frame.add_theme_stylebox_override("panel", sb)
	frame.position = Vector2(14.0 - 150.0, -34.0 - 16.0)
	frame.size = Vector2(124, 124)
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(frame)

	# Živ 3D Matko (glava) v SubViewportu
	var face := TextureRect.new()
	face.position = Vector2(3, 3)
	face.size = Vector2(118, 118)
	face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var shader := Shader.new()
	shader.code = MASK_SHADER
	var mat := ShaderMaterial.new()
	mat.shader = shader
	face.material = mat
	frame.add_child(face)

	var vp := _make_matko_viewport(root)
	if vp != null:
		face.texture = vp.get_texture()
		d.portrait_vp = vp

	# Ikona za namig (krog z "i")
	var info := Label.new()
	info.text = "i"
	info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	info.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	info.position = Vector2(0, 0)
	info.size = Vector2(124, 124)
	info.add_theme_font_override("font", UiKit.display_font(900, 0))
	info.add_theme_font_size_override("font_size", 64)
	info.add_theme_color_override("font_color", UiKit.ACCENT)
	info.visible = false
	frame.add_child(info)

	root.set_meta("info", info)
	root.set_meta("face", face)
	return root


func _make_matko_viewport(parent: Node) -> SubViewport:
	if not ResourceLoader.exists(MATKO_SCENE):
		return null
	var vp := SubViewport.new()
	parent.add_child(vp)
	vp.size = Vector2i(256, 256)
	vp.transparent_bg = true
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_DISABLED

	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.7, 0.75, 1.0)
	env.ambient_light_energy = 0.7
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var we := WorldEnvironment.new()
	we.environment = env
	vp.add_child(we)

	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-25, 30, 0)
	key.light_energy = 1.3
	vp.add_child(key)
	var rim := DirectionalLight3D.new()
	rim.rotation_degrees = Vector3(-20, 200, 0)
	rim.light_color = Color(0.4, 0.85, 1.0)
	rim.light_energy = 1.2
	vp.add_child(rim)

	var matko := (load(MATKO_SCENE) as PackedScene).instantiate() as Node3D
	matko.rotation.y = -0.3
	vp.add_child(matko)
	var anim := matko.get_node_or_null("AnimationPlayer") as AnimationPlayer
	if anim != null:
		for anim_name in anim.get_animation_list():
			if String(anim_name).to_lower().ends_with("|idle"):
				anim.get_animation(anim_name).loop_mode = Animation.LOOP_LINEAR
				anim.play(anim_name)
				break

	# Kamera usmerjena v glavo (iz velikosti modela)
	var aabb := _model_aabb(matko)
	var h := maxf(aabb.size.y, 0.5)
	var head := Vector3(aabb.get_center().x, aabb.end.y - h * 0.17, aabb.get_center().z)
	var cam := Camera3D.new()
	cam.fov = 30.0
	cam.position = head + Vector3(0.0, h * 0.02, h * 0.78)
	vp.add_child(cam)
	cam.look_at(head, Vector3.UP)
	return vp


func _model_aabb(root: Node3D) -> AABB:
	var result := AABB()
	var first := true
	for node in root.find_children("*", "VisualInstance3D", true, false):
		var vi := node as VisualInstance3D
		if vi is Light3D:
			continue
		var box := vi.global_transform * vi.get_aabb()
		if first:
			result = box
			first = false
		else:
			result = result.merge(box)
	if first:
		return AABB(Vector3(-0.5, 0, -0.5), Vector3(1, 3, 1))
	return result


# ---------- 3D napisi ----------

func _is_prompt(label: Label3D) -> bool:
	var t := label.text.to_upper()
	return t.strip_edges() == "E" or "PRITISNI" in t or "(E)" in t


func _style_label(label: Label3D) -> void:
	if label.has_meta("_no_polish"):
		return
	label.font = UiKit.display_font(900, 1)
	label.outline_size = maxi(label.outline_size, 14)
	if label.outline_modulate.a > 0.0 and label.outline_modulate.v > 0.5:
		label.outline_modulate = Color(0.05, 0.03, 0.15)
	label.no_depth_test = true
	label.render_priority = 10
	label.outline_render_priority = 9
	if label.billboard == BaseMaterial3D.BILLBOARD_DISABLED:
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_labels.append(label)
	_label_base[label] = label.global_position
	_label_scale[label] = label.scale
	_label_visible[label] = label.is_visible_in_tree()


func _update_labels() -> void:
	for i in range(_labels.size() - 1, -1, -1):
		var label := _labels[i]
		if not is_instance_valid(label):
			_labels.remove_at(i)
			continue
		var base: Vector3 = _label_base[label]
		var s: Vector3 = _label_scale[label]
		# Lebdijo samo pozivi za interakcijo ("PRITISNI E"), table in napisi stojijo pri miru
		if _is_prompt(label):
			label.global_position = base + Vector3(0.0, sin(_time * 2.2 + i) * 0.08, 0.0)
		var vis := label.is_visible_in_tree()
		if vis and not _label_visible[label]:
			label.scale = s * 0.5
			var t := label.create_tween()
			t.tween_property(label, "scale", s, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_label_visible[label] = vis
