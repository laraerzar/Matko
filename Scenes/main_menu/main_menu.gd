extends Control
## Glavni meni: Matko stoji na majhnem planetu v vesolju (meglice, zvezde, asteroidi),
## na levi je naslov in meni. Vse je zgrajeno v kodi, .tscn je samo koren.

const UiKit := preload("res://Scripts/Polish/ui_kit.gd")
const SettingsPanel := preload("res://Scripts/Polish/settings_panel.gd")

const MATKO_SCENE := "res://Scenes/matko.tscn"
const MUSIC := "res://Assets/Music/starwalk.mp3"
const PLANET_TEXTURES := [
	"res://Assets/Sprites/planets/planet06.png",
	"res://Assets/Sprites/planets/planet09.png",
	"res://Assets/Sprites/planets/planet02.png",
]
const MENU_X := 110.0
const HERO_POS := Vector3(2.9, 0.0, 0.0)
const PLANETOID_RADIUS := 2.3
const PLANET_SPIN := 0.1  # rad/s
const CAM_POS := Vector3(0.0, 1.6, 10.2)
const CAM_LOOK := Vector3(0.7, 1.15, 0.0)

const SKY_SHADER := "res://Scripts/Polish/space_sky.gdshader"

const VIGNETTE_SHADER := """
shader_type canvas_item;
void fragment() {
	vec2 uv = UV - 0.5;
	float v = smoothstep(0.38, 0.95, length(uv * vec2(1.0, 1.15)));
	float side = (1.0 - smoothstep(0.0, 0.5, UV.x)) * 0.55;
	float bottom = smoothstep(0.78, 1.0, UV.y) * 0.55;  // mirnejše ozadje za namige tipk
	COLOR = vec4(0.005, 0.005, 0.03, clamp(v * 0.75 + side + bottom, 0.0, 0.92));
}
"""

var _cam: Camera3D
var _hero: Node3D
var _matko: Node3D
var _anim: AnimationPlayer
var _idle := ""
var _jump := ""
var _planetoid: MeshInstance3D
var _ring: MeshInstance3D
var _far: Node3D
var _rocks: Array[MeshInstance3D] = []
var _rock_spin: Array[Vector3] = []

var _menu: VBoxContainer
var _items: Array[Button] = []
var _settings_item: Button
var _settings: PanelContainer
var _hints: HBoxContainer
var _music: AudioStreamPlayer

var _time := 0.0
var _dolly := 5.0
var _look_shift := Vector3.ZERO
var _parallax := Vector2.ZERO
var _starting := false


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().paused = false
	_build_world()
	_build_ui()
	_start_music()
	_play_intro()


func _process(delta: float) -> void:
	_time += delta

	# Paralaksa z miško + rahlo "dihanje" kamere
	var vp_size := get_viewport_rect().size
	if vp_size.x > 0.0 and vp_size.y > 0.0:
		var m := get_viewport().get_mouse_position() / vp_size - Vector2(0.5, 0.5)
		_parallax = _parallax.lerp(m * 2.0, 1.0 - exp(-3.0 * delta))
	if _cam != null:
		_cam.position = CAM_POS + Vector3(
			_parallax.x * 0.35 + sin(_time * 0.13) * 0.2,
			-_parallax.y * 0.2 + sin(_time * 0.19) * 0.1,
			_dolly)
		_cam.look_at(CAM_LOOK + _look_shift + Vector3(_parallax.x * 0.1, 0.0, 0.0), Vector3.UP)
	if _far != null:
		_far.position = Vector3(-_parallax.x * 0.8, _parallax.y * 0.4, 0.0)

	if _planetoid != null:
		_planetoid.rotation.y += delta * PLANET_SPIN
	if _ring != null:
		_ring.rotate_object_local(Vector3.UP, delta * 0.25)
	if _matko != null:
		# Matko stoji na planetu, zato se vrti skupaj z njim (enaka smer in hitrost)
		_matko.rotation.y = -0.45 + (_planetoid.rotation.y if _planetoid != null else 0.0)

	for i in _rocks.size():
		var r := _rocks[i]
		r.rotation += _rock_spin[i] * delta
		r.position.y += sin(_time * 0.5 + i) * delta * 0.06


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if (event as InputEventKey).physical_keycode == KEY_ESCAPE and _settings.visible:
			_show_settings(false)
			get_viewport().set_input_as_handled()


# ---------- 3D svet ----------

var _vp: SubViewport


func _on_graphics_changed() -> void:
	Settings.apply_viewport(_vp)


