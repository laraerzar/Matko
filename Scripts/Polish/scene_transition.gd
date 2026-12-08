extends CanvasLayer
## Prehodi med scenami: krožna "zaslonka" (iris) + utišanje zvoka
## in napis z imenom planeta ob prihodu.
## Autoload: SceneTransition
##
## GameState kliče SceneTransition.change_scene(pot, naslov, podnaslov).
## Scene, ki jih drugi skripti zamenjajo neposredno (change_scene_to_file),
## se samodejno vsaj lepo "odprejo" iz teme.

const UiKit := preload("res://Scripts/Polish/ui_kit.gd")
const CLOSE_TIME := 0.45
const OPEN_TIME := 0.55

const IRIS_SHADER := """
shader_type canvas_item;
uniform float progress : hint_range(0.0, 1.0) = 1.0; // 0 = odprto, 1 = zaprto
uniform vec4 fill : source_color = vec4(0.02, 0.02, 0.07, 1.0);
uniform vec4 edge : source_color = vec4(1.0, 0.82, 0.4, 1.0);

void fragment() {
	vec2 uv = UV - 0.5;
	uv.x *= SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x;
	float r = (1.0 - progress) * 1.15 - 0.02;
	float d = length(uv);
	float inside = smoothstep(r - 0.004, r + 0.004, d);
	float ring = (1.0 - smoothstep(0.0, 0.012, abs(d - r))) * step(0.001, r) * (1.0 - progress);
	vec3 col = mix(fill.rgb, edge.rgb, ring);
	COLOR = vec4(col, max(inside, ring * 0.9));
}
"""

var _iris: ColorRect
var _mat: ShaderMaterial
var _banner: VBoxContainer
var _banner_title: Label
var _banner_sub: Label
var _busy := false
var _last_scene: Node = null
var _fade := 0.0  # 0..1 – faktor glasnosti med prehodom


func _ready() -> void:
	layer = 120
	process_mode = Node.PROCESS_MODE_ALWAYS

	var shader := Shader.new()
	shader.code = IRIS_SHADER
	_mat = ShaderMaterial.new()
	_mat.shader = shader
	_iris = ColorRect.new()
	_iris.material = _mat
	_iris.set_anchors_preset(Control.PRESET_FULL_RECT)
	_iris.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_iris)
	_set_progress(1.0)

	_build_banner()

	Settings.changed.connect(_apply_volume)
	_apply_volume()


func _process(_delta: float) -> void:
	if _busy:
		return
	var current := get_tree().current_scene
	if current != null and current != _last_scene:
		_last_scene = current
		_set_progress(1.0)
		_set_fade(0.0)
		_open()


func is_busy() -> bool:
	return _busy


func change_scene(path: String, title: String = "", subtitle: String = "") -> void:
	if _busy:
		return
	_busy = true
	_iris.mouse_filter = Control.MOUSE_FILTER_STOP

	var t := create_tween().set_parallel(true)
	t.tween_method(_set_progress, 0.0, 1.0, CLOSE_TIME).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	t.tween_method(_set_fade, _fade, 0.0, CLOSE_TIME)
	await t.finished

	get_tree().paused = false
	get_tree().change_scene_to_file(path)
	await get_tree().process_frame
	await get_tree().process_frame
	_last_scene = get_tree().current_scene
	await get_tree().create_timer(0.1).timeout
	_open()
	if title != "":
		_show_banner(title, subtitle)


func _open() -> void:
	_busy = true
	_iris.mouse_filter = Control.MOUSE_FILTER_STOP
	var t := create_tween().set_parallel(true)
	t.tween_method(_set_progress, 1.0, 0.0, OPEN_TIME).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	t.tween_method(_set_fade, _fade, 1.0, OPEN_TIME * 1.6)
	await t.finished
	_iris.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_busy = false


func _set_progress(value: float) -> void:
	_mat.set_shader_parameter("progress", value)


# ---------- napis ob prihodu ----------

func _build_banner() -> void:
	_banner = VBoxContainer.new()
	_banner.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_banner.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_banner.offset_top = 70
	_banner.alignment = BoxContainer.ALIGNMENT_CENTER
	_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner.modulate.a = 0.0
	add_child(_banner)

	_banner_sub = UiKit.caption_label("", 18)
	_banner_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner.add_child(_banner_sub)
	_banner_title = UiKit.title_label("", 64)
	_banner_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner.add_child(_banner_title)


func _show_banner(title: String, subtitle: String) -> void:
	_banner_title.text = title
	_banner_sub.text = subtitle.to_upper()
	_banner_sub.visible = subtitle != ""
	_banner.modulate.a = 0.0
	_banner.position.y = 50
	var t := create_tween()
	t.set_parallel(true)
	t.tween_property(_banner, "modulate:a", 1.0, 0.5).set_delay(0.2)
	t.tween_property(_banner, "position:y", 70.0, 0.6).set_delay(0.2).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	t.chain().tween_interval(1.8)
	t.chain().tween_property(_banner, "modulate:a", 0.0, 0.6)


# ---------- glasnost ----------

func _set_fade(value: float) -> void:
	_fade = value
	_apply_volume()


func _apply_volume() -> void:
	# Master = glasnost iz nastavitev; med prehodom se utišajo samo zvoki scene
	# (vodilo "World"), glasba (vodilo "Music") pa teče naprej – glej AudioDirector.
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(Settings.master_volume, 0.0001)))
	var world := AudioServer.get_bus_index("World")
	if world != -1:
		AudioServer.set_bus_volume_db(world, linear_to_db(maxf(_fade, 0.0001)))
	else:
		AudioServer.set_bus_volume_db(0, linear_to_db(maxf(Settings.master_volume * _fade, 0.0001)))
