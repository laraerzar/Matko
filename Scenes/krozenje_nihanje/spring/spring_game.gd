extends Control

# K2 – vzmetno nihalo in energija (matura pomlad 2025, 5.1–5.5; jesen 2024, 5.2–5.6)
# korak 0: k iz raztezka; 1: nastavi maso za ciljni T; 2: amplituda iz W; 3: v_max; 4: čas, ko je W_k = W_pr
const HUB_SCENE := "res://Scenes/krozenje_nihanje/nihanje_planet.tscn"
const P = preload("res://Scenes/krozenje_nihanje/spring/spring_physics.gd")
const STATION := 1
const PX_PER_M := 1100.0
const X_RANGE := 0.16 # m, navpično merilo grafa x(t)
const WINDOW := 4.0 # s, drseče okno grafov
const START_A := 0.08 # m, amplituda pred korakom 2
const COLOR_X := Color(0.95, 0.65, 0.2)
const COLOR_WK := Color(0.4, 0.9, 0.5)
const COLOR_WPR := Color(0.9, 0.45, 0.8)
const COLOR_AXIS := Color(1, 1, 1, 0.3)

var k := 0.0 # koeficient, ki ga je igralec izračunal; z njim računamo naprej
var m_known: float # utež v koraku 0
var dx_known: float # raztezek v koraku 0
var t_target: float
var energy: float # dana največja kinetična energija v koraku 2
var m := 0.5 # trenutna masa nihala
var amp := START_A
var x := 0.0
var v := 0.0
var sim_time := 0.0
var window := WINDOW
var time_scale := 1.0
var demo := false # zaključni počasni nihaj z oznako T/8
var history: Array[Vector4] = [] # (t, x, W_k, W_pr)
var step := 0
var mistakes := 0
var hint_text := ""

@onready var view: Control = $View
@onready var x_line: Line2D = $View/XLine
@onready var wk_line: Line2D = $View/WkLine
@onready var wpr_line: Line2D = $View/WprLine
@onready var task_label: Label = $Panel/VBox/Task
@onready var mass_row: HBoxContainer = $Panel/VBox/MassRow
@onready var mass_slider: HSlider = $Panel/VBox/MassRow/Slider
@onready var mass_value: Label = $Panel/VBox/MassRow/Value
@onready var mass_check: Button = $Panel/VBox/MassRow/Check
@onready var mass_feedback: Label = $Panel/VBox/MassFeedback
@onready var answer_panel = $Panel/VBox/AnswerPanel
@onready var hint_button: Button = $Panel/VBox/HintButton
@onready var hint_label: Label = $Panel/VBox/Hint
@onready var back_button: Button = $BackButton

func _ready() -> void:
	m_known = snappedf(randf_range(0.2, 0.5), 0.05)
	dx_known = snappedf(m_known * P.G / randf_range(20.0, 50.0), 0.001)
	view.draw.connect(_draw_view)
	mass_slider.value_changed.connect(func(g): mass_value.text = "%d g" % g)
	mass_check.pressed.connect(_check_mass)
	hint_button.pressed.connect(_toggle_hint)
	back_button.pressed.connect(_back)
	answer_panel.answered.connect(_on_answered)
	_enter_step(0)

func _physics_process(delta: float) -> void:
	if step > 0:
		var dt := delta * time_scale
		if demo:
			dt = minf(dt, window - sim_time) # po enem nihaju se slika ustavi
		if dt > 0.0:
			var s := P.step(x, v, k, m, dt)
			x = s[0]
			v = s[1]
			sim_time += dt
			_record()
	view.queue_redraw()

# spusti telo iz skrajne lege in začne grafe znova
func _swing(new_m: float, new_amp: float) -> void:
	m = new_m
	amp = new_amp
	x = amp
	v = 0.0
	sim_time = 0.0
	history.clear()
	_record()

func _record() -> void:
	history.append(Vector4(sim_time, x, P.kinetic(m, v), P.elastic(k, x)))
	while history[0].x < sim_time - window:
		history.pop_front()
	var xr := _x_rect()
	var er := _energy_rect()
	var t0 := maxf(0.0, sim_time - window)
	var e_max := P.elastic(k, amp)
	var xs := PackedVector2Array()
	var wks := PackedVector2Array()
	var wprs := PackedVector2Array()
	for h in history:
		var u := (h.x - t0) / window
		xs.append(Vector2(xr.position.x + u * xr.size.x, xr.get_center().y - h.y / X_RANGE * xr.size.y * 0.5))
		wks.append(Vector2(er.position.x + u * er.size.x, er.end.y - h.z / e_max * er.size.y * 0.9))
		wprs.append(Vector2(er.position.x + u * er.size.x, er.end.y - h.w / e_max * er.size.y * 0.9))
	x_line.points = xs
	wk_line.points = wks
	wpr_line.points = wprs

