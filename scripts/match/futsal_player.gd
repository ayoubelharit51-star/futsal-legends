class_name FutsalPlayer
extends CharacterBody3D

signal ball_kicked
signal foul_committed(offender_team: String, spot: Vector3)

const PLAYER_MODEL_PATH: String = "res://assets/models/player.glb"
const BASE_SPEED: float = 6.6
const SPRINT_SPEED: float = 9.0
const GRAVITY: float = 24.0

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
var kick_anim_timer: float = 0.0
var foul_check_done: bool = false
var match_frozen: bool = false

var is_second_presser: bool = false
var is_set_piece_taker: bool = false
var set_piece_inward: Vector3 = Vector3.RIGHT
var set_piece_ai_delay: float = 0.0

var gk_dive_timer: float = 0.0
var gk_dive_dir: float = 0.0

var visual_root: Node3D
var anim_player: AnimationPlayer
var anim_idle: String = ""
var anim_run: String = ""
var anim_kick: String = ""
var anim_dive: String = ""
var active_ring: MeshInstance3D
var aim_arrow: Node3D

func _ready() -> void:
	collision_layer = 4
	collision_mask = 1 | 4
	facing_dir = Vector3(attack_dir_x, 0.0, 0.0)
	_build_visuals()

func _build_visuals() -> void:
	var col: CollisionShape3D = CollisionShape3D.new()
	var cap: CapsuleShape3D = CapsuleShape3D.new()
	cap.radius = 0.35
	cap.height = 1.76
	col.shape = cap
	col.position = Vector3(0.0, 0.88, 0.0)
	add_child(col)

	var shadow: MeshInstance3D = MeshInstance3D.new()
	var disc: CylinderMesh = CylinderMesh.new()
	disc.top_radius = 0.38
	disc.bottom_radius = 0.38
	disc.height = 0.008
	shadow.mesh = disc
	shadow.position = Vector3(0.0, 0.015, 0.0)
	var s_mat: StandardMaterial3D = StandardMaterial3D.new()
	s_mat.albedo_color = Color(0.0, 0.0, 0.0, 0.34)
	s_mat.transparency = StandardMaterial3D.TRANSPARENCY_ALPHA
	shadow.material_override = s_mat
	shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(shadow)

	visual_root = Node3D.new()
	add_child(visual_root)

	var loaded_ok: bool = false
	if ResourceLoader.exists(PLAYER_MODEL_PATH):
		var res: Resource = load(PLAYER_MODEL_PATH)
		if res is PackedScene:
			var scene: PackedScene = res as PackedScene
			var inst: Node = scene.instantiate()
			if inst is Node3D:
				var model: Node3D = inst as Node3D
				visual_root.add_child(model)
				_setup_glb_model(model)
				loaded_ok = true

	if not loaded_ok:
		var body: MeshInstance3D = MeshInstance3D.new()
		var cap_m: CapsuleMesh = CapsuleMesh.new()
		cap_m.radius = 0.24
		cap_m.height = 1.65
		body.mesh = cap_m
		body.position = Vector3(0.0, 0.85, 0.0)
		var f_mat: StandardMaterial3D = StandardMaterial3D.new()
		f_mat.albedo_color = jersey_color
		body.material_override = f_mat
		body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		visual_root.add_child(body)

	_build_indicators()

func _setup_glb_model(model: Node3D) -> void:
	var meshes: Array[MeshInstance3D] = []
	_collect_meshes(model, meshes)
	var combined: AABB = AABB()
	var first: bool = true
	for m: MeshInstance3D in meshes:
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_apply_team_tint(m)
		if m.mesh == null:
			continue
		var rel: Transform3D = _get_rel_transform(model, m)
		var box: AABB = rel * m.mesh.get_aabb()
		if first:
			combined = box
			first = false
		else:
			combined = combined.merge(box)
	if not first and combined.size.y > 0.001:
		var s: float = 1.76 / combined.size.y
		model.scale = Vector3(s, s, s)
		var cx: float = (combined.position.x + combined.size.x * 0.5) * s
		var cz: float = (combined.position.z + combined.size.z * 0.5) * s
		var min_y: float = combined.position.y * s
		model.position = Vector3(-cx, -min_y, -cz)

	var found: Array[Node] = model.find_children("*", "AnimationPlayer", true, false)
	if not found.is_empty() and found[0] is AnimationPlayer:
		anim_player = found[0] as AnimationPlayer
		_map_animations()

