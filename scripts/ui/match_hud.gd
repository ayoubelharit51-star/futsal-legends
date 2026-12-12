class_name MatchHUD
extends CanvasLayer

signal start_match_requested(difficulty: int, duration_sec: int)
signal menu_requested
signal switch_requested

var input_state: InputState = InputState.new()

var menu_overlay: Control
var hud_overlay: Control

var diff_index: int = 1
var time_index: int = 1
const DIFF_NAMES := ["AMATEUR", "PRO", "LEGEND"]
const TIME_MINS := [2, 3, 5]

var diff_btn: Button
var time_btn: Button

var score_label: Label
var timer_label: Label
var fps_label: Label
var banner_label: Label
var pass_btn: Button

var joy_touch_idx: int = -1
var joy_origin: Vector2 = Vector2.ZERO
var joy_radius: float = 78.0
var joy_base: Panel
var joy_knob: Panel

func _ready() -> void:
	_build_in_match_hud()
	_build_main_menu()
	show_menu()

func _process(_delta: float) -> void:
	if fps_label and hud_overlay.visible:
		fps_label.text = "FPS: %d" % Engine.get_frames_per_second()

func show_menu() -> void:
	menu_overlay.visible = true
	hud_overlay.visible = false
	joy_touch_idx = -1
	input_state.move_vector = Vector2.ZERO
	input_state.sprint = false

func show_match() -> void:
	menu_overlay.visible = false
	hud_overlay.visible = true

func _build_main_menu() -> void:
	menu_overlay = Control.new()
	menu_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(menu_overlay)

	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.04, 0.07, 0.14, 0.84)
	menu_overlay.add_child(bg)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	menu_overlay.add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(540, 390)
	var c_style := StyleBoxFlat.new()
	c_style.bg_color = Color(0.07, 0.12, 0.22, 0.96)
	c_style.border_color = Color(0.20, 0.70, 1.0, 0.9)
	c_style.set_border_width_all(3)
	c_style.set_corner_radius_all(22)
	card.add_theme_stylebox_override("panel", c_style)
	center.add_child(card)

	var vbox := VBoxContainer.new()
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 18)
	card.add_child(vbox)

	var title := Label.new()
	title.text = "FUTSAL LEGENDS"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 42)
	title.modulate = Color(1.0, 0.85, 0.18)
	vbox.add_child(title)

	var sub := Label.new()
	sub.text = "5v5 INDOOR CHAMPIONSHIP"
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_font_size_override("font_size", 18)
	sub.modulate = Color(0.65, 0.85, 1.0)
	vbox.add_child(sub)

	var play_btn := _make_menu_button("PLAY 5v5 MATCH", Color(0.12, 0.65, 0.34), 64)
	play_btn.pressed.connect(func() -> void:
		show_match()
		start_match_requested.emit(diff_index, TIME_MINS[time_index] * 60)
	)
	vbox.add_child(play_btn)

	diff_btn = _make_menu_button("DIFFICULTY: PRO", Color(0.14, 0.44, 0.82), 52)
	diff_btn.pressed.connect(func() -> void:
		diff_index = (diff_index + 1) % DIFF_NAMES.size()
		diff_btn.text = "DIFFICULTY: %s" % DIFF_NAMES[diff_index]
	)
	vbox.add_child(diff_btn)

	time_btn = _make_menu_button("MATCH TIME: 3 MIN", Color(0.18, 0.26, 0.42), 52)
	time_btn.pressed.connect(func() -> void:
		time_index = (time_index + 1) % TIME_MINS.size()
		time_btn.text = "MATCH TIME: %d MIN" % TIME_MINS[time_index]
	)
	vbox.add_child(time_btn)

