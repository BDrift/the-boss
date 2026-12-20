class_name FpsFx
extends RefCounted
## Small one-shot effects: sparks and dust where pellets hit stone, dark demon
## blood where they hit flesh, bullet marks, smoke from the barrel and the
## spent shotgun shells. Everything removes itself.

static var _mats: Dictionary = {}
static var _marks: Array = []
const MAX_MARKS := 80


static func _mat(key: String) -> StandardMaterial3D:
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	match key:
		"spark":
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			m.albedo_color = Color(1.0, 0.75, 0.35)
			m.emission_enabled = true
			m.emission = Color(1.0, 0.55, 0.15)
			m.emission_energy_multiplier = 6.0
			m.vertex_color_use_as_albedo = true
		"dust":
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.albedo_color = Color(0.35, 0.32, 0.3, 0.35)
			m.vertex_color_use_as_albedo = true
			m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		"blood":
			m.albedo_color = Color(0.22, 0.01, 0.01)
			m.roughness = 0.3
			m.metallic_specular = 0.8
			m.vertex_color_use_as_albedo = true
		"mark":
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.albedo_color = Color(0.02, 0.02, 0.02, 0.9)
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		"blood_mark":
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.albedo_color = Color(0.18, 0.0, 0.0, 0.9)
			m.roughness = 0.2
		"shell":
			m.albedo_color = Color(0.55, 0.06, 0.04)
			m.roughness = 0.45
		"brass":
			m.albedo_color = Color(0.75, 0.55, 0.25)
			m.metallic = 0.9
			m.roughness = 0.3
		"smoke":
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.albedo_color = Color(0.6, 0.6, 0.6, 0.18)
			m.vertex_color_use_as_albedo = true
			m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	if key in ["dust", "smoke", "mark", "blood_mark"]:
		m.albedo_texture = _soft_tex(key == "blood_mark")
	_mats[key] = m
	return m


## A round soft spot (or a ragged splat) so smoke, dust and marks are not squares.
static func _soft_tex(ragged: bool) -> Texture2D:
	var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7 if ragged else 3
	var lobes: Array = []
	for i in 7:
		lobes.append([rng.randf() * TAU, rng.randf_range(0.15, 0.4)])
	for y in 64:
		for x in 64:
			var d := Vector2(x - 31.5, y - 31.5) / 32.0
			var r := d.length()
			if ragged:
				var ang := atan2(d.y, d.x)
				var edge := 0.55
				for l in lobes:
					edge += l[1] * maxf(cos(ang - l[0]), 0.0) ** 6
				r /= edge
			var a := clampf(1.0 - r, 0.0, 1.0)
			a = a * a * (3.0 - 2.0 * a)
			img.set_pixel(x, y, Color(1, 1, 1, a))
	return ImageTexture.create_from_image(img)


static func _burst(parent: Node, pos: Vector3, normal: Vector3, amount: int, mesh: Mesh,
		speed: Vector2, spread: float, gravity: float, life: float, color_ramp: Gradient = null,
		scale_curve: Curve = null) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.emitting = false
	p.amount = amount
	p.lifetime = life
	p.explosiveness = 1.0
	p.randomness = 0.6
	p.mesh = mesh
	p.direction = Vector3.UP
	p.spread = spread
	p.initial_velocity_min = speed.x
	p.initial_velocity_max = speed.y
	p.gravity = Vector3(0, -gravity, 0)
	p.damping_min = 1.0
	p.damping_max = 3.0
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.3
	if color_ramp:
		p.color_ramp = color_ramp
	if scale_curve:
		p.scale_amount_curve = scale_curve
	p.local_coords = false
	parent.add_child(p)
	p.global_position = pos
	if normal.length() > 0.01:
		var up := normal.normalized()
		var side := up.cross(Vector3.FORWARD)
		if side.length() < 0.01:
			side = up.cross(Vector3.RIGHT)
		p.global_basis = Basis(side.normalized(), up, side.normalized().cross(up)).orthonormalized()
	p.emitting = true
	p.finished.connect(p.queue_free)
	return p


