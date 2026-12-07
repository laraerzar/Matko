extends RefCounted

# fizika nitnega nihala brez Jolta, da je gibanje ponovljivo: θ'' = −(g/l)·sin θ
const SUBSTEPS := 10 # podkoraki na fizikalni korak, da je tudi kratko nihalo pri velikem g natančno

# en korak polimplicitnega (simplektičnega) Eulerja; vrne [theta, omega]
static func step(theta: float, omega: float, g: float, l: float, dt: float) -> Array:
	var h := dt / SUBSTEPS
	for i in SUBSTEPS:
		omega -= g / l * sin(theta) * h
		theta += omega * h
	return [theta, omega]

# nihajni čas pri majhnih odklonih
static func period(l: float, g: float) -> float:
	return TAU * sqrt(l / g)

# dolžina, pri kateri ima nihalo nihajni čas t
static func length_for_period(t: float, g: float) -> float:
	return g * t * t / (TAU * TAU)

# g iz izmerjenega časa n nihajev pri dolžini l
static func g_from_measurement(l: float, n: int, time: float) -> float:
	var t := time / n
	return TAU * TAU * l / (t * t)
