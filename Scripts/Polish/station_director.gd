extends Node
## Vesoljska postaja kot pravi kosmodrom (doda ga space_station.gd).
##
##  - vrata za vkrcanje (VRATA A1) s tablo in lučko,
##  - steklen vkrcevalni most (kot na letališču) do ladje, ki je pristala ob ploščadi,
##  - tabla odhodov (čas, let, destinacija, področje, vrata, status) za VSE planete,
##  - ladje v ozadju, nevidne stene, da Matko ne skoči s ploščadi,
##  - board_and_depart(): Matko gre do vrat in skozi most, vrata ladje se odprejo/zaprejo,
##    most se odklopi, motorji se prižgejo, ladja vzleti in odleti (Presledek = preskoči).
##
## Ladja za destinacijo se izbere po indeksu v GameState.PLANET_ORDER, zato deluje
## tudi z novimi planeti brez sprememb.

const UiKit := preload("res://Scripts/Polish/ui_kit.gd")

const GATE_X := 8.0
const EDGE_Z := -5.5
const BRIDGE_LEN := 9.0
const SHIP_LENGTH := 13.0
const GATE_NAME := "A1"
const DOOR_OPEN_SOUND := "res://Assets/Audio/doorOpen_001.ogg"
const DOOR_CLOSE_SOUND := "res://Assets/Audio/doorClose_001.ogg"
const ENGINE_SOUND := "res://Assets/Audio/spaceEngineLarge_001.ogg"
const THRUST_SOUND := "res://Assets/Audio/thrusterFire_002.ogg"

var station: Node3D
var _ship: Node3D
var _ship_box := AABB()
var _bridge: Node3D
var _gate_doors: Array[MeshInstance3D] = []
var _hatch_doors: Array[MeshInstance3D] = []
var _hatch_frame: Node3D
var _gate_node: Node3D
var _ship_interior: MeshInstance3D
var _main_jets: Array[Node3D] = []
var _lift_jets: Array[Node3D] = []
var _matko_h := 3.0
var _open_h := 4.2
var _open_w := 2.9
var _gate_status_light: MeshInstance3D
var _gate_dest: Label3D
var _board_vp: SubViewport
var _board_rows: GridContainer
var _board_clock: Label
var _traffic: Array[Node3D] = []
var _traffic_speed: Array[float] = []

var _cam: Camera3D
var _cam_mode := ""
var _cam_shake := 0.0
var _cam_fixed_pos := Vector3.ZERO
var _skip := false
var _departing := false
var _time := 0.0
var _clock_timer := 0.0


# ======================================================================
#  POSTAVITEV
# ======================================================================

func setup(station_node: Node3D) -> void:
	station = station_node
	_hide_old_ships()
	_build_safety_walls()
	_measure_matko()
	_build_gate()
	_build_gate_interaction()
	_build_bridge()
	_dock_ship()
	_build_departure_board()
	_build_traffic()
	_retitle_terminal()
	_refresh_board()


func _process(delta: float) -> void:
	_time += delta

	# Utripanje lučke na vratih
	if _gate_status_light != null:
		var m := _gate_status_light.material_override as StandardMaterial3D
		if m != null:
			m.emission_energy_multiplier = 2.0 + sin(_time * 5.0) * 1.5

	# Ura na tabli odhodov
	_clock_timer -= delta
	if _clock_timer <= 0.0:
		_clock_timer = 0.5
		_refresh_board()

	# Promet v ozadju
	for i in _traffic.size():
		var t := _traffic[i]
		t.position.x += _traffic_speed[i] * delta
		if absf(t.position.x) > 140.0:
			t.position.x = -signf(_traffic_speed[i]) * 140.0
			t.position.y = randf_range(8.0, 26.0)

	_update_camera(delta)


# ---------- stare ladje in varnost ----------

func _hide_old_ships() -> void:
	var ships := station.get_node_or_null("Room/Ships")
	if ships == null:
		return
	for child in ships.get_children():
		if child is Node3D:
			(child as Node3D).visible = false


func _build_safety_walls() -> void:
	# Brez tega lahko Matko s skokom preskoči nizko ograjo in pade v vesolje
	var body := StaticBody3D.new()
	body.name = "SafetyWalls"
	# Svoja plast (5): igralec jih čuti, kamera pa ne (ne "zadeva" nevidnih sten)
	body.collision_layer = 1 << 4
	body.collision_mask = 0
	station.add_child(body)
	for z in [EDGE_Z - 0.25, 8.15]:
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(44.0, 6.0, 0.3)
		shape.shape = box
		shape.position = Vector3(0.0, 3.0, z)
		body.add_child(shape)


# ---------- mere (glede na Matka) ----------

## Izmeri Matka, da so vrata in most dovolj veliki (prej je glava šla skozi strop).
func _measure_matko() -> void:
	var model := station.get_node_or_null("Player/Matko") as Node3D
	var h := 3.0
	if model != null:
		var box := _aabb(model)
		if box.size.y > 0.5:
			h = box.size.y
	_matko_h = h
	_open_h = maxf(3.4, h * 1.4)
	_open_w = maxf(2.8, h * 0.95)


# ---------- materiali ----------

const HAZARD_SHADER := """
shader_type spatial;
uniform vec4 col_a : source_color = vec4(1.0, 0.75, 0.08, 1.0);
uniform vec4 col_b : source_color = vec4(0.04, 0.04, 0.05, 1.0);
void fragment() {
	vec3 wp = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float s = step(0.5, fract((wp.x + wp.y + wp.z) * 1.8));
	ALBEDO = mix(col_b.rgb, col_a.rgb, s);
	ROUGHNESS = 0.55;
	METALLIC = 0.2;
}
"""

# Izpuh motorja: aditivni stožec s tekočim šumom – vroče modro-belo jedro pri šobi,
# nato oranžno in rdeče, na koncu izgine. Rob stožca je prosojen.
const EXHAUST_SHADER := """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;
uniform vec4 core_color : source_color = vec4(0.78, 0.9, 1.0, 1.0);
uniform vec4 mid_color : source_color = vec4(1.0, 0.6, 0.22, 1.0);
uniform vec4 tail_color : source_color = vec4(0.85, 0.22, 0.06, 1.0);
uniform float intensity = 0.0;
uniform float seed = 0.0;
uniform float cone_height = 1.0;
uniform sampler2D noise_tex : repeat_enable, filter_linear;
varying float along_v;
void vertex() {
	along_v = 0.5 - VERTEX.y / cone_height;
}
void fragment() {
	float along = clamp(along_v, 0.0, 1.0);
	float facing = abs(dot(normalize(NORMAL), normalize(VIEW)));
	vec2 nuv = vec2(UV.x * 3.0 + seed, along * 1.3 - TIME * 2.8);
	float n1 = texture(noise_tex, nuv).r;
	float n2 = texture(noise_tex, nuv * 2.0 + vec2(0.37, -TIME * 1.7)).r;
	float turb = mix(0.45, 1.45, n1 * 0.65 + n2 * 0.35);
	float body = pow(facing, 1.6) * pow(1.0 - along, 1.3);
	vec3 col = mix(core_color.rgb * 1.8, mid_color.rgb, smoothstep(0.0, 0.3, along));
	col = mix(col, tail_color.rgb, smoothstep(0.3, 0.9, along));
	ALBEDO = col * body * turb * intensity;
}
"""

const GLOW_SHADER := """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;
uniform vec4 color : source_color = vec4(1.0, 0.62, 0.3, 1.0);
uniform float intensity = 0.0;
void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}
void fragment() {
	float d = length(UV - 0.5) * 2.0;
	float g = pow(clamp(1.0 - d, 0.0, 1.0), 2.4);
	ALBEDO = color.rgb * g * intensity;
}
"""

var _hazard_mat: ShaderMaterial
var _exhaust_shader: Shader
var _glow_shader: Shader
var _flame_noise: NoiseTexture2D
var _smoke: CPUParticles3D


func _hazard() -> ShaderMaterial:
	if _hazard_mat == null:
		var sh := Shader.new()
		sh.code = HAZARD_SHADER
		_hazard_mat = ShaderMaterial.new()
		_hazard_mat.shader = sh
	return _hazard_mat


func _door_mat() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.42, 0.45, 0.52)
	m.metallic = 0.8
	m.roughness = 0.3
	return m


# ---------- vrata ----------

