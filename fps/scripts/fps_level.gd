class_name FpsLevel
extends Node3D
## Builds the dungeon when the game starts: floors, walls, ceiling, torches,
## props (with collision), pickups, spawn points, and then bakes the
## navigation mesh the demons walk on.
##
## THE MAP is made of 3 x 3 m cells. Rooms are rectangles and corridors are
## lines of cells (see ROOMS and CORRIDORS below). To change the level, edit
## these lists: everything else (walls, collision, NavMesh) follows by itself.
## Cell (x, y) is the world position (x * 3 + 1.5, 0, y * 3 + 1.5).

const CELL := 3.0
const WALL_HEIGHT := 6.0
const PROPS := "res://models/props/%s.tscn"

## Floor tile ids in assets/dungeon/floor_tiles.tres
enum Floor { PLAIN, CROSS, RUNE, MOSS, LAVA, GRATE }

## name, Rect2i(x, y, width, height) in cells, floor tile
const ROOMS := [
	["crypt", Rect2i(2, 30, 6, 5), Floor.PLAIN],
	["prison", Rect2i(2, 15, 7, 8), Floor.MOSS],
	["torch_hall", Rect2i(13, 25, 11, 8), Floor.CROSS],
	["ossuary", Rect2i(28, 27, 8, 8), Floor.GRATE],
	["ritual", Rect2i(13, 4, 14, 12), Floor.RUNE],
	["shrine", Rect2i(30, 9, 7, 8), Floor.PLAIN],
	["well_room", Rect2i(3, 3, 6, 6), Floor.MOSS],
]

## Each corridor is a list of cells; consecutive cells are joined by a straight line.
const CORRIDORS := [
	[Vector2i(5, 29), Vector2i(5, 23)],                          # crypt -> prison
	[Vector2i(8, 32), Vector2i(12, 32)],                         # crypt -> torch hall
	[Vector2i(24, 29), Vector2i(27, 29)],                        # torch hall -> ossuary
	[Vector2i(18, 24), Vector2i(18, 16)],                        # torch hall -> ritual (wide)
	[Vector2i(19, 24), Vector2i(19, 16)],
	[Vector2i(5, 14), Vector2i(5, 9)],                           # prison -> well room
	[Vector2i(9, 6), Vector2i(12, 6)],                           # well room -> ritual
	[Vector2i(27, 12), Vector2i(29, 12)],                        # ritual -> shrine
	[Vector2i(33, 17), Vector2i(33, 21), Vector2i(31, 21), Vector2i(31, 26)],  # shrine -> ossuary (dog-leg)
	[Vector2i(9, 19), Vector2i(17, 19)],                         # prison -> wide corridor
	[Vector2i(36, 31), Vector2i(38, 31), Vector2i(38, 13), Vector2i(37, 13)],  # ossuary -> shrine back loop
]

var grid: Dictionary = {}          # Vector2i -> floor tile id
var room_of: Dictionary = {}       # Vector2i -> room name ("" for corridors)
var player_start: Vector3
var patrol_spawns: Array = []      # [kind, Vector3]
var wave_spawns: Array[Vector3] = []
var boss_spawn: Vector3
var pickup_spots: Array = []       # [kind, Vector3]
var nav_region: NavigationRegion3D

var _rng := RandomNumberGenerator.new()
var _nav_source := NavigationMeshSourceGeometryData3D.new()
var _collision: StaticBody3D
var _prop_root: Node3D
var _wall_quads: Dictionary = {}   # texture name -> Array[Transform3D]


func _ready() -> void:
	_rng.seed = 666
	_build_grid()
	_collision = StaticBody3D.new()
	_collision.name = "Collision"
	_collision.collision_layer = 1
	_collision.collision_mask = 0
	add_child(_collision)
	_prop_root = Node3D.new()
	_prop_root.name = "Props"
	add_child(_prop_root)
	_build_floor()
	_build_walls_and_ceiling()
	_decorate()
	_bake_navigation()


