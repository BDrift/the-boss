class_name FpsPlayer
extends CharacterBody3D
## First-person player: walk/sprint/jump, mouse look, flashlight, and a heavy
## pump shotgun with recoil, muzzle flash light, smoke, ejected shells,
## sparks/blood on hit and a shell-by-shell reload.
## Everything (camera, gun model, lights) is built in code in _ready.

signal died
signal damaged(amount: float, from_pos: Vector3)
signal hit_confirmed(killed: bool)
signal fired

@export_group("Movement")
@export var walk_speed: float = 4.3
@export var sprint_speed: float = 7.4
@export var accel: float = 11.0
@export var air_accel: float = 2.5
@export var jump_velocity: float = 4.6
@export var gravity: float = 14.0
@export var mouse_sensitivity: float = 0.0022
@export var max_stamina: float = 100.0

@export_group("Health")
@export var max_health: float = 100.0

@export_group("Shotgun")
@export var magazine_size: int = 2
@export var start_reserve: int = 24
@export var max_reserve: int = 48
@export var pellets: int = 10
@export var pellet_damage: float = 13.0
@export var spread_degrees: float = 5.0
@export var fire_interval: float = 0.3
@export var shell_reload_time: float = 0.36
@export var weapon_range: float = 70.0

var health: float
var stamina: float
var mag: int
var reserve: int
var is_dead := false
var is_reloading := false
var sprinting := false
var flashlight_on := true
var kills := 0
## 0..1, how wide the crosshair should be drawn (spread + movement + recoil).
var crosshair_spread := 0.0

var head: Node3D
var camera: Camera3D
var flashlight: SpotLight3D
var weapon_pivot: Node3D
var weapon: Node3D
var pump: Node3D
var muzzle: Node3D
var muzzle_light: OmniLight3D
var muzzle_flash: Node3D
var ejector: Node3D

var _pitch := 0.0
var _recoil_pitch := 0.0
var _recoil_yaw := 0.0
var _kick := 0.0
var _trauma := 0.0
var _fire_cd := 0.0
var _reload_timer := 0.0
var _reload_needs_pump := false
var _reload_phase := 0     # 0 opening, 1 loading shells, 2 closing
var _spent := 0            # fired shells still in the chambers
var barrels_pivot: Node3D

const VIEWMODEL := "res://assets/thirdparty/fps_viewmodel.glb"
var _stamina_wait := 0.0
var _exhausted := false
var _bob_phase := 0.0
var _step_dist := 0.0
var _hurt_timer := 0.0
var _heartbeat_timer := 0.0
var _lower := 0.0          # weapon lowered (sprint / wall)
var _reload_pose := 0.0
var _flash_flicker := 0.0
var _flash_timer := 6.0
var _sway := Vector2.ZERO
var _mouse_delta := Vector2.ZERO
var _was_on_floor := true
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	add_to_group("fps_player")
	_rng.randomize()
	_setup_input()
	collision_layer = 2
	collision_mask = 1 | 4
	floor_snap_length = 0.3
	health = max_health
	stamina = max_stamina
	mag = magazine_size
	reserve = start_reserve
	_build_body()
	_build_weapon()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	var drone := AudioStreamPlayer.new()
	drone.stream = FpsSfx.get_stream("drone")
	drone.volume_db = -11.0
	drone.autoplay = true
	add_child(drone)


static func _setup_input() -> void:
	var keys := {
		"fps_forward": [KEY_W, KEY_UP], "fps_back": [KEY_S, KEY_DOWN],
		"fps_left": [KEY_A, KEY_LEFT], "fps_right": [KEY_D, KEY_RIGHT],
		"fps_sprint": [KEY_SHIFT], "fps_jump": [KEY_SPACE], "fps_reload": [KEY_R],
		"fps_flashlight": [KEY_F], "fps_pause": [KEY_ESCAPE],
	}
	for action in keys:
		if InputMap.has_action(action):
			continue
		InputMap.add_action(action)
		for k in keys[action]:
			var ev := InputEventKey.new()
			ev.physical_keycode = k
			InputMap.action_add_event(action, ev)
	if not InputMap.has_action("fps_fire"):
		InputMap.add_action("fps_fire")
		var mb := InputEventMouseButton.new()
		mb.button_index = MOUSE_BUTTON_LEFT
		InputMap.action_add_event("fps_fire", mb)
	if not InputMap.has_action("fps_fire_both"):
		InputMap.add_action("fps_fire_both")
		var mb2 := InputEventMouseButton.new()
		mb2.button_index = MOUSE_BUTTON_RIGHT
		InputMap.action_add_event("fps_fire_both", mb2)


