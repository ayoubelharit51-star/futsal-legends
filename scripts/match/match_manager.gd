extends Node3D

var pitch: Node3D
var ball: RigidBody3D
var hud: CanvasLayer
var cam: Camera3D
var player_script: Script

var home_players: Array = []
var away_players: Array = []
var controlled_player: CharacterBody3D

var home_team_idx: int = 0
var away_team_idx: int = 1
var away_diff_mult: float = 1.0

var home_score: int = 0
var away_score: int = 0
var home_fouls: int = 0
var away_fouls: int = 0
var current_half: int = 1
var half_duration: float = 120.0
var match_time: float = 120.0

var is_in_menu: bool = true
var is_paused: bool = false
var is_over: bool = false
var oob_cooldown: float = 0.0

var set_piece_timer: float = 0.0
var set_piece_spot: Vector3 = Vector3.ZERO
var set_piece_taker: CharacterBody3D = null
var set_piece_is_penalty: bool = false

func _show_err(txt: String) -> void:
	var cl := CanvasLayer.new()
	add_child(cl)
	var lbl := Label.new()
	lbl.set_anchors_preset(Control.PRESET_FULL_RECT)
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", 28)
	lbl.text = txt
	cl.add_child(lbl)

func _ready() -> void:
	var s_pitch = load("res://scripts/match/futsal_pitch.gd")
	var s_ball = load("res://scripts/match/futsal_ball.gd")
	var s_player = load("res://scripts/match/futsal_player.gd")
	var s_hud = load("res://scripts/ui/match_hud.gd")

	var bad: Array[String] = []
	if s_pitch == null or not s_pitch.can_instantiate():
		bad.append("futsal_pitch.gd")
	if s_ball == null or not s_ball.can_instantiate():
		bad.append("futsal_ball.gd")
	if s_player == null or not s_player.can_instantiate():
		bad.append("futsal_player.gd")
	if s_hud == null or not s_hud.can_instantiate():
		bad.append("match_hud.gd")

	if bad.size() > 0:
		_show_err("FIX FILE:\n" + "\n".join(bad))
		return

	player_script = s_player

	pitch = s_pitch.new()
	pitch.goal_scored.connect(_on_goal)
	add_child(pitch)

	ball = s_ball.new()
	add_child(ball)

	cam = Camera3D.new()
	cam.fov = 44.0
	cam.position = Vector3(0.0, 13.5, 17.5)
	add_child(cam)

	hud = s_hud.new()
	hud.start_match_requested.connect(_start_match)
	hud.menu_requested.connect(_open_menu)
	hud.switch_requested.connect(_switch_player)
	add_child(hud)

	_rebuild_teams(0, 1, 1.0)
	_kickoff()
	_freeze(true)

func _rebuild_teams(h_idx: int, a_idx: int, diff_mult: float) -> void:
	for p in home_players:
		if p != null:
			p.queue_free()
	for p in away_players:
		if p != null:
			p.queue_free()
	home_players.clear()
	away_players.clear()

	var h_data: Dictionary = hud.get_team_data(h_idx)
	var a_data: Dictionary = hud.get_team_data(a_idx)

	var h_jersey: Color = h_data["jersey"]
	var h_shorts: Color = h_data["shorts"]
	var a_jersey: Color = a_data["jersey"]
	var a_shorts: Color = a_data["shorts"]

	var h_gk_col := Color(0.95, 0.55, 0.10)
	var a_gk_col := Color(0.15, 0.80, 0.38)
	if h_jersey.r > 0.7 and h_jersey.g > 0.6:
		h_gk_col = Color(0.14, 0.22, 0.38)
	if a_jersey.r > 0.7 and a_jersey.g > 0.6:
		a_gk_col = Color(0.14, 0.22, 0.38)

	var roles := ["gk", "fixo", "ala_l", "ala_r", "pivo"]
	for i in range(5):
		var hp = player_script.new()
		hp.team_id = "home"
		hp.role = roles[i]
		hp.ball = ball
		hp.jersey_color = h_gk_col if i == 0 else h_jersey
		hp.shorts_color = Color(0.10, 0.12, 0.18) if i == 0 else h_shorts
		hp.ball_kicked.connect(pitch.play_kick)
		hp.foul_committed.connect(_on_foul)
		add_child(hp)
		home_players.append(hp)

		var ap = player_script.new()
		ap.team_id = "away"
		ap.role = roles[i]
		ap.ball = ball
		ap.difficulty_mult = diff_mult
		ap.jersey_color = a_gk_col if i == 0 else a_jersey
		ap.shorts_color = Color(0.10, 0.12, 0.18) if i == 0 else a_shorts
		ap.ball_kicked.connect(pitch.play_kick)
		ap.foul_committed.connect(_on_foul)
		add_child(ap)
		away_players.append(ap)

	for p in home_players:
		p.teammates = home_players
		p.opponents = away_players
	for p in away_players:
		p.teammates = away_players
		p.opponents = home_players

	_apply_half_sides(1)
	_select_player(home_players[4])

