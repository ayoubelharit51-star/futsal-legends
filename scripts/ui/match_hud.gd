class_name MatchHUD
extends CanvasLayer

signal start_match_requested(home_idx: int, away_idx: int, difficulty: int, half_duration_sec: int)
signal menu_requested
signal switch_requested

class FutsalRadar extends Control:
	var home_pts: Array = []
	var away_pts: Array = []
	var ball_pt: Vector2 = Vector2.ZERO

	func _draw() -> void:
		var rect := Rect2(Vector2.ZERO, size)
		draw_rect(rect, Color(0.05, 0.14, 0.28, 0.82), true)
		draw_rect(rect, Color(0.35, 0.78, 1.0, 0.75), false, 2.0)
		var mid_x := size.x * 0.5
		draw_line(Vector2(mid_x, 0.0), Vector2(mid_x, size.y), Color(1.0, 1.0, 1.0, 0.45), 1.5)
		draw_arc(Vector2(mid_x, size.y * 0.5), size.y * 0.22, 0.0, TAU, 24, Color(1.0, 1.0, 1.0, 0.45), 1.5)

		for p in home_pts:
			draw_circle(_map_pos(p), 4.0, Color(0.20, 0.65, 1.0))
		for p in away_pts:
			draw_circle(_map_pos(p), 4.0, Color(0.96, 0.26, 0.28))
		draw_circle(_map_pos(ball_pt), 3.5, Color(1.0, 0.92, 0.20))

	func _map_pos(world_pos: Vector3) -> Vector2:
		var nx := clampf((world_pos.x + 18.0) / 36.0, 0.04, 0.96)
		var nz := clampf((world_pos.z + 9.0) / 18.0, 0.06, 0.94)
		return Vector2(nx * size.x, nz * size.y)

var input_state: InputState = InputState.new()

const TEAMS := [
	{"code": "MAR", "name": "MOROCCO", "jersey": Color(0.80, 0.12, 0.16), "shorts": Color(0.08, 0.46, 0.22)},
	{"code": "BRA", "name": "BRAZIL", "jersey": Color(0.96, 0.80, 0.10), "shorts": Color(0.10, 0.36, 0.82)},
	{"code": "ESP", "name": "SPAIN", "jersey": Color(0.84, 0.14, 0.18), "shorts": Color(0.10, 0.20, 0.50)},
	{"code": "POR", "name": "PORTUGAL", "jersey": Color(0.66, 0.10, 0.16), "shorts": Color(0.08, 0.38, 0.20)},
	{"code": "FRA", "name": "FRANCE", "jersey": Color(0.10, 0.30, 0.80), "shorts": Color(0.95, 0.96, 0.98)},
	{"code": "ARG", "name": "ARGENTINA", "jersey": Color(0.34, 0.70, 0.96), "shorts": Color(0.10, 0.12, 0.16)}
]

var flag_textures: Array = []
var home_team_idx: int = 0
var away_team_idx: int = 1
var diff_index: int = 1
var time_index: int = 1

const DIFF_NAMES := ["AMATEUR", "PRO", "LEGEND"]
const HALF_MINS := [1, 2, 3]

var menu_overlay: Control
var hud_overlay: Control

var home_pick_btn: Button
var away_pick_btn: Button
var home_menu_flag: TextureRect
var away_menu_flag: TextureRect
var diff_btn: Button
var time_btn: Button

var home_hud_flag: TextureRect
var away_hud_flag: TextureRect
var home_code_lbl: Label
var away_code_lbl: Label
var score_label: Label
var half_label: Label
var timer_label: Label
var fps_label: Label
var banner_label: Label
var countdown_label: Label
var radar: FutsalRadar

var shoot_btn: Button
var pass_btn: Button
var through_btn: Button
var skill_btn: Button
var power_bar: ProgressBar

var is_charging_shot: bool = false
var current_charge: float = 0.45
var last_attack_mode: bool = true

var joy_touch_idx: int = -1
var joy_origin: Vector2 = Vector2.ZERO
var joy_radius: float = 76.0
var joy_base: Panel
var joy_knob: Panel

func _ready() -> void:
	_generate_all_flags()
	_build_in_match_hud()
	_build_main_menu()
	show_menu()