static func sparks(parent: Node, pos: Vector3, normal: Vector3) -> void:
	var box := BoxMesh.new()
	box.size = Vector3(0.012, 0.07, 0.012)
	box.material = _mat("spark")
	var ramp := Gradient.new()
	ramp.set_color(0, Color(1, 0.9, 0.6))
	ramp.set_color(1, Color(0.6, 0.1, 0.0))
	var p := _burst(parent, pos, normal, 6, box, Vector2(2.5, 6.0), 50.0, 9.8, 0.3, ramp)
	p.set_particle_flag(CPUParticles3D.PARTICLE_FLAG_ALIGN_Y_TO_VELOCITY, true)
	var quad := QuadMesh.new()
	quad.size = Vector2(0.35, 0.35)
	quad.material = _mat("dust")
	var fade := Gradient.new()
	fade.set_color(0, Color(1, 1, 1, 0.5))
	fade.set_color(1, Color(1, 1, 1, 0.0))
	var grow := Curve.new()
	grow.add_point(Vector2(0, 0.4))
	grow.add_point(Vector2(1, 1.6))
	_burst(parent, pos, normal, 4, quad, Vector2(0.3, 1.2), 40.0, -0.2, 1.2, fade, grow)
	# A short spark light: makes the hit spot pop in the dark.
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.6, 0.25)
	light.light_energy = 1.2
	light.omni_range = 2.5
	parent.add_child(light)
	light.global_position = pos + normal * 0.2
	var tw := light.create_tween()
	tw.tween_property(light, "light_energy", 0.0, 0.12)
	tw.tween_callback(light.queue_free)


static func blood(parent: Node, pos: Vector3, dir: Vector3, amount: int = 14) -> void:
	var sphere := SphereMesh.new()
	sphere.radius = 0.035
	sphere.height = 0.07
	sphere.radial_segments = 6
	sphere.rings = 3
	sphere.material = _mat("blood")
	var ramp := Gradient.new()
	ramp.set_color(0, Color(0.5, 0.03, 0.02))
	ramp.set_color(1, Color(0.15, 0.0, 0.0))
	_burst(parent, pos, dir, amount, sphere, Vector2(1.5, 5.5), 35.0, 12.0, 0.7, ramp)


static func _add_mark(parent: Node, pos: Vector3, normal: Vector3, size: float, mat_key: String) -> void:
	var mi := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(size, size)
	mi.mesh = quad
	mi.material_override = _mat(mat_key)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	var n := normal.normalized()
	mi.global_position = pos + n * 0.012
	var up := Vector3.UP if absf(n.y) < 0.95 else Vector3.FORWARD
	mi.look_at(mi.global_position - n, up)
	mi.rotate_object_local(Vector3.FORWARD, randf() * TAU)
	_marks.append(mi)
	while _marks.size() > MAX_MARKS:
		var old: Variant = _marks.pop_front()
		if is_instance_valid(old):
			old.queue_free()


static func bullet_mark(parent: Node, pos: Vector3, normal: Vector3) -> void:
	_add_mark(parent, pos, normal, randf_range(0.05, 0.08), "mark")


static func blood_splat(parent: Node, pos: Vector3, normal: Vector3) -> void:
	_add_mark(parent, pos, normal, randf_range(0.5, 1.1), "blood_mark")


static func muzzle_smoke(parent: Node, pos: Vector3, dir: Vector3) -> void:
	var quad := QuadMesh.new()
	quad.size = Vector2(0.25, 0.25)
	quad.material = _mat("smoke")
	var fade := Gradient.new()
	fade.set_color(0, Color(1, 1, 1, 0.45))
	fade.set_color(1, Color(1, 1, 1, 0.0))
	var grow := Curve.new()
	grow.add_point(Vector2(0, 0.5))
	grow.add_point(Vector2(1, 2.5))
	_burst(parent, pos, dir, 6, quad, Vector2(0.4, 1.6), 20.0, -0.4, 1.4, fade, grow)


## A spent red shotgun shell that flies out to the right, bounces and stays a while.
static func eject_shell(parent: Node, pos: Vector3, basis: Basis) -> void:
	var body := RigidBody3D.new()
	body.collision_layer = 0
	body.collision_mask = 1
	body.mass = 0.05
	var shape := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = 0.012
	cyl.height = 0.07
	shape.shape = cyl
	body.add_child(shape)
	var hull := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.012
	cm.bottom_radius = 0.012
	cm.height = 0.055
	cm.radial_segments = 8
	cm.material = _mat("shell")
	hull.mesh = cm
	hull.position.y = 0.008
	body.add_child(hull)
	var cap := MeshInstance3D.new()
	var capm := CylinderMesh.new()
	capm.top_radius = 0.013
	capm.bottom_radius = 0.013
	capm.height = 0.016
	capm.radial_segments = 8
	capm.material = _mat("brass")
	cap.mesh = capm
	cap.position.y = -0.027
	body.add_child(cap)
	parent.add_child(body)
	body.global_position = pos
	body.global_basis = basis * Basis(Vector3.FORWARD, PI * 0.5)
	body.linear_velocity = basis.x * randf_range(2.0, 3.2) + basis.y * randf_range(1.5, 2.5) + basis.z * randf_range(-0.3, 0.6)
	body.angular_velocity = Vector3(randf_range(-20, 20), randf_range(-20, 20), randf_range(-20, 20))
	var t := body.get_tree().create_timer(12.0)
	t.timeout.connect(func() -> void:
		if is_instance_valid(body):
			body.queue_free())
