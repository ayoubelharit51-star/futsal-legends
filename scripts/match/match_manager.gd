class_name MatchManager
extends Node3D

var pitch: FutsalPitch
var ball: FutsalBall
var hud: MatchHUD
var cam: Camera3D

var human_player: FutsalPlayer
var ai_defender: FutsalPlayer
var ai_gk: FutsalPlayer

var home_score: int = 0
var away_score: int = 0
var match_time: float = 180.0
var is_goal_pause: bool = false
var is_match_over: bool = false

func _ready() -> void:
	pitch = FutsalPitch.new()
	pitch.goal_scored.connect(_on_goal_scored)
	add_child(pitch)

	ball = FutsalBall.new()
	add_child(ball)

	human_player = _spawn_player("home", "outfield", false, Color(0.12, 0.48, 0.96), 1.0)
	ai_defender = _spawn_player("away", "outfield", true, Color(0.88, 0.18, 0.22), -1.0)
	ai_gk = _spawn_player("away", "gk", true, Color(0.16, 0.82, 0.36), -1.0)

	cam = Camera3D.new()
	cam.fov = 46.0
	cam.position = Vector3(0.0, 14.5, 17.5)
	add_child(cam)

	hud = MatchHUD.new()
	hud.reset_requested.connect(_reset_full_match)
	add_child(hud)

	_reset_full_match()

func _spawn_player(team: String, p_role: String, ai_flag: bool, col: Color, atk_dir: float) -> FutsalPlayer:
	var p := FutsalPlayer.new()
	p.team_id = team
	p.role = p_role
	p.is_ai = ai_flag
	p.jersey_color = col
	p.attack_dir_x = atk_dir
	p.ball = ball
	add_child(p)
	return p

func _physics_process(delta: float) -> void:
	if not is_match_over and not is_goal_pause:
		match_time = maxf(0.0, match_time - delta)
		hud.update_timer(match_time)
		if match_time <= 0.0:
			is_match_over = true
			hud.show_banner("FULL TIME")

	if not is_goal_pause and not is_match_over:
		human_player.current_input.move_vector = hud.input_state.move_vector
		human_player.current_input.sprint = hud.input_state.sprint
		human_player.current_input.pass_just_pressed = hud.input_state.pass_just_pressed
		human_player.current_input.shoot_just_pressed = hud.input_state.shoot_just_pressed
	else:
		human_player.current_input.move_vector = Vector2.ZERO
		human_player.current_input.sprint = false

	hud.input_state.reset_triggers()
	_update_camera(delta)

func _update_camera(delta: float) -> void:
	var focus := ball.global_position.lerp(human_player.global_position, 0.35)
	var target_pos := Vector3(clampf(focus.x, -11.0, 11.0), 13.8, clampf(focus.z * 0.45 + 16.5, 13.5, 20.0))
	cam.position = cam.position.lerp(target_pos, clampf(delta * 5.0, 0.0, 1.0))
	cam.look_at(Vector3(focus.x * 0.85, 0.6, focus.z * 0.65), Vector3.UP)

func _on_goal_scored(scoring_team: String) -> void:
	if is_goal_pause or is_match_over:
		return
	is_goal_pause = true
	if scoring_team == "home":
		home_score += 1
		hud.show_banner("GOAL! YOU SCORE")
	else:
		away_score += 1
		hud.show_banner("AI SCORES!")
	hud.update_score(home_score, away_score)

	await get_tree().create_timer(1.8).timeout
	if not is_match_over:
		hud.hide_banner()
		_reset_kickoff()
		is_goal_pause = false

func _reset_kickoff() -> void:
	ball.reset_to(Vector3(0.0, 0.35, 0.0))
	human_player.global_position = Vector3(-4.0, 0.1, 0.0)
	human_player.velocity = Vector3.ZERO
	ai_defender.global_position = Vector3(5.5, 0.1, 0.0)
	ai_defender.velocity = Vector3.ZERO
	ai_gk.global_position = Vector3(16.6, 0.1, 0.0)
	ai_gk.velocity = Vector3.ZERO

func _reset_full_match() -> void:
	home_score = 0
	away_score = 0
	match_time = 180.0
	is_goal_pause = false
	is_match_over = false
	hud.hide_banner()
	hud.update_score(home_score, away_score)
	hud.update_timer(match_time)
	_reset_kickoff()
