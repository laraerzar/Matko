extends Node
## Zvok (Autoload: AudioDirector)
##  - Glasbo iz vseh scen "prevzame" in jo predvaja sam: med scenami se lepo pretopi
##    (crossfade), ista skladba pa se ob menjavi scene ne začne znova.
##  - Zvočna vodila (busi):  Master (glasnost iz nastavitev)
##        ├─ Music  – glasba (med prehodi se ne utiša)
##        ├─ World  – vsi ostali zvoki scen (med prehodi se utišajo)
##        └─ Muted  – prevzeti originalni predvajalniki glasbe (utišano)

const MUSIC_MIN_LENGTH := 25.0  # daljši zvoki z autoplay = glasba
const CROSSFADE := 1.6
const SILENT_DB := -40.0

var _players: Array[AudioStreamPlayer] = []
var _active := 0
var _current_path := ""


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_ensure_bus("Music")
	_ensure_bus("World")
	_ensure_bus("Muted")
	AudioServer.set_bus_mute(AudioServer.get_bus_index("Muted"), true)

	for i in 2:
		var p := AudioStreamPlayer.new()
		p.bus = "Music"
		p.volume_db = SILENT_DB
		p.finished.connect(_on_music_finished.bind(p))
		add_child(p)
		_players.append(p)

	get_tree().node_added.connect(_on_node_added)


func _ensure_bus(bus_name: String) -> void:
	if AudioServer.get_bus_index(bus_name) != -1:
		return
	AudioServer.add_bus()
	var idx := AudioServer.bus_count - 1
	AudioServer.set_bus_name(idx, bus_name)
	AudioServer.set_bus_send(idx, "Master")


# ---------- prevzem zvokov iz scen ----------

func _on_node_added(node: Node) -> void:
	if not (node is AudioStreamPlayer or node is AudioStreamPlayer2D or node is AudioStreamPlayer3D):
		return
	if _is_in_autoload(node):
		return
	if node.get("bus") == "Master":
		node.set("bus", "World")
	# Preverimo naknadno – takrat že vemo, ali se je začel predvajati
	_check_music.call_deferred(node)


func _check_music(node: Node) -> void:
	if not is_instance_valid(node) or not node.is_inside_tree():
		return
	var stream: AudioStream = node.get("stream")
	if stream == null or stream.get_length() < MUSIC_MIN_LENGTH:
		return
	if not (node.get("autoplay") == true or node.call("is_playing") == true):
		return
	var volume: float = node.get("volume_db")
	node.set("autoplay", false)
	node.call("stop")
	node.set("bus", "Muted")
	play_music(stream, volume)


func _is_in_autoload(node: Node) -> bool:
	var top := node
	while top.get_parent() != null and top.get_parent() != get_tree().root:
		top = top.get_parent()
	return ProjectSettings.has_setting("autoload/" + top.name)


# ---------- glasba ----------

func play_music(stream: AudioStream, volume_db: float = -10.0) -> void:
	var path := stream.resource_path
	var current := _players[_active]
	if path != "" and path == _current_path and current.playing:
		# Ista skladba – samo prilagodi glasnost
		create_tween().tween_property(current, "volume_db", volume_db, 0.8)
		return
	_current_path = path

	var old := current
	_active = 1 - _active
	var nxt := _players[_active]
	nxt.stream = stream
	nxt.volume_db = SILENT_DB
	nxt.play()

	var t := create_tween().set_parallel(true)
	t.tween_property(nxt, "volume_db", volume_db, CROSSFADE).set_trans(Tween.TRANS_SINE)
	if old.playing:
		t.tween_property(old, "volume_db", SILENT_DB, CROSSFADE).set_trans(Tween.TRANS_SINE)
		t.chain().tween_callback(old.stop)


func stop_music(fade: float = 1.0) -> void:
	_current_path = ""
	var current := _players[_active]
	var t := create_tween()
	t.tween_property(current, "volume_db", SILENT_DB, fade)
	t.tween_callback(current.stop)


func _on_music_finished(player: AudioStreamPlayer) -> void:
	# Glasba naj se ponavlja (tudi če uvoz nima vklopljenega "loop")
	if player == _players[_active] and _current_path != "":
		player.play()
