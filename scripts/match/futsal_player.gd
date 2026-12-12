class_name FutsalPlayer
extends CharacterBody3D

signal ball_kicked
signal foul_committed(offender_team: String, spot: Vector3)

@export var team_id: String = "home"
@export var role: String = "fixo"
@export var is_human_controlled: bool = false
@export var jersey_color: Color = Color(0.80, 0.12, 0.16)
@export var shorts_color: Color = Color(0.08, 0.46, 0.22)
@export var attack_dir_x: float = 1.0

var ball: RigidBody3D
var teammates: Array = []
var opponents: Array = []
var home_anchor: Vector3 = Vector3.ZERO
var difficulty_mult: float = 1.0

var current_input: InputState = InputState.new()
var facing_dir: Vector3 = Vector3.RIGHT
var kick_cooldown: float = 0.0
var skill_timer: float = 0.0
var skill_cooldown: float = 0.0
var tackle_timer: float = 0.0
var foul_check_done: bool = false
var anim_time: float = 0.0
var match_frozen: bool = false

var is_second_presser: bool = false
var is_set_piece_taker: bool = false
var set_piece_inward: Vector3 = Vector3.RIGHT
var set_piece_ai_delay: float = 0.0

var gk_dive_timer: float = 0.0
var gk_dive_dir: float = 0.0

