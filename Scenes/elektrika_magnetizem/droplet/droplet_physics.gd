extends RefCounted

# fizika oljne kapljice med vodoravnima ploščama brez Jolta; os y kaže navzgor
# kapljica je pozitivno nabita (izgubila je elektrone), spodnja plošča je pozitivna
const E_CHARGE := 1.602176634e-19 # C, osnovni naboj
const G := 9.81 # m/s²
const SUBSTEPS := 10

# en korak polimplicitnega (simplektičnega) Eulerja: a = qU/(md) − g; vrne [y, v]
static func step(y: float, v: float, q: float, m: float, u: float, d: float, g: float, dt: float) -> Array:
	var h := dt / SUBSTEPS
	var a := q * u / (m * d) - g
	for i in SUBSTEPS:
		v += a * h
		y += v * h
	return [y, v]

# rezultanta električne in teže (pozitivna navzgor)
static func net_force(q: float, m: float, u: float, d: float, g: float) -> float:
	return q * u / d - m * g

static func electron_count(q: float) -> int:
	return roundi(q / E_CHARGE)

# napetost, pri kateri kapljica lebdi: qU/d = mg
static func float_voltage(m: float, q: float, d: float, g: float) -> float:
	return m * g * d / q

static func field(u: float, d: float) -> float:
	return u / d

# delo električne sile med točkama s potencialno razliko du, v J in eV
static func work(q: float, du: float) -> float:
	return q * du

static func work_ev(q: float, du: float) -> float:
	return q / E_CHARGE * du

# hitrost iz mirovanja, če vse delo preide v kinetično energijo
static func speed(a_work: float, m: float) -> float:
	return sqrt(2.0 * a_work / m)
