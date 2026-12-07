extends Control

# K4 – geostacionarni satelit (matura, 2. pola, 6. naloga)
# korak 0: hitrost za krožno tirnico; 1: obhodni čas; 2: polmer stacionarne tirnice; 3: čas potovanja signala
const HUB_SCENE := "res://Scenes/krozenje_nihanje/nihanje_planet.tscn"
const P = preload("res://Scenes/krozenje_nihanje/orbit/orbit_physics.gd")
const STATION := 2
const EARTH := {"name": "Zemlja", "gm": 3.986e14, "gm_text": "3,986·10¹⁴", "radius": 6.371e6, "day": 86164.0}
const PLANETS := [
	EARTH,
	{"name": "Mars", "gm": 4.283e13, "gm_text": "4,283·10¹³", "radius": 3.39e6, "day": 88643.0},
	{"name": "Nihalia", "gm": 1.2e15, "gm_text": "1,2·10¹⁵", "radius": 9.0e6, "day": 50400.0},
]
const LEO_TIME_SCALE := 600.0 # 1 s igre = 10 min
const DAY_SECONDS := 8.0 # v korakih 2 in 3 traja en dan planeta 8 s
const LOCK_ANGLE := 0.21 # rad (12°), snop antene; pri r znotraj ±2 % ostane signal povezan ves dan
const TRAIL_MAX := 600
const COLOR_PLANET := Color(0.2, 0.45, 0.8)
const COLOR_SAT := Color(0.95, 0.65, 0.2)
const COLOR_SIGNAL := Color(0.4, 0.9, 0.5)
const COLOR_LOST := Color(0.95, 0.35, 0.35)
const COLOR_AXIS := Color(1, 1, 1, 0.3)

var planet := EARTH
var r_orbit: float # polmer tirnice v korakih 0 in 1
var r_view: float # polmer, ki ga prikažemo na 40 % pogleda
var x := 0.0 # m, lega in hitrost satelita; središče planeta je v izhodišču
var y := 0.0
var vx := 0.0
var vy := 0.0
var launched := false # satelit je na sliki
var flying := false # satelit se giblje (po trku ali pobegu obstane)
var counting := false # po pravilnem odgovoru štejemo en obhod oziroma en dan
var sim_time := 0.0 # čas od izstrelitve
var swept := 0.0 # prepotovani kot od izstrelitve
var planet_time := 0.0 # za vrtenje planeta
var time_scale := LEO_TIME_SCALE
var step := 0
var mistakes := 0
var hint_text := ""

@onready var view: Control = $View
@onready var trail: Line2D = $View/Trail
@onready var task_label: Label = $Panel/VBox/Task
@onready var status_label: Label = $Panel/VBox/Status
@onready var answer_panel = $Panel/VBox/AnswerPanel
@onready var hint_button: Button = $Panel/VBox/HintButton
@onready var hint_label: Label = $Panel/VBox/Hint
@onready var back_button: Button = $BackButton

func _ready() -> void:
	r_orbit = snappedf(randf_range(7.0e6, 9.0e6), 1.0e5)
	r_view = r_orbit
	view.draw.connect(_draw_view)
	hint_button.pressed.connect(_toggle_hint)
	back_button.pressed.connect(_back)
	answer_panel.answered.connect(_on_answered)
	_enter_step(0)

func _physics_process(delta: float) -> void:
	var dt := delta * time_scale
	planet_time += dt
	if flying:
		_advance(dt)
	view.queue_redraw()

func _advance(dt: float) -> void:
	var angle := atan2(y, x)
	var s := P.step(x, y, vx, vy, planet.gm, dt)
	x = s[0]
	y = s[1]
	vx = s[2]
	vy = s[3]
	var turned := wrapf(atan2(y, x) - angle, -PI, PI)
	sim_time += dt
	swept += turned
	trail.add_point(_to_view(x, y))
	if trail.get_point_count() > TRAIL_MAX:
		trail.remove_point(0)
	var r := sqrt(x * x + y * y)
	if r <= planet.radius:
		flying = false
		status_label.text = "Trk! Satelit je zadel planet – hitrost je bila premajhna."
	elif r > 4.0 * r_view:
		flying = false
		status_label.text = "Satelit je odletel daleč od planeta – hitrost je bila prevelika."
	elif counting and step == 1 and swept >= TAU:
		var period := sim_time - dt * (swept - TAU) / turned
		_confirm("En obhod je trajal T = %d s. Ujema se!" % roundi(period))
	elif counting and step == 2 and sim_time >= planet.day:
		_confirm("Satelit je ves dan ostal nad bazo, signal je povezan!")

