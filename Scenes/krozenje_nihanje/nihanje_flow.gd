extends Node

# uvod in zaključek planeta; vzorec kot market_flow.gd
const INTRO_LINES: Array[String] = [
	"Matko: Pristali smo na planetu, kjer se vse vrti in niha. Da popravim navigacijo ladje, moram umeriti tri naprave.",
	"Na vsaki postaji reši nalogo s pravo formulo in enotami. Odgovor velja, če je znotraj ±2 % točne vrednosti.",
	"Premikanje: W, A, S, D. Interakcija: E. Kamera: drži desni gumb miške.",
]

const OUTRO_LINES: Array[String] = [
	"Vse tri naprave so umerjene! Pojdi skozi vrata, da nadaljuješ pot.",
]

@export var player: CharacterBody3D
@export var message_layer: CanvasLayer
@export var message_text: Label

var lines: Array[String] = []
var line_index := 0
var message_active := false

func _ready() -> void:
	message_layer.visible = false
	if not NihanjeGameProgress.intro_shown:
		NihanjeGameProgress.intro_shown = true
		show_message(INTRO_LINES)
	elif NihanjeGameProgress.all_completed() and not NihanjeGameProgress.outro_shown:
		NihanjeGameProgress.outro_shown = true
		show_message(OUTRO_LINES)

# pokažem sporočilo in zamrznem igralca, dokler ga ne prebere
func show_message(new_lines: Array[String]) -> void:
	lines = new_lines
	line_index = 0
	message_active = true
	message_text.text = lines[0]
	message_layer.visible = true
	player.set_frozen(true)

func advance_message() -> void:
	line_index += 1
	if line_index >= lines.size():
		message_active = false
		message_layer.visible = false
		player.set_frozen(false)
	else:
		message_text.text = lines[line_index]

# preslednica ali Enter pomakne besedilo naprej
func _unhandled_input(event: InputEvent) -> void:
	if message_active and event is InputEventKey and event.pressed and not event.echo \
			and event.physical_keycode in [KEY_SPACE, KEY_ENTER]:
		advance_message()
		get_viewport().set_input_as_handled()
