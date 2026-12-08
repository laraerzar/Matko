extends CanvasLayer
## Razvojne bližnjice za hitro testiranje (Autoload: DevTools).
## Delujejo SAMO, ko igro poganjaš iz Godot editorja – v izvoženi igri jih ni.
##
##   F9  – preskoči trenutno mini igro / korak
##   F10 – takoj zaključi trenutni planet (ali odleti s postaje)
##
## Nove scene lahko podprejo F9 s funkcijo:  func dev_skip() -> void

const NUMBERS := "res://Scenes/numbers_planet/numbers_planet.tscn"
const MARKET := "res://Scenes/market/market_scene/market.tscn"
const BAKERY := "res://Scenes/Bakery/Bakery.tscn"

var _toast: Label


func _ready() -> void:
	layer = 125
	process_mode = Node.PROCESS_MODE_ALWAYS
	if not OS.has_feature("editor"):
		set_process_input(false)
		return
	_toast = Label.new()
	_toast.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_toast.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_toast.offset_top = 12
	_toast.add_theme_font_size_override("font_size", 16)
	_toast.add_theme_color_override("font_color", Color("ff9f43"))
	_toast.add_theme_color_override("font_outline_color", Color.BLACK)
	_toast.add_theme_constant_override("outline_size", 6)
	_toast.modulate.a = 0.0
	add_child(_toast)


func _input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed and not event.echo):
		return
	var key := (event as InputEventKey).physical_keycode
	if key != KEY_F9 and key != KEY_F10:
		return
	var scene := get_tree().current_scene
	if scene == null or SceneTransition.is_busy():
		return
	get_viewport().set_input_as_handled()
	if key == KEY_F9:
		_skip_step(scene)
	else:
		_finish_planet(scene)


# ---------- F9: preskoči mini igro / korak ----------

func _skip_step(scene: Node) -> void:
	var path := scene.scene_file_path

	if scene.has_method("dev_skip"):
		scene.call("dev_skip")
		_show("DEV: preskočeno")
		return

	if "number_blocks_game" in path or "cart_game" in path:
		NumbersGameProgress.has_played_number_blocks = true
		_change(NUMBERS)
		_show("DEV: igra s kockami preskočena")
	elif "weighting_easy" in path:
		MarketGameProgress.easy_completed = true
		_change(MARKET)
		_show("DEV: lahka tehtnica preskočena")
	elif "weighting_medium" in path:
		MarketGameProgress.medium_completed = true
		_change(MARKET)
		_show("DEV: srednja tehtnica preskočena")
	elif "weighting_hard" in path:
		MarketGameProgress.hard_completed = true
		_change(MARKET)
		_show("DEV: težka tehtnica preskočena")
	elif path == NUMBERS:
		if NumbersGameProgress.has_played_number_blocks:
			_finish_planet(scene)
		else:
			NumbersGameProgress.has_played_number_blocks = true
			_change(NUMBERS)
			_show("DEV: računalnik popravljen")
	elif path == MARKET:
		if MarketGameProgress.all_completed():
			_finish_planet(scene)
		else:
			MarketGameProgress.easy_completed = true
			MarketGameProgress.medium_completed = true
			MarketGameProgress.hard_completed = true
			_change(MARKET)
			_show("DEV: vse tehtnice opravljene")
	elif path == BAKERY:
		_finish_planet(scene)
	elif path == GameState.STATION_SCENE:
		_skip_station(scene)
	else:
		_show("DEV: tu ni česa preskočiti")


func _skip_station(scene: Node) -> void:
	if scene.get("solved") == true:
		_leave_station()
	elif scene.has_method("_on_puzzle_completed"):
		if scene.get("intro_active") == true and scene.has_method("advance_intro"):
			scene.set("intro_active", false)
			var intro_layer := scene.get_node_or_null("IntroLayer") as CanvasLayer
			if intro_layer != null:
				intro_layer.visible = false
		scene.call("_on_puzzle_completed", 0)
		_show("DEV: uganka z uro rešena")


func _leave_station() -> void:
	var next := GameState.next_planet()
	if next != "":
		GameState.go_to_planet(next)
		_show("DEV: odhod na " + GameState.planet_name(next))


# ---------- F10: zaključi planet ----------

func _finish_planet(scene: Node) -> void:
	var path := scene.scene_file_path
	var id := ""
	if path == NUMBERS or "number_blocks_game" in path or "cart_game" in path:
		id = "stevila"
		NumbersGameProgress.has_played_number_blocks = true
	elif path == MARKET or "weighting_" in path:
		id = "merske_enote"
		MarketGameProgress.easy_completed = true
		MarketGameProgress.medium_completed = true
		MarketGameProgress.hard_completed = true
	elif path == BAKERY:
		id = "ulomki"
		var pizza := scene.find_child("PizzaPuzzle", true, false)
		if pizza != null:
			pizza.set("visible", false)
		for mode in 3:
			FractionGameProgress.complete_mode(mode)
	elif path == GameState.STATION_SCENE:
		_leave_station()
		return
	else:
		# Nov planet: poskusi ugotoviti po GameState.PLANETS
		for planet_id in GameState.PLANETS:
			if GameState.PLANETS[planet_id]["scene"] == path:
				id = planet_id
	if id == "":
		_show("DEV: ni planeta za zaključit")
		return
	get_tree().paused = false
	GameState.finish_planet(id, 0)
	_show("DEV: " + GameState.planet_name(id) + " zaključen")


# ---------- pomožno ----------

func _change(path: String) -> void:
	get_tree().paused = false
	SceneTransition.change_scene(path)


func _show(text: String) -> void:
	if _toast == null:
		return
	_toast.text = text
	_toast.modulate.a = 1.0
	var t := create_tween()
	t.tween_interval(1.6)
	t.tween_property(_toast, "modulate:a", 0.0, 0.5)
