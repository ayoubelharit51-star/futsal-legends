class_name FutsalBall
extends RigidBody3D

const BALL_RADIUS: float = 0.19
const BALL_MODEL_PATH: String = "res://assets/models/ball.glb"

var visual_root: Node3D
var shadow_disc: MeshInstance3D

func _ready() -> void:
	mass = 0.43
	gravity_scale = 1.35
	linear_damp = 0.65
	angular_damp = 1.20
	continuous_cd = true
	axis_lock_angular_x = true
	axis_lock_angular_y = true
	axis_lock_angular_z = true
	collision_layer = 2
	collision_mask = 1 | 4

	var phys: PhysicsMaterial = PhysicsMaterial.new()
	phys.bounce = 0.38
	phys.friction = 0.72
	physics_material_override = phys

	var col: CollisionShape3D = CollisionShape3D.new()
	var sph: SphereShape3D = SphereShape3D.new()
	sph.radius = BALL_RADIUS
	col.shape = sph
	add_child(col)

	_build_shadow()
	_build_visual()

func _build_shadow() -> void:
	shadow_disc = MeshInstance3D.new()
	var disc: CylinderMesh = CylinderMesh.new()
	disc.top_radius = 0.21
	disc.bottom_radius = 0.21
	disc.height = 0.008
	shadow_disc.mesh = disc
	var s_mat: StandardMaterial3D = StandardMaterial3D.new()
	s_mat.albedo_color = Color(0.0, 0.0, 0.0, 0.34)
	s_mat.transparency = StandardMaterial3D.TRANSPARENCY_ALPHA
	shadow_disc.material_override = s_mat
	shadow_disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(shadow_disc)

func _build_visual() -> void:
	visual_root = Node3D.new()
	add_child(visual_root)

	var loaded_ok: bool = false
	if ResourceLoader.exists(BALL_MODEL_PATH):
		var res: Resource = load(BALL_MODEL_PATH)
		if res is PackedScene:
			var scene: PackedScene = res as PackedScene
			var inst: Node = scene.instantiate()
			if inst is Node3D:
				var model: Node3D = inst as Node3D
				visual_root.add_child(model)
				_fit_model(model, BALL_RADIUS * 2.0)
				loaded_ok = true

	if not loaded_ok:
		var fallback: MeshInstance3D = MeshInstance3D.new()
		var sm: SphereMesh = SphereMesh.new()
		sm.radius = BALL_RADIUS
		sm.height = BALL_RADIUS * 2.0
		fallback.mesh = sm
		var mat: StandardMaterial3D = StandardMaterial3D.new()
		mat.albedo_color = Color(0.96, 0.96, 0.98)
		mat.roughness = 0.35
		fallback.material_override = mat
		fallback.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		visual_root.add_child(fallback)

func _fit_model(model_root: Node3D, target_diameter: float) -> void:
	var meshes: Array[MeshInstance3D] = []
	_collect_meshes(model_root, meshes)
	if meshes.is_empty():
		return
	var combined: AABB = AABB()
	var first: bool = true
	for m: MeshInstance3D in meshes:
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if m.mesh == null:
			continue
		var rel: Transform3D = _get_rel_transform(model_root, m)
		var box: AABB = rel * m.mesh.get_aabb()
		if first:
			combined = box
			first = false
		else:
			combined = combined.merge(box)
	if first:
		return
	var max_dim: float = maxf(combined.size.x, maxf(combined.size.y, combined.size.z))
	if max_dim <= 0.0001:
		return
	var s: float = target_diameter / max_dim
	model_root.scale = Vector3(s, s, s)
	var center: Vector3 = (combined.position + combined.size * 0.5) * s
	model_root.position = -center

func _collect_meshes(node: Node, out: Array[MeshInstance3D]) -> void:
	if node is MeshInstance3D:
		out.append(node as MeshInstance3D)
	for child: Node in node.get_children():
		_collect_meshes(child, out)

func _get_rel_transform(root: Node3D, node: Node3D) -> Transform3D:
	var t: Transform3D = Transform3D.IDENTITY
	var cur: Node = node
	while cur != null and cur != root:
		if cur is Node3D:
			var n3: Node3D = cur as Node3D
			t = n3.transform * t
		cur = cur.get_parent()
	return t

func _physics_process(delta: float) -> void:
	if shadow_disc != null:
		shadow_disc.global_position = Vector3(global_position.x, 0.018, global_position.z)
		shadow_disc.global_rotation = Vector3.ZERO
	if visual_root != null:
		var flat_vel: Vector3 = Vector3(linear_velocity.x, 0.0, linear_velocity.z)
		var spd: float = flat_vel.length()
		if spd > 0.08:
			var roll_axis: Vector3 = Vector3(flat_vel.z, 0.0, -flat_vel.x).normalized()
			var angle: float = (spd * delta) / BALL_RADIUS
			visual_root.rotate(roll_axis, angle)

func kick(dir: Vector3, power: float, loft: float) -> void:
	var flat: Vector3 = Vector3(dir.x, 0.0, dir.z)
	if flat.length() < 0.01:
		flat = Vector3.RIGHT
	else:
		flat = flat.normalized()
	sleeping = false
	linear_velocity = Vector3(flat.x * power, clampf(loft * power, 0.0, 5.2), flat.z * power)

func reset_to(pos: Vector3) -> void:
	sleeping = false
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	global_position = pos

# END_OF_FILE
