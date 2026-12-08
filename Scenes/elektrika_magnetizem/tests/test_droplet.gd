extends SceneTree

# zagon: godot --headless --path . --script res://Scenes/elektrika_magnetizem/tests/test_droplet.gd
const P = preload("res://Scenes/elektrika_magnetizem/droplet/droplet_physics.gd")
const F = preload("res://Scenes/krozenje_nihanje/fmt.gd")
const DT := 1.0 / 60.0 / 100.0 # fizikalni korak v igri pri upočasnitvi 100×

# položaj in hitrost kapljice po času t, začne v mirovanju na sredini
func simulate(q: float, m: float, u: float, d: float, g: float, t: float) -> Array:
	var s := [0.0, 0.0]
	for i in roundi(t / DT):
		s = P.step(s[0], s[1], q, m, u, d, g, DT)
	return s

func _init() -> void:
	var m := 6.0e-17
	var q := 3.2e-18
	var d := 0.01
	# primer iz mature: 20 elektronov, E ≈ 184 V/m
	var u := P.float_voltage(m, q, d, P.G)
	assert(absf(P.field(u, d) - 184.0) < 0.5, "E = %f" % P.field(u, d))
	# pri U = mgd/q kapljica obmiruje
	var s := simulate(q, m, u, d, P.G, 1.0)
	assert(absf(s[0]) < 1e-9 and absf(s[1]) < 1e-9, "kapljica se premika: %s" % [s])
	# prešibko polje → pada, premočno → se dviga
	assert(simulate(q, m, u * 0.9, d, P.G, 0.01)[0] < 0.0)
	assert(simulate(q, m, u * 1.1, d, P.G, 0.01)[0] > 0.0)
	# hitrost iz simulacije (s težo) med A in B se ujema z v = √(2(qΔU − mgh)/m)
	var u2 := 3.0
	var y_a := -0.2 * d
	var y_b := 0.2 * d
	var st := [y_a, 0.0]
	var v_b := 0.0
	while true:
		var nx := P.step(st[0], st[1], q, m, u2, d, P.G, DT)
		if nx[0] >= y_b: # linearna interpolacija hitrosti ob prehodu točke B
			v_b = st[1] + (nx[1] - st[1]) * (y_b - st[0]) / (nx[0] - st[0])
			break
		st = nx
	var du := u2 * (y_b - y_a) / d
	var expected := P.speed(P.work(q, du) - m * P.G * (y_b - y_a), m)
	assert(absf(v_b - expected) / expected < 0.01, "v %f != %f" % [v_b, expected])
	assert(absf(P.work_ev(20.0 * P.E_CHARGE, 1.5) - 30.0) < 1e-9)
	# zapis števil
	assert(F.sci(6.0e-17) == "6,0·10⁻¹⁷", F.sci(6.0e-17))
	assert(F.sci(3.2e-18) == "3,2·10⁻¹⁸")
	assert(F.sci(9.96e-5) == "1,0·10⁻⁴", F.sci(9.96e-5))
	assert(F.sci(184.0, 3) == "184")
	assert(F.num(750.0, 1) == "750", F.num(750.0, 1))
	assert(F.num(0.14 * 100.0, 1) == "14", F.num(0.14 * 100.0, 1))
	assert(F.num(1.9) == "1,9")
	assert(F.num(-2.5, 1) == "−2,5")
	assert(F.sci(-1.602e-19, 3) == "−1,60·10⁻¹⁹", F.sci(-1.602e-19, 3))
	print("test_droplet: OK")
	quit()