func get_team_data(idx: int) -> Dictionary:
	return TEAMS[clampi(idx, 0, TEAMS.size() - 1)]

func _process(delta: float) -> void:
	if not hud_overlay.visible:
		return
	fps_label.text = "FPS: %d" % Engine.get_frames_per_second()
	if is_charging_shot:
		current_charge = minf(1.0, current_charge + delta * 1.15)
		power_bar.value = current_charge * 100.0

func show_menu() -> void:
	menu_overlay.visible = true
	hud_overlay.visible = false
	joy_touch_idx = -1
	is_charging_shot = false
	power_bar.visible = false
	input_state.move_vector = Vector2.ZERO
	input_state.sprint = false

func show_match() -> void:
	menu_overlay.visible = false
	hud_overlay.visible = true
	home_hud_flag.texture = flag_textures[home_team_idx]
	away_hud_flag.texture = flag_textures[away_team_idx]
	home_code_lbl.text = TEAMS[home_team_idx]["code"]
	away_code_lbl.text = TEAMS[away_team_idx]["code"]

func _generate_all_flags() -> void:
	flag_textures.clear()
	for i in range(TEAMS.size()):
		flag_textures.append(_build_flag_texture(TEAMS[i]["code"]))

func _build_flag_texture(code: String) -> ImageTexture:
	var w := 48
	var h := 32
	var img := Image.create_empty(w, h, false, Image.FORMAT_RGBA8)
	if code == "MAR":
		img.fill(Color(0.76, 0.10, 0.15))
		var green := Color(0.0, 0.42, 0.20)
		img.fill_rect(Rect2i(18, 14, 12, 3), green)
		img.fill_rect(Rect2i(22, 10, 4, 12), green)
		img.fill_rect(Rect2i(20, 12, 8, 8), green)
	elif code == "BRA":
		img.fill(Color(0.0, 0.60, 0.24))
		var yellow := Color(0.98, 0.84, 0.05)
		for y in range(4, h - 4):
			var span := int((1.0 - absf(float(y) - 16.0) / 12.0) * 18.0)
			img.fill_rect(Rect2i(24 - span, y, span * 2, 1), yellow)
		img.fill_rect(Rect2i(20, 12, 8, 8), Color(0.05, 0.18, 0.56))
	elif code == "ESP":
		img.fill_rect(Rect2i(0, 0, w, 8), Color(0.78, 0.10, 0.14))
		img.fill_rect(Rect2i(0, 8, w, 16), Color(0.98, 0.76, 0.05))
		img.fill_rect(Rect2i(0, 24, w, 8), Color(0.78, 0.10, 0.14))
	elif code == "POR":
		img.fill_rect(Rect2i(0, 0, 19, h), Color(0.0, 0.42, 0.20))
		img.fill_rect(Rect2i(19, 0, w - 19, h), Color(0.80, 0.10, 0.14))
		img.fill_rect(Rect2i(16, 12, 6, 8), Color(0.98, 0.82, 0.12))
	elif code == "FRA":
		img.fill_rect(Rect2i(0, 0, 16, h), Color(0.05, 0.18, 0.62))
		img.fill_rect(Rect2i(16, 0, 16, h), Color(0.98, 0.98, 0.99))
		img.fill_rect(Rect2i(32, 0, 16, h), Color(0.84, 0.12, 0.18))
	else:
		img.fill_rect(Rect2i(0, 0, w, 10), Color(0.42, 0.72, 0.96))
		img.fill_rect(Rect2i(0, 10, w, 12), Color(0.98, 0.98, 0.99))
		img.fill_rect(Rect2i(0, 22, w, 10), Color(0.42, 0.72, 0.96))
		img.fill_rect(Rect2i(22, 14, 4, 4), Color(0.96, 0.74, 0.10))
	return ImageTexture.create_from_image(img)

