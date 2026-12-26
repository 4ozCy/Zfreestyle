extends SceneTree
## Looks for materials that lost a texture. The export keeps converted copies in .godot/exported and once went on using
## one from before its texture existed: every tall house was black on phones, and only there. Run it on the packed game:
## godot --headless --main-pack game.zip -s /path/to/tests/check_pack.gd

var _seen := {}
var _bad: PackedStringArray = []


func _init() -> void:
	await process_frame
	_walk("res://")
	print("%d resources looked at, %d textures missing" % [_seen.size(), _bad.size()])
	for b in _bad:
		print("MISSING ", b)
	quit(int(not _bad.is_empty() or _seen.size() < 50))


func _walk(dir: String) -> void:
	for d in DirAccess.get_directories_at(dir):
		if not d.begins_with("."):
			_walk(dir.path_join(d))
	for f in DirAccess.get_files_at(dir):
		f = f.trim_suffix(".remap").trim_suffix(".import")
		if f.get_extension() in ["tres", "tscn", "res", "scn", "glb"]:
			_look(load(dir.path_join(f)), dir.path_join(f))


func _look(what: Variant, path: String) -> void:
	if what is Array:
		for e: Variant in what:
			_look(e, path)
	if what is not Resource or _seen.has(what):
		return
	_seen[what] = true
	if what is ShaderMaterial and what.shader:
		for u: Dictionary in what.shader.get_shader_uniform_list():
			if u.type == TYPE_OBJECT and what.get_shader_parameter(u.name) == null:
				_bad.append("%s: %s of %s" % [path, u.name, what.shader.resource_path])
	elif what is Mesh:
		for i in what.get_surface_count():
			_look(what.surface_get_material(i), path)
	elif what is PackedScene:
		var state: SceneState = what.get_state()
		for n in state.get_node_count():
			for p in state.get_node_property_count(n):
				_look(state.get_node_property_value(n, p), path)