func _build_gate() -> void:
	var w := _open_w
	var h := _open_h
	var gate := Node3D.new()
	gate.name = "BoardingGate"
	_gate_node = gate
	gate.position = Vector3(GATE_X, 0.0, EDGE_Z)
	station.add_child(gate)

	var metal := _metal(Color(0.2, 0.22, 0.27))
	var accent := _emissive(UiKit.ACCENT, 3.0)

	for side in [-1.0, 1.0]:
		var px: float = side * (w / 2.0 + 0.3)
		_box(gate, Vector3(0.6, h + 0.9, 0.9), Vector3(px, (h + 0.9) / 2.0, 0.0), metal)
		_box(gate, Vector3(0.1, h, 0.94), Vector3(side * (w / 2.0 + 0.04), h / 2.0, 0.0), _hazard())
		_box(gate, Vector3(0.05, h * 0.8, 0.05), Vector3(px + side * 0.31, h * 0.45, 0.3), accent)
	_box(gate, Vector3(w + 1.2, 0.9, 0.9), Vector3(0.0, h + 0.45, 0.0), metal)
	_box(gate, Vector3(w, 0.05, 0.94), Vector3(0.0, h + 0.03, 0.0), _hazard())
	_box(gate, Vector3(w + 1.0, 0.05, 0.05), Vector3(0.0, h + 0.1, 0.47), accent)
	_box(gate, Vector3(w, 0.03, 0.9), Vector3(0.0, 0.015, 0.0), _hazard())  # prag

	# Drsna dvokrilna vrata
	_gate_doors.clear()
	for side in [-1.0, 1.0]:
		var door := _box(gate, Vector3(w / 2.0, h, 0.12), Vector3(side * w / 4.0, h / 2.0, 0.0), _door_mat())
		_box(door, Vector3(0.04, h * 0.5, 0.13), Vector3(-side * (w / 4.0 - 0.15), 0.0, 0.0), accent)
		door.set_meta("closed_x", side * w / 4.0)
		door.set_meta("open_x", side * (w * 0.75 + 0.2))
		_gate_doors.append(door)

	var sign := _label3d("VRATA " + GATE_NAME, 80, UiKit.WARM)
	sign.position = Vector3(-0.3, h + 0.47, 0.47)
	gate.add_child(sign)

	_gate_dest = _label3d("", 40, Color(0.85, 0.9, 1.0))
	_gate_dest.position = Vector3(0.0, h + 1.25, 0.0)
	gate.add_child(_gate_dest)

	_gate_status_light = MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 0.1
	sphere.height = 0.2
	_gate_status_light.mesh = sphere
	_gate_status_light.material_override = _emissive(Color(0.3, 1.0, 0.5), 3.0)
	_gate_status_light.position = Vector3(w / 2.0 + 0.1, h + 0.47, 0.47)
	gate.add_child(_gate_status_light)

	var lamp := OmniLight3D.new()
	lamp.position = Vector3(0.0, h, 1.5)
	lamp.light_color = UiKit.ACCENT
	lamp.light_energy = 1.5
	lamp.omni_range = 6.0
	gate.add_child(lamp)


# ---------- vkrcevalni most ----------

func _build_bridge() -> void:
	var bw := _open_w + 0.8
	var bh := _open_h + 0.4
	_bridge = Node3D.new()
	_bridge.name = "JetBridge"
	_bridge.position = Vector3(GATE_X, 0.0, EDGE_Z)
	station.add_child(_bridge)

	var metal := _metal(Color(0.3, 0.32, 0.38))
	var dark := _metal(Color(0.1, 0.11, 0.14))
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.55, 0.8, 1.0, 0.14)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.metallic = 0.6
	glass.roughness = 0.05
	glass.cull_mode = BaseMaterial3D.CULL_DISABLED
	var led := _emissive(UiKit.ACCENT, 2.5)

	var mid := -BRIDGE_LEN / 2.0
	_box(_bridge, Vector3(bw, 0.2, BRIDGE_LEN), Vector3(0, -0.1, mid), dark)               # tla
	_box(_bridge, Vector3(bw * 0.4, 0.01, BRIDGE_LEN), Vector3(0, 0.005, mid), _metal(Color(0.18, 0.2, 0.25)))  # tekač
	_box(_bridge, Vector3(bw + 0.3, 0.14, BRIDGE_LEN), Vector3(0, bh + 0.07, mid), metal)  # streha
	for side in [-1.0, 1.0]:
		_box(_bridge, Vector3(0.05, bh, BRIDGE_LEN), Vector3(side * bw / 2.0, bh / 2.0, mid), glass)
		_box(_bridge, Vector3(0.06, 0.03, BRIDGE_LEN), Vector3(side * (bw / 2.0 - 0.2), 0.02, mid), led)
		_box(_bridge, Vector3(0.14, 0.14, BRIDGE_LEN), Vector3(side * bw / 2.0, 0.07, mid), metal)
		_box(_bridge, Vector3(0.1, 0.1, BRIDGE_LEN), Vector3(side * bw / 2.0, bh, mid), metal)
	var z := -0.8
	while z > -BRIDGE_LEN:
		for side in [-1.0, 1.0]:
			_box(_bridge, Vector3(0.16, bh, 0.16), Vector3(side * (bw / 2.0 + 0.05), bh / 2.0, z), metal)
		_box(_bridge, Vector3(bw + 0.3, 0.16, 0.16), Vector3(0, bh + 0.05, z), metal)
		z -= 2.0
	for i in 3:
		var l := OmniLight3D.new()
		l.position = Vector3(0, bh - 0.4, -1.5 - i * 3.0)
		l.light_color = Color(0.85, 0.92, 1.0)
		l.light_energy = 0.9
		l.omni_range = 4.0
		_bridge.add_child(l)
	_box(_bridge, Vector3(0.7, 7.0, 0.7), Vector3(0, -3.7, -BRIDGE_LEN + 1.2), dark)


# ---------- ladja ob vratih ----------

func _dock_ship() -> void:
	var next := GameState.next_planet()
	var index := maxi(GameState.PLANET_ORDER.find(next), 0)
	var source := _ship_source(index)
	if source == null:
		return
	_ship = source.duplicate() as Node3D
	_ship.visible = true
	_strip_csg(_ship)  # stari "podstavki" pod ladjo
	station.add_child(_ship)
	_ship.rotation = Vector3.ZERO
	_ship.scale = Vector3.ONE
	_ship.global_position = Vector3.ZERO

	# Ladja mora biti dovolj dolga IN dovolj visoka za vrata
	var box := _aabb(_ship)
	var longest := maxf(box.size.x, box.size.z)
	var s := maxf(SHIP_LENGTH / maxf(longest, 0.01), (_open_h + 2.6) / maxf(box.size.y, 0.01))
	_ship.scale = Vector3.ONE * s
	box = _aabb(_ship)

	var bridge_end := EDGE_Z - BRIDGE_LEN
	var offset := Vector3(
		GATE_X - box.get_center().x,
		-0.9 - box.position.y,
		bridge_end - box.end.z)
	_ship.global_position += offset
	_ship_box = _aabb(_ship)

	_build_jets()      # najprej motorji (merijo golo ladjo)
	_build_hatch(bridge_end)
	_build_pad()


func _ship_source(index: int) -> Node3D:
	var ships := station.get_node_or_null("Room/Ships")
	if ships == null:
		return null
	var models: Array[Node3D] = []
	for child in ships.get_children():
		if child is Node3D and not (child is AudioStreamPlayer3D):
			models.append(child)
	if models.is_empty():
		return null
	return models[index % models.size()]


