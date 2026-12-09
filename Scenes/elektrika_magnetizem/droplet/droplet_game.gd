extends Control

# E1 – lebdeča oljna kapljica (matura pomlad 2025, 2. pola, 4.1–4.8)
# korak 0: število elektronov N; 1: napetost za lebdenje; 2: delo A v J in eV; 3: hitrost v B (s težo)
const HUB_SCENE := "res://Scenes/elektrika_magnetizem/elektrika_planet.tscn"
const P = preload("res://Scenes/elektrika_magnetizem/droplet/droplet_physics.gd")
const F = preload("res://Scenes/krozenje_nihanje/fmt.gd")
const STATION := 0
const SLOW := 30.0 # upočasnitev časa, sicer kapljica pade v nekaj stotinkah sekunde
const GAP_PX := 360.0 # razmik plošč na zaslonu
const PLATE_W := 360.0 # da oznaka d še ostane na zaslonu
const DROP_R := 10.0 # px, kapljica ni v merilu
const FORCE_PX := 70.0 # dolžina puščice za težo m·g
const A_POS := -0.2 # lega točk A in B v delih razmika d (od sredine navzgor)
const B_POS := 0.2
const VOLTAGE_TOL := 0.02
const COLOR_FE := Color(0.4, 0.75, 1.0)
const COLOR_FG := Color(0.95, 0.65, 0.2)
const COLOR_FIELD := Color(0.55, 0.8, 1.0)

var n_electrons: int
var q: float
var m: float
var d: float
var u_float: float # napetost, pri kateri kapljica lebdi
var u2: float # povečana napetost v korakih 2 in 3
var du: float # potencialna razlika med A in B
var u := 0.0 # trenutna napetost med ploščama
var y := 0.0 # lega kapljice od sredine, navzgor pozitivna (m)
var v := 0.0
var running := false
var demo := false # zaključni pospešek od A do B
var v_b := -1.0 # hitrost v B iz simulacije; −1, dokler je kapljica ne doseže
var ev_part := false # v koraku 2 sprašujemo še po delu v eV
var step := 0
var mistakes := 0
var hint_text := ""

@onready var view: Control = $View
@onready var task_label: Label = $Panel/VBox/Task
@onready var voltage_box: VBoxContainer = $Panel/VBox/Voltage
@onready var voltage_slider: HSlider = $Panel/VBox/Voltage/Slider
@onready var voltage_value: Label = $Panel/VBox/Voltage/Value
@onready var center_button: Button = $Panel/VBox/Voltage/Buttons/Center
@onready var voltage_check: Button = $Panel/VBox/Voltage/Buttons/Check
@onready var voltage_feedback: Label = $Panel/VBox/VoltageFeedback
@onready var answer_panel = $Panel/VBox/AnswerPanel
@onready var hint_button: Button = $Panel/VBox/HintButton
@onready var hint_label: Label = $Panel/VBox/Hint
@onready var back_button: Button = $BackButton

func _ready() -> void:
	n_electrons = randi_range(10, 30)
	q = n_electrons * P.E_CHARGE
	m = snappedf(randf_range(4.0, 9.0), 0.1) * 1e-17
	d = snappedf(randf_range(0.8, 1.5), 0.1) * 0.01
	u_float = P.float_voltage(m, q, d, P.G)
	u2 = snappedf(u_float * randf_range(2.0, 3.0), 0.1)
	du = u2 * (B_POS - A_POS)
	voltage_slider.max_value = snappedf(u_float * randf_range(2.0, 2.8), 0.1) # skala ne izda rešitve
	voltage_slider.value = 0.0
	view.draw.connect(_draw_view)
	voltage_slider.value_changed.connect(_set_voltage)
	center_button.pressed.connect(_center)
	voltage_check.pressed.connect(_check_voltage)
	hint_button.pressed.connect(_toggle_hint)
	back_button.pressed.connect(_back)
	answer_panel.answered.connect(_on_answered)
	_enter_step(0)

func _physics_process(delta: float) -> void:
	if running:
		var s := P.step(y, v, q, m, u, d, P.G, delta / SLOW)
		if demo and s[0] >= B_POS * d:
			# hitrost ob prehodu točke B (linearna interpolacija), nato se kapljica ustavi
			v_b = v + (s[1] - v) * (B_POS * d - y) / (s[0] - y)
			y = B_POS * d
			running = false
		else:
			y = s[0]
			v = s[1]
		var limit := d * 0.5 - DROP_R / _px_per_m()
		if absf(y) > limit: # kapljica obstane na plošči
			y = clampf(y, -limit, limit)
			v = 0.0
	view.queue_redraw()

