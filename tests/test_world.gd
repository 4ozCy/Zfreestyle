extends "res://tests/test_case.gd"
## The city: everything on the map can be stood on, stairs work, falling and getting lost end well.

var world: World


func _open() -> void:
	world = load("res://scenes/world/world.tscn").instantiate()
	world.get_node("Interface").free()
	add_child(world)
	world.enter()
	world.control.enabled = false
	world.control.set_physics_process(false)
	await seconds(0.2)


func _put(at: Vector3, yaw := 0.0) -> void:
	world.player.recover(Transform3D(Basis(Vector3.UP, yaw), at))
	world.player.wish = Vector3.ZERO


func test_every_place_has_ground() -> void:
	Progress.reset()
	await _open()
	var spots := {}
	for c in ChallengeLibrary.all():
		spots[c.title] = c.at
	for id: String in Places.RESTS:
		spots["rest " + id] = Places.RESTS[id]
	for id: String in Places.SPOTS:
		if id != "wheel":
			spots["travel " + id] = Vector3.INF
	for name: String in spots:
		if spots[name] == Vector3.INF:
			world.travel(name.trim_prefix("travel "))
		else:
			_put(spots[name])
		var start := world.player.global_position
		await seconds(0.5)
		var p := world.player
		check(p.is_on_floor() and p.global_position.distance_to(start) < 0.6, "%s: stands where it should (%s → %s)" % [name, start.snappedf(0.1), p.global_position.snappedf(0.1)])
		check(p.play.ball_distance() < 2.0, "%s: the ball stays near (%.1f m)" % [name, p.play.ball_distance()])


func test_pickups() -> void:
	Progress.reset()
	await _open()
	check(world.get_node("Pickups").get_child_count() == Places.PICKUPS.size(), "all golden balls are out")
	var space := world.get_world_3d().direct_space_state
	for id: String in Places.PICKUPS:
		var at: Vector3 = Places.PICKUPS[id]
		var q := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.1, at + Vector3.DOWN * 1.6, 1)
		check(not space.intersect_ray(q).is_empty(), "%s floats within reach of the ground" % id)
		_put(at + Vector3.DOWN * 0.3)
		await seconds(0.25)
		check(id in Progress.data.pickups, "%s can be collected" % id)
	check(Progress.data.pickups.size() == Places.PICKUPS.size(), "each once")


## Walks from a to b in a straight line; the height tells whether the stairs carried the body.
func _walk(a: Vector3, b: Vector3, limit := 25.0) -> bool:
	_put(a)
	world.ball.place(a + Vector3(0, 30, 0))
	world.ball.freeze = true
	world.player.play.cancel()
	var there := func() -> bool:
		var gap := (b - world.player.global_position)
		world.player.wish = gap.slide(Vector3.UP).normalized()
		return gap.slide(Vector3.UP).length() < 0.4
	var ok: bool = await until(there, limit)
	world.player.wish = Vector3.ZERO
	world.ball.freeze = false
	await seconds(0.3)
	return ok and absf(world.player.global_position.y - b.y) < 0.35


func test_stairs_ramps_and_curbs() -> void:
	Progress.reset()
	Progress.data.xp = Progress.TIER_XP[2]
	await _open()
	var ways := {
		"plaza to boardwalk, across the street": [Vector3(0, 0.12, 30), Vector3(0, 0.1, 57)],
		"beach steps down": [Vector3(0, 0.1, 58.5), Vector3(0, -1.3, 66)], "beach steps up": [Vector3(0, -1.3, 66), Vector3(0, 0.1, 58.5)],
		"onto the pier": [Vector3(30.5, 0.1, 58), Vector3(30.5, 0.1, 80)],
		"skate steps up": [Vector3(78.5, 0.12, 5), Vector3(78.5, 1.0, -3)], "skate ramp up": [Vector3(55.5, 0.12, -3.4), Vector3(65, 1.0, -3.4)],
		"clock tower to Globe Park, across the street": [Vector3(3, 0.12, -15), Vector3(3, 0.12, -50)],
	}
	for name: String in ways:
		check(await _walk(ways[name][0], ways[name][1]), "%s: ended at %s" % [name, world.player.global_position.snappedf(0.1)])


