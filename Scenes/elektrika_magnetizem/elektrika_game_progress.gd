extends Node

# napredek planeta elektrike in magnetizma; preživi ponovno nalaganje scen
# postaje: 0 = kapljica, 1 = kondenzator, 2 = nihajni krog
var titles: Array[String] = ["KAPLJICA", "KONDENZATOR", "NIHAJNI KROG"] # naslovi postaj za station.gd
var completed: Array[bool] = [false, false, false]
var mistakes: int = 0

var intro_shown := false # uvod se pokaže samo enkrat
var outro_shown := false # sporočilo o uspehu se pokaže samo enkrat

func all_completed() -> bool:
	return not completed.has(false)

# postaja je odklenjena, ko je opravljena prejšnja
func is_unlocked(station: int) -> bool:
	return station == 0 or completed[station - 1]

func reset() -> void:
	completed = [false, false, false]
	mistakes = 0
	intro_shown = false
	outro_shown = false