var visual_root: Node3D
var left_leg_pivot: Node3D
var right_leg_pivot: Node3D
var left_arm_pivot: Node3D
var right_arm_pivot: Node3D
var active_ring: MeshInstance3D
var aim_arrow: Node3D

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
	cap.radius = 0.35
	cap.height = 1.76
	col.shape = cap
	col.position = Vector3(0.0, 0.88, 0.0)
	add_child(col)

	var shadow := MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = 0.38
	disc.bottom_radius = 0.38
	disc.height = 0.01
	shadow.mesh = disc
	shadow.position = Vector3(0.0, 0.015, 0.0)
	var s_mat := StandardMaterial3D.new()
	s_mat.albedo_color = Color(0.0, 0.0, 0.0, 0.32)
	s_mat.transparency = StandardMaterial3D.TRANSPARENCY_ALPHA
	shadow.material_override = s_mat
	add_child(shadow)

	visual_root = Node3D.new()
	add_child(visual_root)

	var kit_mat := StandardMaterial3D.new()
	kit_mat.albedo_color = jersey_color
	kit_mat.roughness = 0.45

	var stripe_mat := StandardMaterial3D.new()
	stripe_mat.albedo_color = Color(0.96, 0.97, 1.0)

	var shorts_mat := StandardMaterial3D.new()
	shorts_mat.albedo_color = shorts_color
	shorts_mat.roughness = 0.5

	var skin_mat := StandardMaterial3D.new()
	skin_mat.albedo_color = Color(0.84, 0.64, 0.48)

	var hair_mat := StandardMaterial3D.new()
	hair_mat.albedo_color = Color(0.12, 0.10, 0.09)

	var boot_mat := StandardMaterial3D.new()
	boot_mat.albedo_color = Color(0.95, 0.82, 0.15) if team_id == "home" else Color(0.95, 0.95, 0.98)

	var torso := MeshInstance3D.new()
	var t_mesh := CapsuleMesh.new()
	t_mesh.radius = 0.22
	t_mesh.height = 0.66
	torso.mesh = t_mesh
	torso.scale = Vector3(1.15, 1.0, 0.72)
	torso.position = Vector3(0.0, 1.12, 0.0)
	torso.material_override = kit_mat
	visual_root.add_child(torso)

	var chest_stripe := MeshInstance3D.new()
	var csm := BoxMesh.new()
	csm.size = Vector3(0.48, 0.11, 0.33)
	chest_stripe.mesh = csm
	chest_stripe.position = Vector3(0.0, 1.18, 0.0)
	chest_stripe.material_override = stripe_mat
	visual_root.add_child(chest_stripe)

	var pelvis := MeshInstance3D.new()
	var pm := CapsuleMesh.new()
	pm.radius = 0.20
	pm.height = 0.42
	pelvis.mesh = pm
	pelvis.rotation_degrees = Vector3(0.0, 0.0, 90.0)
	pelvis.position = Vector3(0.0, 0.82, 0.0)
	pelvis.material_override = shorts_mat
	visual_root.add_child(pelvis)

	var head := MeshInstance3D.new()
	var h_mesh := SphereMesh.new()
	h_mesh.radius = 0.16
	h_mesh.height = 0.33
	head.mesh = h_mesh
	head.position = Vector3(0.0, 1.60, 0.0)
	head.material_override = skin_mat
	visual_root.add_child(head)

	var hair := MeshInstance3D.new()
	var hair_mesh := SphereMesh.new()
	hair_mesh.radius = 0.168
	hair_mesh.height = 0.24
	hair.mesh = hair_mesh
	hair.position = Vector3(0.0, 1.66, -0.02)
	hair.material_override = hair_mat
	visual_root.add_child(hair)

	left_arm_pivot = _make_arm(Vector3(-0.30, 1.34, 0.0), kit_mat, skin_mat)
	right_arm_pivot = _make_arm(Vector3(0.30, 1.34, 0.0), kit_mat, skin_mat)
	visual_root.add_child(left_arm_pivot)
	visual_root.add_child(right_arm_pivot)

	left_leg_pivot = _make_leg(Vector3(-0.12, 0.78, 0.0), shorts_mat, kit_mat, boot_mat)
	right_leg_pivot = _make_leg(Vector3(0.12, 0.78, 0.0), shorts_mat, kit_mat, boot_mat)
	visual_root.add_child(left_leg_pivot)
	visual_root.add_child(right_leg_pivot)

	active_ring = MeshInstance3D.new()
	var ring_mesh := TorusMesh.new()
	ring_mesh.inner_radius = 0.48
	ring_mesh.outer_radius = 0.60
	active_ring.mesh = ring_mesh
	active_ring.position = Vector3(0.0, 0.03, 0.0)
	var ring_mat := StandardMaterial3D.new()
	ring_mat.albedo_color = Color(1.0, 0.84, 0.15)
	ring_mat.emission_enabled = true
	ring_mat.emission = Color(1.0, 0.84, 0.15)
	ring_mat.emission_energy_multiplier = 0.95
	active_ring.material_override = ring_mat
	active_ring.visible = is_human_controlled
	add_child(active_ring)

	aim_arrow = Node3D.new()
	aim_arrow.position = Vector3(0.0, 0.035, 0.0)
	aim_arrow.visible = is_human_controlled
	var arrow_mat := StandardMaterial3D.new()
	arrow_mat.albedo_color = Color(1.0, 0.92, 0.25, 0.9)
	arrow_mat.transparency = StandardMaterial3D.TRANSPARENCY_ALPHA
	arrow_mat.emission_enabled = true
	arrow_mat.emission = Color(1.0, 0.85, 0.15)
	arrow_mat.emission_energy_multiplier = 0.8

	var shaft := MeshInstance3D.new()
	var sm := BoxMesh.new()
	sm.size = Vector3(0.10, 0.01, 0.45)
	shaft.mesh = sm
	shaft.position = Vector3(0.0, 0.0, 0.82)
	shaft.material_override = arrow_mat
	aim_arrow.add_child(shaft)

	var tip := MeshInstance3D.new()
	var tm := PrismMesh.new()
	tm.size = Vector3(0.28, 0.28, 0.02)
	tip.mesh = tm
	tip.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	tip.position = Vector3(0.0, 0.0, 1.12)
	tip.material_override = arrow_mat
	aim_arrow.add_child(tip)
	add_child(aim_arrow)

