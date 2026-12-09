extends Control

# E2 – delec v kondenzatorju (matura jesen 2023, 2. pola, 4.1–4.6)
# korak 0: kapaciteta C; 1: naboj Q in energija W; 2: napetost, da delec zadene režo; 3: hitrost ob udarcu v ploščo
const HUB_SCENE := "res://Scenes/elektrika_magnetizem/elektrika_planet.tscn"
const P = preload("res://Scenes/elektrika_magnetizem/capacitor/capacitor_physics.gd")
const F = preload("res://Scenes/krozenje_nihanje/fmt.gd")
const STATION := 1
const PLATE_PX := 460.0 # dolžina plošč na zaslonu
const GAP_PX := 260.0 # razmik plošč na zaslonu; prečna smer je zato povečana
const FLIGHT_TIME := 1.5 # s, prikaz preleta (pravi prelet traja ~10⁻⁷ s)
const SLIT_TOL := 0.02 # reža: ±2 % ciljnega odklona
const COLOR_PATH := Color(1.0, 0.85, 0.35)
const COLOR_FIELD := Color(0.55, 0.8, 1.0)

var s_area: float # ploščina plošč (m²), plošči sta kvadratni s stranico L
var l: float # dolžina plošč (m)
var d: float
var u0: float # napetost v korakih 0 in 1
var c: float
var is_proton: bool
var q: float
var m: float
var v0: float
var y_target: float # lega reže na zaslonu (m)
var u_target: float
var u_hit: float # napetost v koraku 3, pri kateri delec zadene ploščo
var u := 0.0 # trenutna napetost
var path := PackedVector2Array()
var hit_plate := false # zadnji izstreljeni delec je zadel ploščo
var flight := -1.0 # čas prikaza preleta; −1 = ni delca
var w_part := false # v koraku 1 sprašujemo še po energiji
var step := 0
var mistakes := 0
var hint_text := ""

@onready var view: Control = $View
@onready var task_label: Label = $Panel/VBox/Task
@onready var voltage_box: VBoxContainer = $Panel/VBox/Voltage
@onready var voltage_slider: HSlider = $Panel/VBox/Voltage/Slider
@onready var voltage_value: Label = $Panel/VBox/Voltage/Value
@onready var fire_button: Button = $Panel/VBox/Voltage/Fire
@onready var fire_feedback: Label = $Panel/VBox/FireFeedback
@onready var answer_panel = $Panel/VBox/AnswerPanel
@onready var hint_button: Button = $Panel/VBox/HintButton
@onready var hint_label: Label = $Panel/VBox/Hint
@onready var back_button: Button = $BackButton

func _ready() -> void:
	l = snappedf(randf_range(10.0, 15.0), 0.5) * 0.01
	s_area = l * l
	d = snappedf(randf_range(1.0, 2.0), 0.1) * 0.01
	u0 = snappedf(randf_range(100.0, 900.0), 50.0)
	c = P.capacitance(s_area, d)
	is_proton = randf() < 0.5
	q = P.E_CHARGE if is_proton else -P.E_CHARGE
	m = P.M_PROTON if is_proton else P.M_ELECTRON
	v0 = (snappedf(randf_range(0.8, 1.5), 0.1) * 1e6) if is_proton else (snappedf(randf_range(1.5, 3.0), 0.1) * 1e7)
	# proton se odkloni navzgor, elektron navzdol; reža je med 0,3 d in 0,4 d od sredine
	y_target = signf(q) * snappedf(randf_range(0.3, 0.4) * d * 1000.0, 0.1) / 1000.0
	u_target = P.voltage_for_deflection(y_target, q, m, d, l, v0)
	u_hit = snappedf(u_target * 2.0, 1.0) # dvakratni odklon je več kot d/2, zato delec zadene ploščo
	voltage_slider.max_value = snappedf(u_target * randf_range(2.0, 2.6), 1.0)
	voltage_slider.value = 0.0
	view.draw.connect(_draw_view)
	voltage_slider.value_changed.connect(_set_voltage)
	fire_button.pressed.connect(_fire)
	hint_button.pressed.connect(_toggle_hint)
	back_button.pressed.connect(_back)
	answer_panel.answered.connect(_on_answered)
	_enter_step(0)

func _process(delta: float) -> void:
	if flight >= 0.0 and flight < FLIGHT_TIME:
		flight = minf(flight + delta, FLIGHT_TIME)
		if flight >= FLIGHT_TIME and step == 2:
			_judge_shot()
	view.queue_redraw()

