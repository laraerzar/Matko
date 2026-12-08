extends Node

# napredek planeta kroženja in nihanja; preživi ponovno nalaganje scen
# postaje: 0 = nihalo, 1 = vzmet, 2 = orbita
var titles: Array[String] = ["NIHALO", "VZMET", "ORBITA"] # naslovi postaj za station.gd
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
