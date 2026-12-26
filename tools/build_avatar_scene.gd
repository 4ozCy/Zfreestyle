extends SceneTree
## Generates scenes/player/avatar.tscn (model + BodyRig).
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
	sk.add_child(rig)
	rig.owner = root

	var ps := PackedScene.new()
	ps.pack(root)
	print("saved avatar: ", ResourceSaver.save(ps, "res://scenes/player/avatar.tscn"))
	quit()