func _enter_step(new_step: int) -> void:
	step = new_step
	hint_label.visible = false
	mass_row.visible = step == 1
	mass_feedback.visible = step == 1
	answer_panel.visible = step != 1
	for line in [x_line, wk_line, wpr_line]:
		line.visible = step > 0
	match step:
		0:
			task_label.text = "Na navpično vzmet obesimo utež z maso m = %d g. Vzmet se raztegne za Δx = %s cm.\nIzračunaj koeficient vzmeti k (g = 9,81 m/s²)." % [roundi(m_known * 1000.0), _num(dx_known * 100.0)]
			hint_text = "V ravnovesju je sila vzmeti enaka teži uteži:\nk·Δx = m·g  →  k = m·g / Δx   (m v kg, Δx v m)"
			answer_panel.ask(P.stiffness(m_known, dx_known), "N/m")
		1:
			t_target = snappedf(P.period(randf_range(0.2, 1.0), k), 0.01)
			_swing(mass_slider.value / 1000.0, START_A)
			task_label.text = "Isto vzmet (k = %s N/m) vpnemo vodoravno, telo drsi brez trenja.\nNastavi maso telesa tako, da bo nihajni čas T = %s s, in jo preveri.\nZa fine premike uporabi puščici na tipkovnici." % [_num(k), _num(t_target)]
			hint_text = "T = 2π·√(m/k)  →  m = k·T² / (4π²)"
			mass_feedback.text = ""
		2:
			energy = snappedf(P.elastic(k, randf_range(0.08, 0.15)), 0.01)
			task_label.text = "Telo (m = %d g, k = %s N/m) naj niha tako, da bo njegova največja kinetična energija W = %s J.\nKolikšna mora biti amplituda A? (na tri decimalke)" % [roundi(m * 1000.0), _num(k), _num(energy)]
			hint_text = "W_k,max = W_pr,max = ½·k·A²  →  A = √(2W/k)"
			answer_panel.ask(P.amplitude(energy, k), "m")
		3:
			_swing(m, P.amplitude(energy, k))
			task_label.text = "Telo niha z amplitudo A = %s m (m = %d g, k = %s N/m).\nKolikšna je njegova največja hitrost?" % [_num(amp, 0.001), roundi(m * 1000.0), _num(k)]
			hint_text = "½·m·v_max² = ½·k·A²  →  v_max = A·√(k/m)"
			answer_panel.ask(P.v_max(amp, k, m), "m/s")
		4:
			task_label.text = "Telo spustimo iz skrajne lege (m = %d g, k = %s N/m).\nPo kolikšnem času sta kinetična in prožnostna energija prvič enaki? (na tri decimalke)" % [roundi(m * 1000.0), _num(k)]
			hint_text = "x = A·cos(ωt). Energiji sta enaki pri x = A/√2, torej ωt = π/4:\nt = T/8,  T = 2π·√(m/k)"
			answer_panel.ask(P.equal_energy_time(m, k), "s")

func _on_answered(correct: bool) -> void:
	if not correct:
		mistakes += 1
		return
	if step == 0:
		k = snappedf(answer_panel.parse(answer_panel.input.text), 0.01)
	if step == 4:
		_finish()
	else:
		_enter_step(step + 1)

# napredek zapišemo takoj, nato en nihaj počasi pokažemo, kje sta energiji enaki
func _finish() -> void:
	if not NihanjeGameProgress.completed[STATION]: # ponovitev ne šteje napak dvakrat
		NihanjeGameProgress.completed[STATION] = true
		NihanjeGameProgress.mistakes += mistakes
	demo = true
	window = P.period(m, k)
	time_scale = window / 4.0 # en nihaj traja 4 s
	_swing(m, amp)
	answer_panel.visible = false
	hint_button.visible = false
	hint_label.visible = false
	task_label.text = "Vzmet je umerjena! Opazuj: pri t = T/8 = %s s sta W_k in W_pr enaki.\nKmalu se vrneš na planet …" % _num(window / 8.0, 0.001)
	get_tree().create_timer(7.0).timeout.connect(_back)

func _check_mass() -> void:
	_swing(mass_slider.value / 1000.0, START_A)
	var target := P.mass_for_period(t_target, k)
	if absf(m - target) <= target * 0.02:
		mass_feedback.text = "Pravilno! m = %d g" % roundi(m * 1000.0)
		mass_check.disabled = true # dvojni klik ne sme dvakrat preskočiti koraka
		get_tree().create_timer(3.0).timeout.connect(_enter_step.bind(2))
	else:
		mistakes += 1
		mass_feedback.text = "Nihajni čas se ne ujema. Poskusi znova."

func _toggle_hint() -> void:
	hint_label.visible = not hint_label.visible
	hint_label.text = hint_text

# slovenski zapis števila z decimalno vejico
func _num(value: float, precision: float = 0.01) -> String:
	return str(snappedf(value, precision)).replace(".", ",")

func _x_rect() -> Rect2:
	return Rect2(40, 190, view.size.x - 60, 160)

func _energy_rect() -> Rect2:
	return Rect2(150, 400, view.size.x - 170, 150)