func _apply_team_tint(m: MeshInstance3D) -> void:
	if m.mesh == null:
		return
	var surf_count: int = m.mesh.get_surface_count()
	for i: int in range(surf_count):
		var src_mat: Material = m.get_active_material(i)
		if src_mat is StandardMaterial3D:
			var dup_mat: StandardMaterial3D = (src_mat as StandardMaterial3D).duplicate() as StandardMaterial3D
			var m_name: String = dup_mat.resource_name.to_lower()
			if m_name.contains("shirt") or m_name.contains("jersey") or m_name.contains("top") or m_name.contains("kit"):
				dup_mat.albedo_color = jersey_color
			elif m_name.contains("short") or m_name.contains("pant"):
				dup_mat.albedo_color = shorts_color
			elif dup_mat.albedo_texture == null and surf_count > 1 and i == 0:
				dup_mat.albedo_color = jersey_color
			m.set_surface_override_material(i, dup_mat)

func _map_animations() -> void:
	var list: PackedStringArray = anim_player.get_animation_list()
	for raw_name: String in list:
		var low: String = raw_name.to_lower()
		if low.contains("t-pose") or low.contains("tpose") or low.contains("reset"):
			continue
		if anim_idle == "" and (low.contains("idle") or low.contains("stand") or low.contains("breath")):
			anim_idle = raw_name
		elif anim_run == "" and (low.contains("run") or low.contains("sprint") or low.contains("jog") or low.contains("walk")):
			anim_run = raw_name
		elif anim_kick == "" and (low.contains("kick") or low.contains("shoot") or low.contains("pass") or low.contains("strike") or low.contains("attack")):
			anim_kick = raw_name
		elif anim_dive == "" and (low.contains("dive") or low.contains("slide") or low.contains("fall") or low.contains("jump")):
			anim_dive = raw_name
	if anim_idle == "" and list.size() > 0:
		anim_idle = list[0]
	if anim_run == "":
		anim_run = anim_idle

func _build_indicators() -> void:
	active_ring = MeshInstance3D.new()
	var ring_mesh: TorusMesh = TorusMesh.new()
	ring_mesh.inner_radius = 0.46
	ring_mesh.outer_radius = 0.56
	active_ring.mesh = ring_mesh
	active_ring.position = Vector3(0.0, 0.025, 0.0)
	var ring_mat: StandardMaterial3D = StandardMaterial3D.new()
	ring_mat.albedo_color = Color(1.0, 0.84, 0.15)
	ring_mat.emission_enabled = true
	ring_mat.emission = Color(1.0, 0.84, 0.15)
	ring_mat.emission_energy_multiplier = 0.9
	active_ring.material_override = ring_mat
	active_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	active_ring.visible = is_human_controlled
	add_child(active_ring)

	aim_arrow = Node3D.new()
	aim_arrow.position = Vector3(0.0, 0.03, 0.0)
	aim_arrow.visible = is_human_controlled
	var arrow_mat: StandardMaterial3D = StandardMaterial3D.new()
	arrow_mat.albedo_color = Color(1.0, 0.92, 0.25, 0.88)
	arrow_mat.transparency = StandardMaterial3D.TRANSPARENCY_ALPHA
	var tip: MeshInstance3D = MeshInstance3D.new()
	var tm: PrismMesh = PrismMesh.new()
	tm.size = Vector3(0.28, 0.32, 0.02)
	tip.mesh = tm
	tip.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	tip.position = Vector3(0.0, 0.0, 0.85)
	tip.material_override = arrow_mat
	tip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	aim_arrow.add_child(tip)
	add_child(aim_arrow)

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
	if active_ring != null:
		active_ring.visible = is_human_controlled
	if aim_arrow != null:
		aim_arrow.visible = is_human_controlled and role != "gk"

	if kick_cooldown > 0.0: kick_cooldown -= delta
	if skill_cooldown > 0.0: skill_cooldown -= delta
	if skill_timer > 0.0: skill_timer -= delta
	if tackle_timer > 0.0: tackle_timer -= delta
	if kick_anim_timer > 0.0: kick_anim_timer -= delta

	if match_frozen:
		velocity = Vector3.ZERO
		gk_dive_timer = 0.0
		skill_timer = 0.0
		tackle_timer = 0.0
		_animate_body(delta)
		return

	if is_set_piece_taker:
		velocity = Vector3.ZERO
		if is_human_controlled and current_input.move_vector.length() > 0.15:
			var aim_3d: Vector3 = Vector3(current_input.move_vector.x, 0.0, current_input.move_vector.y).normalized()
			facing_dir = aim_3d if aim_3d.dot(set_piece_inward) > -0.15 else set_piece_inward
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
			var to_b: Vector3 = Vector3(ball.global_position.x - global_position.x, 0.0, ball.global_position.z - global_position.z)
			if to_b.length() > 0.15:
				facing_dir = to_b.normalized()

	var move_2d: Vector2 = current_input.move_vector
	var move_3d: Vector3 = Vector3(move_2d.x, 0.0, move_2d.y)
	var speed_scale: float = 1.0 if is_human_controlled else difficulty_mult
	var speed: float = (SPRINT_SPEED if current_input.sprint else BASE_SPEED) * speed_scale
	if role == "gk":
		speed = (7.8 if gk_dive_timer > 0.0 else 6.2) * speed_scale

	if tackle_timer > 0.0:
		velocity.x = facing_dir.x * 11.2
		velocity.z = facing_dir.z * 11.2
	elif skill_timer > 0.0:
		var side: Vector3 = Vector3(-facing_dir.z, 0.0, facing_dir.x)
		var burst: Vector3 = (facing_dir * 1.15 + side * 0.65).normalized()
		velocity.x = burst.x * 10.6
		velocity.z = burst.z * 10.6
	elif move_3d.length() > 0.08:
		var dir: Vector3 = move_3d.normalized()
		velocity.x = dir.x * speed * minf(move_3d.length(), 1.0)
		velocity.z = dir.z * speed * minf(move_3d.length(), 1.0)
		facing_dir = facing_dir.lerp(dir, clampf(delta * 15.0, 0.0, 1.0)).normalized()
	else:
		velocity.x = move_toward(velocity.x, 0.0, speed * 8.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, speed * 8.0 * delta)

	velocity.y = 0.0 if is_on_floor() else (velocity.y - GRAVITY * delta)
	move_and_slide()
	global_position.x = clampf(global_position.x, -17.65, 17.65)
	global_position.z = clampf(global_position.z, -8.65, 8.65)

	_animate_body(delta)
	_interact_with_ball(delta)

