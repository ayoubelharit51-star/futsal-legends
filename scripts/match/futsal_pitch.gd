class_name FutsalPitch
extends Node3D

signal goal_scored(scoring_team: String)

const PITCH_LENGTH := 36.0
const PITCH_WIDTH := 18.0
const GOAL_WIDTH := 3.0
const GOAL_HEIGHT := 2.0
const GOAL_DEPTH := 1.1

func _ready() -> void:
	_setup_environment()
	_build_floor()
	_build_arena_walls()
	_build_goal(-PITCH_LENGTH * 0.5, "away")
	_build_goal(PITCH_LENGTH * 0.5, "home")

func _setup_environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.05, 0.07, 0.12)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.75, 0.82, 0.95)
	env.ambient_light_energy = 0.55

	var world_env := WorldEnvironment.new()
	world_env.environment = env
	add_child(world_env)

	var main_light := DirectionalLight3D.new()
	main_light.rotation_degrees = Vector3(-55.0, -30.0, 0.0)
	main_light.light_energy = 1.15
	main_light.shadow_enabled = true
	main_light.shadow_bias = 0.05
	add_child(main_light)

func _build_floor() -> void:
	var floor_body := StaticBody3D.new()
	floor_body.collision_layer = 1
	floor_body.collision_mask = 0

	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(PITCH_LENGTH + 8.0, 0.5, PITCH_WIDTH + 8.0)
	col.shape = box
	col.position = Vector3(0.0, -0.25, 0.0)
	floor_body.add_child(col)

	var outer_mesh := MeshInstance3D.new()
	var outer_plane := PlaneMesh.new()
	outer_plane.size = Vector2(PITCH_LENGTH + 8.0, PITCH_WIDTH + 8.0)
	outer_mesh.mesh = outer_plane
	outer_mesh.position = Vector3(0.0, -0.01, 0.0)
	var outer_mat := StandardMaterial3D.new()
	outer_mat.albedo_color = Color(0.08, 0.14, 0.24)
	outer_mat.roughness = 0.85
	outer_mesh.material_override = outer_mat
	floor_body.add_child(outer_mesh)

	var court_mesh := MeshInstance3D.new()
	var court_plane := PlaneMesh.new()
	court_plane.size = Vector2(PITCH_LENGTH, PITCH_WIDTH)
	court_mesh.mesh = court_plane
	var court_mat := StandardMaterial3D.new()
	court_mat.albedo_texture = _generate_court_texture()
	court_mat.roughness = 0.55
	court_mesh.material_override = court_mat
	floor_body.add_child(court_mesh)

	add_child(floor_body)

func _generate_court_texture() -> ImageTexture:
	var w := 512
	var h := 256
	var img := Image.create_empty(w, h, false, Image.FORMAT_RGBA8)
	var court_blue := Color(0.11, 0.36, 0.62)
	var stripe_blue := Color(0.13, 0.40, 0.67)
	var line_color := Color(0.96, 0.98, 1.0)
	img.fill(court_blue)

	for i in range(0, 12, 2):
		var sx := int(i * (w / 12.0))
		var sw := int(w / 12.0)
		img.fill_rect(Rect2i(sx, 0, sw, h), stripe_blue)

	var t := 4
	img.fill_rect(Rect2i(0, 0, w, t), line_color)
	img.fill_rect(Rect2i(0, h - t, w, t), line_color)
	img.fill_rect(Rect2i(0, 0, t, h), line_color)
	img.fill_rect(Rect2i(w - t, 0, t, h), line_color)
	img.fill_rect(Rect2i(w / 2 - t / 2, 0, t, h), line_color)

	_draw_circle(img, w / 2, h / 2, 38, 3, line_color)
	img.fill_rect(Rect2i(w / 2 - 4, h / 2 - 4, 8, 8), line_color)

	_draw_arc(img, 0, h / 2, 76, 3, -PI * 0.5, PI * 0.5, line_color)
	_draw_arc(img, w - 1, h / 2, 76, 3, PI * 0.5, PI * 1.5, line_color)

	img.fill_rect(Rect2i(82, h / 2 - 3, 6, 6), line_color)
	img.fill_rect(Rect2i(w - 88, h / 2 - 3, 6, 6), line_color)

	return ImageTexture.create_from_image(img)

func _draw_circle(img: Image, cx: int, cy: int, radius: int, thickness: int, col: Color) -> void:
	_draw_arc(img, cx, cy, radius, thickness, 0.0, TAU, col)

