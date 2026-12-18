class_name DemonPool
## Re-uses dead demons instead of deleting them and making new ones.
## Making a new demon (loading its scene, model and animations) is slow, and
## the horde makes hundreds of them. So when a demon dies, it is taken out of
## the arena and kept here. The next time a demon of that type is needed, an
## old one is cleaned up (Minion.reset_for_reuse) and sent in again.
## You never need to call this yourself: Boss.spawn_troops() and
## Minion._finish_death() do it.

## Demons waiting to be used again: troop type -> Array of Minion.
static var _waiting: Dictionary = {}
## Never keep more than this many of one type waiting (saves memory).
const MAX_WAITING_PER_TYPE := 120


## Gives a demon of this type: an old one if there is one, otherwise a new one.
static func take(minion_type: String, scene: PackedScene) -> Minion:
	var list: Array = _waiting.get(minion_type, [])
	while not list.is_empty():
		var old = list.pop_back()
		if is_instance_valid(old):
			(old as Minion).reset_for_reuse()
			return old
	return scene.instantiate() as Minion


## Takes a dead demon out of the arena and keeps it for later.
static func give_back(minion: Minion) -> void:
	var list: Array = _waiting.get(minion.minion_type, [])
	_waiting[minion.minion_type] = list
	if list.size() >= MAX_WAITING_PER_TYPE:
		minion.queue_free()
		return
	var parent := minion.get_parent()
	if parent:
		parent.remove_child(minion)
	list.append(minion)


## Frees every waiting demon (called when the game scene closes).
static func clear() -> void:
	for list in _waiting.values():
		for minion in list:
			if is_instance_valid(minion):
				minion.free()
	_waiting.clear()


## How many demons are waiting to be re-used (for the debug log).
static func waiting_count() -> int:
	var total := 0
	for list in _waiting.values():
		total += list.size()
	return total