# ------------------------------------------------------------------ building

func _build_body() -> void:
	var shape := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.4
	cap.height = 1.8
	shape.shape = cap
	shape.position.y = 0.9
	add_child(shape)
	head = Node3D.new()
	head.name = "Head"
	head.position.y = 1.62
	add_child(head)
	camera = Camera3D.new()
	camera.name = "Camera3D"
	camera.fov = 78.0
	camera.near = 0.03
	camera.far = 160.0
	camera.current = true
	head.add_child(camera)
	flashlight = SpotLight3D.new()
	flashlight.name = "Flashlight"
	flashlight.position = Vector3(0.18, -0.12, -0.1)
	flashlight.light_color = Color(0.86, 0.92, 1.0)
	flashlight.light_energy = 5.5
	flashlight.spot_range = 32.0
	flashlight.spot_angle = 24.0
	flashlight.spot_angle_attenuation = 0.9
	flashlight.spot_attenuation = 1.1
	flashlight.shadow_enabled = true
	flashlight.shadow_bias = 0.05
	flashlight.light_volumetric_fog_energy = 0.55
	flashlight.light_cull_mask = 0xFFFFF & ~4
	camera.add_child(flashlight)
	# A faint fill so the gun is never pitch black.
	var fill := OmniLight3D.new()
	fill.light_energy = 0.7
	fill.omni_range = 1.6
	fill.light_color = Color(0.7, 0.75, 0.9)
	fill.position = Vector3(0.2, 0.1, -0.2)
	camera.add_child(fill)


func _metal(c: Color, metallic: float = 0.8, rough: float = 0.4) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.metallic = metallic
	m.roughness = rough
	return m


