class_name Wardrobe
extends RefCounted
## Dresses a freestyler.glb instance: one mesh of the chosen garments, coloured by numbered slots.

const FACES: Array[StringName] = [&"M1", &"M2", &"M3", &"M4", &"F1", &"F2", &"F3", &"F4"]
const HAIR: Array[StringName] = [&"Buzz", &"Crop", &"Curls", &"Afro", &"Braids", &"Bun", &"Slick", &"Swept", &"Ponytail"]
const TOPS: Array[StringName] = [&"Jersey", &"Striped", &"Vest", &"Hoodie"]
const BOTTOMS: Array[StringName] = [&"Shorts", &"Joggers"]
const SOCKS: Array[StringName] = [&"Crew", &"Long"]
const BOOTS: Array[StringName] = [&"Low", &"High"]
const ACCESSORIES: Array[StringName] = [&"None", &"Headband", &"Cap", &"Shades", &"Wristbands", &"Chain"]

const SKIN_TONES: Array[Color] = [Color("f0c6a0"), Color("d9a074"), Color("b9805a"), Color("94603f"), Color("6d432c"), Color("4a2d20")]
## The tones that go with a face, for people nobody has dressed.
const TONES := {
	&"M1": [Color("b9805a"), Color("94603f"), Color("d9a074")], &"M2": [Color("6d432c"), Color("4a2d20"), Color("94603f")],
	&"M3": [Color("d9a074"), Color("f0c6a0"), Color("b9805a")], &"M4": [Color("f0c6a0"), Color("d9a074")],
	&"F1": [Color("b9805a"), Color("94603f"), Color("d9a074")], &"F2": [Color("6d432c"), Color("4a2d20"), Color("94603f")],
	&"F3": [Color("d9a074"), Color("f0c6a0")], &"F4": [Color("f0c6a0"), Color("d9a074")],
}
const HAIR_COLORS: Array[Color] = [Color("1d1613"), Color("3b2517"), Color("6b4226"), Color("b9863f"), Color("e4cf9a"), Color("8e2f22"), Color("8d9299"), Color("2f6d8a")]

const DEFAULT_LOOK := {
	"celebration": &"cheer",
	"face": &"M1", "skin": Color("b9805a"), "hair": &"Crop", "hair_color": Color("1d1613"),
	"top": &"Jersey", "top_color": Color("eef0ee"), "top_trim": Color("1f2a38"),
	"bottom": &"Shorts", "bottom_color": Color("1f2a38"), "bottom_trim": Color("eef0ee"),
	"socks": &"Crew", "sock_color": Color("f1f1ee"), "boots": &"Low", "boot_color": Color("e2572b"),
	"accessory": &"None", "accessory_color": Color("1a1c20"), "number": 10,
}
## Colour of each slot of the model (tools/build_character.py): a key of the look or a fixed colour, and how rough it is.
const PALETTE := [["skin", 0.62], [Color.WHITE, 0.25], ["hair_color", 0.52], ["hair_color", 0.52], ["top_color", 0.92], ["top_trim", 0.88],
	["bottom_color", 0.92], ["bottom_trim", 0.88], ["sock_color", 0.95], ["boot_color", 0.95], ["boot_color", 0.42], [Color("f1f1ee"), 0.55],
	[Color("d9dcd6"), 0.7], [Color("d9dcd6"), 0.7], ["accessory_color", 0.75], [Color("d8b25c"), 0.18]]
const LAYERS: Array[Shader] = [preload("res://assets/materials/people.gdshader"), preload("res://assets/materials/hair.gdshader")]
const SHEETS := preload("res://assets/characters/people.png")
const FOLDS := preload("res://assets/characters/people_normal.png")
const FLAT := preload("res://assets/materials/flat_shadow.tres")  ## the shadow, drawn with the mesh once more
const SHAPES := 12  ## different sets of clothes among the people

