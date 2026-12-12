class_name FutsalBall
extends RigidBody3D

const BALL_RADIUS := 0.18
var shadow_mesh: MeshInstance3D

func _ready() -> void:
	collision_layer = 2
	collision_mask = 1
	mass = 0.43
	linear_damp = 0.55
	angular_damp = 0.8
	continuous_cd = true

	var phys := PhysicsMaterial.new()
	phys.bounce = 0.42
	phys.friction = 0.65
	physics_material_override = phys

	var col := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = BALL_RADIUS
	col.shape = sphere
	add_child(col)

	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = BALL_RADIUS
	sm.height = BALL_RADIUS * 2.0
	mi.mesh = sm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.98, 0.96, 0.88)
	mat.roughness = 0.35
	mi.material_override = mat
	add_child(mi)

	shadow_mesh = MeshInstance3D.new()
	shadow_mesh.top_level = true
	var disc := CylinderMesh.new()
	disc.top_radius = BALL_RADIUS * 1.15
	disc.bottom_radius = BALL_RADIUS * 1.15
	disc.height = 0.01
	shadow_mesh.mesh = disc
	var s_mat := StandardMaterial3D.new()
	s_mat.albedo_color = Color(0.0, 0.0, 0.0, 0.35)
	s_mat.transparency = StandardMaterial3D.TRANSPARENCY_ALPHA
	shadow_mesh.material_override = s_mat
	add_child(shadow_mesh)

func _process(_delta: float) -> void:
	if shadow_mesh:
		shadow_mesh.global_position = Vector3(global_position.x, 0.02, global_position.z)

func kick(direction: Vector3, power: float, loft: float = 0.12) -> void:
	var flat_dir := Vector3(direction.x, 0.0, direction.z).normalized()
	if flat_dir.length() < 0.01:
		flat_dir = Vector3.RIGHT
	var impulse := (flat_dir + Vector3(0.0, loft, 0.0)).normalized() * power
	linear_velocity = Vector3.ZERO
	apply_central_impulse(impulse)

func reset_to(pos: Vector3) -> void:
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	global_position = pos