func _execute_set_piece_kick() -> void:
	if ball == null:
		is_set_piece_taker = false
		return
	if not (current_input.pass_just_pressed or current_input.through_just_pressed or current_input.shoot_just_pressed):
		return
	is_set_piece_taker = false
	ball.set_meta("last_team", team_id)
	var mate: FutsalPlayer = _find_best_pass_target(true)
	var kick_dir: Vector3 = set_piece_inward.normalized()
	var power: float = 9.8
	if mate != null:
		var target: Vector3 = Vector3(clampf(mate.global_position.x, -15.5, 15.5), 0.25, clampf(mate.global_position.z, -6.8, 6.8))
		kick_dir = (target - ball.global_position).normalized()
		power = clampf(ball.global_position.distance_to(target) * 0.85, 8.0, 12.2)
	ball.kick(kick_dir, power, 0.05)
	kick_anim_timer = 0.35
	ball_kicked.emit()
	kick_cooldown = 0.35

func _animate_body(delta: float) -> void:
	if facing_dir.length() > 0.05:
		var yaw: float = atan2(facing_dir.x, facing_dir.z)
		visual_root.rotation.y = yaw
		if aim_arrow != null:
			aim_arrow.rotation.y = yaw

	var target_anim: String = anim_idle
	var anim_spd: float = 1.0
	if role == "gk" and gk_dive_timer > 0.0:
		gk_dive_timer -= delta
		visual_root.rotation.z = lerpf(visual_root.rotation.z, gk_dive_dir * 1.15, clampf(delta * 14.0, 0.0, 1.0))
		if anim_dive != "": target_anim = anim_dive
	elif tackle_timer > 0.0:
		visual_root.rotation.x = 0.45
		if anim_dive != "": target_anim = anim_dive
	elif kick_anim_timer > 0.0:
		visual_root.rotation.x = -0.16
		if anim_kick != "": target_anim = anim_kick
	else:
		visual_root.rotation.z = move_toward(visual_root.rotation.z, 0.0, delta * 10.0)
		visual_root.rotation.x = move_toward(visual_root.rotation.x, 0.0, delta * 10.0)
		var horiz_speed: float = Vector2(velocity.x, velocity.z).length()
		if horiz_speed > 0.35:
			target_anim = anim_run
			anim_spd = clampf(horiz_speed / BASE_SPEED, 0.75, 1.55)

	if anim_player != null and target_anim != "":
		if anim_player.current_animation != target_anim or not anim_player.is_playing():
			anim_player.play(target_anim, 0.12, anim_spd)
		else:
			anim_player.speed_scale = anim_spd