func _build_main_menu() -> void:
	menu_overlay = Control.new()
	menu_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(menu_overlay)

	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.04, 0.07, 0.14, 0.86)
	menu_overlay.add_child(bg)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	menu_overlay.add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(600, 430)
	var c_style := StyleBoxFlat.new()
	c_style.bg_color = Color(0.07, 0.12, 0.22, 0.96)
	c_style.border_color = Color(0.20, 0.70, 1.0, 0.9)
	c_style.set_border_width_all(3)
	c_style.set_corner_radius_all(22)
	card.add_theme_stylebox_override("panel", c_style)
	center.add_child(card)

	var vbox := VBoxContainer.new()
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 14)
	card.add_child(vbox)

	var title := Label.new()
	title.text = "FUTSAL LEGENDS"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 40)
	title.modulate = Color(1.0, 0.85, 0.18)
	vbox.add_child(title)

	# صف اختيار المنتخبات بالأعلام
	var teams_row := HBoxContainer.new()
	teams_row.alignment = BoxContainer.ALIGNMENT_CENTER
	teams_row.add_theme_constant_override("separation", 16)
	vbox.add_child(teams_row)

	home_menu_flag = TextureRect.new()
	home_menu_flag.custom_minimum_size = Vector2(54, 36)
	home_menu_flag.texture = flag_textures[home_team_idx]
	teams_row.add_child(home_menu_flag)

	home_pick_btn = _make_menu_button("YOU: MOROCCO", Color(0.14, 0.44, 0.82), 46, 210)
	home_pick_btn.pressed.connect(func() -> void:
		home_team_idx = (home_team_idx + 1) % TEAMS.size()
		if home_team_idx == away_team_idx:
			home_team_idx = (home_team_idx + 1) % TEAMS.size()
		home_menu_flag.texture = flag_textures[home_team_idx]
		home_pick_btn.text = "YOU: %s" % TEAMS[home_team_idx]["name"]
	)
	teams_row.add_child(home_pick_btn)

	var vs_lbl := Label.new()
	vs_lbl.text = "VS"
	vs_lbl.add_theme_font_size_override("font_size", 22)
	vs_lbl.modulate = Color(1.0, 0.84, 0.2)
	teams_row.add_child(vs_lbl)

	away_pick_btn = _make_menu_button("CPU: BRAZIL", Color(0.76, 0.18, 0.22), 46, 210)
	away_pick_btn.pressed.connect(func() -> void:
		away_team_idx = (away_team_idx + 1) % TEAMS.size()
		if away_team_idx == home_team_idx:
			away_team_idx = (away_team_idx + 1) % TEAMS.size()
		away_menu_flag.texture = flag_textures[away_team_idx]
		away_pick_btn.text = "CPU: %s" % TEAMS[away_team_idx]["name"]
	)
	teams_row.add_child(away_pick_btn)

	away_menu_flag = TextureRect.new()
	away_menu_flag.custom_minimum_size = Vector2(54, 36)
	away_menu_flag.texture = flag_textures[away_team_idx]
	teams_row.add_child(away_menu_flag)

	var opt_row := HBoxContainer.new()
	opt_row.alignment = BoxContainer.ALIGNMENT_CENTER
	opt_row.add_theme_constant_override("separation", 16)
	vbox.add_child(opt_row)

	diff_btn = _make_menu_button("LEVEL: PRO", Color(0.18, 0.28, 0.46), 46, 240)
	diff_btn.pressed.connect(func() -> void:
		diff_index = (diff_index + 1) % DIFF_NAMES.size()
		diff_btn.text = "LEVEL: %s" % DIFF_NAMES[diff_index]
	)
	opt_row.add_child(diff_btn)

	time_btn = _make_menu_button("HALF: 2 MIN", Color(0.18, 0.28, 0.46), 46, 240)
	time_btn.pressed.connect(func() -> void:
		time_index = (time_index + 1) % HALF_MINS.size()
		time_btn.text = "HALF: %d MIN" % HALF_MINS[time_index]
	)
	opt_row.add_child(time_btn)

	var play_btn := _make_menu_button("KICK OFF (5v5)", Color(0.12, 0.65, 0.34), 60, 420)
	play_btn.pressed.connect(func() -> void:
		show_match()
		start_match_requested.emit(home_team_idx, away_team_idx, diff_index, HALF_MINS[time_index] * 60)
	)
	vbox.add_child(play_btn)

func _make_menu_button(txt: String, col: Color, h: int, w: int) -> Button:
	var b := Button.new()
	b.text = txt
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(w, h)
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	b.add_theme_font_size_override("font_size", 19)
	var st := StyleBoxFlat.new()
	st.bg_color = col
	st.set_corner_radius_all(12)
	st.border_color = Color(1.0, 1.0, 1.0, 0.6)
	st.set_border_width_all(2)
	var pr := st.duplicate()
	pr.bg_color = col.darkened(0.22)
	b.add_theme_stylebox_override("normal", st)
	b.add_theme_stylebox_override("hover", st)
	b.add_theme_stylebox_override("pressed", pr)
	return b

