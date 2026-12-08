extends Control

# K1 – nitno nihalo na tujem planetu (matura jesen 2025, 2. pola, 5.1–5.8)
# korak 0: izmeri 10 nihajev → g; 1: nastavi dolžino za ciljni T; 2: dvig h; 3: največja hitrost v
const HUB_SCENE := "res://Scenes/krozenje_nihanje/nihanje_planet.tscn"
const P = preload("res://Scenes/krozenje_nihanje/pendulum/pendulum_physics.gd")
const F = preload("res://Scenes/krozenje_nihanje/fmt.gd")
const STATION := 0
const N_SWINGS := 10
const PX_PER_M := 160.0
const MEASURE_TOL := 0.05 # meritev s štoparico ni natančna na 2 %, zato ±5 %

var g_true: float # skriti g planeta
var g_player: float # g, ki ga je igralec izračunal; z njim računamo naprej
var l_known: float
var t_target: float
var phi: float # odklon v koraku 3 (radiani)
var length: float # trenutna dolžina nihala
var theta := 0.0
var omega := 0.0
var step := 0
var mistakes := 0
var stopwatch_running := false
var stopwatch_time := 0.0
var hint_text := "" # stalni del namiga za trenutni korak

@onready var view: Control = $View
@onready var task_label: Label = $Panel/VBox/Task
@onready var stopwatch_row: HBoxContainer = $Panel/VBox/Stopwatch
@onready var stopwatch_label: Label = $Panel/VBox/Stopwatch/Time
@onready var start_button: Button = $Panel/VBox/Stopwatch/StartStop
@onready var reset_button: Button = $Panel/VBox/Stopwatch/Reset
@onready var length_row: HBoxContainer = $Panel/VBox/LengthRow
@onready var length_slider: HSlider = $Panel/VBox/LengthRow/Slider
@onready var length_value: Label = $Panel/VBox/LengthRow/Value
@onready var length_check: Button = $Panel/VBox/LengthRow/Check
@onready var length_feedback: Label = $Panel/VBox/LengthFeedback
@onready var answer_panel = $Panel/VBox/AnswerPanel
@onready var hint_button: Button = $Panel/VBox/HintButton
@onready var hint_label: Label = $Panel/VBox/Hint
@onready var back_button: Button = $BackButton

func _ready() -> void:
	g_true = snappedf(randf_range(3.0, 25.0), 0.1)
	l_known = snappedf(randf_range(0.6, 2.0), 0.05)
	view.draw.connect(_draw_pendulum)
	start_button.pressed.connect(_toggle_stopwatch)
	reset_button.pressed.connect(_reset_stopwatch)
	length_slider.value_changed.connect(func(v): length_value.text = ("%.2f m" % v).replace(".", ","))
	length_check.pressed.connect(_check_length)
	hint_button.pressed.connect(_toggle_hint)
	back_button.pressed.connect(_back)
	answer_panel.answered.connect(_on_answered)
	_swing(l_known, deg_to_rad(8.0))
	_enter_step(0)

func _physics_process(delta: float) -> void:
	# od koraka 1 niha z igralčevim g, da se nastavljena dolžina ujema s ciljnim T tudi na štoparici
	var s := P.step(theta, omega, g_true if step == 0 else g_player, length, delta)
	theta = s[0]
	omega = s[1]
	if stopwatch_running:
		stopwatch_time += delta
		_update_stopwatch()
	view.queue_redraw()

func _swing(new_length: float, angle: float) -> void:
	length = new_length
	theta = angle
	omega = 0.0

