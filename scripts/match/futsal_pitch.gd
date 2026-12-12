class_name FutsalPitch
extends Node3D

signal goal_scored(goal_side_team: String)

const STADIUM_MODEL_PATH: String = "res://assets/models/stadium.glb"
const HALF_LEN: float = 18.0
const HALF_WID: float = 9.0

var sfx_whistle: AudioStreamPlayer
var sfx_kick: AudioStreamPlayer
var sfx_goal: AudioStreamPlayer

func _ready() -> void:
	_setup_lighting()
	_build_floor_collision()
	_build_court_surface()
	_build_stadium_scenery()
	_build_court_lines()
	_build_goals()
	_setup_audio()

func _setup_lighting() -> void:
	var we: WorldEnvironment = WorldEnvironment.new()
	var env: Environment = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.06, 0.09, 0.15)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.72, 0.76, 0.84)
	env.ambient_light_energy = 0.95
	we.environment = env
	add_child(we)

	var sun: DirectionalLight3D = DirectionalLight3D.new()
	sun.light_energy = 1.15
	sun.shadow_enabled = false
	sun.rotation_degrees = Vector3(-55.0, 32.0, 0.0)
	add_child(sun)

func _build_floor_collision() -> void:
	var body: StaticBody3D = StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	var col: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = Vector3(64.0, 1.0, 44.0)
	col.shape = box
	col.position = Vector3(0.0, -0.5, 0.0)
	body.add_child(col)
	add_child(body)

func _build_court_surface() -> void:
	var outer_mat: StandardMaterial3D = StandardMaterial3D.new()
	outer_mat.albedo_color = Color(0.09, 0.16, 0.28)
	outer_mat.roughness = 0.55
	_add_box_mesh(Vector3(0.0, -0.02, 0.0), Vector3(44.0, 0.03, 25.0), outer_mat)

	var court_mat: StandardMaterial3D = StandardMaterial3D.new()
	court_mat.albedo_color = Color(0.11, 0.44, 0.74)
	court_mat.roughness = 0.38
	_add_box_mesh(Vector3(0.0, -0.002, 0.0), Vector3(HALF_LEN * 2.0, 0.01, HALF_WID * 2.0), court_mat)

	var pen_mat: StandardMaterial3D = StandardMaterial3D.new()
	pen_mat.albedo_color = Color(0.16, 0.54, 0.84)
	pen_mat.roughness = 0.36
	_add_box_mesh(Vector3(-15.0, 0.001, 0.0), Vector3(6.0, 0.006, 8.2), pen_mat)
	_add_box_mesh(Vector3(15.0, 0.001, 0.0), Vector3(6.0, 0.006, 8.2), pen_mat)

	var board_mat: StandardMaterial3D = StandardMaterial3D.new()
	board_mat.albedo_color = Color(0.07, 0.12, 0.22)
	board_mat.roughness = 0.45
	_add_box_mesh(Vector3(0.0, 0.38, -10.3), Vector3(39.6, 0.76, 0.25), board_mat)
	_add_box_mesh(Vector3(0.0, 0.38, 10.3), Vector3(39.6, 0.76, 0.25), board_mat)
	_add_box_mesh(Vector3(-19.8, 0.38, 0.0), Vector3(0.25, 0.76, 20.8), board_mat)
	_add_box_mesh(Vector3(19.8, 0.38, 0.0), Vector3(0.25, 0.76, 20.8), board_mat)

func _build_stadium_scenery() -> void:
	if not ResourceLoader.exists(STADIUM_MODEL_PATH):
		return
	var res: Resource = load(STADIUM_MODEL_PATH)
	if not (res is PackedScene):
		return
	var scene: PackedScene = res as PackedScene
	var inst: Node = scene.instantiate()
	if not (inst is Node3D):
		return
	var stadium: Node3D = inst as Node3D
	add_child(stadium)
	_strip_collisions(stadium)
	_fit_stadium_around_court(stadium)

func _strip_collisions(node: Node) -> void:
	if node is CollisionObject3D or node is CollisionShape3D:
		node.queue_free()
		return
	for child: Node in node.get_children():
		_strip_collisions(child)

func _fit_stadium_around_court(root: Node3D) -> void:
	var meshes: Array[MeshInstance3D] = []
	_collect_meshes(root, meshes)
	if meshes.is_empty():
		return
	var combined: AABB = AABB()
	var first: bool = true
	for m: MeshInstance3D in meshes:
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if m.mesh == null:
			continue
		var rel: Transform3D = _get_rel_transform(root, m)
		var box: AABB = rel * m.mesh.get_aabb()
		if first:
			combined = box
			first = false
		else:
			combined = combined.merge(box)
	if first:
		return

	if combined.size.z > combined.size.x * 1.15:
		root.rotation_degrees.y = 90.0
		var tmp_x: float = combined.size.x
		combined.size.x = combined.size.z
		combined.size.z = tmp_x

	var sx: float = 56.0 / maxf(combined.size.x, 0.01)
	var sz: float = 34.0 / maxf(combined.size.z, 0.01)
	var s: float = minf(sx, sz)
	root.scale = Vector3(s, s, s)
	var center_x: float = (combined.position.x + combined.size.x * 0.5) * s
	var center_z: float = (combined.position.z + combined.size.z * 0.5) * s
	var min_y: float = combined.position.y * s
	root.position = Vector3(-center_x, -min_y - 0.05, -center_z)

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

