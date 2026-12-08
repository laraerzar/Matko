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

func _ready() -> void:
	unit_label.text = unit
	feedback.text = ""
	check_button.pressed.connect(_check)
	input.text_submitted.connect(func(_t): _check())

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