func _interact_with_ball(delta: float) -> void:
	if ball == null or kick_cooldown > 0.0:
		return

	if tackle_timer > 0.0 and not foul_check_done:
		for opp in opponents:
			var opp_p: FutsalPlayer = opp as FutsalPlayer
			if opp_p == null or opp_p.role == "gk":
				continue
			if opp_p.global_position.distance_to(ball.global_position) < 1.05 and global_position.distance_to(opp_p.global_position) < 1.15:
				foul_check_done = true
				if facing_dir.dot(opp_p.facing_dir) > 0.45 and randf() < 0.32:
					tackle_timer = 0.0
					foul_committed.emit(team_id, opp_p.global_position)
					return

	var to_ball: Vector3 = ball.global_position - global_position
	var flat_dist: float = Vector2(to_ball.x, to_ball.z).length()
	var max_reach: float = 1.60 if (role == "gk" and gk_dive_timer > 0.0) else (1.38 if role == "gk" else (1.50 if tackle_timer > 0.0 else 1.05))

	if flat_dist <= max_reach and ball.global_position.y <= 1.95:
		ball.set_meta("last_team", team_id)
		if role == "gk":
			var tm: FutsalPlayer = _find_best_pass_target(true)
			var c_dir: Vector3 = (tm.global_position - ball.global_position).normalized() if tm != null else Vector3(attack_dir_x, 0.0, clampf(-ball.global_position.z * 0.25, -0.4, 0.4)).normalized()
			ball.kick(c_dir, 11.2, 0.16)
			kick_anim_timer = 0.35
			ball_kicked.emit()
			kick_cooldown = 0.55
			return

		if tackle_timer > 0.0:
			tackle_timer = 0.0
			ball.kick(facing_dir.normalized(), 7.6, 0.03)
			kick_anim_timer = 0.30
			ball_kicked.emit()
			kick_cooldown = 0.30
			return

		if current_input.shoot_just_pressed:
			var aim_z: float = clampf(facing_dir.z * 1.35 + randf_range(-0.20, 0.20), -1.30, 1.30)
			var shoot_dir: Vector3 = (Vector3(attack_dir_x * 18.0, 0.0, aim_z) - ball.global_position).normalized()
			var pwr_ratio: float = clampf(current_input.shoot_power, 0.45, 1.0) if is_human_controlled else 0.78
			var power: float = lerpf(11.4, 16.4, pwr_ratio) * (1.0 if is_human_controlled else difficulty_mult)
			ball.kick(shoot_dir, power, lerpf(0.06, 0.20, pwr_ratio))
			kick_anim_timer = 0.38
			ball_kicked.emit()
			kick_cooldown = 0.32
			return

		if current_input.through_just_pressed or current_input.pass_just_pressed:
			var lead: float = 3.8 if current_input.through_just_pressed else 0.9
			var mate: FutsalPlayer = _find_best_pass_target(false)
			if mate != null:
				var sp: Vector3 = Vector3(clampf(mate.global_position.x + attack_dir_x * lead, -16.5, 16.5), 0.25, clampf(mate.global_position.z, -7.2, 7.2))
				ball.kick((sp - ball.global_position).normalized(), clampf(ball.global_position.distance_to(sp) * 0.88, 7.6, 13.5), 0.04)
			else:
				ball.kick(facing_dir, 10.2, 0.04)
			kick_anim_timer = 0.32
			ball_kicked.emit()
			kick_cooldown = 0.28
			return

		var d_off: float = 0.85 if skill_timer > 0.0 else 0.72
		var t_pos: Vector3 = global_position + facing_dir * d_off
		var pull: Vector3 = (t_pos - ball.global_position) * 14.5
		ball.linear_velocity.x = lerpf(ball.linear_velocity.x, pull.x + velocity.x, clampf(delta * 16.0, 0.0, 1.0))
		ball.linear_velocity.z = lerpf(ball.linear_velocity.z, pull.z + velocity.z, clampf(delta * 16.0, 0.0, 1.0))

func _find_best_pass_target(allow_any: bool) -> FutsalPlayer:
	var best: FutsalPlayer = null
	var best_score: float = -999.0
	for mate in teammates:
		var mp: FutsalPlayer = mate as FutsalPlayer
		if mp == null or mp == self or mp.role == "gk":
			continue
		var diff: Vector3 = mp.global_position - global_position
		var dist: float = diff.length()
		if dist < 2.2 or dist > 24.0:
			continue
		var align: float = facing_dir.dot(diff.normalized())
		if not allow_any and align < 0.05:
			continue
		var sc: float = align * 2.0 + (diff.x * attack_dir_x) * 0.08 - (dist * 0.03)
		if sc > best_score:
			best_score = sc
			best = mp
	return best

