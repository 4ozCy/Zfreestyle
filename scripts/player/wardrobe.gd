class_name Wardrobe
extends RefCounted
## Dresses a freestyler.glb instance: one mesh of the chosen garments, coloured by named material slots.

const HAIR: Array[StringName] = [&"Buzz", &"Crop", &"Curls", &"Afro", &"Braids", &"Bun"]
const TOPS: Array[StringName] = [&"Jersey", &"Vest", &"Hoodie"]
const BOTTOMS: Array[StringName] = [&"Shorts", &"Joggers"]
const SOCKS: Array[StringName] = [&"Crew", &"Long"]
const BOOTS: Array[StringName] = [&"Low", &"High"]
const ACCESSORIES: Array[StringName] = [&"None", &"Headband", &"Cap", &"Shades", &"Wristbands", &"Chain"]

const SKIN_TONES: Array[Color] = [Color("f0c6a0"), Color("d9a074"), Color("b9805a"), Color("94603f"), Color("6d432c"), Color("4a2d20")]
const HAIR_COLORS: Array[Color] = [Color("1d1613"), Color("3b2517"), Color("6b4226"), Color("b9863f"), Color("e4cf9a"), Color("8e2f22"), Color("8d9299"), Color("2f6d8a")]

const DEFAULT_LOOK := {
	"skin": Color("b9805a"), "hair": &"Crop", "hair_color": Color("1d1613"),
	"top": &"Jersey", "top_color": Color("eef0ee"), "top_trim": Color("1f2a38"),
	"bottom": &"Shorts", "bottom_color": Color("1f2a38"), "bottom_trim": Color("eef0ee"),
	"socks": &"Crew", "sock_color": Color("f1f1ee"), "boots": &"Low", "boot_color": Color("e2572b"),
	"accessory": &"None", "accessory_color": Color("1a1c20"),
}
## Material slot in the model -> key in the look.
const SLOTS := {
	&"Skin": "skin", &"Hair": "hair_color", &"Top": "top_color", &"TopTrim": "top_trim", &"Bottom": "bottom_color",
	&"BottomTrim": "bottom_trim", &"Sock": "sock_color", &"SockTrim": "boot_color", &"Boot": "boot_color", &"Accessory": "accessory_color",
}


## Order of the colours in people.gdshader; the parts of the merged mesh carry their number in the vertex colour.
const PALETTE: Array[StringName] = [&"Skin", &"Hair", &"Top", &"TopTrim", &"Bottom", &"BottomTrim", &"Sock", &"SockTrim", &"Boot", &"BootTrim", &"Sole", &"Accessory", &"Metal", &"Eye", &"Iris", &"Lip"]
const SHAPES := 12  ## different sets of clothes among the people in the city

static var _parts := {}  ## name -> Mesh, everything the character model can wear
static var _paint := {}  ## material name -> Color, roughness as alpha
static var _skin: Skin
const FLAT := preload("res://assets/materials/flat_shadow.tres")  ## the shadow, drawn with the mesh once more

static var _sets := {}  ## garments -> one mesh of all of them


## One mesh per person instead of up to 18 pieces that a phone has to pose and draw one by one.
static func apply(model: Node3D, look: Dictionary) -> void:
	var l := DEFAULT_LOOK.merged(look, true)
	var skeleton: Node = model.find_children("*", "Skeleton3D")[0]
	var outfit: MeshInstance3D = skeleton.get_node_or_null("Outfit")
	if outfit == null:
		_strip(skeleton)
		outfit = MeshInstance3D.new()
		outfit.name = "Outfit"
		outfit.skin = _skin
		outfit.material_override = ShaderMaterial.new()
		outfit.material_override.shader = preload("res://assets/materials/people.gdshader")
		outfit.material_override.next_pass = FLAT
		outfit.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		skeleton.add_child(outfit)
		outfit.skeleton = ^".."
	outfit.mesh = _clothes(l)
	var colors: PackedColorArray = []
	for slot in PALETTE:
		var c: Color = _paint[slot]
		colors.append(Color(l[SLOTS[slot]], c.a) if slot in SLOTS else c)
	outfit.material_override.set_shader_parameter("palette", colors)


