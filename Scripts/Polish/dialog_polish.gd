extends Node
## Lepši dialogi in 3D napisi (Autoload: DialogPolish) – brez spreminjanja scen.
##
## Dialogi (scene z "IntroLayer/Margin/Box/VBox/IntroText"):
##   - besedilo se izpisuje črko po črko (s tihim "tipkanjem"),
##   - prvi Presledek/Enter le dokonča izpis, šele naslednji gre naprej,
##   - "Matko: ..." pokaže značko govorca in živo 3D sličico (glava + ramena),
##   - vrstice brez govorca so NAMIG (modra značka, brez portreta),
##   - spodaj desno [Presledek] naprej ▶.
## 3D napisi (Label3D): obroba in pisava, vedno vidni, rahlo lebdijo,
##   ob pojavu "poskočijo".

const UiKit := preload("res://Scripts/Polish/ui_kit.gd")
const MATKO_SCENE := "res://Scenes/matko.tscn"
const TYPE_SOUND := "res://Assets/Audio/tone1.ogg"
const CHARS_PER_SECOND := 55.0
const SKIP_SCENES := ["res://Scenes/main_menu/main_menu.tscn"]

class DialogUi:
	var layer: CanvasLayer
	var text: Label
	var vbox: VBoxContainer
	var name_tag: Label
	var badge_style: StyleBoxFlat
	var box_style: StyleBoxFlat
	var arrow: Polygon2D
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
# Postavitev okvirja:
#   [ portret ]  [MATKO]                       ← značka govorca
#   [ 3D glava ]  Besedilo se izpisuje ...
#                                  [Presledek] naprej ▶
# Vrstice brez govorca (navodila) so NAMIG: brez portreta, modra značka.

const PORTRAIT_SIZE := 118.0
const PORTRAIT_GAP := 22.0
const BOX_PAD := 22.0

func _build_dialog(text: Label) -> DialogUi:
	var vbox := text.get_parent() as VBoxContainer
	var box := vbox.get_parent() if vbox != null else null
	var layer := _find_layer(text)
	if vbox == null or box == null or layer == null or not (box is PanelContainer):
		return null

	var d := DialogUi.new()
	d.layer = layer
	d.text = text
	d.vbox = vbox

	# Okvir: temno steklo, tanka obroba, topla črta levo
	d.box_style = StyleBoxFlat.new()
	d.box_style.bg_color = Color(0.03, 0.035, 0.08, 0.93)
	d.box_style.border_color = Color(1, 1, 1, 0.08)
	d.box_style.set_border_width_all(1)
	d.box_style.border_width_left = 4
	d.box_style.set_corner_radius_all(14)
	d.box_style.shadow_color = Color(0, 0, 0, 0.5)
	d.box_style.shadow_size = 22
	d.box_style.shadow_offset = Vector2(0, 6)
	d.box_style.content_margin_left = BOX_PAD + PORTRAIT_SIZE + PORTRAIT_GAP
	d.box_style.content_margin_right = BOX_PAD + 6
	d.box_style.content_margin_top = 16
	d.box_style.content_margin_bottom = 14
	var panel := box as PanelContainer
	panel.add_theme_stylebox_override("panel", d.box_style)
	panel.custom_minimum_size.y = maxf(panel.custom_minimum_size.y, PORTRAIT_SIZE + 32.0)
	vbox.add_theme_constant_override("separation", 6)

	text.add_theme_font_override("font", UiKit.display_font(600, 0))
	text.add_theme_font_size_override("font_size", 23)
	text.add_theme_color_override("font_color", Color(0.93, 0.95, 1.0))
	text.add_theme_constant_override("line_spacing", 5)

	# Značka govorca
	var badge_row := HBoxContainer.new()
	d.badge_style = StyleBoxFlat.new()
	d.badge_style.set_corner_radius_all(6)
	d.badge_style.content_margin_left = 10
	d.badge_style.content_margin_right = 10
	d.badge_style.content_margin_top = 2
	d.badge_style.content_margin_bottom = 3
	var badge := PanelContainer.new()
	badge.add_theme_stylebox_override("panel", d.badge_style)
	d.name_tag = Label.new()
	d.name_tag.add_theme_font_override("font", UiKit.display_font(900, 2))
	d.name_tag.add_theme_font_size_override("font_size", 14)
	d.name_tag.add_theme_color_override("font_color", Color(0.06, 0.05, 0.1))
	d.name_tag.add_theme_constant_override("shadow_offset_y", 0)
	badge.add_child(d.name_tag)
	badge_row.add_child(badge)
	vbox.add_child(badge_row)
	vbox.move_child(badge_row, 0)

	# Namesto starega "Pritisni preslednico ..." – tipka + utripajoča puščica
	var old_hint := vbox.get_node_or_null("ContinueHint")
	if old_hint != null:
		(old_hint as CanvasItem).visible = false
		old_hint.set("custom_minimum_size", Vector2.ZERO)
	d.continue_row = HBoxContainer.new()
	d.continue_row.alignment = BoxContainer.ALIGNMENT_END
	d.continue_row.add_theme_constant_override("separation", 6)
	d.continue_row.add_child(UiKit.key_hint("Presledek", "naprej"))
	var arrow_holder := Control.new()
	arrow_holder.custom_minimum_size = Vector2(16, 20)
	arrow_holder.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	d.arrow = Polygon2D.new()
	d.arrow.polygon = PackedVector2Array([Vector2(3, 4), Vector2(12, 10), Vector2(3, 16)])
	d.arrow.color = UiKit.WARM
	arrow_holder.add_child(d.arrow)
	d.continue_row.add_child(arrow_holder)
	vbox.add_child(d.continue_row)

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
		var render := on and d.portrait.visible
		d.portrait_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS if render else SubViewport.UPDATE_DISABLED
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

	# Utripajoča puščica (premika se le trikotnik, ne celoten kontejner)
	if d.arrow != null:
		d.arrow.position.x = sin(_time * 6.0) * 2.5


