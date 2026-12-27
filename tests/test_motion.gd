extends "res://tests/test_case.gd"
## The procedural body, frame by frame: no joint flips over and standing feet stand.

const LIMIT := 65.0  ## degrees a leg bone may turn between two frames at 60 fps; a flipping knee makes 70 to 180

var _worst := {}


## Watches the legs after the rig is done with them; outside that signal a skeleton shows the plain clip.
func _watch(p: Freestyler, name: String) -> void:
	var sk := p.avatar.rig.get_skeleton()
	var before := {}
	_worst[name] = 0.0
	p.avatar.rig.modification_processed.connect(func() -> void:
		for bone: String in ["LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg"]:
			var q := sk.get_bone_pose_rotation(sk.find_bone(bone))
			if before.has(bone):
				_worst[name] = maxf(_worst[name], rad_to_deg(q.angle_to(before[bone])))
			before[bone] = q)


func test_no_joint_flips_in_tricks() -> void:
	floor_box()
	for k in Tricks.all.size():
		var trick := Tricks.all[k]
		var p := new_player(Vector3((k % 7) * 10 - 30, 0, k / 7 * 10 - 30), k + 1)
		var routine: Array[StringName] = [trick.id]
		if not trick.follows.is_empty():
			routine.push_front(trick.follows[0])
		bot(p, routine)
		_watch(p, trick.title)
	await seconds(6)
	for name: String in _worst:
		check(_worst[name] < LIMIT, "%s: a leg turns %d degrees in one frame" % [name, _worst[name]])


func test_knees_stay_below_the_chest() -> void:
	floor_box()
	var p := new_player()
	bot(p, [&"around_the_world"])
	var rig := p.avatar.rig
	var sk := rig.get_skeleton()
	var highest: Array[float] = [-1.0]
	rig.modification_processed.connect(func() -> void:
		var hips := sk.get_bone_global_pose(sk.find_bone("Hips"))
		var up := hips.basis * sk.get_bone_global_rest(sk.find_bone("Hips")).basis.inverse() * Vector3.UP
		for side: String in ["Left", "Right"]:
			var thigh := sk.get_bone_global_pose(sk.find_bone(side + "LowerLeg")).origin - sk.get_bone_global_pose(sk.find_bone(side + "UpperLeg")).origin
			highest[0] = maxf(highest[0], thigh.dot(up)))
	await seconds(5)
	check(highest[0] > 0.0 and highest[0] < BodyRig.KNEE_TOP + 0.10, "a knee gets %.2f m above the hip" % highest[0])


func test_people_blink_and_breathe() -> void:
	floor_box()
	var p := new_player()
	var sk := p.avatar.rig.get_skeleton()
	var lids := sk.find_bone("Lids")
	var chest := sk.find_bone("UpperChest")
	var seen: Array[float] = [0.0, INF, -INF]
	p.avatar.life.modification_processed.connect(func() -> void:
		seen[0] = maxf(seen[0], sk.get_bone_pose_rotation(lids).angle_to(sk.get_bone_rest(lids).basis.get_rotation_quaternion()))
		seen[1] = minf(seen[1], sk.get_bone_pose_scale(chest).z + sk.get_bone_pose_rotation(chest).x)
		seen[2] = maxf(seen[2], sk.get_bone_pose_scale(chest).z + sk.get_bone_pose_rotation(chest).x))
	await seconds(9)
	check(seen[0] > 0.4, "the eyes close, by %.2f" % seen[0])
	check(seen[2] - seen[1] > 0.002, "the chest moves, by %.4f" % (seen[2] - seen[1]))