func _apply_half_sides(half_num: int) -> void:
	var dir_sign := 1.0 if half_num == 1 else -1.0
	var base_home := [
		Vector3(-16.6, 0.1, 0.0),
		Vector3(-9.5, 0.1, 0.0),
		Vector3(-4.5, 0.1, -5.2),
		Vector3(-4.5, 0.1, 5.2),
		Vector3(-1.4, 0.1, 0.0)
	]
	var base_away := [
		Vector3(16.6, 0.1, 0.0),
		Vector3(9.5, 0.1, 0.0),
		Vector3(4.5, 0.1, -5.2),
		Vector3(4.5, 0.1, 5.2),
		Vector3(2.8, 0.1, 0.0)
	]
	for i in range(5):
		var hp = home_players[i]
		hp.attack_dir_x = dir_sign
		hp.home_anchor = Vector3(base_home[i].x * dir_sign, 0.1, base_home[i].z)
		hp.facing_dir = Vector3(dir_sign, 0.0, 0.0)

		var ap = away_players[i]
		ap.attack_dir_x = -dir_sign
		ap.home_anchor = Vector3(base_away[i].x * dir_sign, 0.1, base_away[i].z)
		ap.facing_dir = Vector3(-dir_sign, 0.0, 0.0)

func _select_player(t) -> void:
	for p in home_players:
		p.is_human_controlled = (p == t)
	controlled_player = t

func _freeze(f: bool) -> void:
	for p in home_players:
		p.match_frozen = f
	for p in away_players:
		p.match_frozen = f

func _clear_set_piece_state() -> void:
	set_piece_timer = 0.0
	set_piece_taker = null
	set_piece_is_penalty = false
	hud.update_set_piece_timer(0.0)
	for p in home_players:
		p.is_set_piece_taker = false
	for p in away_players:
		p.is_set_piece_taker = false

func _open_menu() -> void:
	is_in_menu = true
	_clear_set_piece_state()
	_freeze(true)
	hud.show_menu()

func _start_match(h_idx: int, a_idx: int, diff: int, half_dur_sec: int) -> void:
	home_team_idx = h_idx
	away_team_idx = a_idx
	away_diff_mult = [0.82, 1.0, 1.18][clampi(diff, 0, 2)]

	home_score = 0
	away_score = 0
	home_fouls = 0
	away_fouls = 0
	current_half = 1
	half_duration = float(half_dur_sec)
	match_time = half_duration
	oob_cooldown = 0.0
	is_in_menu = false
	is_paused = false
	is_over = false

	_rebuild_teams(home_team_idx, away_team_idx, away_diff_mult)
	_clear_set_piece_state()
	hud.hide_banner()
	hud.update_score(0, 0)
	hud.update_fouls(0, 0)
	hud.update_half(1)
	hud.update_timer(match_time)
	_kickoff()
	_freeze(false)
	pitch.play_whistle()

