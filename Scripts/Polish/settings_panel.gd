extends PanelContainer
## Plošča z nastavitvami (glasnost, miška, kamera, grafika, celozaslonski način).
## Uporabljata jo glavni meni in meni za pavzo.

signal closed

const UiKit := preload("res://Scripts/Polish/ui_kit.gd")

var _volume: HSlider
var _volume_value: Label
var _sensitivity: HSlider
var _sensitivity_value: Label
var _invert: CheckButton
var _camera_mode: OptionButton
var _fullscreen: CheckButton
var _graphics: OptionButton
var back_button: Button


func _ready() -> void:
	custom_minimum_size = Vector2(540, 0)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.04, 0.05, 0.13, 0.88)
	sb.border_color = Color(UiKit.ACCENT, 0.35)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(18)
	sb.shadow_color = Color(0, 0, 0, 0.45)
	sb.shadow_size = 18
	sb.content_margin_left = 34
	sb.content_margin_right = 34
	sb.content_margin_top = 28
	sb.content_margin_bottom = 26
	add_theme_stylebox_override("panel", sb)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 18)
	add_child(box)

	box.add_child(UiKit.title_label("NASTAVITVE", 44))

	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 18)
	grid.add_theme_constant_override("v_separation", 16)
	box.add_child(grid)

	_volume = _slider(0.0, 1.0, 0.01)
	_volume_value = _value_label()
	_volume.value_changed.connect(func(v: float):
		_volume_value.text = "%d %%" % roundi(v * 100.0)
		Settings.set_master_volume(v)
	)
	_add_row(grid, "Glasnost", _volume, _volume_value)

	_sensitivity = _slider(0.2, 3.0, 0.05)
	_sensitivity_value = _value_label()
	_sensitivity.value_changed.connect(func(v: float):
		_sensitivity_value.text = "%.1fx" % v
		Settings.set_mouse_sensitivity(v)
	)
	_add_row(grid, "Občutljivost miške", _sensitivity, _sensitivity_value)

	_camera_mode = OptionButton.new()
	_camera_mode.add_item("Vedno sledi miški", 0)
	_camera_mode.add_item("Z desnim klikom", 1)
	_camera_mode.item_selected.connect(func(i: int): Settings.set_camera_mode("always" if i == 0 else "rmb"))
	_add_row(grid, "Kamera", _camera_mode, Control.new())

	_invert = CheckButton.new()
	_invert.toggled.connect(func(on: bool): Settings.set_invert_y(on))
	_add_row(grid, "Obrni navpično os kamere", _invert, Control.new())

	_graphics = OptionButton.new()
	_graphics.add_item("Nizka", 0)
	_graphics.add_item("Srednja", 1)
	_graphics.add_item("Visoka", 2)
	_graphics.tooltip_text = "Nizka: hitrejše delovanje na šibkejših računalnikih.\nVisoka: mehkejše sence, odbita svetloba, ostrejši robovi."
	_graphics.item_selected.connect(func(i: int): Settings.set_graphics(Settings.GRAPHICS_LEVELS[i]))
	_add_row(grid, "Kakovost grafike", _graphics, Control.new())

	_fullscreen = CheckButton.new()
	_fullscreen.toggled.connect(func(on: bool): Settings.set_fullscreen(on))
	_add_row(grid, "Celozaslonski način", _fullscreen, Control.new())

	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0, 4)
	box.add_child(spacer)

	back_button = UiKit.menu_item("Nazaj", func(): closed.emit(), 26)
	box.add_child(back_button)

	Settings.changed.connect(refresh)
	refresh()


func refresh() -> void:
	if _volume == null:
		return
	_volume.set_value_no_signal(Settings.master_volume)
	_volume_value.text = "%d %%" % roundi(Settings.master_volume * 100.0)
	_sensitivity.set_value_no_signal(Settings.mouse_sensitivity)
	_sensitivity_value.text = "%.1fx" % Settings.mouse_sensitivity
	_invert.set_pressed_no_signal(Settings.invert_y)
	_camera_mode.select(0 if Settings.camera_mode == "always" else 1)
	_fullscreen.set_pressed_no_signal(Settings.is_fullscreen())
	_graphics.select(maxi(0, Settings.GRAPHICS_LEVELS.find(Settings.graphics)))


func focus_first() -> void:
	refresh()
	_volume.grab_focus.call_deferred()


func _add_row(grid: GridContainer, text: String, control: Control, value: Control) -> void:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", 19)
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	grid.add_child(l)
	control.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	control.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	grid.add_child(control)
	value.custom_minimum_size = Vector2(56, 0)
	grid.add_child(value)


func _slider(min_v: float, max_v: float, step: float) -> HSlider:
	var s := HSlider.new()
	s.min_value = min_v
	s.max_value = max_v
	s.step = step
	s.custom_minimum_size = Vector2(180, 24)
	return s


func _value_label() -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", 16)
	l.modulate = Color(1, 1, 1, 0.7)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	return l