static var _parts := {}  ## name -> [arrays, index lists from fine to coarse, their edge lengths, cut out]
static var _skin: Skin
static var _sets := {}  ## garments -> one mesh of all of them


## One mesh per person instead of up to 14 pieces that a phone has to pose and draw one by one.
static func apply(model: Node3D, look: Dictionary) -> void:
	var l := DEFAULT_LOOK.merged(look, true)
	var skeleton: Node = model.find_children("*", "Skeleton3D")[0]
	var outfit: MeshInstance3D = skeleton.get_node_or_null("Outfit")
	if outfit == null:
		_strip(skeleton)
		outfit = MeshInstance3D.new()
		outfit.name = "Outfit"
		outfit.skin = _skin
		outfit.lod_bias = 0.2  # nobody sees more in the hall, Stage and close-ups ask for more
		outfit.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		skeleton.add_child(outfit)
		outfit.skeleton = ^".."
	outfit.mesh = _clothes(l)
	var colors: PackedColorArray = []
	for slot: Array in PALETTE:
		var c: Color = l[slot[0]] if slot[0] is String else slot[0]
		colors.append(Color(c, slot[1]))
	for s in outfit.mesh.get_surface_count():
		var m := ShaderMaterial.new()
		m.shader = LAYERS[s]
		m.next_pass = FLAT
		m.set_shader_parameter("palette", colors)
		m.set_shader_parameter("sheets", SHEETS)
		m.set_shader_parameter("folds", FOLDS)
		m.set_shader_parameter("stripes", 1.0 if l.top == &"Striped" else 0.0)
		m.set_shader_parameter("digits", Vector2i(l.number / 10 if l.number > 9 else -1, l.number % 10) if l.number > 0 else Vector2i(-1, -1))
		outfit.set_surface_override_material(s, m)


## Turns the shadow of a person on or off.
static func shade(outfit: MeshInstance3D, on: bool) -> void:
	for s in outfit.get_surface_override_material_count():
		outfit.get_surface_override_material(s).next_pass = FLAT if on else null


## Takes the loose pieces off a new model and remembers them the first time.
static func _strip(skeleton: Node) -> void:
	for piece: MeshInstance3D in skeleton.find_children("*", "MeshInstance3D", true, false):
		if not _parts.has(String(piece.name)):
			_skin = piece.skin
			var arrays := piece.mesh.surface_get_arrays(0)
			var indices: Array[PackedInt32Array] = [arrays[Mesh.ARRAY_INDEX]]
			var edges: Array[float] = [0.0]
			var wide: bool = arrays[Mesh.ARRAY_VERTEX].size() > 0xFFFF
			for lod: Dictionary in RenderingServer.mesh_get_surface(piece.mesh.get_rid(), 0).get("lods", []):
				var data: PackedByteArray = lod.index_data
				var list: PackedInt32Array = []
				list.resize(data.size() / (4 if wide else 2))
				for i in list.size():
					list[i] = data.decode_u32(i * 4) if wide else data.decode_u16(i * 2)
				indices.append(list)
				edges.append(lod.edge_length)
			_parts[String(piece.name)] = [arrays, indices, edges, piece.name.begins_with("Hair_") or piece.name.begins_with("Brows_")]
		piece.free()


static func _clothes(l: Dictionary) -> ArrayMesh:
	var cut := "_F" if l.face.begins_with("F") else ""
	var top: StringName = &"Jersey" if l.top == &"Striped" else l.top
	var worn: Array[String] = ["Face_" + l.face, "Hands" + cut, "Top_" + top + cut, "Bottom_" + l.bottom + cut, "Socks_" + l.socks + cut,
		"Boots_" + l.boots + cut, "Acc_" + l.accessory, "Brows_" + l.face, "Hair_Buzz"]
	if l.top != &"Hoodie":
		worn.append("Arms" + cut)
	if l.top == &"Vest":
		worn.append("Shoulders" + cut)
	if l.bottom != &"Joggers":
		worn.append("Legs" + cut)
	if l.hair != &"Buzz" and not (l.accessory == &"Cap" and l.hair in [&"Crop", &"Curls", &"Afro", &"Swept", &"Slick"]):  # a cap hides big hair
		worn.append("Hair_" + l.hair)
	var key := " ".join(worn)
	if not _sets.has(key):
		_sets[key] = ArrayMesh.new()
		for hair: bool in [false, true]:
			_join(_sets[key], worn.filter(func(part: String) -> bool: return _parts.has(part) and _parts[part][3] == hair))
	return _sets[key]