## Vrata na koncu vkrcevalnega mostu (kot na letališču). Ko se most odklopi,
## gredo vrata z njim – na ladji ostane čist trup.
func _build_hatch(bridge_end: float) -> void:
	var w := _open_w
	var h := _open_h
	var frame := Node3D.new()
	frame.name = "BridgeDoor"
	_bridge.add_child(frame)
	frame.position = Vector3(0.0, 0.0, -BRIDGE_LEN + 0.15)
	_hatch_frame = frame
	var metal := _metal(Color(0.24, 0.26, 0.31))
	var bw := _open_w + 0.8
	var bh := _open_h + 0.4
	# Okvir, ki zapre konec mostu
	for side in [-1.0, 1.0]:
		var side_w := (bw - w) / 2.0 + 0.15
		_box(frame, Vector3(side_w, bh, 0.3), Vector3(side * (w / 2.0 + side_w / 2.0), bh / 2.0, 0), metal)
		_box(frame, Vector3(0.08, h, 0.34), Vector3(side * (w / 2.0 + 0.03), h / 2.0, 0), _hazard())
	_box(frame, Vector3(bw + 0.3, bh - h + 0.1, 0.3), Vector3(0, h + (bh - h) / 2.0, 0), metal)
	_box(frame, Vector3(w - 0.2, 0.05, 0.06), Vector3(0, h - 0.15, 0.17), _emissive(UiKit.WARM, 3.0))
	# Gumijasto tesnilo ob ladji (obroba okoli odprtine)
	var rubber := _metal(Color(0.05, 0.05, 0.06))
	rubber.metallic = 0.0
	rubber.roughness = 0.9
	for side in [-1.0, 1.0]:
		_box(frame, Vector3(0.25, h + 0.25, 0.25), Vector3(side * (w / 2.0 + 0.12), (h + 0.25) / 2.0, -0.25), rubber)
	_box(frame, Vector3(w + 0.5, 0.25, 0.25), Vector3(0, h + 0.12, -0.25), rubber)

	_hatch_doors.clear()
	for side in [-1.0, 1.0]:
		var door := _box(frame, Vector3(w / 2.0, h, 0.12), Vector3(side * w / 4.0, h / 2.0, 0.0), _door_mat())
		door.set_meta("closed_x", side * w / 4.0)
		door.set_meta("open_x", side * (w * 0.75 + 0.1))
		_hatch_doors.append(door)

	# Temna "notranjost ladje" za vrati – skrijemo jo, ko se vrata zaprejo
	_ship_interior = _box(station, Vector3(w, h, 0.05), Vector3(GATE_X, h / 2.0, bridge_end - 1.4), _metal(Color(0.02, 0.02, 0.04)))


func _build_pad() -> void:
	var pad := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	var r := maxf(_ship_box.size.x, _ship_box.size.z) * 0.55
	cyl.top_radius = r
	cyl.bottom_radius = r * 0.92
	cyl.height = 0.5
	cyl.radial_segments = 48
	pad.mesh = cyl
	pad.material_override = _metal(Color(0.15, 0.16, 0.2))
	pad.position = Vector3(_ship_box.get_center().x, _ship_box.position.y - 0.6, _ship_box.get_center().z)
	station.add_child(pad)

	var ring := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = r * 0.86
	torus.outer_radius = r * 0.9
	torus.rings = 64
	torus.ring_segments = 6
	ring.mesh = torus
	ring.material_override = _emissive(UiKit.WARM, 2.0)
	ring.position = pad.position + Vector3(0, 0.27, 0)
	ring.scale = Vector3(1, 0.3, 1)
	station.add_child(ring)
	_box(station, Vector3(1.2, 0.6, absf(pad.position.z - EDGE_Z)), Vector3(pad.position.x - r * 0.7, pad.position.y, (pad.position.z + EDGE_Z) / 2.0), _metal(Color(0.13, 0.14, 0.18)))


# ---------- motorji ----------

## Glavna motorja zadaj (za let naprej) + 4 potisniki spodaj (za navpični vzlet).
## Motorje zgradimo sami (gondola + zvonasta šoba + žareč obroč), da plamen
## res prihaja iz šobe – modeli ladij nimajo ločenih šob.
func _build_jets() -> void:
	if _exhaust_shader == null:
		_exhaust_shader = Shader.new()
		_exhaust_shader.code = EXHAUST_SHADER
		_glow_shader = Shader.new()
		_glow_shader.code = GLOW_SHADER
		var noise := FastNoiseLite.new()
		noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		noise.frequency = 0.03
		noise.fractal_octaves = 3
		_flame_noise = NoiseTexture2D.new()
		_flame_noise.width = 256
		_flame_noise.height = 256
		_flame_noise.seamless = true
		_flame_noise.noise = noise
	var b := _aabb_local(_ship)
	var c := b.get_center()
	# Glavna motorja: plamen naj prihaja iz odprtin, ki jih ima model zadaj.
	# Če jih ne najdemo, dodamo svoji gondoli s šobama.
	var openings := _find_rear_openings(b)
	if not openings.is_empty():
		for o in openings:
			_main_jets.append(_make_engine(o["pos"], Vector3.BACK, o["radius"], b.size.z * 0.3, false, false))
	else:
		var main_r := minf(b.size.x, b.size.y) * 0.075
		for side in [-1.0, 1.0]:
			_main_jets.append(_make_engine(
				Vector3(c.x + side * b.size.x * 0.2, b.position.y + b.size.y * 0.4, b.end.z + main_r * 0.35),
				Vector3.BACK, main_r, b.size.z * 0.3, true))
	var lift_r := minf(b.size.x, b.size.z) * 0.035
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			_lift_jets.append(_make_engine(
				Vector3(c.x + sx * b.size.x * 0.22, b.position.y + lift_r * 0.25, c.z + sz * b.size.z * 0.25),
				Vector3.DOWN, lift_r, b.size.y * 0.8, false))
	_build_smoke()


## Poišče odprtine (izpušne šobe) na zadnji strani modela: mreža žarkov od zadaj
## proti ladji. Celica je v odprtini, če žarek zadene globlje in je v vseh štirih
## smereh obdana z bližjo površino (zadnja stena ladje) – tako ne ujamemo robov.
## Vrne do 4 največje odprtine: [{pos, radius}] v lokalnih koordinatah ladje.
func _find_rear_openings(b: AABB) -> Array:
	# Trikotniki modela v lokalnem prostoru ladje + njihove meje v XY (hitri izločitveni test)
	var tris := PackedVector3Array()
	var inv := _ship.global_transform.affine_inverse()
	for node in _ship.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		if mi.mesh == null:
			continue
		var xf := inv * mi.global_transform
		for v in mi.mesh.get_faces():
			tris.append(xf * v)
	var tri_count := tris.size() / 3
	if tri_count < 1:
		return []
	var mins := PackedVector2Array()
	var maxs := PackedVector2Array()
	mins.resize(tri_count)
	maxs.resize(tri_count)
	for t in tri_count:
		var a := tris[t * 3]
		var bb := tris[t * 3 + 1]
		var cc := tris[t * 3 + 2]
		mins[t] = Vector2(minf(a.x, minf(bb.x, cc.x)), minf(a.y, minf(bb.y, cc.y)))
		maxs[t] = Vector2(maxf(a.x, maxf(bb.x, cc.x)), maxf(a.y, maxf(bb.y, cc.y)))

	const NX := 22
	const NY := 11
	var cell := Vector2(b.size.x / NX, b.size.y / NY)
	var start_z := b.end.z + 1.0
	var depth: Array = []  # [y][x] -> z prvega zadetka ali NAN
	for iy in NY:
		var row: Array = []
		for ix in NX:
			var px := b.position.x + (ix + 0.5) * cell.x
			var py := b.position.y + (iy + 0.5) * cell.y
			var from := Vector3(px, py, start_z)
			var best := NAN
			for t in tri_count:
				if px < mins[t].x or px > maxs[t].x or py < mins[t].y or py > maxs[t].y:
					continue
				var hit = Geometry3D.ray_intersects_triangle(from, Vector3.FORWARD, tris[t * 3], tris[t * 3 + 1], tris[t * 3 + 2])
				if hit != null and (is_nan(best) or (hit as Vector3).z > best):
					best = (hit as Vector3).z
			row.append(best)
		depth.append(row)

	var thresh := b.size.z * 0.05
	var open := {}
	for iy in NY:
		for ix in NX:
			var z: float = depth[iy][ix]
			if is_nan(z) or z < b.end.z - b.size.z * 0.5:
				continue
			var enclosed := true
			for o in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var found := false
				var k := 1
				while k <= 8:
					var nx: int = ix + o.x * k
					var ny: int = iy + o.y * k
					if nx < 0 or ny < 0 or nx >= NX or ny >= NY:
						break
					var nz: float = depth[ny][nx]
					if is_nan(nz):
						break  # zunaj ladje – ni odprtina, ampak rob
					if nz > z + thresh:
						found = true
						break
					k += 1
				if not found:
					enclosed = false
					break
			if enclosed:
				open[Vector2i(ix, iy)] = z

	# Združi sosednje celice v odprtine
	var clusters: Array = []
	var seen := {}
	for key in open:
		if seen.has(key):
			continue
		var stack: Array = [key]
		var cells: Array = []
		seen[key] = true
		while not stack.is_empty():
			var k: Vector2i = stack.pop_back()
			cells.append(k)
			for o in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var n: Vector2i = k + o
				if open.has(n) and not seen.has(n):
					seen[n] = true
					stack.append(n)
		if cells.size() >= 2:
			clusters.append(cells)
	clusters.sort_custom(func(x, y): return x.size() > y.size())

	var result: Array = []
	for cells in clusters.slice(0, 4):
		var sum := Vector2.ZERO
		var zmax := -INF
		for k in cells:
			sum += Vector2(k.x, k.y)
			zmax = maxf(zmax, open[k])
		var avg: Vector2 = sum / cells.size()
		var center := Vector3(b.position.x + (avg.x + 0.5) * cell.x, b.position.y + (avg.y + 0.5) * cell.y, zmax + 0.02)
		var radius := sqrt(cells.size() * cell.x * cell.y / PI) * 0.85
		result.append({"pos": center, "radius": radius})
	return result


