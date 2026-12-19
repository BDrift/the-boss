class_name FpsPickup
extends Area3D
## Ammo (shotgun shells) or health. Glows faintly so it can be found in the
## dark, bobs and turns, and is taken by walking into it.

@export_enum("shells", "health") var kind: String = "shells"
@export var amount: float = 8.0
## Seconds until a dropped pickup disappears (0 = stays).
@export var lifetime: float = 0.0

var _visual: Node3D
var _time := 0.0


func _ready() -> void:
	collision_layer = 8
	collision_mask = 2
	monitoring = true
	var shape := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = 0.8
	shape.shape = sphere
	shape.position.y = 0.5
	add_child(shape)
	body_entered.connect(_on_body)
	_visual = Node3D.new()
	_visual.position.y = 0.45
	add_child(_visual)
	_time = randf() * 5.0
	var light := OmniLight3D.new()
	light.omni_range = 2.6
	light.light_energy = 0.7
	light.position.y = 0.5
	add_child(light)
	if kind == "shells":
		light.light_color = Color(1.0, 0.7, 0.3)
		_build_shells()
	else:
		light.light_color = Color(0.3, 1.0, 0.6)
		_build_health()


func _mat(c: Color, emit: float = 0.0, metal: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.metallic = metal
	m.roughness = 0.5
	if emit > 0.0:
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = emit
	return m


func _build_shells() -> void:
	var box := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.36, 0.14, 0.22)
	box.mesh = bm
	box.material_override = _mat(Color(0.2, 0.17, 0.12))
	_visual.add_child(box)
	var red := _mat(Color(0.7, 0.08, 0.05), 0.3)
	var brass := _mat(Color(0.85, 0.65, 0.3), 0.6, 0.8)
	for i in 4:
		var shell := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.035
		cm.bottom_radius = 0.035
		cm.height = 0.14
		shell.mesh = cm
		shell.material_override = red
		shell.position = Vector3(-0.12 + i * 0.08, 0.13, 0)
		_visual.add_child(shell)
		var cap := MeshInstance3D.new()
		var cc := CylinderMesh.new()
		cc.top_radius = 0.037
		cc.bottom_radius = 0.037
		cc.height = 0.035
		cap.mesh = cc
		cap.material_override = brass
		cap.position = shell.position - Vector3(0, 0.07, 0)
		_visual.add_child(cap)


func _build_health() -> void:
	var glass := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.07
	cm.bottom_radius = 0.12
	cm.height = 0.3
	glass.mesh = cm
	glass.material_override = _mat(Color(0.25, 1.0, 0.55), 2.5)
	_visual.add_child(glass)
	var neck := MeshInstance3D.new()
	var nm := CylinderMesh.new()
	nm.top_radius = 0.04
	nm.bottom_radius = 0.04
	nm.height = 0.12
	neck.mesh = nm
	neck.position.y = 0.2
	neck.material_override = _mat(Color(0.3, 0.2, 0.12))
	_visual.add_child(neck)


func _process(delta: float) -> void:
	_time += delta
	_visual.rotation.y += delta * 1.4
	_visual.position.y = 0.45 + sin(_time * 2.2) * 0.07
	# Standing on it while full: take it as soon as it is needed.
	if Engine.get_process_frames() % 20 == 0:
		for b in get_overlapping_bodies():
			_on_body(b)
	if lifetime > 0.0:
		lifetime -= delta
		if lifetime < 4.0:
			_visual.visible = fmod(lifetime, 0.3) > 0.12
		if lifetime <= 0.0:
			queue_free()


func _on_body(body: Node) -> void:
	if is_queued_for_deletion() or not (body is FpsPlayer):
		return
	var p := body as FpsPlayer
	if p.is_dead:
		return
	var taken := false
	if kind == "shells":
		taken = p.add_shells(int(amount))
	else:
		taken = p.heal(amount)
	if taken:
		FpsSfx.play_2d(p, "pickup", -4.0, 1.0 if kind == "shells" else 1.3)
		var hud := get_tree().get_first_node_in_group("fps_hud")
		if hud:
			hud.call("toast", ("+%d SHELLS" % int(amount)) if kind == "shells" else ("+%d HEALTH" % int(amount)))
		queue_free()
