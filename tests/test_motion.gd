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
	await seconds(1.2)
	var feet := p.avatar.rig.foot_world.duplicate()
	await seconds(1.0)
	for i in 2:
		check(feet[i].distance_to(p.avatar.rig.foot_world[i]) < 0.005, "foot %d slides %.3f m while standing" % [i, feet[i].distance_to(p.avatar.rig.foot_world[i])])
		near(p.avatar.rig.foot_world[i].y, BodyRig.ANKLE, 0.02, "foot %d is on the floor" % i)
	p.avatar.rig._process_modification_with_delta(0.0)  # two pictures of one instant, phones do that
	check(p.avatar.rig.foot_world[0].is_finite() and p.avatar.rig.pose.pelvis.is_finite(), "no time between two pictures breaks nothing")