## Motor: izhod šobe je v izhodišču, strojna oprema gre "v ladjo" (+Y lokalno),
## plamen pa v smeri dir (-Y lokalno).
func _make_engine(pos: Vector3, dir: Vector3, r: float, flame_len: float, with_pod: bool, with_bell: bool = true) -> Node3D:
	var eng := Node3D.new()
	_ship.add_child(eng)
	eng.position = pos
	if not dir.is_equal_approx(Vector3.DOWN):
		eng.quaternion = Quaternion(Vector3.DOWN, dir.normalized())
	var s := _ship.scale.x

	var metal := _metal(Color(0.17, 0.18, 0.21))
	metal.cull_mode = BaseMaterial3D.CULL_DISABLED
	var bell_len := r * 0.9
	if with_pod:
		var pod := CylinderMesh.new()
		pod.top_radius = r * 1.1
		pod.bottom_radius = r * 1.2
		pod.height = r * 1.6
		# V barvi trupa (Kenney ladje so svetlo sive), da gondola ne izgleda prilepljena
		var hull := StandardMaterial3D.new()
		hull.albedo_color = Color(0.78, 0.8, 0.86)
		hull.roughness = 0.5
		hull.metallic = 0.2
		_mesh(eng, pod, Vector3(0, bell_len + pod.height / 2.0, 0), hull)
		var band := CylinderMesh.new()
		band.top_radius = r * 1.32
		band.bottom_radius = r * 1.32
		band.height = r * 0.12
		_mesh(eng, band, Vector3(0, bell_len + r * 0.3, 0), _emissive(UiKit.ACCENT, 1.5))
	if with_bell:
		var bell := CylinderMesh.new()
		bell.top_radius = r * 0.72
		bell.bottom_radius = r
		bell.height = bell_len
		bell.cap_bottom = false
		_mesh(eng, bell, Vector3(0, bell_len / 2.0, 0), metal)
	else:
		bell_len = r * 0.12  # žareče dno odprtine tik za izhodom

	# Žareč notranji obroč šobe
	var hot := _emissive(Color(1.0, 0.5, 0.2), 0.0)
	var disc := CylinderMesh.new()
	disc.top_radius = r * 0.7
	disc.bottom_radius = r * 0.7
	disc.height = r * 0.04
	_mesh(eng, disc, Vector3(0, bell_len * 0.9, 0), hot)
	eng.set_meta("hot", hot)

	# Plamen (dva stožca: dolg oranžen + kratko modro-belo jedro)
	var flame := Node3D.new()
	flame.scale = Vector3(1.0, 0.01, 1.0)
	eng.add_child(flame)
	var mats: Array[ShaderMaterial] = []
	for layer in 2:
		var core := layer == 1
		var cone := CylinderMesh.new()
		cone.top_radius = r * (0.6 if core else 0.95)
		cone.bottom_radius = r * (0.1 if core else 0.4)
		cone.height = flame_len * (0.35 if core else 1.0)
		cone.cap_top = false
		cone.cap_bottom = false
		cone.radial_segments = 32
		cone.rings = 6
		var mat := ShaderMaterial.new()
		mat.shader = _exhaust_shader
		mat.set_shader_parameter("noise_tex", _flame_noise)
		mat.set_shader_parameter("seed", randf() * 10.0)
		mat.set_shader_parameter("cone_height", cone.height)
		mat.set_shader_parameter("intensity", 0.0)
		if core:
			mat.set_shader_parameter("mid_color", Color(0.65, 0.8, 1.0))
			mat.set_shader_parameter("tail_color", Color(0.4, 0.55, 1.0))
		var mi := _mesh(flame, cone, Vector3(0, -cone.height / 2.0, 0), mat)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mats.append(mat)
	eng.set_meta("flame", flame)
	eng.set_meta("materials", mats)

	# Sij ob šobi (vedno obrnjen proti kameri)
	var glow_mat := ShaderMaterial.new()
	glow_mat.shader = _glow_shader
	glow_mat.set_shader_parameter("intensity", 0.0)
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * r * s * 5.0
	var glow := _mesh(eng, quad, Vector3(0, -r * 0.2, 0), glow_mat)
	glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	eng.set_meta("glow", glow_mat)

	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.6, 0.3)
	light.light_energy = 0.0
	light.visible = false  # ugasnjena luč v Forward+ še vedno stane – skrijemo jo
	light.omni_range = r * s * 8.0
	light.position = Vector3(0, -r, 0)
	eng.add_child(light)
	eng.set_meta("light", light)
	return eng


## Dim na pristajalni ploščadi ob vzletu – mehki oblački, ki se širijo in bledijo.
func _build_smoke() -> void:
	var soft := Gradient.new()
	soft.offsets = PackedFloat32Array([0.0, 1.0])
	soft.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0)])
	var tex := GradientTexture2D.new()
	tex.gradient = soft
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	tex.width = 128
	tex.height = 128

	var mat := StandardMaterial3D.new()
	mat.albedo_texture = tex
	mat.vertex_color_use_as_albedo = true
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
	mat.roughness = 1.0
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	quad.material = mat

	var r := maxf(_ship_box.size.x, _ship_box.size.z) * 0.5
	_smoke = CPUParticles3D.new()
	_smoke.mesh = quad
	_smoke.amount = 90
	_smoke.lifetime = 3.2
	_smoke.emitting = false
	_smoke.local_coords = false
	_smoke.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	_smoke.emission_sphere_radius = r * 0.35
	_smoke.direction = Vector3.UP
	_smoke.spread = 80.0
	_smoke.flatness = 0.6
	_smoke.gravity = Vector3(0, 0.6, 0)
	_smoke.initial_velocity_min = 2.0
	_smoke.initial_velocity_max = 6.0
	_smoke.damping_min = 1.5
	_smoke.damping_max = 2.5
	_smoke.angle_min = 0.0
	_smoke.angle_max = 360.0
	_smoke.angular_velocity_min = -25.0
	_smoke.angular_velocity_max = 25.0
	_smoke.scale_amount_min = r * 0.25
	_smoke.scale_amount_max = r * 0.5
	var grow := Curve.new()
	grow.add_point(Vector2(0.0, 0.35))
	grow.add_point(Vector2(1.0, 1.0))
	_smoke.scale_amount_curve = grow
	var ramp := Gradient.new()
	ramp.offsets = PackedFloat32Array([0.0, 0.15, 1.0])
	ramp.colors = PackedColorArray([Color(0.75, 0.75, 0.8, 0.0), Color(0.7, 0.7, 0.76, 0.5), Color(0.55, 0.55, 0.6, 0.0)])
	_smoke.color_ramp = ramp
	station.add_child(_smoke)
	_smoke.global_position = Vector3(_ship_box.get_center().x, _ship_box.position.y - 0.3, _ship_box.get_center().z)


func _mesh(parent: Node, mesh: Mesh, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)
	return mi


## power 0 = ugasnjeno, 1 = polni potisk
func _set_jets(jets: Array[Node3D], power: float, time: float) -> void:
	for eng in jets:
		var from: float = eng.get_meta("power", 0.0)
		var tw := create_tween().set_parallel(true).set_trans(Tween.TRANS_SINE)
		for mat: ShaderMaterial in eng.get_meta("materials"):
			tw.tween_method(_set_intensity.bind(mat), from * 2.0, power * 2.0, time)
		tw.tween_method(_set_intensity.bind(eng.get_meta("glow")), from * 1.6, power * 1.6, time)
		tw.tween_property(eng.get_meta("flame"), "scale", Vector3(1.0, maxf(0.01, 0.3 + power * 0.7), 1.0), time)
		tw.tween_property(eng.get_meta("hot"), "emission_energy_multiplier", power * 5.0, time)
		var light := eng.get_meta("light") as OmniLight3D
		tw.tween_property(light, "light_energy", power * 5.0, time)
		if power > 0.0:
			light.visible = true
		else:
			tw.finished.connect(func(): light.visible = eng.get_meta("power", 0.0) > 0.0)
		eng.set_meta("power", power)


