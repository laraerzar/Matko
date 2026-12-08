extends Node
## Skupna UI tema za celo igro + "juice" na gumbih (povečava ob hoverju, klik zvok).
## Autoload: UiPolish
##
## Tema se nastavi na vsak "vrhnji" Control (tisti, ki nima Control starša),
## zato velja za vse UI-je, tudi tiste v CanvasLayer-jih. Kjer je kdo v sceni
## ročno nastavil svoj stil (theme_override_*), ta še vedno zmaga.

const USE_CUSTOM_FONT := true
const FONT_NAMES := ["Nunito", "Fredoka", "Baloo 2", "Ubuntu", "Noto Sans", "Segoe UI"]

const CLICK_SOUND := "res://Assets/Audio/tone1.ogg"
const CLICK_VOLUME_DB := -14.0

const ACCENT := Color("4cc9f0")
const ACCENT_WARM := Color("ffd166")
const BTN_BG := Color(0.12, 0.16, 0.32, 0.94)
const BTN_BG_HOVER := Color(0.17, 0.23, 0.45, 0.97)
const BTN_BG_PRESSED := Color(0.08, 0.11, 0.24, 0.97)
const PANEL_BG := Color(0.06, 0.08, 0.18, 0.92)
const TEXT := Color(0.94, 0.96, 1.0)

var theme: Theme
var _click: AudioStreamPlayer
var _hover: AudioStreamPlayer
var _last_hover_ms := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	theme = _build_theme()

	if ResourceLoader.exists(CLICK_SOUND):
		_click = AudioStreamPlayer.new()
		_click.stream = load(CLICK_SOUND)
		_click.volume_db = CLICK_VOLUME_DB
		add_child(_click)
		_hover = AudioStreamPlayer.new()
		_hover.stream = _click.stream
		_hover.volume_db = CLICK_VOLUME_DB - 8.0
		_hover.pitch_scale = 1.6
		add_child(_hover)

	get_tree().node_added.connect(_on_node_added)
	# Nodi, ki so že v drevesu (npr. drugi autoloadi)
	for n in get_tree().root.find_children("*", "Control", true, false):
		_on_node_added(n)


func _on_node_added(node: Node) -> void:
	if node is Control:
		var c := node as Control
		if c.theme == null and not (c.get_parent() is Control):
			c.theme = theme
	if node is BaseButton:
		_add_juice(node as BaseButton)


# ---------- juice na gumbih ----------

func _add_juice(b: BaseButton) -> void:
	if b.has_meta("_polish_juice"):
		return
	b.set_meta("_polish_juice", true)
	b.pressed.connect(_on_pressed)
	if b.has_meta("_no_juice"):
		return
	b.mouse_entered.connect(_on_hover.bind(b, true))
	b.mouse_exited.connect(_on_hover.bind(b, false))
	b.button_down.connect(_scale_to.bind(b, 0.95, 0.06))
	b.button_up.connect(_on_button_up.bind(b))


## Tih "tick" ob prehodu čez menijsko postavko (omejen, da ne "drdra").
func play_hover() -> void:
	if _hover == null:
		return
	var now := Time.get_ticks_msec()
	if now - _last_hover_ms < 60:
		return
	_last_hover_ms = now
	_hover.play()


func _on_hover(b: BaseButton, entered: bool) -> void:
	if entered and b.disabled:
		return
	_scale_to(b, 1.06 if entered else 1.0, 0.14)


func _on_button_up(b: BaseButton) -> void:
	var hovered := b.get_global_rect().has_point(b.get_global_mouse_position())
	_scale_to(b, 1.06 if hovered else 1.0, 0.12)


func _scale_to(b: BaseButton, target: float, time: float) -> void:
	if not is_instance_valid(b) or not b.is_inside_tree():
		return
	b.pivot_offset = b.size / 2.0
	if b.has_meta("_polish_tween"):
		var old: Tween = b.get_meta("_polish_tween")
		if old != null and old.is_valid():
			old.kill()
	var t := b.create_tween()
	t.tween_property(b, "scale", Vector2.ONE * target, time) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	b.set_meta("_polish_tween", t)