# razdalja med točkama A in B (m)
func _ab() -> float:
	return (B_POS - A_POS) * d

func _px_per_m() -> float:
	return GAP_PX / d

func _set_voltage(value: float) -> void:
	u = value
	voltage_value.text = "U = %s V    E = U/d = %s V/m" % [F.num(u, 3), F.num(P.field(u, d), 1)]

func _center() -> void:
	y = 0.0
	v = 0.0

func _enter_step(new_step: int) -> void:
	step = new_step
	hint_label.visible = false
	voltage_box.visible = step == 1
	voltage_feedback.visible = step == 1
	answer_panel.visible = step in [0, 2, 3]
	match step:
		0:
			running = false
			_center()
			task_label.text = "Senzor naboja ladje meri oljne kapljice. Kapljica je izgubila nekaj elektronov in ima naboj q = %s C.\nKoliko elektronov je izgubila?" % F.sci(q, 3)
			hint_text = "q = N·e  →  N = q / e,   e = 1,6·10⁻¹⁹ C"
			answer_panel.ask(n_electrons, "")
		1:
			_center()
			_set_voltage(voltage_slider.value)
			voltage_check.disabled = false
			voltage_feedback.text = ""
			running = true
			task_label.text = "Kapljica (m = %s kg, q = %s C) je med vodoravnima ploščama z razmikom d = %s cm.\nZ drsnikom nastavi napetost, da kapljica lebdi, in jo preveri. Čas je upočasnjen %d×." % [F.sci(m), F.sci(q, 3), F.num(d * 100.0, 1), roundi(SLOW)]
			hint_text = "Kapljica lebdi, ko sta sili v ravnovesju:  q·U/d = m·g  →  U = m·g·d / q\nJakost polja: E = U / d,  g = 9,81 m/s²"
		2:
			running = false
			ev_part = false
			u = u2
			y = A_POS * d
			v = 0.0
			task_label.text = "Napetost povečamo na U₂ = %s V in kapljico (q = %s C) zadržimo v točki A. Med točkama A in B je potencialna razlika ΔU = %s V.\nKolikšno delo opravi električna sila, ko se kapljica premakne od A do B? Odgovor v J." % [F.num(u2, 1), F.sci(q, 3), F.num(du, 2)]
			hint_text = "A = q·ΔU"
			answer_panel.ask(P.work(q, du), "J")
		3:
			task_label.text = "Kapljica v točki A miruje. Kolikšno hitrost ima v točki B (m = %s kg)? Točka B je %s mm nad točko A, električna sila na poti opravi delo A = %s J.\nUpor zraka je zanemarljiv, teže pa ne zanemari." % [F.sci(m), F.num(_ab() * 1000.0, 2), F.sci(P.work(q, du), 3)]
			hint_text = "Delo električne sile gre v potencialno in kinetično energijo:  A = m·g·h + ½·m·v²  →  v = √(2(A − m·g·h) / m)"
			answer_panel.ask(P.speed(P.work(q, du) - m * P.G * _ab(), m), "m/s")
		4:
			task_label.text = "Senzor naboja je umerjen! Simulacija kaže, kako kapljica pospeši od A do B …"
			hint_button.visible = false
			answer_panel.visible = false
			demo = true
			running = true
			if not ElektrikaGameProgress.completed[STATION]: # ponovitev ne šteje napak dvakrat
				ElektrikaGameProgress.completed[STATION] = true
				ElektrikaGameProgress.mistakes += mistakes
			get_tree().create_timer(4.5).timeout.connect(_back)

func _on_answered(correct: bool) -> void:
	if not correct:
		mistakes += 1
		return
	if step == 2 and not ev_part:
		ev_part = true
		task_label.text += "\nPravilno, A = %s J. Kapljici manjka N = %d elektronov. Izrazi isto delo še v elektronvoltih." % [F.sci(P.work(q, du), 3), n_electrons]
		hint_text = "1 eV = 1,6·10⁻¹⁹ J  →  A[eV] = A[J] / e = N·ΔU"
		hint_label.visible = false
		answer_panel.ask(P.work_ev(q, du), "eV")
		return
	_enter_step(step + 1)