func _make_arm(shoulder_pos: Vector3, sleeve_mat: Material, skin_mat: Material) -> Node3D:
	var pivot := Node3D.new()
	pivot.position = shoulder_pos

	var sleeve := MeshInstance3D.new()
	var sm := CapsuleMesh.new()
	sm.radius = 0.075
	sm.height = 0.24
	sleeve.mesh = sm
	sleeve.position = Vector3(0.0, -0.09, 0.0)
	sleeve.material_override = sleeve_mat
	pivot.add_child(sleeve)

	var forearm := MeshInstance3D.new()
	var fm := CapsuleMesh.new()
	fm.radius = 0.06
	fm.height = 0.34
	forearm.mesh = fm
	forearm.position = Vector3(0.0, -0.32, 0.03)
	forearm.material_override = skin_mat
	pivot.add_child(forearm)
	return pivot

func _make_leg(hip_pos: Vector3, shorts_mat: Material, sock_mat: Material, boot_mat: Material) -> Node3D:
	var pivot := Node3D.new()
	pivot.position = hip_pos

	var thigh := MeshInstance3D.new()
	var tm := CapsuleMesh.new()
	tm.radius = 0.095
	tm.height = 0.38
	thigh.mesh = tm
	thigh.position = Vector3(0.0, -0.18, 0.0)
	thigh.material_override = shorts_mat
	pivot.add_child(thigh)

	var sock := MeshInstance3D.new()
	var sm := CapsuleMesh.new()
	sm.radius = 0.075
	sm.height = 0.38
	sock.mesh = sm
	sock.position = Vector3(0.0, -0.50, 0.0)
	sock.material_override = sock_mat
	pivot.add_child(sock)

	var boot := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.14, 0.10, 0.28)
	boot.mesh = bm
	boot.position = Vector3(0.0, -0.71, 0.05)
	boot.material_override = boot_mat
	pivot.add_child(boot)
	return pivot

func _physics_process(delta: float) -> void:
	if active_ring:
		active_ring.visible = is_human_controlled
	if aim_arrow:
		aim_arrow.visible = is_human_controlled and role != "gk"

	if kick_cooldown > 0.0:
		kick_cooldown -= delta
	if skill_cooldown > 0.0:
		skill_cooldown -= delta
	if skill_timer > 0.0:
		skill_timer -= delta
	if tackle_timer > 0.0:
		tackle_timer -= delta

	if match_frozen:
		velocity = Vector3.ZERO
		gk_dive_timer = 0.0
		skill_timer = 0.0
		tackle_timer = 0.0
		visual_root.rotation.z = 0.0
		_animate_body(delta)
		return

	# وضع تنفيذ التماس أو الركنية بدون الخروج عن الخط
	if is_set_piece_taker:
		velocity = Vector3.ZERO
		if is_human_controlled and current_input.move_vector.length() > 0.15:
			var aim_3d := Vector3(current_input.move_vector.x, 0.0, current_input.move_vector.y).normalized()
			if aim_3d.dot(set_piece_inward) > -0.15:
				facing_dir = aim_3d
			else:
				facing_dir = set_piece_inward
		elif not is_human_controlled:
			facing_dir = set_piece_inward
			set_piece_ai_delay -= delta
			if set_piece_ai_delay <= 0.0:
				current_input.pass_just_pressed = true
		_animate_body(delta)
		_execute_set_piece_kick()
		return

	if not is_human_controlled:
		_update_ai_input()

	if current_input.skill_just_pressed and skill_cooldown <= 0.0 and role != "gk":
		skill_timer = 0.34
		skill_cooldown = 0.90

	if current_input.tackle_just_pressed and tackle_timer <= 0.0 and role != "gk":
		tackle_timer = 0.28
		foul_check_done = false
		if ball != null:
			var to_b := Vector3(ball.global_position.x - global_position.x, 0.0, ball.global_position.z - global_position.z)
			if to_b.length() > 0.15:
				facing_dir = to_b.normalized()

	var move_2d := current_input.move_vector
	var move_3d := Vector3(move_2d.x, 0.0, move_2d.y)
	var speed_scale := 1.0 if is_human_controlled else difficulty_mult
	var speed := (SPRINT_SPEED if current_input.sprint else BASE_SPEED) * speed_scale
	if role == "gk":
		speed = (7.8 if gk_dive_timer > 0.0 else 6.2) * speed_scale

	if tackle_timer > 0.0:
		velocity.x = facing_dir.x * 11.2
		velocity.z = facing_dir.z * 11.2
	elif skill_timer > 0.0:
		var side := Vector3(-facing_dir.z, 0.0, facing_dir.x)
		var burst := (facing_dir * 1.15 + side * 0.65).normalized()
		velocity.x = burst.x * 10.6
		velocity.z = burst.z * 10.6
	elif move_3d.length() > 0.08:
		var dir := move_3d.normalized()
		velocity.x = dir.x * speed * minf(move_3d.length(), 1.0)
		velocity.z = dir.z * speed * minf(move_3d.length(), 1.0)
		facing_dir = facing_dir.lerp(dir, clampf(delta * 15.0, 0.0, 1.0)).normalized()
	else:
		velocity.x = move_toward(velocity.x, 0.0, speed * 8.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, speed * 8.0 * delta)

	if not is_on_floor():
		velocity.y -= GRAVITY * delta
	else:
		velocity.y = 0.0

	move_and_slide()

	# إبقاء جميع اللاعبين داخل حدود الملعب ومنع خروجهم وراء اللوحات
	global_position.x = clampf(global_position.x, -17.65, 17.65)
	global_position.z = clampf(global_position.z, -8.65, 8.65)

	_animate_body(delta)
	_interact_with_ball(delta)

