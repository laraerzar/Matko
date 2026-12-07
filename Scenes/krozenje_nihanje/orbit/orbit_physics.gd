extends RefCounted

# fizika kroženja satelita v SI enotah brez Jolta: F = G·M·m/r², masa satelita se pokrajša
# namesto Vector2 uporabljamo float, ker je Vector2 samo 32-biten
const C := 299792458.0 # m/s
const MAX_STEP := 2.0 # s, najdaljši podkorak

# en korak polimplicitnega (simplektičnega) Eulerja; vrne [x, y, vx, vy]
static func step(x: float, y: float, vx: float, vy: float, gm: float, dt: float) -> Array:
	var n := maxi(1, ceili(dt / MAX_STEP))
	var h := dt / n
	for i in n:
		var r2 := x * x + y * y
		var f := gm / (r2 * sqrt(r2))
		vx -= f * x * h
		vy -= f * y * h
		x += vx * h
		y += vy * h
	return [x, y, vx, vy]

static func circular_speed(gm: float, r: float) -> float:
	return sqrt(gm / r)

static func orbital_period(r: float, v: float) -> float:
	return TAU * r / v

# polmer tirnice z obhodnim časom t: GM/r² = ω²·r
static func stationary_radius(gm: float, t: float) -> float:
	return pow(gm * t * t / (TAU * TAU), 1.0 / 3.0)

# čas, ki ga signal potrebuje od satelita do površja pod njim
static func signal_time(r: float, planet_radius: float) -> float:
	return (r - planet_radius) / C
