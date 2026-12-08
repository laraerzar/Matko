extends SceneTree

# zagon: godot --headless --path . --script res://Scenes/elektrika_magnetizem/tests/test_lc_circuit.gd
const P = preload("res://Scenes/elektrika_magnetizem/lc_circuit/lc_circuit_physics.gd")

func _init() -> void:
	for lc in [[3.0e-4, 1.0e-9], [1.0e-4, 2.0e-9], [5.0e-4, 5.0e-10]]:
		var l: float = lc[0]
		var c: float = lc[1]
		var t_expected := P.period(l, c)
		var dt := t_expected / 600.0 # približno toliko sličic na nihaj v igri
		var q0 := 1.0e-8
		var w0 := P.electric_energy(q0, c)
		var q := q0
		var i := 0.0
		var t := 0.0
		var crossings: Array[float] = []
		var max_dev := 0.0
		while crossings.size() < 11:
			var s := P.step(q, i, l, c, dt)
			# prehod naboja iz + v − (linearna interpolacija časa)
			if q > 0.0 and s[0] <= 0.0:
				crossings.append(t + dt * q / (q - s[0]))
			q = s[0]
			i = s[1]
			t += dt
			var w := P.electric_energy(q, c) + P.magnetic_energy(l, i)
			max_dev = maxf(max_dev, absf(w - w0) / w0)
		var t_sim := (crossings[10] - crossings[0]) / 10.0
		assert(absf(t_sim - t_expected) / t_expected < 0.01, "T %e != %e" % [t_sim, t_expected])
		assert(max_dev < 0.01, "energija se ne ohranja: %f" % max_dev)
	# frekvenca, valovna dolžina, amplituda napetosti
	assert(absf(P.frequency(3.0e-4, 1.0e-9) - 290576.0) < 1.0)
	assert(absf(P.wavelength(1.0e6) - 299.792458) < 1e-6)
	assert(is_equal_approx(P.voltage_amplitude(0.05, 3.0e-4, 1.0e-9), 0.05 * sqrt(3.0e5)))
	assert(is_equal_approx(P.inductance(6.0e-5, 0.2), 3.0e-4))
	# ploščina za dano frekvenco res da to frekvenco
	var s_area := P.area_for_frequency(500000.0, 3.0e-4, 1.0e-4)
	assert(absf(P.frequency(3.0e-4, P.capacitance(s_area, 1.0e-4)) - 500000.0) < 0.01)
	# λ −20 % → S −36 %
	assert(absf(P.area_reduction(0.2) - 0.36) < 1e-12)
	var f1 := P.frequency(3.0e-4, P.capacitance(0.01, 1.0e-4))
	var f2 := P.frequency(3.0e-4, P.capacitance(0.01 * 0.64, 1.0e-4))
	assert(absf(P.wavelength(f2) / P.wavelength(f1) - 0.8) < 1e-9)
	print("test_lc_circuit: OK")
	quit()