func _execute_set_piece_kick() -> void:
	if ball == null:
		is_set_piece_taker = false
		return
	var triggered := current_input.pass_just_pressed or current_input.through_just_pressed or current_input.shoot_just_pressed
	if not triggered:
		return

	is_set_piece_taker = false
	ball.set_meta("last_team", team_id)

	var best_mate := _find_best_pass_target(true)
	var kick_dir := set_piece_inward.normalized()
	var power := 9.8
	if best_mate != null:
		var safe_target := best_mate.global_position
		safe_target.x = clampf(safe_target.x, -15.5, 15.5)
		safe_target.z = clampf(safe_target.z, -6.8, 6.8)
		kick_dir = (safe_target - ball.global_position).normalized()
		power = clampf(ball.global_position.distance_to(safe_target) * 0.85, 8.0, 12.2)

	ball.kick(kick_dir, power, 0.05)
	right_leg_pivot.rotation.x = -0.70
	ball_kicked.emit()
	kick_cooldown = 0.35

func _animate_body(delta: float) -> void:
	if facing_dir.length() > 0.05:
		var yaw := atan2(facing_dir.x, facing_dir.z)
		visual_root.rotation.y = yaw
		if aim_arrow:
			aim_arrow.rotation.y = yaw

	if role == "gk" and gk_dive_timer > 0.0:
		gk_dive_timer -= delta
		visual_root.rotation.z = lerpf(visual_root.rotation.z, gk_dive_dir * 1.15, clampf(delta * 14.0, 0.0, 1.0))
		left_arm_pivot.rotation.x = -2.4
		right_arm_pivot.rotation.x = -2.4
		return
	elif skill_timer > 0.0:
		visual_root.rotation.z = sin(skill_timer * 22.0) * 0.35
	else:
		visual_root.rotation.z = move_toward(visual_root.rotation.z, 0.0, delta * 10.0)

	var horiz_speed := Vector2(velocity.x, velocity.z).length()
	if horiz_speed > 0.35:
		anim_time += delta * horiz_speed * 2.2
		var swing := sin(anim_time) * 0.62
		left_leg_pivot.rotation.x = swing
		right_leg_pivot.rotation.x = -swing
		left_arm_pivot.rotation.x = -swing * 0.75
		right_arm_pivot.rotation.x = swing * 0.75
	else:
		left_leg_pivot.rotation.x = move_toward(left_leg_pivot.rotation.x, 0.0, delta * 9.0)
		right_leg_pivot.rotation.x = move_toward(right_leg_pivot.rotation.x, 0.0, delta * 9.0)
		left_arm_pivot.rotation.x = move_toward(left_arm_pivot.rotation.x, 0.0, delta * 9.0)
		right_arm_pivot.rotation.x = move_toward(right_arm_pivot.rotation.x, 0.0, delta * 9.0)