func _new_line(d: DialogUi) -> void:
	var raw := d.text.text
	var speaker := ""
	var colon := raw.find(":")
	if colon > 0 and colon <= 14 and raw.substr(0, colon).strip_edges().split(" ").size() == 1:
		speaker = raw.substr(0, colon).strip_edges()
		raw = raw.substr(colon + 1).strip_edges()
		d.text.text = raw
	d.last_text = d.text.text

	# Navodila za premikanje (WASD ...) so v vsakem planetu – pokažemo jih le enkrat
	if speaker == "" and _is_controls_line(raw):
		if Settings.controls_hint_seen:
			_auto_skip(d)
			return
		Settings.mark_controls_hint_seen()

	var is_hint := speaker == ""
	var is_matko := speaker.to_lower() == "matko"
	d.name_tag.text = "NAMIG" if is_hint else speaker.to_upper()
	d.badge_style.bg_color = UiKit.ACCENT if is_hint else UiKit.WARM
	d.box_style.border_color = Color(UiKit.ACCENT if is_hint else UiKit.WARM, 0.55)
	# Brez portreta (namig ali drug govorec) besedilo zasede celo širino
	d.portrait.visible = is_matko
	d.box_style.content_margin_left = (BOX_PAD + PORTRAIT_SIZE + PORTRAIT_GAP) if is_matko else (BOX_PAD + 4.0)
	d.text.add_theme_color_override("font_color", Color(0.82, 0.88, 1.0) if is_hint else Color(0.93, 0.95, 1.0))

	d.typing = true
	d.shown = 0.0
	d.text.visible_characters = 0
	d.continue_row.modulate.a = 0.0


func _is_controls_line(text: String) -> bool:
	var t := text.to_upper()
	return "WASD" in t or "W, A, S, D" in t or "TIPKE W" in t


## Preskoči vrstico, kot da bi igralec pritisnil Presledek (scena sama gre naprej).
func _auto_skip(d: DialogUi) -> void:
	d.typing = false
	d.text.visible_characters = 0
	d.continue_row.modulate.a = 0.0
	_send_space.call_deferred()


func _send_space() -> void:
	var down := InputEventKey.new()
	down.keycode = KEY_SPACE
	down.physical_keycode = KEY_SPACE
	down.pressed = true
	Input.parse_input_event(down)
	var up := down.duplicate() as InputEventKey
	up.pressed = false
	Input.parse_input_event(up)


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


# ---------- portret ----------

const PORTRAIT_SHADER := """
shader_type canvas_item;
uniform float radius = 0.12;
void fragment() {
	vec4 c = texture(TEXTURE, UV);
	vec2 q = abs(UV - 0.5) - (0.5 - radius);
	float d = length(max(q, 0.0)) - radius;
	c.a *= 1.0 - smoothstep(-0.01, 0.0, d);
	COLOR = c;
}
"""

