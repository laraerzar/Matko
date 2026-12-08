extends Control

@onready var content: GridContainer = $ScrollContainer/MarginContainer/HBoxContainer

var n1 := 1.5
var n2 := 1.0
var alpha := 10.0

@onready var view = $ScrollContainer/MarginContainer/HBoxContainer/VBoxContainer/SimulationView
@onready var slider = $ScrollContainer/MarginContainer/HBoxContainer/VBoxContainer/HBoxContainer/AngleSlider
@onready var slider_value_label = $ScrollContainer/MarginContainer/HBoxContainer/VBoxContainer/HBoxContainer/SliderValue
@onready var prompt_label = $ScrollContainer/MarginContainer/HBoxContainer/VBoxContainer/PromptLabel
@onready var calculator = $ScrollContainer/MarginContainer/HBoxContainer/Calculator


func _ready() -> void:
	get_window().size_changed.connect(_update_columns)
	_update_columns()
	
	slider.value = alpha
	
	# generate the prompt
	n1 = 1.0 + randf()
	n2 = 1.0
	var prompt = "S pomočjo drsnika Matku pomagaj laser obrniti tako, da se bo na gladini tekočine zgodil popoln odboj. Lomni količnik spodnje tekočine n₁ je %.2f, količnik zgornje tekočine n₂ je %.2f. Nato s kalkulatorjem izračunaj še točno pri katerem vpadnem kotu alfa se to zgodi." % [n1, n2]
	prompt_label.text = prompt
	
	# import variables into calculator
	calculator.set_target_symbol("α")
	calculator.add_symbol("n1", "n₁", n1)
	calculator.add_symbol("n2", "n₂", n2)
	
	_update_state()


func _update_columns() -> void:
	content.columns = 2 if get_window().size.x >= 1000 else 1

func _update_state() -> void:
	view.set_state(n1, n2, alpha)
	slider_value_label.text = "%.1f °" % alpha

func _on_angle_slider_value_changed(value: float) -> void:
	alpha = value
	_update_state()


func _on_calculator_result_calculated(value: float) -> void:
	var crit_angle := rad_to_deg(asin(n2 / n1))
	if alpha > crit_angle and abs(value - crit_angle) < 2:
		return_to_planet()
	else:
		print("Odgovor ni pravilen")
	
func return_to_planet() -> void:
	# TBD
	print("Igra končana")
	pass
