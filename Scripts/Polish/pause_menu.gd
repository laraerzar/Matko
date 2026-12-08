extends CanvasLayer
## Meni za pavzo (Esc) z zamegljenim ozadjem + celozaslonski način (F11).
## Autoload: PauseMenu
##
## Esc odpre pavzo samo, ko ni odprta kakšna uganka/minigra, ki Esc uporablja sama
## (npr. terminal na postaji, pica v pekarni) – tam Esc še naprej zapre uganko.

const UiKit := preload("res://Scripts/Polish/ui_kit.gd")
const SettingsPanel := preload("res://Scripts/Polish/settings_panel.gd")
const MAIN_MENU := "res://Scenes/main_menu/main_menu.tscn"
const MENU_X := 110.0

const BLUR_SHADER := """
shader_type canvas_item;
uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform float amount : hint_range(0.0, 1.0) = 0.0;
uniform vec4 tint : source_color = vec4(0.02, 0.03, 0.09, 0.55);

void fragment() {
	float lod = amount * 3.0;
	vec2 px = SCREEN_PIXEL_SIZE * (1.0 + lod * 2.0);
	vec3 c = vec3(0.0);
	for (int x = -1; x <= 1; x++) {
		for (int y = -1; y <= 1; y++) {
			c += textureLod(screen_tex, SCREEN_UV + vec2(float(x), float(y)) * px, lod).rgb;
		}
	}
	c /= 9.0;
	float side = 1.0 - smoothstep(0.0, 0.6, UV.x);
	c = mix(c, tint.rgb, clamp(tint.a * amount + side * 0.4 * amount, 0.0, 1.0));
	COLOR = vec4(c, 1.0);
}
"""

var _blur: ColorRect
var _blur_mat: ShaderMaterial
var _column: VBoxContainer
var _subtitle: Label
var _items: Array[Button] = []
var _settings: PanelContainer
var _hint: Label
var _open := false
var _prev_mouse_mode := Input.MOUSE_MODE_VISIBLE


func _ready() -> void:
	layer = 110
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_ui()
	visible = false


func _input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed and not event.echo):
		return
	var key := (event as InputEventKey).physical_keycode

	if key == KEY_F11:
		Settings.toggle_fullscreen()
		get_viewport().set_input_as_handled()
		return

	if key != KEY_ESCAPE:
		return
	if _open:
		if _settings.visible:
			_show_settings(false)
		else:
			close()
		get_viewport().set_input_as_handled()
	elif _can_pause():
		open()
		get_viewport().set_input_as_handled()


func _can_pause() -> bool:
	var tree := get_tree()
	if tree.paused or SceneTransition.is_busy():
		return false
	var scene := tree.current_scene
	if scene == null or scene.scene_file_path == MAIN_MENU:
		return false
	# Stanja v scenah, kjer Esc/tipke pripadajo sceni sami
	for flag in ["puzzle_open", "intro_active", "message_active"]:
		if scene.get(flag) == true:
			return false
	# Če je igralec "zamrznjen", je odprta neka minigra
	for body in scene.find_children("*", "CharacterBody3D", true, false):
		if body.has_method("set_frozen") and not body.is_physics_processing():
			return false
	return true


func open() -> void:
	if _open:
		return
	_open = true
	_prev_mouse_mode = Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().paused = true

	var planet := ""
	var scene_path := get_tree().current_scene.scene_file_path
	if scene_path == GameState.STATION_SCENE:
		planet = "Vesoljska postaja"
	elif GameState.current_planet != "":
		planet = GameState.planet_name(GameState.current_planet)
	_subtitle.text = planet.to_upper()
	_subtitle.visible = planet != ""

	visible = true
	_settings.visible = false
	_column.visible = true
	_column.modulate.a = 0.0
	_column.position.x = MENU_X - 50.0
	_hint.modulate.a = 0.0

	var t := create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	t.tween_method(_set_blur, 0.0, 1.0, 0.3)
	t.tween_property(_column, "modulate:a", 1.0, 0.3).set_delay(0.05)
	t.tween_property(_column, "position:x", MENU_X, 0.4).set_delay(0.05)
	t.tween_property(_hint, "modulate:a", 0.6, 0.4).set_delay(0.2)
	_items[0].grab_focus.call_deferred()