func test_gestures_place_the_arms() -> void:
	floor_box()
	var p := new_player()
	var sk := p.avatar.rig.get_skeleton()
	var at: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]  ## the hand, and the most it was over the head
	p.avatar.rig.modification_processed.connect(func() -> void:
		at[0] = sk.get_bone_global_pose(sk.find_bone("LeftHand")).origin
		at[1] = Vector3(at[1].x, maxf(at[1].y, at[0].y - sk.get_bone_global_pose(sk.find_bone("Head")).origin.y), 0))
	p.avatar.gesture(&"hands_hips")
	await seconds(1.5)
	between(at[0].y, 0.90, 1.12, "height of a hand on the hip")
	between(at[0].x, 0.12, 0.34, "and it is at the side")
	at[1] = Vector3.DOWN * 9.0
	p.avatar.gesture(&"cheer")
	await seconds(2.0)
	check(at[1].y > 0.2, "a cheer goes %.2f m over the head" % at[1].y)
	p.avatar.stop_gesture()
	await seconds(1.0)
	check(p.avatar.rig.gesture.arms == 0.0 and at[0].y < 1.0, "and the arms come down again")


func test_celebrations_end_on_their_feet() -> void:
	floor_box()
	for item in Closet.in_slot("celebration"):
		var p := new_player()
		var at := p.global_position
		var high: Array[float] = [0.0]
		p.avatar.posed.connect(func() -> void: high[0] = maxf(high[0], p.avatar.motion.hips.y))
		p.avatar.wear({"celebration": StringName(item.id)})
		p.avatar.celebrate()
		await seconds(3.0)
		p.avatar.stop_gesture()
		await seconds(0.8)
		check(not p.avatar.gesturing() and p.is_on_floor(), "%s ends" % item.id)
		between(p.avatar.motion.hips.y, 0.85, 1.1, "%s: height of the hips afterwards" % item.id)
		check(p.global_position.distance_to(at) < 4.0, "%s stays in the picture (%.1f m)" % [item.id, p.global_position.distance_to(at)])
		if item.id == "backflip":
			check(high[0] > 1.2, "and a backflip leaves the floor (%.2f)" % high[0])
		p.queue_free()
		await seconds(0.1)


func test_no_joint_flips_on_the_move() -> void:
	floor_box()
	var p := new_player()
	_watch(p, "dribbling")
	for way: Array in [[Vector3.BACK, false], [Vector3.RIGHT, false], [Vector3(-0.7, 0, -0.7), false], [Vector3.BACK, true], [Vector3.ZERO, false], [Vector3.FORWARD, true]]:
		p.wish = way[0]
		p.sprinting = way[1]
		await seconds(1.1)
	p.jump()
	await seconds(1.2)
	check(_worst.dribbling > 5.0 and _worst.dribbling < LIMIT, "a leg turns %d degrees in one frame" % _worst.dribbling)


func test_standing_feet_stand() -> void:
	floor_box()
	var p := new_player()
	p.ball.place(Vector3(50, 0.2, 50))
	p.wish = Vector3.BACK
	await seconds(1.0)
	p.wish = Vector3.ZERO
	await seconds(2.2)  # the last small steps are part of stopping
	var feet := p.avatar.rig.foot_world.duplicate()
	await seconds(1.0)
	for i in 2:
		check(feet[i].distance_to(p.avatar.rig.foot_world[i]) < 0.005, "foot %d slides %.3f m while standing" % [i, feet[i].distance_to(p.avatar.rig.foot_world[i])])
		near(p.avatar.rig.foot_world[i].y, BodyRig.ANKLE, 0.02, "foot %d is on the floor" % i)
	p.avatar.rig._process_modification_with_delta(0.0)  # two pictures of one instant, phones do that
	check(p.avatar.rig.foot_world[0].is_finite() and p.avatar.rig.pose.pelvis.is_finite(), "no time between two pictures breaks nothing")


func test_feet_do_not_skate() -> void:
	floor_box()
	var p := new_player()
	p.ball.place(Vector3(50, 0.2, 50))
	var rig := p.avatar.rig
	var before: Array = [null, null]
	var slid := [0.0, 0]
	rig.modification_processed.connect(func() -> void:
		var root := rig.get_skeleton().get_global_transform_interpolated()
		for i in 2:
			var here: Variant = root * (rig.foot_out[i] * (BodyRig.PATCH[&"sole"] as Vector3)) if rig._lock[i] != Vector3.INF else null
			if here != null and before[i] != null:
				slid[0] += (here - before[i] as Vector3).slide(Vector3.UP).length()
				slid[1] += 1
			before[i] = here)
	for way: Array in [[Vector3.BACK, false], [Vector3.RIGHT, true], [Vector3.FORWARD, true], [Vector3.ZERO, false], [Vector3(-0.7, 0, 0.7), false], [Vector3.LEFT, false]]:
		p.wish = way[0]
		p.sprinting = way[1]
		await seconds(1.2)
	var speed: float = slid[0] / maxi(slid[1], 1) * 60.0
	check(slid[1] > 150 and speed < 0.25, "a standing foot moves %.2f m/s on average (%d pictures)" % [speed, slid[1]])