## Dodatni »afterburner« nad polnim potiskom (boost 0..1): daljši, svetlejši,
## rahlo utripajoč plamen. Kliče se vsak okvir med odhodom.
func _boost_jets(jets: Array[Node3D], boost: float) -> void:
	var i := 0
	for eng in jets:
		var flick := 1.0 + 0.07 * sin(_time * 53.0 + i * 1.7) + 0.04 * sin(_time * 91.0 + i)
		var flame := eng.get_meta("flame") as Node3D
		flame.scale = Vector3(1.0 + 0.2 * boost, (1.0 + 1.1 * boost) * flick, 1.0 + 0.2 * boost)
		for mat: ShaderMaterial in eng.get_meta("materials"):
			mat.set_shader_parameter("intensity", (2.0 + 1.4 * boost) * flick)
		(eng.get_meta("glow") as ShaderMaterial).set_shader_parameter("intensity", (1.6 + 1.8 * boost) * flick)
		(eng.get_meta("light") as OmniLight3D).light_energy = (5.0 + 5.0 * boost) * flick
		i += 1


func _set_intensity(value: float, mat: ShaderMaterial) -> void:
	mat.set_shader_parameter("intensity", value)


func _set_doors(doors: Array[MeshInstance3D], open: bool, sound_at: Vector3) -> void:
	_play_sound(DOOR_OPEN_SOUND if open else DOOR_CLOSE_SOUND, sound_at)
	for door in doors:
		var target: float = door.get_meta("open_x" if open else "closed_x")
		create_tween().tween_property(door, "position:x", target, 0.7).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)


# ---------- tabla odhodov ----------

func _build_departure_board() -> void:
	var holder := Node3D.new()
	holder.name = "DepartureBoard"
	holder.position = Vector3(-9.0, 0.0, EDGE_Z + 0.4)
	station.add_child(holder)

	var dark := _metal(Color(0.08, 0.09, 0.12))
	_box(holder, Vector3(8.0, 3.95, 0.25), Vector3(0, 3.9, -0.15), dark)
	for side in [-1.0, 1.0]:
		_box(holder, Vector3(0.25, 2.0, 0.25), Vector3(side * 3.2, 1.0, -0.15), dark)
	_box(holder, Vector3(7.8, 0.05, 0.05), Vector3(0, 1.95, 0.0), _emissive(UiKit.ACCENT, 2.0))

	_board_vp = SubViewport.new()
	_board_vp.size = Vector2i(1920, 900)
	_board_vp.transparent_bg = false
	_board_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	holder.add_child(_board_vp)
	_board_vp.add_child(_build_board_ui())

	var screen := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(7.68, 3.6)
	screen.mesh = quad
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_texture = _board_vp.get_texture()
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	screen.material_override = mat
	screen.position = Vector3(0, 3.9, 0.0)
	holder.add_child(screen)

	var glow := OmniLight3D.new()
	glow.position = Vector3(0, 3.5, 1.5)
	glow.light_color = Color(0.5, 0.7, 1.0)
	glow.light_energy = 1.2
	glow.omni_range = 6.0
	holder.add_child(glow)

	_board_holder = holder
	_board_screen = screen
	_build_board_interaction(holder)


func _build_board_ui() -> Control:
	var root := Panel.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.015, 0.02, 0.05)
	root.add_theme_stylebox_override("panel", bg)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 36)
	root.add_child(margin)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 18)
	margin.add_child(box)

	var header := HBoxContainer.new()
	box.add_child(header)
	var title := UiKit.title_label("ODHODI", 72)
	header.add_child(title)
	var sub := UiKit.caption_label("  Departures", 26)
	sub.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	header.add_child(sub)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(spacer)
	_board_clock = Label.new()
	_board_clock.add_theme_font_override("font", UiKit.mono_font())
	_board_clock.add_theme_font_size_override("font_size", 64)
	_board_clock.add_theme_color_override("font_color", UiKit.WARM)
	header.add_child(_board_clock)

	var line := ColorRect.new()
	line.color = Color(UiKit.ACCENT, 0.6)
	line.custom_minimum_size = Vector2(0, 3)
	box.add_child(line)

	_board_rows = GridContainer.new()
	_board_rows.columns = 6
	_board_rows.add_theme_constant_override("h_separation", 28)
	_board_rows.add_theme_constant_override("v_separation", 14)
	box.add_child(_board_rows)
	return root


var _row_cells: Array = []  # [[čas, let, destinacija, področje, vrata, status], ...]
var _board_dirty := true


## Fiksne širine stolpcev (px) – dolgi nazivi se skrajšajo s "…", namesto da
## bi potisnili zadnje stolpce s table.
const COLUMN_WIDTHS := [140, 160, 530, 440, 110, 290]


func _build_board_rows() -> void:
	for h in ["ČAS", "LET", "DESTINACIJA", "PODROČJE", "VRATA", "STATUS"]:
		_board_rows.add_child(_cell(h, 24, Color(1, 1, 1, 0.45)))
	for i in GameState.PLANET_ORDER.size():
		var cells := [
			_cell("", 34, Color.WHITE, true),
			_cell("", 34, Color.WHITE, true),
			_cell("", 34, Color.WHITE),
			_cell("", 28, Color.WHITE),
			_cell("", 34, Color.WHITE, true),
			_cell("", 32, Color.WHITE, true),
		]
		for c in cells:
			_board_rows.add_child(c)
		_row_cells.append(cells)
	# Širine in rezanje predolgega besedila
	var col := 0
	for child in _board_rows.get_children():
		var l := child as Label
		l.custom_minimum_size.x = COLUMN_WIDTHS[col % COLUMN_WIDTHS.size()]
		l.clip_text = true
		l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		col += 1


## Posodobi samo besedila in barve, ki so se spremenila (brez ustvarjanja vozlišč).
func _refresh_board() -> void:
	if _board_rows == null:
		return
	if _row_cells.is_empty():
		_build_board_rows()

	var now := Time.get_time_dict_from_system()
	_set_text(_board_clock, "%02d:%02d" % [now["hour"], now["minute"]])

	var next := GameState.next_planet()
	var solved: bool = station.get("solved") == true
	var blink := int(_time * 2.0) % 2 == 0
	for i in _row_cells.size():
		var cells: Array = _row_cells[i]
		var id: String = GameState.PLANET_ORDER[i]
		var data: Dictionary = GameState.PLANETS[id]
		var done := GameState.is_completed(id)
		var is_next := id == next
		var dim := Color(1, 1, 1, 0.35) if done else Color(0.92, 0.95, 1.0)

		var dep := "%02d:%02d" % [8 + (i * 35) / 60, (i * 35) % 60]
		if is_next:
			dep = "ZDAJ" if solved else "??:??"
		_set_cell(cells[0], dep, UiKit.WARM if is_next else dim)
		_set_cell(cells[1], "MK %d" % (101 + i), dim)
		_set_cell(cells[2], String(data["name"]).to_upper(), dim)
		_set_cell(cells[3], String(data["desc"]), Color(dim, dim.a * 0.75))
		_set_cell(cells[4], GATE_NAME if is_next else "—", dim)

		var status := "PO URNIKU"
		var col := Color(1, 1, 1, 0.5)
		if done:
			status = "OPRAVLJENO"
			col = Color(0.4, 0.9, 0.55, 0.6)
		elif is_next:
			status = "VKRCAVANJE" if solved else "PREVERI ČAS"
			col = Color(1.0, 0.75, 0.25) if blink or not solved else Color(1.0, 0.75, 0.25, 0.35)
		_set_cell(cells[5], status, col)

	if _gate_dest != null:
		var dest := ("SMER: " + GameState.planet_name(next).to_upper()) if next != "" else ""
		if _gate_dest.text != dest:
			_gate_dest.text = dest

	# Tablo izrišemo le, ko se je kaj spremenilo
	if _board_dirty and _board_vp != null:
		_board_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
		_board_dirty = false


