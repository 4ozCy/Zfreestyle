extends SceneTree
## Generates scenes/player/avatar.tscn (model, BodyRig, Life and the hair that swings).
## Run: godot --headless -s tools/build_avatar_scene.gd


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
	var life := SkeletonModifier3D.new()
	life.name = "Life"
	life.set_script(load("res://scripts/player/life.gd"))
	var hair := SpringBoneSimulator3D.new()
	hair.name = "Hair"
	hair.setting_count = 1
	hair.set_root_bone_name(0, "Tail")
	hair.set_end_bone_name(0, "Tailtip")
	hair.set_extend_end_bone(0, true)
	hair.set_end_bone_length(0, 0.16)
	hair.set_stiffness(0, 0.9)
	hair.set_drag(0, 0.35)
	hair.set_gravity(0, 0.6)
	hair.active = false
	for node: Node in [rig, life, hair]:
		sk.add_child(node)
		node.owner = root

	var ps := PackedScene.new()
	ps.pack(root)
	print("saved avatar: ", ResourceSaver.save(ps, "res://scenes/player/avatar.tscn"))
	quit()
