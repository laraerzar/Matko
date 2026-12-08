extends Area3D

# postaja na planetu; z E odpre mini igro, če je odklenjena
# skupna za planete s 3 postajami: napredek in naslovi (titles) so v autoloadu planeta
@export_file("*.tscn") var minigame_scene_path: String
@export_range(0, 2) var station: int = 0
@export var station_label: Label3D
@export var progress_path: NodePath = ^"/root/NihanjeGameProgress"

var player_nearby := false
@onready var progress = get_node(progress_path)

func _ready() -> void:
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	if station_label:
		station_label.visible = false
		station_label.text = _label_text()

func _label_text() -> String:
	var title: String = progress.titles[station]
	if progress.completed[station]:
		return title + "\nOpravljeno ✔ (E za ponovitev)"
	if progress.is_unlocked(station):
		return title + "\nPritisni E za začetek"
	return title + "\nZaklenjeno: najprej opravi " + progress.titles[station - 1].to_lower()

func _on_body_entered(body: Node3D) -> void:
	if body is CharacterBody3D:
		player_nearby = true
		if station_label:
			station_label.visible = true

func _on_body_exited(body: Node3D) -> void:
	if body is CharacterBody3D:
		player_nearby = false
		if station_label:
			station_label.visible = false

func _process(_delta: float) -> void:
	if player_nearby and Input.is_action_just_pressed("interact") \
			and progress.is_unlocked(station) and minigame_scene_path != "":
		get_tree().change_scene_to_file(minigame_scene_path)
