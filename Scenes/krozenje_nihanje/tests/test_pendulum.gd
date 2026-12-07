extends SceneTree

# zagon: godot --headless --path . --script res://Scenes/krozenje_nihanje/tests/test_pendulum.gd
const P = preload("res://Scenes/krozenje_nihanje/pendulum/pendulum_physics.gd")

# perioda iz simulacije: čas med prehodoma skozi ravnovesje v isti smeri
func simulated_period(l: float, g: float, theta0: float) -> float:
	var dt := 1.0 / 60.0
	var theta := theta0
	var omega := 0.0
	var t := 0.0
	var crossings: Array[float] = []
	while crossings.size() < 3 and t < 100.0:
		var s := P.step(theta, omega, g, l, dt)
		# prehod iz + v − (linearna interpolacija časa)
		if theta > 0.0 and s[0] <= 0.0:
			crossings.append(t + dt * theta / (theta - s[0]))
		theta = s[0]
		omega = s[1]
		t += dt
	return (crossings[2] - crossings[0]) / 2.0

func _init() -> void:
	for c in [[1.0, 9.81], [0.2, 25.0], [2.5, 3.0]]:
		var expected := P.period(c[0], c[1])
		var sim := simulated_period(c[0], c[1], deg_to_rad(5.0))
		assert(absf(sim - expected) / expected < 0.005, "perioda %f != %f" % [sim, expected])
	# energija se pri polimplicitnem Eulerju ne razleti: amplituda po 50 s ostane
	var st := [deg_to_rad(30.0), 0.0]
	var max_theta := 0.0
	for i in 3000:
		st = P.step(st[0], st[1], 9.81, 1.0, 1.0 / 60.0)
		if i > 2700:
			max_theta = maxf(max_theta, st[0])
	assert(absf(max_theta - deg_to_rad(30.0)) < deg_to_rad(0.5))
	assert(is_equal_approx(P.length_for_period(2.0, 9.81), 0.99396))
	assert(is_equal_approx(P.period(P.length_for_period(2.45, 6.0), 6.0), 2.45))
	assert(absf(P.g_from_measurement(1.0, 10, 20.06) - 9.81) < 0.01)
	print("test_pendulum: OK")
	quit()
