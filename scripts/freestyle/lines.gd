class_name Lines
extends RefCounted
## Free leg work in the air: any string of circles and crossovers between two touches becomes one trick.
##
## A line is spelled in letters, seen from the kicking leg:
##   "o" once round the ball, outside first    "i" the same, inside first    "c" over the ball to the inside
##   "O" the other leg jumps round the ball     "C" the other leg jumps over the ball

const WORLDS := {"o": "World", "i": "Reverse World", "O": "Hop World", "c": "Crossover", "C": "Hop Crossover"}
const TIMES: Array[String] = ["", "", "Double ", "Triple ", "Quadruple "]
const POINTS := {"o": 120, "i": 140, "O": 150, "c": 80, "C": 90}
## Lines that already have a name.
const KNOWN := {"o": &"around_the_world", "i": &"reverse_around_the_world", "O": &"hop_the_world", "C": &"crossover", "oo": &"double_around_the_world", "oC": &"touzani"}
const NAMES := {"oc": "Touzani Around the World", "ic": "Mitch Around the World", "oi": "World and Back", "io": "Reverse World and Back"}
const PACE: Array[float] = [0.25, 0.20, 0.18]  ## seconds for a full circle: the first, the second, all others
const ALONE := {false: 0.38, true: 0.30}  ## and for one that has the flight to itself; true = a hop, done before the feet are down
const BACK := 0.19  ## seconds from the last circle until the foot stands again
const AFTER := 0.07  ## seconds after the last circle until the next touch is possible
const FLIGHT := Vector2(0.66, 1.04)  ## the ball stays up this long at least and at most
const HOP := 1.65
const SPARE := 0.10  ## seconds the ball still needs to fall after the last circle that joins in flight


## What the thumb drew as a line for this kicking foot (+1 = left). x = +-2: a full circle that goes to the body's left (+) or right first;
## anything else is a swipe, x to the body's left, y up.
static func spell(strokes: Array[Vector2i], s: float) -> String:
	var out := ""
	for k in strokes:
		if absi(k.x) == 2:
			out += "o" if k.x * s > 0.0 else "i"
		elif k.y > 0 and k.x == 0:
			out += "O"
		elif k.x != 0:  # the leg on the other side goes over the ball that way
			out += "c" if k.x * s < 0.0 else "C"
	return out


## A line that can be done, for spellings that come from a save file.
static func valid(code: String) -> bool:
	return code != "" and code.length() <= 6 and Array(code.split("")).all(func(k: String) -> bool: return WORLDS.has(k)) and fits(code)


## How to draw it, seen from the kicking foot.
static func how(code: String) -> String:
	var parts: PackedStringArray = []
	for k in code:
		parts.append({"o": "circle out", "i": "circle in", "O": "swipe up", "c": "swipe across", "C": "swipe aside"}[k])
	return "Draw " + ", ".join(parts)


static func title(code: String) -> String:
	if NAMES.has(code):
		return NAMES[code]
	var parts: PackedStringArray = []
	var i := 0
	while i < code.length():
		var n := 1
		while i + n < code.length() and code[i + n] == code[i]:
			n += 1
		parts.append(TIMES[mini(n, 4)] + WORLDS[code[i]])
		i += n
	return " + ".join(parts)


## Seconds after the kick when the last circle is done.
static func length(code: String, starts := {}) -> float:
	return _schedule(code, starts)[-1].y if code else 0.0


## How long the ball has to be up for it.
static func flight(code: String) -> float:
	return maxf(length(code) + (0.36 if code != "" and _hops(code[-1]) else 0.27), FLIGHT.x)  # the leg that hopped has the next touch


static func fits(code: String) -> bool:
	return flight(code) <= FLIGHT.y


## Start and end of every letter, seconds after the kick; `starts` holds the earliest moment for letters that came in late.
static func _schedule(code: String, starts: Dictionary) -> Array[Vector2]:
	var out: Array[Vector2] = []
	var t := 0.04
	for i in code.length():
		if i > 0 and _hops(code[i]) != _hops(code[i - 1]):
			t += 0.05  # one leg down, the other one up
		t = maxf(t, starts.get(i, 0.0))
		var whole: float = ALONE[_hops(code[i])] if i == 0 and (code.length() == 1 or starts.has(1)) and not starts.has(0) else PACE[mini(i, 2)]
		var end := t + whole * (1.0 if code[i] in "oiO" else 0.7)
		out.append(Vector2(t, end))
		t = end
	return out


static func _hops(letter: String) -> bool:
	return letter in "OC"