func _set_voltage(value: float) -> void:
	u = value
	voltage_value.text = "U = %s V" % F.num(u, 1)

func _particle_name() -> String:
	return "proton" if is_proton else "elektron"

func _enter_step(new_step: int) -> void:
	step = new_step
	hint_label.visible = false
	voltage_box.visible = step == 2
	fire_feedback.visible = step == 2
	answer_panel.visible = step in [0, 1, 3]
	match step:
		0:
			u = 0.0
			task_label.text = "Usmerjevalnik curka delcev je ploščni kondenzator s kvadratnima ploščama s stranico %s cm (S = %s cm²) v razmiku d = %s cm.\nKolikšna je njegova kapaciteta?" % [F.num(l * 100.0, 1), F.num(s_area * 1e4, 2), F.num(d * 100.0, 1)]
			hint_text = "C = ε₀·S / d,   ε₀ = 8,85·10⁻¹² F/m\nPretvori v SI: 1 cm² = 10⁻⁴ m², 1 cm = 10⁻² m"
			answer_panel.ask(c, "F")
		1:
			u = u0
			w_part = false
			task_label.text = "Kondenzator (C = %s F) priključimo na napetost U = %s V.\nKolikšen naboj je na vsaki plošči?" % [F.sci(c, 3), F.num(u0, 0)]
			hint_text = "Q = C·U"
			answer_panel.ask(P.charge(c, u0), "C")
		2:
			u = voltage_slider.value
			_set_voltage(u)
			flight = -1.0
			fire_button.disabled = false
			fire_feedback.text = ""
			task_label.text = "Skozi sredino kondenzatorja (d = %s cm) vleti %s (m = %s kg, q = %s C) vzporedno s ploščama s hitrostjo v₀ = %s m/s.\nNastavi napetost, da na izhodu (x = L = %s cm) zadene režo na zaslonu %s mm %s sredino, in ga izstreli." % [F.num(d * 100.0, 1), _particle_name(), F.sci(m, 3), F.sci(q, 3), F.sci(v0), F.num(l * 100.0, 1), F.num(absf(y_target) * 1000.0, 1), "nad" if y_target > 0.0 else "pod"]
			hint_text = "Prečni pospešek a = qU/(md), čas preleta t = L/v₀\ny = ½·a·t² = q·U·L² / (2·m·d·v₀²)  →  U = 2·m·d·v₀²·y / (q·L²)"
		3:
			u = u_hit
			_launch()
			task_label.text = "Napetost povečamo na U = %s V, zato %s zadene ploščo.\nKolikšna je njegova hitrost tik pred udarcem (m = %s kg, q = %s C, v₀ = %s m/s)?" % [F.num(u_hit, 0), _particle_name(), F.sci(m, 3), F.sci(q, 3), F.sci(v0)]
			hint_text = "Od sredine do plošče preleti potencialno razliko U/2:\n|q|·U/2 = ½·m·v² − ½·m·v₀²  →  v = √(v₀² + |q|·U / m)"
			answer_panel.ask(P.speed_at_plate(q, m, u_hit, v0), "m/s")
		4:
			task_label.text = "Usmerjevalnik curka je umerjen! Vračam te na planet …"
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
	if step == 1 and not w_part:
		w_part = true
		task_label.text += "\nPravilno, Q = %s C. Koliko energije je shranjene v kondenzatorju?" % F.sci(P.charge(c, u0), 3)
		hint_text = "W = ½·C·U² = ½·Q·U"
		hint_label.visible = false
		answer_panel.ask(P.energy(c, u0), "J")
		return
	_enter_step(step + 1)

func _launch() -> void:
	var r := P.fly(q, m, u, d, l, v0)
	path = r[0]
	hit_plate = r[2]
	flight = 0.0

func _fire() -> void:
	fire_button.disabled = true # med preletom ne streljamo znova
	fire_feedback.text = ""
	_launch()