func _make_menu_button(txt: String, col: Color, h: int) -> Button:
	var b := Button.new()
	b.text = txt
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(380, h)
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	b.add_theme_font_size_override("font_size", 22)
	var st := StyleBoxFlat.new()
	st.bg_color = col
	st.set_corner_radius_all(14)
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
	fps_label.position = Vector2(20, 16)
	fps_label.add_theme_font_size_override("font_size", 18)
	fps_label.modulate = Color(0.4, 1.0, 0.65)
	hud_overlay.add_child(fps_label)

	var top_panel := PanelContainer.new()
	top_panel.anchor_left = 0.5
	top_panel.anchor_right = 0.5
	top_panel.offset_left = -215
	top_panel.offset_right = 215
	top_panel.offset_top = 12
	top_panel.offset_bottom = 66

	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.05, 0.08, 0.15, 0.92)
	style.set_corner_radius_all(14)
	style.border_color = Color(0.2, 0.65, 1.0, 0.85)
	style.set_border_width_all(2)
	top_panel.add_theme_stylebox_override("panel", style)

	var hbox := HBoxContainer.new()
	hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	hbox.add_theme_constant_override("separation", 26)

	score_label = Label.new()
	score_label.text = "HOME  0 - 0  AWAY"
	score_label.add_theme_font_size_override("font_size", 23)

	timer_label = Label.new()
	timer_label.text = "03:00"
	timer_label.add_theme_font_size_override("font_size", 22)
	timer_label.modulate = Color(1.0, 0.84, 0.2)

	hbox.add_child(score_label)
	hbox.add_child(timer_label)
	top_panel.add_child(hbox)
	hud_overlay.add_child(top_panel)

	var menu_btn := Button.new()
	menu_btn.text = "MENU"
	menu_btn.focus_mode = Control.FOCUS_NONE
	menu_btn.anchor_left = 1.0
	menu_btn.anchor_right = 1.0
	menu_btn.offset_left = -120
	menu_btn.offset_right = -18
	menu_btn.offset_top = 14
	menu_btn.offset_bottom = 58
	menu_btn.pressed.connect(func() -> void: menu_requested.emit())
	hud_overlay.add_child(menu_btn)

	banner_label = Label.new()
	banner_label.anchor_left = 0.5
	banner_label.anchor_right = 0.5
	banner_label.anchor_top = 0.30
	banner_label.anchor_bottom = 0.30
	banner_label.offset_left = -280
	banner_label.offset_right = 280
	banner_label.offset_top = -40
	banner_label.offset_bottom = 40
	banner_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	banner_label.add_theme_font_size_override("font_size", 50)
	banner_label.modulate = Color(1.0, 0.86, 0.18)
	banner_label.visible = false
	hud_overlay.add_child(banner_label)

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
	joy_base.offset_left = 55.0
	joy_base.offset_top = -55.0 - diameter
	joy_base.offset_right = 55.0 + diameter
	joy_base.offset_bottom = -55.0

	var base_style := StyleBoxFlat.new()
	base_style.bg_color = Color(1.0, 1.0, 1.0, 0.14)
	base_style.border_color = Color(0.4, 0.8, 1.0, 0.55)
	base_style.set_border_width_all(3)
	base_style.set_corner_radius_all(int(joy_radius))
	joy_base.add_theme_stylebox_override("panel", base_style)
	hud_overlay.add_child(joy_base)

	joy_knob = Panel.new()
	joy_knob.size = Vector2(62, 62)
	joy_knob.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var knob_style := StyleBoxFlat.new()
	knob_style.bg_color = Color(0.22, 0.74, 1.0, 0.9)
	knob_style.border_color = Color(1.0, 1.0, 1.0, 0.8)
	knob_style.set_border_width_all(2)
	knob_style.set_corner_radius_all(31)
	joy_knob.add_theme_stylebox_override("panel", knob_style)
	joy_base.add_child(joy_knob)
	_center_knob()

func _center_knob() -> void:
	var diameter := joy_radius * 2.0
	joy_knob.position = (Vector2(diameter, diameter) - joy_knob.size) * 0.5

func _build_action_buttons() -> void:
	var shoot_btn := _make_circle_button("SHOOT", Color(0.92, 0.24, 0.20), Vector2(-145, -145), 104)
	shoot_btn.button_down.connect(func() -> void: input_state.shoot_just_pressed = true)

	pass_btn = _make_circle_button("PASS", Color(0.14, 0.62, 0.95), Vector2(-265, -115), 92)
	pass_btn.button_down.connect(func() -> void:
		input_state.pass_just_pressed = true
		switch_requested.emit()
	)

	var sprint_btn := _make_circle_button("SPRINT", Color(0.95, 0.68, 0.10), Vector2(-130, -265), 86)
	sprint_btn.button_down.connect(func() -> void: input_state.sprint = true)
	sprint_btn.button_up.connect(func() -> void: input_state.sprint = false)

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
	btn.add_theme_font_size_override("font_size", 18)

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
		if event.pressed and joy_touch_idx == -1 and event.position.x < screen_w * 0.48:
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
	if pass_btn:
		pass_btn.text = "PASS" if has_ball else "SWITCH"

func update_score(home: int, away: int) -> void:
	score_label.text = "HOME  %d - %d  AWAY" % [home, away]

func update_timer(seconds_left: float) -> void:
	var total := maxi(0, int(ceilf(seconds_left)))
	var mins := total / 60
	var secs := total % 60
	timer_label.text = "%02d:%02d" % [mins, secs]

func show_banner(text: String) -> void:
	banner_label.text = text
	banner_label.visible = true

func hide_banner() -> void:
	banner_label.visible = false
