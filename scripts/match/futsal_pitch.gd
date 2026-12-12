class_name FutsalPitch
extends Node3D

signal goal_scored(scoring_team: String)

const PITCH_LENGTH := 36.0
const PITCH_WIDTH := 18.0
const GOAL_WIDTH := 3.0
const GOAL_HEIGHT := 2.0
const GOAL_DEPTH := 1.15

var sfx_whistle: AudioStreamPlayer
var sfx_kick: AudioStreamPlayer
var sfx_goal: AudioStreamPlayer

func _ready() -> void:
	_setup_environment()
	_setup_audio()
	_build_floor()
	_build_arena_walls()
	_build_stadium_stands_and_crowd()
	_build_goal(-PITCH_LENGTH * 0.5, "away")
	_build_goal(PITCH_LENGTH * 0.5, "home")

func _setup_audio() -> void:
	sfx_whistle = AudioStreamPlayer.new()
	sfx_whistle.stream = _make_whistle_stream()
	add_child(sfx_whistle)

	sfx_kick = AudioStreamPlayer.new()
	sfx_kick.stream = _make_kick_stream()
	add_child(sfx_kick)

	sfx_goal = AudioStreamPlayer.new()
	sfx_goal.stream = _make_goal_stream()
	add_child(sfx_goal)

func play_whistle() -> void:
	if sfx_whistle:
		sfx_whistle.play()

func play_kick() -> void:
	if sfx_kick:
		sfx_kick.pitch_scale = randf_range(0.94, 1.08)
		sfx_kick.play()

func play_goal() -> void:
	if sfx_goal:
		sfx_goal.play()

func _make_whistle_stream() -> AudioStreamWAV:
	var rate := 22050
	var dur := 0.36
	var count := int(rate * dur)
	var data := PackedByteArray()
	data.resize(count * 2)
	for i in range(count):
		var t := float(i) / float(rate)
		var env := minf(t * 25.0, 1.0) * minf((dur - t) * 20.0, 1.0)
		var trill := 1.0 + 0.045 * sin(TAU * 38.0 * t)
		var wave := sin(TAU * 2760.0 * trill * t)
		var sample := int(clampf(wave * env * 0.26, -1.0, 1.0) * 32767.0)
		data.encode_s16(i * 2, sample)
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.data = data
	return wav

func _make_kick_stream() -> AudioStreamWAV:
	var rate := 22050
	var dur := 0.14
	var count := int(rate * dur)
	var data := PackedByteArray()
	data.resize(count * 2)
	var phase := 0.0
	for i in range(count):
		var t := float(i) / float(rate)
		var freq := lerpf(150.0, 44.0, minf(t / dur, 1.0))
		phase += TAU * freq / float(rate)
		var env := exp(-t * 26.0)
		var wave := sin(phase) * env
		var sample := int(clampf(wave * 0.45, -1.0, 1.0) * 32767.0)
		data.encode_s16(i * 2, sample)
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.data = data
	return wav

func _make_goal_stream() -> AudioStreamWAV:
	var rate := 22050
	var dur := 0.90
	var count := int(rate * dur)
	var data := PackedByteArray()
	data.resize(count * 2)
	var prev := 0.0
	for i in range(count):
		var t := float(i) / float(rate)
		var env := minf(t * 10.0, 1.0) * exp(-maxf(0.0, t - 0.25) * 2.4)
		var raw_noise := randf_range(-1.0, 1.0)
		prev = lerpf(prev, raw_noise, 0.22)
		var chord := (sin(TAU * 261.63 * t) + sin(TAU * 329.63 * t) + sin(TAU * 392.0 * t)) * 0.18
		var wave := (prev * 0.55 + chord) * env
		var sample := int(clampf(wave * 0.34, -1.0, 1.0) * 32767.0)
		data.encode_s16(i * 2, sample)
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.data = data
	return wav

func _setup_environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.08, 0.13, 0.24)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.85, 0.90, 1.0)
	env.ambient_light_energy = 0.72

	var world_env := WorldEnvironment.new()
	world_env.environment = env
	add_child(world_env)

	var main_light := DirectionalLight3D.new()
	main_light.rotation_degrees = Vector3(-58.0, -25.0, 0.0)
	main_light.light_energy = 1.15
	main_light.shadow_enabled = false
	add_child(main_light)

	var fill_light := DirectionalLight3D.new()
	fill_light.rotation_degrees = Vector3(-45.0, 145.0, 0.0)
	fill_light.light_energy = 0.45
	fill_light.light_color = Color(0.75, 0.88, 1.0)
	fill_light.shadow_enabled = false
	add_child(fill_light)