func _part(parent: Node3D, mesh: Mesh, mat: Material, pos: Vector3, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


func _box(size: Vector3) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = size
	return b


func _cyl(radius: float, length: float, segments: int = 14) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = radius
	c.bottom_radius = radius
	c.height = length
	c.radial_segments = segments
	return c


## The shotgun: a heavy, worn pump-action built from simple shapes.
## The gun points along -Z (forward).
func _build_weapon() -> void:
	weapon_pivot = Node3D.new()
	weapon_pivot.name = "WeaponPivot"
	weapon_pivot.position = Vector3(0.23, -0.25, -0.42)
	camera.add_child(weapon_pivot)
	weapon = Node3D.new()
	weapon.name = "Shotgun"
	weapon_pivot.add_child(weapon)
	if _build_viewmodel():
		weapon_pivot.position = Vector3.ZERO
	else:
		_build_procedural_gun()
	_build_muzzle_fx()


## The double-barrel shotgun with arms (CC0 models from OpenGameArt, posed in
## Blender by tools/blender_fps_viewmodel.py). Its "Eye" marker is placed on
## the camera; the barrels get a hinge so they can break open for reloading.
func _build_viewmodel() -> bool:
	if not ResourceLoader.exists(VIEWMODEL):
		return false
	var ps := load(VIEWMODEL) as PackedScene
	if ps == null:
		return false
	var vm := ps.instantiate() as Node3D
	vm.name = "Viewmodel"
	weapon.add_child(vm)
	vm.rotation.y = PI
	var eye := vm.find_child("Eye", true, false) as Node3D
	var eye_pos := eye.position if eye else Vector3(0, 0.46, -0.42)
	vm.position = -(Basis(Vector3.UP, PI) * eye_pos)
	for m in vm.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		# Own render layer: the flashlight (at the camera) skips it, so the gun
		# and arms are not burnt white; torches and the muzzle flash still light it.
		mi.layers = 4
		if mi.name == "Arms":
			# Grimy, sweaty skin: darker so the flashlight doesn't burn it white.
			var skin := StandardMaterial3D.new()
			skin.albedo_color = Color(0.2, 0.14, 0.11)
			skin.roughness = 0.6
			skin.rim_enabled = true
			skin.rim = 0.25
			mi.material_override = skin
	var barrels := vm.find_child("Cylinder", true, false) as MeshInstance3D
	var inv := weapon.global_transform.affine_inverse()
	if barrels:
		var bb: AABB = (inv * barrels.global_transform) * barrels.get_aabb()
		barrels_pivot = Node3D.new()
		barrels_pivot.name = "Hinge"
		weapon.add_child(barrels_pivot)
		barrels_pivot.position = Vector3(bb.get_center().x, bb.position.y, bb.end.z)
		barrels.reparent(barrels_pivot)
	muzzle = Node3D.new()
	muzzle.name = "Muzzle"
	(barrels_pivot if barrels_pivot else weapon).add_child(muzzle)
	var mz := vm.find_child("Muzzle", true, false) as Node3D
	muzzle.global_position = mz.global_position if mz else camera.global_transform * Vector3(0.2, -0.2, -1.0)
	ejector = Node3D.new()
	weapon.add_child(ejector)
	ejector.position = (barrels_pivot.position if barrels_pivot else Vector3(0.2, -0.2, -0.4)) + Vector3(0, 0.03, -0.03)
	return true


## Fallback gun from simple shapes (used only if the downloaded model is missing).
func _build_procedural_gun() -> void:
	var steel := _metal(Color(0.24, 0.24, 0.26), 0.6, 0.42)
	var dark_steel := _metal(Color(0.13, 0.13, 0.14), 0.55, 0.5)
	var wood := _metal(Color(0.38, 0.19, 0.08), 0.0, 0.6)
	var X := Vector3(PI * 0.5, 0, 0)
	_part(weapon, _box(Vector3(0.065, 0.085, 0.28)), dark_steel, Vector3(0, 0, 0.02))           # receiver
	_part(weapon, _box(Vector3(0.005, 0.03, 0.09)), steel, Vector3(0.034, 0.015, 0.0))          # ejection port
	_part(weapon, _cyl(0.021, 0.62), dark_steel, Vector3(0, 0.022, -0.43), X)                # barrel
	_part(weapon, _cyl(0.017, 0.5), steel, Vector3(0, -0.028, -0.37), X)                    # magazine tube
	_part(weapon, _box(Vector3(0.012, 0.018, 0.02)), steel, Vector3(0, 0.05, -0.72))          # front sight
	_part(weapon, _cyl(0.024, 0.02), dark_steel, Vector3(0, 0.022, -0.735), X)               # muzzle ring
	_part(weapon, _box(Vector3(0.05, 0.11, 0.07)), wood, Vector3(0, -0.07, 0.12), Vector3(-0.35, 0, 0))  # grip
	_part(weapon, _box(Vector3(0.05, 0.085, 0.2)), wood, Vector3(0, -0.07, 0.25), Vector3(0.22, 0, 0))   # stock
	_part(weapon, _box(Vector3(0.04, 0.012, 0.08)), steel, Vector3(0, -0.055, 0.06))         # trigger guard
	pump = Node3D.new()
	pump.name = "Pump"
	pump.position = Vector3(0, -0.03, -0.32)
	weapon.add_child(pump)
	_part(pump, _cyl(0.034, 0.17, 12), wood, Vector3.ZERO, X)
	for i in 4:
		_part(pump, _cyl(0.0355, 0.008, 12), dark_steel, Vector3(0, 0, -0.06 + i * 0.04), X)
	muzzle = Node3D.new()
	muzzle.name = "Muzzle"
	muzzle.position = Vector3(0, 0.022, -0.76)
	weapon.add_child(muzzle)
	ejector = Node3D.new()
	ejector.position = Vector3(0.05, 0.02, 0.0)
	weapon.add_child(ejector)


func _build_muzzle_fx() -> void:
	muzzle_light = OmniLight3D.new()
	muzzle_light.light_color = Color(1.0, 0.68, 0.32)
	muzzle_light.light_energy = 0.0
	muzzle_light.omni_range = 18.0
	muzzle_light.omni_attenuation = 1.4
	muzzle_light.shadow_enabled = true
	muzzle_light.light_volumetric_fog_energy = 4.0
	muzzle_light.position = Vector3(0, 0.05, -0.15)
	muzzle.add_child(muzzle_light)
	# Muzzle flash: a few crossed glowing cards that are shown for a blink.
	muzzle_flash = Node3D.new()
	muzzle_flash.visible = false
	muzzle.add_child(muzzle_flash)
	var grad := Gradient.new()
	grad.set_color(0, Color(1.0, 0.95, 0.75, 1.0))
	grad.add_point(0.35, Color(1.0, 0.6, 0.15, 0.8))
	grad.set_color(grad.get_point_count() - 1, Color(1.0, 0.25, 0.0, 0.0))
	var gtex := GradientTexture2D.new()
	gtex.gradient = grad
	gtex.fill = GradientTexture2D.FILL_RADIAL
	gtex.fill_from = Vector2(0.5, 0.5)
	gtex.fill_to = Vector2(0.5, 0.0)
	gtex.width = 64
	gtex.height = 64
	var fmat := StandardMaterial3D.new()
	fmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	fmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	fmat.albedo_texture = gtex
	fmat.albedo_color = Color(2.5, 2.0, 1.5)
	fmat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var long_quad := QuadMesh.new()
	long_quad.size = Vector2(0.2, 0.55)
	for i in 3:
		var card := _part(muzzle_flash, long_quad, fmat, Vector3(0, 0, -0.22), Vector3(PI * 0.5, 0, i * PI / 3.0))
		card.rotation = Vector3(0, 0, i * PI / 3.0)
		card.rotate_object_local(Vector3.RIGHT, PI * 0.5)
	var front_quad := QuadMesh.new()
	front_quad.size = Vector2(0.32, 0.32)
	_part(muzzle_flash, front_quad, fmat, Vector3(0, 0, -0.04))


# ------------------------------------------------------------------ input

func _unhandled_input(event: InputEvent) -> void:
	if is_dead or get_tree().paused:
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var rel: Vector2 = event.relative
		rotation.y -= rel.x * mouse_sensitivity
		_pitch = clampf(_pitch - rel.y * mouse_sensitivity, deg_to_rad(-88), deg_to_rad(88))
		_mouse_delta += rel
	elif event is InputEventMouseButton and event.pressed and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif event.is_action_pressed("fps_flashlight"):
		flashlight_on = not flashlight_on
		flashlight.visible = flashlight_on
		FpsSfx.play_2d(self, "dry", -8.0, 1.6)
	elif event.is_action_pressed("fps_reload"):
		start_reload()


# ------------------------------------------------------------------ update

func _physics_process(delta: float) -> void:
	if is_dead:
		velocity.x = move_toward(velocity.x, 0, delta * 10)
		velocity.z = move_toward(velocity.z, 0, delta * 10)
		velocity.y -= gravity * delta
		move_and_slide()
		return
	var input := Input.get_vector("fps_left", "fps_right", "fps_forward", "fps_back")
	var wish := (global_basis * Vector3(input.x, 0, input.y))
	wish.y = 0
	wish = wish.normalized() * minf(input.length(), 1.0)
	# Sprint (forward-ish only, needs stamina)
	var want_sprint := Input.is_action_pressed("fps_sprint") and input.y < -0.3 and not _exhausted
	sprinting = want_sprint and stamina > 0.0 and is_on_floor() or (sprinting and want_sprint and not is_on_floor())
	if sprinting and wish.length() > 0.1:
		stamina = maxf(stamina - 24.0 * delta, 0.0)
		_stamina_wait = 0.9
		if stamina <= 0.0:
			_exhausted = true
	else:
		_stamina_wait -= delta
		if _stamina_wait <= 0.0:
			stamina = minf(stamina + 20.0 * delta, max_stamina)
	if _exhausted and stamina > max_stamina * 0.35:
		_exhausted = false
	var speed := sprint_speed if sprinting else walk_speed
	if is_reloading:
		speed *= 0.8
	if _hurt_timer > 0.0:
		speed *= 0.75
	var target := wish * speed
	var a := accel if is_on_floor() else air_accel
	velocity.x = lerpf(velocity.x, target.x, minf(a * delta, 1.0))
	velocity.z = lerpf(velocity.z, target.z, minf(a * delta, 1.0))
	if is_on_floor():
		if Input.is_action_just_pressed("fps_jump"):
			velocity.y = jump_velocity
	else:
		velocity.y -= gravity * delta
	move_and_slide()
	if is_on_floor() and not _was_on_floor:
		FpsSfx.play_2d(self, "step", -2.0, 0.8)
	_was_on_floor = is_on_floor()
	_update_steps(delta)


func _update_steps(delta: float) -> void:
	var hspeed := Vector2(velocity.x, velocity.z).length()
	if not is_on_floor() or hspeed < 0.5:
		return
	_step_dist += hspeed * delta
	var stride := 2.6 if sprinting else 2.0
	if _step_dist >= stride:
		_step_dist = 0.0
		FpsSfx.play_2d(self, "step", -7.0 if not sprinting else -3.0, _rng.randf_range(0.85, 1.1))
		var game := _game()
		if game:
			game.make_noise(global_position, 14.0 if sprinting else 5.0)


func _process(delta: float) -> void:
	if is_dead:
		return
	_fire_cd = maxf(_fire_cd - delta, 0.0)
	_hurt_timer = maxf(_hurt_timer - delta, 0.0)
	if Input.is_action_just_pressed("fps_fire_both") and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and not get_tree().paused:
		try_fire(true)
	if Input.is_action_pressed("fps_fire") and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and not get_tree().paused:
		try_fire()
	_update_reload(delta)
	_update_camera(delta)
	_update_weapon_pose(delta)
	_update_flashlight(delta)
	_update_heartbeat(delta)


func _update_camera(delta: float) -> void:
	_recoil_pitch = lerpf(_recoil_pitch, 0.0, minf(delta * 9.0, 1.0))
	_recoil_yaw = lerpf(_recoil_yaw, 0.0, minf(delta * 9.0, 1.0))
	head.rotation.x = _pitch + _recoil_pitch
	head.rotation.y = _recoil_yaw
	# Head bob
	var hspeed := Vector2(velocity.x, velocity.z).length()
	var bob_amount := clampf(hspeed / sprint_speed, 0.0, 1.0) if is_on_floor() else 0.0
	_bob_phase += delta * (7.0 + hspeed * 0.9) * (1.0 if bob_amount > 0.05 else 0.0)
	var bob := Vector3(sin(_bob_phase) * 0.035, absf(cos(_bob_phase)) * 0.06 - 0.03, 0) * bob_amount
	# Screen shake (trauma squared feels better)
	_trauma = maxf(_trauma - delta * 1.8, 0.0)
	var shake := _trauma * _trauma
	var t := Time.get_ticks_msec() * 0.001
	camera.position = bob + Vector3(sin(t * 47.0), sin(t * 53.0 + 1.3), 0) * shake * 0.06
	camera.rotation.z = sin(t * 39.0) * shake * 0.05 + (-velocity.dot(global_basis.x) * 0.004)
	var target_fov := 84.0 if sprinting and hspeed > 5.0 else 78.0
	camera.fov = lerpf(camera.fov, target_fov, minf(delta * 6.0, 1.0))
	var move_spread := clampf(hspeed / sprint_speed, 0.0, 1.0) * 0.4 + (0.3 if not is_on_floor() else 0.0)
	crosshair_spread = lerpf(crosshair_spread, clampf(move_spread + _kick * 0.9, 0.0, 1.0), minf(delta * 12.0, 1.0))


func _update_weapon_pose(delta: float) -> void:
	_kick = lerpf(_kick, 0.0, minf(delta * 8.0, 1.0))
	# Sway against mouse movement
	_sway = _sway.lerp(_mouse_delta * 0.0009, minf(delta * 10.0, 1.0))
	_mouse_delta = Vector2.ZERO
	# Lower the gun when sprinting or pushed against a wall.
	var lower_target := 0.0
	if sprinting and Vector2(velocity.x, velocity.z).length() > 4.0:
		lower_target = 1.0
	var space := get_world_3d().direct_space_state
	var from := camera.global_position
	var q := PhysicsRayQueryParameters3D.create(from, from - camera.global_basis.z * 0.95, 1)
	var wall := space.intersect_ray(q)
	var wall_push := 0.0
	if wall:
		wall_push = 1.0 - from.distance_to(wall.position) / 0.95
	_lower = lerpf(_lower, lower_target, minf(delta * 8.0, 1.0))
	_reload_pose = lerpf(_reload_pose, 1.0 if is_reloading else 0.0, minf(delta * 10.0, 1.0))
	var hspeed := Vector2(velocity.x, velocity.z).length()
	var bob := clampf(hspeed / sprint_speed, 0.0, 1.0) if is_on_floor() else 0.0
	weapon.position = Vector3(
		-_sway.x * 0.6 + sin(_bob_phase) * 0.012 * bob + _lower * 0.06,
		_sway.y * 0.6 - absf(cos(_bob_phase)) * 0.014 * bob - _lower * 0.1 - _reload_pose * 0.05,
		_kick * 0.16 + wall_push * 0.3)
	weapon.rotation = Vector3(
		_kick * 0.42 - _lower * 0.5 + _reload_pose * 0.25 + wall_push * 0.6,
		_sway.x * 0.8 + _lower * 0.7,
		-_sway.x * 0.5 + _reload_pose * 0.45)
	muzzle_light.light_energy = lerpf(muzzle_light.light_energy, 0.0, minf(delta * 30.0, 1.0))


func _update_flashlight(delta: float) -> void:
	# Now and then the flashlight stutters. Pure atmosphere.
	_flash_timer -= delta
	if _flash_timer <= 0.0:
		_flash_flicker = 0.5
		_flash_timer = _rng.randf_range(12.0, 30.0)
	_flash_flicker = maxf(_flash_flicker - delta, 0.0)
	var on := flashlight_on
	if _flash_flicker > 0.0:
		on = on and sin(_flash_flicker * 60.0) > -0.2
	flashlight.visible = on
	# Flashlight lags a little behind the view: feels heavier.
	flashlight.rotation = flashlight.rotation.lerp(Vector3(_sway.y * 0.6, -_sway.x * 0.6, 0), minf(delta * 8.0, 1.0))


func _update_heartbeat(delta: float) -> void:
	if health > max_health * 0.35:
		return
	_heartbeat_timer -= delta
	if _heartbeat_timer <= 0.0:
		_heartbeat_timer = lerpf(0.55, 1.1, health / (max_health * 0.35))
		FpsSfx.play_2d(self, "heartbeat", -4.0)


# ------------------------------------------------------------------ shooting

func try_fire(both: bool = false) -> void:
	if _fire_cd > 0.0:
		return
	if is_reloading:
		if mag > 0 and _reload_phase == 1:
			_close_breech()
		return
	if mag <= 0:
		_fire_cd = 0.35
		if reserve > 0:
			start_reload()
		else:
			FpsSfx.play_2d(self, "dry", -2.0)
		return
	if sprinting:
		sprinting = false
	var shots := 2 if both and mag >= 2 else 1
	mag -= shots
	_fire_cd = fire_interval * (2.2 if shots == 2 else 1.0)
	_shoot_pellets(shots)
	# Recoil, flash, sound, smoke (both barrels at once kicks like a mule)
	var k := 1.0 if shots == 1 else 1.7
	_recoil_pitch += 0.085 * k
	_pitch = clampf(_pitch + 0.018 * k, deg_to_rad(-88), deg_to_rad(88))
	_recoil_yaw += _rng.randf_range(-0.025, 0.025) * k
	_kick = minf(1.0 * k, 1.5)
	_trauma = minf(_trauma + 0.45 * k, 1.0)
	muzzle_light.light_energy = 14.0 * k
	muzzle_flash.visible = true
	muzzle_flash.rotation.z = _rng.randf() * TAU
	muzzle_flash.scale = Vector3.ONE * _rng.randf_range(0.8, 1.3)
	get_tree().create_timer(0.045).timeout.connect(func() -> void: muzzle_flash.visible = false)
	FpsSfx.play_2d(self, "shotgun", 1.0 + 3.0 * (shots - 1), _rng.randf_range(0.94, 1.04) - 0.08 * (shots - 1))
	FpsFx.muzzle_smoke(get_parent(), muzzle.global_position, -camera.global_basis.z)
	fired.emit()
	var game := _game()
	if game:
		game.make_noise(global_position, 45.0)
	if pump:
		# Procedural pump gun: rack back and forth, eject the shell.
		var tw := create_tween()
		tw.tween_interval(0.26)
		tw.tween_callback(func() -> void: FpsSfx.play_2d(self, "pump", -3.0))
		tw.tween_property(pump, "position:z", -0.2, 0.1).set_ease(Tween.EASE_OUT)
		tw.tween_callback(_eject_shell)
		tw.tween_property(pump, "position:z", -0.32, 0.12).set_ease(Tween.EASE_IN)
	else:
		_spent += shots


func _eject_shell() -> void:
	var b := camera.global_basis
	if pump == null:
		# Break-action: shells pop out backwards over the shoulder.
		b = Basis(b.z * 0.6 + b.x * 0.4, b.y, -b.x).orthonormalized()
	FpsFx.eject_shell(get_parent(), ejector.global_position, b)


func _shoot_pellets(shots: int = 1) -> void:
	var space := get_world_3d().direct_space_state
	var origin := camera.global_position
	var fwd := -camera.global_basis.z
	var right := camera.global_basis.x
	var up := camera.global_basis.y
	var spread := deg_to_rad(spread_degrees * (1.0 + crosshair_spread * 0.8))
	var hits: Dictionary = {}   # demon -> [damage, pos, headshot]
	var parent := get_parent()
	for i in pellets * shots:
		# Pellets spread in a disc; the first one goes dead centre.
		var ang := _rng.randf() * TAU
		var r := sqrt(_rng.randf()) * spread if i > 0 else 0.0
		var dir := (fwd + right * cos(ang) * tan(r) + up * sin(ang) * tan(r)).normalized()
		var q := PhysicsRayQueryParameters3D.create(origin, origin + dir * weapon_range, 1 | 4)
		q.exclude = [get_rid()]
		var res := space.intersect_ray(q)
		if res.is_empty():
			continue
		var col: Object = res.collider
		var pos: Vector3 = res.position
		var dist := origin.distance_to(pos)
		var dmg := pellet_damage * clampf(1.0 - (dist - 8.0) / 40.0, 0.3, 1.0)
		if col is FpsDemon:
			var demon := col as FpsDemon
			var head_hit := demon.is_head_hit(pos)
			if head_hit:
				dmg *= 1.8
			if not hits.has(demon):
				hits[demon] = [0.0, pos, false, 0]
			hits[demon][0] += dmg
			hits[demon][2] = hits[demon][2] or head_hit
			hits[demon][3] += 1
			if i % 2 == 0:
				FpsFx.blood(parent, pos, -dir, 6)
			# Blood on the wall behind the demon.
			var q2 := PhysicsRayQueryParameters3D.create(pos + dir * 0.5, pos + dir * 4.0, 1)
			var back := space.intersect_ray(q2)
			if back and _rng.randf() < 0.35:
				FpsFx.blood_splat(parent, back.position, back.normal)
		else:
			FpsFx.bullet_mark(parent, pos, res.normal)
			if i % 3 == 0:
				FpsFx.sparks(parent, pos, res.normal)
	var any_kill := false
	var any_hit := false
	for demon in hits:
		if not is_instance_valid(demon):
			continue
		var h: Array = hits[demon]
		any_hit = true
		FpsSfx.play_3d(parent, h[1], "flesh", 0.0, _rng.randf_range(0.8, 1.2))
		if demon.take_hit(h[0], h[1], fwd, h[3], h[2]):
			any_kill = true
			kills += 1
	if any_hit:
		hit_confirmed.emit(any_kill)


# ------------------------------------------------------------------ reload

## Break-action reload: open the barrels (spent shells fly out), push shells
## in one by one, snap it shut. Firing while loading closes it early.
func start_reload() -> void:
	if is_reloading or is_dead or mag >= magazine_size or reserve <= 0:
		return
	is_reloading = true
	if pump:
		# Procedural pump gun: shell by shell, no breech.
		_reload_phase = 1
		_reload_needs_pump = mag == 0
		_reload_timer = 0.4 + shell_reload_time
		return
	_reload_phase = 0
	_reload_timer = 0.32
	FpsSfx.play_2d(self, "pump", -4.0, 0.8)
	if barrels_pivot:
		var tw := create_tween()
		tw.tween_property(barrels_pivot, "rotation:x", -0.7, 0.22).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)


