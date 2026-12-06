extends Control

# shortcut: ena fiksna naloga brez vizualizacije, zamenja jo prava mini igra v naslednjih korakih
const HUB_SCENE := "res://Scenes/krozenje_nihanje/nihanje_planet.tscn"

@export_enum("Nihalo", "Vrtiljak", "Orbita") var station: int = 0
@export_multiline var question: String = ""
@export var expected: float = 0.0
@export var unit: String = ""

var mistakes := 0

@onready var question_label: Label = $Center/VBox/Question
@onready var answer_panel = $Center/VBox/AnswerPanel
@onready var back_button: Button = $BackButton

func _ready() -> void:
	question_label.text = question
	answer_panel.answered.connect(_on_answered)
	back_button.pressed.connect(_back)
	answer_panel.ask(expected, unit)

func _on_answered(correct: bool) -> void:
	if not correct:
		mistakes += 1
		return
	if not NihanjeGameProgress.completed[station]: # ponovitev ne šteje napak dvakrat
		NihanjeGameProgress.completed[station] = true
		NihanjeGameProgress.mistakes += mistakes
	get_tree().create_timer(1.0).timeout.connect(_back)

func _back() -> void:
	get_tree().change_scene_to_file(HUB_SCENE)
