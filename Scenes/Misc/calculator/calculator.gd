extends VBoxContainer

@export var disable: bool:
	set(value):
		_set_disabled(value, self)

signal result_calculated(value: float)

class TrigFunctions:
	extends RefCounted

	var arcsin_out_of_range := false

	func sin_deg(angle: float) -> float:
		return sin(deg_to_rad(angle))

	func arcsin_deg(value: float) -> float:
		if value < -1.0 or value > 1.0:
			arcsin_out_of_range = true
			return NAN
		return rad_to_deg(asin(value))


var expr_text := ""
var symbol_ids := PackedStringArray()
var symbol_values: Array = []

func _set_disabled(disabled: bool, node: Node) -> void:
	for child in node.get_children():
		if child is Button:
			child.disabled = disabled
		_set_disabled(disabled, child)

func _ready() -> void:
	for button: Button in %Keypad.get_children():
		if button != %ClearButton:
			button.pressed.connect(_append.bind(button.text, button.text))

	%Operators/ExponentButton.pressed.connect(_append.bind("pow(", "pow("))
	%Operators/AddButton.pressed.connect(_append.bind("+", "+"))
	%Operators/MultiplyButton.pressed.connect(_append.bind("×", "*"))
	%Operators/SubtractButton.pressed.connect(_append.bind("\u2212", "-"))
	%Operators/DivideButton.pressed.connect(_append.bind("÷", "/"))
	$ScientificKeys/SqrtButton.pressed.connect(_append.bind("sqrt(", "sqrt("))
	$ScientificKeys/SinButton.pressed.connect(_append.bind("sin(", "sin_deg("))
	$ScientificKeys/ArcsinButton.pressed.connect(_append.bind("arcsin(", "arcsin_deg("))
	$ScientificKeys/CommaButton.pressed.connect(_append.bind(",", ","))
	%ParenKeys/OpenButton.pressed.connect(_append.bind("(", "("))
	%ParenKeys/CloseButton.pressed.connect(_append.bind(")", ")"))

	%ClearButton.pressed.connect(_clear)
	$CalculateButton.pressed.connect(_eval)

func set_target_symbol(label: String) -> void:
	%TargetSymbol.text = label

func add_symbol(id: String, label: String, value: float) -> void:
	symbol_ids.append(id)
	symbol_values.append(value)
	
	var button = Button.new()
	button.text = label
	button.tooltip_text = str(value)
	button.pressed.connect(_append.bind(label, " " + id + " "))
	$Symbols.add_child(button)

func _append(label: String, expr_part: String) -> void:
	%Display.text += label
	expr_text += expr_part
	%Result.text = "?"
	$Feedback.text = ""

func _clear() -> void:
	%Display.text = ""
	expr_text = ""
	%Result.text = "?"
	$Feedback.text = ""

func _eval() -> void:
	var expr = Expression.new()
	if expr.parse(expr_text, symbol_ids) != OK:
		$Feedback.text = "Napaka v izrazu"
		return
	
	var trig := TrigFunctions.new()
	var ans = expr.execute(symbol_values, trig, false)
	if trig.arcsin_out_of_range:
		$Feedback.text = "arcsin zunaj definicijskega območja [-1, 1]"
		return
	if expr.has_execute_failed() or not is_finite(float(ans)):
		$Feedback.text = "Napaka pri izračunu"
		return
	
	$Feedback.text = ""
	var ansf = float(ans)
	%Result.text = "%.3f" % ans
	result_calculated.emit(float(ans))
