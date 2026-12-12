extends Node3D

var pitch: Node3D
var ball: RigidBody3D
var hud: CanvasLayer
var cam: Camera3D
var home_players: Array = []
var away_players: Array = []
var controlled_player: CharacterBody3D
var home_score := 0
var away_score := 0
var match_time := 180.0
var is_in_menu := true
var is_paused := false
var is_over := false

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
	var bad := []
	if s_pitch == null or not s_pitch.can_instantiate(): bad.append("futsal_pitch.gd")
	if s_ball == null or not s_ball.can_instantiate(): bad.append("futsal_ball.gd")
	if s_player == null or not s_player.can_instantiate(): bad.append("futsal_player.gd")
	if s_hud == null or not s_hud.can_instantiate(): bad.append("match_hud.gd")
	if bad.size() > 0:
		_show_err("FIX FILE:\n" + "\n".join(bad))
		return

	pitch = s_pitch.new()
	pitch.goal_scored.connect(_on_goal)
	add_child(pitch)
	ball = s_ball.new()
	add_child(ball)

	var h_pos := [Vector3(-16.6,0.1,0), Vector3(-9.5,0.1,0), Vector3(-4.5,0.1,-5.2), Vector3(-4.5,0.1,5.2), Vector3(-1.4,0.1,0)]
	var a_pos := [Vector3(16.6,0.1,0), Vector3(9.5,0.1,0), Vector3(4.5,0.1,-5.2), Vector3(4.5,0.1,5.2), Vector3(2.8,0.1,0)]
	var roles := ["gk", "fixo", "ala_l", "ala_r", "pivo"]
	for i in 5:
		var hp = s_player.new()
		hp.team_id = "home"; hp.role = roles[i]; hp.attack_dir_x = 1.0; hp.home_anchor = h_pos[i]; hp.ball = ball
		hp.jersey_color = Color(0.95,0.55,0.1) if i == 0 else Color(0.1,0.48,0.96)
		add_child(hp); home_players.append(hp)

		var ap = s_player.new()
		ap.team_id = "away"; ap.role = roles[i]; ap.attack_dir_x = -1.0; ap.home_anchor = a_pos[i]; ap.ball = ball
		ap.jersey_color = Color(0.15,0.8,0.38) if i == 0 else Color(0.88,0.16,0.22)
		add_child(ap); away_players.append(ap)

	for p in home_players: p.teammates = home_players; p.opponents = away_players
	for p in away_players: p.teammates = away_players; p.opponents = home_players
	_select_player(home_players[4])

	cam = Camera3D.new(); cam.fov = 44.0; cam.position = Vector3(0, 13.5, 17.5); add_child(cam)
	hud = s_hud.new()
	hud.start_match_requested.connect(_start_match)
	hud.menu_requested.connect(func(): is_in_menu = true; _freeze(true); hud.show_menu())
	hud.switch_requested.connect(_switch_player)
	add_child(hud)
	_kickoff(); _freeze(true)

func _select_player(t) -> void:
	for p in home_players: p.is_human_controlled = (p == t)
	controlled_player = t

func _freeze(f: bool) -> void:
	for p in home_players: p.match_frozen = f
	for p in away_players: p.match_frozen = f

func _start_match(diff: int, dur: int) -> void:
	var mult = [0.82, 1.0, 1.18][clampi(diff, 0, 2)]
	for p in away_players: p.difficulty_mult = mult
	home_score = 0; away_score = 0; match_time = float(dur)
	is_in_menu = false; is_paused = false; is_over = false
	hud.hide_banner(); hud.update_score(0, 0); hud.update_timer(match_time)
	_kickoff(); _freeze(false)

func _physics_process(delta: float) -> void:
	if pitch == null or controlled_player == null: return
	if not is_in_menu and not is_over and not is_paused:
		match_time = maxf(0.0, match_time - delta)
		hud.update_timer(match_time)
		if match_time <= 0.0:
			is_over = true; _freeze(true)
			hud.show_banner("YOU WIN!" if home_score > away_score else "FULL TIME")
		var has_b = controlled_player.global_position.distance_to(ball.global_position) < 1.5
		hud.set_action_mode(has_b)
		controlled_player.current_input.move_vector = hud.input_state.move_vector
		controlled_player.current_input.sprint = hud.input_state.sprint
		controlled_player.current_input.pass_just_pressed = hud.input_state.pass_just_pressed
		controlled_player.current_input.shoot_just_pressed = hud.input_state.shoot_just_pressed
		if absf(ball.global_position.z) > 9.18 or (absf(ball.global_position.x) > 18.18 and absf(ball.global_position.z) >= 1.55):
			_out_of_bounds()
	else:
		controlled_player.current_input.move_vector = Vector2.ZERO
		controlled_player.current_input.sprint = false
	hud.input_state.reset_triggers()
	var focus = ball.global_position.lerp(controlled_player.global_position, 0.35)
	cam.position = cam.position.lerp(Vector3(clampf(focus.x,-9.5,9.5), 13.2, clampf(focus.z*0.42+16.8,13.8,19.5)), clampf(delta*5.5,0.0,1.0))
	cam.look_at(Vector3(focus.x*0.85, 0.7, focus.z*0.55-0.8), Vector3.UP)

func _switch_player() -> void:
	if controlled_player.global_position.distance_to(ball.global_position) < 1.5: return
	var best = controlled_player; var bd := 999.0
	for p in home_players:
		if p.role != "gk" and p.global_position.distance_to(ball.global_position) < bd:
			bd = p.global_position.distance_to(ball.global_position); best = p
	_select_player(best)

func _out_of_bounds() -> void:
	if is_paused or is_over: return
	is_paused = true; _freeze(true); hud.show_banner("OUT OF BOUNDS")
	await get_tree().create_timer(0.9).timeout
	if is_over or is_in_menu: return
	hud.hide_banner()
	var bp = ball.global_position
	ball.reset_to(Vector3(clampf(bp.x, -16.5, 16.5), 0.25, clampf(bp.z, -8.5, 8.5)))
	_freeze(false); is_paused = false

func _on_goal(team: String) -> void:
	if is_paused or is_over or is_in_menu: return
	is_paused = true; _freeze(true)
	if team == "home": home_score += 1; hud.show_banner("GOAL! HOME")
	else: away_score += 1; hud.show_banner("GOAL! AWAY")
	hud.update_score(home_score, away_score)
	await get_tree().create_timer(1.6).timeout
	if not is_over and not is_in_menu:
		hud.hide_banner(); _kickoff(); _freeze(false); is_paused = false

func _kickoff() -> void:
	ball.reset_to(Vector3(0, 0.35, 0))
	for p in home_players: p.global_position = p.home_anchor; p.velocity = Vector3.ZERO
	for p in away_players: p.global_position = p.home_anchor; p.velocity = Vector3.ZERO
	_select_player(home_players[4])