## Adds the parts as one surface, coarser versions for people further away included.
static func _join(mesh: ArrayMesh, parts: Array[String]) -> void:
	var all := []
	all.resize(Mesh.ARRAY_MAX)
	var levels := 1
	for part in parts:
		levels = maxi(levels, _parts[part][1].size())
	var lists: Array[PackedInt32Array] = []
	var edges: Array[float] = []
	for level in levels:
		lists.append(PackedInt32Array())
		edges.append(0.0)
	var first := 0
	for part in parts:
		var arrays: Array = _parts[part][0]
		for kind: int in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_TANGENT, Mesh.ARRAY_COLOR, Mesh.ARRAY_TEX_UV, Mesh.ARRAY_BONES, Mesh.ARRAY_WEIGHTS]:
			if all[kind] == null:
				all[kind] = arrays[kind].duplicate()
			else:
				all[kind].append_array(arrays[kind])
		for level in levels:
			var own := mini(level, _parts[part][1].size() - 1)
			var list: PackedInt32Array = _parts[part][1][own].duplicate()
			for i in list.size():
				list[i] += first
			lists[level].append_array(list)
			edges[level] = maxf(edges[level], _parts[part][2][own])
		first += arrays[Mesh.ARRAY_VERTEX].size()
	all[Mesh.ARRAY_INDEX] = lists[0]
	var coarse := {}
	for level in range(1, levels):
		coarse[edges[level]] = lists[level]
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, all, [], coarse)


## A believable random outfit for the people at the side.
static func random_look(rng: RandomNumberGenerator) -> Dictionary:
	# none of the shirts of the rivals, or people look like their twins
	var cloth: Array[Color] = [Color("e7dccb"), Color("d9785f"), Color("2f5d73"), Color("b9b3a4"), Color("7c93a6"), Color("4a5060"),
		Color("c9d3d6"), Color("a98467"), Color("e9e6df"), Color("4c6a92")]
	var pick := func(a: Array) -> Variant: return a[rng.randi() % a.size()]
	var tailor := RandomNumberGenerator.new()  # few cuts in many colours
	tailor.seed = rng.randi() % SHAPES
	var cut := func(a: Array) -> Variant: return a[tailor.randi() % a.size()]
	var face: StringName = cut.call(FACES)
	var styles: Array = [&"Buzz", &"Crop", &"Crop", &"Curls", &"Afro", &"Slick", &"Swept", &"Braids"] if face.begins_with("M") else [&"Bun", &"Ponytail", &"Ponytail", &"Braids", &"Afro", &"Swept"]
	return {
		"face": face, "number": 0, "skin": pick.call(TONES[face]), "hair": cut.call(styles), "hair_color": pick.call(HAIR_COLORS.slice(0, 7)),
		"top": cut.call(TOPS), "top_color": pick.call(cloth), "top_trim": pick.call(cloth),
		"bottom": cut.call(BOTTOMS), "bottom_color": pick.call([Color("2b3340"), Color("5b5348"), Color("39465c"), Color("8c8577"), Color("1f2226")]),
		"bottom_trim": pick.call(cloth), "socks": cut.call(SOCKS), "sock_color": Color("e8e6e0"),
		"boots": cut.call(BOOTS), "boot_color": pick.call(cloth), "accessory": cut.call([&"None", &"None", &"None", &"Cap", &"Shades", &"Headband"]),
		"accessory_color": pick.call(cloth),
	}
