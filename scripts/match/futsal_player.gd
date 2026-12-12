class_name FutsalPlayer
extends CharacterBody3D

@export var team_id: String = "home"
@export var role: String = "outfield"
@export var is_ai: bool = false
@export var jersey_color: Color = Color(0.12, 0.45, 0.95)
@export var attack_dir_x: float = 1.0

var ball: FutsalBall
var current_input: InputState = InputState.new()
var facing_dir: Vector3 = Vector3.RIGHT
var kick_cooldown: float = 0.0
var anim_time: float = 0.0

var visual_root: Node3D
var left_leg: MeshInstance3D
var right_leg: MeshInstance3D
var active_ring: MeshInstance3D

const BASE_SPEED := 6.6
const SPRINT_SPEED := 9.0
const GRAVITY := 24.0

func _ready() -> void:
	collision_layer = 4
	collision_mask = 1 | 4
	facing_dir = Vector3(attack_dir_x, 0.0, 0.0)
	_build_visuals()

func _build_visuals() -> void:
	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.36
	cap.height = 1.72
	col.shape = cap
	col.position = Vector3(0.0, 0.86, 0.0)
	add_child(col)

	visual_root = Node3D.new()
	add_child(visual_root)

	var kit_mat := StandardMaterial3D.new()
	kit_mat.albedo_color = jersey_color
	kit_mat.roughness = 0.5

	var shorts_mat := StandardMaterial3D.new()
	shorts_mat.albedo_color = Color(0.12, 0.13, 0.18)

	var skin_mat := StandardMaterial3D.new()
	skin_mat.albedo_color = Color(0.84, 0.65, 0.50)

	var torso := MeshInstance3D.new()
	var t_mesh := BoxMesh.new()
	t_mesh.size = Vector3(0.46, 0.58, 0.28)
	torso.mesh = t_mesh
	torso.position = Vector3(0.0, 1.08, 0.0)
	torso.material_override = kit_mat
	visual_root.add_child(torso)

	var head := MeshInstance3D.new()
	var h_mesh := SphereMesh.new()
	h_mesh.radius = 0.17
	h_mesh.height = 0.34
	head.mesh = h_mesh
	head.position = Vector3(0.0, 1.56, 0.0)
	head.material_override = skin_mat
	visual_root.add_child(head)

	left_leg = _make_leg(Vector3(-0.12, 0.42, 0.0), shorts_mat)
	right_leg = _make_leg(Vector3(0.12, 0.42, 0.0), shorts_mat)
	visual_root.add_child(left_leg)
	visual_root.add_child(right_leg)

	if not is_ai:
		active_ring = MeshInstance3D.new()
		var ring_mesh := TorusMesh.new()
		ring_mesh.inner_radius = 0.48
		ring_mesh.outer_radius = 0.58
		active_ring.mesh = ring_mesh
		active_ring.position = Vector3(0.0, 0.04, 0.0)
		var ring_mat := StandardMaterial3D.new()
		ring_mat.albedo_color = Color(0.98, 0.82, 0.18)
		ring_mat.emission_enabled = true
		ring_mat.emission = Color(0.98, 0.82, 0.18)
		ring_mat.emission_energy_multiplier = 0.7
		active_ring.material_override = ring_mat
		add_child(active_ring)

func _make_leg(pos: Vector3, mat: Material) -> MeshInstance3D:
	var leg := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.15, 0.76, 0.16)
	leg.mesh = bm
	leg.position = pos
	leg.material_override = mat
	return leg