func _build_in_match_hud() -> void:
	hud_overlay = Control.new()
	hud_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	hud_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(hud_overlay)

	fps_label = Label.new()
	fps_label.position = Vector2(18, 16)
	fps_label.add_theme_font_size_override("font_size", 17)
	fps_label.modulate = Color(0.4, 1.0, 0.65)
	hud_overlay.add_child(fps_label)

	var top_panel := PanelContainer.new()
	top_panel.anchor_left = 0.5
	top_panel.anchor_right = 0.5
	top_panel.offset_left = -280
	top_panel.offset_right = 280
	top_panel.offset_top = 10
	top_panel.offset_bottom = 62

	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.05, 0.08, 0.15, 0.92)
	style.set_corner_radius_all(14)
	style.border_color = Color(0.2, 0.65, 1.0, 0.85)
	style.set_border_width_all(2)
	top_panel.add_theme_stylebox_override("panel", style)

	var hbox := HBoxContainer.new()
	hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	hbox.add_theme_constant_override("separation", 12)

	home_hud_flag = TextureRect.new()
	home_hud_flag.custom_minimum_size = Vector2(36, 24)
	home_hud_flag.size_flags_vertical = Control.SIZE_SHRINK_CENTER

	home_code_lbl = Label.new()
	home_code_lbl.text = "MAR"
	home_code_lbl.add_theme_font_size_override("font_size", 20)

	score_label = Label.new()
	score_label.text = "0 - 0"
	score_label.add_theme_font_size_override("font_size", 24)
	score_label.modulate = Color(1.0, 0.95, 0.4)

	away_code_lbl = Label.new()
	away_code_lbl.text = "BRA"
	away_code_lbl.add_theme_font_size_override("font_size", 20)

	away_hud_flag = TextureRect.new()
	away_hud_flag.custom_minimum_size = Vector2(36, 24)
	away_hud_flag.size_flags_vertical = Control.SIZE_SHRINK_CENTER

	half_label = Label.new()
	half_label.text = "1ST"
	half_label.add_theme_font_size_override("font_size", 17)
	half_label.modulate = Color(0.55, 0.88, 1.0)

	timer_label = Label.new()
	timer_label.text = "02:00"
	timer_label.add_theme_font_size_override("font_size", 21)
	timer_label.modulate = Color(1.0, 0.84, 0.2)

	hbox.add_child(home_hud_flag)
	hbox.add_child(home_code_lbl)
	hbox.add_child(score_label)
	hbox.add_child(away_code_lbl)
	hbox.add_child(away_hud_flag)
	hbox.add_child(half_label)
	hbox.add_child(timer_label)
	top_panel.add_child(hbox)
	hud_overlay.add_child(top_panel)

	var menu_btn := Button.new()
	menu_btn.text = "MENU"
	menu_btn.focus_mode = Control.FOCUS_NONE
	menu_btn.anchor_left = 1.0
	menu_btn.anchor_right = 1.0
	menu_btn.offset_left = -112
	menu_btn.offset_right = -16
	menu_btn.offset_top = 12
	menu_btn.offset_bottom = 54
	menu_btn.pressed.connect(func() -> void: menu_requested.emit())
	hud_overlay.add_child(menu_btn)

	banner_label = Label.new()
	banner_label.anchor_left = 0.5
	banner_label.anchor_right = 0.5
	banner_label.anchor_top = 0.28
	banner_label.anchor_bottom = 0.28
	banner_label.offset_left = -300
	banner_label.offset_right = 300
	banner_label.offset_top = -38
	banner_label.offset_bottom = 38
	banner_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	banner_label.add_theme_font_size_override("font_size", 46)
	banner_label.modulate = Color(1.0, 0.86, 0.18)
	banner_label.visible = false
	hud_overlay.add_child(banner_label)

	countdown_label = Label.new()
	countdown_label.anchor_left = 0.5
	countdown_label.anchor_right = 0.5
	countdown_label.offset_left = -80
	countdown_label.offset_right = 80
	countdown_label.offset_top = 68
	countdown_label.offset_bottom = 104
	countdown_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	countdown_label.add_theme_font_size_override("font_size", 26)
	countdown_label.modulate = Color(1.0, 0.45, 0.25)
	countdown_label.visible = false
	hud_overlay.add_child(countdown_label)

	# رادار صغير لتحت فالنص
	radar = FutsalRadar.new()
	radar.anchor_left = 0.5
	radar.anchor_right = 0.5
	radar.anchor_top = 1.0
	radar.anchor_bottom = 1.0
	radar.offset_left = -95
	radar.offset_right = 95
	radar.offset_top = -108
	radar.offset_bottom = -12
	radar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_overlay.add_child(radar)

	_build_joystick()
	_build_action_buttons()

