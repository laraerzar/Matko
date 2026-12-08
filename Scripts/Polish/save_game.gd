extends Node
## Shranjevanje igre (Autoload: SaveGame) v user://save.cfg
##
## Samodejno shrani, ko vstopiš v planet ali na postajo:
##   - GameState (opravljeni planeti, napake, trenutni planet),
##   - vse autoloade, katerih ime se konča s "Progress" (MarketGameProgress, ...),
##     torej bodo samodejno shranjeni tudi napredki novih planetov,
##   - sceno, v kateri si bil.
## Ko prideš do konca igre, se shranjena igra izbriše.

const PATH := "user://save.cfg"

var _last_scene: Node = null


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func _process(_delta: float) -> void:
	var scene := get_tree().current_scene
	if scene == null or scene == _last_scene:
		return
	_last_scene = scene
	var path := scene.scene_file_path
	if path == GameState.ENDING_SCENE:
		delete_save()
	elif _is_checkpoint(path):
		save(path)


func _is_checkpoint(path: String) -> bool:
	if path == GameState.STATION_SCENE:
		return true
	for id in GameState.PLANETS:
		if GameState.PLANETS[id]["scene"] == path:
			return true
	return false


func has_save() -> bool:
	return FileAccess.file_exists(PATH)


func save(scene_path: String) -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("game", "scene", scene_path)
	cfg.set_value("game", "completed_planets", Array(GameState.completed_planets))
	cfg.set_value("game", "total_mistakes", GameState.total_mistakes)
	cfg.set_value("game", "current_planet", GameState.current_planet)
	for node in _progress_nodes():
		for prop in node.get_property_list():
			if prop["usage"] & PROPERTY_USAGE_SCRIPT_VARIABLE:
				cfg.set_value(node.name, prop["name"], node.get(prop["name"]))
	cfg.save(PATH)


func delete_save() -> void:
	if has_save():
		DirAccess.remove_absolute(ProjectSettings.globalize_path(PATH))


## Opis shranjene igre za glavni meni, npr. "Planet merskih enot · 1/3"
func describe() -> String:
	var cfg := ConfigFile.new()
	if cfg.load(PATH) != OK:
		return ""
	var path: String = cfg.get_value("game", "scene", "")
	var place := "Vesoljska postaja" if path == GameState.STATION_SCENE else ""
	for id in GameState.PLANETS:
		if GameState.PLANETS[id]["scene"] == path:
			place = GameState.PLANETS[id]["name"]
	var done: Array = cfg.get_value("game", "completed_planets", [])
	return "%s  ·  %d/%d" % [place, done.size(), GameState.PLANET_ORDER.size()]


func continue_game() -> bool:
	var cfg := ConfigFile.new()
	if cfg.load(PATH) != OK:
		return false
	var path: String = cfg.get_value("game", "scene", "")
	if path == "" or not ResourceLoader.exists(path):
		return false

	GameState.completed_planets.assign(cfg.get_value("game", "completed_planets", []))
	GameState.total_mistakes = int(cfg.get_value("game", "total_mistakes", 0))
	GameState.current_planet = str(cfg.get_value("game", "current_planet", ""))
	for node in _progress_nodes():
		if not cfg.has_section(node.name):
			continue
		for key in cfg.get_section_keys(node.name):
			if not (key in node):
				continue
			var value = cfg.get_value(node.name, key)
			var current = node.get(key)
			if current is Array and value is Array:
				(current as Array).assign(value)
			else:
				node.set(key, value)

	var title := ""
	var subtitle := ""
	if path == GameState.STATION_SCENE:
		title = "Vesoljska postaja"
		subtitle = "Nadaljevanje"
	else:
		for id in GameState.PLANETS:
			if GameState.PLANETS[id]["scene"] == path:
				title = GameState.PLANETS[id]["name"]
				subtitle = "Nadaljevanje"
	SceneTransition.change_scene(path, title, subtitle)
	return true


func _progress_nodes() -> Array[Node]:
	var result: Array[Node] = []
	for child in get_tree().root.get_children():
		if String(child.name).ends_with("Progress"):
			result.append(child)
	return result