# simulacija je potrdila odgovor; po kratkem premoru naslednji korak
func _confirm(text: String) -> void:
	counting = false
	status_label.text = text
	get_tree().create_timer(3.0).timeout.connect(_enter_step.bind(step + 1))

# izstreli satelit v razdalji r pri polarnem kotu angle, pravokotno na zveznico s hitrostjo speed
func _launch(r: float, speed: float, angle: float) -> void:
	x = r * cos(angle)
	y = r * sin(angle)
	vx = -speed * sin(angle)
	vy = speed * cos(angle)
	launched = true
	flying = true
	sim_time = 0.0
	swept = 0.0
	trail.clear_points()

func _enter_step(new_step: int) -> void:
	step = new_step
	hint_label.visible = false
	status_label.text = ""
	answer_panel.visible = true
	match step:
		0:
			task_label.text = "Satelit naj kroži okoli Zemlje (GM = %s m³/s²) po krožnici s polmerom r = %d km od središča.\nS kolikšno hitrostjo ga moraš izstreliti?" % [planet.gm_text, roundi(r_orbit / 1000.0)]
			hint_text = "Gravitacija je radialna sila: G·M·m/r² = m·v²/r  →  v = √(GM/r)   (r v metrih!)"
			_launch(r_orbit, 0.0, PI / 2.0)
			flying = false # čaka na izstrelitev
			answer_panel.ask(P.circular_speed(planet.gm, r_orbit), "m/s")
		1:
			var v := P.circular_speed(planet.gm, r_orbit)
			task_label.text = "Satelit kroži (r = %d km, v = %d m/s).\nKoliko časa traja en obhod?" % [roundi(r_orbit / 1000.0), roundi(v)]
			hint_text = "T = 2π·r / v"
			answer_panel.ask(P.orbital_period(r_orbit, v), "s")
		2:
			planet = PLANETS.pick_random()
			r_view = P.stationary_radius(planet.gm, planet.day)
			time_scale = planet.day / DAY_SECONDS
			planet_time = 0.0
			launched = false
			flying = false
			trail.clear_points()
			task_label.text = "Planet %s: GM = %s m³/s², en zasuk okoli osi traja T = %d s.\nNa kolikšni razdalji od središča mora krožiti satelit, da bo ves čas nad bazo?" % [planet.name, planet.gm_text, roundi(planet.day)]
			hint_text = "Obhodni čas satelita mora biti enak zasuku planeta: GM/r² = ω²·r, ω = 2π/T\n→  r = ∛(GM·T² / 4π²)   (rezultat pretvori v km)"
			answer_panel.ask(r_view / 1000.0, "km")
		3:
			_launch(r_view, P.circular_speed(planet.gm, r_view), _base_angle())
			task_label.text = "Satelit je na stacionarni tirnici (r = %d km), polmer planeta je R = %d km.\nKoliko časa potuje signal od satelita do baze pod njim?" % [roundi(r_view / 1000.0), roundi(planet.radius / 1000.0)]
			hint_text = "t = (r − R) / c,   c = 3,00·10⁸ m/s"
			answer_panel.ask(P.signal_time(r_view, planet.radius), "s")

func _on_answered(correct: bool) -> void:
	if not correct:
		mistakes += 1
	var value: float = answer_panel.parse(answer_panel.input.text)
	match step:
		0:
			# satelit poleti z vpisano hitrostjo, da je napaka vidna
			_launch(r_orbit, clampf(value, 0.0, 1.0e6), PI / 2.0)
			if correct:
				_enter_step(1)
			else:
				status_label.text = "Opazuj tirnico: to ni načrtovana krožnica."
		1:
			if correct:
				_launch(r_orbit, P.circular_speed(planet.gm, r_orbit), PI / 2.0)
				_start_counting("Preverjam: merim en obhod …")
		2:
			var r := value * 1000.0
			if r <= planet.radius or r > 4.0 * r_view:
				launched = false
				flying = false
				trail.clear_points()
				status_label.text = "Ta polmer ni smiseln: je pod površjem ali daleč izven slike. Preveri enote."
				return
			_launch(r, P.circular_speed(planet.gm, r), _base_angle())
			if correct:
				_start_counting("Preverjam: spremljam satelit en dan …")
			else:
				status_label.text = "Opazuj: satelit uhaja bazi in signal se izgubi."
		3:
			if correct:
				_finish()