func _set_text(label: Label, text: String) -> void:
	if label.text != text:
		label.text = text
		_board_dirty = true


func _set_cell(label: Label, text: String, color: Color) -> void:
	_set_text(label, text)
	if label.get_theme_color("font_color") != color:
		label.add_theme_color_override("font_color", color)
		_board_dirty = true


func _cell(text: String, size: int, color: Color, mono: bool = false) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_constant_override("shadow_offset_y", 0)
	if mono:
		l.add_theme_font_override("font", UiKit.mono_font())
	else:
		l.add_theme_font_override("font", UiKit.display_font(700, 1))
	return l


# ---------- izbira kadra za vzlet ----------

## Kamero postavimo glede na velikost ladje (da je cela v kadru) in preizkusimo
## več smeri; vzamemo prvo, kjer ladje ne zakrivajo tabla, vrata, terminal ali most.
func _pick_exterior_camera() -> Vector3:
	var center := _ship_box.get_center()
	var radius := _ship_box.size.length() * 0.5
	var dist := radius * 1.9  # pri FOV 55° je tako cela ladja v kadru z robom
	var dirs := [
		Vector3(0.55, 0.38, 1.0),   # desno spredaj, nekoliko od zgoraj
		Vector3(-0.5, 0.38, 1.0),   # levo spredaj
		Vector3(0.95, 0.32, 0.55),  # desno ob strani
		Vector3(0.0, 0.6, 1.0),     # naravnost spredaj, više
		Vector3(0.0, 1.0, 0.5),     # skoraj od zgoraj
	]
	var blockers: Array[AABB] = []
	for n in [_board_holder, _gate_node, station.get_node_or_null("Terminal"), _bridge]:
		if n is Node3D and is_instance_valid(n):
			var box := _aabb(n as Node3D).grow(0.3)
			if box.size != Vector3.ZERO:
				blockers.append(box)
	var ends := [center, center + Vector3(_ship_box.size.x * 0.45, 0, 0), center - Vector3(_ship_box.size.x * 0.45, 0, 0)]
	var fallback := center + (dirs[3] as Vector3).normalized() * dist
	for d in dirs:
		var cam: Vector3 = center + (d as Vector3).normalized() * dist
		cam.y = maxf(cam.y, 6.5)                  # nad glavami in stenami
		if absf(cam.x) > 19.0 and cam.y < 9.0:    # za stransko steno postaje
			continue
		if cam.z > 7.5:                           # ne pred ploščadjo
			cam.z = 7.5
		var clear := true
		for p in ends:
			for box in blockers:
				if box.intersects_segment(cam, p) != null:
					clear = false
					break
			if not clear:
				break
		if clear:
			return cam
	return fallback


# ---------- vkrcanje pri vratih (E) ----------

var _near_gate := false
var _gate_prompt: Label3D


func _build_gate_interaction() -> void:
	var area := Area3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(_open_w + 3.0, 4.0, 4.5)
	shape.shape = box
	shape.position = Vector3(0, 2.0, 2.4)
	area.add_child(shape)
	_gate_node.add_child(area)
	area.body_entered.connect(func(body: Node3D):
		if body.has_method("set_frozen"):
			_near_gate = true
			_gate_prompt.visible = not _departing
	)
	area.body_exited.connect(func(body: Node3D):
		if body.has_method("set_frozen"):
			_near_gate = false
			_gate_prompt.visible = false
	)
	_gate_prompt = Label3D.new()
	_gate_prompt.text = "PRITISNI E – VKRCANJE"
	_gate_prompt.font_size = 56
	_gate_prompt.pixel_size = 0.006
	_gate_prompt.modulate = UiKit.WARM
	_gate_prompt.outline_size = 12
	_gate_prompt.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_gate_prompt.position = Vector3(0, _open_h + 2.0, 0.6)
	_gate_prompt.visible = false
	_gate_node.add_child(_gate_prompt)


# ---------- ogled table (E) ----------

var _board_holder: Node3D
var _board_screen: MeshInstance3D
var _board_prompt: Label3D
var _near_board := false
var _viewing_board := false
var _view_cam: Camera3D
var _view_hint: CanvasLayer
var _return_cam: Camera3D


func _build_board_interaction(holder: Node3D) -> void:
	var area := Area3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(8.5, 4.0, 6.0)
	shape.shape = box
	shape.position = Vector3(0, 2.0, 3.2)
	area.add_child(shape)
	holder.add_child(area)
	area.body_entered.connect(func(body: Node3D):
		if body.has_method("set_frozen"):
			_near_board = true
			_board_prompt.visible = not _viewing_board
	)
	area.body_exited.connect(func(body: Node3D):
		if body.has_method("set_frozen"):
			_near_board = false
			_board_prompt.visible = false
	)

	# Poziv (lebdi – glej DialogPolish, ker vsebuje "PRITISNI")
	_board_prompt = Label3D.new()
	_board_prompt.text = "PRITISNI E – POGLEJ ODHODE"
	_board_prompt.font_size = 56
	_board_prompt.pixel_size = 0.006
	_board_prompt.modulate = UiKit.WARM
	_board_prompt.outline_size = 12
	_board_prompt.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_board_prompt.position = Vector3(0, 6.35, 0.3)
	_board_prompt.visible = false
	holder.add_child(_board_prompt)


## Kamera gladko prileti pred tablo, da jo lahko prebereš; E / Esc nazaj.
func _view_board(on: bool) -> void:
	var player := station.get_node_or_null("Player") as CharacterBody3D
	if on:
		_viewing_board = true
		_board_prompt.visible = false
		if player != null:
			player.set_frozen(true)
		_return_cam = get_viewport().get_camera_3d()
		_view_cam = Camera3D.new()
		_view_cam.fov = 40.0
		station.add_child(_view_cam)
		_view_cam.global_transform = _return_cam.global_transform
		_view_cam.fov = _return_cam.fov
		_view_cam.make_current()

		# Razdalja, da je cela tabla v kadru (z malo roba)
		var vp_size := get_viewport().get_visible_rect().size
		var aspect := vp_size.x / maxf(vp_size.y, 1.0)
		var half_v := tan(deg_to_rad(40.0) / 2.0)
		var d := maxf((3.6 * 0.5 * 1.12) / half_v, (7.68 * 0.5 * 1.06) / (half_v * aspect))
		var center := _board_screen.global_position
		var normal := _board_screen.global_transform.basis.z.normalized()
		var target := Transform3D(Basis.looking_at(-normal, Vector3.UP), center + normal * d)

		var t := create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
		t.tween_property(_view_cam, "global_transform", target, 0.9)
		t.tween_property(_view_cam, "fov", 40.0, 0.9)
		_show_view_hint(true)
	else:
		_viewing_board = false
		_show_view_hint(false)
		if _view_cam != null and _return_cam != null and is_instance_valid(_return_cam):
			var t := create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
			t.tween_property(_view_cam, "global_transform", _return_cam.global_transform, 0.7)
			t.tween_property(_view_cam, "fov", _return_cam.fov, 0.7)
			await t.finished
			_return_cam.make_current()
		if _view_cam != null:
			_view_cam.queue_free()
			_view_cam = null
		if player != null:
			player.set_frozen(false)
		_board_prompt.visible = _near_board


func _show_view_hint(on: bool) -> void:
	if on:
		_view_hint = CanvasLayer.new()
		_view_hint.layer = 45
		add_child(_view_hint)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 22)
		row.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
		row.grow_horizontal = Control.GROW_DIRECTION_BOTH
		row.grow_vertical = Control.GROW_DIRECTION_BEGIN
		row.offset_top = -36
		row.offset_bottom = -36
		row.add_child(UiKit.key_hint("E", "nazaj"))
		row.add_child(UiKit.key_hint("Esc", "nazaj"))
		row.modulate.a = 0.0
		_view_hint.add_child(row)
		create_tween().tween_property(row, "modulate:a", 1.0, 0.4).set_delay(0.6)
	elif _view_hint != null:
		_view_hint.queue_free()
		_view_hint = null


# ---------- promet v ozadju ----------

func _build_traffic() -> void:
	var ships := station.get_node_or_null("Room/Ships")
	if ships == null:
		return
	var i := 0
	for child in ships.get_children():
		if not (child is Node3D) or child is AudioStreamPlayer3D:
			continue
		var t := (child as Node3D).duplicate() as Node3D
		_strip_csg(t)
		t.visible = true
		station.add_child(t)
		t.rotation = Vector3(0, PI / 2.0 if i % 2 == 0 else -PI / 2.0, 0)
		t.scale = Vector3.ONE * 2.5
		t.position = Vector3(randf_range(-120, 120), randf_range(8, 26), -70.0 - i * 25.0)
		_traffic.append(t)
		_traffic_speed.append((9.0 + i * 3.0) * (1.0 if i % 2 == 0 else -1.0))
		i += 1