func _physics_process(delta: float) -> void:
	if pitch == null or controlled_player == null or home_players.size() < 5:
		return

	if oob_cooldown > 0.0:
		oob_cooldown -= delta

	# إدارة عداد الـ 4 ثواني لتنفيذ التماس والركنية
	if set_piece_timer > 0.0 and not is_paused and not is_in_menu:
		if set_piece_taker == null or not set_piece_taker.is_set_piece_taker or ball.global_position.distance_to(set_piece_spot) > 0.85:
			_clear_set_piece_state()
		else:
			set_piece_timer = maxf(0.0, set_piece_timer - delta)
			hud.update_set_piece_timer(set_piece_timer)
			if set_piece_timer <= 0.0:
				var taker_ref = set_piece_taker
				var was_pen := set_piece_is_penalty
				_clear_set_piece_state()
				if taker_ref != null:
					taker_ref.is_set_piece_taker = true
					if was_pen:
						taker_ref.current_input.shoot_just_pressed = true
					else:
						taker_ref.current_input.pass_just_pressed = true

	if not is_in_menu and not is_over and not is_paused:
		match_time = maxf(0.0, match_time - delta)
		hud.update_timer(match_time)
		if match_time <= 0.0:
			_handle_period_end()
			return

		if set_piece_taker == null:
			_auto_switch_receiver()

		var has_b := controlled_player.global_position.distance_to(ball.global_position) < 1.55 or controlled_player.is_set_piece_taker
		hud.set_action_mode(has_b)

		_update_second_man_press(has_b)

		controlled_player.current_input.move_vector = hud.input_state.move_vector
		controlled_player.current_input.sprint = hud.input_state.sprint
		controlled_player.current_input.pass_just_pressed = hud.input_state.pass_just_pressed
		controlled_player.current_input.through_just_pressed = hud.input_state.through_just_pressed
		controlled_player.current_input.skill_just_pressed = hud.input_state.skill_just_pressed
		controlled_player.current_input.tackle_just_pressed = hud.input_state.tackle_just_pressed
		controlled_player.current_input.shoot_just_pressed = hud.input_state.shoot_just_pressed
		controlled_player.current_input.shoot_power = hud.input_state.shoot_power

		if oob_cooldown <= 0.0 and set_piece_taker == null:
			_check_out_of_bounds()
	else:
		controlled_player.current_input.move_vector = Vector2.ZERO
		controlled_player.current_input.sprint = false

	hud.input_state.reset_triggers()
	_update_radar_positions()

	var focus: Vector3 = ball.global_position.lerp(controlled_player.global_position, 0.35)
	var target_cam := Vector3(clampf(focus.x, -9.5, 9.5), 13.2, clampf(focus.z * 0.42 + 16.8, 13.8, 19.5))
	cam.position = cam.position.lerp(target_cam, clampf(delta * 5.5, 0.0, 1.0))
	cam.look_at(Vector3(focus.x * 0.85, 0.7, focus.z * 0.55 - 0.8), Vector3.UP)

func _update_second_man_press(has_b: bool) -> void:
	for p in home_players:
		p.is_second_presser = false
	if has_b or not hud.input_state.second_man_press:
		return
	var best_presser = null
	var bd := 999.0
	for p in home_players:
		if p == controlled_player or p.role == "gk":
			continue
		var d: float = p.global_position.distance_to(ball.global_position)
		if d < bd:
			bd = d
			best_presser = p
	if best_presser != null:
		best_presser.is_second_presser = true