func _build_world() -> void:
	var container := SubViewportContainer.new()
	container.set_anchors_preset(Control.PRESET_FULL_RECT)
	container.stretch = true
	container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(container)

	var vp := SubViewport.new()
	vp.own_world_3d = true
	container.add_child(vp)
	# Glajenje robov in ločljivost glede na nastavitev kakovosti grafike
	_vp = vp
	Settings.apply_viewport(vp)
	Settings.graphics_changed.connect(_on_graphics_changed)

	# Okolje: nebo s shaderjem, glow za zvezde in robne luči
	var sky_mat := ShaderMaterial.new()
	sky_mat.shader = load(SKY_SHADER)
	var sky := Sky.new()
	sky.sky_material = sky_mat
	sky.radiance_size = Sky.RADIANCE_SIZE_64

	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.35, 0.38, 0.65)
	env.ambient_light_energy = 0.55
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.05
	env.glow_enabled = true
	env.glow_intensity = 0.9
	env.glow_strength = 1.0
	env.glow_bloom = 0.05
	env.glow_hdr_threshold = 0.9
	var world_env := WorldEnvironment.new()
	world_env.environment = env
	vp.add_child(world_env)

	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-32, 38, 0)
	key.light_color = Color(1.0, 0.93, 0.84)
	key.light_energy = 1.35
	key.shadow_enabled = true
	vp.add_child(key)

	var rim := OmniLight3D.new()
	rim.position = HERO_POS + Vector3(2.2, 3.2, -2.8)
	rim.light_color = Color(0.3, 0.85, 1.0)
	rim.light_energy = 5.0
	rim.omni_range = 9.0
	vp.add_child(rim)

	var fill := OmniLight3D.new()
	fill.position = HERO_POS + Vector3(-3.5, 1.0, 3.5)
	fill.light_color = Color(0.65, 0.45, 1.0)
	fill.light_energy = 1.4
	fill.omni_range = 10.0
	vp.add_child(fill)

	_cam = Camera3D.new()
	_cam.fov = 40.0
	vp.add_child(_cam)

	_far = Node3D.new()
	vp.add_child(_far)
	_add_far_planets()
	_add_rocks(vp)

	_hero = Node3D.new()
	_hero.position = HERO_POS
	vp.add_child(_hero)
	_add_planetoid()
	_add_matko()


func _add_planetoid() -> void:
	var noise := FastNoiseLite.new()
	noise.noise_type = FastNoiseLite.TYPE_CELLULAR
	noise.frequency = 0.02
	noise.cellular_return_type = FastNoiseLite.RETURN_DISTANCE
	noise.fractal_type = FastNoiseLite.FRACTAL_FBM
	noise.fractal_octaves = 3

	var ramp := Gradient.new()
	ramp.set_color(0, Color(0.20, 0.14, 0.38))
	ramp.set_color(1, Color(0.62, 0.52, 0.85))
	ramp.add_point(0.55, Color(0.40, 0.30, 0.66))

	var albedo := NoiseTexture2D.new()
	albedo.width = 512
	albedo.height = 256
	albedo.seamless = true
	albedo.noise = noise
	albedo.color_ramp = ramp

	var normal := NoiseTexture2D.new()
	normal.width = 512
	normal.height = 256
	normal.seamless = true
	normal.noise = noise
	normal.as_normal_map = true
	normal.bump_strength = 6.0

	var mat := StandardMaterial3D.new()
	mat.albedo_texture = albedo
	mat.normal_enabled = true
	mat.normal_texture = normal
	mat.roughness = 0.95
	mat.rim_enabled = true
	mat.rim = 0.6
	mat.rim_tint = 0.3

	var mesh := SphereMesh.new()
	mesh.radius = PLANETOID_RADIUS
	mesh.height = PLANETOID_RADIUS * 2.0
	mesh.radial_segments = 64
	mesh.rings = 32
	mesh.material = mat

	_planetoid = MeshInstance3D.new()
	_planetoid.mesh = mesh
	_planetoid.position = Vector3(0.0, -PLANETOID_RADIUS + 0.02, 0.0)
	_hero.add_child(_planetoid)

	# Svetleč obroč okoli planeta
	var ring_mesh := TorusMesh.new()
	ring_mesh.inner_radius = PLANETOID_RADIUS + 0.65
	ring_mesh.outer_radius = PLANETOID_RADIUS + 0.72
	ring_mesh.rings = 128
	ring_mesh.ring_segments = 8
	var ring_mat := StandardMaterial3D.new()
	ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ring_mat.albedo_color = UiKit.ACCENT
	ring_mat.emission_enabled = true
	ring_mat.emission = UiKit.ACCENT
	ring_mat.emission_energy_multiplier = 2.5
	ring_mesh.material = ring_mat

	_ring = MeshInstance3D.new()
	_ring.mesh = ring_mesh
	_ring.position = _planetoid.position
	_ring.rotation_degrees = Vector3(12, 0, -14)
	_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_hero.add_child(_ring)


