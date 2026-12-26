extends "res://tests/test_case.gd"
## The hall: the ball stays in, goals count, people and rivals are where they belong.

var world: World


func _open() -> void:
	Progress.reset()
	world = load("res://scenes/world/world.tscn").instantiate()
	add_child(world)
	world.enter()
	world.get_node("Interface").close_all()
	world.control.enabled = false
	world.control.set_physics_process(false)
	await seconds(0.2)


func test_everybody_stands_on_the_floor() -> void:
	await _open()
	for b: Bystander in world.find_children("*", "Bystander", true, false):
		if not b.visible:
			continue
		var sk := b.avatar.rig.get_skeleton()
		var arm := sk.find_bone("LeftUpperArm")
		check(sk.get_bone_pose_rotation(arm).angle_to(sk.get_bone_rest(arm).basis.get_rotation_quaternion()) > 0.4, "%s has a pose before anybody looks" % b.name)
	for c in ChallengeLibrary.all():
		world.player.recover(Transform3D(Basis(Vector3.UP, deg_to_rad(c.yaw)), c.at))
		await seconds(0.4)
		var p := world.player
		check(p.is_on_floor() and p.global_position.distance_to(c.at) < 0.1 and p.play.ball_distance() < 1.5, "%s starts on the pitch, now at %s" % [c.title, p.global_position.snappedf(0.1)])
		for stage in c.stages:
			for point: Variant in stage.get("points", []):
				if point is Vector3:
					check(absf(point.x) < Pitch.SIZE.x / 2.0 and absf(point.z) < Pitch.SIZE.y / 2.0, "%s stays between the lines" % c.title)


## However hard and wherever it is shot, the ball never leaves the boards, and nobody walks through them.
func test_the_ball_stays_in() -> void:
	await _open()
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var w := Pitch.SIZE.x / 2.0 + Pitch.ROOM
	var l := Pitch.SIZE.y / 2.0 + Pitch.ROOM
	var lost := [0]
	world.ball.lost.connect(func() -> void: lost[0] += 1)
	for i in 60:
		var way := Vector3.BACK.rotated(Vector3.UP, rng.randf() * TAU)
		world.ball.place(Vector3(rng.randf_range(-9, 9), 0.3, rng.randf_range(-19, 19)), (way + Vector3.UP * rng.randf_range(0.0, 1.6)).normalized() * rng.randf_range(12, 28))
		var worst := Vector3.ZERO
		for k in 45:
			await get_tree().physics_frame
			worst = worst.max(world.ball.global_position.abs())
		check(worst.x < w and worst.z < l, "shot %d stays inside (%s)" % [i, worst.snappedf(0.1)])
	check(lost[0] == 0, "and none is lost")
	for way: Vector3 in [Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK]:
		world.player.recover(Transform3D(Basis(Vector3.UP, atan2(way.x, way.z)), Vector3(5, 0, 5)))
		world.player.sprinting = true
		world.player.wish = way
		await seconds(5)
		var at := world.player.global_position.abs()
		check(at.x < w and at.z < l and absf(at.y) < 0.05, "running %s ends at the boards (%s)" % [way, at.snappedf(0.1)])
	world.player.wish = Vector3.ZERO


func test_goals() -> void:
	await _open()
	var heard: Array[float] = []
	world.scored.connect(func(metres: float) -> void: heard.append(metres))
	var shoot := func(at: Vector3, v: Vector3) -> void:
		world.player.recover(Transform3D(Basis(Vector3.UP, PI), at))
		world.player.play.hands_off = true
		await seconds(0.1)
		world.ball.place(at + Vector3(0, 0.2, -1))
		world.ball.kick(v, &"strike")
		await seconds(2.0)
	await shoot.call(Vector3(0, 0, -10), Vector3(0, 2, -16))
	check(heard.size() == 1 and Progress.data.stats.goals == 1, "a shot into the goal counts once")
	if heard:
		between(heard[0], 9.0, 11.5, "and it is known from where")
	await shoot.call(Vector3(5, 0, -10), Vector3(0, 2, -16))
	check(Progress.data.stats.goals == 1, "one beside it does not")
	await shoot.call(Vector3(0, 0, -10), Vector3(0, 11, -16))
	check(Progress.data.stats.goals == 1, "nor does one over the bar")
	world.runner.start(ChallengeLibrary.find(&"slalom"))
	await seconds(1.6)
	await shoot.call(Vector3(0, 0, -10), Vector3(0, 2, -16))
	check(Progress.data.stats.goals == 1, "nor one during a challenge")


