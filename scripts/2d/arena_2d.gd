class_name Arena2D
## The 2D version of arena.gd. The 2D game uses the SAME arena as the 3D game
## (same size in meters, same hero door, same horde gates, see scripts/arena.gd),
## just seen from above. 3D "x, z" (meters) becomes 2D "x, y" (pixels).
##
## PX = how many pixels one meter is. All balance numbers (ranges, speeds,
## radiuses) are kept in meters, like in 3D, and multiplied by PX when used.

const PX := 48.0


## Converts a 3D ground position (meters) to a 2D position (pixels).
static func to_2d(pos: Vector3) -> Vector2:
	return Vector2(pos.x, pos.z) * PX


## Half the size of the walkable area, in pixels.
static func half_size() -> Vector2:
	return Arena.ARENA_HALF_SIZE * PX


static func hero_door() -> Vector2:
	return to_2d(Arena.HERO_DOOR)


## Keeps a position (pixels) inside the arena walls. "margin" is in meters.
static func clamp_position(pos: Vector2, margin: float = 0.5) -> Vector2:
	var half := half_size()
	var m := margin * PX
	pos.x = clampf(pos.x, -half.x + m, half.x - m)
	pos.y = clampf(pos.y, -half.y + m, half.y - m)
	return pos


## Distance in METERS between two 2D positions (pixels).
static func meters(a: Vector2, b: Vector2) -> float:
	return a.distance_to(b) / PX
