extends Node

# uvod in zaključek planeta; vzorec kot market_flow.gd
# skupen za planete z autoloadom napredka (intro_shown, outro_shown, all_completed)
@export_multiline var intro_lines: Array[String] = []
@export_multiline var outro_lines: Array[String] = []

@export var player: CharacterBody3D
@export var message_layer: CanvasLayer
@export var message_text: Label
@export var progress_path: NodePath = ^"/root/NihanjeGameProgress"

var lines: Array[String] = []
var line_index := 0
var message_active := false

func _ready() -> void:
	var progress = get_node(progress_path)
	message_layer.visible = false
	if not progress.intro_shown:
		progress.intro_shown = true
		show_message(intro_lines)
	elif progress.all_completed() and not progress.outro_shown:
		progress.outro_shown = true
		show_message(outro_lines)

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