func test_near_misses() -> void:
	var line := Pitch.SIZE.y / 2.0
	for shot: Array in [[1.8, 0.5, true, "past the post"], [0.0, 2.3, true, "over the bar"], [0.0, 1.0, false, "in"], [4.0, 0.5, false, "wide"], [1.0, 5.0, false, "into the net"]]:
		for side: float in [-1.0, 1.0]:
			check(Pitch.missed(Vector3(shot[0], shot[1], side * (line - 0.1)), Vector3(shot[0], shot[1], side * (line + 0.1))) == shot[2], "%s, side %d" % [shot[3], side])
	check(not Pitch.missed(Vector3(1.8, 0.5, line + 0.1), Vector3(1.8, 0.5, line + 0.2)), "only once")


func test_the_hall_celebrates() -> void:
	await _open()
	var pitch: Pitch = world.get_node("Pitch")
	pitch.announce(&"goal", 0.5)
	world.get_node("Crowd").applaud(1.0)
	for m: ShaderMaterial in [Pitch.LED, Pitch.FLOOR]:
		near(m.get_shader_parameter(&"announced"), Pitch.SHOWS.goal, 0.01, "the boards say goal")
	near(Pitch.PEOPLE.get_shader_parameter(&"cheer"), 1.0, 0.01, "everybody gets up")
	await seconds(4.5)
	near(Pitch.LED.get_shader_parameter(&"announced"), -1, 0.01, "back to the adverts")
	near(Pitch.PEOPLE.get_shader_parameter(&"cheer"), 0.0, 0.01, "and they sit down again")


func test_the_next_rival_warms_up() -> void:
	await _open()
	await seconds(0.5)
	check(world.rival.challenge != null and world.rival.body.visible and world.rival.body.global_position.distance_to(Pitch.TOUCHLINE) < 0.6, "somebody is at the touchline")
	var first := world.rival.challenge
	world.player.recover(Transform3D(Basis(Vector3.UP, -PI / 2.0), Pitch.TOUCHLINE + Vector3(1.6, 0, 0)))
	await seconds(0.4)
	check(world.near.get("kind", "") == "challenge" and world.near.id == first.id, "and can be challenged there")
	for id: StringName in [&"first_touches", &"basics", first.id]:
		Progress.record(ChallengeLibrary.find(id), true, 1)
	await seconds(0.5)
	check(world.rival.challenge != first and Progress.open(world.rival.challenge), "when beaten, the next one comes (%s)" % world.rival.challenge.title)
	Settings.set_value("unlock_all", true)
	for c in ChallengeLibrary.all():
		if c.rival and c.id != &"vega":
			Progress.record(c, true, 1)
	await seconds(0.5)
	check(world.rival.challenge.id == &"vega", "the best one last")
	Settings.set_value("unlock_all", false)
	world.runner.start(ChallengeLibrary.find(&"milo"))
	await seconds(0.3)
	check(world.rival.challenge.id == &"milo" and absf(world.rival.body.global_position.distance_to(world.player.global_position) - Rival.BESIDE) < 0.3, "a challenge brings its own rival to the middle")
	world.runner.give_up()
	world.runner.close()
	await seconds(0.5)
	check(world.rival.body.global_position.distance_to(Pitch.TOUCHLINE) < 0.6, "and afterwards the touchline has its rival back")


func test_the_hall_is_cheap() -> void:
	await _open()
	var mesh: Mesh = world.get_node("Pitch").find_children("*", "MeshInstance3D", true, false)[0].mesh
	var corners := 0
	for i in mesh.get_surface_count():
		corners += mesh.surface_get_array_len(i)
	check(mesh.get_surface_count() == 6 and corners < 90000, "one mesh with six surfaces and %d corners" % corners)