func _interact_with_ball(delta: float) -> void:
	if ball == null or kick_cooldown > 0.0:
		return

	# التحقق من ارتكاب خطأ عند التدخل القوي على حامل الكرة
	if tackle_timer > 0.0 and not foul_check_done:
		for opp in opponents:
			if opp == null or opp.role == "gk":
				continue
			if opp.global_position.distance_to(ball.global_position) < 1.05 and global_position.distance_to(opp.global_position) < 1.15:
				foul_check_done = true
				var behind_dot: float = facing_dir.dot(opp.facing_dir)
				if behind_dot > 0.45 and randf() < 0.32:
					tackle_timer = 0.0
					foul_committed.emit(team_id, opp.global_position)
					return

	var to_ball := ball.global_position - global_position
	var flat_dist := Vector2(to_ball.x, to_ball.z).length()
	var max_reach := 1.05
	if role == "gk":
		max_reach = 1.60 if gk_dive_timer > 0.0 else 1.38
	elif tackle_timer > 0.0:
		max_reach = 1.50

	if flat_dist <= max_reach and ball.global_position.y <= 1.95:
		ball.set_meta("last_team", team_id)

		if role == "gk":
			var target_mate := _find_best_pass_target(true)
			if target_mate != null:
				var p_dir := (target_mate.global_position - ball.global_position).normalized()
				ball.kick(p_dir, 10.8, 0.14)
			else:
				var clear_dir := Vector3(attack_dir_x, 0.0, clampf(-ball.global_position.z * 0.25, -0.4, 0.4)).normalized()
				ball.kick(clear_dir, 11.6, 0.22)
			ball_kicked.emit()
			kick_cooldown = 0.55
			return

		if tackle_timer > 0.0:
			tackle_timer = 0.0
			var poke_dir := facing_dir.normalized()
			ball.kick(poke_dir, 7.6, 0.03)
			right_leg_pivot.rotation.x = -0.85
			ball_kicked.emit()
			kick_cooldown = 0.30
			return

		if current_input.shoot_just_pressed:
			var aim_z := clampf(facing_dir.z * 1.35 + randf_range(-0.20, 0.20), -1.30, 1.30)
			var goal_target := Vector3(attack_dir_x * 18.0, 0.0, aim_z)
			var shoot_dir := (goal_target - ball.global_position).normalized()
			var pwr_ratio := clampf(current_input.shoot_power, 0.45, 1.0) if is_human_controlled else 0.78
			var power := lerpf(11.4, 16.4, pwr_ratio) * (1.0 if is_human_controlled else difficulty_mult)
			var loft := lerpf(0.06, 0.20, pwr_ratio)
			ball.kick(shoot_dir, power, loft)
			right_leg_pivot.rotation.x = -0.95
			ball_kicked.emit()
			kick_cooldown = 0.32
			return

		if current_input.through_just_pressed:
			var mate := _find_best_pass_target(false)
			if mate != null:
				var space_pos := mate.global_position + Vector3(attack_dir_x * 3.8, 0.0, 0.0)
				space_pos.x = clampf(space_pos.x, -16.5, 16.5)
				space_pos.z = clampf(space_pos.z, -7.2, 7.2)
				var pass_dir := (space_pos - ball.global_position).normalized()
				var dist := ball.global_position.distance_to(space_pos)
				var pass_power := clampf(dist * 0.90, 8.2, 13.8)
				ball.kick(pass_dir, pass_power, 0.04)
			else:
				ball.kick(facing_dir, 11.2, 0.04)
			right_leg_pivot.rotation.x = -0.72
			ball_kicked.emit()
			kick_cooldown = 0.28
			return

		if current_input.pass_just_pressed:
			var mate := _find_best_pass_target(false)
			if mate != null:
				var lead_pos := mate.global_position + Vector3(attack_dir_x * 0.9, 0.0, 0.0)
				lead_pos.z = clampf(lead_pos.z, -7.0, 7.0)
				var pass_dir := (lead_pos - ball.global_position).normalized()
				var dist := ball.global_position.distance_to(lead_pos)
				var pass_power := clampf(dist * 0.85, 7.4, 12.2)
				ball.kick(pass_dir, pass_power, 0.03)
			else:
				var safe_dir := Vector3(facing_dir.x, 0.0, clampf(facing_dir.z - signf(global_position.z) * 0.35, -0.8, 0.8)).normalized()
				ball.kick(safe_dir, 9.5, 0.04)
			right_leg_pivot.rotation.x = -0.65
			ball_kicked.emit()
			kick_cooldown = 0.28
			return

		var dribble_offset := 0.85 if skill_timer > 0.0 else 0.72
		var target_pos := global_position + facing_dir * dribble_offset
		target_pos.y = 0.19
		var pull := (target_pos - ball.global_position) * 14.5
		ball.linear_velocity.x = lerpf(ball.linear_velocity.x, pull.x + velocity.x, clampf(delta * 16.0, 0.0, 1.0))
		ball.linear_velocity.z = lerpf(ball.linear_velocity.z, pull.z + velocity.z, clampf(delta * 16.0, 0.0, 1.0))