func _judge_shot() -> void:
	var end := path[path.size() - 1]
	if not hit_plate and absf(end.y - y_target) <= absf(y_target) * SLIT_TOL:
		fire_feedback.text = "Zadetek! Delec je šel skozi režo pri U = %s V." % F.num(u, 1)
		get_tree().create_timer(2.0).timeout.connect(_enter_step.bind(3))
		return
	mistakes += 1
	fire_button.disabled = false
	if hit_plate:
		fire_feedback.text = "Delec je zadel ploščo, polje je premočno."
	else:
		fire_feedback.text = "Delec je zgrešil režo: zaslon je zadel %s mm %s sredino." % [F.num(absf(end.y) * 1000.0, 2), "nad" if end.y > 0.0 else "pod"]

func _toggle_hint() -> void:
	hint_label.visible = not hint_label.visible
	hint_label.text = hint_text

# pretvorba iz metrov v točko na zaslonu; prečna smer je povečana
func _to_px(p: Vector2, origin: Vector2) -> Vector2:
	return origin + Vector2(p.x * PLATE_PX / l, -p.y * GAP_PX / d)

func _draw_view() -> void:
	var font := ThemeDB.fallback_font
	var origin := Vector2((view.size.x - PLATE_PX) * 0.5, view.size.y * 0.5) # vstop na sredini
	var top := origin.y - GAP_PX * 0.5
	var bottom := origin.y + GAP_PX * 0.5
	var right := origin.x + PLATE_PX
	# silnice od pozitivne (spodnje) proti negativni (zgornji) plošči
	if u > 0.0:
		var col := COLOR_FIELD
		col.a = 0.12 + 0.5 * clampf(u / voltage_slider.max_value, 0.0, 1.0)
		for i in 9:
			var x := origin.x + (i + 0.5) * PLATE_PX / 9.0
			view.draw_line(Vector2(x, bottom), Vector2(x, top), col, 1.5)
			view.draw_colored_polygon(PackedVector2Array([Vector2(x, origin.y - 60), Vector2(x - 6, origin.y - 48), Vector2(x + 6, origin.y - 48)]), col)
	view.draw_rect(Rect2(origin.x, top - 12, PLATE_PX, 12), Color(0.55, 0.6, 0.7))
	view.draw_rect(Rect2(origin.x, bottom, PLATE_PX, 12), Color(0.55, 0.6, 0.7))
	view.draw_string(font, Vector2(origin.x - 34, top + 4), "−", HORIZONTAL_ALIGNMENT_LEFT, -1, 30, Color(0.5, 0.7, 1))
	view.draw_string(font, Vector2(origin.x - 34, bottom + 14), "+", HORIZONTAL_ALIGNMENT_LEFT, -1, 30, Color(1, 0.5, 0.5))
	# izvir curka
	view.draw_rect(Rect2(origin.x - 70, origin.y - 10, 50, 20), Color(0.4, 0.42, 0.5))
	# zaslon z režo pri x = L
	if step >= 2:
		var slit := _to_px(Vector2(l, y_target), origin).y
		var half := maxf(absf(y_target) * SLIT_TOL * GAP_PX / d, 4.0)
		var screen_col := Color(0.75, 0.75, 0.8)
		view.draw_line(Vector2(right + 4, top - 40), Vector2(right + 4, slit - half), screen_col, 6.0)
		view.draw_line(Vector2(right + 4, slit + half), Vector2(right + 4, bottom + 40), screen_col, 6.0)
		view.draw_string(font, Vector2(right + 14, slit + 6), "reža", HORIZONTAL_ALIGNMENT_LEFT, -1, 18)
	# tir delca, ki se izrisuje sproti
	if flight >= 0.0 and path.size() > 1:
		var n := clampi(roundi(flight / FLIGHT_TIME * (path.size() - 1)), 1, path.size() - 1)
		var pts := PackedVector2Array()
		for i in n + 1:
			pts.append(_to_px(path[i], origin))
		view.draw_polyline(pts, COLOR_PATH, 2.5)
		view.draw_circle(pts[pts.size() - 1], 7.0, Color(1, 0.4, 0.4) if is_proton else Color(0.4, 0.7, 1))
	elif step >= 2:
		view.draw_circle(origin, 7.0, Color(1, 0.4, 0.4) if is_proton else Color(0.4, 0.7, 1))
	var info := "U = %s V\nPrečna smer povečana %d×" % [F.num(u, 1), roundi(GAP_PX / d / (PLATE_PX / l))]
	view.draw_multiline_string(font, Vector2(20, 36), info, HORIZONTAL_ALIGNMENT_LEFT, -1, 20)

func _back() -> void:
	get_tree().change_scene_to_file(HUB_SCENE)