func _draw_arc(img: Image, cx: int, cy: int, radius: int, thickness: int, a_start: float, a_end: float, col: Color) -> void:
	var w := img.get_width()
	var h := img.get_height()
	var steps := 240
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
	var wall_h := 4.5

	_add_wall_box(walls, Vector3(0.0, wall_h * 0.5, -half_w - 0.6), Vector3(PITCH_LENGTH + 2.0, wall_h, 0.5), true)
	_add_wall_box(walls, Vector3(0.0, wall_h * 0.5, half_w + 0.6), Vector3(PITCH_LENGTH + 2.0, wall_h, 0.5), false)

	var side_seg := (PITCH_WIDTH - GOAL_WIDTH) * 0.5
	var seg_z := (GOAL_WIDTH * 0.5) + (side_seg * 0.5)
	for side_x in [-half_l - 0.25, half_l + 0.25]:
		_add_wall_box(walls, Vector3(side_x, wall_h * 0.5, -seg_z), Vector3(0.5, wall_h, side_seg), true)
		_add_wall_box(walls, Vector3(side_x, wall_h * 0.5, seg_z), Vector3(0.5, wall_h, side_seg), true)
		_add_wall_box(walls, Vector3(side_x, GOAL_HEIGHT + 1.5, 0.0), Vector3(0.5, 3.0, GOAL_WIDTH), false)

	add_child(walls)

func _add_wall_box(parent: StaticBody3D, pos: Vector3, size: Vector3, visible_board: bool) -> void:
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	col.shape = shape
	col.position = pos
	parent.add_child(col)

	if visible_board:
		var board := MeshInstance3D.new()
		var mesh := BoxMesh.new()
		mesh.size = Vector3(size.x, 1.0, size.z)
		board.mesh = mesh
		board.position = Vector3(pos.x, 0.5, pos.z)
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.09, 0.11, 0.17)
		board.material_override = mat
		parent.add_child(board)

func _build_goal(x_pos: float, scoring_team: String) -> void:
	var dir := 1.0 if x_pos > 0.0 else -1.0
	var goal_root := Node3D.new()
	goal_root.position = Vector3(x_pos, 0.0, 0.0)

	var post_mat := StandardMaterial3D.new()
	post_mat.albedo_color = Color(0.95, 0.95, 0.97)
	post_mat.metallic = 0.25
	post_mat.roughness = 0.3

	for z_sign in [-1.0, 1.0]:
		var post := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.07
		cyl.bottom_radius = 0.07
		cyl.height = GOAL_HEIGHT
		post.mesh = cyl
		post.position = Vector3(0.0, GOAL_HEIGHT * 0.5, z_sign * GOAL_WIDTH * 0.5)
		post.material_override = post_mat
		goal_root.add_child(post)

	var crossbar := MeshInstance3D.new()
	var bar_cyl := CylinderMesh.new()
	bar_cyl.top_radius = 0.07
	bar_cyl.bottom_radius = 0.07
	bar_cyl.height = GOAL_WIDTH + 0.14
	crossbar.mesh = bar_cyl
	crossbar.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	crossbar.position = Vector3(0.0, GOAL_HEIGHT, 0.0)
	crossbar.material_override = post_mat
	goal_root.add_child(crossbar)

	var net_body := StaticBody3D.new()
	net_body.collision_layer = 1
	var net_mat := StandardMaterial3D.new()
	net_mat.albedo_color = Color(0.9, 0.95, 1.0, 0.35)
	net_mat.transparency = StandardMaterial3D.TRANSPARENCY_ALPHA

	_add_net_panel(net_body, Vector3(dir * GOAL_DEPTH, GOAL_HEIGHT * 0.5, 0.0), Vector3(0.1, GOAL_HEIGHT, GOAL_WIDTH), net_mat)
	_add_net_panel(net_body, Vector3(dir * GOAL_DEPTH * 0.5, GOAL_HEIGHT * 0.5, -GOAL_WIDTH * 0.5), Vector3(GOAL_DEPTH, GOAL_HEIGHT, 0.1), net_mat)
	_add_net_panel(net_body, Vector3(dir * GOAL_DEPTH * 0.5, GOAL_HEIGHT * 0.5, GOAL_WIDTH * 0.5), Vector3(GOAL_DEPTH, GOAL_HEIGHT, 0.1), net_mat)
	_add_net_panel(net_body, Vector3(dir * GOAL_DEPTH * 0.5, GOAL_HEIGHT, 0.0), Vector3(GOAL_DEPTH, 0.1, GOAL_WIDTH), net_mat)
	goal_root.add_child(net_body)

	var area := Area3D.new()
	area.collision_layer = 0
	area.collision_mask = 2
	var area_col := CollisionShape3D.new()
	var area_box := BoxShape3D.new()
	area_box.size = Vector3(GOAL_DEPTH * 0.7, GOAL_HEIGHT - 0.1, GOAL_WIDTH - 0.2)
	area_col.shape = area_box
	area_col.position = Vector3(dir * (GOAL_DEPTH * 0.55), GOAL_HEIGHT * 0.5, 0.0)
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
