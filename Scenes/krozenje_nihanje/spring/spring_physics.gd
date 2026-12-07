extends RefCounted

# fizika vodoravnega vzmetnega nihala brez trenja in brez Jolta: m·a = −k·x
const G := 9.81
const SUBSTEPS := 50 # več kot pri nitnem nihalu, da energija pri lahkem telesu in trdi vzmeti niha pod 1 %

# en korak polimplicitnega (simplektičnega) Eulerja; vrne [x, v]
static func step(x: float, v: float, k: float, m: float, dt: float) -> Array:
	var h := dt / SUBSTEPS
	for i in SUBSTEPS:
		v -= k / m * x * h
		x += v * h
	return [x, v]

# koeficient vzmeti iz raztezka navpične vzmeti z utežjo
static func stiffness(m: float, dx: float) -> float:
	return m * G / dx

static func period(m: float, k: float) -> float:
	return TAU * sqrt(m / k)

# masa, pri kateri ima nihalo nihajni čas t
static func mass_for_period(t: float, k: float) -> float:
	return k * t * t / (TAU * TAU)

# amplituda iz največje kinetične energije: W = ½·k·A²
static func amplitude(w: float, k: float) -> float:
	return sqrt(2.0 * w / k)

static func v_max(a: float, k: float, m: float) -> float:
	return a * sqrt(k / m)

# čas od skrajne lege do prvega trenutka, ko je W_k = W_pr
static func equal_energy_time(m: float, k: float) -> float:
	return period(m, k) / 8.0

static func kinetic(m: float, v: float) -> float:
	return 0.5 * m * v * v

static func elastic(k: float, x: float) -> float:
	return 0.5 * k * x * x
