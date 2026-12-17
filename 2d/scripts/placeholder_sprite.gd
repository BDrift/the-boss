class_name PlaceholderSprite
extends Node2D
## PLACEHOLDER LOOK for the units, drawn in code (no image files needed).
## Replace the "Model" node of a 2D unit scene with a Sprite2D or
## AnimatedSprite2D (for example sprites rendered from the Blender models).
##
## Optional methods the game calls on the Model if they exist:
##   set_facing(dir), play_attack(windup), set_gear(counters)

@export_enum("boss", "hero", "imp", "minion", "brute", "gargoyle") var kind: String = "imp"
## How high above the ground the body floats, in pixels (gargoyles fly).
@export var lift: float = 0.0
## Size in pixels when the Model is not inside a unit (e.g. the main menu).
@export var radius_px: float = 24.0

var _flip: float = 1.0
var _time: float = 0.0
var _attack_t: float = 0.0
var _gear: Dictionary = {}
var _r: float = 24.0


func _ready() -> void:
	_time = randf() * 10.0
	_r = radius_px
	var body := get_parent() as Unit
	if body:
		_r = body.body_radius * Arena.PX
	if kind == "gargoyle" and lift == 0.0:
		lift = 1.4 * Arena.PX


func _process(delta: float) -> void:
	_time += delta
	_attack_t = maxf(_attack_t - delta * 4.0, 0.0)
	queue_redraw()


func set_facing(dir: Vector2) -> void:
	if absf(dir.x) > 0.15:
		_flip = signf(dir.x)


func play_attack(_windup: float) -> void:
	_attack_t = 1.0


func set_gear(counters: Dictionary) -> void:
	_gear = counters
	queue_redraw()


func _draw() -> void:
	var r := _r
	# Shadow on the ground.
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.45))
	draw_circle(Vector2.ZERO, r * 1.05, Color(0, 0, 0, 0.35))
	var bob := sin(_time * (3.0 if kind != "gargoyle" else 7.0)) * r * 0.06
	draw_set_transform(Vector2(_attack_t * r * 0.35 * _flip, -lift + bob), 0.0, Vector2(_flip, 1.0))
	match kind:
		"boss": _draw_boss(r)
		"hero": _draw_hero(r)
		"imp": _draw_imp(r)
		"minion": _draw_minion(r)
		"brute": _draw_brute(r)
		"gargoyle": _draw_gargoyle(r)
	draw_set_transform(Vector2.ZERO)


func _eyes(center: Vector2, gap: float, size: float, color: Color) -> void:
	draw_circle(center + Vector2(-gap * 0.4, 0), size, color)
	draw_circle(center + Vector2(gap, 0), size, color)


func _horn(base: Vector2, tip: Vector2, width: float, color: Color) -> void:
	var side := (tip - base).orthogonal().normalized() * width
	draw_colored_polygon(PackedVector2Array([base - side, tip, base + side]), color)


func _draw_imp(r: float) -> void:
	var skin := Color(0.85, 0.25, 0.15)
	draw_circle(Vector2(0, -r * 1.0), r * 0.95, skin)
	draw_circle(Vector2(r * 0.15, -r * 1.9), r * 0.7, skin.lightened(0.1))
	_horn(Vector2(-r * 0.3, -r * 2.4), Vector2(-r * 0.6, -r * 3.1), r * 0.15, Color(0.25, 0.1, 0.05))
	_horn(Vector2(r * 0.5, -r * 2.4), Vector2(r * 0.8, -r * 3.1), r * 0.15, Color(0.25, 0.1, 0.05))
	_eyes(Vector2(r * 0.25, -r * 1.95), r * 0.35, r * 0.13, Color(1, 0.9, 0.2))
	draw_line(Vector2(-r * 0.8, -r * 0.6), Vector2(-r * 1.6, -r * 1.1), skin.darkened(0.3), r * 0.15)


