class_name Arena
## The size of the arena and where things come in.
## The world is 2D and seen from above: x = left/right, y = up/down (north is up).
##
## All balance numbers in the game (ranges, speeds, radiuses) are in METERS,
## and PX says how many pixels one meter is. Scripts multiply by PX when they
## move things on screen, so you can tweak numbers without thinking in pixels.
## The look of the arena is drawn by scripts/arena_look.gd.

## Pixels per meter.
const PX := 48.0

## Half the width and half the height of the walkable area, in meters
## (about 52 x 35 m, the same as the 3D arena: bigger than the screen, the camera follows the action).
const ARENA_HALF_SIZE := Vector2(26.2, 17.4)

## Where the hero walks in from (the door in the north wall), in meters.
const HERO_DOOR := Vector2(0.0, -16.6)

## Where the hordes come in: two gates in the south wall, one in each side wall (meters).
const GATES: Array[Vector2] = [
	Vector2(-10.5, 16.4),
	Vector2(10.5, 16.4),
	Vector2(-25.0, 1.5),
	Vector2(25.0, 1.5),
]


## Meters -> pixels.
static func to_px(meters_pos: Vector2) -> Vector2:
	return meters_pos * PX


## Half the size of the walkable area, in pixels.
static func half_size() -> Vector2:
	return ARENA_HALF_SIZE * PX


static func hero_door() -> Vector2:
	return HERO_DOOR * PX


## Keeps a position (pixels) inside the arena walls. "margin" is in meters.
static func clamp_position(pos: Vector2, margin: float = 0.5) -> Vector2:
	var half := half_size()
	var m := margin * PX
	pos.x = clampf(pos.x, -half.x + m, half.x - m)
	pos.y = clampf(pos.y, -half.y + m, half.y - m)
	return pos


## Distance in METERS between two positions (pixels).
static func meters(a: Vector2, b: Vector2) -> float:
	return a.distance_to(b) / PX
