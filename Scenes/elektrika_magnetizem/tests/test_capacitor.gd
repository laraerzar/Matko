extends SceneTree

# zagon: godot --headless --path . --script res://Scenes/elektrika_magnetizem/tests/test_capacitor.gd
const P = preload("res://Scenes/elektrika_magnetizem/capacitor/capacitor_physics.gd")

func _init() -> void:
	# C, Q, W za znane vrednosti: S = 100 cm², d = 1 mm, U = 100 V
	var c := P.capacitance(0.01, 0.001)
	assert(absf(c - 8.854e-11) < 1e-14, "C = %e" % c)
	assert(absf(P.charge(c, 100.0) - 8.854e-9) < 1e-12)
	assert(absf(P.energy(c, 100.0) - 4.427e-7) < 1e-10)
	# simuliran odklon na izhodu se ujema s formulo (±1 %) za proton in elektron
	var d := 0.015
	var l := 0.12
	for p in [[P.E_CHARGE, P.M_PROTON, 1.0e6, 100.0], [-P.E_CHARGE, P.M_ELECTRON, 2.0e7, 20.0]]:
		var r := P.fly(p[0], p[1], p[3], d, l, p[2])
		var path: PackedVector2Array = r[0]
		var y_exit := path[path.size() - 1].y
		var expected := P.deflection(p[0], p[1], p[3], d, l, p[2])
		assert(not r[2], "delec ne sme zadeti plošče")
		assert(absf(path[path.size() - 1].x - l) < 1e-6) # tir je shranjen v float32
		assert(absf(y_exit - expected) / absf(expected) < 0.01, "y %e != %e" % [y_exit, expected])
		assert(is_equal_approx(P.voltage_for_deflection(expected, p[0], p[1], d, l, p[2]), p[3]))
	# premočno polje: proton zadene ploščo, hitrost ob udarcu po energijskem zakonu (±1 %)
	var u := 400.0
	var r2 := P.fly(P.E_CHARGE, P.M_PROTON, u, d, l, 1.0e6)
	assert(r2[2], "proton bi moral zadeti ploščo")
	var v_end: Vector2 = r2[1]
	var v_expected := P.speed_at_plate(P.E_CHARGE, P.M_PROTON, u, 1.0e6)
	assert(absf(v_end.length() - v_expected) / v_expected < 0.01, "v %e != %e" % [v_end.length(), v_expected])
	print("test_capacitor: OK")
	quit()
