extends Node3D

var pitch: Node3D
var ball: RigidBody3D
var hud: CanvasLayer
var cam: Camera3D

var home_players: Array = []
var away_players: Array = []
var controlled_player: CharacterBody3D

var home_score: int = 0
var away_score: int = 0
var match_time: float = 180.0
var is_in_menu: bool = true
var is_event_pause: bool = false
var is_match_over: bool = false

func _show_boot_error(msg: String) -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.14, 0.04, 0.06, 1.0)
	layer.add_child(bg)
	var lbl := Label.new()
	lbl.set_anchors_preset(Control.PRESET_FULL_RECT)
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl.add_theme_font_size_override("font_size", 28)
	lbl.modulate = Color(1.0, 0.85, 0.2)
	lbl.text = msg
	layer.add_child(lbl)

func _ready() -> void:
	var pitch_script := load("res://scripts/match/futsal_pitch.gd")
	var ball_script := load("res://scripts/match/futsal_ball.gd")
	var player_script := load("res://scripts/match/futsal_player.gd")
	var hud_script := load("res://scripts/ui/match_hud.gd")

	var broken: Array[String] = []
	if pitch_script == null or not pitch_script.can_instantiate():
		broken.append("scripts/match/futsal_pitch.gd")
	if ball_script == null or not ball_script.can_instantiate():
		broken.append("scripts/match/futsal_ball.gd")
	if player_script == null or not player_script.can_instantiate():
		broken.append("scripts/match/futsal_player.gd")
	if hud_script == null or not hud_script.can_instantiate():
		broken.append("scripts/ui/match_hud.gd")

	if broken.size() > 0:
		_show_boot_error("ERROR IN FILE:\n\n" + "\n".join(broken))
		return

	pitch = pitch_script.new()
	pitch.goal_scored.connect(_on_goal_scored)
	add_child(pitch)

	ball = ball_script.new()
	add_child(ball)

	_spawn_teams(player_script)

	cam = Camera3D.new()
	cam.fov = 44.0
	cam.position = Vector3(0.0, 13.5, 17.5)
	add_child(cam)

	hud = hud_script.new()
	hud.start_match_requested.connect(_on_start_match)
	hud.menu_requested.connect(_on_open_menu)
	hud.switch_requested.connect(_on_switch_requested)
	add_child(hud)

	_reset_kickoff()
	_set_all_frozen(true)

func _spawn_teams(player_script: Script) -> void:
	var home_defs := [
		{"role": "gk", "col": Color(0.95, 0.55, 0.10), "anchor": Vector3(-16.6, 0.1, 0.0)},
		{"role": "fixo", "col": Color(0.10, 0.48, 0.96), "anchor": Vector3(-9.5, 0.1, 0.0)},
		{"role": "ala_l", "col": Color(0.10, 0.48, 0.96), "anchor": Vector3(-4.5, 0.1, -5.2)},
		{"role": "ala_r", "col": Color(0.10, 0.48, 0.96), "anchor": Vector3(-4.5, 0.1, 5.2)},
		{"role": "pivo", "col": Color(0.10, 0.48, 0.96), "anchor": Vector3(-1.4, 0.1, 0.0)}
	]
	var away_defs := [
		{"role": "gk", "col": Color(0.15, 0.80, 0.38), "anchor": Vector3(16.6, 0.1, 0.0)},
		{"role": "fixo", "col": Color(0.88, 0.16, 0.22), "anchor": Vector3(9.5, 0.1, 0.0)},
		{"role": "ala_l", "col": Color(0.88, 0.16, 0.22), "anchor": Vector3(4.5, 0.1, -5.2)},
		{"role": "ala_r", "col": Color(0.88, 0.16, 0.22), "anchor": Vector3(4.5, 0.1, 5.2)},
		{"role": "pivo", "col": Color(0.88, 0.16, 0.22), "anchor": Vector3(2.8, 0.1, 0.0)}
	]

	for d in home_defs:
		var p = player_script.new()
		p.team_id = "home"
		p.role = d["role"]
		p.jersey_color = d["col"]
		p.attack_dir_x = 1.0
		p.home_anchor = d["anchor"]
		p.ball = ball
		add_child(p)
		home_players.append(p)

	for d in away_defs:
		var p = player_script.new()
		p.team_id = "away"
		p.role = d["role"]
		p.jersey_color = d["col"]
		p.attack_dir_x = -1.0
		p.home_anchor = d["anchor"]
		p.ball = ball
		add_child(p)
		away_players.append(p)

	for p in home_players:
		p.teammates = home_players
		p.opponents = away_players
	for p in away_players:
		p.teammates = away_players
		p.opponents = home_players

	_set_controlled_player(home_players[4])

func _set_controlled_player(target: CharacterBody3D) -> void:
	for p in home_players:
		p.is_human_controlled = (p == target)
	controlled_player = target

func _on_start_match(difficulty: int, duration_sec: int) -> void:
	var diff_mult := [0.82, 1.0, 1.18][clampi(difficulty, 0, 2)]
	for p in home_players:
		p.difficulty_mult = 1.0
	for p in away_players:
		p.difficulty_mult = diff_mult

	home_score = 0
	away_score = 0
	match_time = float(duration_sec)
	is_in_menu = false
	is_event_pause = false
	is_match_over = false
	hud.hide_banner()
	hud.update_score(home_score, away_score)
	hud.update_timer(match_time)
	_reset_kickoff()
	_set_all_frozen(false)

func _on_open_menu() -> void:
	is_in_menu = true
	_set_all_frozen(true)
	hud.show_menu()

