extends Node
## Enotna, "profesionalna" osvetlitev in videz vseh igralnih scen – brez spreminjanja .tscn.
## Autoload: ScenePolish
##
## Postavitev kot v igrah (3-točkovna osvetlitev + svetloba neba):
##  1. Svetloba neba (IBL): ambient in odsevi prihajajo iz "hemisfere" (glej space_sky.gdshader),
##     zato ima vsaka stran modela nekaj svetlobe. Vidno ozadje ostane vesolje z meglicami.
##  2. Glavna luč (key): če sveti preveč vodoravno, jo postavimo pod kot ~50° od zgoraj,
##     z mehkimi sencami.
##  3. Liki (Matko in NPC-ji): vsi modeli s skeletom dobijo posebno "render plast",
##     na katero svetita luči ob kameri (fill + rim) – glej camera_rig.gd.
##  4. Tonemapping AgX, blag SSAO + SSIL (odbita svetloba), glow.
## Izklop: ENABLED = false.

const ENABLED := true
const SKY_SHADER := "res://Scripts/Polish/space_sky.gdshader"
const SKIP_SCENES := ["res://Scenes/main_menu/main_menu.tscn"]
const CHARACTER_LAYER := 1 << 19
const MIN_KEY_ELEVATION := 0.6109  # 35°
const KEY_ELEVATION := 0.8727  # 50°

var _last_scene: Node = null
var _sky: Sky = null
# Okolja in luči trenutne scene – ob spremembi kakovosti jih nastavimo znova
var _envs: Array[Environment] = []
var _keys: Array[DirectionalLight3D] = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().node_added.connect(_on_node_added)
	Settings.graphics_changed.connect(_apply_quality)


# Liki, ki se pojavijo kasneje (npr. NPC-ji, ki jih scena ustvari med igro)
func _on_node_added(node: Node) -> void:
	if ENABLED and node is GeometryInstance3D and node.get_parent() is Skeleton3D:
		var gi := node as GeometryInstance3D
		gi.layers = gi.layers | CHARACTER_LAYER


func _process(_delta: float) -> void:
	var scene := get_tree().current_scene
	if scene == null or scene == _last_scene:
		return
	_last_scene = scene
	if not ENABLED or scene.scene_file_path in SKIP_SCENES:
		return
	_apply(scene)


func _apply(scene: Node) -> void:
	_envs.clear()
	_keys.clear()
	for node in scene.find_children("*", "WorldEnvironment", true, false):
		var we := node as WorldEnvironment
		if we.environment == null:
			continue
		var env := we.environment.duplicate() as Environment
		_setup_environment(env)
		we.environment = env
		_envs.append(env)

	for node in scene.find_children("*", "DirectionalLight3D", true, false):
		var light := node as DirectionalLight3D
		# Luči samo za like (fill/rim iz camera_rig.gd) pustimo pri miru – brez senc
		if light.light_cull_mask == CHARACTER_LAYER or light.has_meta("_no_polish"):
			continue
		_setup_key_light(light)
		_keys.append(light)

	_mark_characters(scene)
	_optimize_lights(scene)
	_apply_quality()


## Deli, ki so odvisni od nastavitve kakovosti (Settings.graphics).
func _apply_quality() -> void:
	for env in _envs:
		if env == null:
			continue
		env.ssao_enabled = Settings.graphics != "low"
		env.ssil_enabled = Settings.graphics == "high"
		env.glow_enabled = true  # poceni, plamen in lučke brez njega izgledajo plosko
	for light in _keys:
		if not is_instance_valid(light):
			continue
		light.directional_shadow_mode = Settings.q(
			DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS,
			DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS,
			DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS)
		light.directional_shadow_max_distance = Settings.q(35.0, 50.0, 70.0)
		light.directional_shadow_blend_splits = Settings.graphics == "high"


## Točkaste luči brez senc, ki so daleč od kamere, se izklopijo (distance fade) –
## v Forward+ vsaka luč stane pri vsakem pikslu v svojem dosegu.
func _optimize_lights(scene: Node) -> void:
	for node in scene.find_children("*", "Light3D", true, false):
		if node is DirectionalLight3D:
			continue
		var l := node as Light3D
		if not l.distance_fade_enabled:
			l.distance_fade_enabled = true
			l.distance_fade_begin = 40.0
			l.distance_fade_length = 10.0
			l.distance_fade_shadow = 20.0


func _setup_environment(env: Environment) -> void:
	# Ozadje + svetloba neba
	env.background_mode = Environment.BG_SKY
	env.sky = _get_sky()
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_sky_contribution = 1.0
	env.ambient_light_energy = 0.9
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY

	# Tonemapping
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = 1.0

	# Kontaktne sence – blago, da ne počrnijo obrazov
	env.ssao_radius = 0.8
	env.ssao_intensity = 1.0
	env.ssao_power = 1.2
	env.ssao_detail = 0.5

	# Odbita svetloba (barve se "prelivajo" na sosednje ploskve)
	env.ssil_radius = 3.0
	env.ssil_intensity = 0.6

	env.glow_enabled = true
	env.glow_intensity = 0.6
	env.glow_bloom = 0.02
	env.glow_hdr_threshold = 1.0

	env.adjustment_enabled = true
	env.adjustment_saturation = 1.1
	env.adjustment_contrast = 1.02


func _setup_key_light(light: DirectionalLight3D) -> void:
	# Smer, v katero luč sveti
	var dir := -light.global_transform.basis.z
	var elevation := asin(clampf(-dir.y, -1.0, 1.0))
	if elevation < MIN_KEY_ELEVATION:
		# Ohrani smer neba (azimut), le dvigni luč višje
		var flat := Vector3(dir.x, 0.0, dir.z)
		if flat.length() < 0.01:
			flat = Vector3(-0.4, 0.0, -1.0)
		flat = flat.normalized()
		var new_dir := (flat * cos(KEY_ELEVATION) + Vector3.DOWN * sin(KEY_ELEVATION)).normalized()
		var up := Vector3.UP if absf(new_dir.dot(Vector3.UP)) < 0.99 else Vector3.FORWARD
		light.global_basis = Basis.looking_at(new_dir, up)

	light.light_energy = clampf(light.light_energy, 1.1, 1.6)
	light.light_color = light.light_color.lerp(Color(1.0, 0.94, 0.85), 0.5)
	light.shadow_enabled = true
	light.shadow_blur = 1.2


## Vsi modeli s skeletom (Matko, NPC-ji) dobijo plast za luči likov.
func _mark_characters(scene: Node) -> void:
	for skel in scene.find_children("*", "Skeleton3D", true, false):
		for node in skel.find_children("*", "GeometryInstance3D", true, false):
			var gi := node as GeometryInstance3D
			gi.layers = gi.layers | CHARACTER_LAYER


func _get_sky() -> Sky:
	if _sky == null:
		var mat := ShaderMaterial.new()
		mat.shader = load(SKY_SHADER)
		_sky = Sky.new()
		_sky.sky_material = mat
		_sky.radiance_size = Sky.RADIANCE_SIZE_128
	return _sky
