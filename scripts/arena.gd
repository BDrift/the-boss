class_name Arena
## Small helper with the size of the arena floor.
## Everything walks on the flat ground (y = 0), so we only need X and Z limits.
## The look of the arena is in scenes/arena.tscn. If you change its size,
## change the numbers here too.

## Half the width (x) and half the depth (z) of the walkable area, in meters.
## The arena is about 51 x 35 meters (Brotato-sized: bigger than the screen,
## the camera follows the action).
const ARENA_HALF_SIZE := Vector2(25.6, 17.4)

## Where the hero walks in from (the door in the north wall).
const HERO_DOOR := Vector3(0.0, 0.0, -16.6)

## Where the hordes come in: two gates in the south wall, one in each side wall.
const GATES: Array[Vector3] = [
	Vector3(-10.0, 0.0, 16.4),
	Vector3(10.0, 0.0, 16.4),
	Vector3(-24.4, 0.0, 2.0),
	Vector3(24.4, 0.0, 2.0),
]


## Keeps a position inside the arena walls.
static func clamp_position(pos: Vector3, margin: float = 0.5) -> Vector3:
	pos.x = clampf(pos.x, -ARENA_HALF_SIZE.x + margin, ARENA_HALF_SIZE.x - margin)
	pos.z = clampf(pos.z, -ARENA_HALF_SIZE.y + margin, ARENA_HALF_SIZE.y - margin)
	pos.y = 0.0
	return pos
