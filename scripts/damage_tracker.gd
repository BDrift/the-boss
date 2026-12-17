class_name DamageTracker
extends RefCounted
## Counts how much damage the hero took from each source during one round:
## "skeleton", "spider", "golem", "bat" and "boss".
## The game manager asks it for the biggest source at the end of the round.

var totals: Dictionary = {}


func reset() -> void:
	totals.clear()
	for source in ["boss", "skeleton", "spider", "golem", "bat"]:
		totals[source] = 0.0


func record(amount: float, source: String) -> void:
	totals[source] = totals.get(source, 0.0) + amount


## The source that did the most damage this round ("" if nothing hit him).
func get_top_source() -> String:
	var best := ""
	var best_amount := 0.0
	for source in totals:
		if totals[source] > best_amount:
			best = source
			best_amount = totals[source]
	return best


func get_total() -> float:
	var sum := 0.0
	for source in totals:
		sum += totals[source]
	return sum