func _draw_minion(r: float) -> void:
	var skin := Color(0.35, 0.6, 0.2)
	draw_rect(Rect2(-r * 0.6, -r * 0.7, r * 0.4, r * 0.7), skin.darkened(0.3))
	draw_rect(Rect2(r * 0.2, -r * 0.7, r * 0.4, r * 0.7), skin.darkened(0.3))
	draw_circle(Vector2(0, -r * 1.4), r * 0.9, skin)
	draw_circle(Vector2(r * 0.2, -r * 2.4), r * 0.6, skin.lightened(0.1))
	_eyes(Vector2(r * 0.35, -r * 2.45), r * 0.3, r * 0.12, Color(1, 1, 0.3))
	# Poison claws.
	for i in 3:
		draw_line(Vector2(r * 0.9, -r * 1.2), Vector2(r * (1.5 + 0.1 * i), -r * (1.6 - 0.3 * i)), Color(0.6, 1, 0.3), r * 0.1)


func _draw_brute(r: float) -> void:
	var skin := Color(0.6, 0.35, 0.2)
	draw_rect(Rect2(-r * 0.65, -r * 0.6, r * 0.45, r * 0.6), skin.darkened(0.35))
	draw_rect(Rect2(r * 0.2, -r * 0.6, r * 0.45, r * 0.6), skin.darkened(0.35))
	draw_circle(Vector2(0, -r * 1.35), r * 1.05, skin)
	draw_circle(Vector2(-r * 0.95, -r * 1.6), r * 0.45, skin.darkened(0.15))
	draw_circle(Vector2(r * 0.95, -r * 1.5), r * 0.5, skin.darkened(0.1))
	draw_circle(Vector2(r * 0.25, -r * 2.25), r * 0.45, skin.lightened(0.1))
	_horn(Vector2(-r * 0.05, -r * 2.55), Vector2(-r * 0.4, -r * 3.0), r * 0.12, Color(0.9, 0.85, 0.7))
	_horn(Vector2(r * 0.55, -r * 2.55), Vector2(r * 0.85, -r * 3.0), r * 0.12, Color(0.9, 0.85, 0.7))
	_eyes(Vector2(r * 0.35, -r * 2.3), r * 0.25, r * 0.08, Color(1, 0.6, 0.1))


func _draw_gargoyle(r: float) -> void:
	var skin := Color(0.5, 0.48, 0.65)
	var flap := sin(_time * 14.0) * r * 0.5
	var wing := skin.darkened(0.3)
	draw_colored_polygon(PackedVector2Array([Vector2(-r * 0.2, -r * 1.2), Vector2(-r * 2.0, -r * 1.6 - flap), Vector2(-r * 1.4, -r * 0.6)]), wing)
	draw_colored_polygon(PackedVector2Array([Vector2(r * 0.2, -r * 1.2), Vector2(r * 2.0, -r * 1.6 - flap), Vector2(r * 1.4, -r * 0.6)]), wing)
	draw_circle(Vector2(0, -r * 1.0), r * 0.8, skin)
	draw_circle(Vector2(r * 0.2, -r * 1.8), r * 0.55, skin.lightened(0.1))
	_horn(Vector2(-r * 0.1, -r * 2.2), Vector2(-r * 0.4, -r * 2.8), r * 0.12, skin.darkened(0.5))
	_eyes(Vector2(r * 0.3, -r * 1.85), r * 0.3, r * 0.11, Color(0.6, 0.9, 1))