func test_falling_and_unstuck() -> void:
	Progress.reset()
	await _open()
	_put(Vector3(0, 0.12, 20))
	await seconds(1.5)
	world.player.global_position = Vector3(60, 0, 135)  # in the open sea
	await seconds(0.3)
	check(await until(func() -> bool: return world.player.is_on_floor() and world.player.global_position.y > -0.5, 8.0), "falling into the sea leads back to land, now at %s" % world.player.global_position.snappedf(0.1))
	check(world.player.play.ball_distance() < 2.0, "with the ball")
	world.ball.place(Vector3(60, 0, 135))
	check(await until(func() -> bool: return world.player.play.ball_distance() < 2.0, 6.0), "a ball in the sea comes back")


func test_locked_places_open_with_progress() -> void:
	Progress.reset()
	await _open()
	var street := Vector3(56.45, 0.12, -52)
	var up := Vector3(56.45, 2.0, -59)
	check(not await _walk(street, up, 6.0), "the rooftop stairs are closed to a Rookie")
	Progress.add_xp(Progress.TIER_XP[Places.ROOFTOP_TIER])
	await seconds(0.6)
	await _walk(street, up, 8.0)
	check(world.player.global_position.y > 1.2, "and open for a Street Player, now at %s" % world.player.global_position.snappedf(0.1))


func test_position_is_remembered() -> void:
	Progress.reset()
	await _open()
	_put(Vector3(-30, 0.12, 7), 1.0)
	await seconds(5.5)
	Progress.save()
	Progress.reload()
	world.to_menu()
	world.enter()
	check(world.player.global_position.distance_to(Vector3(-30, 0.1, 7)) < 1.0, "continues where it stopped (%s)" % world.player.global_position.snappedf(0.1))


func test_day_moves_on() -> void:
	Progress.reset()
	await _open()
	var before: String = world.daylight.now()
	world.rest()
	await seconds(2.0)
	check(world.daylight.now() != before, "a rest changes the light from %s to %s" % [before, world.daylight.now()])


## Three pretend phones: how fast they draw a picture of the given height.
## Shadows are baked for four positions of the sun: after a change to the city or the sun they have to be baked again.
func test_the_baked_shade_fits_the_city() -> void:
	await _open()
	var map: Image = (load("res://assets/environment/shade.png") as Texture2D).get_image()
	var ray := PhysicsRayQueryParameters3D.new()
	ray.collision_mask = 1
	for look: StringName in [&"golden", &"sunset", &"morning", &"day"]:
		world.daylight.hold(look)
		var channel: Vector4 = Daylight.LOOKS[look].shade
		var fit := 0
		var dark := 0
		var all := 0
		for x in range(-100, 101, 8):
			for z in range(-70, 51, 8):
				var spot := world._ground(Vector3(x, 0, z))
				if spot.y > 0.5:
					continue  # something stands there
				ray.to = spot + Vector3.UP * 0.4
				ray.from = ray.to + world.daylight.sun.basis.z * 200.0
				var blocked := not world.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()
				var c := map.get_pixelv(Vector2i((Vector2(x, z - 8.0) / 264.0 + Vector2(0.5, 0.5)) * map.get_size().x))
				var shaded := Vector4(c.r, c.g, c.b, c.a).dot(channel) > sqrt((ray.to.y + 2.0) / 34.0)
				all += 1
				dark += int(blocked)
				fit += int(shaded == blocked)
		between(float(dark) / all, 0.1, 0.9, "%s has sun and shade" % look)
		check(fit > all * 0.85, "%s: the shade is where the sun is blocked (%d of %d)" % [look, fit, all])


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
	check(not SpeedTest.shows_city(picture), "an empty screen is no picture")
	for y in 180:
		picture.fill_rect(Rect2i(0, y, 320, 1), Color.SKY_BLUE.darkened(y / 250.0))
	check(not SpeedTest.shows_city(picture), "nor is a bare sky")
	for x in range(0, 320, 40):
		picture.fill_rect(Rect2i(x, 20, 20, 100), Color.SANDY_BROWN)
	check(SpeedTest.shows_city(picture), "houses are")
	check(Settings.LINES[SpeedTest.level_for(720)] == 720 and Settings.LINES[SpeedTest.level_for(480)] == 510, "the first resolution fits the result")


