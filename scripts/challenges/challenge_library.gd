class_name ChallengeLibrary
extends RefCounted
## Every challenge in the city as data. Add one by adding an entry; stage types are listed in objective.gd.

const K := Challenge.Kind
const FEET: Array = [&"foot"]

const TABLE: Array[Dictionary] = [
	# --- the lesson behind "Freestyle Training" ---
	{"id": &"basics", "title": "The Basics", "kind": K.EXECUTION, "at": Vector3(-78, 0.13, -84), "yaw": 270.0, "xp": 200, "coins": 60,
		"brief": "Moving with the ball, keeping it up, a first trick and a clean finish. No clock, no pressure.", "stages": [
			{"do": "gates", "width": 3.0, "text": "Take the ball through the gates", "hint": "Move with {move}. The ball stays at your feet, {sprint} pushes it further ahead.", "points": [Vector3(-84, 0.13, -84), Vector3(-90, 0.13, -80), Vector3(-95, 0.13, -77)]},
			{"do": "land", "ids": [&"toe_flick"], "text": "Flick the ball up", "hint": "Stand still and press {jump}."},
			{"do": "touches", "goal": 6, "text": "Six touches", "hint": "Press {touch} when the ring closes around the falling ball. Dropped it? {jump} brings it back up."},
			{"do": "land", "ids": [&"around_the_world"], "hint": "While the ball falls, hold a sideways direction and press {trick} instead of {touch}."},
			{"do": "hold", "part": &"foot", "goal": 1.5, "text": "Catch the ball on your foot", "hint": "Hold {control} and press {touch} as the ball comes down. Balance with {move}."},
			{"do": "bank", "points": 60, "text": "Finish a combo under control", "hint": "Keep it up, stall on your foot, then {control} + {touch} sets the ball down gently."}]},
	# --- A: keep-up endurance ---
	{"id": &"first_touches", "title": "First Touches", "kind": K.KEEP_UP, "at": Vector3(0, 0.12, 9.5), "yaw": 180.0, "xp": 150, "coins": 40,
		"brief": "Flick the ball up and keep it off the ground. Ten touches, any way you like.", "stages": [{"do": "touches", "goal": 10}]},
	{"id": &"keep_up_30", "title": "Thirty on Stone", "kind": K.KEEP_UP, "at": Vector3(-9, 0.12, 2), "yaw": 100.0, "xp": 250, "coins": 60, "after": [&"first_touches"],
		"brief": "Thirty in a row. Three drops and the crowd walks off.", "lives": 3, "stages": [{"do": "touches", "goal": 30}]},
	{"id": &"keep_up_75", "title": "Seventy-Five in the Cage", "kind": K.KEEP_UP, "at": Vector3(-78, 0.14, 13.5), "yaw": 180.0, "xp": 700, "coins": 120, "tier": 2, "after": [&"keep_up_30"],
		"brief": "Rhythm beats power. Seventy-five touches, two drops at most.", "lives": 2, "stages": [{"do": "touches", "goal": 75}]},
	{"id": &"keep_up_150", "title": "One Hundred and Fifty", "kind": K.KEEP_UP, "at": Vector3(30.5, 0.1, 115), "yaw": 0.0, "xp": 1500, "coins": 250, "tier": 3, "after": [&"keep_up_75"],
		"brief": "At the end of the pier, one chance, nobody to save the ball but you.", "lives": 1, "stages": [{"do": "touches", "goal": 150}]},
	{"id": &"two_feet", "title": "Left, Right", "kind": K.KEEP_UP, "at": Vector3(-75, 0.13, -84), "yaw": 180.0, "xp": 200, "coins": 50, "after": [&"first_touches"],
		"brief": "Sixteen touches with alternating feet. The same foot twice does not count.", "stages": [{"do": "touches", "goal": 16, "alternate": true, "text": "16 touches, alternating feet"}]},
	{"id": &"heads_up", "title": "Heads Up", "kind": K.KEEP_UP, "at": Vector3(12, -1.2, 66), "yaw": 0.0, "xp": 350, "coins": 80, "tier": 1,
		"brief": "Get under it: eight headers on soft sand. A foot may set it up, but earns nothing.", "stages": [{"do": "touches", "goal": 8, "parts": [&"head"], "text": "8 headers without a drop"}]},
	# --- B: trick execution ---
	{"id": &"round_the_clock", "title": "Round the Clock", "kind": K.EXECUTION, "at": Vector3(6.5, 0.12, -5), "yaw": 200.0, "xp": 200, "coins": 50, "after": [&"first_touches"],
		"brief": "The hands go round, so does your foot. Two Around the Worlds in a minute.", "time": 60.0, "stages": [{"do": "land", "ids": [&"around_the_world"], "each": 2}]},
	{"id": &"alley_line", "title": "Alley Line", "kind": K.EXECUTION, "at": Vector3(-30, 0.1, 7.6), "yaw": 90.0, "xp": 350, "coins": 80, "after": [&"round_the_clock"],
		"brief": "One combo, three moves, in this order. Keep-ups in between are fine.", "time": 90.0, "stages": [{"do": "sequence", "ids": [&"toe_flick", &"crossover", &"around_the_world"]}]},
	# --- C: combo score ---
	{"id": &"plaza_points", "title": "Plaza Points", "kind": K.COMBO, "at": Vector3(9, 0.12, 16), "yaw": 230.0, "xp": 250, "coins": 60, "after": [&"first_touches"],
		"brief": "Mix tricks into your keep-ups: every new one raises the multiplier.", "lives": 3, "stages": [{"do": "score", "goal": 900}]},
	{"id": &"rooftop_headline", "title": "Rooftop Headline", "kind": K.COMBO, "at": Vector3(72, 9.62, -62.5), "yaw": 180.0, "xp": 900, "coins": 160, "tier": 2, "after": [&"plaza_points"],
		"brief": "Five thousand in one combo, with the whole roof watching.", "lives": 2, "stages": [{"do": "score", "goal": 5000}]},
	# --- D: variety ---
	{"id": &"mixtape", "title": "Mixtape", "kind": K.VARIETY, "at": Vector3(-84, 0.14, 7), "yaw": 90.0, "xp": 250, "coins": 60,
		"brief": "Six different tricks, none more than twice.", "time": 90.0, "stages": [{"do": "unique", "goal": 6, "repeats": 2}]},
	{"id": &"twelve_inch", "title": "Twelve Inch", "kind": K.VARIETY, "at": Vector3(66, 0.12, 25), "yaw": 60.0, "xp": 800, "coins": 140, "tier": 2, "after": [&"mixtape"],
		"brief": "The long version: twelve different tricks in two minutes, no trick more than twice.", "time": 120.0, "stages": [{"do": "unique", "goal": 12, "repeats": 2}]},
	# --- E: precision ---
	{"id": &"slalom", "title": "Cone Slalom", "kind": K.PRECISION, "at": Vector3(-99, 0.13, -65.8), "yaw": 90.0, "xp": 200, "coins": 50,
		"brief": "Weave the ball through the cones. Hold sprint only if you dare.", "time": 40.0, "stages": [{"do": "gates", "width": 1.7, "text": "Dribble through the slalom",
			"points": [Vector3(-96, 0.13, -67.6), Vector3(-93.8, 0.13, -64.0), Vector3(-91.6, 0.13, -67.6), Vector3(-89.4, 0.13, -64.0), Vector3(-87.2, 0.13, -67.6), Vector3(-85, 0.13, -64.0), Vector3(-82.8, 0.13, -67.6), Vector3(-79, 0.13, -65.8)]}]},
	{"id": &"target_wall", "title": "Target Wall", "kind": K.PRECISION, "at": Vector3(-97, 0.13, -77), "yaw": 270.0, "xp": 300, "coins": 70,
		"brief": "Six discs, one wall. Hold the touch button for height, aim with the camera.", "time": 120.0, "stages": [{"do": "targets", "points": Places.TARGETS}]},
	{"id": &"two_goals", "title": "The Figure", "kind": K.PRECISION, "at": Vector3(-83, 0.13, -77), "yaw": 90.0, "xp": 450, "coins": 90, "tier": 1, "after": [&"slalom"],
		"brief": "Through the cone circle first, then across the pitch and back without losing the ball.", "time": 45.0, "stages": [{"do": "gates", "width": 2.2, "text": "Dribble the figure",
			"points": [Vector3(-75, 0.13, -77), Vector3(-70.5, 0.13, -82), Vector3(-79, 0.13, -88), Vector3(-90, 0.13, -84), Vector3(-90, 0.13, -72), Vector3(-80, 0.13, -70), Vector3(-75, 0.13, -77)]}]},
	# --- F: time attack ---
	{"id": &"boardwalk_dash", "title": "Boardwalk Dash", "kind": K.TIME_ATTACK, "at": Vector3(-56, 0.1, 57.9), "yaw": 90.0, "xp": 300, "coins": 70,
		"brief": "Run the boards with the ball at your feet, all the way to the pier.", "time": 38.0, "stages": [{"do": "gates", "width": 3.0, "text": "Reach the pier gate",
			"points": [Vector3(-46, 0.1, 58.4), Vector3(-36, 0.1, 56.9), Vector3(-26, 0.1, 58.4), Vector3(-16, 0.1, 56.9), Vector3(-6, 0.1, 58.4), Vector3(5, 0.1, 56.9), Vector3(16, 0.1, 58.4), Vector3(26.5, 0.1, 57.4)]}]},
	{"id": &"skate_line", "title": "Skate Line", "kind": K.TIME_ATTACK, "at": Vector3(62, 0.12, 30.5), "yaw": 187.0, "xp": 450, "coins": 90, "tier": 1,
		"brief": "Round the quarter pipe, up the bank, along the deck, down the steps, round the bowl.", "time": 48.0, "stages": [{"do": "gates", "width": 3.2, "text": "Finish the line",
			"points": [Vector3(60.8, 0.12, 20), Vector3(60.2, 0.12, 6), Vector3(57.4, 0.12, 1.0), Vector3(55.2, 0.12, -2.8), Vector3(60, 0.64, -3.4), Vector3(74, 1.0, -3.4), Vector3(78.4, 0.95, -0.3), Vector3(83, 0.12, 8), Vector3(82, 0.12, 20), Vector3(76, 0.12, 31), Vector3(66, 0.12, 29.5)]}]},
	# --- G: ground control ---
	{"id": &"postage_stamp", "title": "Postage Stamp", "kind": K.GROUND, "at": Vector3(-71.5, 0.14, 13), "yaw": 180.0, "xp": 250, "coins": 60,
		"brief": "Five different ground tricks and the ball never leaves the circle.", "time": 60.0, "area": 4.0, "stages": [{"do": "unique", "goal": 5, "category": Trick.Category.GROUND, "repeats": 3}]},
	{"id": &"close_quarters", "title": "Close Quarters", "kind": K.GROUND, "at": Vector3(-84.5, 0.14, 13), "yaw": 180.0, "xp": 450, "coins": 90, "tier": 1, "after": [&"postage_stamp"],
		"brief": "A Drag-Back that flows into a Roulette, then an Elastico. Tight.", "time": 75.0, "area": 3.6, "stages": [{"do": "land", "ids": [&"drag_back", &"roulette"], "text": "Drag-Back into Roulette"}, {"do": "land", "ids": [&"elastico", &"la_croqueta"]}]},
	# --- H: air control ---
	{"id": &"no_bounce", "title": "No Bounce", "kind": K.AIR, "at": Vector3(-14, -1.25, 70), "yaw": 0.0, "xp": 350, "coins": 80, "tier": 1, "after": [&"round_the_clock"],
		"brief": "Sand swallows the ball, so do not feed it. Three aerial tricks in one go.", "no_ground": true, "stages": [{"do": "unique", "goal": 3, "category": Trick.Category.AERIAL, "repeats": 9, "one_combo": true, "text": "3 different aerial tricks before the ball lands"}]},
	{"id": &"air_traffic", "title": "Air Traffic", "kind": K.AIR, "at": Vector3(97, 8.82, -66), "yaw": 90.0, "xp": 900, "coins": 160, "tier": 2, "after": [&"no_bounce"],
		"brief": "Five aerials and thirty touches above the terrace. The floor is off limits.", "no_ground": true, "stages": [{"do": "unique", "goal": 5, "category": Trick.Category.AERIAL, "repeats": 9, "text": "5 different aerial tricks"}, {"do": "touches", "goal": 30}]},
	# --- I: stalls ---
	{"id": &"statue", "title": "Statue", "kind": K.STALL, "at": Vector3(1, 0.13, -50.6), "yaw": 180.0, "xp": 250, "coins": 60, "after": [&"first_touches"],
		"brief": "Catch it on your foot, stand like the globe, then wake up with an aerial trick.", "stages": [{"do": "hold", "part": &"foot", "goal": 3}, {"do": "land", "ids": [&"around_the_world"]}]},
	{"id": &"balance_sheet", "title": "Balance Sheet", "kind": K.STALL, "at": Vector3(-11, 0.12, 23), "yaw": 60.0, "xp": 800, "coins": 140, "tier": 2, "after": [&"statue"],
		"brief": "Foot, thigh, chest, head. Two and a half seconds each, from bottom to top.", "stages": [{"do": "hold", "part": &"foot", "goal": 2.5}, {"do": "hold", "part": &"thigh", "goal": 2.5}, {"do": "hold", "part": &"chest", "goal": 2.5}, {"do": "hold", "part": &"head", "goal": 2.5}]},
	# --- J: creative ---
	{"id": &"open_mic", "title": "Open Mic", "kind": K.CREATIVE, "at": Vector3(88, 0.12, 12), "yaw": 270.0, "xp": 450, "coins": 90, "tier": 1, "after": [&"plaza_points"],
		"brief": "Anything goes, as long as it is good and you finish it: set the ball down with a foot stall and the modifier.", "stages": [{"do": "bank", "points": 1500, "unique": 4, "difficulty": 2}]},
	{"id": &"golden_hour_jam", "title": "Golden Hour Jam", "kind": K.CREATIVE, "at": Vector3(83, -1.4, 72), "yaw": 0.0, "xp": 1400, "coins": 240, "tier": 3, "after": [&"open_mic", &"air_traffic"],
		"brief": "The big one. Eight tricks, real difficulty, a clean ending.", "stages": [{"do": "bank", "points": 9000, "unique": 8, "difficulty": 4}]},
	# --- rivals, see rivals.gd ---
	{"id": &"milo", "title": "Milo", "rival": &"milo", "kind": K.BATTLE, "at": Vector3(2.0, 0.12, 6.5), "yaw": 205.0, "xp": 300, "coins": 100, "after": [&"first_touches"],
		"brief": "On the plaza every day, with the same four tricks and a big smile. Take turns with Milo; three judges decide.", "stages": [{"do": "battle", "rounds": 2}]},
	{"id": &"sunny", "title": "Sunny", "rival": &"sunny", "kind": K.BATTLE, "at": Vector3(5, -1.2, 73.5), "yaw": 180.0, "xp": 600, "coins": 160, "tier": 1, "after": [&"milo"],
		"brief": "Sand under the feet, so the ball stays in the air. Sunny has not dropped one all summer. Almost.", "stages": [{"do": "battle", "rounds": 2}]},
	{"id": &"kojo", "title": "Kojo", "rival": &"kojo", "kind": K.BATTLE, "at": Vector3(41, 0.1, 54.2), "yaw": 270.0, "xp": 1000, "coins": 220, "tier": 2, "after": [&"sunny"],
		"brief": "Kojo starts on the ground and ends above your head. Three rounds, and never the same one twice.", "stages": [{"do": "battle", "rounds": 3}]},
	{"id": &"ines", "title": "Inés", "rival": &"ines", "kind": K.BATTLE, "at": Vector3(1, 0.13, -46.5), "yaw": 180.0, "xp": 1600, "coins": 320, "tier": 3, "after": [&"kojo"],
		"brief": "Touzani, head stall, double around the world, all before breakfast. The judges know Inés by name.", "stages": [{"do": "battle", "rounds": 3}]},
	{"id": &"tess", "title": "Tess", "rival": &"tess", "kind": K.DUEL, "at": Vector3(-97, 0.12, -74), "yaw": 90.0, "xp": 350, "coins": 110, "after": [&"basics"],
		"brief": "Tess takes anyone on the training ground. One against one, two small goals. Through the legs counts double.", "stages": [{"do": "duel"}]},
	{"id": &"rook", "title": "Rook", "rival": &"rook", "kind": K.DUEL, "at": Vector3(-78, 0.13, 10), "yaw": 90.0, "xp": 700, "coins": 180, "tier": 1, "after": [&"tess"],
		"brief": "The cage is Rook's living room. Strong, quick, and falls for a good feint. Once.", "stages": [{"do": "duel"}]},
	{"id": &"dex", "title": "Dex", "rival": &"dex", "kind": K.DUEL, "at": Vector3(88, 0.10, 9), "yaw": 270.0, "xp": 1100, "coins": 240, "tier": 2, "after": [&"rook"],
		"brief": "Dex waits until the ball leaves your foot by a hand too much. Keep it close, or go through.", "stages": [{"do": "duel"}]},
	{"id": &"nico", "title": "Nico", "rival": &"nico", "kind": K.DUEL, "at": Vector3(0, 0.10, -73), "yaw": 90.0, "xp": 1700, "coins": 340, "tier": 3, "after": [&"dex"],
		"brief": "Nobody has put the ball through Nico's legs since spring. Nico, on the other hand, asks everybody to stand wide.", "stages": [{"do": "duel"}]},
	{"id": &"vega", "title": "Vega", "rival": &"vega", "kind": K.MASTER, "at": Vector3(72, 9.62, -65), "yaw": 270.0, "xp": 5000, "coins": 1000, "tier": 3, "after": [&"nico", &"ines"],
		"brief": "The best of Solana, on the roof above it. First the judges, then one against one. Win both.", "stages": [{"do": "battle", "rounds": 3}, {"do": "duel"}]},
	# --- L: master ---
	{"id": &"street_exam", "title": "Street Exam", "kind": K.MASTER, "at": Vector3(-10, 0.12, -6), "yaw": 20.0, "xp": 900, "coins": 180, "tier": 1, "after": [&"keep_up_30", &"mixtape", &"postage_stamp", &"statue"],
		"brief": "Touches, feet, balance, flow: four parts, three drops, one run.", "time": 200.0, "lives": 3, "stages": [{"do": "touches", "goal": 20}, {"do": "unique", "goal": 3, "category": Trick.Category.GROUND}, {"do": "hold", "part": &"foot", "goal": 2}, {"do": "score", "goal": 1200}]},
	{"id": &"master_of_solana", "title": "Master of Solana", "kind": K.MASTER, "at": Vector3(72, 9.62, -72), "yaw": 0.0, "xp": 3000, "coins": 500, "tier": 3, "after": [&"street_exam", &"keep_up_75", &"rooftop_headline", &"balance_sheet"],
		"brief": "Everything you know, in five parts. Two drops.", "time": 300.0, "lives": 2, "stages": [{"do": "touches", "goal": 40, "alternate": true, "text": "40 touches, alternating feet"}, {"do": "unique", "goal": 5, "category": Trick.Category.GROUND}, {"do": "hold", "part": &"head", "goal": 3}, {"do": "unique", "goal": 6, "category": Trick.Category.AERIAL}, {"do": "score", "goal": 6000}]},
]

