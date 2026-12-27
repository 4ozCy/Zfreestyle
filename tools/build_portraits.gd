extends SceneTree
## Takes the pictures the menus use: assets/portraits/<rival>.png, assets/closet/<slot>_<item>.png and assets/ui/trophy.png.
##     xvfb-run godot --resolution 64x64 --rendering-method mobile --fixed-fps 60 -s tools/build_portraits.gd [-- rivals|closet]

const FINER := 2  ## the pictures are taken this much larger
const PORTRAIT := Vector2i(420, 540)
const ITEM := Vector2i(256, 200)
const TROPHY := Vector2i(300, 360)
const PLAIN := {"top_color": Color("c9ced2"), "bottom_color": Color("2c3848"), "sock_color": Color("eef0ee"), "number": 0}
## slot -> middle of the picture, metres it is high, turn in degrees
const CLOSE := {"skin": [Vector3(0, 1.64, 0.02), 0.36, 24.0], "hair": [Vector3(0, 1.67, 0), 0.42, 38.0], "top": [Vector3(0, 1.24, 0), 0.82, 18.0], "bottom": [Vector3(0, 0.62, 0), 0.98, 18.0],
	"socks": [Vector3(0, 0.27, 0), 0.52, 42.0], "boots": [Vector3(0, 0.10, 0.06), 0.36, 58.0], "accessory": [Vector3(0, 1.60, 0), 0.46, 26.0]}
## celebration -> seconds into it, middle and height of the picture
const MOMENTS := {"cheer": [0.95, 1.42, 2.55], "toprock": [1.5, 0.93, 1.95], "cossack": [3.3, 0.72, 1.6], "backflip": [0.92, 1.12, 1.75]}

var _view := SubViewport.new()
var _camera := Camera3D.new()
var _avatar: Node3D


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var what := OS.get_cmdline_user_args()
	var closet: GDScript = load("res://scripts/progression/closet.gd")
	var wardrobe: GDScript = load("res://scripts/player/wardrobe.gd")
	_studio()
	_avatar = (load("res://scenes/player/avatar.tscn") as PackedScene).instantiate()
	_view.add_child(_avatar)
	if not "closet" in what:
		DirAccess.make_dir_recursive_absolute("res://assets/portraits")
		var table: Dictionary = load("res://scripts/challenges/rivals.gd").TABLE
		_avatar.rig.pose.look = 1.0  # into the camera
		_avatar.rig.pose.look_at = Vector3(1.6, 1.62, 3.6)
		for id: StringName in table:
			_wear(table[id].look, wardrobe)
			await _take("res://assets/portraits/%s.png" % id, PORTRAIT, Vector3(0, 1.45, 0), 0.94, 24.0)
		_avatar.rig.pose.look = 0.0
	if not "rivals" in what:
		DirAccess.make_dir_recursive_absolute("res://assets/closet")
		for face: StringName in wardrobe.FACES:
			_wear(PLAIN.merged({"face": face, "skin": wardrobe.TONES[face][0], "hair": &"Buzz"}), wardrobe)
			await _take("res://assets/closet/skin_%s.png" % face, ITEM, CLOSE.skin[0], CLOSE.skin[1], CLOSE.skin[2])
		for item: Dictionary in closet.ITEMS:
			var path := "res://assets/closet/%s_%s.png" % [item.slot, item.id]
			if item.slot == "celebration":
				_wear(PLAIN, wardrobe)
				_avatar.gesture(StringName(item.id))
				for i in roundi(MOMENTS[item.id][0] * 60.0) - 40:  # the rest passes while the picture is taken
					await process_frame
				await _take(path, ITEM, Vector3(0, MOMENTS[item.id][1], 0), MOMENTS[item.id][2], 40.0)
				_avatar.stop_gesture()
			elif item.slot != "ball":
				_wear(PLAIN.merged({item.slot: StringName(item.id)}, true), wardrobe)
				await _take(path, ITEM, CLOSE[item.slot][0], CLOSE[item.slot][1], CLOSE[item.slot][2])
		_avatar.hide()
		var ball := Node3D.new()
		ball.add_child((load("res://scenes/football/football.tscn") as PackedScene).instantiate().get_node("Mesh").duplicate())
		_view.add_child(ball)
		for item: Dictionary in closet.in_slot("ball"):
			closet.dress_ball(ball, item.id)
			await _take("res://assets/closet/ball_%s.png" % item.id, ITEM, Vector3.ZERO, 0.27, 20.0)
		ball.hide()
		_view.add_child((load("res://scripts/world/trophy.gd") as GDScript).new())
		await _take("res://assets/ui/trophy.png", TROPHY, Vector3(0, 0.23, 0), 0.52, 18.0)
	quit()


func _wear(look: Dictionary, wardrobe: GDScript) -> void:
	_avatar.wear(look)
	_avatar.outfit().lod_bias = 100.0
	_avatar.contact.hide()
	wardrobe.shade(_avatar.outfit(), false)


## The same light as in Stage.
func _studio() -> void:
	_view.transparent_bg = true
	_view.own_world_3d = true
	_view.msaa_3d = Viewport.MSAA_8X
	_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(_view)
	_camera.projection = Camera3D.PROJECTION_PERSPECTIVE
	_camera.fov = 14.0
	_view.add_child(_camera)
	for lamp: Array in [[Vector3(-48, -34, 0), Color.WHITE, 0.95], [Vector3(-18, 150, 0), Color("ff9a70"), 0.7]]:
		var light := DirectionalLight3D.new()
		light.rotation_degrees = lamp[0]
		light.light_color = lamp[1]
		light.light_energy = lamp[2]
		_view.add_child(light)
	var air := WorldEnvironment.new()
	air.environment = Environment.new()
	air.environment.background_mode = Environment.BG_COLOR
	air.environment.background_color = Color.BLACK
	air.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	air.environment.ambient_light_color = Color("aebfd6")
	air.environment.ambient_light_energy = 0.5
	_view.add_child(air)


func _take(path: String, size: Vector2i, at: Vector3, high: float, turn: float) -> void:
	_view.size = size * FINER
	_camera.position = at + Basis(Vector3.UP, deg_to_rad(turn)) * Vector3(0, 0.02, 1.0) * (high / 2.0 / tan(deg_to_rad(_camera.fov / 2.0)))
	_camera.look_at(at)
	RenderingServer.render_loop_enabled = false  # needs --fixed-fps
	for i in 40:
		await process_frame
	RenderingServer.render_loop_enabled = true
	for i in 2:
		await RenderingServer.frame_post_draw
	var picture := _view.get_texture().get_image()
	picture.convert(Image.FORMAT_RGBA8)
	picture.resize(size.x, size.y, Image.INTERPOLATE_LANCZOS)
	picture.fix_alpha_edges()
	picture.save_png(path)
