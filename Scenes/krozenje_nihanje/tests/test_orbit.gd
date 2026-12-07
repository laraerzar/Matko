extends SceneTree

# zagon: godot --headless --path . --script res://Scenes/krozenje_nihanje/tests/test_orbit.gd
const P = preload("res://Scenes/krozenje_nihanje/orbit/orbit_physics.gd")
const GM := 3.986e14
const R := 6.371e6

# en obhod po krožni tirnici; preveri stalen polmer in vrne simulirani obhodni čas
func simulated_period(r: float, dt: float) -> float:
	var s := [r, 0.0, 0.0, P.circular_speed(GM, r)]
	var t := 0.0
	var swept := 0.0
	while swept < TAU:
		var angle := atan2(s[1], s[0])
		s = P.step(s[0], s[1], s[2], s[3], GM, dt)
		t += dt
		var delta := wrapf(atan2(s[1], s[0]) - angle, -PI, PI)
		swept += delta
		var radius := sqrt(s[0] * s[0] + s[1] * s[1])
		assert(absf(radius - r) / r < 0.01, "polmer %f != %f" % [radius, r])
		if swept >= TAU:
			t -= dt * (swept - TAU) / delta
	return t

# ali satelit z dano hitrostjo v enem dnevu zadene planet
func hits_planet(r: float, v: float) -> bool:
	var s := [r, 0.0, 0.0, v]
	for i in 8640:
		s = P.step(s[0], s[1], s[2], s[3], GM, 10.0)
		if sqrt(s[0] * s[0] + s[1] * s[1]) <= R:
			return true
	return false

func _init() -> void:
	# časovna koraka sta enaka kot v igri: nizka in geostacionarna tirnica
	for c in [[7.0e6, 10.0], [9.0e6, 10.0], [P.stationary_radius(GM, 86164.0), 86164.0 / 480.0]]:
		var expected := P.orbital_period(c[0], P.circular_speed(GM, c[0]))
		var sim := simulated_period(c[0], c[1])
		assert(absf(sim - expected) / expected < 0.01, "obhodni čas %f != %f" % [sim, expected])
	assert(absf(P.circular_speed(GM, 7.0e6) - 7546.0) < 1.0)
	assert(absf(P.stationary_radius(GM, 86164.0) - 4.2164e7) < 1.0e4)
	assert(absf(P.signal_time(4.2164e7, R) - 0.119) < 0.001)
	assert(hits_planet(7.0e6, 0.9 * P.circular_speed(GM, 7.0e6)), "prepočasen satelit mora pasti")
	assert(not hits_planet(7.0e6, P.circular_speed(GM, 7.0e6)))
	print("test_orbit: OK")
	quit()