func _build_joystick() -> void:
	var diameter := joy_radius * 2.0
	joy_base = Panel.new()
	joy_base.mouse_filter = Control.MOUSE_FILTER_IGNORE
	joy_base.anchor_left = 0.0
	joy_base.anchor_right = 0.0
	joy_base.anchor_top = 1.0
	joy_base.anchor_bottom = 1.0
	joy_base.offset_left = 48.0
	joy_base.offset_top = -48.0 - diameter
	joy_base.offset_right = 48.0 + diameter
	joy_base.offset_bottom = -48.0

	var base_style := StyleBoxFlat.new()
	base_style.bg_color = Color(1.0, 1.0, 1.0, 0.14)
	base_style.border_color = Color(0.4, 0.8, 1.0, 0.55)
	base_style.set_border_width_all(3)
	base_style.set_corner_radius_all(int(joy_radius))
	joy_base.add_theme_stylebox_override("panel", base_style)
	hud_overlay.add_child(joy_base)

	joy_knob = Panel.new()
	joy_knob.size = Vector2(60, 60)
	joy_knob.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var knob_style := StyleBoxFlat.new()
	knob_style.bg_color = Color(0.22, 0.74, 1.0, 0.9)
	knob_style.border_color = Color(1.0, 1.0, 1.0, 0.8)
	knob_style.set_border_width_all(2)
	knob_style.set_corner_radius_all(30)
	joy_knob.add_theme_stylebox_override("panel", knob_style)
	joy_base.add_child(joy_knob)
	_center_knob()

func _center_knob() -> void:
	var diameter := joy_radius * 2.0
	joy_knob.position = (Vector2(diameter, diameter) - joy_knob.size) * 0.5

func _build_action_buttons() -> void:
	# شريط قوة التسديد
	power_bar = ProgressBar.new()
	power_bar.anchor_left = 1.0
	power_bar.anchor_right = 1.0
	power_bar.anchor_top = 1.0
	power_bar.anchor_bottom = 1.0
	power_bar.offset_left = -265
	power_bar.offset_right = -40
	power_bar.offset_top = -295
	power_bar.offset_bottom = -275
	power_bar.show_percentage = false
	power_bar.visible = false
	hud_overlay.add_child(power_bar)

	# 4 أزرار احترافية على شكل معين (Diamond)
	shoot_btn = _make_circle_button("SHOOT", Color(0.92, 0.24, 0.20), Vector2(-132, -132), 98)
	shoot_btn.button_down.connect(func() -> void:
		if last_attack_mode:
			is_charging_shot = true
			current_charge = 0.45
			power_bar.value = 45.0
			power_bar.visible = true
		else:
			input_state.tackle_just_pressed = true
	)
	shoot_btn.button_up.connect(func() -> void:
		if is_charging_shot:
			is_charging_shot = false
			power_bar.visible = false
			input_state.shoot_power = current_charge
			input_state.shoot_just_pressed = true
	)

	pass_btn = _make_circle_button("PASS", Color(0.14, 0.62, 0.95), Vector2(-245, -110), 86)
	pass_btn.button_down.connect(func() -> void:
		if last_attack_mode:
			input_state.pass_just_pressed = true
		else:
			switch_requested.emit()
	)

	through_btn = _make_circle_button("THROUGH", Color(0.16, 0.72, 0.48), Vector2(-235, -215), 82)
	through_btn.button_down.connect(func() -> void:
		if last_attack_mode:
			input_state.through_just_pressed = true
		else:
			input_state.tackle_just_pressed = true
	)

	skill_btn = _make_circle_button("SKILL", Color(0.95, 0.66, 0.10), Vector2(-122, -242), 82)
	skill_btn.button_down.connect(func() -> void:
		if last_attack_mode:
			input_state.skill_just_pressed = true
		input_state.sprint = true
	)
	skill_btn.button_up.connect(func() -> void:
		input_state.sprint = false
	)