func _on_pressed() -> void:
	if _click != null:
		_click.pitch_scale = randf_range(0.95, 1.08)
		_click.play()


# ---------- tema ----------

func _box(bg: Color, border: Color, border_w: int, radius: int, margin_h: float, margin_v: float, shadow: int = 0) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(border_w)
	s.set_corner_radius_all(radius)
	s.content_margin_left = margin_h
	s.content_margin_right = margin_h
	s.content_margin_top = margin_v
	s.content_margin_bottom = margin_v
	s.anti_aliasing = true
	if shadow > 0:
		s.shadow_color = Color(0, 0, 0, 0.35)
		s.shadow_size = shadow
		s.shadow_offset = Vector2(0, shadow * 0.5)
	return s


func _build_theme() -> Theme:
	var t := Theme.new()

	if USE_CUSTOM_FONT:
		var f := SystemFont.new()
		f.font_names = PackedStringArray(FONT_NAMES)
		f.font_weight = 600
		f.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
		t.default_font = f

	# Button
	t.set_stylebox("normal", "Button", _box(BTN_BG, Color(ACCENT, 0.45), 2, 12, 14, 6, 4))
	t.set_stylebox("hover", "Button", _box(BTN_BG_HOVER, ACCENT, 2, 12, 14, 6, 6))
	t.set_stylebox("pressed", "Button", _box(BTN_BG_PRESSED, ACCENT_WARM, 2, 12, 14, 6, 2))
	t.set_stylebox("disabled", "Button", _box(Color(0.2, 0.22, 0.28, 0.6), Color(1, 1, 1, 0.1), 2, 12, 14, 6))
	var focus := _box(Color(0, 0, 0, 0), Color(ACCENT_WARM, 0.8), 2, 13, 0, 0)
	focus.draw_center = false
	focus.set_expand_margin_all(2)
	t.set_stylebox("focus", "Button", focus)
	t.set_color("font_color", "Button", TEXT)
	t.set_color("font_hover_color", "Button", Color.WHITE)
	t.set_color("font_focus_color", "Button", Color.WHITE)
	t.set_color("font_pressed_color", "Button", ACCENT_WARM)
	t.set_color("font_hover_pressed_color", "Button", ACCENT_WARM)
	t.set_color("font_disabled_color", "Button", Color(1, 1, 1, 0.35))

	# Panel / PanelContainer
	t.set_stylebox("panel", "Panel", _box(PANEL_BG, Color(ACCENT, 0.35), 2, 16, 0, 0, 10))
	t.set_stylebox("panel", "PanelContainer", _box(PANEL_BG, Color(ACCENT, 0.35), 2, 16, 14, 12, 10))

	# Label – rahla senca za boljšo berljivost
	t.set_color("font_color", "Label", TEXT)
	t.set_color("font_shadow_color", "Label", Color(0, 0, 0, 0.45))
	t.set_constant("shadow_offset_x", "Label", 0)
	t.set_constant("shadow_offset_y", "Label", 2)

	# LineEdit
	t.set_stylebox("normal", "LineEdit", _box(Color(0.04, 0.06, 0.14, 0.95), Color(ACCENT, 0.4), 2, 10, 10, 6))
	t.set_stylebox("focus", "LineEdit", _box(Color(0, 0, 0, 0), ACCENT, 2, 10, 10, 6))
	t.set_color("font_color", "LineEdit", TEXT)

	# Slider
	var track := _box(Color(0.04, 0.06, 0.14, 0.95), Color(ACCENT, 0.3), 1, 4, 0, 3)
	t.set_stylebox("slider", "HSlider", track)
	t.set_stylebox("grabber_area", "HSlider", _box(ACCENT, ACCENT, 0, 4, 0, 3))
	t.set_stylebox("grabber_area_highlight", "HSlider", _box(ACCENT_WARM, ACCENT_WARM, 0, 4, 0, 3))

	# ProgressBar
	t.set_stylebox("background", "ProgressBar", _box(Color(0.04, 0.06, 0.14, 0.95), Color(ACCENT, 0.3), 1, 8, 0, 2))
	t.set_stylebox("fill", "ProgressBar", _box(ACCENT, ACCENT, 0, 8, 0, 2))

	return t
