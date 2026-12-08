extends VBoxContainer

var last_result: float

func _ready() -> void:
	$Calculator.set_target_symbol("x")
	$Calculator.add_symbol("n1", "n₁", 1.0)
	$Calculator.add_symbol("n2", "n₂", 1.33)
	$Calculator.result_calculated.connect(_on_result_calculated)

func _on_result_calculated(value: float) -> void:
	last_result = value
	$ReceivedResult.text = "Test scene received: %.2f" % value
