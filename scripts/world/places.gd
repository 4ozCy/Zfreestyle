class_name Places
extends RefCounted
## The map as data: districts, discoverable places, hidden golden balls, resting spots. +X east, +Z south, metres.

const ROOFTOP_TIER := 1
const HOME := Vector3(0, 0.12, 13.0)  ## first spawn, looking at the clock tower
const DISTRICTS := {
	&"downtown": {"title": "Downtown", "step": "city"}, &"cage": {"title": "The Cage", "step": "city"},
	&"skatepark": {"title": "Crater Skatepark", "step": "city"}, &"beach": {"title": "Beachfront", "step": "sea"},
	&"training": {"title": "Training Grounds", "step": "park"}, &"rooftop": {"title": "Rooftop Quarter", "step": "city"},
}
## id -> title, centre, radius, a line about what it is good for
const SPOTS := {
	"plaza": ["Solana Plaza", Vector3(0, 0, 8), 13.0, "Smooth stone and a crowd. The best place to start."],
	"alley": ["Mural Alley", Vector3(-30, 0, 7.5), 7.0, "Narrow, quiet, good echoes."],
	"globe_park": ["Globe Park", Vector3(1, 0, -56), 9.0, "Grass slows the ball down. Benches for a break."],
	"lane": ["Service Lane", Vector3(4, 0, -73), 9.0, "Flat asphalt nobody uses."],
	"cage": ["The Cage", Vector3(-78, 0, 10), 14.0, "Boards all round: the ball always comes back."],
	"garden": ["Courtyard Garden", Vector3(-84, 0, -9.7), 7.0, "Shade, grass, no traffic."],
	"skatepark": ["Crater Skatepark", Vector3(80, 0, 14), 22.0, "Banks, steps and a bowl that rolls the ball home."],
	"boardwalk": ["The Boardwalk", Vector3(0, 0, 55), 9.0, "Long wooden straight along the sea."],
	"volley": ["Volley Beach", Vector3(-14, -1.4, 74), 10.0, "Sand kills every bounce. Keep it up."],
	"sand_pitch": ["Sand Pitch", Vector3(83, -1.4, 76), 12.0, "Two goals and soft landings."],
	"wheel": ["The Big Wheel", Vector3(-84, 0, 66), 11.0, "Lights up after sunset."],
	"pier": ["Solana Pier", Vector3(30.5, 0, 88), 8.0, "Mind the railings."],
	"lighthouse": ["Lighthouse Point", Vector3(30.5, 0, 117), 9.0, "The end of the city. Worth the walk."],
	"training": ["Training Grounds", Vector3(-87, 0, -77), 21.0, "Turf, targets and cones."],
	"rooftop": ["Rooftop Arena", Vector3(72, 9.6, -67), 13.0, "The stage for people who practised."],
	"terrace": ["Sunset Terrace", Vector3(98, 8.8, -70), 9.0, "Over the planks, away from the noise."],
}
const PICKUPS := {
	"alley_end": Vector3(-38.2, 0.6, 9.2), "alley_crates": Vector3(-23.6, 2.2, 9.15), "steps_corner": Vector3(-19.1, 1.75, -8.9), "behind_clock": Vector3(0, 0.6, -13.4),
	"container_deck": Vector3(-59.4, 3.35, -2.2), "garden_tree": Vector3(-99.8, 0.6, -13.0), "warehouse_gap": Vector3(-111, 0.6, -12.5), "south_stand": Vector3(-90.6, 0.6, 22.7),
	"bowl": Vector3(91.5, 0.65, 24.2), "top_deck": Vector3(96.0, 1.5, -5.8), "car_park": Vector3(84.6, 0.6, -31.6), "behind_wall": Vector3(79, 0.6, 37.2),
	"under_pier": Vector3(30.5, -1.2, 82), "tower_shade": Vector3(66, -1.2, 84.5), "lighthouse_back": Vector3(30.5, 0.6, 124.6), "old_boat": Vector3(-105.6, -1.2, 84.6),
	"water_tower": Vector3(85.0, 10.1, -81.0), "terrace_corner": Vector3(105.6, 9.3, -81.0), "annex": Vector3(87.1, 3.75, -86.5), "under_stairs": Vector3(56.4, 0.6, -71.5),
	"target_back": Vector3(-107.7, 0.6, -77), "clubhouse_back": Vector3(-118.4, 0.6, -51), "rebound_back": Vector3(-72, 0.6, -91.4), "pine_corner": Vector3(-59, 0.6, -95.6),
}
## Discs painted on the training wall: centre and radius.
const TARGETS := [[-106.23, 0.97, -80.9, 0.62], [-106.23, 2.42, -78.3, 0.62], [-106.23, 0.97, -75.7, 0.62], [-106.23, 2.42, -73.1, 0.62], [-106.23, 2.67, -80.9, 0.42], [-106.23, 0.87, -73.1, 0.42]]
## Resting moves the day on to the next light.
const RESTS := {"globe_park": Vector3(-2.6, 0.12, -56), "pier": Vector3(24.2, 0.1, 123.9), "rooftop": Vector3(60.9, 9.6, -62), "boardwalk": Vector3(-25, 0.1, 54.7), "plaza": Vector3(-11, 0.12, 13.3)}


static func district(at: Vector3) -> StringName:
	if at.z >= 46.0:
		return &"beach"
	if at.z <= -41.0:
		return &"training" if at.x < -53.0 else &"rooftop" if at.x > 53.0 else &"downtown"
	return &"cage" if at.x < -49.0 else &"skatepark" if at.x > 49.0 else &"downtown"


## The place someone at this position is in, or "".
static func spot(at: Vector3) -> String:
	for id: String in SPOTS:
		var c: Vector3 = SPOTS[id][1]
		if Vector2(at.x - c.x, at.z - c.z).length() < SPOTS[id][2] and absf(at.y - c.y) < 3.0:
			return id
	return ""