func _handle_period_end() -> void:
	is_paused = true
	_clear_set_piece_state()
	_freeze(true)
	pitch.play_whistle()

	if current_half == 1:
		hud.show_banner("HALF TIME")
		await get_tree().create_timer(1.7).timeout
		if is_in_menu:
			return
		current_half = 2
		home_fouls = 0
		away_fouls = 0
		match_time = half_duration
		hud.hide_banner()
		hud.update_half(2)
		hud.update_fouls(0, 0)
		hud.update_timer(match_time)
		_apply_half_sides(2)
		_kickoff()
		_freeze(false)
		is_paused = false
		pitch.play_whistle()
	else:
		is_over = true
		var msg := "YOU WIN!" if home_score > away_score else ("DRAW MATCH" if home_score == away_score else "FULL TIME")
		hud.show_banner(msg)

func _update_radar_positions() -> void:
	var h_pts: Array = []
	var a_pts: Array = []
	for p in home_players:
		h_pts.append(p.global_position)
	for p in away_players:
		a_pts.append(p.global_position)
	hud.update_radar(h_pts, a_pts, ball.global_position)

func _auto_switch_receiver() -> void:
	for p in home_players:
		if p == controlled_player or p.role == "gk":
			continue
		if p.global_position.distance_to(ball.global_position) < 0.95 and controlled_player.global_position.distance_to(ball.global_position) > 2.2:
			_select_player(p)
			break

func _switch_player() -> void:
	if controlled_player.global_position.distance_to(ball.global_position) < 1.55 or set_piece_taker != null:
		return
	var best = controlled_player
	var bd := 999.0
	for p in home_players:
		if p.role != "gk" and p.global_position.distance_to(ball.global_position) < bd:
			bd = p.global_position.distance_to(ball.global_position)
			best = p
	_select_player(best)

func _on_foul(offender_team: String, spot: Vector3) -> void:
	if is_paused or is_over or is_in_menu or oob_cooldown > 0.0:
		return
	var taker_team := "away" if offender_team == "home" else "home"
	var is_ten_meter := false
	if offender_team == "home":
		home_fouls += 1
		is_ten_meter = home_fouls >= 6
	else:
		away_fouls += 1
		is_ten_meter = away_fouls >= 6
	hud.update_fouls(home_fouls, away_fouls)

	if is_ten_meter:
		var attack_sign := 1.0 if ((taker_team == "home" and current_half == 1) or (taker_team == "away" and current_half == 2)) else -1.0
		var pen_spot := Vector3(attack_sign * 8.0, 0.25, 0.0)
		_trigger_set_piece("10M PENALTY!", pen_spot, taker_team, true)
	else:
		var safe_spot := Vector3(clampf(spot.x, -15.5, 15.5), 0.25, clampf(spot.z, -7.5, 7.5))
		_trigger_set_piece("FOUL - FREE KICK", safe_spot, taker_team, false)

func _check_out_of_bounds() -> void:
	var bp: Vector3 = ball.global_position
	var last_team: String = ball.get_meta("last_team", "home")

	if absf(bp.z) > 9.15:
		var spot := Vector3(clampf(bp.x, -16.0, 16.0), 0.25, signf(bp.z) * 8.10)
		var taker_team := "away" if last_team == "home" else "home"
		_trigger_set_piece("KICK-IN", spot, taker_team, false)
		return

	if absf(bp.x) > 18.15 and absf(bp.z) >= 1.55:
		var right_goal_owner := "home" if current_half == 1 else "away"
		var left_goal_owner := "away" if current_half == 1 else "home"
		if bp.x > 0.0:
			if last_team == right_goal_owner:
				_trigger_set_piece("GOAL CLEARANCE", Vector3(15.2, 0.25, 0.0), left_goal_owner, false)
			else:
				_trigger_set_piece("CORNER KICK", Vector3(16.8, 0.25, signf(bp.z) * 8.05), right_goal_owner, false)
		else:
			if last_team == left_goal_owner:
				_trigger_set_piece("GOAL CLEARANCE", Vector3(-15.2, 0.25, 0.0), right_goal_owner, false)
			else:
				_trigger_set_piece("CORNER KICK", Vector3(-16.8, 0.25, signf(bp.z) * 8.05), left_goal_owner, false)

