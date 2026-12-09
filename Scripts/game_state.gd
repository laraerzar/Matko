extends Node

const STATION_SCENE: String = "res://Scenes/space_station/space_station.tscn"
const PLACEHOLDER_SCENE: String = "res://Scenes/placeholder_planet.tscn"
const ENDING_SCENE: String = "res://Scenes/ending.tscn"

# "ulomki" (pekarna) in "krozenje_nihanje" (lastni planet) sta izklopljena: naloge kroženja in nihanja so zdaj na tržnici
const PLANET_ORDER: Array[String] = ["stevila", "merske_enote", "elektrika_magnetizem"]

# Poti do scen planetov
const PLANETS: Dictionary = {
	"stevila": {
		"name": "Planet števil",
		"desc": "Števila in računanje",
		"brief": "Pilot mora hitro in natančno računati.",
		"texture": "res://Assets/Sprites/planets/planet06.png",
		"scene": "res://Scenes/numbers_planet/numbers_planet.tscn",
	},
	"merske_enote": {
		"name": "Planet kroženja in nihanja",
		"desc": "Nihala, vzmeti in tiri na tržnici",
		"brief": "Za varen vstop v tir mora pilot znati izračunati hitrost kroženja in periodo nihanja.",
		"texture": "res://Assets/Sprites/planets/planet09.png",
		"scene": "res://Scenes/market/market_scene/market.tscn",
	},
#	"ulomki": {
#		"name": "Planet ulomkov",
#		"desc": "Pekarna in ulomki",
#		"brief": "Gorivo in tovor je treba razdeliti na prave dele.",
#		"texture": "res://Assets/Sprites/planets/planet02.png",
#		"scene": "res://Scenes/Bakery/Bakery.tscn",
#	},
#	"krozenje_nihanje": {
#		"name": "Planet kroženja in nihanja",
#		"desc": "Nihala, vzmeti in tiri",
#		"brief": "Za varen vstop v tir mora pilot znati izračunati hitrost kroženja in periodo nihanja.",
#		"texture": "res://Assets/Sprites/planets/planet05.png",
#		"scene": "res://Scenes/krozenje_nihanje/nihanje_planet.tscn",
#	},
	"elektrika_magnetizem": {
		"name": "Planet elektrike in magnetizma",
		"desc": "Naboji, kondenzatorji in nihajni krogi",
		"brief": "Ladijski sistemi tečejo na elektriko: pilot mora razumeti polja, kondenzatorje in nihajne kroge.",
		"texture": "res://Assets/Sprites/planets/planet03.png",
		"scene": "res://Scenes/elektrika_magnetizem/elektrika_planet.tscn",
	},
}

var completed_planets: Array[String] = []
var total_mistakes: int = 0
var current_planet: String = "stevila"

func planet_name(id: String) -> String:
	if PLANETS.has(id):
		return PLANETS[id]["name"]
	return "Konec igre"

func is_completed(id: String) -> bool:
	return id in completed_planets

func next_planet() -> String:
	for id in PLANET_ORDER:
		if not is_completed(id):
			return id
	return ""

func is_next(id: String) -> bool:
	return id == next_planet()

func station_visit() -> int:
	return clampi(completed_planets.size(), 1, 2)

## true, ko teče prava igra (nova ali nadaljevana) – postaja takrat ne simulira napredka za test.
var in_game := false

## Nova igra se začne na postaji, kjer inštruktorica Vega razloži zgodbo (Scripts/Polish/story.gd).
func start_game() -> void:
	completed_planets.clear()
	MarketGameProgress.reset()
	NumbersGameProgress.reset()
	NihanjeGameProgress.reset()
	ElektrikaGameProgress.reset()
	FractionGameProgress.reset()
	total_mistakes = 0
	_finishing = false
	in_game = true
	current_planet = ""
	_change_scene(STATION_SCENE, "Postaja Orion", "Vesoljska akademija")

func go_to_planet(id: String) -> void:
	current_planet = id
	_change_scene(PLANETS[id]["scene"], PLANETS[id]["name"], PLANETS[id]["desc"])

# to pokliče vsak planet, ko je opravljen.
var _finishing := false

func finish_planet(id: String, mistakes: int) -> void:
	if _finishing:
		return
	_finishing = true
	if not is_completed(id):
		completed_planets.append(id)
	total_mistakes += mistakes
	# Proslava (konfeti + "Planet opravljen!"), nato naprej
	await Celebration.planet_completed(id)
	_finishing = false
	if next_planet() == "":
		current_planet = ""
		_change_scene(ENDING_SCENE)
	else:
		_change_scene(STATION_SCENE, "Postaja Orion", "Vkrcanje pri vratih A1")

func _change_scene(path: String, title: String = "", subtitle: String = "") -> void:
	var target := path
	if not ResourceLoader.exists(path):
		push_warning("Scena ne obstaja, nalagam začasno: " + path)
		target = PLACEHOLDER_SCENE
	# Mehak prehod (zatemnitev) namesto takojšnje menjave scene
	SceneTransition.change_scene.call_deferred(target, title, subtitle)
