extends Control

# E5 – električni nihajni krog: uglasi radio (matura pomlad 2024, 2. pola, 4.1–4.8)
# korak 0: L iz pretoka; 1: W in U₀; 2: f in λ; 3: uglasi postajo s ploščino S; 4: odstotek za krajšo λ
const HUB_SCENE := "res://Scenes/elektrika_magnetizem/elektrika_planet.tscn"
const P = preload("res://Scenes/elektrika_magnetizem/lc_circuit/lc_circuit_physics.gd")
const CAP = preload("res://Scenes/elektrika_magnetizem/capacitor/capacitor_physics.gd") # kapaciteta ploščnega kondenzatorja
const F = preload("res://Scenes/krozenje_nihanje/fmt.gd")
const STATION := 2
const DISPLAY_F := 0.5 # Hz, s takšno frekvenco krog niha na zaslonu pri C₀
const WINDOW := 4.0 # s, drseče okno grafa energij
const TUNE_TOL := 0.01 # postaja je ujeta, če se f ujema na ±1 %
const TUNE_HOLD := 1.0 # s, toliko časa mora biti postaja ujeta
const COLOR_WE := Color(0.45, 0.75, 1.0)
const COLOR_WM := Color(1.0, 0.65, 0.3)
const COLOR_WIRE := Color(0.8, 0.6, 0.35)
const COLOR_AXIS := Color(1, 1, 1, 0.3)

var i_dc: float # tok pri meritvi pretoka
var phi: float
var l: float
var c0: float
var i0: float # največji tok v nihajnem krogu
var f0: float
var slow: float # upočasnitev časa
var d_cap: float # razmik plošč v koraku 3
var s0: float # ploščina, ki ustreza C₀
var f_station: float
var shorten: float # delež, za katerega skrajšamo λ v koraku 4
var c := 0.0 # trenutna kapaciteta
var q := 0.0
var i := 0.0
var disp_time := 0.0
var history: Array[Vector3] = [] # (t na zaslonu, W_e/W, W_m/W)
var tuned_time := 0.0
var tuned := false
var sub_part := false # drugi del koraka 1 oziroma 2
var step := 0
var mistakes := 0
var hint_text := ""

@onready var view: Control = $View
@onready var task_label: Label = $Panel/VBox/Task
@onready var area_box: VBoxContainer = $Panel/VBox/Area
@onready var area_slider: HSlider = $Panel/VBox/Area/Slider
@onready var area_value: Label = $Panel/VBox/Area/Value
@onready var tune_feedback: Label = $Panel/VBox/TuneFeedback
@onready var answer_panel = $Panel/VBox/AnswerPanel
@onready var hint_button: Button = $Panel/VBox/HintButton
@onready var hint_label: Label = $Panel/VBox/Hint
@onready var back_button: Button = $BackButton

func _ready() -> void:
	i_dc = snappedf(randf_range(0.1, 0.5), 0.05)
	l = snappedf(randf_range(100.0, 500.0), 10.0) * 1e-6
	phi = l * i_dc
	c0 = snappedf(randf_range(0.5, 2.0), 0.1) * 1e-9
	i0 = snappedf(randf_range(20.0, 80.0), 5.0) * 1e-3
	f0 = P.frequency(l, c0)
	slow = f0 / DISPLAY_F
	d_cap = snappedf(randf_range(0.05, 0.2), 0.01) * 1e-3
	s0 = c0 * d_cap / CAP.EPS0
	f_station = snappedf(f0 * randf_range(1.2, 1.8), 1000.0)
	shorten = [0.1, 0.15, 0.2, 0.25, 0.3].pick_random()
	area_slider.min_value = snappedf(s0 * 0.1 * 1e4, 0.01)
	area_slider.max_value = snappedf(s0 * 1e4, 0.01)
	area_slider.value = area_slider.max_value
	view.draw.connect(_draw_view)
	area_slider.value_changed.connect(_set_area)
	hint_button.pressed.connect(_toggle_hint)
	back_button.pressed.connect(_back)
	answer_panel.answered.connect(_on_answered)
	c = c0
	q = i0 * sqrt(l * c0) # kondenzator na začetku nabit z vso energijo ½LI₀²
	_enter_step(0)