func _build_floor() -> void:
	var floor_body := StaticBody3D.new()
	floor_body.collision_layer = 1
	floor_body.collision_mask = 0

	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(72.0, 0.5, 48.0)
	col.shape = box
	col.position = Vector3(0.0, -0.25, 0.0)
	floor_body.add_child(col)

	var arena_floor := MeshInstance3D.new()
	var arena_plane := PlaneMesh.new()
	arena_plane.size = Vector2(72.0, 48.0)
	arena_floor.mesh = arena_plane
	arena_floor.position = Vector3(0.0, -0.02, 0.0)
	var arena_mat := StandardMaterial3D.new()
	arena_mat.albedo_color = Color(0.11, 0.16, 0.27)
	arena_mat.roughness = 0.65
	arena_floor.material_override = arena_mat
	floor_body.add_child(arena_floor)

	var apron_mesh := MeshInstance3D.new()
	var apron_plane := PlaneMesh.new()
	apron_plane.size = Vector2(PITCH_LENGTH + 3.6, PITCH_WIDTH + 3.6)
	apron_mesh.mesh = apron_plane
	apron_mesh.position = Vector3(0.0, -0.01, 0.0)
	var apron_mat := StandardMaterial3D.new()
	apron_mat.albedo_color = Color(0.14, 0.24, 0.42)
	apron_mat.roughness = 0.48
	apron_mesh.material_override = apron_mat
	floor_body.add_child(apron_mesh)

	var court_mesh := MeshInstance3D.new()
	var court_plane := PlaneMesh.new()
	court_plane.size = Vector2(PITCH_LENGTH, PITCH_WIDTH)
	court_mesh.mesh = court_plane
	var court_mat := StandardMaterial3D.new()
	court_mat.albedo_texture = _generate_court_texture()
	court_mat.roughness = 0.35
	court_mesh.material_override = court_mat
	floor_body.add_child(court_mesh)

	add_child(floor_body)

func _generate_court_texture() -> ImageTexture:
	var w := 1024
	var h := 512
	var img := Image.create_empty(w, h, false, Image.FORMAT_RGBA8)
	var court_blue := Color(0.07, 0.43, 0.78)
	var stripe_blue := Color(0.09, 0.48, 0.84)
	var line_color := Color(0.98, 0.99, 1.0)
	img.fill(court_blue)

	for i in range(0, 16, 2):
		var sx := int(i * (w / 16.0))
		var sw := int(w / 16.0)
		img.fill_rect(Rect2i(sx, 0, sw, h), stripe_blue)

	var t := 7
	img.fill_rect(Rect2i(0, 0, w, t), line_color)
	img.fill_rect(Rect2i(0, h - t, w, t), line_color)
	img.fill_rect(Rect2i(0, 0, t, h), line_color)
	img.fill_rect(Rect2i(w - t, 0, t, h), line_color)
	img.fill_rect(Rect2i(w / 2 - t / 2, 0, t, h), line_color)

	_draw_circle(img, w / 2, h / 2, 76, 5, line_color)
	img.fill_rect(Rect2i(w / 2 - 7, h / 2 - 7, 14, 14), line_color)

	_draw_arc(img, 0, h / 2, 152, 5, -PI * 0.5, PI * 0.5, line_color)
	_draw_arc(img, w - 1, h / 2, 152, 5, PI * 0.5, PI * 1.5, line_color)

	# علامة 6 أمتار
	img.fill_rect(Rect2i(168, h / 2 - 5, 10, 10), line_color)
	img.fill_rect(Rect2i(w - 178, h / 2 - 5, 10, 10), line_color)

	# علامة 10 أمتار الرسمية للفوتسال
	img.fill_rect(Rect2i(284, h / 2 - 4, 8, 8), line_color)
	img.fill_rect(Rect2i(w - 292, h / 2 - 4, 8, 8), line_color)

	return ImageTexture.create_from_image(img)

func _draw_circle(img: Image, cx: int, cy: int, radius: int, thickness: int, col: Color) -> void:
	_draw_arc(img, cx, cy, radius, thickness, 0.0, TAU, col)

func _draw_arc(img: Image, cx: int, cy: int, radius: int, thickness: int, a_start: float, a_end: float, col: Color) -> void:
	var w := img.get_width()
	var h := img.get_height()
	var steps := 360
	for i in range(steps + 1):
		var a := lerpf(a_start, a_end, float(i) / float(steps))
		for r in range(radius - thickness / 2, radius + thickness / 2 + 1):
			var px := cx + int(round(cos(a) * r))
			var py := cy + int(round(sin(a) * r))
			if px >= 0 and px < w and py >= 0 and py < h:
				img.set_pixel(px, py, col)

