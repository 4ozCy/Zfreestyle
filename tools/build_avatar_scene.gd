extends SceneTree
## Generates scenes/player/avatar.tscn (model + AnimationTree + BodyRig).
## Run: godot --headless -s tools/build_avatar_scene.gd


func clip(n: StringName) -> AnimationNodeAnimation:
	var a := AnimationNodeAnimation.new()
	a.animation = n
	return a


func _init() -> void:
	var root := Node3D.new()
	root.name = "Avatar"
	root.set_script(load("res://scripts/player/avatar.gd"))
	var model: Node3D = load("res://assets/characters/freestyler.glb").instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
	model.name = "Freestyler"
	root.add_child(model)
	model.owner = root
	root.set_editable_instance(model, true)
	var sk: Skeleton3D = model.find_children("*", "Skeleton3D", true, false)[0]
	var rig := SkeletonModifier3D.new()
	rig.name = "BodyRig"
	rig.set_script(load("res://scripts/player/body_rig.gd"))
	sk.add_child(rig)
	rig.owner = root

	var move := AnimationNodeBlendSpace1D.new()
	move.min_space = 1.0
	move.max_space = 5.0
	move.snap = 0.01
	move.sync_mode = AnimationNodeBlendSpace1D.SYNC_MODE_CYCLIC_CONSTANT
	move.cyclic_length = 1.0
	for p in [[&"walk", 1.23], [&"jog", 3.06], [&"run", 4.02], [&"sprint", 4.9]]:
		move.add_blend_point(clip(p[0]), p[1], -1, p[0])
	var strafe := AnimationNodeBlendSpace2D.new()
	strafe.sync_mode = AnimationNodeBlendSpace2D.SYNC_MODE_CYCLIC_CONSTANT
	strafe.cyclic_length = 1.0
	for p in [[&"walk", Vector2(0, 1)], [&"back", Vector2(0, -1)], [&"side_left", Vector2(1, 0)], [&"side_right", Vector2(-1, 0)]]:
		strafe.add_blend_point(clip(p[0]), p[1], -1, p[0])
	var state := AnimationNodeTransition.new()
	state.input_count = 2
	state.set_input_name(0, "ground")
	state.set_input_name(1, "air")
	state.xfade_time = 0.12
	var land := AnimationNodeOneShot.new()
	land.fadein_time = 0.06
	land.fadeout_time = 0.25
	var gesture := AnimationNodeOneShot.new()
	gesture.fadein_time = 0.3
	gesture.fadeout_time = 0.35

	var bt := AnimationNodeBlendTree.new()
	bt.add_node(&"idle", clip(&"idle"), Vector2(-700, 0))
	bt.add_node(&"move", move, Vector2(-900, 150))
	bt.add_node(&"strafe", strafe, Vector2(-900, 300))
	bt.add_node(&"style", AnimationNodeBlend2.new(), Vector2(-700, 200))
	bt.add_node(&"cadence", AnimationNodeTimeScale.new(), Vector2(-520, 200))
	bt.add_node(&"moving", AnimationNodeBlend2.new(), Vector2(-340, 60))
	bt.add_node(&"air", clip(&"jump"), Vector2(-340, 260))
	bt.add_node(&"state", state, Vector2(-140, 80))
	bt.add_node(&"land_clip", clip(&"land"), Vector2(-140, 300))
	bt.add_node(&"land", land, Vector2(60, 100))
	bt.add_node(&"gesture_clip", clip(&"stretch"), Vector2(60, 300))
	bt.add_node(&"gesture", gesture, Vector2(260, 120))
	for c in [[&"style", 0, &"move"], [&"style", 1, &"strafe"], [&"cadence", 0, &"style"], [&"moving", 0, &"idle"], [&"moving", 1, &"cadence"],
			[&"state", 0, &"moving"], [&"state", 1, &"air"], [&"land", 0, &"state"], [&"land", 1, &"land_clip"],
			[&"gesture", 0, &"land"], [&"gesture", 1, &"gesture_clip"], [&"output", 0, &"gesture"]]:
		bt.connect_node(c[0], c[1], c[2])
	bt.resource_local_to_scene = true
	var tree := AnimationTree.new()
	tree.name = "AnimationTree"
	tree.tree_root = bt
	root.add_child(tree)
	tree.owner = root
	tree.anim_player = NodePath("../Freestyler/AnimationPlayer")
	tree.root_node = NodePath("../Freestyler")

	var ps := PackedScene.new()
	ps.pack(root)
	print("saved avatar: ", ResourceSaver.save(ps, "res://scenes/player/avatar.tscn"))
	quit()