func _enter_step(new_step: int) -> void:
	step = new_step
	hint_label.visible = false
	# štoparica je potrebna pri meritvi g in pri nastavljanju dolžine
	stopwatch_row.visible = step <= 1
	if step > 1:
		_reset_stopwatch()
	length_row.visible = step == 1
	length_feedback.visible = step == 1
	answer_panel.visible = step != 1
	match step:
		0:
			task_label.text = "Pristal si na planetu z neznanim težnim pospeškom g. Nihalo je dolgo l = %s m.\nS štoparico izmeri čas %d nihajev in izračunaj g planeta." % [F.num(l_known), N_SWINGS]
			hint_text = "T = 2π·√(l/g)  →  g = 4π²·l / T²\nEn nihaj: utež gre tja in nazaj do iste lege. T = t / %d." % N_SWINGS
			answer_panel.tolerance = MEASURE_TOL
			answer_panel.ask(g_true, "m/s²")
		1:
			t_target = snappedf(P.period(randf_range(0.4, 2.5), g_player), 0.1)
			task_label.text = "Uro ladje moramo umeriti: nihalo naj ima nihajni čas T = %s s.\nZ drsnikom nastavi dolžino (g = %s m/s²) in jo preveri." % [F.num(t_target), F.num(g_player)]
			hint_text = "T = 2π·√(l/g)  →  l = g·T² / (4π²)"
			length_feedback.text = ""
		2:
			phi = deg_to_rad(randi_range(20, 40))
			_swing(length, phi)
			task_label.text = "Nihalo (l = %s m) odmaknemo za φ = %d° in spustimo.\nZa koliko se utež pri odmiku dvigne glede na najnižjo lego?" % [F.num(length), roundi(rad_to_deg(phi))]
			hint_text = "h = l·(1 − cos φ)"
			answer_panel.tolerance = 0.02
			answer_panel.ask(length * (1.0 - cos(phi)), "m")
		3:
			task_label.text = "Kolikšna je največja hitrost uteži (l = %s m, φ = %d°, g = %s m/s²)?" % [F.num(length), roundi(rad_to_deg(phi)), F.num(g_player)]
			hint_text = "Energijski zakon: m·g·h = ½·m·v²  →  v = √(2·g·h),  h = l·(1 − cos φ)"
			answer_panel.ask(sqrt(2.0 * g_player * length * (1.0 - cos(phi))), "m/s")
		4:
			task_label.text = "Nihalo je umerjeno! Vračam te na planet …"
			hint_button.visible = false
			answer_panel.visible = false
			if not NihanjeGameProgress.completed[STATION]: # ponovitev ne šteje napak dvakrat
				NihanjeGameProgress.completed[STATION] = true
				NihanjeGameProgress.mistakes += mistakes
			get_tree().create_timer(2.0).timeout.connect(_back)

func _on_answered(correct: bool) -> void:
	if not correct:
		mistakes += 1
		return
	if step == 0:
		g_player = answer_panel.parse(answer_panel.input.text)
	_enter_step(step + 1)

func _check_length() -> void:
	_swing(length_slider.value, deg_to_rad(8.0))
	_update_hint() # odprt namig naj kaže T pri novi dolžini
	var target := P.length_for_period(t_target, g_player)
	if absf(length - target) <= target * 0.02:
		length_feedback.text = "Pravilno! l = %s m" % F.num(length)
		length_check.disabled = true # dvojni klik ne sme dvakrat preskočiti koraka
		get_tree().create_timer(1.5).timeout.connect(_enter_step.bind(2))
	else:
		mistakes += 1
		length_feedback.text = "Nihajni čas se ne ujema. Poskusi znova."

func _toggle_hint() -> void:
	hint_label.visible = not hint_label.visible
	_update_hint()

func _update_hint() -> void:
	hint_label.text = hint_text
	if step == 1: # v koraku 0 bi ta vrstica izdala g, zato le pri nastavljanju dolžine
		hint_label.text += "\nČas enega nihaja pri l = %s m: T = %s s" % [F.num(length), F.num(P.period(length, g_player))]

func _toggle_stopwatch() -> void:
	stopwatch_running = not stopwatch_running
	start_button.text = "Ustavi" if stopwatch_running else "Začni"

func _reset_stopwatch() -> void:
	stopwatch_time = 0.0
	if stopwatch_running:
		_toggle_stopwatch()
	_update_stopwatch()

func _update_stopwatch() -> void:
	stopwatch_label.text = ("%.2f s" % stopwatch_time).replace(".", ",")

func _draw_pendulum() -> void:
	var pivot := Vector2(view.size.x * 0.5, 60.0)
	var bob := pivot + Vector2(sin(theta), cos(theta)) * length * PX_PER_M
	view.draw_line(pivot + Vector2(-80, 0), pivot + Vector2(80, 0), Color(0.7, 0.7, 0.8), 6.0)
	# navpičnica kot oznaka ravnovesne lege, ob kateri štejemo nihaje
	view.draw_dashed_line(pivot, pivot + Vector2(0, length * PX_PER_M + 40), Color(1, 1, 1, 0.3), 2.0, 8.0)
	view.draw_line(pivot, bob, Color(0.9, 0.9, 0.9), 2.0)
	view.draw_circle(bob, 18.0, Color(0.95, 0.65, 0.2))

func _back() -> void:
	get_tree().change_scene_to_file(HUB_SCENE)