func _physics_process(delta: float) -> void:
	var s := P.step(q, i, l, c, delta / slow)
	q = s[0]
	i = s[1]
	disp_time += delta
	var w := _we() + _wm()
	history.append(Vector3(disp_time, _we() / w, _wm() / w))
	while history.size() > 0 and history[0].x < disp_time - WINDOW:
		history.pop_front()
	if step == 3 and not tuned:
		_update_tuning(delta)
	view.queue_redraw()

func _we() -> float:
	return P.electric_energy(q, c)

func _wm() -> float:
	return P.magnetic_energy(l, i)

func _set_area(value_cm2: float) -> void:
	c = CAP.capacitance(value_cm2 * 1e-4, d_cap)
	area_value.text = "S = %s cm²    C = %s F    f = %s kHz" % [F.num(value_cm2, 2), F.sci(c, 3), F.num(P.frequency(l, c) / 1000.0, 1)]

func _enter_step(new_step: int) -> void:
	step = new_step
	sub_part = false
	hint_label.visible = false
	area_box.visible = step == 3
	tune_feedback.visible = step == 3
	answer_panel.visible = step in [0, 1, 2, 4]
	match step:
		0:
			task_label.text = "Radio ladje ima nihajni krog s tuljavo in kondenzatorjem. Ko skozi tuljavo teče tok I = %s A, je magnetni pretok skozi njo Φ = %s Wb.\nKolikšna je induktivnost tuljave?" % [F.num(i_dc, 2), F.sci(phi, 3)]
			hint_text = "Φ = L·I  →  L = Φ / I,   1 mH = 10⁻³ H"
			answer_panel.ask(P.inductance(phi, i_dc) * 1000.0, "mH")
		1:
			task_label.text = "Tuljavo (L = %s mH) vežemo s kondenzatorjem C = %s nF. Največji tok v krogu je I₀ = %s mA.\nKolikšna je energija nihanja?" % [F.num(l * 1000.0, 2), F.num(c0 * 1e9, 1), F.num(i0 * 1000.0, 0)]
			hint_text = "Ko je tok največji, je vsa energija v magnetnem polju tuljave:  W = ½·L·I₀²"
			answer_panel.ask(P.energy(l, i0), "J")
		2:
			task_label.text = "Kolikšna je lastna frekvenca nihajnega kroga (L = %s mH, C = %s nF)?\nNa sliki krog niha %s-krat počasneje." % [F.num(l * 1000.0, 2), F.num(c0 * 1e9, 1), F.sci(slow)]
			hint_text = "Thomsonova enačba:  f = 1 / (2π·√(L·C))"
			answer_panel.ask(P.frequency(l, c0) / 1000.0, "kHz")
		3:
			tuned = false
			tuned_time = 0.0
			tune_feedback.text = ""
			_set_area(area_slider.value)
			task_label.text = "Uglasi radio! Baza oddaja na frekvenci f = %s kHz. Kondenzator ima plošči v razmiku d = %s mm, tuljava L = %s mH.\nZ drsnikom spreminjaj ploščino plošč, dokler ne ujameš postaje." % [F.num(f_station / 1000.0, 0), F.num(d_cap * 1000.0, 2), F.num(l * 1000.0, 2)]
			hint_text = "C = ε₀·S / d   in   f = 1 / (2π·√(L·C))\n→  C = 1 / (L·(2π·f)²),   S = C·d / ε₀,   ε₀ = 8,85·10⁻¹² F/m"
		4:
			task_label.text = "Postaja je ujeta! Za koliko odstotkov moramo zmanjšati ploščino plošč, da se valovna dolžina, na katero je uglašen radio, skrajša za %d %%?" % roundi(shorten * 100.0)
			hint_text = "λ = c / f = 2π·c·√(L·C)  in  C ∝ S   →   λ ∝ √S\nλ' = (1 − p)·λ   →   S' = (1 − p)²·S"
			answer_panel.ask(P.area_reduction(shorten) * 100.0, "%")
		5:
			task_label.text = "Radio deluje in baza nas sliši! Vračam te na planet …"
			hint_button.visible = false
			answer_panel.visible = false
			if not ElektrikaGameProgress.completed[STATION]: # ponovitev ne šteje napak dvakrat
				ElektrikaGameProgress.completed[STATION] = true
				ElektrikaGameProgress.mistakes += mistakes
			get_tree().create_timer(2.5).timeout.connect(_back)

