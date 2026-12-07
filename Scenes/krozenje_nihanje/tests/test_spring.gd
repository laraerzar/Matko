extends SceneTree

# zagon: godot --headless --path . --script res://Scenes/krozenje_nihanje/tests/test_spring.gd
const P = preload("res://Scenes/krozenje_nihanje/spring/spring_physics.gd")

# perioda iz simulacije; hkrati preveri, da se ½kx² + ½mv² ohranja
func simulated_period(m: float, k: float, a: float) -> float:
	var dt := 1.0 / 60.0
	var x := a
	var v := 0.0
	var t := 0.0
	var e0 := P.elastic(k, a)
	var crossings: Array[float] = []
	while t < 20.0:
		var s := P.step(x, v, k, m, dt)
		# prehod iz + v − (linearna interpolacija časa)
		if x > 0.0 and s[0] <= 0.0:
			crossings.append(t + dt * x / (x - s[0]))
		x = s[0]
		v = s[1]
		t += dt
		var e := P.elastic(k, x) + P.kinetic(m, v)
		assert(absf(e - e0) / e0 < 0.01, "energija %f != %f" % [e, e0])
	return (crossings[-1] - crossings[0]) / (crossings.size() - 1)

func _init() -> void:
	# tudi skrajni primeri iz igre: lahko telo s trdo vzmetjo in težko z mehko
	for c in [[0.1, 25.0], [0.05, 61.0], [1.2, 10.0]]:
		var expected := P.period(c[0], c[1])
		var sim := simulated_period(c[0], c[1], 0.1)
		assert(absf(sim - expected) / expected < 0.01, "perioda %f != %f" % [sim, expected])
	assert(absf(P.period(0.1, 25.0) - 0.397) < 0.001)
	assert(is_equal_approx(P.stiffness(0.2, 0.0981), 20.0))
	assert(is_equal_approx(P.period(P.mass_for_period(0.8, 25.0), 25.0), 0.8))
	assert(absf(P.amplitude(0.15, 25.0) - 0.110) < 0.001)
	assert(is_equal_approx(P.v_max(0.1, 25.0, 0.25), 1.0))
	# po t = T/8 od skrajne lege sta energiji enaki
	var s := P.step(0.1, 0.0, 25.0, 0.1, P.equal_energy_time(0.1, 25.0))
	var w_pr := P.elastic(25.0, s[0])
	assert(absf(P.kinetic(0.1, s[1]) - w_pr) / w_pr < 0.05)
	print("test_spring: OK")
	quit()