func test_the_library_finds_what_was_asked() -> void:
	var lib := MotionPlayer.LIBRARY
	var worst := 0.0
	for moment in range(40, lib.count, 611):
		if lib.left[moment] < 8 or lib.use[moment] & 1 == 0:
			continue
		var ask := lib.moments.slice(moment * lib.width, (moment + 1) * lib.width)
		var found := lib.search(ask, 1, INF)
		worst = maxf(worst, lib.distance(found, ask))
	check(worst < 0.001, "a recorded moment finds itself, not %.3f away" % worst)


func test_nobody_leaves_with_a_search_still_running() -> void:  # that crashed Godot on the way out
	floor_box()
	var p := new_player()
	var motion := p.avatar.motion
	for i in 60:
		await get_tree().process_frame
		if motion._task >= 0:
			break
	check(motion._task >= 0, "a search is on its way")
	p.free()
	check(motion._task == -1, "it is over when the body goes")


## The body has weight: the hips do not jump about, no ankle folds over and no hand goes through a leg.
func test_the_body_minds_itself() -> void:
	floor_box()
	var skills: Array[StringName] = [&"stepover", &"la_croqueta", &"scissors", &"around_the_world", &"side_volley", &"cruyff_turn"]
	var seen := {}
	for k in skills.size():
		var p := new_player(Vector3(k * 10 - 25, 0, 0), k + 1)
		bot(p, [skills[k]])
		var rig := p.avatar.rig
		var sk := rig.get_skeleton()
		var last: Array[Vector3] = []
		var s := {"pushes": [], "bent": 0, "through": 0, "frames": 0}
		seen[skills[k]] = s
		rig.modification_processed.connect(func() -> void:
			var root := sk.get_global_transform_interpolated()
			last.append(root * sk.get_bone_global_pose(sk.find_bone("Hips")).origin)
			if last.size() > 3:
				last.pop_front()
			if last.size() == 3:
				s.pushes.append((last[2] - last[1] * 2.0 + last[0]).slide(Vector3.UP).length() * 3600.0)
			s.frames += 1
			for i in 2:
				var side: String = ["Left", "Right"][i]
				var knee := sk.get_bone_global_pose(sk.find_bone(side + "LowerLeg")).origin
				var hip := sk.get_bone_global_pose(sk.find_bone(side + "UpperLeg")).origin
				var bone := sk.find_bone(side + "Foot")
				var foot := sk.get_bone_global_pose(bone)
				foot.basis = foot.basis.orthonormalized() * sk.get_bone_global_rest(bone).basis.orthonormalized().inverse()
				var shin := foot.basis.inverse() * (knee - foot.origin).normalized()
				s.bent += int(absf(shin.x) > BodyRig.ROLL + 0.2 or shin.z > BodyRig.TOE_UP + 0.2 or shin.z < -BodyRig.TOE_DOWN - 0.12)
				for hand: String in ["LeftHand", "RightHand"]:
					var palm := sk.get_bone_global_pose(sk.find_bone(hand)).origin
					s.through += int(Geometry3D.get_closest_point_to_segment(palm, hip, knee).distance_to(palm) < 0.07))
	await seconds(8)
	for id: StringName in seen:
		var s: Dictionary = seen[id]
		s.pushes.sort()
		var push: float = s.pushes[int(s.pushes.size() * 0.95)]
		check(push < 50.0, "%s: something pulls the hips with %.0f m/s²" % [id, push])
		check(s.bent < s.frames * 0.05, "%s: an ankle is over its limit in %d of %d pictures" % [id, s.bent, s.frames])
		check(s.through < s.frames * 0.02, "%s: a hand is in a leg in %d of %d pictures" % [id, s.through, s.frames])