func _on_answered(correct: bool) -> void:
	if not correct:
		mistakes += 1
		return
	if step == 1 and not sub_part:
		sub_part = true
		task_label.text += "\nPravilno, W = %s J. Kolikšna je amplituda napetosti na kondenzatorju?" % F.sci(P.energy(l, i0), 3)
		hint_text = "Ko je naboj največji, je vsa energija v kondenzatorju:  ½·C·U₀² = ½·L·I₀²  →  U₀ = I₀·√(L / C)"
		hint_label.visible = false
		answer_panel.ask(P.voltage_amplitude(i0, l, c0), "V")
		return
	if step == 2 and not sub_part:
		sub_part = true
		task_label.text += "\nPravilno, f = %s kHz. Kolikšna je valovna dolžina valovanja, ki ga krog oddaja?" % F.num(f0 / 1000.0, 1)
		hint_text = "λ = c / f,   c = 3,00·10⁸ m/s"
		hint_label.visible = false
		answer_panel.ask(P.wavelength(f0), "m")
		return
	_enter_step(step + 1)

func _update_tuning(delta: float) -> void:
	if absf(P.frequency(l, c) - f_station) <= f_station * TUNE_TOL:
		tuned_time += delta
		tune_feedback.text = "Signal je vse jasnejši …"
		if tuned_time >= TUNE_HOLD:
			tuned = true
			area_slider.editable = false
			tune_feedback.text = "Postaja ujeta pri S = %s cm²!" % F.num(area_slider.value, 2)
			get_tree().create_timer(1.5).timeout.connect(_enter_step.bind(4))
	else:
		tuned_time = 0.0
		tune_feedback.text = ""

func _toggle_hint() -> void:
	hint_label.visible = not hint_label.visible
	hint_label.text = hint_text

# 1 pri ujeti postaji, proti 0, ko se frekvenci razhajata
func _signal_quality() -> float:
	var rel := (P.frequency(l, c) - f_station) / (f_station * TUNE_TOL) # že pri 1,5 % razlike prevladuje šum
	return exp(-rel * rel)