func _update_reload(delta: float) -> void:
	if not is_reloading:
		return
	_reload_timer -= delta
	if _reload_timer > 0.0:
		return
	match _reload_phase:
		0:
			# Open: throw out the spent shells.
			for i in _spent:
				_eject_shell()
			_spent = 0
			_reload_phase = 1
			_reload_timer = shell_reload_time
		1:
			mag += 1
			reserve -= 1
			FpsSfx.play_2d(self, "shell_in", -4.0, _rng.randf_range(0.9, 1.1))
			var tw := create_tween()
			tw.tween_property(weapon_pivot, "position:y", weapon_pivot.position.y - 0.02, 0.06)
			tw.tween_property(weapon_pivot, "position:y", weapon_pivot.position.y, 0.12)
			if mag >= magazine_size or reserve <= 0:
				if pump:
					_end_reload()
				else:
					_close_breech()
			else:
				_reload_timer = shell_reload_time
		2:
			_end_reload()


func _close_breech() -> void:
	if pump:
		_end_reload()
		return
	_reload_phase = 2
	_reload_timer = 0.2
	FpsSfx.play_2d(self, "pump", -2.0, 1.25)
	_trauma = minf(_trauma + 0.15, 1.0)
	if barrels_pivot:
		var tw := create_tween()
		tw.tween_property(barrels_pivot, "rotation:x", 0.0, 0.12).set_ease(Tween.EASE_IN)