func _trigger_set_piece(title: String, spot: Vector3, taker_team: String, is_pen: bool) -> void:
	if is_paused or is_over:
		return
	is_paused = true
	oob_cooldown = 2.6
	_clear_set_piece_state()
	_freeze(true)
	pitch.play_whistle()
	hud.show_banner(title)

	await get_tree().create_timer(0.85).timeout
	if is_over or is_in_menu:
		return

	hud.hide_banner()
	ball.reset_to(spot)

	for p in home_players:
		p.velocity = Vector3.ZERO
		if p.role != "gk":
			p.global_position = p.home_anchor
	for p in away_players:
		p.velocity = Vector3.ZERO
		if p.role != "gk":
			p.global_position = p.home_anchor

	var inward := Vector3(-spot.x * 0.25, 0.0, -spot.z).normalized()
	if is_pen or title == "GOAL CLEARANCE" or inward.length() < 0.1:
		var attack_sign := 1.0 if ((taker_team == "home" and current_half == 1) or (taker_team == "away" and current_half == 2)) else -1.0
		inward = Vector3(attack_sign, 0.0, 0.0)

	var chosen_taker: CharacterBody3D = null
	if taker_team == "home":
		if title == "GOAL CLEARANCE":
			chosen_taker = home_players[0]
		elif is_pen:
			chosen_taker = home_players[4]
		else:
			chosen_taker = home_players[2] if spot.z < 0.0 else home_players[3]
		chosen_taker.global_position = Vector3(clampf(spot.x - inward.x * 0.72, -17.4, 17.4), 0.1, clampf(spot.z - inward.z * 0.72, -8.4, 8.4))
		chosen_taker.facing_dir = inward
		chosen_taker.kick_cooldown = 0.0
		if chosen_taker.role != "gk":
			_select_player(chosen_taker)
	else:
		if title == "GOAL CLEARANCE":
			chosen_taker = away_players[0]
		elif is_pen:
			chosen_taker = away_players[4]
		else:
			chosen_taker = away_players[2] if spot.z < 0.0 else away_players[3]
		chosen_taker.global_position = Vector3(clampf(spot.x - inward.x * 0.72, -17.4, 17.4), 0.1, clampf(spot.z - inward.z * 0.72, -8.4, 8.4))
		chosen_taker.facing_dir = inward
		chosen_taker.kick_cooldown = 0.0

	chosen_taker.is_set_piece_taker = true
	chosen_taker.set_piece_inward = inward
	chosen_taker.set_piece_ai_delay = 0.75

	set_piece_spot = spot
	set_piece_taker = chosen_taker
	set_piece_is_penalty = is_pen
	set_piece_timer = 4.0
	hud.update_set_piece_timer(4.0)

	_freeze(false)
	is_paused = false

func _on_goal(goal_side_team: String) -> void:
	if is_paused or is_over or is_in_menu:
		return
	is_paused = true
	oob_cooldown = 2.6
	_clear_set_piece_state()
	_freeze(true)
	pitch.play_goal()

	var home_scored := (goal_side_team == "home" and current_half == 1) or (goal_side_team == "away" and current_half == 2)
	if home_scored:
		home_score += 1
		hud.show_banner("GOAL! %s" % hud.get_team_data(home_team_idx)["name"])
	else:
		away_score += 1
		hud.show_banner("GOAL! %s" % hud.get_team_data(away_team_idx)["name"])

	hud.update_score(home_score, away_score)
	await get_tree().create_timer(1.7).timeout
	if not is_over and not is_in_menu:
		hud.hide_banner()
		_kickoff()
		_freeze(false)
		is_paused = false
		pitch.play_whistle()

func _kickoff() -> void:
	ball.reset_to(Vector3(0.0, 0.35, 0.0))
	for p in home_players:
		p.global_position = p.home_anchor
		p.velocity = Vector3.ZERO
	for p in away_players:
		p.global_position = p.home_anchor
		p.velocity = Vector3.ZERO
	_select_player(home_players[4])