func _get_separation_force() -> Vector3:
	var sep: Vector3 = Vector3.ZERO
	for mate in teammates:
		var mp: FutsalPlayer = mate as FutsalPlayer
		if mp == null or mp == self:
			continue
		var diff: Vector3 = global_position - mp.global_position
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
		var in_spd: float = ball.linear_velocity.x * (-attack_dir_x)
		if gk_dive_timer <= 0.0 and in_spd > 5.8 and absf(ball.global_position.x - global_position.x) < 9.0 and absf(ball.global_position.z) < 2.4:
			var dz: float = ball.global_position.z - global_position.z
			gk_dive_dir = signf(dz) if absf(dz) > 0.12 else 1.0
			gk_dive_timer = 0.45
		if gk_dive_timer > 0.0:
			current_input.move_vector = Vector2(0.0, gk_dive_dir)
			current_input.sprint = true
			return
		var diff_gk: Vector3 = Vector3(-attack_dir_x * 16.6 - global_position.x, 0.0, clampf(ball.global_position.z, -1.4, 1.4) - global_position.z)
		current_input.move_vector = Vector2(diff_gk.x, diff_gk.z).normalized() if diff_gk.length() > 0.15 else Vector2.ZERO
		current_input.sprint = false
		return

	var dist_b: float = global_position.distance_to(ball.global_position)
	var is_closest: bool = _am_i_closest()
	var team_ball: bool = _team_has_ball()
	var sep: Vector3 = _get_separation_force()

	if dist_b <= 1.15:
		var goal_d: float = absf((attack_dir_x * 18.0) - global_position.x)
		if goal_d < 10.5 and absf(global_position.z) < 5.2:
			current_input.shoot_just_pressed = true
			current_input.move_vector = Vector2(attack_dir_x, 0.0)
			return
		if _find_best_pass_target(true) != null and (absf(global_position.z) > 6.8 or randf() < 0.055 * difficulty_mult):
			current_input.pass_just_pressed = true
		var to_g: Vector3 = Vector3(attack_dir_x * 15.0 - global_position.x, 0.0, -global_position.z * 0.45).normalized()
		current_input.move_vector = Vector2(to_g.x, to_g.z)
		current_input.sprint = goal_d > 12.0
		return

	if (is_closest and not team_ball) or is_second_presser:
		var chase: Vector3 = Vector3(ball.global_position.x - global_position.x, 0.0, ball.global_position.z - global_position.z)
		var desired: Vector3 = (chase.normalized() + sep * 0.35) if chase.length() > 0.2 else sep
		current_input.move_vector = Vector2(desired.x, desired.z).normalized() if desired.length() > 0.1 else Vector2.ZERO
		current_input.sprint = chase.length() > 4.2 or is_second_presser
		if dist_b < 1.75 and randf() < 0.06 * difficulty_mult:
			current_input.tackle_just_pressed = true
		return

	var shift_x: float = clampf(ball.global_position.x * 0.42, -7.5, 7.5)
	var tact: Vector3 = home_anchor + Vector3(shift_x + (attack_dir_x * 3.0 if team_ball else -attack_dir_x * 2.4), 0.0, ball.global_position.z * 0.22)
	tact.x = clampf(tact.x, -14.8, 14.8)
	tact.z = clampf(tact.z, -6.8, 6.8)
	var from_b: Vector3 = Vector3(global_position.x - ball.global_position.x, 0.0, global_position.z - ball.global_position.z)
	var avoid: Vector3 = from_b.normalized() * 1.8 if (from_b.length() > 0.01 and from_b.length() < 3.6) else Vector3.ZERO
	var to_spot: Vector3 = Vector3(tact.x - global_position.x, 0.0, tact.z - global_position.z) + sep + avoid
	current_input.move_vector = Vector2(to_spot.x, to_spot.z).normalized() if to_spot.length() > 0.5 else Vector2.ZERO
	current_input.sprint = to_spot.length() > 6.5

func _am_i_closest() -> bool:
	var my_d: float = global_position.distance_to(ball.global_position)
	for mate in teammates:
		var mp: FutsalPlayer = mate as FutsalPlayer
		if mp != null and mp != self and mp.role != "gk" and mp.global_position.distance_to(ball.global_position) < my_d:
			return false
	return true

func _team_has_ball() -> bool:
	for mate in teammates:
		var mp: FutsalPlayer = mate as FutsalPlayer
		if mp != null and mp.global_position.distance_to(ball.global_position) < 1.55:
			return true
	return false

# END_OF_FILE
