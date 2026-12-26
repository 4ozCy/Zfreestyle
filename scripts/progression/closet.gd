class_name Closet
extends RefCounted
## Everything the player can wear, kick or celebrate with. An item is owned from the start, bought with coins, or won in a challenge.

## slot -> title on screen; "ball" is the football's design.
const SLOTS := {"hair": "Hair", "top": "Top", "bottom": "Legs", "socks": "Socks", "boots": "Boots", "accessory": "Extras", "celebration": "Cheer", "ball": "Ball"}
## slot -> colour keys of the look the player may choose freely
const COLORS := {
	"hair": ["hair_color"], "top": ["top_color", "top_trim"], "bottom": ["bottom_color", "bottom_trim"],
	"socks": ["sock_color"], "boots": ["boot_color"], "accessory": ["accessory_color"], "celebration": [], "ball": [],
}
const COLOR_NAMES := {
	"skin": "Skin", "hair_color": "Colour", "top_color": "Colour", "top_trim": "Trim", "bottom_color": "Colour", "bottom_trim": "Trim",
	"sock_color": "Colour", "boot_color": "Colour", "accessory_color": "Colour",
}
const CLOTH: Array[Color] = [Color("eef0ee"), Color("c9ced2"), Color("8b939c"), Color("3a414b"), Color("1f2a38"), Color("2f5d73"), Color("4c84a8"),
	Color("4f8f8b"), Color("6f8f6b"), Color("e3bb68"), Color("f0b65a"), Color("e2572b"), Color("c4503c"), Color("8f3a44"), Color("d98aa0"), Color("7d6f9e")]
