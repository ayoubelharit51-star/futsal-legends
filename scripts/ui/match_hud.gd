class_name MatchHUD
extends CanvasLayer

signal reset_requested

var input_state: InputState = InputState.new()

var score_label: Label
var timer_label: Label
var fps_label: Label
var banner_label: Label

var joy_touch_idx: int = -1
var joy_origin: Vector2 = Vector2.ZERO
var joy_radius: float = 82.0
var joy_base: Panel
var joy_knob: Panel

func _ready() -> void:
	_build_top_bar()
	_build_banner()
	_build_joystick()
	_build_action_buttons()

func _process(_delta: float) -> void:
	fps_label.text = "FPS: %d" % Engine.get_frames_per_second()

func _build_top_bar() -> void:
	fps_label = Label.new()
	fps_label.position = Vector2(18, 14)
	fps_label.add_theme_font_size_override("font_size", 18)
	fps_label.modulate = Color(0.75, 1.0, 0.78)
	add_child(fps_label)

	var top_panel := PanelContainer.new()
	top_panel.anchor_left = 0.5
	top_panel.anchor_right = 0.5
	top_panel.offset_left = -190
	top_panel.offset_right = 190
	top_panel.offset_top = 12
	top_panel.offset_bottom = 68

	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.06, 0.09, 0.16, 0.88)
	style.set_corner_radius_all(16)
	style.border_color = Color(0.22, 0.55, 0.95, 0.7)
	style.set_border_width_all(2)
	top_panel.add_theme_stylebox_override("panel", style)

	var hbox := HBoxContainer.new()
	hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	hbox.add_theme_constant_override("separation", 24)

	score_label = Label.new()
	score_label.text = "YOU  0 - 0  AI"
	score_label.add_theme_font_size_override("font_size", 24)

	timer_label = Label.new()
	timer_label.text = "03:00"
	timer_label.add_theme_font_size_override("font_size", 22)
	timer_label.modulate = Color(0.98, 0.84, 0.25)

	hbox.add_child(score_label)
	hbox.add_child(timer_label)
	top_panel.add_child(hbox)
	add_child(top_panel)

	var reset_btn := Button.new()
	reset_btn.text = "RESET"
	reset_btn.anchor_left = 1.0
	reset_btn.anchor_right = 1.0
	reset_btn.offset_left = -125
	reset_btn.offset_right = -18
	reset_btn.offset_top = 14
	reset_btn.offset_bottom = 58
	reset_btn.pressed.connect(func() -> void: reset_requested.emit())
	add_child(reset_btn)

func _build_banner() -> void:
	banner_label = Label.new()
	banner_label.anchor_left = 0.5
	banner_label.anchor_right = 0.5
	banner_label.anchor_top = 0.35
	banner_label.anchor_bottom = 0.35
	banner_label.offset_left = -220
	banner_label.offset_right = 220
	banner_label.offset_top = -35
	banner_label.offset_bottom = 35
	banner_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	banner_label.add_theme_font_size_override("font_size", 52)
	banner_label.modulate = Color(1.0, 0.85, 0.2)
	banner_label.visible = false
	add_child(banner_label)

func _build_joystick() -> void:
	joy_base = Panel.new()
	joy_base.size = Vector2(joy_radius * 2.0, joy_radius * 2.0)
	joy_base.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var base_style := StyleBoxFlat.new()
	base_style.bg_color = Color(1.0, 1.0, 1.0, 0.14)
	base_style.border_color = Color(1.0, 1.0, 1.0, 0.4)
	base_style.set_border_width_all(3)
	base_style.set_corner_radius_all(int(joy_radius))
	joy_base.add_theme_stylebox_override("panel", base_style)
	joy_base.anchor_top = 1.0
	joy_base.anchor_bottom = 1.0
	joy_base.offset_left = 55
	joy_base.offset_top = -220
	add_child(joy_base)

	joy_knob = Panel.new()
	joy_knob.size = Vector2(68, 68)
	joy_knob.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var knob_style := StyleBoxFlat.new()
	knob_style.bg_color = Color(0.25, 0.72, 1.0, 0.85)
	knob_style.set_corner_radius_all(34)
	joy_knob.add_theme_stylebox_override("panel", knob_style)
	joy_base.add_child(joy_knob)
	_center_knob()

func _center_knob() -> void:
	joy_knob.position = (joy_base.size - joy_knob.size) * 0.5

func _build_action_buttons() -> void:
	var shoot_btn := _make_circle_button("SHOOT", Color(0.92, 0.28, 0.22), Vector2(-135, -135), 104)
	shoot_btn.button_down.connect(func() -> void: input_state.shoot_just_pressed = true)

	var pass_btn := _make_circle_button("PASS", Color(0.15, 0.65, 0.92), Vector2(-255, -105), 92)
	pass_btn.button_down.connect(func() -> void: input_state.pass_just_pressed = true)

	var sprint_btn := _make_circle_button("SPRINT", Color(0.92, 0.68, 0.12), Vector2(-120, -255), 88)
	sprint_btn.button_down.connect(func() -> void: input_state.sprint = true)
	sprint_btn.button_up.connect(func() -> void: input_state.sprint = false)

func _make_circle_button(label_text: String, bg: Color, offset: Vector2, diameter: int) -> Button:
	var btn := Button.new()
	btn.text = label_text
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
	normal.bg_color = Color(bg.r, bg.g, bg.b, 0.85)
	normal.set_corner_radius_all(diameter / 2)
	normal.border_color = Color(1.0, 1.0, 1.0, 0.65)
	normal.set_border_width_all(3)

	var pressed := normal.duplicate()
	pressed.bg_color = bg.darkened(0.25)

	btn.add_theme_stylebox_override("normal", normal)
	btn.add_theme_stylebox_override("hover", normal)
	btn.add_theme_stylebox_override("pressed", pressed)
	add_child(btn)
	return btn

func _input(event: InputEvent) -> void:
	var screen_w := get_viewport().get_visible_rect().size.x
	if event is InputEventScreenTouch:
		if event.pressed and joy_touch_idx == -1 and event.position.x < screen_w * 0.45:
			joy_touch_idx = event.index
			joy_origin = joy_base.global_position + joy_base.size * 0.5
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
	joy_knob.position = (joy_base.size * 0.5) + clamped - (joy_knob.size * 0.5)

func update_score(home: int, away: int) -> void:
	score_label.text = "YOU  %d - %d  AI" % [home, away]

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