func _set_all_frozen(frozen: bool) -> void:
	for p in home_players:
		p.match_frozen = frozen
	for p in away_players:
		p.match_frozen = frozen

func _physics_process(delta: float) -> void:
	if pitch == null or ball == null or hud == null or controlled_player == null:
		return

	if is_in_menu:
		_update_camera(delta)
		return

	if not is_match_over and not is_event_pause:
		match_time = maxf(0.0, match_time - delta)
		hud.update_timer(match_time)
		if match_time <= 0.0:
			is_match_over = true
			_set_all_frozen(true)
			var res := "YOU WIN!" if home_score > away_score else ("DRAW" if home_score == away_score else "FULL TIME")
			hud.show_banner(res)

	if not is_event_pause and not is_match_over:
		_auto_switch_to_receiver()
		var has_ball := controlled_player.global_position.distance_to(ball.global_position) < 1.5
		hud.set_action_mode(has_ball)

		controlled_player.current_input.move_vector = hud.input_state.move_vector
		controlled_player.current_input.sprint = hud.input_state.sprint
		controlled_player.current_input.pass_just_pressed = hud.input_state.pass_just_pressed
		controlled_player.current_input.shoot_just_pressed = hud.input_state.shoot_just_pressed
		_check_out_of_bounds()
	else:
		controlled_player.current_input.move_vector = Vector2.ZERO
		controlled_player.current_input.sprint = false

	hud.input_state.reset_triggers()
	_update_camera(delta)

func _auto_switch_to_receiver() -> void:
	for p in home_players:
		if p == controlled_player or p.role == "gk":
			continue
		if p.global_position.distance_to(ball.global_position) < 0.95 and controlled_player.global_position.distance_to(ball.global_position) > 2.2:
			_set_controlled_player(p)
			break

func _on_switch_requested() -> void:
	if controlled_player.global_position.distance_to(ball.global_position) < 1.5:
		return
	var best: CharacterBody3D = controlled_player
	var best_dist := 999.0
	for p in home_players:
		if p.role == "gk":
			continue
		var d := p.global_position.distance_to(ball.global_position)
		if d < best_dist:
			best_dist = d
			best = p
	_set_controlled_player(best)

func _check_out_of_bounds() -> void:
	var bp := ball.global_position
	var last_team: String = ball.get_meta("last_team", "home")

	if absf(bp.z) > 9.18:
		var spot := Vector3(clampf(bp.x, -17.0, 17.0), 0.25, signf(bp.z) * 8.85)
		var taker_team := "away" if last_team == "home" else "home"
		_trigger_set_piece("KICK-IN", spot, taker_team)
		return

	if absf(bp.x) > 18.18 and absf(bp.z) >= 1.55:
		if bp.x > 0.0:
			if last_team == "home":
				_trigger_set_piece("GOAL CLEARANCE", Vector3(15.5, 0.25, 0.0), "away")
			else:
				_trigger_set_piece("CORNER KICK", Vector3(17.7, 0.25, signf(bp.z) * 8.7), "home")
		else:
			if last_team == "away":
				_trigger_set_piece("GOAL CLEARANCE", Vector3(-15.5, 0.25, 0.0), "home")
			else:
				_trigger_set_piece("CORNER KICK", Vector3(-17.7, 0.25, signf(bp.z) * 8.7), "away")

func _trigger_set_piece(title: String, spot: Vector3, taker_team: String) -> void:
	if is_event_pause or is_match_over:
		return
	is_event_pause = true
	_set_all_frozen(true)
	hud.show_banner(title)

	await get_tree().create_timer(1.0).timeout
	if is_match_over or is_in_menu:
		return

	hud.hide_banner()
	ball.reset_to(spot)
	if taker_team == "home":
		var taker = home_players[2] if spot.z < 0.0 else home_players[3]
		taker.global_position = spot + Vector3(-0.6, 0.0, 0.0)
		_set_controlled_player(taker)
	else:
		var ai_taker = away_players[2] if spot.z < 0.0 else away_players[3]
		ai_taker.global_position = spot + Vector3(0.6, 0.0, 0.0)

	_set_all_frozen(false)
	is_event_pause = false

func _update_camera(delta: float) -> void:
	var focus := ball.global_position.lerp(controlled_player.global_position, 0.35)
	var target_pos := Vector3(clampf(focus.x, -9.5, 9.5), 13.2, clampf(focus.z * 0.42 + 16.8, 13.8, 19.5))
	cam.position = cam.position.lerp(target_pos, clampf(delta * 5.5, 0.0, 1.0))
	cam.look_at(Vector3(focus.x * 0.85, 0.7, focus.z * 0.55 - 0.8), Vector3.UP)

func _on_goal_scored(scoring_team: String) -> void:
	if is_event_pause or is_match_over or is_in_menu:
		return
	is_event_pause = true
	_set_all_frozen(true)
	if scoring_team == "home":
		home_score += 1
		hud.show_banner("GOAL! HOME SCORES")
	else:
		away_score += 1
		hud.show_banner("AWAY SCORES")
	hud.update_score(home_score, away_score)

	await get_tree().create_timer(1.8).timeout
	if not is_match_over and not is_in_menu:
		hud.hide_banner()
		_reset_kickoff()
		_set_all_frozen(false)
		is_event_pause = false

func _reset_kickoff() -> void:
	ball.reset_to(Vector3(0.0, 0.35, 0.0))
	for p in home_players:
		p.global_position = p.home_anchor
		p.velocity = Vector3.ZERO
	for p in away_players:
		p.global_position = p.home_anchor
		p.velocity = Vector3.ZERO
	_set_controlled_player(home_players[4])
