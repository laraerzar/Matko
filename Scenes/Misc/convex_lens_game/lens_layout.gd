extends Control

@onready var OBJECT_DISTANCE_CM := 15.0 + (randf() - 0.5) * 4
@onready var FOCAL_LENGTH_CM := OBJECT_DISTANCE_CM / 2 + (randf() - 0.5) * 2
const ANSWER_TOLERANCE_CM := 0.2

var prediction_cm := NAN

@onready var content: GridContainer = $ScrollContainer/MarginContainer/HBoxContainer
@onready var view = $ScrollContainer/MarginContainer/HBoxContainer/VBoxContainer/SimulationView
@onready var slider: HSlider = $ScrollContainer/MarginContainer/HBoxContainer/VBoxContainer/HBoxContainer/DistanceSlider
@onready var slider_value_label: Label = $ScrollContainer/MarginContainer/HBoxContainer/VBoxContainer/HBoxContainer/SliderValue
@onready var prompt_label: Label = $ScrollContainer/MarginContainer/HBoxContainer/VBoxContainer/PromptLabel
@onready var check_button: Button = %CheckButton
@onready var feedback_label: Label = %FeedbackLabel
@onready var calculator = $ScrollContainer/MarginContainer/HBoxContainer/Calculator


func _ready() -> void:
	get_window().size_changed.connect(_update_columns)
	_update_columns()

	prompt_label.text = ("Pomagaj Matku izostriti sliko puščice na zaslonu. " +
		"Predmet je od zbiralne leče oddaljen %.2f cm (dₒ), goriščna razdalja leče pa je %.2f cm (f). " +
		"Izračunaj razdaljo slike dᵢ, nato z drsnikom postavi zaslon na izračunano razdaljo.\n" +
		"Enačba tanke leče: 1/f = 1/dₒ + 1/dᵢ.") % [OBJECT_DISTANCE_CM, FOCAL_LENGTH_CM]

	calculator.set_target_symbol("dᵢ")
	calculator.add_symbol("do", "dₒ", OBJECT_DISTANCE_CM)
	calculator.add_symbol("f", "f", FOCAL_LENGTH_CM)
	_update_state(slider.value)


func _update_columns() -> void:
	content.columns = 2 if get_window().size.x >= 1000 else 1


func _update_state(screen_distance_cm: float) -> void:
	view.set_state(OBJECT_DISTANCE_CM, FOCAL_LENGTH_CM, screen_distance_cm)
	slider_value_label.text = "%.1f cm" % screen_distance_cm


func _on_distance_slider_value_changed(value: float) -> void:
	_update_state(value)
	feedback_label.text = ""


func _on_calculator_result_calculated(value: float) -> void:
	prediction_cm = value
	feedback_label.text = "Zadnji izračun: %.3f cm. Nastavi zaslon in preveri postavitev." % value


func _on_check_button_pressed() -> void:
	if is_nan(prediction_cm):
		feedback_label.text = "Najprej s kalkulatorjem izračunaj razdaljo slike."
		return

	var image_distance_cm := 1.0 / (1.0 / FOCAL_LENGTH_CM - 1.0 / OBJECT_DISTANCE_CM)
	if absf(prediction_cm - image_distance_cm) > ANSWER_TOLERANCE_CM:
		feedback_label.text = "Izračun razdalje slike še ni pravilen. Preveri enačbo tanke leče."
		return
	if not abs(slider.value - image_distance_cm) < ANSWER_TOLERANCE_CM:
		feedback_label.text = "Izračun je pravilen. Premakni zaslon na izračunano razdaljo."
		return

	feedback_label.text = "Odlično! Slika je izostrena."
	slider.editable = false
	check_button.disabled = true
	return_to_planet()

func return_to_planet() -> void:
	# TBD
	print("Igra končana")
	pass
