extends SceneTree
## Writes scenes/football/football.tscn and scenes/player/{freestyler,player}.tscn. Run: godot --headless -s tools/build_player_scenes.gd

func own(root: Node, node: Node, parent: Node = null) -> Node:
	(parent if parent else root).add_child(node)
	node.owner = root
	return node


func save(root: Node, path: String) -> void:
	var ps := PackedScene.new()
	ps.pack(root)
	print(path, " ", error_string(ResourceSaver.save(ps, path)))


func shape(s: Shape3D) -> CollisionShape3D:
	var c := CollisionShape3D.new()
	c.name = "Shape"
	c.shape = s
	return c


## A positional sound source that can play several sounds at once.
func voices(title: String, script: String, reach: float) -> AudioStreamPlayer3D:
	var v := AudioStreamPlayer3D.new()
	v.name = title
	if script:
		v.set_script(load(script))
	v.stream = AudioStreamPolyphonic.new()
	v.stream.polyphony = 10
	v.unit_size = reach
	v.max_distance = 60.0
	v.panning_strength = 0.7
	v.bus = &"Effects"
	return v


func puffs() -> Node3D:
	var p := Node3D.new()
	p.name = "Puffs"
	p.set_script(load("res://scripts/world/puffs.gd"))
	return p


func _initialize() -> void:
	var ball := RigidBody3D.new()
	ball.name = "Football"
	ball.set_script(load("res://scripts/football/football.gd"))
	ball.mass = 0.43
	ball.collision_layer = 4
	ball.collision_mask = 1 | 8 | 32
	ball.continuous_cd = true
	ball.contact_monitor = true
	ball.max_contacts_reported = 4
	ball.can_sleep = false
	ball.linear_damp_mode = RigidBody3D.DAMP_MODE_REPLACE
	ball.angular_damp_mode = RigidBody3D.DAMP_MODE_REPLACE
	ball.linear_damp = 0.0
	ball.angular_damp = 0.0
	var pm := PhysicsMaterial.new()
	pm.friction = 0.6
	pm.bounce = 0.72
	ball.physics_material_override = pm
	var sphere := SphereShape3D.new()
	sphere.radius = Football.RADIUS
	own(ball, shape(sphere))
	var mesh := MeshInstance3D.new()
	mesh.name = "Mesh"
	mesh.mesh = SphereMesh.new()
	mesh.mesh.radius = Football.RADIUS
	mesh.mesh.height = Football.RADIUS * 2
	mesh.mesh.radial_segments = 32
	mesh.mesh.rings = 16
	var mat := ShaderMaterial.new()
	mat.shader = load("res://assets/football/football.gdshader")
	mat.resource_local_to_scene = true
	mesh.material_override = mat
	own(ball, mesh)
	var trail := MeshInstance3D.new()
	trail.name = "Trail"
	trail.set_script(load("res://scripts/football/ball_trail.gd"))
	trail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var ribbon := StandardMaterial3D.new()
	ribbon.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ribbon.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ribbon.cull_mode = BaseMaterial3D.CULL_DISABLED
	ribbon.vertex_color_use_as_albedo = true
	trail.material_override = ribbon
	own(ball, trail)
	var voice := own(ball, voices("Feedback", "res://scripts/football/ball_feedback.gd", 5.0))
	var roll := voices("Roll", "", 4.0)
	roll.stream = null
	roll.volume_db = -80.0
	own(ball, roll, voice)
	own(ball, puffs(), voice)
	save(ball, "res://scenes/football/football.tscn")

	var body := CharacterBody3D.new()
	body.name = "Freestyler"
	body.set_script(load("res://scripts/player/freestyler.gd"))
	body.collision_layer = 2
	body.collision_mask = 1 | 8 | 64
	body.floor_max_angle = deg_to_rad(50)
	body.floor_snap_length = 0.3
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.27
	capsule.height = 1.78
	var col := shape(capsule)
	col.position.y = 0.89
	own(body, col)
	var avatar: Node = load("res://scenes/player/avatar.tscn").instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
	own(body, avatar)
	var play := Node.new()
	play.name = "Freestyle"
	play.set_script(load("res://scripts/freestyle/freestyle.gd"))
	own(body, play)
	var pose := Node.new()
	pose.name = "TrickPose"
	pose.set_script(load("res://scripts/freestyle/trick_pose.gd"))
	own(body, pose)
	own(body, puffs(), own(body, voices("Feedback", "res://scripts/player/body_feedback.gd", 4.0)))
	save(body, "res://scenes/player/freestyler.tscn")

	var player: Node = load("res://scenes/player/freestyler.tscn").instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
	player.name = "Player"
	player.add_to_group("player", true)
	var camera := Camera3D.new()
	camera.name = "Camera"
	camera.set_script(load("res://scripts/player/follow_camera.gd"))
	camera.current = true
	camera.near = 0.08
	camera.far = 700.0
	camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF  # it follows the interpolated body itself
	own(player, camera)
	camera.body = player
	var input := Node.new()
	input.name = "Input"
	input.set_script(load("res://scripts/player/player_input.gd"))
	own(player, input)
	input.body = player
	input.camera = camera
	save(player, "res://scenes/player/player.tscn")
	quit()
