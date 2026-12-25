extends SceneTree
## Writes assets/materials/*.tres and assets/materials/surfaces/*.tres. Run: godot --headless -s tools/build_materials.gd

func _initialize() -> void:
	var noise: Texture2D = load("res://assets/materials/noise.png")
	var made := {
		"world": {"noise": noise}, "facade": {}, "glow": {}, "net": {}, "water": {"noise": noise},
		"art": {"atlas": load("res://assets/environment/art.jpg")}, "foliage": {"sway": 1.0}, "cloth": {"sway": 0.0, "through": 0.35},
	}
	for id: String in made:
		var m := ShaderMaterial.new()
		m.shader = load("res://assets/materials/%s.gdshader" % ("foliage" if id == "cloth" else id))
		for p: String in made[id]:
			m.set_shader_parameter(p, made[id][p])
		save(m, "res://assets/materials/%s.tres" % id)
	var glass := StandardMaterial3D.new()
	glass.vertex_color_use_as_albedo = true
	glass.roughness = 0.08
	glass.metallic = 0.35
	glass.metallic_specular = 0.7
	save(glass, "res://assets/materials/glass.tres")
	# step, rolling resistance, friction, bounce lost (negative = absorbed), dust
	var surfaces := {
		"concrete": [Surface.Step.CONCRETE, 0.9, 0.8, 0.0, Color(0.76, 0.73, 0.68, 0.45)],
		"court": [Surface.Step.CONCRETE, 0.7, 0.9, 0.03, Color(0.7, 0.72, 0.75, 0.3)],
		"wood": [Surface.Step.WOOD, 0.75, 0.6, -0.04, Color(0.7, 0.6, 0.5, 0.35)],
		"metal": [Surface.Step.METAL, 0.7, 0.45, -0.08, Color(0.7, 0.7, 0.7, 0.25)],
		"grass": [Surface.Step.GRASS, 2.3, 0.9, -0.2, Color(0.5, 0.58, 0.35, 0.4)],
		"sand": [Surface.Step.SAND, 6.0, 1.0, -0.5, Color(0.93, 0.83, 0.62, 0.75)],
		"net": [Surface.Step.GRASS, 2.0, 0.5, -0.62, Color(1, 1, 1, 0.0)],
	}
	for id: String in surfaces:
		var d: Array = surfaces[id]
		var s := Surface.new()
		s.step = d[0]
		s.roll_drag = d[1]
		s.friction = d[2]
		s.bounce = absf(d[3])
		s.absorbent = d[3] < 0.0
		s.dust = d[4]
		save(s, "res://assets/materials/surfaces/%s.tres" % id)
	quit()


func save(r: Resource, path: String) -> void:
	if ResourceSaver.save(r, path) != OK:
		printerr("could not write ", path)