func close() -> void:
	if not _open:
		return
	_open = false
	get_tree().paused = false
	# Zajete miške (vrtenje kamere) ne vračamo – lahko bi se "zataknila".
	if _prev_mouse_mode != Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = _prev_mouse_mode
	var t := create_tween().set_parallel(true)
	t.tween_method(_set_blur, 1.0, 0.0, 0.18)
	t.tween_property(_column, "modulate:a", 0.0, 0.15)
	t.tween_property(_settings, "modulate:a", 0.0, 0.15)
	t.tween_property(_hint, "modulate:a", 0.0, 0.15)
	await t.finished
	if not _open:
		visible = false


func _set_blur(value: float) -> void:
	_blur_mat.set_shader_parameter("amount", value)


func _show_settings(on: bool) -> void:
	var from: Control = _settings
	var to: Control = _column
	if on:
		from = _column
		to = _settings
	var t := create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	t.tween_property(from, "modulate:a", 0.0, 0.15)
	t.tween_property(from, "position:x", MENU_X - 40.0, 0.15)
	await t.finished
	from.visible = false
	to.visible = true
	to.modulate.a = 0.0
	to.position.x = MENU_X - 40.0
	var t2 := create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	t2.tween_property(to, "modulate:a", 1.0, 0.25)
	t2.tween_property(to, "position:x", MENU_X, 0.3)
	if on:
		_settings.focus_first()
	else:
		_items[1].grab_focus.call_deferred()


# ---------- akcije ----------

func _on_main_menu() -> void:
	close()
	SceneTransition.change_scene(MAIN_MENU)


func _on_quit() -> void:
	get_tree().quit()


# ---------- UI ----------

func _build_ui() -> void:
	var shader := Shader.new()
	shader.code = BLUR_SHADER
	_blur_mat = ShaderMaterial.new()
	_blur_mat.shader = shader
	_blur = ColorRect.new()
	_blur.material = _blur_mat
	_blur.set_anchors_preset(Control.PRESET_FULL_RECT)
	_blur.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_blur)

	_column = VBoxContainer.new()
	_column.set_anchors_preset(Control.PRESET_CENTER_LEFT)
	_column.grow_vertical = Control.GROW_DIRECTION_BOTH
	_column.position.x = MENU_X
	_column.add_theme_constant_override("separation", 6)
	add_child(_column)

	_subtitle = UiKit.caption_label("", 18)
	_column.add_child(_subtitle)
	_column.add_child(UiKit.title_label("PAVZA", 84))

	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0, 26)
	_column.add_child(spacer)

	_items.append(UiKit.menu_item("Nadaljuj", close))
	_items.append(UiKit.menu_item("Nastavitve", func(): _show_settings(true)))
	_items.append(UiKit.menu_item("Glavni meni", _on_main_menu))
	_items.append(UiKit.menu_item("Izhod iz igre", _on_quit))
	for b in _items:
		_column.add_child(b)

	_settings = SettingsPanel.new()
	_settings.set_anchors_preset(Control.PRESET_CENTER_LEFT)
	_settings.grow_vertical = Control.GROW_DIRECTION_BOTH
	_settings.position.x = MENU_X
	_settings.visible = false
	_settings.closed.connect(func(): _show_settings(false))
	add_child(_settings)

	_hint = Label.new()
	_hint.text = "Esc – nadaljuj     ·     F11 – celozaslonski način"
	_hint.add_theme_font_size_override("font_size", 14)
	_hint.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_hint.offset_left = MENU_X + 22.0
	_hint.offset_top = -52.0
	_hint.offset_bottom = -28.0
	_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_hint)