func _start_counting(text: String) -> void:
	counting = true
	answer_panel.visible = false
	status_label.text = text

func _finish() -> void:
	if not NihanjeGameProgress.completed[STATION]: # ponovitev ne šteje napak dvakrat
		NihanjeGameProgress.completed[STATION] = true
		NihanjeGameProgress.mistakes += mistakes
	answer_panel.visible = false
	hint_button.visible = false
	hint_label.visible = false
	task_label.text = "Zveza je vzpostavljena! Kmalu se vrneš na planet …"
	get_tree().create_timer(5.0).timeout.connect(_back)

func _toggle_hint() -> void:
	hint_label.visible = not hint_label.visible
	hint_label.text = hint_text

# kot baze z anteno; planet se zasuče enkrat v enem dnevu
func _base_angle() -> float:
	return PI / 2.0 + TAU * planet_time / planet.day

# metri → piksli; y je obrnjen, da planet in satelit krožita v nasprotni smeri urinega kazalca
func _to_view(px: float, py: float) -> Vector2:
	return view.size * 0.5 + Vector2(px, -py) * (minf(view.size.x, view.size.y) * 0.4 / r_view)

func _draw_view() -> void:
	var center := _to_view(0.0, 0.0)
	var px_radius := center.distance_to(_to_view(planet.radius, 0.0))
	var angle := _base_angle()
	var out := Vector2(cos(angle), -sin(angle))
	if step <= 1: # načrtovana tirnica
		view.draw_arc(center, center.distance_to(_to_view(r_orbit, 0.0)), 0.0, TAU, 128, COLOR_AXIS, 1.0)
	view.draw_circle(center, px_radius, COLOR_PLANET)
	for i in 3: # lise na površju, da se vidi vrtenje
		var a := angle + TAU * i / 3.0 + 0.7
		view.draw_circle(center + Vector2(cos(a), -sin(a)) * px_radius * 0.55, px_radius * 0.18, Color(0.3, 0.65, 0.4))
	var antenna := center + out * (px_radius + 12.0)
	view.draw_line(center + out * px_radius, antenna, Color.WHITE, 3.0)
	view.draw_circle(antenna, 4.0, Color.WHITE)

	if launched:
		var sat := _to_view(x, y)
		if step >= 2:
			if absf(wrapf(atan2(y, x) - angle, -PI, PI)) <= LOCK_ANGLE:
				view.draw_line(antenna, sat, COLOR_SIGNAL, 3.0)
				_draw_text(Vector2(20, 60), "Signal povezan", COLOR_SIGNAL)
			else:
				view.draw_dashed_line(antenna, sat, COLOR_LOST, 1.0, 6.0)
				_draw_text(Vector2(20, 60), "Signal izgubljen", COLOR_LOST)
		view.draw_rect(Rect2(sat - Vector2(5, 5), Vector2(10, 10)), COLOR_SAT)
		view.draw_line(sat - Vector2(14, 0), sat + Vector2(14, 0), COLOR_SAT, 2.0)

	var scale_text := "%d min" % roundi(time_scale / 60.0) if time_scale < 3600.0 else "%s h" % _num(time_scale / 3600.0)
	_draw_text(Vector2(20, 36), "%s · 1 s igre = %s" % [planet.name, scale_text], Color.WHITE)
	if counting:
		_draw_text(Vector2(20, 84), "t = %d s" % roundi(sim_time), Color.YELLOW)

func _draw_text(pos: Vector2, text: String, color: Color) -> void:
	view.draw_string(ThemeDB.fallback_font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, color)

# slovenski zapis števila z decimalno vejico
func _num(value: float) -> String:
	return str(snappedf(value, 0.1)).replace(".", ",")

func _back() -> void:
	get_tree().change_scene_to_file(HUB_SCENE)