func _build_arena_walls() -> void:
	var walls := StaticBody3D.new()
	walls.collision_layer = 1
	walls.collision_mask = 0
	var half_l := PITCH_LENGTH * 0.5
	var half_w := PITCH_WIDTH * 0.5
	var wall_h := 5.0

	_add_led_wall(walls, Vector3(0.0, wall_h * 0.5, -half_w - 1.8), Vector3(PITCH_LENGTH + 4.2, wall_h, 0.4), true)
	_add_led_wall(walls, Vector3(0.0, wall_h * 0.5, half_w + 1.8), Vector3(PITCH_LENGTH + 4.2, wall_h, 0.4), false)

	var back_x := half_l + 1.8
	for side_x in [-back_x, back_x]:
		_add_led_wall(walls, Vector3(side_x, wall_h * 0.5, 0.0), Vector3(0.4, wall_h, PITCH_WIDTH + 4.2), true)

	add_child(walls)

func _add_led_wall(parent: StaticBody3D, pos: Vector3, size: Vector3, show_led: bool) -> void:
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	col.shape = shape
	col.position = pos
	parent.add_child(col)

	if show_led:
		var board := MeshInstance3D.new()
		var mesh := BoxMesh.new()
		mesh.size = Vector3(size.x, 0.85, size.z)
		board.mesh = mesh
		board.position = Vector3(pos.x, 0.425, pos.z)
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.06, 0.25, 0.55)
		mat.emission_enabled = true
		mat.emission = Color(0.12, 0.55, 1.0)
		mat.emission_energy_multiplier = 0.7
		board.material_override = mat
		parent.add_child(board)

func _build_stadium_stands_and_crowd() -> void:
	var arena_root := Node3D.new()
	var stand_mat := StandardMaterial3D.new()
	stand_mat.albedo_color = Color(0.12, 0.16, 0.26)
	stand_mat.roughness = 0.8

	var wall_mat := StandardMaterial3D.new()
	wall_mat.albedo_color = Color(0.15, 0.21, 0.34)

	for tier in range(4):
		var y_h := 0.9 + tier * 0.85
		var dist_z := 11.8 + tier * 1.15
		var north_tier := MeshInstance3D.new()
		var nb := BoxMesh.new()
		nb.size = Vector3(46.0, 0.85, 1.2)
		north_tier.mesh = nb
		north_tier.position = Vector3(0.0, y_h, -dist_z)
		north_tier.material_override = stand_mat
		arena_root.add_child(north_tier)

		var dist_x := 21.0 + tier * 1.15
		for sx in [-1.0, 1.0]:
			var side_tier := MeshInstance3D.new()
			var sb := BoxMesh.new()
			sb.size = Vector3(1.2, 0.85, 25.0)
			side_tier.mesh = sb
			side_tier.position = Vector3(sx * dist_x, y_h, 0.0)
			side_tier.material_override = stand_mat
			arena_root.add_child(side_tier)

	var back_wall := MeshInstance3D.new()
	var bwm := BoxMesh.new()
	bwm.size = Vector3(54.0, 9.0, 0.8)
	back_wall.mesh = bwm
	back_wall.position = Vector3(0.0, 6.8, -17.0)
	back_wall.material_override = wall_mat
	arena_root.add_child(back_wall)

	var neon_strip := MeshInstance3D.new()
	var nsm := BoxMesh.new()
	nsm.size = Vector3(52.0, 0.35, 0.9)
	neon_strip.mesh = nsm
	neon_strip.position = Vector3(0.0, 5.2, -16.9)
	var neon_mat := StandardMaterial3D.new()
	neon_mat.albedo_color = Color(0.2, 0.78, 1.0)
	neon_mat.emission_enabled = true
	neon_mat.emission = Color(0.2, 0.78, 1.0)
	neon_mat.emission_energy_multiplier = 1.4
	neon_strip.material_override = neon_mat
	arena_root.add_child(neon_strip)

	var crowd_mm := MultiMesh.new()
	crowd_mm.transform_format = MultiMesh.TRANSFORM_3D
	crowd_mm.use_colors = true
	var fan_mesh := CapsuleMesh.new()
	fan_mesh.radius = 0.22
	fan_mesh.height = 0.85
	crowd_mm.mesh = fan_mesh

	var positions: Array[Vector3] = []
	var colors: Array[Color] = []
	var palette := [
		Color(0.15, 0.55, 0.95),
		Color(0.92, 0.25, 0.25),
		Color(0.95, 0.82, 0.20),
		Color(0.92, 0.94, 0.98),
		Color(0.20, 0.78, 0.45)
	]

	for tier in range(4):
		var fy := 1.55 + tier * 0.85
		var fz := -11.8 - tier * 1.15
		for ix in range(-19, 20, 2):
			if (ix + tier) % 3 != 0:
				positions.append(Vector3(float(ix) + 0.3, fy, fz))
				colors.append(palette[abs(ix * 7 + tier) % palette.size()])

	crowd_mm.instance_count = positions.size()
	for idx in range(positions.size()):
		crowd_mm.set_instance_transform(idx, Transform3D(Basis(), positions[idx]))
		crowd_mm.set_instance_color(idx, colors[idx])

	var crowd_node := MultiMeshInstance3D.new()
	crowd_node.multimesh = crowd_mm
	var crowd_mat := StandardMaterial3D.new()
	crowd_mat.vertex_color_use_as_albedo = true
	crowd_node.material_override = crowd_mat
	arena_root.add_child(crowd_node)

	add_child(arena_root)