## Whether someone standing there is inside something solid.
func _solid(at: Vector3) -> bool:
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = CapsuleShape3D.new()
	q.shape.radius = 0.25
	q.shape.height = 1.2
	q.collision_mask = 1 | 32 | 64
	q.transform.origin = at + Vector3.UP
	return not world.get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()


func test_people_do_not_walk_into_things() -> void:
	Progress.reset()
	await _open()
	var crowd: Crowd = world.find_child("Crowd", true, false)
	for i in crowd.walks.size():
		var route := Curve3D.new()
		for p: Array in crowd.walks[i] + [crowd.walks[i][0]]:
			route.add_point(Vector3(p[0], 0.1, p[1]))
		var hits := 0
		for k in int(route.get_baked_length() * 2.0):
			hits += int(_solid(world._ground(route.sample_baked(k * 0.5))))
		check(hits == 0, "route %d runs clear of everything solid (%d hits)" % [i, hits])
	# standing in the middle of a route: everybody finds a way round
	_put(world._ground(Vector3(-40, 0, -12)))
	var bumps := 0
	var passed := {}
	for i in 60 * 40:
		await get_tree().physics_frame
		for b in crowd._bodies:
			if not b.visible or not b._person.has("curve"):
				continue
			var gap := b.global_position.distance_to(world.player.global_position)
			if gap < 2.0:
				passed[b] = true
			bumps += int(gap < 0.55 or i % 10 == 0 and _solid(b.global_position))
			for o in crowd._bodies:
				bumps += int(o != b and o.visible and o.global_position.distance_to(b.global_position) < 0.55)
	check(passed.size() > 0, "%d people came past" % passed.size())
	check(bumps == 0, "nobody bumped into the player, each other or a wall (%d)" % bumps)


func test_the_pier_leads_to_the_lighthouse() -> void:
	Progress.reset()
	await _open()
	check(await _walk(Vector3(30.5, 0.15, 94), Vector3(30.5, 0.1, 110)), "nothing stands in the way on the pier")
	_put(Vector3(10, -1.8, 92))
	world.player.wish = Vector3.BACK
	await seconds(6.0)
	check(world.player.global_position.z < 99.5, "the sea still ends the beach")


func test_courts_lie_on_free_ground() -> void:
	await _open()
	var space := world.get_world_3d().direct_space_state
	for c in ChallengeLibrary.all():
		if not c.stages.any(func(s: Dictionary) -> bool: return s.do == "duel"):
			continue
		var place := Transform3D(Basis(Vector3.UP, deg_to_rad(c.yaw)), c.at)
		var q := PhysicsShapeQueryParameters3D.new()
		q.shape = BoxShape3D.new()
		q.shape.size = Vector3(Court.SIZE.x + 0.2, 1.7, Court.SIZE.y + 0.2)
		q.transform = place.translated_local(Vector3.UP * 1.0)
		q.collision_mask = 1 | 32 | 64
		var inside := space.intersect_shape(q).map(func(h: Dictionary) -> String: return h.collider.name)
		check(inside.is_empty(), "%s: nothing stands on the court %s" % [c.title, inside])
		var low := INF
		var high := -INF
		for x in range(-4, 5):
			for z in range(-7, 8):
				var at := place * Vector3(x, 0, z)
				var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3.UP, at + Vector3.DOWN, 1))
				low = minf(low, hit.position.y if hit else -INF)
				high = maxf(high, hit.position.y if hit else INF)
		check(high - low < 0.05, "%s: the court is level (%.2f m)" % [c.title, high - low])