func test_automatic_resolution_settles() -> void:
	for phone: Array in [
			["slow", func(lines: float) -> float: return minf(60.0, 60.0 * pow(560.0 / lines, 2)), 510, 570],
			["fast", func(_lines: float) -> float: return 60.0, 1080, 1080],
			["held back by its processor", func(_lines: float) -> float: return 24.0, 720, 720]]:
		var auto := AutoQuality.new()
		var level: int = Settings.DEFAULTS.auto_level
		for i in 60:
			level = auto.judge(phone[1].call(Settings.LINES[level]), level)
		between(Settings.LINES[level], phone[2], phone[3], "a phone that is %s: lines" % phone[0])
		auto.free()
	# the middle frame would call this 60 fps
	var uneven := PackedFloat32Array()
	for i in 90:
		uneven.append(0.0166 if i % 5 < 3 else 0.0333)
	uneven.append_array([0.2, 0.3, 0.4])
	near(AutoQuality.rate(uneven), 43.0, 1.0, "a phone that shows every other frame late does not count as fast, single hitches do not count")


func test_the_speed_test_picks_a_driver() -> void:
	check(SpeedTest.fastest({"Vulkan": [24.0, 38.0], "OpenGL": [31.0, 52.0]}, "Vulkan") == "OpenGL", "the faster driver wins")
	check(SpeedTest.fastest({"Vulkan": [30.0, 45.0], "OpenGL": [31.0, 45.5]}, "Vulkan") == "Vulkan", "a hair faster is not worth a change")
	check(SpeedTest.fastest({"Vulkan": [24.0, 38.0], "OpenGL": [0.0, 0.0]}, "Vulkan") == "Vulkan", "a driver that does not start never wins")
	var picture := Image.create_empty(320, 180, false, Image.FORMAT_RGB8)
	check(not SpeedTest.shows_hall(picture), "an empty screen is no picture")
	picture.fill(Color("8a8a8a"))
	check(not SpeedTest.shows_hall(picture), "nor is a grey one")
	picture.fill_rect(Rect2i(0, 80, 320, 60), Pitch.COURT)
	check(SpeedTest.shows_hall(picture), "the pitch is")
	check(Settings.LINES[SpeedTest.level_for(720)] == 720 and Settings.LINES[SpeedTest.level_for(480)] == 510, "the first resolution fits the result")


func test_nobody_stands_in_front_of_the_star() -> void:
	var before: int = Settings.values.effects_quality
	Settings.set_value("effects_quality", 2)
	await _open()
	world.enter()
	world.runner.start(ChallengeLibrary.find(&"rook"))
	await seconds(2.0)
	world.runner.process_mode = Node.PROCESS_MODE_DISABLED  # the match would take the camera back
	world.rival.process_mode = Node.PROCESS_MODE_DISABLED
	var people: Array[Node3D] = []
	people.assign(world.get_node("Crowd").bodies().filter(func(b: Bystander) -> bool: return b.visible))
	check(people.size() >= 7, "%d people round the court" % people.size())
	var middle := world.runner.challenge.at
	for i in 12:
		var at := middle + Vector3([-2.5, 0.0, 2.5][i % 3], 0.05, [-4.0, -1.5, 1.5, 4.0][i / 3])
		world.player.recover(Transform3D(Basis(Vector3.UP, i * 2.4), at))
		world.camera.star(world.player, INF, 1.2 * (i % 2))
		var closest := INF
		for step in 10:
			await seconds(0.5)
			var eye := world.camera.global_position + world.camera.basis.x * world.camera.h_offset
			for b in people:
				closest = minf(closest, (b.global_position - eye).slide(Vector3.UP).length())
		check(world.camera._star == world.player and closest > 0.8, "%.1f m to the next one at %s" % [closest, at])
	world.camera.cut_back()
	Settings.set_value("effects_quality", before)
