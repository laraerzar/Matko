extends VBoxContainer

# skupni vnos številskega odgovora z enoto in toleranco za vse mini igre
signal answered(correct: bool)

@export var unit: String = ""
@export_range(0.001, 0.2, 0.001) var tolerance: float = 0.02 # relativna, 0.02 = ±2 %

var expected: float = 0.0

@onready var input: LineEdit = $Row/Input
@onready var unit_label: Label = $Row/Unit
@onready var check_button: Button = $Row/Check
@onready var feedback: Label = $Feedback
@onready var calc_toggle: Button = $Row/CalcToggle
@onready var calc_popup: PopupPanel = $CalcPopup
@onready var calculator = $CalcPopup/Calculator # kolegov kalkulator (Scenes/Misc/calculator)

func _ready() -> void:
	unit_label.text = unit
	feedback.text = ""
	check_button.pressed.connect(_check)
	input.text_submitted.connect(func(_t): _check())
	calc_toggle.pressed.connect(_open_calculator)
	calculator.result_calculated.connect(_on_calculated)

# kalkulator se odpre v desnem zgornjem kotu, da ne prekrije vizualizacije na sredini
func _open_calculator() -> void:
	calc_popup.reset_size() # okno se skrči na najmanjšo velikost kalkulatorja
	calc_popup.position = Vector2i(int(get_viewport_rect().size.x) - calc_popup.size.x - 16, 16)
	calc_popup.popup()

# izračunani rezultat prenesem v polje za odgovor; preveri ga še igralec
func _on_calculated(value: float) -> void:
	input.text = format_result(value)
	feedback.text = "Rezultat kalkulatorja je v polju za odgovor."

# 6 veljavnih mest z decimalno vejico, zelo majhna/velika števila z eksponentom (npr. 8,85e-12); parse() ga prebere nazaj
static func format_result(x: float) -> String:
	if x == 0.0:
		return "0"
	var e := floori(log(absf(x)) / log(10.0))
	var s: String
	if e >= -3 and e <= 5:
		s = String.num(x, maxi(5 - e, 0))
	else:
		s = String.num(x / pow(10.0, e), 5).trim_suffix(".0") + "e" + str(e)
	return s.trim_suffix(".0").replace(".", ",") # String.num(2.0, 5) da "2.0"

# nastavi novo nalogo
func ask(new_expected: float, new_unit: String = unit) -> void:
	expected = new_expected
	unit = new_unit
	unit_label.text = unit
	input.text = ""
	feedback.text = ""
	input.grab_focus()

func _check() -> void:
	var value = parse(input.text)
	if value == null:
		feedback.text = "Vpiši število (npr. 2,01 ali 7.5e3)."
		return
	var ok := is_close(value, expected, tolerance)
	feedback.text = "Pravilno!" if ok else "Ni pravilno, poskusi znova."
	answered.emit(ok)

# sprejme decimalno vejico ali piko; vrne null, če vnos ni število
static func parse(text: String) -> Variant:
	var t := text.strip_edges().replace(" ", "").replace(",", ".")
	return t.to_float() if t.is_valid_float() else null

static func is_close(value: float, target: float, tol: float) -> bool:
	# samo relativna toleranca, sicer bi pri majhnih vrednostih (npr. C ~ 10⁻¹¹ F) šlo skozi vse
	if target == 0.0:
		return absf(value) <= 1e-9
	return absf(value - target) <= absf(target) * tol