func _retitle_terminal() -> void:
	# Terminal je le okras – brez napisa, ker nima funkcije
	var sign := station.get_node_or_null("Terminal/Sign") as Label3D
	if sign != null:
		sign.visible = false


# ======================================================================
#  VKRCANJE IN ODHOD
# ======================================================================

func board_and_depart(planet_id: String) -> void:
	if _departing:
		return
	_departing = true
	_skip = false
	_refresh_board()
	var player := station.get_node("Player") as CharacterBody3D
	player.set_frozen(true)

	# Kinematografska kamera
	_cam = Camera3D.new()
	_cam.fov = 50.0
	station.add_child(_cam)
	_cam.make_current()

	var bridge_end := EDGE_Z - BRIDGE_LEN
	var gate_pos := Vector3(GATE_X, 0.0, EDGE_Z)
	var k := _matko_h / 3.0
	# Hitrost hoje = hitrost, za katero je narejena animacija (brez "počasnega posnetka")
	var walk: float = float(player.get("speed")) * 0.85

	# KADER 1: mirna kamera ob vratih, Matka spremlja samo z obračanjem
	_cut_to(gate_pos + Vector3(5.5, 3.0, 6.5) * k, player.global_position + Vector3(0, 1.5 * k, 0))
	_cam_mode = "watch"
	# Vrata se odprejo takoj, Matko pa gre brez ustavljanja od tam, kjer je pritisnil E:
	# naravnost pred vrata (nikoli nazaj), skozi vrata in čez most do ladje.
	_set_doors(_gate_doors, true, gate_pos + Vector3(0, 2, 0))
	_set_doors(_hatch_doors, true, Vector3(GATE_X, 2.0, bridge_end))
	await _wait(0.35)
	if not _skip:
		var start := player.global_position
		var front := Vector3(GATE_X, 0.0, EDGE_Z + clampf(start.z - EDGE_Z, 0.9, 1.6))
		var path: Array = []
		if Vector2(start.x - front.x, start.z - front.z).length() > 0.6:
			path.append(front)
		path.append_array([
			Vector3(GATE_X, 0.0, EDGE_Z - 1.0),
			Vector3(GATE_X, 0.0, bridge_end + 1.5),
			Vector3(GATE_X, 0.0, bridge_end - 0.9),
		])
		var close_gate := func(): _set_doors(_gate_doors, false, gate_pos + Vector3(0, 2, 0))
		var cut_side := func():
			_cut_to(Vector3(GATE_X + 6.5 * k, 2.4 * k, EDGE_Z - BRIDGE_LEN * 0.35),
				player.global_position + Vector3(0, 1.5 * k, 0))
		await _walk_path(player, path, walk, [[EDGE_Z - 0.6, cut_side], [EDGE_Z - 1.8, close_gate]])
	var model := player.get_node_or_null("Matko") as Node3D
	if model != null:
		model.visible = false
	if not _skip:
		await _wait(0.25)
		_set_doors(_hatch_doors, false, Vector3(GATE_X, 2.0, bridge_end))
		await _wait(0.7)
	if _ship_interior != null:
		_ship_interior.visible = false

	# KADER 3: zunanji posnetek – most se odklopi, potisniki se prižgejo
	if not _skip:
		_cam_mode = "fixed"
		_cam_fixed_pos = _pick_exterior_camera()
		_cam.global_position = _cam_fixed_pos
		_cam.fov = 55.0
		create_tween().tween_property(_bridge, "position:z", EDGE_Z + 2.5, 1.6).set_trans(Tween.TRANS_SINE)
		_play_sound(ENGINE_SOUND, _ship_box.get_center(), -8.0)
		await _wait(0.6)
		_set_jets(_lift_jets, 0.45, 0.5)
		_cam_shake = 0.02
		await _wait(0.8)

	# Navpični vzlet: odločen dvig, nato lebdenje, glavna motorja se ogrejeta
	if not _skip:
		_play_sound(THRUST_SOUND, _ship_box.get_center(), -2.0)
		_set_jets(_lift_jets, 0.9, 0.3)
		if _smoke != null:
			_smoke.emitting = true
		_cam_shake = 0.06
		var lift := create_tween()
		lift.tween_property(_ship, "position:y", _ship.position.y + 5.0, 1.5).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		var wobble := create_tween()
		wobble.tween_property(_ship, "rotation:z", 0.03, 0.75).set_trans(Tween.TRANS_SINE)
		wobble.tween_property(_ship, "rotation:z", -0.01, 0.75).set_trans(Tween.TRANS_SINE)
		await _wait(1.0)
		if _smoke != null:
			_smoke.emitting = false
		# Glavna motorja se vžgeta, medtem ko ladja še lebdi – plamen je dobro viden
		_set_jets(_main_jets, 0.5, 0.35)
		await _wait(0.45)
		_set_jets(_main_jets, 1.0, 0.3)
		_cam_shake = 0.09
		await _wait(0.45)

	# Odhod: polni potisk – pospešek hitro naraste (fizikalno integrirano),
	# plamen se ob tem podaljša in razžari (»afterburner«)
	if not _skip:
		_set_jets(_lift_jets, 0.0, 0.5)
		_play_sound(THRUST_SOUND, _ship_box.get_center(), 0.0)
		_cam_mode = "track"
		_cam_shake = 0.14
		var fov_kick := create_tween()
		fov_kick.tween_property(_cam, "fov", 62.0, 0.3).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		fov_kick.tween_property(_cam, "fov", 32.0, 2.0).set_trans(Tween.TRANS_SINE)
		create_tween().tween_property(_ship, "rotation", Vector3(0.06, 0.0, 0.0), 0.6)
		var vel := Vector3.ZERO
		var t := 0.0
		while t < 2.6 and not _skip:
			var dt := get_process_delta_time()
			t += dt
			# pospešek: 8 → 160 m/s² v 1,2 s (prvo sekundo je ladja še blizu, nato izstreli)
			var ramp := clampf(t / 1.2, 0.0, 1.0)
			var accel := 8.0 + 152.0 * ramp * ramp
			vel += Vector3(0.0, 0.08, -1.0).normalized() * accel * dt
			_ship.position += vel * dt
			_boost_jets(_main_jets, clampf(t / 0.7, 0.0, 1.0))
			_cam_shake = lerpf(0.14, 0.02, clampf(t / 1.6, 0.0, 1.0))
			await get_tree().process_frame

	_cam_shake = 0.0
	GameState.go_to_planet(planet_id)