## The trick for a line, as the tables of the library have it. `loose`: without a kick, the ball is up already.
static func build(code: String, starts := {}, loose := false) -> Dictionary:
	var foot: Array = [[-0.01, "s"]] if loose else Tricks._strike()
	var other: Array = []
	var events: Array[Dictionary] = []
	if not loose:
		events.append({"t": 0.0, "do": "launch", "apex": 9.81 * flight(code) ** 2 / 8.0, "to": Vector3(-0.03, Tricks.FOOT.y, Tricks.FOOT.z)})
	var times := _schedule(code, starts)
	var angle := {false: 0.0, true: 0.0}  # turns each leg has made round the ball; whole numbers are under it
	var up := {false: not loose, true: false}
	for i in code.length():
		var hop := _hops(code[i])
		var keys := other if hop else foot
		var from: float = angle[hop]
		var to := from
		match code[i]:
			"o", "O":
				to = floorf(from + 0.01) + (2.0 if from - floorf(from + 0.01) > 0.1 else 1.0)
			"i":
				to = ceilf(from - 0.01) - 1.0
			"c", "C":
				to = floorf(from + 0.01) + 0.72
		var at := times[i]
		if not up[hop]:  # the leg comes from the floor, the one that worked goes back to it
			from = floorf(from) + (0.27 if code[i] in "cC" else -0.20 if code[i] == "i" else 0.20)
			while not keys.is_empty() and float(keys[-1][0]) > at.x - 0.10:  # up again before it was quite down
				keys.pop_back()
			keys.append([at.x - 0.09, "s"])
			if hop or i > 0:
				events.append({"t": at.x - 0.07, "do": "hop", "v": HOP})
			if up[not hop]:
				_land(other if not hop else foot, angle[not hop], at.x - 0.05)
				up[not hop] = false
			up[hop] = true
		elif is_equal_approx(from, roundf(from)) and i == 0:
			from += 0.06 * signf(to - from)
		var way := Tricks._orbit(at.x, at.y, from, to, maxi(int(absf(to - from) * 8.0), 4), Vector2(0.205, 0.245))
		keys.append_array(way.slice(1 if at.x < float(keys[-1][0]) + 0.005 else 0))
		angle[hop] = to
	var end := times[-1].y if code else 0.06
	for hop: bool in [false, true]:
		if up[hop]:
			_land(other if hop else foot, angle[hop], end)
	events.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.t < b.t)
	var worth := 0.0
	for letter in code:
		worth += POINTS[letter]
	var lean := [[-0.1, Vector3.ZERO], [0.12, Vector3(-0.20, 0, 0.05)], [end, Vector3(-0.14, 0, 0)], [end + 0.16, Vector3.ZERO]]
	var arms := Vector3(0.40, -0.14, 0.06) if "O" in code or "C" in code else Vector3(0.38, -0.27, 0.02)  # a jump throws them up
	var wide := [[-0.15, Vector3(0.30, -0.34, 0.10)], [0.12, arms], [end, arms], [end + 0.2, Vector3(0.30, -0.34, 0.10)]]
	var out := {"id": StringName("line_" + code), "title": title(code), "category": Trick.Category.AERIAL, "difficulty": clampi(code.length() + 1, 2, 5),
		"points": int(worth * (1.0 + 0.18 * (code.length() - 1))), "button": "trick", "ball": Trick.Ball.AIR, "meet": Tricks.FOOT, "events": events,
		"duration": end + BACK, "recover": end + AFTER, "draw": how(code), "tip": "A line of your own, all of it in one flight. Which way a circle goes depends on the foot that kicks.",
		"keys": {"foot": foot, "chest": lean, "hand": wide, "hand2": wide,
			"pelvis": [[-0.1, Vector3.ZERO, Vector3.ZERO], [0.12, Vector3(-0.03, 0.0, -0.06), Vector3(-0.12, 0, -0.12)], [end, Vector3(-0.02, 0.0, -0.05), Vector3(-0.10, 0, -0.10)], [end + 0.16, Vector3.ZERO, Vector3.ZERO]]}}
	if not other.is_empty():
		out.keys.other = other
	return out


## Down from wherever the leg is: from the far side it lands across, otherwise in front.
static func _land(keys: Array, angle: float, t: float) -> void:
	var across := angle - floorf(angle + 0.01) > 0.1
	if across:
		keys.append([t + 0.08, "r", Vector3(-0.15, 0.04, 0.26), Vector3.ZERO])
	else:
		keys.append([t + 0.08, "r", Vector3(0.0, 0.09, 0.16), Vector3.ZERO])
	keys.append([t + BACK, "h"])