func _add_matko() -> void:
	if not ResourceLoader.exists(MATKO_SCENE):
		return
	_matko = load(MATKO_SCENE).instantiate() as Node3D
	_hero.add_child(_matko)
	_anim = _matko.get_node_or_null("AnimationPlayer")
	if _anim == null:
		return
	_idle = _find_anim("idle")
	# Animacije skoka iz modela NE uporabljamo (izgleda kot počep in pusti
	# kosti v napačni pozi) – Matko v meniju le stoji in se počasi obrača.
	_jump = ""
	if _idle != "":
		_anim.get_animation(_idle).loop_mode = Animation.LOOP_LINEAR
		_anim.play(_idle)
	if _jump != "":
		_anim.animation_finished.connect(_on_anim_finished)
		_schedule_jump()


func _add_far_planets() -> void:
	var spots := [Vector3(-10.0, 5.5, -26.0), Vector3(11.0, 4.2, -30.0), Vector3(8.5, -4.6, -20.0)]
	var sizes := [7.0, 5.0, 3.2]
	var tints := [Color(0.75, 0.75, 0.85), Color(0.7, 0.7, 0.8), Color(0.9, 0.9, 1.0)]
	for i in PLANET_TEXTURES.size():
		if not ResourceLoader.exists(PLANET_TEXTURES[i]):
			continue
		var tex: Texture2D = load(PLANET_TEXTURES[i])
		var s := Sprite3D.new()
		s.texture = tex
		s.pixel_size = sizes[i] / float(tex.get_width())
		s.position = spots[i]
		s.shaded = false
		s.modulate = tints[i]
		s.rotation.z = randf() * TAU
		_far.add_child(s)


func _add_rocks(parent: Node) -> void:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.42, 0.38, 0.55)
	mat.roughness = 1.0
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var placed := 0
	while placed < 16:
		var pos := Vector3(rng.randf_range(-11.0, 13.0), rng.randf_range(-5.0, 6.0), rng.randf_range(-14.0, -3.0))
		# Ne pred Matka in ne čez meni
		if pos.x > 0.0 and pos.x < 5.0 and pos.y > -2.5 and pos.y < 4.0:
			continue
		var mesh := SphereMesh.new()
		var r := rng.randf_range(0.15, 0.5)
		mesh.radius = r
		mesh.height = r * 2.0 * rng.randf_range(0.7, 1.0)
		mesh.radial_segments = 7
		mesh.rings = 4
		mesh.material = mat
		var rock := MeshInstance3D.new()
		rock.mesh = mesh
		rock.position = pos
		rock.rotation = Vector3(rng.randf() * TAU, rng.randf() * TAU, 0.0)
		parent.add_child(rock)
		_rocks.append(rock)
		_rock_spin.append(Vector3(rng.randf_range(-0.4, 0.4), rng.randf_range(-0.4, 0.4), rng.randf_range(-0.2, 0.2)))
		placed += 1


func _find_anim(keyword: String) -> String:
	for anim_name in _anim.get_animation_list():
		if String(anim_name).to_lower().ends_with("|" + keyword):
			return anim_name
	return ""


func _schedule_jump() -> void:
	await get_tree().create_timer(randf_range(6.0, 9.0)).timeout
	if is_inside_tree() and _anim != null and not _starting:
		_anim.play(_jump, 0.2)


func _on_anim_finished(anim_name: StringName) -> void:
	if String(anim_name) == _jump and not _starting:
		# Animacija skoka premika kosti, ki jih "idle" ne pozna – ponastavi pozo
		for skel in _matko.find_children("*", "Skeleton3D", true, false):
			(skel as Skeleton3D).reset_bone_poses()
		_anim.play(_idle, 0.25)
		_schedule_jump()


# ---------- UI ----------

