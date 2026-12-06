extends Area3D

# ključ planeta v game_state.gd (PLANETS)
const PLANET_ID := "krozenje_nihanje"

@export var blocker: CollisionShape3D

var finished := false # da se planet ne zaključi dvakrat

func _ready() -> void:
	body_entered.connect(_on_body_entered)
	blocker.set_deferred("disabled", NihanjeGameProgress.all_completed())

func _on_body_entered(body: Node3D) -> void:
	if finished or not body is CharacterBody3D or not NihanjeGameProgress.all_completed():
		return
	finished = true
	GameState.call_deferred("finish_planet", PLANET_ID, NihanjeGameProgress.mistakes)