## Hoja po gladki krivulji: pospeševanje, zaviranje pred ciljem, obračanje v smer
## hoje in animacija, usklajena s hitrostjo (brez "drsenja" nog). triggers so pari
## [z, Callable] – klic, ko Matko prvič preide z < z.
func _walk_path(player: CharacterBody3D, points: Array, max_speed: float, triggers: Array = []) -> void:
	var start := player.global_position
	var pts: Array[Vector3] = [Vector3(start.x, 0.0, start.z)]
	for p in points:
		pts.append(p)
	var curve := Curve3D.new()
	curve.bake_interval = 0.05
	for i in pts.size():
		# Mehak zavoj, a tangenta je krajša od sosednjih odsekov – tako krivulja
		# nikoli ne naredi zanke ali koraka nazaj.
		var tangent := Vector3.ZERO
		if i > 0 and i < pts.size() - 1:
			var tin := pts[i] - pts[i - 1]
			var tout := pts[i + 1] - pts[i]
			if tin.length() > 0.01 and tout.length() > 0.01:
				var dir := (tin.normalized() + tout.normalized()).normalized()
				tangent = dir * 0.35 * minf(tin.length(), tout.length())
		curve.add_point(pts[i], -tangent, tangent)
	var length := curve.get_baked_length()

	var anim := player.get("anim") as AnimationPlayer
	var run_name: String = player.get("run_anim")
	var idle_name: String = player.get("idle_anim")
	var model := player.get_node_or_null("Matko") as Node3D
	var walk_speed: float = player.get("speed")
	var accel := 6.0
	var dist := 0.0
	var v := 0.0
	var step_timer := 0.1
	var fired: Array[bool] = []
	for t in triggers:
		fired.append(false)

	while dist < length - 0.02 and not _skip:
		var dt := get_process_delta_time()
		var stop_v := sqrt(2.0 * accel * maxf(length - dist, 0.0))
		v = minf(minf(v + accel * dt, max_speed), stop_v + 0.2)
		dist = minf(dist + v * dt, length)
		var pos := curve.sample_baked(dist, true)
		player.global_position = Vector3(pos.x, 0.0, pos.z)

		var ahead := curve.sample_baked(minf(dist + 0.8, length), true) - pos
		if model != null and Vector2(ahead.x, ahead.z).length() > 0.05:
			model.rotation.y = lerp_angle(model.rotation.y, atan2(ahead.x, ahead.z), 1.0 - exp(-9.0 * dt))
		if anim != null and run_name != "":
			if v > 0.35:
				if anim.current_animation != run_name:
					anim.play(run_name, 0.25)
				anim.speed_scale = clampf(v / walk_speed, 0.5, 1.2)
				step_timer -= dt * clampf(v / walk_speed, 0.5, 1.2)
				if step_timer <= 0.0:
					step_timer = 0.36
					if player.has_method("_play_step"):
						player.call("_play_step")
			elif idle_name != "" and anim.current_animation != idle_name:
				anim.play(idle_name, 0.3)
				anim.speed_scale = 1.0

		for i in triggers.size():
			if not fired[i] and pos.z < float(triggers[i][0]):
				fired[i] = true
				(triggers[i][1] as Callable).call()
		await get_tree().process_frame

	if anim != null and idle_name != "":
		anim.play(idle_name, 0.3)
		anim.speed_scale = 1.0


func _turn_model(player: Node3D, yaw: float, time: float) -> void:
	var model := player.get_node_or_null("Matko") as Node3D
	if model == null:
		return
	var target := model.rotation.y + angle_difference(model.rotation.y, yaw)
	create_tween().tween_property(model, "rotation:y", target, time).set_trans(Tween.TRANS_SINE)


func _walk_to(player: CharacterBody3D, target: Vector3, speed: float) -> void:
	var anim := player.get("anim") as AnimationPlayer
	var run_name: String = player.get("run_anim")
	var model := player.get_node_or_null("Matko") as Node3D
	if anim != null and run_name != "":
		anim.play(run_name, 0.2)
		anim.speed_scale = 0.8
	var start := player.global_position
	var dist := start.distance_to(target)
	if dist < 0.05:
		return
	var dir := (target - start).normalized()
	if model != null:
		var target_angle := atan2(dir.x, dir.z)
		create_tween().tween_property(model, "rotation:y", model.rotation.y + angle_difference(model.rotation.y, target_angle), 0.25)
	var t := create_tween()
	t.tween_property(player, "global_position", target, dist / speed)
	while t.is_running():
		if _skip:
			t.kill()
			break
		await get_tree().process_frame
	if anim != null:
		anim.speed_scale = 1.0


func _wait(seconds: float) -> void:
	var end := _time + seconds
	while _time < end and not _skip:
		await get_tree().process_frame


func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed and not event.echo):
		return
	var key := (event as InputEventKey).physical_keycode

	# Ogled table odhodov
	if _viewing_board:
		if key == KEY_E or key == KEY_ESCAPE or key == KEY_SPACE or key == KEY_ENTER:
			_view_board(false)
			get_viewport().set_input_as_handled()
		return
	if key == KEY_E and _near_gate and not _departing and not _viewing_board:
		var p := station.get_node_or_null("Player")
		if p != null and p.is_physics_processing():
			var next := GameState.next_planet()
			if next != "":
				_gate_prompt.visible = false
				get_viewport().set_input_as_handled()
				board_and_depart(next)
				return
	if key == KEY_E and _near_board and not _departing:
		var player := station.get_node_or_null("Player")
		if player != null and player.is_physics_processing():
			_view_board(true)
			get_viewport().set_input_as_handled()
			return

	# Preskok odhoda
	if _departing and not _skip:
		if key == KEY_SPACE or key == KEY_ENTER or key == KEY_ESCAPE:
			_skip = true
			get_viewport().set_input_as_handled()


var _look_cur := Vector3.ZERO


## Rez na nov kader (brez drsenja kamere).
func _cut_to(pos: Vector3, look: Vector3) -> void:
	_cam_fixed_pos = pos
	_look_cur = look
	_cam.global_position = pos
	_cam.look_at(look, Vector3.UP)


func _update_camera(delta: float) -> void:
	if _cam == null or not is_instance_valid(_cam):
		return
	var player := station.get_node_or_null("Player") as Node3D
	match _cam_mode:
		"watch":
			# Kamera stoji, Matka spremlja le z mehkim obračanjem
			if player != null:
				var target := player.global_position + Vector3(0, 1.5 * _matko_h / 3.0, 0)
				_look_cur = _look_cur.lerp(target, 1.0 - exp(-5.0 * delta))
				_cam.global_position = _cam_fixed_pos
				_cam.look_at(_look_cur, Vector3.UP)
		"fixed":
			_cam.global_position = _cam_fixed_pos
			if _ship != null:
				_look_cur = _ship_box.get_center() + Vector3(0, 1.0, 0) + (_ship.position - _ship_rest()) * 0.6
				_cam.look_at(_look_cur, Vector3.UP)
		"track":
			if _ship != null:
				var target := _ship.global_position + (_ship_box.get_center() - _ship_rest())
				_look_cur = _look_cur.lerp(target, 1.0 - exp(-12.0 * delta)) if _look_cur != Vector3.ZERO else target
				_cam.look_at(_look_cur, Vector3.UP)
	# Gladko tresenje (vsota sinusov namesto naključnega šuma)
	if _cam_shake > 0.0:
		_cam.h_offset = (sin(_time * 37.0) + sin(_time * 23.3) * 0.6) * 0.6 * _cam_shake
		_cam.v_offset = (sin(_time * 31.0 + 1.3) + sin(_time * 19.7) * 0.6) * 0.6 * _cam_shake
	else:
		_cam.h_offset = 0.0
		_cam.v_offset = 0.0


var _rest_pos := Vector3.ZERO
var _rest_set := false

func _ship_rest() -> Vector3:
	if not _rest_set and _ship != null:
		_rest_pos = _ship.position
		_rest_set = true
	return _rest_pos


# ======================================================================
#  POMOŽNO
# ======================================================================

func _strip_csg(node: Node) -> void:
	for c in node.get_children():
		if c is CSGShape3D:
			node.remove_child(c)
			c.free()


func _box(parent: Node, size: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)
	return mi


func _metal(color: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.metallic = 0.7
	m.roughness = 0.35
	return m


func _emissive(color: Color, energy: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.emission_enabled = true
	m.emission = color
	m.emission_energy_multiplier = energy
	return m


func _label3d(text: String, size: int, color: Color) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font = UiKit.display_font(900, 2)
	l.font_size = size
	l.modulate = color
	l.outline_size = 10
	l.outline_modulate = Color(0.02, 0.02, 0.06)
	l.pixel_size = 0.006
	l.set_meta("_no_polish", true)
	return l


func _play_sound(path: String, at: Vector3, volume_db: float = -6.0) -> AudioStreamPlayer3D:
	if not ResourceLoader.exists(path):
		return null
	var p := AudioStreamPlayer3D.new()
	p.stream = load(path)
	p.volume_db = volume_db
	p.unit_size = 12.0
	station.add_child(p)
	p.global_position = at
	p.play()
	p.finished.connect(p.queue_free)
	return p


## AABB modela v svetovnih koordinatah
func _aabb(root: Node3D) -> AABB:
	var result := AABB()
	var first := true
	for node in root.find_children("*", "VisualInstance3D", true, false):
		var vi := node as VisualInstance3D
		if vi is Light3D or vi is GPUParticles3D or vi is CPUParticles3D:
			continue
		var b := vi.global_transform * vi.get_aabb()
		if first:
			result = b
			first = false
		else:
			result = result.merge(b)
	if root is VisualInstance3D:
		var own := root.global_transform * (root as VisualInstance3D).get_aabb()
		result = own if first else result.merge(own)
	return result


## AABB modela v lokalnih koordinatah korena (brez skale korena)
func _aabb_local(root: Node3D) -> AABB:
	var world := _aabb(root)
	var inv := root.global_transform.affine_inverse()
	return inv * world