static func cell_center(c: Vector2i) -> Vector3:
	return Vector3(c.x * CELL + CELL * 0.5, 0.0, c.y * CELL + CELL * 0.5)


static func world_to_cell(p: Vector3) -> Vector2i:
	return Vector2i(floori(p.x / CELL), floori(p.z / CELL))


func is_floor(c: Vector2i) -> bool:
	return grid.has(c)


func room_rect(room_name: String) -> Rect2i:
	for r in ROOMS:
		if r[0] == room_name:
			return r[1]
	return Rect2i()


func room_point(room_name: String, fx: float, fy: float) -> Vector3:
	var r := room_rect(room_name)
	return Vector3((r.position.x + r.size.x * fx) * CELL, 0.0, (r.position.y + r.size.y * fy) * CELL)


# ------------------------------------------------------------------ layout

func _build_grid() -> void:
	for r in ROOMS:
		var rect: Rect2i = r[1]
		for x in range(rect.position.x, rect.end.x):
			for y in range(rect.position.y, rect.end.y):
				var c := Vector2i(x, y)
				grid[c] = r[2]
				room_of[c] = r[0]
	for path in CORRIDORS:
		for i in range(path.size() - 1):
			var a: Vector2i = path[i]
			var b: Vector2i = path[i + 1]
			var step := Vector2i(signi(b.x - a.x), signi(b.y - a.y))
			var c := a
			while true:
				if not grid.has(c):
					grid[c] = Floor.PLAIN if _rng.randf() < 0.7 else Floor.MOSS
					room_of[c] = ""
				if c == b:
					break
				c += step


func _build_floor() -> void:
	var gm := GridMap.new()
	gm.name = "Floor"
	gm.mesh_library = load("res://assets/dungeon/floor_tiles.tres")
	gm.cell_size = Vector3(CELL, 1.0, CELL)
	gm.cell_center_y = false
	gm.collision_layer = 0
	gm.collision_mask = 0
	add_child(gm)
	for c in grid:
		var tile: int = grid[c]
		# Corridors get a few grates and crosses, rooms keep their own floor.
		if room_of[c] == "" and _rng.randf() < 0.12:
			tile = Floor.GRATE
		gm.set_cell_item(Vector3i(c.x, 0, c.y), tile, [0, 10, 16, 22][_rng.randi_range(0, 3)])
	# One flat, endless floor for physics; the walls keep everyone inside.
	var floor_shape := CollisionShape3D.new()
	var plane := WorldBoundaryShape3D.new()
	floor_shape.shape = plane
	_collision.add_child(floor_shape)
	# The navigation mesh only gets the floor cells (no wall tops).
	var faces := PackedVector3Array()
	for c in grid:
		var o := Vector3(c.x * CELL, 0.0, c.y * CELL)
		var p0 := o
		var p1 := o + Vector3(CELL, 0, 0)
		var p2 := o + Vector3(CELL, 0, CELL)
		var p3 := o + Vector3(0, 0, CELL)
		faces.append_array([p0, p1, p2, p0, p2, p3])
		faces.append_array([p0, p2, p1, p0, p3, p2])
	_nav_source.add_faces(faces, Transform3D.IDENTITY)


