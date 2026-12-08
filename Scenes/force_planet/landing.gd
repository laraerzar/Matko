extends Control

const GRAVITY = 9.80665 # m/s^2
const ROCKET = preload("res://Assets/Sprites/force_planet/landing/rocket.svg")
const EXPLOSION = preload("res://Assets/Sprites/force_planet/landing/explosion.svg")
const ROCKET_SHUTDOWN = preload("res://Assets/Sprites/force_planet/landing/rocket_shutdown.svg")
const Y_END = 591.0

@onready var y_start = $Rocket.position.y
@onready var sprite_normal = $Rocket.texture
@onready var start_velocity = randi_range(0,500_00)/100.0 # m/s
@onready var start_altitude = randi_range(3000_00,6000_00)/100.0 # m
@onready var ship_mass = randi_range(3_00,20_00)/100.0 # t

# sqrt((start_velocity)^2 + 2*(gravity-(x/mass)) * altitude) = 0
# g*m*1000+(m*1000*pow(v0,2))/(2*d)
@onready var correct_force = round(1000.0 * (GRAVITY * (ship_mass * 1000.0) + \
	((ship_mass * 1000.0) * pow(start_velocity, 2.0)) / (2 * start_altitude))) / 1000.0
var player_force_is_correct: bool = false

var running: bool = false
var acceleration = 0.0 # m/s2
var altitude = 0.0 # m

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	$Instructions.text = ("" \
	+ "Intergalaktičnemu pristanišču se je pokvaril pristajalni sistem! " \
	+ "Pomagaj Matku določiti silo pristajalnih raket (v N), da bo hitrost " \
	+ "rakete ob pristanku enaka 0 m/s. Rezultat naj bo natančen na vsaj 2 " \
	+ "decimalni mesti\n" \
	+ "Masa rakete (m) je %.2f t. Pristajalne rakete se vklopijo na višini " \
	+ "%.2f m, takrat se bo raketa proti tlom gibala s hitrostjo %.2f m/s. "\
	+ "Gravitacijski pospešek planeta je enak zemljinemu, torej %.2f.\n" \
	+ "Atmosfera planeta je dovolj redka, da lahko trenje zanemarimo. Raketa " \
	+ "uporablja ultralahko gorivo, zato spremembo mase prav tako zanemarimo.") \
	% [ship_mass, start_altitude, start_velocity, GRAVITY]

	print_debug(str(correct_force, " N"))

	$Calculator.add_symbol("v0", "v₀", start_velocity)
	$Calculator.add_symbol("d", "d", start_altitude)
	$Calculator.add_symbol("m", "m", ship_mass)
	$Calculator.add_symbol("g", "g", GRAVITY)
	pass # Replace with function body.

# Called every frame. 'delta' is the elapsed time since the previous frame.
func _physics_process(delta: float) -> void:
	if not running:
		return

	var velocity = sqrt(pow(start_velocity, 2.0) + 2*(acceleration) * (start_altitude - altitude))
	
	if player_force_is_correct && velocity < 1:
		velocity = 1

	if velocity < 0:
		acceleration = GRAVITY
		velocity = 0
		$Rocket.texture = ROCKET_SHUTDOWN

	altitude -= velocity
	$Rocket.position.y = y_start + (1 - (altitude / start_altitude)) * (Y_END - y_start)

	if altitude <= 0 || altitude > start_altitude || is_nan(altitude) || is_inf(altitude):
		$Rocket.position.y = Y_END
		running = false

		if player_force_is_correct:
			$Rocket.texture = ROCKET_SHUTDOWN
			get_tree().create_timer(2.0).timeout.connect(func():
				print_debug("ok")
			)
		else:
			$Rocket.texture = EXPLOSION
			get_tree().create_timer(2.0).timeout.connect(func():
				$Rocket.texture = ROCKET
				$Rocket.position.y = y_start
				$Calculator.disable = false
			)

# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(delta: float) -> void:
	pass

func _on_calculator_result_calculated(value: float) -> void:
	$Calculator.disable = true
	player_force_is_correct = abs(value - correct_force) < 0.001
	acceleration = GRAVITY
	if value != 0.0:
		acceleration -= value / (ship_mass * 1000.0)
	altitude = start_altitude
	running = true
