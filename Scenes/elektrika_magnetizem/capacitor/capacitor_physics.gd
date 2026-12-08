extends RefCounted

# fizika ploščnega kondenzatorja in nabitega delca v njem brez Jolta
# x vzdolž plošč (vstop pri x = 0, izhod in zaslon pri x = L), y od sredine navzgor; spodnja plošča je pozitivna
const EPS0 := 8.8541878128e-12 # F/m
const E_CHARGE := 1.602176634e-19 # C
const M_PROTON := 1.67262192e-27 # kg
const M_ELECTRON := 9.1093837e-31 # kg
const STEPS := 400 # korakov na prelet kondenzatorja
const SUBSTEPS := 10

static func capacitance(s: float, d: float) -> float:
	return EPS0 * s / d

static func charge(c: float, u: float) -> float:
	return c * u

static func energy(c: float, u: float) -> float:
	return 0.5 * c * u * u

# odklon na izhodu: y = qUL² / (2mdv₀²)
static func deflection(q: float, m: float, u: float, d: float, l: float, v0: float) -> float:
	return q * u * l * l / (2.0 * m * d * v0 * v0)

static func voltage_for_deflection(y: float, q: float, m: float, d: float, l: float, v0: float) -> float:
	return 2.0 * m * d * v0 * v0 * y / (q * l * l)

# hitrost tik pred ploščo za delec, ki vleti na sredini: |q|U/2 = ½mv² − ½mv₀²
static func speed_at_plate(q: float, m: float, u: float, v0: float) -> float:
	return sqrt(v0 * v0 + absf(q) * u / m)

# tir delca s polimplicitnim Eulerjem do izhoda ali do plošče
# računamo v float (double); Vector2 je float32, zato je le za shranjen tir
# vrne [tir (PackedVector2Array v m), končna hitrost (Vector2), zadel ploščo (bool)]
static func fly(q: float, m: float, u: float, d: float, l: float, v0: float) -> Array:
	var a := q * u / (m * d)
	var h := l / v0 / STEPS / SUBSTEPS
	var x := 0.0
	var y := 0.0
	var vy := 0.0
	var path := PackedVector2Array([Vector2.ZERO])
	for i in STEPS * 2: # z rezervo, čeprav prelet traja STEPS korakov
		for j in SUBSTEPS:
			var px := x
			var py := y
			var pvy := vy
			vy += a * h
			x += v0 * h
			y += vy * h
			# prehod meje: linearna interpolacija do izhoda ali plošče
			var t := 2.0
			if x >= l:
				t = (l - px) / (x - px)
			if absf(y) >= d * 0.5:
				t = minf(t, (d * 0.5 - absf(py)) / (absf(y) - absf(py)))
			if t <= 1.0:
				var ex := lerpf(px, x, t)
				var ey := lerpf(py, y, t)
				path.append(Vector2(ex, ey))
				return [path, Vector2(v0, lerpf(pvy, vy, t)), ex < l - 1e-12]
		path.append(Vector2(x, y))
	return [path, Vector2(v0, vy), false]
