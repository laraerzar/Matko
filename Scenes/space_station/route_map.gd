extends Control
## Izbira leta na vesoljski postaji – seznam letov kot na letališču.
## Deluje za poljubno število planetov (GameState.PLANET_ORDER).

signal travel_requested(planet_id: String)

const UiKit := preload("res://Scripts/Polish/ui_kit.gd")
const GATE_NAME := "A1"

@onready var planets_box: HBoxContainer = $Center/VBox/Planets

var _list: VBoxContainer


func _ready() -> void:
	# Prej fiksno 1152x648 – zdaj čez cel zaslon
	for path in ["Dim", "Center"]:
		var c := get_node_or_null(path) as Control
		if c != null:
			c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var dim := get_node_or_null("Dim") as ColorRect
	if dim != null:
		dim.color = Color(0.01, 0.015, 0.04, 0.88)

	var vbox := get_node_or_null("Center/VBox") as VBoxContainer
	var old_title := get_node_or_null("Center/VBox/Title") as Label
	if old_title != null:
		old_title.visible = false
	planets_box.visible = false

	var header := VBoxContainer.new()
	header.add_theme_constant_override("separation", 0)
	header.add_child(UiKit.caption_label("Vesoljska postaja · Odhodi", 16))
	header.add_child(UiKit.title_label("IZBIRA LETA", 60))
	vbox.add_child(header)
	vbox.move_child(header, 0)

	_list = VBoxContainer.new()
	_list.add_theme_constant_override("separation", 10)
	vbox.add_child(_list)

	var hint := Label.new()
	hint.text = "Vkrcaš se lahko na let, ki je na vrsti. Opravljeni in zaklenjeni leti niso na voljo."
	hint.add_theme_font_size_override("font_size", 15)
	hint.modulate = Color(1, 1, 1, 0.5)
	vbox.add_child(hint)


func refresh() -> void:
	if _list == null:
		return
	for child in _list.get_children():
		child.queue_free()
	for i in GameState.PLANET_ORDER.size():
		_list.add_child(_make_row(i, GameState.PLANET_ORDER[i]))


func _make_row(index: int, id: String) -> Control:
	var data: Dictionary = GameState.PLANETS[id]
	var done := GameState.is_completed(id)
	var is_next := GameState.is_next(id)

	var status_color := Color(1, 1, 1, 0.25)
	if done:
		status_color = Color(0.35, 0.85, 0.5)
	elif is_next:
		status_color = UiKit.WARM

	var row := PanelContainer.new()
	row.custom_minimum_size = Vector2(820, 0)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.06, 0.08, 0.17, 0.95) if is_next else Color(0.04, 0.05, 0.1, 0.8)
	sb.border_color = status_color
	sb.border_width_left = 5
	if is_next:
		sb.border_width_top = 1
		sb.border_width_right = 1
		sb.border_width_bottom = 1
	sb.set_corner_radius_all(10)
	sb.content_margin_left = 18
	sb.content_margin_right = 18
	sb.content_margin_top = 10
	sb.content_margin_bottom = 10
	row.add_theme_stylebox_override("panel", sb)

	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 20)
	row.add_child(h)

	var pic := TextureRect.new()
	if ResourceLoader.exists(String(data.get("texture", ""))):
		pic.texture = load(data["texture"])
	pic.custom_minimum_size = Vector2(64, 64)
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	if not is_next:
		pic.modulate = Color(0.6, 0.6, 0.7, 0.6)
	h.add_child(pic)

	var names := VBoxContainer.new()
	names.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	names.alignment = BoxContainer.ALIGNMENT_CENTER
	var name_label := Label.new()
	name_label.text = data["name"]
	name_label.add_theme_font_override("font", UiKit.display_font(800, 1))
	name_label.add_theme_font_size_override("font_size", 24)
	if not is_next:
		name_label.modulate = Color(1, 1, 1, 0.55)
	names.add_child(name_label)
	var desc := Label.new()
	desc.text = data["desc"]
	desc.add_theme_font_size_override("font_size", 15)
	desc.modulate = Color(1, 1, 1, 0.55)
	names.add_child(desc)
	h.add_child(names)

	var info := VBoxContainer.new()
	info.alignment = BoxContainer.ALIGNMENT_CENTER
	info.add_child(_mono("LET  MK %d" % (101 + index), Color(1, 1, 1, 0.75)))
	info.add_child(_mono("VRATA  " + (GATE_NAME if is_next else "—"), Color(1, 1, 1, 0.75)))
	h.add_child(info)

	if is_next:
		var button := Button.new()
		button.text = "Vkrcaj se"
		button.custom_minimum_size = Vector2(170, 48)
		button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		button.add_theme_font_size_override("font_size", 20)
		button.pressed.connect(func(): travel_requested.emit(id))
		h.add_child(button)
		button.grab_focus.call_deferred()
	else:
		var status := _mono("OPRAVLJENO" if done else "ZAKLENJENO", status_color)
		status.custom_minimum_size = Vector2(170, 0)
		status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		status.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(status)
	return row


func _mono(text: String, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", UiKit.mono_font())
	l.add_theme_font_size_override("font_size", 16)
	l.add_theme_color_override("font_color", color)
	return l