func _draw_boss(r: float) -> void:
	var skin := Color(0.45, 0.06, 0.08)
	var cape := Color(0.15, 0.02, 0.05)
	draw_colored_polygon(PackedVector2Array([Vector2(-r * 1.1, -r * 2.2), Vector2(r * 1.1, -r * 2.2), Vector2(r * 1.4, 0), Vector2(-r * 1.4, 0)]), cape)
	draw_rect(Rect2(-r * 0.55, -r * 0.7, r * 0.4, r * 0.7), skin.darkened(0.4))
	draw_rect(Rect2(r * 0.15, -r * 0.7, r * 0.4, r * 0.7), skin.darkened(0.4))
	draw_circle(Vector2(0, -r * 1.45), r * 0.95, skin)
	draw_circle(Vector2(-r * 0.9, -r * 1.9), r * 0.4, skin.lightened(0.1))
	draw_circle(Vector2(r * 0.9, -r * 1.9), r * 0.4, skin.lightened(0.1))
	draw_circle(Vector2(r * 0.15, -r * 2.55), r * 0.55, skin.lightened(0.15))
	_horn(Vector2(-r * 0.25, -r * 2.9), Vector2(-r * 0.9, -r * 3.9), r * 0.18, Color(0.95, 0.9, 0.75))
	_horn(Vector2(r * 0.55, -r * 2.9), Vector2(r * 1.2, -r * 3.9), r * 0.18, Color(0.95, 0.9, 0.75))
	_eyes(Vector2(r * 0.3, -r * 2.6), r * 0.35, r * 0.1, Color(1, 0.75, 0.1))


func _draw_hero(r: float) -> void:
	var armor := Color(0.7, 0.75, 0.85)
	draw_rect(Rect2(-r * 0.5, -r * 1.0, r * 0.4, r * 1.0), Color(0.3, 0.25, 0.2))
	draw_rect(Rect2(r * 0.1, -r * 1.0, r * 0.4, r * 1.0), Color(0.3, 0.25, 0.2))
	draw_rect(Rect2(-r * 0.75, -r * 2.6, r * 1.5, r * 1.7), Color(0.2, 0.35, 0.8))
	draw_rect(Rect2(-r * 0.6, -r * 2.5, r * 1.2, r * 1.0), armor)
	draw_circle(Vector2(0, -r * 3.1), r * 0.55, Color(0.95, 0.8, 0.65))
	draw_rect(Rect2(-r * 0.55, -r * 3.7, r * 1.1, r * 0.4), armor.darkened(0.2))
	_eyes(Vector2(r * 0.15, -r * 3.1), r * 0.3, r * 0.08, Color(0.1, 0.1, 0.2))
	# Sword (golden when he has the holy sword).
	var holy: bool = _gear.get("holy_sword", 0) > 0
	var blade := Color(1, 0.9, 0.4) if holy else Color(0.85, 0.85, 0.9)
	var hammer: bool = _gear.get("hammer", 0) > 0
	if hammer:
		draw_line(Vector2(r * 0.9, -r * 1.6), Vector2(r * 1.4, -r * 3.6), Color(0.45, 0.3, 0.15), r * 0.15)
		draw_rect(Rect2(r * 1.0, -r * 4.1, r * 0.9, r * 0.6), Color(0.6, 0.6, 0.65))
	else:
		draw_line(Vector2(r * 0.9, -r * 1.6), Vector2(r * 1.5, -r * 3.9), blade, r * (0.22 if holy else 0.16))
		draw_line(Vector2(r * 0.6, -r * 1.8), Vector2(r * 1.2, -r * 1.6), Color(0.5, 0.4, 0.2), r * 0.12)
	if _gear.get("shield", 0) > 0:
		draw_circle(Vector2(-r * 0.9, -r * 1.9), r * 0.6, Color(0.3, 0.5, 1.0))
		draw_circle(Vector2(-r * 0.9, -r * 1.9), r * 0.25, Color(0.9, 0.85, 0.4))
	if _gear.get("antidote", 0) > 0:
		draw_circle(Vector2(0, -r * 2.5), r * 0.16, Color(0.4, 1, 0.5))
	if _gear.get("bow", 0) > 0:
		draw_arc(Vector2(-r * 0.3, -r * 2.2), r * 0.9, PI * 0.6, PI * 1.4, 12, Color(0.85, 0.6, 0.3), r * 0.1)