func _draw_view() -> void:
	if step == 0:
		_draw_hanging()
		return
	# vodoravna vzmet s steno, tlemi in oznako ravnovesne lege
	var eq := Vector2(view.size.x * 0.55, 90)
	var size := 36.0 + 24.0 * m # večja masa, večje telo
	var body := Vector2(eq.x + x * PX_PER_M, eq.y)
	var floor_y := eq.y + size * 0.5
	view.draw_line(Vector2(20, 40), Vector2(20, floor_y), Color(0.7, 0.7, 0.8), 6.0)
	view.draw_line(Vector2(20, floor_y), Vector2(view.size.x - 20, floor_y), Color(0.7, 0.7, 0.8), 3.0)
	view.draw_dashed_line(Vector2(eq.x, 40), Vector2(eq.x, floor_y + 20), COLOR_AXIS, 2.0, 8.0)
	_draw_spring(Vector2(20, eq.y), body - Vector2(size * 0.5, 0))
	view.draw_rect(Rect2(body - Vector2(size, size) * 0.5, Vector2(size, size)), COLOR_X)

	var xr := _x_rect()
	view.draw_line(xr.position, Vector2(xr.position.x, xr.end.y), COLOR_AXIS, 2.0)
	view.draw_line(Vector2(xr.position.x, xr.get_center().y), Vector2(xr.end.x, xr.get_center().y), COLOR_AXIS, 2.0)
	_draw_text(xr.position + Vector2(8, 0), "x(t), okno %s s" % _num(window), COLOR_X)

	# stolpca energij in graf W(t)
	var er := _energy_rect()
	var e_max := P.elastic(k, amp)
	var bars := [[P.kinetic(m, v), COLOR_WK, "W_k"], [P.elastic(k, x), COLOR_WPR, "W_pr"]]
	for i in bars.size():
		var h: float = bars[i][0] / e_max * er.size.y * 0.9
		var left := 30.0 + 55.0 * i
		view.draw_rect(Rect2(left, er.end.y - h, 36, h), bars[i][1])
		_draw_text(Vector2(left, er.end.y + 20), bars[i][2], bars[i][1])
	view.draw_line(Vector2(20, er.end.y), Vector2(130, er.end.y), COLOR_AXIS, 2.0)
	view.draw_line(er.position, Vector2(er.position.x, er.end.y), COLOR_AXIS, 2.0)
	view.draw_line(Vector2(er.position.x, er.end.y), er.end, COLOR_AXIS, 2.0)
	_draw_text(er.position + Vector2(8, -6), "W_k(t) in W_pr(t), največ %s J" % _num(e_max, 0.001), Color.WHITE)
	if demo:
		var mark_x := er.position.x + er.size.x / 8.0
		view.draw_line(Vector2(mark_x, er.position.y), Vector2(mark_x, er.end.y), Color.YELLOW, 3.0)
		view.draw_circle(Vector2(mark_x, er.end.y - er.size.y * 0.45), 7.0, Color.YELLOW)
		_draw_text(Vector2(mark_x - 20, er.end.y + 20), "t = T/8: W_k = W_pr", Color.YELLOW)

# korak 0: neobremenjena in obremenjena navpična vzmet
func _draw_hanging() -> void:
	var top := 80.0
	var free_end := top + 180.0
	var loaded_end := free_end + dx_known * 800.0
	var left := view.size.x * 0.3
	var right := view.size.x * 0.65
	view.draw_line(Vector2(left - 60, top), Vector2(right + 60, top), Color(0.7, 0.7, 0.8), 6.0)
	_draw_spring(Vector2(left, top), Vector2(left, free_end))
	_draw_spring(Vector2(right, top), Vector2(right, loaded_end))
	view.draw_rect(Rect2(right - 25, loaded_end, 50, 50), COLOR_X)
	view.draw_dashed_line(Vector2(left, free_end), Vector2(right + 60, free_end), COLOR_AXIS, 2.0, 8.0)
	view.draw_dashed_line(Vector2(right, loaded_end), Vector2(right + 60, loaded_end), COLOR_AXIS, 2.0, 8.0)
	view.draw_line(Vector2(right + 50, free_end), Vector2(right + 50, loaded_end), Color.YELLOW, 3.0)
	_draw_text(Vector2(right + 62, (free_end + loaded_end) * 0.5), "Δx", Color.YELLOW)
	_draw_text(Vector2(right - 8, loaded_end + 72), "m", COLOR_X)

# cikcak vzmet med dvema točkama
func _draw_spring(from: Vector2, to: Vector2) -> void:
	var coils := 14
	var side := (to - from).normalized().orthogonal() * 14.0
	var points := PackedVector2Array([from])
	for i in coils:
		points.append(from.lerp(to, (i + 0.5) / coils) + side * (1.0 if i % 2 == 0 else -1.0))
	points.append(to)
	view.draw_polyline(points, Color(0.9, 0.9, 0.9), 2.0)

func _draw_text(pos: Vector2, text: String, color: Color) -> void:
	view.draw_string(ThemeDB.fallback_font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, color)

func _back() -> void:
	get_tree().change_scene_to_file(HUB_SCENE)