func _build_goal(x_pos: float, scoring_team: String) -> void:
	var dir := 1.0 if x_pos > 0.0 else -1.0
	var goal_root := Node3D.new()
	goal_root.position = Vector3(x_pos, 0.0, 0.0)

	var post_mat := StandardMaterial3D.new()
	post_mat.albedo_color = Color(0.98, 0.98, 1.0)
	post_mat.metallic = 0.2
	post_mat.roughness = 0.25

	for z_sign in [-1.0, 1.0]:
		var post := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.075
		cyl.bottom_radius = 0.075
		cyl.height = GOAL_HEIGHT
		post.mesh = cyl
		post.position = Vector3(0.0, GOAL_HEIGHT * 0.5, z_sign * GOAL_WIDTH * 0.5)
		post.material_override = post_mat
		goal_root.add_child(post)

	var crossbar := MeshInstance3D.new()
	var bar_cyl := CylinderMesh.new()
	bar_cyl.top_radius = 0.075
	bar_cyl.bottom_radius = 0.075
	bar_cyl.height = GOAL_WIDTH + 0.15
	crossbar.mesh = bar_cyl
	crossbar.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	crossbar.position = Vector3(0.0, GOAL_HEIGHT, 0.0)
	crossbar.material_override = post_mat
	goal_root.add_child(crossbar)

	var net_body := StaticBody3D.new()
	net_body.collision_layer = 1
	var net_mat := StandardMaterial3D.new()
	net_mat.albedo_color = Color(0.92, 0.96, 1.0, 0.42)
	net_mat.transparency = StandardMaterial3D.TRANSPARENCY_ALPHA

	_add_net_panel(net_body, Vector3(dir * GOAL_DEPTH, GOAL_HEIGHT * 0.5, 0.0), Vector3(0.08, GOAL_HEIGHT, GOAL_WIDTH), net_mat)
	_add_net_panel(net_body, Vector3(dir * GOAL_DEPTH * 0.5, GOAL_HEIGHT * 0.5, -GOAL_WIDTH * 0.5), Vector3(GOAL_DEPTH, GOAL_HEIGHT, 0.08), net_mat)
	_add_net_panel(net_body, Vector3(dir * GOAL_DEPTH * 0.5, GOAL_HEIGHT * 0.5, GOAL_WIDTH * 0.5), Vector3(GOAL_DEPTH, GOAL_HEIGHT, 0.08), net_mat)
	_add_net_panel(net_body, Vector3(dir * GOAL_DEPTH * 0.5, GOAL_HEIGHT, 0.0), Vector3(GOAL_DEPTH, 0.08, GOAL_WIDTH), net_mat)
	goal_root.add_child(net_body)

	var area := Area3D.new()
	area.collision_layer = 0
	area.collision_mask = 2
	var area_col := CollisionShape3D.new()
	var area_box := BoxShape3D.new()
	area_box.size = Vector3(GOAL_DEPTH * 0.75, GOAL_HEIGHT - 0.1, GOAL_WIDTH - 0.16)
	area_col.shape = area_box
	area_col.position = Vector3(dir * (GOAL_DEPTH * 0.52), GOAL_HEIGHT * 0.5, 0.0)
	area.add_child(area_col)
	area.body_entered.connect(func(body: Node3D) -> void:
		if body is FutsalBall:
			goal_scored.emit(scoring_team)
	)
	goal_root.add_child(area)

	add_child(goal_root)

func _add_net_panel(parent: StaticBody3D, pos: Vector3, size: Vector3, mat: Material) -> void:
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	col.shape = box
	col.position = pos
	parent.add_child(col)

	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.position = pos
	mi.material_override = mat
	parent.add_child(mi)