func _make_circle_button(label_text: String, bg: Color, offset: Vector2, diameter: int) -> Button:
	var btn := Button.new()
	btn.text = label_text
	btn.focus_mode = Control.FOCUS_NONE
	btn.anchor_left = 1.0
	btn.anchor_right = 1.0
	btn.anchor_top = 1.0
	btn.anchor_bottom = 1.0
	btn.offset_left = offset.x
	btn.offset_right = offset.x + diameter
	btn.offset_top = offset.y
	btn.offset_bottom = offset.y + diameter
	btn.add_theme_font_size_override("font_size", 15)

	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(bg.r, bg.g, bg.b, 0.88)
	normal.set_corner_radius_all(diameter / 2)
	normal.border_color = Color(1.0, 1.0, 1.0, 0.75)
	normal.set_border_width_all(3)

	var pressed := normal.duplicate()
	pressed.bg_color = bg.darkened(0.28)

	btn.add_theme_stylebox_override("normal", normal)
	btn.add_theme_stylebox_override("hover", normal)
	btn.add_theme_stylebox_override("pressed", pressed)
	hud_overlay.add_child(btn)
	return btn

func _input(event: InputEvent) -> void:
	if not hud_overlay.visible:
		return
	var screen_w := get_viewport().get_visible_rect().size.x
	if event is InputEventScreenTouch:
		if event.pressed and joy_touch_idx == -1 and event.position.x < screen_w * 0.45:
			joy_touch_idx = event.index
			joy_origin = joy_base.global_position + Vector2(joy_radius, joy_radius)
			_update_joystick(event.position)
		elif not event.pressed and event.index == joy_touch_idx:
			joy_touch_idx = -1
			input_state.move_vector = Vector2.ZERO
			_center_knob()
	elif event is InputEventScreenDrag and event.index == joy_touch_idx:
		_update_joystick(event.position)

func _update_joystick(touch_pos: Vector2) -> void:
	var diff := touch_pos - joy_origin
	var clamped := diff.limit_length(joy_radius)
	input_state.move_vector = clamped / joy_radius
	joy_knob.position = Vector2(joy_radius, joy_radius) + clamped - (joy_knob.size * 0.5)

func set_action_mode(has_ball: bool) -> void:
	if has_ball == last_attack_mode:
		return
	last_attack_mode = has_ball
	if has_ball:
		shoot_btn.text = "SHOOT"
		pass_btn.text = "PASS"
		through_btn.text = "THROUGH"
		skill_btn.text = "SKILL"
	else:
		is_charging_shot = false
		power_bar.visible = false
		shoot_btn.text = "TACKLE"
		pass_btn.text = "SWITCH"
		through_btn.text = "PRESS"
		skill_btn.text = "SPRINT"

func update_score(home: int, away: int) -> void:
	score_label.text = "%d - %d" % [home, away]

func update_half(half_num: int) -> void:
	half_label.text = "1ST" if half_num == 1 else "2ND"

func update_timer(seconds_left: float) -> void:
	var total := maxi(0, int(ceilf(seconds_left)))
	var mins := total / 60
	var secs := total % 60
	timer_label.text = "%02d:%02d" % [mins, secs]

func update_set_piece_timer(sec_left: float) -> void:
	if sec_left > 0.0:
		countdown_label.visible = true
		countdown_label.text = "4s: %d" % maxi(1, int(ceilf(sec_left)))
	else:
		countdown_label.visible = false

func update_radar(h_pts: Array, a_pts: Array, b_pt: Vector3) -> void:
	if radar:
		radar.home_pts = h_pts
		radar.away_pts = a_pts
		radar.ball_pt = b_pt
		radar.queue_redraw()

func show_banner(text: String) -> void:
	banner_label.text = text
	banner_label.visible = true

func hide_banner() -> void:
	banner_label.visible = false
