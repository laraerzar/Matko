extends Control

var mass_kg: float = 1
var force_N: float = 0
var pos_m: float = 0
var vel_mps: float = 0
var running: bool = false

@onready var simulation_view = $SimulationView

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	pass # Replace with function body.


# Called every frame. 'delta' is the elapsed time since the previous frame.
func _physics_process(delta: float) -> void:
	if not running:
		return
	var a = force_N / mass_kg
	pos_m += vel_mps * delta + 0.5 * a * delta * delta
	vel_mps += a * delta
	simulation_view.set_state(pos_m, force_N)
	pass


func _on_mass_slider_value_changed(value: float) -> void:
	mass_kg = value


func _on_force_slider_value_changed(value: float) -> void:
	force_N = value


func _on_run_button_pressed() -> void:
	running = true


func _on_reset_button_pressed() -> void:
	pos_m = 0
	vel_mps = 0
	simulation_view.set_state(pos_m, force_N)
	running = false