func _make_portrait(d: DialogUi, box: Node) -> Control:
	# root je v PanelContainerju: postavi se na začetek vsebine, zato portret
	# zamaknemo nazaj v levi rob okvirja (znotraj okvirja, ne čez rob).
	var root := Control.new()
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(root)

	var x := BOX_PAD - (BOX_PAD + PORTRAIT_SIZE + PORTRAIT_GAP)
	var frame := Panel.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.1, 0.13, 0.28)
	sb.border_color = Color(UiKit.WARM, 0.85)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(14)
	frame.add_theme_stylebox_override("panel", sb)
	frame.position = Vector2(x, 0)
	frame.size = Vector2(PORTRAIT_SIZE, PORTRAIT_SIZE)
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(frame)

	# Mehak gradient za glavo
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 1.0])
	grad.colors = PackedColorArray([Color(0.3, 0.4, 0.75), Color(0.07, 0.09, 0.2)])
	var gtex := GradientTexture2D.new()
	gtex.gradient = grad
	gtex.fill = GradientTexture2D.FILL_RADIAL
	gtex.fill_from = Vector2(0.5, 0.35)
	gtex.fill_to = Vector2(1.1, 1.0)
	var bg := TextureRect.new()
	bg.texture = gtex
	bg.position = Vector2(2, 2)
	bg.size = Vector2(PORTRAIT_SIZE - 4, PORTRAIT_SIZE - 4)
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var shader := Shader.new()
	shader.code = PORTRAIT_SHADER
	var bg_mat := ShaderMaterial.new()
	bg_mat.shader = shader
	bg.material = bg_mat
	frame.add_child(bg)

	var face := TextureRect.new()
	face.position = Vector2(2, 2)
	face.size = Vector2(PORTRAIT_SIZE - 4, PORTRAIT_SIZE - 4)
	face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var face_mat := ShaderMaterial.new()
	face_mat.shader = shader
	face.material = face_mat
	frame.add_child(face)

	var vp := _make_matko_viewport(root)
	if vp != null:
		face.texture = vp.get_texture()
		d.portrait_vp = vp
	return root


func _make_matko_viewport(parent: Node) -> SubViewport:
	if not ResourceLoader.exists(MATKO_SCENE):
		return null
	var vp := SubViewport.new()
	parent.add_child(vp)
	vp.size = Vector2i(256, 256)
	vp.transparent_bg = true
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_2X if Settings.graphics == "low" else Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_DISABLED

	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.75, 0.8, 1.0)
	env.ambient_light_energy = 0.75
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var we := WorldEnvironment.new()
	we.environment = env
	vp.add_child(we)

	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-20, 35, 0)
	key.light_energy = 1.25
	vp.add_child(key)
	var rim := DirectionalLight3D.new()
	rim.rotation_degrees = Vector3(-15, 200, 0)
	rim.light_color = Color(0.45, 0.85, 1.0)
	rim.light_energy = 1.4
	vp.add_child(rim)

	var matko := (load(MATKO_SCENE) as PackedScene).instantiate() as Node3D
	matko.rotation.y = -0.35
	vp.add_child(matko)
	var anim := matko.get_node_or_null("AnimationPlayer") as AnimationPlayer
	if anim != null:
		for anim_name in anim.get_animation_list():
			if String(anim_name).to_lower().ends_with("|idle"):
				anim.get_animation(anim_name).loop_mode = Animation.LOOP_LINEAR
				anim.play(anim_name)
				break

	# Kader: glava + ramena. Glavo poiščemo prek kosti "head", sicer iz velikosti modela.
	var aabb := _model_aabb(matko)
	var h := maxf(aabb.size.y, 0.5)
	# Središče kadra: dve oceni, vzamemo višjo, da vrh glave nikoli ni odrezan.
	#  - iz kosti "head": ta je pri bradi/vratu, glava (velika, risankasta) je nad njo
	#  - iz vrha modela: glava je zgornja ~tretjina lika
	var center_y := aabb.end.y - h * 0.22
	var center_xz := Vector2(aabb.get_center().x, aabb.get_center().z)
	var head := _head_position(matko)
	if head != Vector3.INF:
		center_y = maxf(center_y, head.y + h * 0.11)
		center_xz = Vector2(head.x, head.z)
	var center := Vector3(center_xz.x, center_y, center_xz.y)
	var cam := Camera3D.new()
	cam.fov = 28.0
	# V kadru ~60 % višine lika: cela glava + ramena
	var dist := (h * 0.6) / (2.0 * tan(deg_to_rad(cam.fov) / 2.0))
	cam.position = center + Vector3(0.0, h * 0.03, dist)
	vp.add_child(cam)
	cam.look_at(center, Vector3.UP)
	return vp


func _head_position(root: Node3D) -> Vector3:
	for node in root.find_children("*", "Skeleton3D", true, false):
		var skel := node as Skeleton3D
		for i in skel.get_bone_count():
			if "head" in skel.get_bone_name(i).to_lower():
				return (skel.global_transform * skel.get_bone_global_pose(i)).origin
	return Vector3.INF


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