func _build_walls_and_ceiling() -> void:
	var dirs := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
	var solid_done: Dictionary = {}
	for c in grid:
		for d in dirs:
			var n: Vector2i = c + d
			if grid.has(n):
				continue
			# Wall quad on the border between floor cell c and solid cell n, facing into c.
			var center := cell_center(c) + Vector3(d.x, 0, d.y) * CELL * 0.5
			var facing := -Vector3(d.x, 0, d.y)
			var basis := Basis.looking_at(-facing, Vector3.UP)  # quad front (+Z) faces "facing"
			var roll := _rng.randf()
			var tex := "wall_plain"
			if roll < 0.18:
				tex = "wall_chains"
			elif roll < 0.26:
				tex = "wall_window"
			for level in range(int(WALL_HEIGHT / CELL)):
				var t := tex if level == 0 else "wall_plain"
				if not _wall_quads.has(t):
					_wall_quads[t] = []
				_wall_quads[t].append(Transform3D(basis, center + Vector3(0, CELL * 0.5 + level * CELL, 0)))
			if not solid_done.has(n):
				solid_done[n] = true
				var shape := CollisionShape3D.new()
				var box := BoxShape3D.new()
				box.size = Vector3(CELL, WALL_HEIGHT + 2.0, CELL)
				shape.shape = box
				shape.position = cell_center(n) + Vector3(0, WALL_HEIGHT * 0.5, 0)
				_collision.add_child(shape)
	for tex_name in _wall_quads:
		var mat := StandardMaterial3D.new()
		mat.albedo_texture = load("res://assets/dungeon/textures/%s.webp" % tex_name)
		mat.roughness = 0.92
		mat.albedo_color = Color(0.82, 0.8, 0.8)
		mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		var quad := QuadMesh.new()
		quad.size = Vector2(CELL, CELL)
		quad.material = mat
		_add_multimesh("Walls_" + tex_name, quad, _wall_quads[tex_name])
	# Ceiling: dark stone, facing down.
	var ceil_mat := StandardMaterial3D.new()
	ceil_mat.albedo_texture = load("res://assets/dungeon/textures/floor_plain.webp")
	ceil_mat.albedo_color = Color(0.35, 0.33, 0.32)
	ceil_mat.roughness = 1.0
	var ceil_mesh := PlaneMesh.new()
	ceil_mesh.size = Vector2(CELL, CELL)
	ceil_mesh.flip_faces = true
	ceil_mesh.material = ceil_mat
	var xforms: Array = []
	for c in grid:
		xforms.append(Transform3D(Basis.IDENTITY, cell_center(c) + Vector3(0, WALL_HEIGHT, 0)))
	_add_multimesh("Ceiling", ceil_mesh, xforms)


