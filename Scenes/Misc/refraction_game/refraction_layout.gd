extends Control

@onready var content: GridContainer = $ScrollContainer/MarginContainer/HBoxContainer

var n1 := 1.5
var n2 := 1.0
var alpha := 10.0

@onready var view = $ScrollContainer/MarginContainer/HBoxContainer/VBoxContainer/SimulationView
@onready var slider = $ScrollContainer/MarginContainer/HBoxContainer/VBoxContainer/HBoxContainer/AngleSlider
@onready var slider_value_label = $ScrollContainer/MarginContainer/HBoxContainer/VBoxContainer/HBoxContainer/SliderValue
@onready var prompt_label = $ScrollContainer/MarginContainer/HBoxContainer/VBoxContainer/PromptLabel


func _ready() -> void:
	get_window().size_changed.connect(_update_columns)
	_update_columns()
	
	slider.value = alpha
	
	# generate the prompt
	n1 = 1.0 + randf()
	n2 = 1.0
	var prompt = "S pomočjo drsnika Matku pomagaj laser obrniti tako, da se bo na gladini tekočine zgodil popoln odboj. Lomni količnik spodnje tekočine n_1 je %.2f, količnik zgornje tekočine n_2 je %.2f. Nato s kalkulatorjem izračunaj še točno pri katerem vpadnem kotu alfa se to zgodi." % [n1, n2]
	prompt_label.text = prompt
	
	_update_state()


func _update_columns() -> void:
	content.columns = 2 if get_window().size.x >= 1000 else 1

func _update_state() -> void:
	view.set_state(n1, n2, alpha)
	slider_value_label.text = "%.1f °" % alpha

func _on_angle_slider_value_changed(value: float) -> void:
	alpha = value
	_update_state()
