class_name Arena
## Small helper with the size of the arena floor.
## Everything walks on the flat ground (y = 0), so we only need X and Z limits.
## The look of the arena is in scenes/arena.tscn. If you change its size,
## change ARENA_HALF_SIZE here too.

## Half the width (x) and half the depth (z) of the walkable area, in meters.
const ARENA_HALF_SIZE := Vector2(11.4, 7.6)

## Where the hero walks in from (the door at the far end of the arena).
const HERO_DOOR := Vector3(0.0, 0.0, -7.0)


## Keeps a position inside the arena walls.
static func clamp_position(pos: Vector3, margin: float = 0.5) -> Vector3:
	pos.x = clampf(pos.x, -ARENA_HALF_SIZE.x + margin, ARENA_HALF_SIZE.x - margin)
	pos.z = clampf(pos.z, -ARENA_HALF_SIZE.y + margin, ARENA_HALF_SIZE.y - margin)
	pos.y = 0.0
	return pos
