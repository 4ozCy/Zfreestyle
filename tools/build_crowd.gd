extends SceneTree
## Takes the pictures of the people in the stands: assets/world/crowd.png, 16 columns (the last is an empty seat) by
## 4 rows (sitting, sitting and clapping, arms up, standing and clapping), 1 by 2 metres each.
##     xvfb-run godot --resolution 64x64 --rendering-method mobile --fixed-fps 60 -s tools/build_crowd.gd [-- out.png]

const CELL := Vector2i(128, 256)
const PEOPLE := 15
const FINER := 3  ## the pictures are taken this much larger
const SEAT := 0.44

var _view := SubViewport.new()
var _avatar: Node3D
var _seat := Node3D.new()


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_view.size = CELL * FINER
	_view.transparent_bg = true
	_view.own_world_3d = true
	_view.msaa_3d = Viewport.MSAA_4X
	_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(_view)
	_light()
	_avatar = (load("res://scenes/player/avatar.tscn") as PackedScene).instantiate()
	_view.add_child(_avatar)
	for part: Array in [[Vector3(0, SEAT - 0.03, 0.02), Vector3(0.44, 0.06, 0.42)], [Vector3(0, SEAT + 0.17, -0.21), Vector3(0.44, 0.34, 0.05)], [Vector3(0, SEAT + 0.34, -0.21), Vector3(0.36, 0.06, 0.05)]]:
		var box := MeshInstance3D.new()
		box.mesh = BoxMesh.new()
		box.mesh.size = part[1]
		box.position = part[0]
		box.material_override = StandardMaterial3D.new()
		box.material_override.albedo_color = Color("27485c")
		_seat.add_child(box)
	_view.add_child(_seat)
	var sheet := Image.create(CELL.x * (PEOPLE + 1), CELL.y * 4, false, Image.FORMAT_RGBA8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 21
	for who in PEOPLE + 1:
		if who < PEOPLE:
			var look: Dictionary = load("res://scripts/player/wardrobe.gd").random_look(rng)
			look.number = 0
			_avatar.wear(look)
			load("res://scripts/player/wardrobe.gd").shade(_avatar.outfit(), false)
		for row in 4:
			_avatar.visible = who < PEOPLE
			_seat.get_child(0).visible = row < 2 or who == PEOPLE  # folds up behind who stands
			_pose(row, rng)
			RenderingServer.render_loop_enabled = false  # needs --fixed-fps
			for i in 50:
				await process_frame
			RenderingServer.render_loop_enabled = true
			sheet.blit_rect(await _shoot(), Rect2i(Vector2i.ZERO, CELL), Vector2i(who * CELL.x, row * CELL.y))
	sheet.fix_alpha_edges()
	var args := OS.get_cmdline_user_args()
	sheet.save_png(args[0] if args else "res://assets/world/crowd.png")
	quit()


func _light() -> void:
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 2.0
	camera.position = Vector3(0, 1.0, 5.0)
	_view.add_child(camera)
	var lamp := DirectionalLight3D.new()
	lamp.rotation_degrees = Vector3(-42, 24, 0)
	lamp.light_energy = 1.0
	_view.add_child(lamp)
	var air := WorldEnvironment.new()
	air.environment = Environment.new()
	air.environment.background_mode = Environment.BG_COLOR
	air.environment.background_color = Color.BLACK
	air.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	air.environment.ambient_light_color = Color(0.77, 0.80, 0.86)
	air.environment.ambient_light_energy = 0.55
	_view.add_child(air)


func _pose(row: int, rng: RandomNumberGenerator) -> void:
	var sits := row < 2
	_avatar.stop_gesture()
	if sits:
		_avatar.gesture(&"sit")
	var p: Object = _avatar.rig.pose
	p.arms = 0.0 if row == 0 else 1.0
	p.look = 1.0
	p.look_at = Vector3(rng.randf_range(-1.2, 1.2), 0.9, 4.0)
	var hands := Vector3(-0.15, -0.12, 0.34)
	if row == 2:
		hands = Vector3(rng.randf_range(0.10, 0.28), rng.randf_range(0.40, 0.50), rng.randf_range(0.05, 0.2))
	p.hands[0] = hands
	p.hands[1] = hands + (Vector3(rng.randf_range(-0.08, 0.08), rng.randf_range(-0.12, 0.0), 0.0) if row == 2 else Vector3.ZERO)
	_avatar.position = Vector3(0, 0, -0.05 if sits else 0.1)


func _shoot() -> Image:
	for i in 2:
		await RenderingServer.frame_post_draw
	var picture := _view.get_texture().get_image()
	picture.convert(Image.FORMAT_RGBA8)
	picture.resize(CELL.x, CELL.y, Image.INTERPOLATE_LANCZOS)
	return picture
