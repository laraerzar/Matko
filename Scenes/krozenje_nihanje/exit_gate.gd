extends Area3D

# ključ planeta v game_state.gd (PLANETS)
@export var planet_id := "krozenje_nihanje"
@export var blocker: CollisionShape3D
@export var progress_path: NodePath = ^"/root/NihanjeGameProgress"

var finished := false # da se planet ne zaključi dvakrat
@onready var progress = get_node(progress_path)

func _ready() -> void:
	body_entered.connect(_on_body_entered)
	blocker.set_deferred("disabled", progress.all_completed())

func _on_body_entered(body: Node3D) -> void:
	if finished or not body is CharacterBody3D or not progress.all_completed():
		return
	finished = true
	GameState.call_deferred("finish_planet", planet_id, progress.mistakes)