func _physics_process(delta: float) -> void:
	if kick_cooldown > 0.0:
		kick_cooldown -= delta

	if is_ai:
		_update_ai_input()

	var move_2d := current_input.move_vector
	var move_3d := Vector3(move_2d.x, 0.0, move_2d.y)
	var speed := SPRINT_SPEED if current_input.sprint else BASE_SPEED
	if role == "gk":
		speed = 5.6

	if move_3d.length() > 0.08:
		var dir := move_3d.normalized()
		velocity.x = dir.x * speed * minf(move_3d.length(), 1.0)
		velocity.z = dir.z * speed * minf(move_3d.length(), 1.0)
		facing_dir = facing_dir.lerp(dir, clampf(delta * 14.0, 0.0, 1.0)).normalized()
	else:
		velocity.x = move_toward(velocity.x, 0.0, speed * 8.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, speed * 8.0 * delta)

	if not is_on_floor():
		velocity.y -= GRAVITY * delta
	else:
		velocity.y = 0.0

	move_and_slide()
	_animate_body(delta)
	_interact_with_ball(delta)

func _animate_body(delta: float) -> void:
	if facing_dir.length() > 0.05:
		visual_root.rotation.y = atan2(facing_dir.x, facing_dir.z)

	var horiz_speed := Vector2(velocity.x, velocity.z).length()
	if horiz_speed > 0.35:
		anim_time += delta * horiz_speed * 2.1
		var swing := sin(anim_time) * 0.55
		left_leg.rotation.x = swing
		right_leg.rotation.x = -swing
	else:
		left_leg.rotation.x = move_toward(left_leg.rotation.x, 0.0, delta * 8.0)
		right_leg.rotation.x = move_toward(right_leg.rotation.x, 0.0, delta * 8.0)

func _interact_with_ball(delta: float) -> void:
	if ball == null or kick_cooldown > 0.0:
		return

	var to_ball := ball.global_position - global_position
	var flat_dist := Vector2(to_ball.x, to_ball.z).length()
	var max_reach := 1.15 if role == "gk" else 0.98

	if flat_dist <= max_reach and ball.global_position.y <= 1.85:
		if role == "gk":
			var clear_dir := Vector3(attack_dir_x, 0.0, signf(ball.global_position.z) * 0.45).normalized()
			ball.kick(clear_dir, 10.5, 0.25)
			kick_cooldown = 0.5
			return

		if current_input.shoot_just_pressed:
			var goal_target := Vector3(attack_dir_x * 18.0, 0.0, clampf(facing_dir.z * 1.25, -1.25, 1.25))
			var shoot_dir := (goal_target - ball.global_position).normalized()
			ball.kick(shoot_dir, 14.5, 0.16)
			kick_cooldown = 0.32
			return

		if current_input.pass_just_pressed:
			ball.kick(facing_dir, 9.2, 0.05)
			kick_cooldown = 0.28
			return

		var target_pos := global_position + facing_dir * 0.72
		target_pos.y = FutsalBall.BALL_RADIUS
		var pull := (target_pos - ball.global_position) * 14.0
		ball.linear_velocity.x = lerpf(ball.linear_velocity.x, pull.x + velocity.x, clampf(delta * 16.0, 0.0, 1.0))
		ball.linear_velocity.z = lerpf(ball.linear_velocity.z, pull.z + velocity.z, clampf(delta * 16.0, 0.0, 1.0))

func _update_ai_input() -> void:
	current_input.reset_triggers()
	if ball == null:
		current_input.move_vector = Vector2.ZERO
		return

	if role == "gk":
		var line_x := -attack_dir_x * 16.6
		var target_z := clampf(ball.global_position.z, -1.35, 1.35)
		var diff := Vector3(line_x - global_position.x, 0.0, target_z - global_position.z)
		if diff.length() > 0.15:
			current_input.move_vector = Vector2(diff.x, diff.z).normalized()
		else:
			current_input.move_vector = Vector2.ZERO
		current_input.sprint = false
	else:
		var to_ball := ball.global_position - global_position
		var flat := Vector2(to_ball.x, to_ball.z)
		if flat.length() > 0.65:
			current_input.move_vector = flat.normalized()
			current_input.sprint = flat.length() > 5.0
		else:
			current_input.move_vector = Vector2(attack_dir_x, 0.0)
			current_input.pass_just_pressed = true