func _check_voltage() -> void:
	if absf(u - u_float) <= u_float * VOLTAGE_TOL:
		voltage_check.disabled = true # dvojni klik ne sme dvakrat preskočiti koraka
		voltage_slider.value = u_float
		u = u_float # drsnik zaokroži na korak, kapljica pa naj res obmiruje
		_center()
		voltage_feedback.text = "Pravilno! Kapljica lebdi pri U = %s V (E = %s V/m)." % [F.num(u_float, 3), F.num(P.field(u_float, d), 1)]
		get_tree().create_timer(2.0).timeout.connect(_enter_step.bind(2))
	else:
		mistakes += 1
		voltage_feedback.text = "Kapljica ne lebdi: " + ("pada, polje je prešibko." if u < u_float else "dviga se, polje je premočno.")

func _toggle_hint() -> void:
	hint_label.visible = not hint_label.visible
	hint_label.text = hint_text

func _draw_view() -> void:
	var font := ThemeDB.fallback_font
	var c := view.size * 0.5
	var px := _px_per_m()
	var left := c.x - PLATE_W * 0.5
	var top := c.y - GAP_PX * 0.5
	var bottom := c.y + GAP_PX * 0.5
	# silnice od pozitivne (spodnje) proti negativni (zgornji) plošči; svetlost ∝ U
	if u > 0.0:
		var col := COLOR_FIELD
		col.a = 0.15 + 0.6 * clampf(u / u2, 0.0, 1.0)
		for i in 7:
			var x := left + (i + 0.5) * PLATE_W / 7.0
			view.draw_line(Vector2(x, bottom), Vector2(x, top), col, 1.5)
			view.draw_colored_polygon(PackedVector2Array([Vector2(x, c.y - 70), Vector2(x - 6, c.y - 58), Vector2(x + 6, c.y - 58)]), col)
	view.draw_rect(Rect2(left, top - 14, PLATE_W, 14), Color(0.55, 0.6, 0.7))
	view.draw_rect(Rect2(left, bottom, PLATE_W, 14), Color(0.55, 0.6, 0.7))
	view.draw_string(font, Vector2(left - 30, top + 2), "−", HORIZONTAL_ALIGNMENT_LEFT, -1, 30, Color(0.5, 0.7, 1))
	view.draw_string(font, Vector2(left - 30, bottom + 16), "+", HORIZONTAL_ALIGNMENT_LEFT, -1, 30, Color(1, 0.5, 0.5))
	view.draw_string(font, Vector2(left + PLATE_W + 12, c.y + 8), "d = %s cm" % F.num(d * 100.0, 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 18)
	if step >= 2:
		for p in [[A_POS, "A"], [B_POS, "B"]]:
			var py: float = c.y - p[0] * d * px
			view.draw_dashed_line(Vector2(left, py), Vector2(left + PLATE_W, py), Color(1, 1, 1, 0.35), 1.5, 8.0)
			view.draw_string(font, Vector2(left + PLATE_W - 24, py - 6), p[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 20)
	var drop := Vector2(c.x, c.y - y * px)
	# puščici sil; F_g je stalne dolžine, F_e v razmerju do nje
	if step >= 1:
		var fe_len := minf(FORCE_PX * q * u / d / (m * P.G), drop.y - top - DROP_R - 6.0) # ne čez ploščo
		if fe_len > 1.0:
			_arrow(drop, drop + Vector2(0, -DROP_R - fe_len), COLOR_FE, "F_e")
		_arrow(drop, drop + Vector2(0, DROP_R + FORCE_PX), COLOR_FG, "F_g")
	view.draw_circle(drop, DROP_R, Color(0.95, 0.85, 0.4))
	var info := "Čas upočasnjen %d×" % roundi(SLOW)
	if step >= 1:
		info += "\nU = %s V" % F.num(u, 3)
	if v_b >= 0.0:
		info += "\nv_B = %s m/s (simulacija)" % F.num(v_b, 3)
	view.draw_multiline_string(font, Vector2(20, 36), info, HORIZONTAL_ALIGNMENT_LEFT, -1, 20)

func _arrow(from: Vector2, to: Vector2, color: Color, label: String) -> void:
	var dir := (to - from).normalized()
	var side := Vector2(-dir.y, dir.x) * 7.0
	view.draw_line(from, to, color, 3.0)
	view.draw_colored_polygon(PackedVector2Array([to + dir * 4.0, to - dir * 12.0 + side, to - dir * 12.0 - side]), color)
	view.draw_string(ThemeDB.fallback_font, to + Vector2(10, 6), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, color)

func _back() -> void:
	get_tree().change_scene_to_file(HUB_SCENE)