func _add_multimesh(node_name: String, mesh: Mesh, xforms: Array) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = xforms.size()
	for i in xforms.size():
		mm.set_instance_transform(i, xforms[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.name = node_name
	mmi.multimesh = mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
	add_child(mmi)


# ------------------------------------------------------------------ props

## Places a prop scene from models/props. With collide = true it gets a box
## collider (sized from its meshes) and blocks the demons' NavMesh.
func add_prop(prop: String, pos: Vector3, yaw: float = 0.0, scale_f: float = 1.0, collide: bool = true) -> Node3D:
	var ps := load(PROPS % prop) as PackedScene
	if ps == null:
		push_warning("Missing prop " + prop)
		return null
	var node := ps.instantiate() as Node3D
	_prop_root.add_child(node)
	node.position = pos
	node.rotation.y = yaw
	node.scale = Vector3.ONE * scale_f
	if collide:
		var bb := _local_aabb(node)
		if bb.size.length() > 0.05:
			var body := StaticBody3D.new()
			body.collision_layer = 1
			body.collision_mask = 0
			var shape := CollisionShape3D.new()
			var box := BoxShape3D.new()
			box.size = bb.size * 0.85
			shape.shape = box
			shape.position = bb.get_center()
			body.add_child(shape)
			node.add_child(body)
			# Footprint on the NavMesh (in world space).
			var corners := PackedVector3Array()
			var hx := bb.size.x * 0.5
			var hz := bb.size.z * 0.5
			for k in [Vector3(-hx, 0, -hz), Vector3(hx, 0, -hz), Vector3(hx, 0, hz), Vector3(-hx, 0, hz)]:
				corners.append(node.global_transform * (bb.get_center() * Vector3(1, 0, 1) + k))
			_nav_source.add_projected_obstruction(corners, -0.5, bb.end.y * scale_f + 1.0, false)
	return node


func _local_aabb(root: Node3D) -> AABB:
	var result := AABB()
	var first := true
	var inv := root.global_transform.affine_inverse()
	for m in root.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		var bb := (inv * mi.global_transform) * mi.get_aabb()
		if first:
			result = bb
			first = false
		else:
			result = result.merge(bb)
	return result


## A torch on the wall at cell c, on the side towards direction d (a solid neighbour).
func _wall_torch(c: Vector2i, d: Vector2i, shadows: bool) -> void:
	var facing := -Vector3(d.x, 0, d.y)
	var pos := cell_center(c) + Vector3(d.x, 0, d.y) * (CELL * 0.5 - 0.22) + Vector3(0, 1.9, 0)
	var torch := add_prop("wall_torch", pos, atan2(facing.x, facing.z), 1.0, false)
	if torch == null:
		return
	torch.set_script(load("res://fps/scripts/fps_torch.gd"))
	var light := torch.get_node_or_null("Light") as OmniLight3D
	if light:
		light.position = Vector3(0, 1.2, 0.25)
		light.light_color = Color(1.0, 0.5, 0.18)
		light.omni_range = 9.0
		light.omni_attenuation = 1.6
		light.shadow_enabled = shadows
		light.shadow_bias = 0.08
		light.light_volumetric_fog_energy = 2.5
		light.distance_fade_enabled = true
		light.distance_fade_begin = 30.0
		light.distance_fade_length = 10.0
		torch.set("base_energy", 2.4)
		torch.call("setup")


func _decorate() -> void:
	var dirs := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
	# Torches: every few wall cells, a third of them throw shadows.
	var keys := grid.keys()
	keys.sort()
	var torch_count := 0
	for c in keys:
		var room: String = room_of[c]
		var chance := 0.16 if room != "" else 0.1
		# A few dead dark spots: no torches in the well room and half of the prison.
		if room == "well_room" or (room == "prison" and c.y < 19):
			chance = 0.0
		if _rng.randf() > chance:
			continue
		var walls: Array = []
		for d in dirs:
			if not grid.has(c + d):
				walls.append(d)
		if walls.is_empty():
			continue
		torch_count += 1
		_wall_torch(c, walls[_rng.randi() % walls.size()], torch_count % 3 == 0)

	# --- Crypt (start)
	player_start = room_point("crypt", 0.5, 0.65)
	add_prop("standing_coffin", room_point("crypt", 0.1, 0.12), 0.4)
	add_prop("standing_coffin", room_point("crypt", 0.9, 0.12), -0.4)
	add_prop("candles", room_point("crypt", 0.85, 0.85), 0.0, 1.0, false)
	add_prop("skeleton_pile", room_point("crypt", 0.15, 0.85), 1.0, 1.0, false)
	add_prop("weapon_rack", room_point("crypt", 0.95, 0.5) - Vector3(0.6, 0, 0), -PI * 0.5)
	pickup_spots.append(["shells", room_point("crypt", 0.8, 0.5)])

	# --- Prison: cages, shackles, darkness
	for i in 3:
		add_prop("cage", room_point("prison", 0.18, 0.15 + i * 0.3), _rng.randf() * TAU)
	add_prop("shackles", room_point("prison", 0.9, 0.3), 0.0, 1.0, false)
	add_prop("shackles", room_point("prison", 0.9, 0.7), 0.0, 1.0, false)
	add_prop("big_skeleton_pile", room_point("prison", 0.6, 0.5), 0.3)
	add_prop("wall_grate", room_point("prison", 0.98, 0.5) - Vector3(0.3, 0, 0), -PI * 0.5, 1.0, false)
	add_prop("small_campfire", room_point("prison", 0.6, 0.85), 0.0, 1.0)
	patrol_spawns.append(["imp", room_point("prison", 0.5, 0.3)])
	patrol_spawns.append(["minion", room_point("prison", 0.7, 0.6)])
	pickup_spots.append(["health", room_point("prison", 0.85, 0.12)])

	# --- Torch hall: rows of pillars, standing torches
	for i in 4:
		var fx := 0.2 + i * 0.2
		add_prop("pillar", room_point("torch_hall", fx, 0.25), 0.0, 0.9)
		add_prop("pillar", room_point("torch_hall", fx, 0.75), 0.0, 0.9)
	add_prop("standing_torch", room_point("torch_hall", 0.08, 0.5), 0.0, 1.0)
	add_prop("standing_torch", room_point("torch_hall", 0.92, 0.5), 0.0, 1.0)
	add_prop("barrels", room_point("torch_hall", 0.06, 0.1), 0.5)
	add_prop("crates", room_point("torch_hall", 0.94, 0.9), 0.2)
	add_prop("jars", room_point("torch_hall", 0.06, 0.92), 0.0, 1.0)
	patrol_spawns.append(["minion", room_point("torch_hall", 0.5, 0.5)])
	patrol_spawns.append(["imp", room_point("torch_hall", 0.75, 0.4)])
	pickup_spots.append(["shells", room_point("torch_hall", 0.5, 0.1)])
	wave_spawns.append(room_point("torch_hall", 0.9, 0.2))

	# --- Ossuary: bones everywhere
	add_prop("big_skeleton_pile", room_point("ossuary", 0.3, 0.3), 0.0)
	add_prop("big_skeleton_pile", room_point("ossuary", 0.7, 0.7), 2.0)
	add_prop("skeleton_pile", room_point("ossuary", 0.75, 0.2), 1.0, 1.0, false)
	add_prop("skeleton_pile", room_point("ossuary", 0.2, 0.8), 2.5, 1.0, false)
	add_prop("skull_lamp", room_point("ossuary", 0.5, 0.5), 0.0)
	add_prop("spike_tree", room_point("ossuary", 0.85, 0.5), 0.0)
	add_prop("standing_coffin", room_point("ossuary", 0.1, 0.5) , PI * 0.5)
	patrol_spawns.append(["gargoyle", room_point("ossuary", 0.5, 0.3)])
	pickup_spots.append(["health", room_point("ossuary", 0.88, 0.88)])
	pickup_spots.append(["shells", room_point("ossuary", 0.12, 0.12)])
	wave_spawns.append(room_point("ossuary", 0.5, 0.85))

	# --- Ritual chamber (the big arena): demon seal, ring of big pillars, throne
	var seal_center := room_point("ritual", 0.5, 0.5)
	_add_seal(seal_center)
	boss_spawn = room_point("ritual", 0.5, 0.18)
	for i in 8:
		var a := TAU * i / 8.0
		add_prop("big_pillar", seal_center + Vector3(cos(a) * 11.0, 0, sin(a) * 9.5), a, 0.7)
	add_prop("throne", room_point("ritual", 0.5, 0.05) + Vector3(0, 0, 0.8), 0.0)
	add_prop("fire_pit", seal_center + Vector3(-6.0, 0, 0), 0.0)
	add_prop("fire_pit", seal_center + Vector3(6.0, 0, 0), 0.0)
	add_prop("lava_wall", room_point("ritual", 0.02, 0.3) + Vector3(0.3, 0, 0), PI * 0.5, 1.0, false)
	add_prop("lava_wall", room_point("ritual", 0.98, 0.7) - Vector3(0.3, 0, 0), -PI * 0.5, 1.0, false)
	add_prop("dragon_pillar", room_point("ritual", 0.08, 0.92), 0.8)
	add_prop("dragon_pillar", room_point("ritual", 0.92, 0.92), -0.8)
	add_prop("rune_stone", room_point("ritual", 0.85, 0.15), 0.4)
	add_prop("rock_pile", room_point("ritual", 0.15, 0.2), 0.0, 1.0, false)
	patrol_spawns.append(["hero", room_point("ritual", 0.3, 0.6)])
	patrol_spawns.append(["imp", room_point("ritual", 0.7, 0.4)])
	pickup_spots.append(["shells", room_point("ritual", 0.08, 0.5)])
	pickup_spots.append(["shells", room_point("ritual", 0.92, 0.5)])
	pickup_spots.append(["health", room_point("ritual", 0.5, 0.92)])
	wave_spawns.append(room_point("ritual", 0.2, 0.15))
	wave_spawns.append(room_point("ritual", 0.8, 0.85))

	# --- Shrine: altar, candles, open treasure
	add_prop("altar_with_book", room_point("shrine", 0.5, 0.3), 0.0)
	add_prop("candles", room_point("shrine", 0.3, 0.25), 0.0, 1.0, false)
	add_prop("candles", room_point("shrine", 0.7, 0.25), 0.0, 1.0, false)
	add_prop("open_treasure", room_point("shrine", 0.85, 0.85), -0.6)
	add_prop("broken_pillar", room_point("shrine", 0.15, 0.8), 0.3)
	patrol_spawns.append(["minion", room_point("shrine", 0.5, 0.6)])
	pickup_spots.append(["health", room_point("shrine", 0.5, 0.45)])
	pickup_spots.append(["shells", room_point("shrine", 0.85, 0.65)])
	wave_spawns.append(room_point("shrine", 0.2, 0.2))

	# --- Well room: pitch dark, a well and a single campfire
	add_prop("well", room_point("well_room", 0.5, 0.5), 0.0)
	add_prop("broken_wall", room_point("well_room", 0.15, 0.15), 0.8)
	add_prop("rock_pile", room_point("well_room", 0.8, 0.2), 0.0, 1.0, false)
	patrol_spawns.append(["imp", room_point("well_room", 0.3, 0.7)])
	pickup_spots.append(["shells", room_point("well_room", 0.85, 0.85)])
	wave_spawns.append(room_point("well_room", 0.2, 0.8))

	# --- Corridors: a bit of clutter and some candles
	add_prop("barrels", cell_center(Vector2i(19, 21)) + Vector3(0.9, 0, 0), 0.3)
	add_prop("candles", cell_center(Vector2i(10, 32)) + Vector3(0, 0, -1.0), 0.0, 0.8, false)
	add_prop("crates", cell_center(Vector2i(38, 22)) + Vector3(0.7, 0, 0), 1.2)
	add_prop("skeleton_pile", cell_center(Vector2i(5, 11)), 0.4, 1.0, false)
	add_prop("jars", cell_center(Vector2i(14, 19)) + Vector3(0, 0, 0.9), 0.0)
	pickup_spots.append(["health", cell_center(Vector2i(38, 20))])

	# Portals where the waves come out.
	for p in wave_spawns:
		var portal := add_prop("portal", p, _rng.randf() * TAU, 0.7, false)
		if portal:
			portal.add_to_group("fps_portal")


func _add_seal(center: Vector3) -> void:
	var mi := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(12, 12)
	var mat := StandardMaterial3D.new()
	var tex := load("res://assets/dungeon/textures/floor_demon_seal.webp")
	mat.albedo_texture = tex
	mat.emission_enabled = true
	mat.emission_texture = tex
	mat.emission = Color(0.9, 0.1, 0.05)
	mat.emission_energy_multiplier = 0.35
	mat.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
	mat.roughness = 0.85
	plane.material = mat
	mi.mesh = plane
	mi.name = "DemonSeal"
	add_child(mi)
	mi.position = center + Vector3(0, 0.02, 0)
	var glow := OmniLight3D.new()
	glow.light_color = Color(1.0, 0.12, 0.05)
	glow.light_energy = 1.4
	glow.omni_range = 10.0
	glow.light_volumetric_fog_energy = 3.0
	glow.position = center + Vector3(0, 0.6, 0)
	glow.name = "SealGlow"
	add_child(glow)


func _bake_navigation() -> void:
	var nm := NavigationMesh.new()
	nm.agent_radius = 0.5
	nm.agent_height = 2.0
	nm.agent_max_climb = 0.25
	nm.cell_size = 0.25
	nm.cell_height = 0.25
	NavigationServer3D.bake_from_source_geometry_data(nm, _nav_source)
	nav_region = NavigationRegion3D.new()
	nav_region.name = "NavigationRegion3D"
	nav_region.navigation_mesh = nm
	add_child(nav_region)
	print("[FPS] Level built: %d floor cells, %d nav polygons" % [grid.size(), nm.get_polygon_count()])