func _build_ui() -> void:
	var shader := Shader.new()
	shader.code = VIGNETTE_SHADER
	var mat := ShaderMaterial.new()
	mat.shader = shader
	var vignette := ColorRect.new()
	vignette.material = mat
	vignette.set_anchors_preset(Control.PRESET_FULL_RECT)
	vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(vignette)

	_menu = VBoxContainer.new()
	_menu.set_anchors_preset(Control.PRESET_CENTER_LEFT)
	_menu.grow_vertical = Control.GROW_DIRECTION_BOTH
	_menu.position.x = MENU_X
	_menu.add_theme_constant_override("separation", 4)
	add_child(_menu)

	var title := UiKit.title_label("MATKO", 132)
	_menu.add_child(title)
	var caption := UiKit.caption_label("Vesoljska pustolovščina med planeti znanja", 14)
	caption.add_theme_font_override("font", UiKit.display_font(700, 3))
	_menu.add_child(caption)

	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0, 44)
	_menu.add_child(spacer)

	if SaveGame.has_save():
		_items.append(UiKit.menu_item("Nadaljuj", _on_continue, 34))
		_items.append(UiKit.menu_item("Nova igra", _on_start))
	else:
		_items.append(UiKit.menu_item("Začni igro", _on_start, 34))
	_settings_item = UiKit.menu_item("Nastavitve", func(): _show_settings(true))
	_items.append(_settings_item)
	_items.append(UiKit.menu_item("Izhod", func(): get_tree().quit()))
	for b in _items:
		_menu.add_child(b)
		if b.text == "Nadaljuj":
			# Kje si ostal, npr. "Planet merskih enot · 1/3"
			var where := Label.new()
			where.text = SaveGame.describe()
			where.add_theme_font_size_override("font_size", 15)
			where.modulate = Color(1, 1, 1, 0.55)
			var pad := MarginContainer.new()
			pad.add_theme_constant_override("margin_left", 24)
			pad.add_theme_constant_override("margin_top", -6)
			pad.add_child(where)
			_menu.add_child(pad)

	_settings = SettingsPanel.new()
	_settings.set_anchors_preset(Control.PRESET_CENTER_LEFT)
	_settings.grow_vertical = Control.GROW_DIRECTION_BOTH
	_settings.position.x = MENU_X
	_settings.visible = false
	_settings.closed.connect(func(): _show_settings(false))
	add_child(_settings)

	_hints = HBoxContainer.new()
	_hints.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_hints.offset_left = MENU_X + 22.0
	_hints.offset_right = -40.0
	_hints.offset_top = -58.0
	_hints.offset_bottom = -26.0
	_hints.alignment = BoxContainer.ALIGNMENT_END
	_hints.add_theme_constant_override("separation", 24)
	_hints.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_hints)
	_hints.add_child(UiKit.key_hint("WASD", "premikanje"))
	_hints.add_child(UiKit.key_hint("Presledek", "skok"))
	_hints.add_child(UiKit.key_hint("Miška" if Settings.camera_mode == "always" else "Desni klik", "kamera"))
	_hints.add_child(UiKit.key_hint("E", "interakcija"))
	_hints.add_child(UiKit.key_hint("Esc", "pavza"))


func _play_intro() -> void:
	_menu.modulate.a = 0.0
	_menu.position.x = MENU_X - 70.0
	_hints.modulate.a = 0.0
	for b in _items:
		b.modulate.a = 0.0

	var t := create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	t.tween_property(self, "_dolly", 0.0, 2.4)
	t.tween_property(_menu, "modulate:a", 1.0, 0.8).set_delay(0.35)
	t.tween_property(_menu, "position:x", MENU_X, 1.0).set_delay(0.35)
	for i in _items.size():
		t.tween_property(_items[i], "modulate:a", 1.0, 0.4).set_delay(0.8 + i * 0.1)
	t.tween_property(_hints, "modulate:a", 1.0, 0.8).set_delay(1.3)
	await get_tree().create_timer(0.9).timeout
	if is_inside_tree() and not _starting:
		_items[0].grab_focus()


func _show_settings(on: bool) -> void:
	var from: Control = _settings
	var to: Control = _menu
	if on:
		from = _menu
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
		_settings_item.grab_focus.call_deferred()


func _start_music() -> void:
	if not ResourceLoader.exists(MUSIC):
		return
	# Glasbo predvaja AudioDirector – se pretopi v glasbo naslednje scene
	AudioDirector.play_music(load(MUSIC), -6.0)


func _on_start() -> void:
	if _starting:
		return
	_starting = true
	for b in _items:
		b.disabled = true

	var t := create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	t.tween_property(_menu, "modulate:a", 0.0, 0.4)
	t.tween_property(_menu, "position:x", MENU_X - 60.0, 0.5)
	t.tween_property(_hints, "modulate:a", 0.0, 0.3)
	t.tween_property(self, "_dolly", -2.2, 1.2)
	t.tween_property(self, "_look_shift", (HERO_POS - CAM_LOOK) * 0.6 + Vector3(0.0, 0.9, 0.0), 1.2)
	await get_tree().create_timer(0.55).timeout
	GameState.start_game()


func _on_continue() -> void:
	if _starting:
		return
	_starting = true
	for b in _items:
		b.disabled = true
	var t := create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	t.tween_property(_menu, "modulate:a", 0.0, 0.4)
	t.tween_property(_menu, "position:x", MENU_X - 60.0, 0.5)
	t.tween_property(_hints, "modulate:a", 0.0, 0.3)
	t.tween_property(self, "_dolly", -2.2, 1.2)
	t.tween_property(self, "_look_shift", (HERO_POS - CAM_LOOK) * 0.6 + Vector3(0.0, 0.9, 0.0), 1.2)
	await get_tree().create_timer(0.55).timeout
	if not SaveGame.continue_game():
		GameState.start_game()