## Takes the loose pieces off a new model and remembers them the first time.
static func _strip(skeleton: Node) -> void:
	for piece: MeshInstance3D in skeleton.find_children("*", "MeshInstance3D", true, false):
		if not _parts.has(String(piece.name)):
			_parts[String(piece.name)] = piece.mesh
			_skin = piece.skin
			for s in piece.mesh.get_surface_count():
				var m := piece.mesh.surface_get_material(s) as StandardMaterial3D
				_paint[StringName(m.resource_name)] = Color(m.albedo_color, m.roughness)
		piece.free()


static func _clothes(l: Dictionary) -> ArrayMesh:
	var worn: Array[String] = ["Face", "Hands", "Top_" + l.top, "Bottom_" + l.bottom, "Socks_" + l.socks, "Boots_" + l.boots, "Acc_" + l.accessory]
	if l.top != &"Hoodie":
		worn.append("Arms")
	if l.bottom != &"Joggers":
		worn.append("Legs")
	var capped: bool = l.accessory == &"Cap" and l.hair in [&"Crop", &"Curls", &"Afro"]  # a cap hides big hair
	worn.append("Hair_Buzz" if capped else "Hair_" + l.hair)
	var key := " ".join(worn)
	if _sets.has(key):
		return _sets[key]
	var tool := SurfaceTool.new()
	for part in worn:
		if not _parts.has(part):  # accessory "None"
			continue
		for s in _parts[part].get_surface_count():
			var arrays: Array = _parts[part].surface_get_arrays(s)
			var slot: PackedColorArray = []
			slot.resize(arrays[Mesh.ARRAY_VERTEX].size())
			slot.fill(Color(PALETTE.find(StringName(_parts[part].surface_get_material(s).resource_name)) / 255.0, 0, 0))
			arrays[Mesh.ARRAY_COLOR] = slot
			arrays[Mesh.ARRAY_TEX_UV] = null
			arrays[Mesh.ARRAY_TANGENT] = null
			var piece := ArrayMesh.new()
			piece.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, _parts[part].surface_get_format(s) & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS)
			tool.append_from(piece, 0, Transform3D.IDENTITY)
	_sets[key] = tool.commit()
	return _sets[key]


## A believable random outfit for people in the city.
static func random_look(rng: RandomNumberGenerator) -> Dictionary:
	var cloth: Array[Color] = [Color("e7dccb"), Color("d96f4e"), Color("2f5d73"), Color("f0b65a"), Color("6f8f6b"), Color("3a3f4b"),
		Color("c9d3d6"), Color("8f4a4a"), Color("e9e6df"), Color("4c6a92")]
	var pick := func(a: Array) -> Variant: return a[rng.randi() % a.size()]
	var tailor := RandomNumberGenerator.new()  # few cuts in many colours
	tailor.seed = rng.randi() % SHAPES
	var cut := func(a: Array) -> Variant: return a[tailor.randi() % a.size()]
	return {
		"skin": pick.call(SKIN_TONES), "hair": cut.call(HAIR), "hair_color": pick.call(HAIR_COLORS.slice(0, 7)),
		"top": cut.call(TOPS), "top_color": pick.call(cloth), "top_trim": pick.call(cloth),
		"bottom": cut.call(BOTTOMS), "bottom_color": pick.call([Color("2b3340"), Color("5b5348"), Color("39465c"), Color("8c8577"), Color("1f2226")]),
		"bottom_trim": pick.call(cloth), "socks": cut.call(SOCKS), "sock_color": Color("e8e6e0"),
		"boots": cut.call(BOOTS), "boot_color": pick.call(cloth), "accessory": cut.call([&"None", &"None", &"None", &"Cap", &"Shades", &"Headband"]),
		"accessory_color": pick.call(cloth),
	}