func _draw_view() -> void:
	var font := ThemeDB.fallback_font
	var w := view.size.x
	var total := _we() + _wm()
	var we_frac := _we() / total
	var wm_frac := _wm() / total
	# vezje: kondenzator levo, tuljava desno
	var x0 := 120.0
	var x1 := w - 120.0
	var y0 := 70.0
	var y1 := 260.0
	var ym := (y0 + y1) * 0.5
	view.draw_line(Vector2(x0, y0), Vector2(x1, y0), COLOR_WIRE, 3.0)
	view.draw_line(Vector2(x0, y1), Vector2(x1, y1), COLOR_WIRE, 3.0)
	view.draw_line(Vector2(x0, y0), Vector2(x0, ym - 16), COLOR_WIRE, 3.0)
	view.draw_line(Vector2(x0, ym + 16), Vector2(x0, y1), COLOR_WIRE, 3.0)
	view.draw_line(Vector2(x1, y0), Vector2(x1, ym - 72), COLOR_WIRE, 3.0)
	view.draw_line(Vector2(x1, ym + 72), Vector2(x1, y1), COLOR_WIRE, 3.0)
	# kondenzator s silnicami; svetlost ∝ W_e, smer po predznaku naboja
	view.draw_line(Vector2(x0 - 45, ym - 16), Vector2(x0 + 45, ym - 16), Color.WHITE, 5.0)
	view.draw_line(Vector2(x0 - 45, ym + 16), Vector2(x0 + 45, ym + 16), Color.WHITE, 5.0)
	var e_col := COLOR_WE
	e_col.a = we_frac
	for k in 5:
		var x := x0 - 36.0 + k * 18.0
		view.draw_line(Vector2(x, ym - 12), Vector2(x, ym + 12), e_col, 2.0)
		var tip := Vector2(x, ym + 12) if q > 0.0 else Vector2(x, ym - 12)
		var back := -6.0 if q > 0.0 else 6.0
		view.draw_colored_polygon(PackedVector2Array([tip, tip + Vector2(-4, back), tip + Vector2(4, back)]), e_col)
	view.draw_string(font, Vector2(x0 - 80, ym - 20), "+" if q > 0.0 else "−", HORIZONTAL_ALIGNMENT_LEFT, -1, 24)
	view.draw_string(font, Vector2(x0 - 80, ym + 32), "−" if q > 0.0 else "+", HORIZONTAL_ALIGNMENT_LEFT, -1, 24)
	view.draw_string(font, Vector2(x0 + 55, ym + 8), "C", HORIZONTAL_ALIGNMENT_LEFT, -1, 22)
	# tuljava z magnetnimi silnicami; svetlost ∝ W_m
	for k in 6:
		view.draw_arc(Vector2(x1, ym - 60 + k * 24), 12.0, -PI * 0.5, PI * 0.5, 12, COLOR_WIRE, 3.0)
	var b_col := COLOR_WM
	b_col.a = wm_frac
	for k in 3:
		var rx := 40.0 + k * 22.0
		var pts := PackedVector2Array()
		for a in 33:
			var ang := a / 32.0 * TAU
			pts.append(Vector2(x1 + cos(ang) * rx, ym + sin(ang) * (80.0 + k * 10.0)))
		view.draw_polyline(pts, b_col, 1.5)
	view.draw_string(font, Vector2(x1 - 110, ym + 8), "L", HORIZONTAL_ALIGNMENT_LEFT, -1, 22)
	# puščica toka na zgornji žici, dolžina ∝ |i|
	var i_max := sqrt(2.0 * total / l)
	var arrow_len := 90.0 * absf(i) / i_max
	if arrow_len > 4.0:
		var mid := Vector2((x0 + x1) * 0.5, y0 - 16)
		var dir := 1.0 if i > 0.0 else -1.0
		var tip := mid + Vector2(dir * arrow_len * 0.5, 0)
		view.draw_line(mid - Vector2(dir * arrow_len * 0.5, 0), tip, Color(1, 1, 0.5), 3.0)
		view.draw_colored_polygon(PackedVector2Array([tip + Vector2(dir * 6, 0), tip + Vector2(-dir * 8, -6), tip + Vector2(-dir * 8, 6)]), Color(1, 1, 0.5))
		view.draw_string(font, mid + Vector2(-6, -10), "I", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(1, 1, 0.5))
	# graf deležev energije W_e/W in W_m/W v drsečem oknu
	var gx := 60.0
	var gw := w - 120.0
	var gy := 310.0
	var gh := 120.0
	view.draw_line(Vector2(gx, gy + gh), Vector2(gx + gw, gy + gh), COLOR_AXIS, 1.5)
	view.draw_line(Vector2(gx, gy), Vector2(gx, gy + gh), COLOR_AXIS, 1.5)
	if history.size() > 1:
		var pe := PackedVector2Array()
		var pm := PackedVector2Array()
		for h in history:
			var px := gx + gw * (1.0 - (disp_time - h.x) / WINDOW)
			pe.append(Vector2(px, gy + gh * (1.0 - h.y)))
			pm.append(Vector2(px, gy + gh * (1.0 - h.z)))
		view.draw_polyline(pe, COLOR_WE, 2.0)
		view.draw_polyline(pm, COLOR_WM, 2.0)
	view.draw_string(font, Vector2(gx + 8, gy - 8), "W_e / W", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, COLOR_WE)
	view.draw_string(font, Vector2(gx + 100, gy - 8), "W_m / W", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, COLOR_WM)
	view.draw_string(font, Vector2(gx + gw - 260, gy + gh + 22), "t (upočasnjeno %s×)" % F.sci(slow), HORIZONTAL_ALIGNMENT_LEFT, -1, 16)
	# zaslon radia: šum, ki se ob ujemanju frekvenc spremeni v čist signal
	if step >= 3:
		var ry := 475.0
		view.draw_rect(Rect2(gx, ry, gw, 80), Color(0.05, 0.12, 0.08))
		var quality := 1.0 if tuned or step > 3 else _signal_quality()
		var wave := PackedVector2Array()
		for k in 121:
			var t := k / 120.0
			var sig := sin(t * TAU * 6.0 + disp_time * 6.0)
			var noise := randf_range(-1.0, 1.0)
			wave.append(Vector2(gx + t * gw, ry + 40 - 32 * (quality * sig + (1.0 - quality) * noise)))
		view.draw_polyline(wave, Color(0.4, 1.0, 0.5), 1.5)
		var label := "Baza: %s kHz    Radio: %s kHz" % [F.num(f_station / 1000.0, 0), F.num(P.frequency(l, c) / 1000.0, 1)]
		view.draw_string(font, Vector2(gx, ry + 104), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 18)

func _back() -> void:
	get_tree().change_scene_to_file(HUB_SCENE)
