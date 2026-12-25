class_name Wardrobe
extends RefCounted
## Dresses a freestyler.glb instance: toggles garment meshes and recolours named material slots.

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


static func apply(model: Node3D, look: Dictionary) -> void:
	var l := DEFAULT_LOOK.merged(look, true)
	var worn := {
		"Hair_": l.hair, "Top_": l.top, "Bottom_": l.bottom, "Socks_": l.socks, "Boots_": l.boots, "Acc_": l.accessory,
	}
	var mats := {}
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		var n := String(mesh.name)
		mesh.visible = true
		for prefix: String in worn:
			if n.begins_with(prefix):
				mesh.visible = n == prefix + String(worn[prefix])
		if n == "Arms":
			mesh.visible = l.top != &"Hoodie"
		elif n == "Legs":
			mesh.visible = l.bottom != &"Joggers"
		elif n == "Hair_Buzz" and l.accessory == &"Cap":  # a cap hides big hair
			mesh.visible = true
		elif n.begins_with("Hair_") and l.accessory == &"Cap" and l.hair in [&"Crop", &"Curls", &"Afro"]:
			mesh.visible = false
		if not mesh.visible:
			continue
		for s in mesh.mesh.get_surface_count():
			var src := mesh.mesh.surface_get_material(s) as StandardMaterial3D
			var slot := StringName(src.resource_name)
			if slot in SLOTS:
				if not slot in mats:
					mats[slot] = src.duplicate()
					mats[slot].albedo_color = l[SLOTS[slot]]
				mesh.set_surface_override_material(s, mats[slot])


## A believable random outfit for people in the city.
static func random_look(rng: RandomNumberGenerator) -> Dictionary:
	var cloth: Array[Color] = [Color("e7dccb"), Color("d96f4e"), Color("2f5d73"), Color("f0b65a"), Color("6f8f6b"), Color("3a3f4b"),
		Color("c9d3d6"), Color("8f4a4a"), Color("e9e6df"), Color("4c6a92")]
	var pick := func(a: Array) -> Variant: return a[rng.randi() % a.size()]
	return {
		"skin": pick.call(SKIN_TONES), "hair": pick.call(HAIR), "hair_color": pick.call(HAIR_COLORS.slice(0, 7)),
		"top": pick.call(TOPS), "top_color": pick.call(cloth), "top_trim": pick.call(cloth),
		"bottom": pick.call(BOTTOMS), "bottom_color": pick.call([Color("2b3340"), Color("5b5348"), Color("39465c"), Color("8c8577"), Color("1f2226")]),
		"bottom_trim": pick.call(cloth), "socks": pick.call(SOCKS), "sock_color": Color("e8e6e0"),
		"boots": pick.call(BOOTS), "boot_color": pick.call(cloth), "accessory": pick.call([&"None", &"None", &"None", &"Cap", &"Shades", &"Headband"]),
		"accessory_color": pick.call(cloth),
	}
