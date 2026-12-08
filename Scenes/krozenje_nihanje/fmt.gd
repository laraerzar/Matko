extends RefCounted

# slovenski zapis števil za mini igre obeh fizikalnih planetov: decimalna vejica, eksponent z ·10ⁿ
const SUPERSCRIPT := {"0": "⁰", "1": "¹", "2": "²", "3": "³", "4": "⁴", "5": "⁵", "6": "⁶", "7": "⁷", "8": "⁸", "9": "⁹", "-": "⁻"}

# število z največ `decimals` decimalkami
static func num(x: float, decimals := 2) -> String:
	var s := String.num(x, decimals)
	if s.ends_with(".0"): # String.num(750.0, 1) da "750.0"; želimo 750
		s = s.left(-2)
	return s.replace(".", ",").replace("-", "−")

# znanstveni zapis s `sig` veljavnimi mesti, npr. 6,0·10⁻¹⁷; zmerna števila ostanejo navadna
static func sci(x: float, sig := 2) -> String:
	if x == 0.0:
		return "0"
	var e := floori(log(absf(x)) / log(10.0))
	if e >= -2 and e <= 3:
		return num(x, maxi(sig - 1 - e, 0))
	var mant := x / pow(10.0, e)
	if absf(snappedf(mant, pow(10.0, 1 - sig))) >= 10.0: # 9,96 se zaokroži na 10,0
		mant /= 10.0
		e += 1
	var exp_text := ""
	for c in str(e):
		exp_text += SUPERSCRIPT[c]
	return (("%." + str(sig - 1) + "f") % mant).replace(".", ",").replace("-", "−") + "·10" + exp_text