const ITEMS: Array[Dictionary] = [
	{"slot": "hair", "id": "Crop", "title": "Crop"}, {"slot": "hair", "id": "Buzz", "title": "Buzz cut"},
	{"slot": "hair", "id": "Bun", "title": "Bun"}, {"slot": "hair", "id": "Ponytail", "title": "Ponytail"},
	{"slot": "hair", "id": "Slick", "title": "Slicked back", "price": 60}, {"slot": "hair", "id": "Swept", "title": "Swept", "price": 60},
	{"slot": "hair", "id": "Curls", "title": "Curls", "price": 80},
	{"slot": "hair", "id": "Afro", "title": "Afro", "price": 80}, {"slot": "hair", "id": "Braids", "title": "Braids", "price": 120},
	{"slot": "top", "id": "Jersey", "title": "Jersey"}, {"slot": "top", "id": "Striped", "title": "Striped", "price": 80},
	{"slot": "top", "id": "Vest", "title": "Vest", "price": 100},
	{"slot": "top", "id": "Hoodie", "title": "Hoodie", "challenge": "keep_up_30"},
	{"slot": "bottom", "id": "Shorts", "title": "Shorts"}, {"slot": "bottom", "id": "Joggers", "title": "Joggers", "price": 120},
	{"slot": "socks", "id": "Crew", "title": "Crew"}, {"slot": "socks", "id": "Long", "title": "Long", "price": 50},
	{"slot": "boots", "id": "Low", "title": "Low cut"}, {"slot": "boots", "id": "High", "title": "High top", "price": 180},
	{"slot": "accessory", "id": "None", "title": "Nothing"}, {"slot": "accessory", "id": "Headband", "title": "Headband", "price": 60},
	{"slot": "accessory", "id": "Wristbands", "title": "Wristbands", "price": 60}, {"slot": "accessory", "id": "Cap", "title": "Cap", "challenge": "skate_line"},
	{"slot": "accessory", "id": "Shades", "title": "Shades", "challenge": "boardwalk_dash"}, {"slot": "accessory", "id": "Chain", "title": "Chain", "challenge": "street_exam"},
	{"slot": "celebration", "id": "cheer", "title": "Jump for joy"}, {"slot": "celebration", "id": "toprock", "title": "Toprock", "price": 150},
	{"slot": "celebration", "id": "cossack", "title": "Kick dance", "challenge": "sunny"}, {"slot": "celebration", "id": "backflip", "title": "Backflip", "challenge": "nico"},
	{"slot": "ball", "id": "classic", "title": "Classic", "design": 0, "colors": [Color("f0f0e8"), Color("171a1f"), Color("e3572b")]},
	{"slot": "ball", "id": "coral", "title": "Coral", "price": 90, "design": 1, "colors": [Color("f3efe6"), Color("22334a"), Color("e0694a")]},
	{"slot": "ball", "id": "tide", "title": "Tide", "price": 140, "design": 2, "colors": [Color("eef4f4"), Color("2f5d73"), Color("5fb0b0")]},
	{"slot": "ball", "id": "plaza", "title": "Clay", "price": 140, "design": 3, "colors": [Color("e8dcc4"), Color("b4664e"), Color("3f8583")]},
	{"slot": "ball", "id": "midnight", "title": "Midnight", "challenge": "rooftop_headline", "design": 1, "colors": [Color("2a3344"), Color("f0c14f"), Color("3d4a63")]},
	# those of the rivals, who play with them until they are beaten
	{"slot": "ball", "id": "milo", "title": "Milo's ball", "challenge": "milo", "design": 3, "colors": [Color("f0b65a"), Color("2f5d73"), Color("eef0ee")]},
	{"slot": "ball", "id": "tess", "title": "Tess's ball", "challenge": "tess", "design": 0, "colors": [Color("eef0ee"), Color("6f8f6b"), Color("1f2a38")]},
	{"slot": "ball", "id": "sunny", "title": "Sunny's ball", "challenge": "sunny", "design": 2, "colors": [Color("f0b65a"), Color("e2572b"), Color("fff0c0")]},
	{"slot": "ball", "id": "rook", "title": "Rook's ball", "challenge": "rook", "design": 1, "colors": [Color("3a414b"), Color("e2572b"), Color("1f2a38")]},
	{"slot": "ball", "id": "kojo", "title": "Kojo's ball", "challenge": "kojo", "design": 3, "colors": [Color("4f8f8b"), Color("e3bb68"), Color("1f2a38")]},
	{"slot": "ball", "id": "dex", "title": "Dex's ball", "challenge": "dex", "design": 2, "colors": [Color("7d6f9e"), Color("eef0ee"), Color("2f6d8a")]},
	{"slot": "ball", "id": "ines", "title": "Inés's ball", "challenge": "ines", "design": 1, "colors": [Color("d98aa0"), Color("3a414b"), Color("eef0ee")]},
	{"slot": "ball", "id": "nico", "title": "Nico's ball", "challenge": "nico", "design": 0, "colors": [Color("8f3a44"), Color("1f2a38"), Color("e4cf9a")]},
	{"slot": "ball", "id": "vega", "title": "Vega's ball", "challenge": "vega", "design": 2, "colors": [Color("14181f"), Color("f0c14f"), Color("8d9299")]},
	{"slot": "ball", "id": "cup", "title": "Champion", "titles": 1, "design": 1, "colors": [Color("f6f3ea"), Color("14181f"), Color("f0c14f")]},
	{"slot": "ball", "id": "gold", "title": "Golden", "goals": 100, "design": 3, "colors": [Color("f2c04a"), Color("8a5a1c"), Color("fff0c0")]},
]


static func key(item: Dictionary) -> String:
	return "%s/%s" % [item.slot, item.id]


static func find(slot: String, id: String) -> Dictionary:
	for i in ITEMS:
		if i.slot == slot and i.id == id:
			return i
	return {}


static func in_slot(slot: String) -> Array[Dictionary]:
	return ITEMS.filter(func(i: Dictionary) -> bool: return i.slot == slot)


## Paints a football (its Mesh child) in the design of an item.
static func dress_ball(ball: Node3D, id: String) -> void:
	var item := find("ball", id)
	if item.is_empty():
		item = find("ball", "classic")
	var mat: ShaderMaterial = ball.get_node("Mesh").material_override
	mat.set_shader_parameter("design", item.design)
	for i in 3:
		mat.set_shader_parameter(["base_color", "panel_color", "accent_color"][i], item.colors[i])
