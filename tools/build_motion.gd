extends SceneTree
## Packs what tools/motion_library.py wrote into assets/characters/motion.res.
## Run: godot --headless -s tools/build_motion.gd -- /tmp/motion.bin


func _init() -> void:
	var f := FileAccess.open(OS.get_cmdline_user_args()[0], FileAccess.READ)
	var head: Dictionary = JSON.parse_string(f.get_buffer(f.get_32()).get_string_from_utf8())
	var n := int(head.frames)
	var floats := func(k: int) -> PackedFloat32Array: return f.get_buffer(k * 4).to_float32_array()
	var m: Resource = load("res://scripts/player/motion_library.gd").new()
	m.count = n
	m.width = int(head.width)
	m.horizon = PackedFloat32Array(head.horizon)
	m.bones = PackedStringArray(head.bones)
	m.flip = PackedInt32Array(head.flip)
	for clip: String in head.clips:
		m.clips[StringName(clip)] = PackedInt32Array(head.clips[clip])
	m.turns = f.get_buffer(n * m.bones.size() * 16).to_vector4_array()
	m.hips = f.get_buffer(n * 12).to_vector3_array()
	m.speeds = f.get_buffer(n * 12).to_vector3_array()
	m.phases = floats.call(n)
	m.rates = floats.call(n)
	m.scale = floats.call(m.width)
	m.moments = floats.call(2 * n * m.width)
	m.left = f.get_buffer(n * 4).to_int32_array()
	m.contacts = f.get_buffer(n)
	m.use = f.get_buffer(n)
	for block in ceili(2.0 * n / m.BLOCK):
		for k in m.width:
			var lo := INF
			var hi := -INF
			for i in range(block * m.BLOCK, mini((block + 1) * m.BLOCK, 2 * n)):
				if m.use[i % n]:
					lo = minf(lo, m.moments[i * m.width + k])
					hi = maxf(hi, m.moments[i * m.width + k])
			m.low.append(lo if lo < INF else 1e6)  # nothing to find here
			m.high.append(hi if lo < INF else 1e6)
	print("motion.res ", error_string(ResourceSaver.save(m, "res://assets/characters/motion.res", ResourceSaver.FLAG_COMPRESS)))
	quit()