func _build_court_lines() -> void:
	var line_mat: StandardMaterial3D = StandardMaterial3D.new()
	line_mat.albedo_color = Color(0.96, 0.97, 0.99, 0.92)
	line_mat.transparency = StandardMaterial3D.TRANSPARENCY_ALPHA

	_add_box_mesh(Vector3(0.0, 0.006, -HALF_WID), Vector3(HALF_LEN * 2.0, 0.004, 0.11), line_mat)
	_add_box_mesh(Vector3(0.0, 0.006, HALF_WID), Vector3(HALF_LEN * 2.0, 0.004, 0.11), line_mat)
	_add_box_mesh(Vector3(-HALF_LEN, 0.006, 0.0), Vector3(0.11, 0.004, HALF_WID * 2.0), line_mat)
	_add_box_mesh(Vector3(HALF_LEN, 0.006, 0.0), Vector3(0.11, 0.004, HALF_WID * 2.0), line_mat)
	_add_box_mesh(Vector3(0.0, 0.006, 0.0), Vector3(0.11, 0.004, HALF_WID * 2.0), line_mat)

	var ring: MeshInstance3D = MeshInstance3D.new()
	var torus: TorusMesh = TorusMesh.new()
	torus.inner_radius = 2.92
	torus.outer_radius = 3.03
	ring.mesh = torus
	ring.position = Vector3(0.0, 0.006, 0.0)
	ring.scale = Vector3(1.0, 0.05, 1.0)
	ring.material_override = line_mat
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ring)

func _add_box_mesh(pos: Vector3, sz: Vector3, mat: Material) -> void:
	var m: MeshInstance3D = MeshInstance3D.new()
	var bm: BoxMesh = BoxMesh.new()
	bm.size = sz
	m.mesh = bm
	m.position = pos
	m.material_override = mat
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(m)

func _build_goals() -> void:
	_make_single_goal(1.0, "home")
	_make_single_goal(-1.0, "away")

func _make_single_goal(side_x: float, side_name: String) -> void:
	var gx: float = side_x * HALF_LEN
	var post_mat: StandardMaterial3D = StandardMaterial3D.new()
	post_mat.albedo_color = Color(0.96, 0.96, 0.98)
	post_mat.roughness = 0.25

	_add_box_mesh(Vector3(gx, 1.0, -1.52), Vector3(0.10, 2.0, 0.10), post_mat)
	_add_box_mesh(Vector3(gx, 1.0, 1.52), Vector3(0.10, 2.0, 0.10), post_mat)
	_add_box_mesh(Vector3(gx, 2.02, 0.0), Vector3(0.10, 0.10, 3.14), post_mat)

	var net_body: StaticBody3D = StaticBody3D.new()
	net_body.collision_layer = 1
	_add_box_col(net_body, Vector3(gx + side_x * 1.25, 1.0, 0.0), Vector3(0.15, 2.1, 3.2))
	_add_box_col(net_body, Vector3(gx + side_x * 0.65, 1.0, -1.60), Vector3(1.3, 2.1, 0.12))
	_add_box_col(net_body, Vector3(gx + side_x * 0.65, 1.0, 1.60), Vector3(1.3, 2.1, 0.12))
	_add_box_col(net_body, Vector3(gx + side_x * 0.65, 2.08, 0.0), Vector3(1.3, 0.12, 3.2))
	add_child(net_body)

	var area: Area3D = Area3D.new()
	area.collision_layer = 0
	area.collision_mask = 2
	var acol: CollisionShape3D = CollisionShape3D.new()
	var abox: BoxShape3D = BoxShape3D.new()
	abox.size = Vector3(0.95, 1.92, 2.85)
	acol.shape = abox
	acol.position = Vector3(gx + side_x * 0.65, 0.96, 0.0)
	area.add_child(acol)
	area.body_entered.connect(func(body: Node3D) -> void:
		if body is RigidBody3D:
			goal_scored.emit(side_name)
	)
	add_child(area)

func _add_box_col(parent: StaticBody3D, pos: Vector3, sz: Vector3) -> void:
	var col: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = sz
	col.shape = box
	col.position = pos
	parent.add_child(col)

func _setup_audio() -> void:
	sfx_whistle = _make_player(_gen_tone(2750.0, 0.32, 0.45))
	sfx_kick = _make_player(_gen_tone(145.0, 0.11, 0.65))
	sfx_goal = _make_player(_gen_tone(520.0, 0.65, 0.50))

func _make_player(stream: AudioStreamWAV) -> AudioStreamPlayer:
	var p: AudioStreamPlayer = AudioStreamPlayer.new()
	p.stream = stream
	add_child(p)
	return p

func _gen_tone(freq: float, dur: float, amp: float) -> AudioStreamWAV:
	var rate: int = 22050
	var count: int = int(float(rate) * dur)
	var data: PackedByteArray = PackedByteArray()
	data.resize(count * 2)
	for i: int in range(count):
		var t: float = float(i) / float(rate)
		var env: float = maxf(0.0, 1.0 - (t / dur))
		var s: float = sin(TAU * freq * t) * env * amp
		data.encode_s16(i * 2, int(clampf(s, -1.0, 1.0) * 32000.0))
	var wav: AudioStreamWAV = AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.data = data
	return wav

func play_whistle() -> void:
	if sfx_whistle != null:
		sfx_whistle.play()

func play_kick() -> void:
	if sfx_kick != null:
		sfx_kick.play()

func play_goal() -> void:
	if sfx_goal != null:
		sfx_goal.play()

# END_OF_FILE