func _find_best_pass_target(allow_any_angle: bool) -> Node3D:
	var best_mate: Node3D = null
	var best_score := -999.0
	for mate in teammates:
		if mate == self or mate == null or mate.role == "gk":
			continue
		var to_mate: Vector3 = mate.global_position - global_position
		var dist: float = to_mate.length()
		if dist < 2.2 or dist > 24.0:
			continue
		var dir: Vector3 = to_mate.normalized()
		var align: float = facing_dir.dot(dir)
		if not allow_any_angle and align < 0.05:
			continue
		var forward_bonus: float = (to_mate.x * attack_dir_x) * 0.08
		var score: float = align * 2.0 + forward_bonus - (dist * 0.03)
		if score > best_score:
			best_score = score
			best_mate = mate
	return best_mate

func _get_separation_force() -> Vector3:
	var sep := Vector3.ZERO
	for mate in teammates:
		if mate == self or mate == null:
			continue
		var diff: Vector3 = global_position - mate.global_position
		diff.y = 0.0
		var d: float = diff.length()
		if d > 0.01 and d < 3.4:
			sep += diff.normalized() * ((3.4 - d) / 3.4) * 1.45
	return sep

func _update_ai_input() -> void:
	current_input.reset_triggers()
	if ball == null:
		current_input.move_vector = Vector2.ZERO
		return

	if role == "gk":
		var incoming_speed: float = ball.linear_velocity.x * (-attack_dir_x)
		var dist_x: float = absf(ball.global_position.x - global_position.x)
		if gk_dive_timer <= 0.0 and incoming_speed > 5.8 and dist_x < 9.0 and absf(ball.global_position.z) < 2.4:
			var dz: float = ball.global_position.z - global_position.z
			gk_dive_dir = signf(dz) if absf(dz) > 0.12 else 1.0
			gk_dive_timer = 0.45

		if gk_dive_timer > 0.0:
			current_input.move_vector = Vector2(0.0, gk_dive_dir)
			current_input.sprint = true
			return

		var line_x := -attack_dir_x * 16.6
		var target_z := clampf(ball.global_position.z, -1.4, 1.4)
		var diff := Vector3(line_x - global_position.x, 0.0, target_z - global_position.z)
		current_input.move_vector = Vector2(diff.x, diff.z).normalized() if diff.length() > 0.15 else Vector2.ZERO
		current_input.sprint = false
		return

	var dist_to_ball := global_position.distance_to(ball.global_position)
	var is_closest := _am_i_closest_outfield_to_ball()
	var team_has_ball := _does_my_team_have_ball()
	var sep := _get_separation_force()

	# 1. حامل الكرة
	if dist_to_ball <= 1.15:
		var dist_to_goal := absf((attack_dir_x * 18.0) - global_position.x)
		if dist_to_goal < 10.5 and absf(global_position.z) < 5.2:
			current_input.shoot_just_pressed = true
			current_input.move_vector = Vector2(attack_dir_x, 0.0)
			return
		var open_mate := _find_best_pass_target(true)
		if open_mate != null and (absf(global_position.z) > 6.8 or randf() < 0.055 * difficulty_mult):
			current_input.pass_just_pressed = true
		var inward_z := -global_position.z * 0.45
		var to_goal := Vector3(attack_dir_x * 15.0 - global_position.x, 0.0, inward_z).normalized()
		current_input.move_vector = Vector2(to_goal.x, to_goal.z)
		current_input.sprint = dist_to_goal > 12.0
		return

	# 2. لاعب واحد فقط يضغط على الكرة (أو الثاني إذا فعلت زر PRESS)
	if (is_closest and not team_has_ball) or is_second_presser:
		var chase := Vector3(ball.global_position.x - global_position.x, 0.0, ball.global_position.z - global_position.z)
		var desired := chase.normalized() + sep * 0.35 if chase.length() > 0.2 else sep
		current_input.move_vector = Vector2(desired.x, desired.z).normalized() if desired.length() > 0.1 else Vector2.ZERO
		current_input.sprint = chase.length() > 4.2 or is_second_presser
		if dist_to_ball < 1.75 and randf() < 0.06 * difficulty_mult:
			current_input.tackle_just_pressed = true
		return

	# 3. بقية اللاعبين يحافظون على مراكزهم ويبتعدون عن التجمع حول الكرة
	var ball_shift_x := clampf(ball.global_position.x * 0.42, -7.5, 7.5)
	var tactical_target := home_anchor + Vector3(ball_shift_x + (attack_dir_x * 3.0 if team_has_ball else -attack_dir_x * 2.4), 0.0, ball.global_position.z * 0.22)
	tactical_target.x = clampf(tactical_target.x, -14.8, 14.8)
	tactical_target.z = clampf(tactical_target.z, -6.8, 6.8)

	var from_ball := Vector3(global_position.x - ball.global_position.x, 0.0, global_position.z - ball.global_position.z)
	var ball_avoid := Vector3.ZERO
	if from_ball.length() > 0.01 and from_ball.length() < 3.6:
		ball_avoid = from_ball.normalized() * 1.8

	var to_spot := Vector3(tactical_target.x - global_position.x, 0.0, tactical_target.z - global_position.z) + sep + ball_avoid
	current_input.move_vector = Vector2(to_spot.x, to_spot.z).normalized() if to_spot.length() > 0.5 else Vector2.ZERO
	current_input.sprint = to_spot.length() > 6.5

func _am_i_closest_outfield_to_ball() -> bool:
	var my_dist := global_position.distance_to(ball.global_position)
	for mate in teammates:
		if mate == self or mate == null or mate.role == "gk":
			continue
		if mate.global_position.distance_to(ball.global_position) < my_dist:
			return false
	return true

func _does_my_team_have_ball() -> bool:
	for mate in teammates:
		if mate != null and mate.global_position.distance_to(ball.global_position) < 1.55:
			return true
	return false
