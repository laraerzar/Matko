extends RefCounted

# fizika električnega nihajnega kroga brez Jolta: q'' = −q / (LC), tok i = dq/dt
const EPS0 := 8.8541878128e-12 # F/m
const C_LIGHT := 299792458.0 # m/s
const SUBSTEPS := 20

# en korak polimplicitnega (simplektičnega) Eulerja; vrne [q, i]
static func step(q: float, i: float, l: float, c: float, dt: float) -> Array:
	var h := dt / SUBSTEPS
	for k in SUBSTEPS:
		i -= q / (l * c) * h
		q += i * h
	return [q, i]

# induktivnost iz magnetnega pretoka skozi tuljavo pri toku i
static func inductance(phi: float, i: float) -> float:
	return phi / i

static func energy(l: float, i0: float) -> float:
	return 0.5 * l * i0 * i0

# energija električnega polja v kondenzatorju in magnetnega v tuljavi
static func electric_energy(q: float, c: float) -> float:
	return q * q / (2.0 * c)

static func magnetic_energy(l: float, i: float) -> float:
	return 0.5 * l * i * i

# ½CU₀² = ½LI₀²
static func voltage_amplitude(i0: float, l: float, c: float) -> float:
	return i0 * sqrt(l / c)

# Thomsonova enačba
static func frequency(l: float, c: float) -> float:
	return 1.0 / (TAU * sqrt(l * c))

static func period(l: float, c: float) -> float:
	return TAU * sqrt(l * c)

static func wavelength(f: float) -> float:
	return C_LIGHT / f

static func capacitance(s: float, d: float) -> float:
	return EPS0 * s / d

# ploščina plošč, pri kateri krog niha s frekvenco f
static func area_for_frequency(f: float, l: float, d: float) -> float:
	var c := 1.0 / (l * pow(TAU * f, 2.0))
	return c * d / EPS0

# λ ∝ √C ∝ √S: za koliko (delež) zmanjšati S, da se λ skrajša za delež p
static func area_reduction(p: float) -> float:
	return 1.0 - pow(1.0 - p, 2.0)