## The daily challenge picks one entry per day.
const DAILY: Array[Dictionary] = [
	{"brief": "Warm-up day: forty touches, no hurry.", "stages": [{"do": "touches", "goal": 40}]},
	{"brief": "Footwork day: seven different ground tricks.", "stages": [{"do": "unique", "goal": 7, "category": Trick.Category.GROUND, "repeats": 2}]},
	{"brief": "Balance day: six seconds on the foot, then two Around the Worlds and two Crossovers.", "stages": [{"do": "hold", "part": &"foot", "goal": 6}, {"do": "land", "ids": [&"around_the_world", &"crossover"], "each": 2}]},
	{"brief": "Shooting day: ten hits on the wall.", "at": Vector3(-97, 0.13, -80), "yaw": 270.0, "stages": [{"do": "targets", "points": Places.TARGETS, "any": true, "goal": 10, "text": "10 hits on any target"}]},
	{"brief": "Flow day: a clean combo with five different tricks.", "stages": [{"do": "bank", "points": 1200, "unique": 5}]},
	{"brief": "Flick day: every way to get the ball up.", "stages": [{"do": "land", "ids": [&"toe_flick", &"drag_scoop", &"side_scoop"], "each": 2}]},
	{"brief": "Rhythm day: left, right, left, twenty-four times.", "stages": [{"do": "touches", "goal": 24, "alternate": true, "text": "24 touches, alternating feet"}]},
]

static var _all: Array[Challenge] = []


static func all() -> Array[Challenge]:
	if _all.is_empty():
		for d in TABLE:
			_all.append(_build(d))
		_all.append(daily(Time.get_date_string_from_system()))
	return _all


static func find(id: StringName) -> Challenge:
	for c in all():
		if c.id == id:
			return c
	return null


static func daily(date: String) -> Challenge:
	var pick := DAILY[Time.get_unix_time_from_datetime_string(date) / 86400 % DAILY.size()].duplicate()
	return _build({"id": &"daily", "title": "Daily Practice", "kind": K.DAILY, "at": Vector3(-87, 0.13, -88), "yaw": 0.0, "xp": 200, "coins": 60}.merged(pick, true))


static func _build(d: Dictionary) -> Challenge:
	var c := Challenge.new()
	for k: String in d:
		if d[k] is Array:
			c.get(k).assign(d[k])
		else:
			assert(k in c, "unknown challenge field " + k)
			c.set(k, d[k])
	return c