func _end_reload() -> void:
	is_reloading = false
	_reload_phase = 0
	if _reload_needs_pump and pump:
		_reload_needs_pump = false
		_fire_cd = 0.45
		var tw := create_tween()
		tw.tween_interval(0.12)
		tw.tween_callback(func() -> void: FpsSfx.play_2d(self, "pump", -3.0))
		tw.tween_property(pump, "position:z", -0.2, 0.1)
		tw.tween_property(pump, "position:z", -0.32, 0.12)
	else:
		_fire_cd = 0.12


# ------------------------------------------------------------------ health

func take_damage(amount: float, from_pos: Vector3) -> void:
	if is_dead:
		return
	health -= amount
	_hurt_timer = 0.35
	_trauma = minf(_trauma + 0.35 + amount * 0.012, 1.0)
	# Knock the view a little away from the hit.
	var away := (global_position - from_pos)
	away.y = 0
	if away.length() > 0.01:
		velocity += away.normalized() * minf(amount * 0.25, 6.0)
	_recoil_pitch -= 0.06
	FpsSfx.play_2d(self, "hurt", -1.0, _rng.randf_range(0.85, 1.05))
	damaged.emit(amount, from_pos)
	if health <= 0.0:
		health = 0.0
		_die()


func heal(amount: float) -> bool:
	if health >= max_health:
		return false
	health = minf(health + amount, max_health)
	return true


func add_shells(amount: int) -> bool:
	if reserve >= max_reserve:
		return false
	reserve = mini(reserve + amount, max_reserve)
	return true


func _die() -> void:
	is_dead = true
	is_reloading = false
	weapon_pivot.visible = false
	var tw := create_tween().set_parallel(true)
	tw.tween_property(head, "position:y", 0.35, 0.7).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_BOUNCE)
	tw.tween_property(head, "rotation:z", 1.2, 0.8)
	tw.tween_property(flashlight, "light_energy", 0.8, 1.5)
	died.emit()


func _game() -> Node:
	return get_tree().get_first_node_in_group("fps_game")
