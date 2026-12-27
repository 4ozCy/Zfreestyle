extends Node
## The trick catalogue (autoload "Tricks"). Add a trick by adding an entry to one of the tables below.
##
## Events: {t, do: "launch", apex, to}      strike the ball up; apex above the contact, to = where it comes down
##         {t, do: "push", v}               strike along the ground, velocity relative to the facing
##         {t, until, do: "roll", v}        carry the ball under the sole at a velocity
##         {t, do: "catch"}                 absorb the ball into a stall
##         {t, until, do: "turn", yaw}      turn the body, degrees towards the working side; "from" when it has already turned
##         {t, until, do: "slide", v}       move the body
##         {t, do: "hop", v}                leave the ground with this vertical speed
##         {t, do: "strike", power}         shoot or pass along the aim
##         {t, do: "volley"}                shoot out of the air, at the goal that lies that way

const O := Vector3.ZERO
const FOOT := Vector3(0.04, 0.33, 0.56)  ## comfortable instep contact, far enough in front that the knee stays behind the ball
## Directions to try when an input has no trick of its own.
const FALLBACK := {"FS": ["FS", "F", "S", "N"], "BS": ["BS", "B", "S", "N"], "F": ["F", "N"], "B": ["B", "N"], "S": ["S", "N"], "N": ["N"], "O": ["O"]}
## The ground tricks are written at the pace of slow-motion footage played back at full speed; this is the pace of a match, where a
## flip-flap takes about a second and can be followed with the eye.
const TEMPO := 1.5
const TURNING := 1.3  ## a body that spins cannot do it as slowly
const FOOT_UP := {"t": 0.0, "do": "launch", "apex": 0.62, "to": Vector3(-0.05, FOOT.y, FOOT.z)}

## Passing, shooting and tackling use the same runner but are no tricks.
## The shot follows captured kicks (CMU 10_01 to 11_01): the other foot beside the ball, a leg drawn back to knee height, leaning back at the
## contact, the opposite arm sweeping across. Before 0 it winds up, and waits there for as long as the button is held.
const STRIKE := {"id": &"strike", "title": "Strike", "button": "shoot", "meet": Vector3(0.20, 0.11, 0.14), "reach": 0.9, "events": [{"t": 0.17, "do": "strike"}], "duration": 0.68, "recover": 0.40,
	"keys": {"foot": [[-0.28, "s"], [-0.12, "r", Vector3(0.20, 0.22, -0.40), Vector3(-1.2, 0.3, 0.2)], [0.0, "r", Vector3(0.19, 0.46, -0.60), Vector3(-2.0, 0.2, 0.3)], [0.07, "r", Vector3(0.26, 0.44, -0.50), Vector3(-1.9, 0.2, 0.3)],
			[0.12, "r", Vector3(0.30, 0.27, -0.28), Vector3(-1.2, 0.3, 0)], [0.17, "b", Vector3(0, -0.03, -0.112), Vector3(-0.45, 0.3, 0)], [0.178, "r", Vector3(0.20, 0.07, 0.02), Vector3(-0.40, 0.3, 0)],
			[0.22, "r", Vector3(0.24, 0.14, 0.46), Vector3(0.0, 0.25, 0)], [0.28, "r", Vector3(0.16, 0.36, 0.68), Vector3(0.3, 0.1, 0)], [0.36, "r", Vector3(0.02, 0.52, 0.66), Vector3(0.3, -0.1, 0)], [0.48, "r", Vector3(-0.02, 0.34, 0.46), Vector3(0.1, -0.1, 0)], [0.68, "h"]],
		"pelvis": [[-0.28, Vector3.ZERO, Vector3.ZERO], [-0.10, Vector3(-0.02, -0.03, 0), Vector3(0.10, 0.30, -0.22)], [0.0, Vector3(-0.03, -0.05, 0.02), Vector3(-0.08, 0.32, -0.30)], [0.07, Vector3(-0.04, -0.07, 0.03), Vector3(-0.18, 0.25, -0.22)],
			[0.17, Vector3(-0.05, -0.10, 0.02), Vector3(-0.30, 0.10, -0.02)], [0.27, Vector3(-0.05, -0.07, 0.04), Vector3(-0.30, 0.06, 0.10)], [0.42, Vector3(-0.03, -0.04, 0.03), Vector3(-0.22, -0.15, 0.10)], [0.68, Vector3.ZERO, Vector3.ZERO]],
		"chest": [[-0.28, Vector3.ZERO], [-0.10, Vector3(0, 0, 0.25)], [0.0, Vector3(0, -0.05, 0.36)], [0.10, Vector3(0.08, 0, 0.26)], [0.17, Vector3(0.20, 0.06, 0.14)], [0.27, Vector3(0.30, 0.25, 0.10)], [0.40, Vector3(0.28, 0.45, 0.02)], [0.68, Vector3.ZERO]],
		"hand": [[-0.28, Vector3(0.20, -0.39, 0.15)], [-0.10, Vector3(0.22, -0.12, 0.30)], [0.0, Vector3(0.28, -0.16, 0.24)], [0.17, Vector3(0.26, -0.38, 0.08)], [0.27, Vector3(0.22, -0.44, -0.06)], [0.42, Vector3(0.20, -0.44, -0.16)], [0.68, Vector3(0.20, -0.39, 0.15)]],
		"hand2": [[-0.28, Vector3(0.20, -0.39, 0.15)], [-0.12, Vector3(0.47, -0.18, 0.02)], [0.0, Vector3(0.50, -0.07, -0.10)], [0.10, Vector3(0.46, -0.14, -0.02)], [0.17, Vector3(0.32, -0.32, 0.16)], [0.25, Vector3(0.12, -0.36, 0.30)], [0.36, Vector3(-0.10, -0.26, 0.34)], [0.50, Vector3(0.05, -0.30, 0.28)], [0.68, Vector3(0.20, -0.39, 0.15)]]}}
const PASS := {"id": &"pass", "title": "Pass", "button": "shoot", "meet": Vector3(0.13, 0.11, 0.30), "reach": 0.9, "events": [{"t": 0.15, "do": "strike"}], "duration": 0.48, "recover": 0.28,
	"keys": {"foot": [[0.0, "s"], [0.07, "r", Vector3(0.18, 0.17, -0.34), Vector3(-0.4, 0.9, 0)], [0.15, "b", Vector3(0, -0.01, -0.115), Vector3(0.08, 1.3, 0), &"inside"], [0.157, "r", Vector3(0.07, 0.055, 0.13), Vector3(0.08, 1.3, 0)],
			[0.24, "r", Vector3(0.05, 0.20, 0.42), Vector3(0.15, 1.1, 0)], [0.33, "r", Vector3(0.05, 0.16, 0.34), Vector3(0.1, 0.8, 0)], [0.48, "h"]],
		"pelvis": [[0.0, Vector3.ZERO, Vector3.ZERO], [0.08, Vector3(-0.02, -0.03, 0), Vector3(-0.10, 0.30, -0.06)], [0.18, Vector3(-0.03, -0.03, 0.02), Vector3(-0.16, 0.15, 0)], [0.48, Vector3.ZERO, Vector3.ZERO]],
		"chest": [[0.0, Vector3.ZERO], [0.08, Vector3(-0.08, -0.18, 0.06)], [0.20, Vector3(-0.02, 0.05, 0.02)], [0.48, Vector3.ZERO]],
		"hand": [[0.0, Vector3(0.20, -0.39, 0.15)], [0.08, Vector3(0.26, -0.30, 0.22)], [0.20, Vector3(0.30, -0.36, -0.08)], [0.44, Vector3(0.20, -0.39, 0.15)]], "hand2": [[0.0, Vector3(0.20, -0.39, 0.15)], [0.08, Vector3(0.42, -0.20, -0.06)], [0.20, Vector3(0.26, -0.28, 0.24)], [0.44, Vector3(0.20, -0.39, 0.15)]]}}
const POKE := {"id": &"poke", "title": "Tackle", "button": "touch", "meet": Vector3(0.12, 0.11, 0.62), "reach": 1.2, "events": [{"t": 0.13, "do": "poke"}], "duration": 0.62, "recover": 0.24,
	"keys": {"foot": [[0.0, "s"], [0.06, "r", Vector3(0.10, 0.12, 0.10), Vector3(0.1, 0.2, 0)], [0.13, "r", Vector3(0.10, 0.06, 0.74), Vector3(0.35, 0.25, 0.1)], [0.30, "r", Vector3(0.12, 0.02, 0.66), Vector3(0.3, 0.25, 0.1)], [0.62, "h"]],
		"pelvis": [[0.0, Vector3.ZERO, Vector3.ZERO], [0.13, Vector3(0.02, -0.13, 0.16), Vector3(0.05, 0.2, 0)], [0.32, Vector3(0.02, -0.12, 0.12), Vector3(0.08, 0.15, 0)], [0.62, Vector3.ZERO, Vector3.ZERO]],
		"chest": [[0.0, Vector3.ZERO], [0.13, Vector3(0.12, -0.25, 0)], [0.32, Vector3(0.14, -0.15, 0)], [0.62, Vector3.ZERO]],
		"hand": [[0.0, Vector3(0.36, -0.36, 0.08)], [0.13, Vector3(0.44, -0.10, -0.16)], [0.62, Vector3(0.36, -0.36, 0.08)]], "hand2": [[0.0, Vector3(0.36, -0.36, 0.08)], [0.13, Vector3(0.42, -0.08, 0.26)], [0.62, Vector3(0.36, -0.36, 0.08)]]}}

## The way round the ball that every stepover shares, measured on slow-motion footage: heel up behind the standing leg, close past the
## inside of the ball, low round the front with the toes turned out, and wide down on the other side.
const AROUND := [[0.0, "s"], [0.07, "b", Vector3(-0.13, 0.10, -0.25), Vector3(-0.6, 0.1, 0), &"ankle"], [0.13, "b", Vector3(-0.21, 0.06, -0.09), Vector3(-0.35, 0.3, 0), &"ankle"], [0.17, "b", Vector3(-0.13, 0.04, 0.11), Vector3(0, 0.5, 0), &"ankle"],
	[0.21, "b", Vector3(0.05, 0.04, 0.25), Vector3(0.15, 0.75, 0), &"ankle"], [0.26, "b", Vector3(0.21, 0.035, 0.25), Vector3(0.2, 0.7, 0), &"ankle"], [0.31, "b", Vector3(0.33, 0.03, 0.14), Vector3(0.1, 0.45, 0), &"ankle"]]
## The standing foot takes its place beside the ball first.
const BESIDE := [[0.0, "s"], [0.06, "f", Vector3(0.26, 0.05, -0.04), Vector3(-0.1, 0.1, 0)], [0.12, "f", Vector3(0.38, 0.0, -0.04), Vector3(-0.1, 0.1, 0)]]
const BESIDE_ON_THE_MOVE := [[0.0, "s"], [0.06, "f", Vector3(0.22, 0.06, 0.40), Vector3(-0.1, 0.1, 0)], [0.12, "f", Vector3(0.30, 0.0, 0.62), Vector3(0.1, 0.1, 0)], [0.36, "f", Vector3(0.30, 0.0, 0.62), Vector3(-0.3, 0.1, 0)]]
## It comes behind the ball to its other side and pushes it away with the outside of the boot.
const CUT_AWAY := [[0.46, "b", Vector3(0.02, 0.05, -0.27), Vector3(-0.3, -0.1, 0), &"ankle"], [0.53, "b", Vector3(-0.17, 0.0, -0.08), Vector3(0, -0.25, 0), &"outside"], [0.58, "b", Vector3(-0.112, -0.02, -0.04), Vector3(0, -0.25, 0), &"outside"], [0.63, "b", Vector3(-0.10, 0.0, -0.04), Vector3(0, -0.2, 0), &"outside"], [0.74, "r", Vector3(0.15, 0.0, 0.40), Vector3(0.15, 0, 0)]]

var all: Array[Trick] = []
var by_id := {}


func _ready() -> void:
	for t in _juggling() + _aerial() + _body() + _show() + _flicks() + _shots() + _ground() + [STRIKE, PASS, POKE]:
		var code: Variant = Lines.KNOWN.find_key(t.id)
		if code:  # a line with a name of its own
			t.merge(Lines.build(code))
		var trick := _make(t)
		if not t in [STRIKE, PASS, POKE]:
			all.append(trick)


func _make(t: Dictionary) -> Trick:
	var trick := Trick.new()
	for k: String in t:
		assert(k in trick, "unknown trick field " + k)
		if trick[k] is Array:
			trick[k].assign(t[k])
		else:
			trick[k] = t[k]
	if trick.ball == Trick.Ball.GROUND and trick.button == "trick":
		_stretch(trick, TURNING if trick.events.any(func(e: Dictionary) -> bool: return e.do == "turn") else TEMPO)
		var rolls := trick.events.filter(func(e: Dictionary) -> bool: return e.do == "roll")
		trick.travels = not rolls.is_empty() and rolls.all(func(e: Dictionary) -> bool: return e.v.z > 0.5)
		for e in trick.events:
			if e.do == "push":
				trick.leaves = e.t
				trick.way_out = e.v
	if not by_id.has(trick.id):
		by_id[trick.id] = trick
	return trick


## The same way and the same places in `k` times the time.
static func _stretch(trick: Trick, k: float) -> void:
	for limb: String in trick.keys:
		trick.keys[limb] = (trick.keys[limb] as Array).map(func(key: Array) -> Array: return [key[0] * k] + key.slice(1))
	for i in trick.events.size():
		var e := trick.events[i].duplicate()
		e.t *= k
		if e.has("until"):
			e.until *= k
			if e.has("v"):
				e.v /= k
		trick.events[i] = e
	for p: String in ["duration", "recover", "again"]:
		trick[p] *= k


func get_trick(id: StringName) -> Trick:
	return by_id[id]


## The trick for a drawn line, see Lines. Late or loose ones have keys of their own but count as the same trick.
func line(code: String, starts := {}, loose := false) -> Trick:
	if not loose and starts.is_empty():
		if Lines.KNOWN.has(code):
			return by_id[Lines.KNOWN[code]]
		var id := StringName("line_" + code)
		return by_id[id] if by_id.has(id) else _make(Lines.build(code))
	var trick := _make(Lines.build(code, starts, loose))
	var plain := line(code)
	for k: String in ["id", "title", "points", "difficulty"]:
		trick[k] = plain[k]
	return trick


## Tricks for exactly this input; a chained follow-up wins over everything else.
func matching(button: String, control: bool, direction: String, ball: Trick.Ball, previous: StringName, drawn := false) -> Array[Trick]:
	var out: Array[Trick] = []
	var chained: Array[Trick] = []
	for t in all:
		if t.button == button and t.control == control and t.ball == ball and t.drawn == drawn and t.direction in [direction, "*"]:
			if t.follows.is_empty():
				out.append(t)
			elif previous in t.follows:
				chained.append(t)
	if direction == "N" or out.any(func(t: Trick) -> bool: return t.direction == direction):
		return out if chained.is_empty() else chained
	return chained


# --- key builders ---------------------------------------------------------------------
## The foot circles the live ball. Angles in turns, 0 = under it, positive = up the outside first. The leg swings up in front of the ball,
## goes over it with the toes up and comes down again on the near side, measured on footage.
static func _orbit(t0: float, t1: float, from: float, to: float, n := 8, r := Vector2(0.21, 0.25)) -> Array:
	var out := []
	for i in n + 1:
		var a := lerpf(from, to, float(i) / n) * TAU
		var top := (1.0 - cos(a)) * 0.5
		out.append([lerpf(t0, t1, float(i) / n), "b", Vector3(sin(a) * r.x, -cos(a) * r.y, 0.09 * sin(a * signf(to - from)) + 0.08 * top - 0.02), Vector3(0.3 - 0.75 * top, sin(a) * 0.25, 0.0)])
	return out


## The last touch of a way out at `t` and the stride it turns into. The outside of the boot runs on ahead of the body, the inside sweeps across
## and stays behind; the other leg does the opposite: it pushes off from where it stands, or steps ahead.
static func _outside(t: float) -> Array:
	return _later(CUT_AWAY.slice(1), t - 0.58)


static func _inside(t: float, out := 0.3) -> Array:
	var r := Vector3(0, out, 0.1)
	return [[t - 0.05, "b", Vector3(0.17, 0.01, -0.04), r, &"inside"], [t, "b", Vector3(0.112, -0.01, -0.03), r, &"inside"], [t + 0.05, "b", Vector3(0.10, 0.02, -0.03), r, &"inside"], [t + 0.16, "r", Vector3(0.22, 0.06, -0.32), Vector3(-0.5, 0.2, 0)]]


static func _drive(t: float, at: Vector3) -> Array:
	return [[t, "f", at, Vector3(-0.2, 0.25, 0)], [t + 0.16, "r", Vector3(0.12, 0.14, -0.42), Vector3(-0.8, 0.1, 0)]]


static func _step(t: float, at := O) -> Array:
	return [[t - 0.02, "f", at, Vector3(-0.2, 0.1, 0)], [t + 0.07, "r", Vector3(0.14, 0.11, 0.12), Vector3(-0.2, 0, 0)], [t + 0.16, "r", Vector3(0.16, 0.0, 0.40), Vector3(0.15, 0, 0)]]


static func _later(keys: Array, by: float) -> Array:
	return keys.map(func(k: Array) -> Array: return [k[0] + by] + k.slice(1))


## Swing up to an instep strike at t = 0.
static func _strike(patch := &"instep", rot := Vector3(0.32, 0.05, 0.0), off := Vector3(0, -0.112, -0.015)) -> Array:
	return [[-0.20, "s"], [-0.09, "c", off + Vector3(0, -0.13, -0.10), Vector3(0.05, 0, 0) + rot * 0.4, patch], [0.0, "c", off, rot, patch]]


const FOLLOW := [[0.06, "c", Vector3(0, -0.03, 0.02), Vector3(0.38, 0, 0)], [0.17, "r", Vector3(0.0, 0.10, 0.22), Vector3(0.1, 0, 0)], [0.32, "h"]]


# --- category B: basic juggling -----------------------------------------------------------
func _juggling() -> Array:
	return [
		{"id": &"instep_juggle", "title": "Keep-Up", "category": Trick.Category.JUGGLING, "points": 10, "button": "touch", "direction": "N",
			"ball": Trick.Ball.AIR, "meet": FOOT, "events": [FOOT_UP], "duration": 0.32, "recover": 0.2,
			"keys": {"foot": _strike() + FOLLOW},
			"tip": "Tap as the ball drops past your knee. Feet alternate on their own; hold the button for a higher touch."},
		{"id": &"inside_juggle", "title": "Inside Touch", "category": Trick.Category.JUGGLING, "difficulty": 2, "points": 18, "button": "touch", "direction": "S",
			"ball": Trick.Ball.AIR, "meet": Vector3(0.0, 0.40, 0.30), "events": [{"t": 0.0, "do": "launch", "apex": 0.58, "to": Vector3(-0.08, 0.36, 0.34)}],
			"duration": 0.34, "recover": 0.22,
			"keys": {"foot": _strike(&"inside", Vector3(0.1, 0.5, 1.15), Vector3(0.0, -0.112, 0.0)) + [[0.06, "c", Vector3(-0.01, -0.05, 0), Vector3(0.1, 0.5, 1.15), &"inside"], [0.18, "r", Vector3(0.05, 0.10, 0.12), Vector3(0, 0.2, 0.3)], [0.34, "h"]],
				"chest": [[-0.2, O], [0.0, Vector3(0.05, 0.12, 0.10)], [0.3, O]]},
			"tip": "Hold left or right to choose the foot, then tap. The sole turns in and the knee opens out."},
		{"id": &"outside_juggle", "title": "Outside Touch", "category": Trick.Category.JUGGLING, "difficulty": 2, "points": 22, "button": "touch", "direction": "B",
			"ball": Trick.Ball.AIR, "meet": Vector3(0.20, 0.42, 0.24), "events": [{"t": 0.0, "do": "launch", "apex": 0.60, "to": Vector3(0.0, FOOT.y, FOOT.z)}],
			"duration": 0.34, "recover": 0.22,
			"keys": {"foot": _strike(&"outside", Vector3(0.1, -0.35, -1.0), Vector3(0.01, -0.112, 0.0)) + [[0.06, "c", Vector3(0.01, -0.05, 0), Vector3(0.1, -0.35, -1.0), &"outside"], [0.18, "r", Vector3(0.10, 0.10, 0.05), Vector3(0, 0, -0.3)], [0.34, "h"]],
				"chest": [[-0.2, O], [0.0, Vector3(0.05, -0.10, -0.18)], [0.3, O]]},
			"tip": "Hold back and tap. The outside of the boot lifts the ball from beside you."},
		{"id": &"high_pop", "title": "High Pop", "category": Trick.Category.JUGGLING, "difficulty": 2, "points": 25, "button": "jump", "direction": "N",
			"ball": Trick.Ball.AIR, "meet": FOOT, "events": [{"t": 0.0, "do": "launch", "apex": 1.95, "to": Vector3(0.0, FOOT.y, FOOT.z)}],
			"duration": 0.42, "recover": 0.3,
			"keys": {"foot": _strike() + [[0.08, "c", Vector3(0, 0.06, 0.02), Vector3(0.40, 0, 0)], [0.24, "r", Vector3(0.0, 0.14, 0.34), Vector3(0.15, 0, 0)], [0.42, "h"]],
				"chest": [[-0.2, O], [0.0, Vector3(0.12, 0, 0)], [0.12, Vector3(-0.16, 0, 0)], [0.42, O]]},
			"tip": "Jump button while juggling. Buys time for chest, head and stall tricks."},
		{"id": &"air_sombrero", "title": "Lob and Run", "category": Trick.Category.FLICK, "difficulty": 2, "points": 70, "button": "jump", "direction": "F",
			"ball": Trick.Ball.AIR, "meet": FOOT, "events": [{"t": 0.0, "do": "launch", "apex": 1.95, "to": Vector3(0.0, FOOT.y, 2.8)}],
			"duration": 0.42, "recover": 0.34,
			"keys": {"foot": _strike() + [[0.08, "c", Vector3(0, 0.05, 0.04), Vector3(0.35, 0, 0)], [0.22, "r", Vector3(0.0, 0.16, 0.42), Vector3(0.1, 0, 0)], [0.42, "h"]],
				"chest": [[-0.2, O], [0.0, Vector3(0.14, 0, 0)], [0.14, Vector3(-0.06, 0, 0)], [0.42, O]]},
			"tip": "Forward + jump while juggling. Over whoever stands there, and you run round after it."},
		{"id": &"air_overhead", "title": "Over the Shoulder", "category": Trick.Category.FLICK, "difficulty": 3, "points": 90, "button": "jump", "direction": "B",
			"ball": Trick.Ball.AIR, "meet": Vector3(0.04, 0.40, 0.56), "events": [{"t": 0.0, "do": "launch", "apex": 2.3, "to": Vector3(0.10, FOOT.y, -0.95)}, {"t": 0.34, "until": 0.88, "do": "turn", "yaw": 180.0}],
			"duration": 0.92, "recover": 0.66,
			"keys": {"foot": _strike() + [[0.08, "c", Vector3(0, 0.14, -0.03), Vector3(0.75, 0, 0)], [0.17, "r", Vector3(0.0, 0.72, 0.42), Vector3(1.0, 0, 0)], [0.30, "r", Vector3(0.04, 0.30, 0.30), Vector3(0.3, 0, 0)], [0.44, "h"]],
				"pelvis": [[-0.2, O, O], [0.0, Vector3(0, -0.02, -0.02), Vector3(-0.08, 0, 0)], [0.14, Vector3(0, 0.02, -0.05), Vector3(-0.24, 0, 0)], [0.44, O, O]],
				"chest": [[-0.2, O], [0.0, Vector3(0.10, 0, 0)], [0.16, Vector3(-0.34, 0, 0)], [0.32, Vector3(-0.24, 0.2, 0)], [0.6, O]]},
			"tip": "Back + jump while juggling. Hook it back over your own head, turn and take it on the other side."},
	]


# --- category C: advanced juggling ----------------------------------------------------------
func _aerial() -> Array:
	var wide := [[-0.15, Vector3(0.30, -0.34, 0.10)], [0.05, Vector3(0.38, -0.21, 0.02)], [0.26, Vector3(0.40, -0.12, 0.10)], [0.5, Vector3(0.30, -0.34, 0.10)]]
	var lean_back := [[-0.1, O], [0.10, Vector3(-0.20, 0, 0.05)], [0.28, Vector3(-0.12, 0, 0)], [0.42, O]]
	return [
		{"id": &"crossover", "title": "Crossover", "category": Trick.Category.AERIAL, "difficulty": 2, "points": 90, "button": "trick", "direction": "N",
			"min_quality": 1,
			"tip": "Strike, then the other leg jumps over the ball to the inside."},
		{"id": &"hop_the_world", "title": "Hop the World", "category": Trick.Category.AERIAL, "difficulty": 3, "points": 150, "tier": 1, "button": "trick", "direction": "F",
			"min_quality": 1,
			"tip": "Forward + trick. Strike with one foot; the other hops a full circle around the ball."},
		{"id": &"around_the_world", "title": "Around the World", "category": Trick.Category.AERIAL, "difficulty": 2, "points": 120, "button": "trick", "direction": "S",
			"min_quality": 1,
			"tip": "Side + trick. The striking foot sweeps around the ball, outside first, before it drops."},
		{"id": &"reverse_around_the_world", "title": "Reverse Around the World", "category": Trick.Category.AERIAL, "difficulty": 3, "points": 140, "tier": 1, "button": "trick", "direction": "B",
			"min_quality": 1,
			"tip": "Back + trick. Same circle, inside first."},
		{"id": &"air_elastico", "title": "Air Elastico", "category": Trick.Category.AERIAL, "difficulty": 3, "points": 160, "tier": 1, "button": "trick", "control": true, "direction": "N",
			"ball": Trick.Ball.AIR, "meet": Vector3(0.02, 0.40, 0.38), "min_quality": 1,
			"events": [{"t": 0.0, "do": "launch", "apex": 0.10, "to": Vector3(0.22, 0.42, 0.40)}, {"t": 0.24, "do": "launch", "apex": 0.62, "to": Vector3(-0.05, FOOT.y, FOOT.z)}],
			"duration": 0.52, "recover": 0.42,
			"keys": {"foot": [[-0.18, "s"], [-0.08, "c", Vector3(-0.10, -0.18, -0.06), Vector3(0.2, -0.2, -0.4), &"outside"], [0.0, "c", Vector3(-0.05, -0.10, 0), Vector3(0.25, -0.25, -0.5), &"outside"],
					[0.08, "b", Vector3(-0.01, -0.13, 0), Vector3(0.25, -0.1, -0.2)], [0.16, "b", Vector3(0.09, -0.13, -0.01), Vector3(0.2, 0.2, 0.4), &"inside"], [0.24, "b", Vector3(0.05, -0.10, 0), Vector3(0.2, 0.3, 0.6), &"inside"],
					[0.31, "c", Vector3(-0.02, 0.02, 0.0), Vector3(0.2, 0.2, 0.4), &"inside"], [0.40, "r", Vector3(0.02, 0.10, 0.18), O], [0.52, "h"]],
				"chest": [[-0.1, O], [0.0, Vector3(0, 0.1, 0.12)], [0.24, Vector3(-0.05, -0.12, -0.12)], [0.45, O]], "hand": wide, "hand2": wide},
			"tip": "Outside of the boot nudges the ball away, the inside snaps it back before it drops."},
		{"id": &"touzani", "title": "Touzani-Style Combo", "category": Trick.Category.AERIAL, "difficulty": 4, "points": 230, "tier": 2, "button": "trick", "control": true, "direction": "F",
			"min_quality": 2,
			"tip": "A full circle with the striking foot, then the other leg crosses over, all in one drop."},
		{"id": &"behind_the_leg", "title": "Behind the Leg", "category": Trick.Category.AERIAL, "difficulty": 3, "points": 150, "tier": 1, "button": "trick", "control": true, "direction": "B",
			"ball": Trick.Ball.AIR, "meet": FOOT, "reach": 0.7, "min_quality": 1, "events": [{"t": 0.0, "do": "launch", "apex": 0.38, "to": Vector3(-0.36, 0.23, -0.02)}, {"t": 0.02, "until": 0.58, "do": "slide", "v": O}, {"t": 0.58, "do": "launch", "apex": 0.84, "to": Vector3(-0.02, FOOT.y, FOOT.z)}],
			"duration": 0.96, "recover": 0.86,
			"keys": {"foot": _strike(&"inside", Vector3(0.15, 0.5, 0.8), Vector3(0.03, -0.108, 0.0)) + [[0.07, "c", Vector3(-0.06, -0.03, 0.0), Vector3(0.2, 0.4, 0.6), &"inside"], [0.22, "r", Vector3(0.10, 0.16, -0.12), Vector3(-0.3, 0, 0)], [0.38, "r", Vector3(-0.04, 0.10, -0.34), Vector3(-0.4, -0.7, 0)],
					[0.50, "r", Vector3(-0.18, 0.02, -0.22), Vector3(-0.1, -1.1, 0)], [0.58, "b", Vector3(0.0, -0.110, 0.0), Vector3(0.2, -1.1, 0)], [0.65, "r", Vector3(-0.32, 0.20, -0.12), Vector3(0.25, -1.1, 0)], [0.78, "r", Vector3(-0.06, 0.10, -0.32), Vector3(-0.3, -0.5, 0)], [0.94, "h"]],
				"pelvis": [[-0.1, O, O], [0.2, Vector3(-0.02, -0.03, 0.0), O], [0.54, Vector3(-0.03, -0.09, 0.05), Vector3(0.12, 0.45, 0.05)], [0.94, O, O]],
				"chest": [[-0.1, O], [0.2, Vector3(0.05, 0.05, 0)], [0.54, Vector3(0.12, -0.40, -0.22)], [0.94, O]], "hand": [[0.1, Vector3(0.30, -0.34, 0.10)], [0.5, Vector3(0.36, -0.22, 0.14)], [0.94, Vector3(0.30, -0.34, 0.10)]], "hand2": [[0.1, Vector3(0.30, -0.34, 0.10)], [0.5, Vector3(0.36, -0.22, -0.12)], [0.94, Vector3(0.30, -0.34, 0.10)]]},
			"tip": "Pass the ball across to the far side, then reach round behind the standing leg and lift it from there."},
		{"id": &"double_around_the_world", "title": "Double Around the World", "category": Trick.Category.AERIAL, "difficulty": 5, "points": 320, "tier": 3, "button": "trick", "control": true, "direction": "S",
			"min_quality": 2,
			"tip": "Two full circles in one drop. Needs a clean strike."},
	]


# --- under the ball: captured movement of the whole body ------------------------------------------------
## Kicked up high, the body does something else, and the ball comes down in front of wherever that ends.
func _show() -> Array:
	var out := []
	for t: Array in [
		[&"jump_spin", "Jump 360", 2, 150, 0, "O", false, "a circle", "Jump and turn once round before the ball is back."],
		[&"high_backflip", "Back Flip", 5, 420, 3, "F", false, "up", "The one everybody films. Kick it straight up, tuck, and look for the ball as you land."],
		[&"side_flip", "Side Flip", 5, 380, 2, "S", false, "left or right", "Over the shoulder to the side you draw."],
		[&"butterfly", "Butterfly", 4, 300, 1, "FS", false, "up and to the side", "Flat in the air, both legs sweeping round behind you."],
		[&"tornado_kick", "Tornado Kick", 3, 240, 0, "BS", false, "down and to the side", "Jump off one leg, spin, and the other one cuts through the air."],
		[&"l_kick", "L-Kick", 3, 220, 0, "B", false, "down", "Down on one hand, legs up, back on your feet. Straight from breaking."],
		[&"pirouette", "Pirouette", 1, 90, 0, "O", true, "a circle", "A turn on the ball of the foot. The easiest way to look busy under a high ball."],
		[&"handspring", "Headspring", 4, 330, 2, "F", true, "up", "Hands and head down, legs over, forward under the ball."],
		[&"cartwheel", "Cartwheel", 3, 230, 1, "S", true, "left or right", "Over on the hands while the ball is up."],
		[&"b_twist", "Jump Twist", 5, 450, 3, "FS", true, "up and to the side", "Kick up, turn over in the air, land low and spin out of it."],
		[&"split_leap", "Split Leap", 2, 160, 0, "BS", true, "down and to the side", "One long jump with the legs apart."],
		[&"roll", "Forward Roll", 3, 200, 1, "B", true, "down", "Over the shoulders and up again before the ball lands."],
	]:
		var lib := MotionPlayer.LIBRARY
		var span: PackedInt32Array = lib.clips[t[0]]
		var way := lib.path(t[0])
		var lasts := Trick.CLIP_START + (span[1] - 1) / MotionLibrary.FPS
		var to := Vector3(way.x, 0, way.y) + Basis(Vector3.UP, way.z) * Vector3(0.0, FOOT.y, FOOT.z)
		out.append({"id": t[0], "clip": t[0], "clip_at": Trick.CLIP_START, "title": t[1], "category": Trick.Category.SHOW, "difficulty": t[2], "points": t[3], "tier": t[4], "direction": t[5], "control": t[6], "draw": "Draw %s" % t[7], "tip": t[8],
			"button": "jump", "drawn": true, "ball": Trick.Ball.AIR, "meet": FOOT, "duration": lasts, "recover": lasts - 0.10,
			"events": [{"t": 0.0, "do": "launch", "apex": 9.81 * (lasts + 0.16) ** 2 / 8.0, "to": to}],
			"keys": {"foot": _strike() + [[0.10, "c", Vector3(0, 0.10, 0.03), Vector3(0.40, 0, 0)], [0.22, "r", Vector3(0.0, 0.12, 0.30), Vector3(0.1, 0, 0)]], "chest": [[-0.2, O], [0.0, Vector3(0.10, 0, 0)], [0.12, O]]}})
	return out


# --- category E: body freestyle ------------------------------------------------------------------
func _body() -> Array:
	var arms_out := [[-0.2, Vector3(0.30, -0.34, 0.10)], [0.0, Vector3(0.35, -0.25, 0.02)], [0.4, Vector3(0.30, -0.34, 0.10)]]
	var open_wide := [[-0.2, Vector3(0.30, -0.34, 0.10)], [0.05, Vector3(0.40, -0.20, -0.20)], [99.0, Vector3(0.40, -0.20, -0.20)]]  # well away from the ball
	var balance := [[-0.2, Vector3(0.30, -0.34, 0.10)], [0.05, Vector3(0.38, -0.21, 0.06)], [99.0, Vector3(0.38, -0.21, 0.06)]]
	var knee_up := Vector3(0.0, 0.46, 0.33)
	return [
		{"id": &"thigh_juggle", "title": "Thigh Juggle", "category": Trick.Category.BODY, "points": 20, "button": "touch", "direction": "*", "part": &"thigh",
			"ball": Trick.Ball.AIR, "meet": Vector3(0.08, 0.975, 0.315), "events": [{"t": 0.0, "do": "launch", "apex": 0.46, "to": Vector3(-0.04, 0.975, 0.315)}],
			"duration": 0.36, "recover": 0.24,
			"keys": {"foot": [[-0.20, "s"], [-0.06, "r", knee_up + Vector3(0, -0.10, -0.03), Vector3(-0.3, 0, 0)], [0.0, "r", knee_up, Vector3(-0.35, 0, 0)], [0.06, "r", knee_up + Vector3(0, 0.04, 0), Vector3(-0.35, 0, 0)], [0.20, "r", Vector3(0.02, 0.18, 0.20), O], [0.36, "h"]],
				"chest": [[-0.2, O], [0.0, Vector3(-0.08, 0, 0)], [0.3, O]], "hand": arms_out, "hand2": arms_out},
			"tip": "Tap when the ball is level with your thigh. It needs a higher touch first: hold the button or use High Pop."},
		{"id": &"chest_control", "title": "Chest Control", "category": Trick.Category.BODY, "difficulty": 2, "points": 35, "button": "touch", "direction": "*", "part": &"chest",
			"ball": Trick.Ball.AIR, "meet": Vector3(0.0, 1.36, 0.19), "events": [{"t": 0.0, "do": "launch", "apex": 0.12, "to": Vector3(0.0, FOOT.y, FOOT.z)}],
			"duration": 0.40, "recover": 0.22,
			"keys": {"pelvis": [[-0.2, O, O], [0.0, Vector3(0, -0.06, 0.05), Vector3(-0.12, 0, 0)], [0.4, O, O]],
				"chest": [[-0.2, O], [-0.03, Vector3(-0.38, 0, 0)], [0.08, Vector3(-0.24, 0, 0)], [0.4, O]], "hand": arms_out, "hand2": arms_out},
			"tip": "Tap when the ball is level with your chest; it cushions down to your feet."},
		{"id": &"head_juggle", "title": "Header", "category": Trick.Category.BODY, "difficulty": 2, "points": 30, "button": "touch", "direction": "*", "part": &"head",
			"ball": Trick.Ball.AIR, "meet": Vector3(0.0, 1.85, 0.0), "events": [{"t": 0.0, "do": "launch", "apex": 0.42, "to": Vector3(0.0, 1.85, 0.02)}],
			"duration": 0.34, "recover": 0.22,
			"keys": {"pelvis": [[-0.2, O, O], [-0.09, Vector3(0, -0.08, 0), O], [0.02, Vector3(0, 0.02, 0.0), O], [0.34, O, O]],
				"chest": [[-0.2, O], [-0.09, Vector3(-0.12, 0, 0)], [0.02, Vector3(0.06, 0, 0)], [0.34, O]], "hand": arms_out, "hand2": arms_out},
			"tip": "Tap just before the ball reaches your forehead. Repeat for head juggling."},
		{"id": &"foot_stall", "title": "Foot Stall", "category": Trick.Category.BODY, "difficulty": 2, "points": 60, "button": "touch", "control": true, "direction": "*",
			"ball": Trick.Ball.AIR, "meet": Vector3(0.05, 0.36, 0.44), "min_quality": 1, "stall": true, "events": [{"t": 0.0, "do": "catch"}], "duration": 0.3, "recover": 0.3,
			"keys": {"foot": [[-0.18, "s"], [-0.07, "c", Vector3(0, -0.10, -0.06), Vector3(0.35, 0.05, 0)], [0.0, "b", Vector3(0, -0.113, -0.03), Vector3(0.55, 0.05, 0)], [99.0, "b", Vector3(0, -0.113, -0.03), Vector3(0.55, 0.05, 0)]],
				"hand": balance, "hand2": balance, "chest": [[-0.2, O], [0.1, Vector3(0.10, 0, 0)], [99.0, Vector3(0.10, 0, 0)]]},
			"tip": "Hold control and tap as the ball arrives. Steer against the drift to keep it on the boot."},
		{"id": &"thigh_stall", "title": "Thigh Stall", "category": Trick.Category.BODY, "difficulty": 2, "points": 70, "tier": 1, "button": "touch", "control": true, "direction": "*", "part": &"thigh",
			"ball": Trick.Ball.AIR, "meet": Vector3(0.077, 1.01, 0.305), "min_quality": 1, "stall": true, "events": [{"t": 0.0, "do": "catch"}], "duration": 0.3, "recover": 0.3,
			"keys": {"foot": [[-0.18, "s"], [-0.04, "r", knee_up + Vector3(0, 0.02, 0), Vector3(-0.3, 0, 0)], [0.08, "r", knee_up + Vector3(0, -0.02, 0), Vector3(-0.3, 0, 0)], [99.0, "r", knee_up + Vector3(0, -0.02, 0), Vector3(-0.3, 0, 0)]],
				"hand": balance, "hand2": balance, "chest": [[-0.2, O], [0.1, Vector3(-0.05, 0, 0)], [99.0, Vector3(-0.05, 0, 0)]]},
			"tip": "Control + tap at thigh height, then keep the balance."},
		{"id": &"chest_stall", "title": "Chest Stall", "category": Trick.Category.BODY, "difficulty": 3, "points": 110, "tier": 1, "button": "touch", "control": true, "direction": "*", "part": &"chest",
			"ball": Trick.Ball.AIR, "meet": Vector3(0.0, 1.35, 0.16), "min_quality": 1, "stall": true, "events": [{"t": 0.0, "do": "catch"}], "duration": 0.35, "recover": 0.35,
			"keys": {"pelvis": [[-0.2, O, O], [0.05, Vector3(0, -0.16, 0.20), Vector3(-0.58, 0, 0)], [99.0, Vector3(0, -0.16, 0.20), Vector3(-0.58, 0, 0)]],
				"chest": [[-0.2, O], [0.05, Vector3(-0.62, 0, 0)], [99.0, Vector3(-0.62, 0, 0)]], "hand": open_wide, "hand2": open_wide},
			"tip": "Control + tap at chest height. Lean right back and hold it there."},
		{"id": &"head_stall", "title": "Head Stall", "category": Trick.Category.BODY, "difficulty": 4, "points": 170, "tier": 2, "button": "touch", "control": true, "direction": "*", "part": &"head",
			"ball": Trick.Ball.AIR, "meet": Vector3(0.0, 1.857, 0.0), "min_quality": 2, "stall": true, "events": [{"t": 0.0, "do": "catch"}], "duration": 0.35, "recover": 0.35,
			"keys": {"pelvis": [[-0.2, O, O], [0.0, Vector3(0, -0.04, 0), O], [0.1, Vector3(0, -0.07, 0), O], [99.0, Vector3(0, -0.07, 0), O]],
				"chest": [[-0.2, O], [0.05, Vector3(-0.06, 0, 0)], [99.0, Vector3(-0.06, 0, 0)]], "hand": balance, "hand2": balance},
			"tip": "Control + tap at head height with great timing. The balance is twitchy."},
		{"id": &"neck_stall", "title": "Neck Stall", "category": Trick.Category.BODY, "difficulty": 4, "points": 190, "tier": 2, "button": "touch", "control": true, "direction": "B", "part": &"neck",
			"ball": Trick.Ball.AIR, "meet": Vector3(0.0, 1.42, 0.08), "lead": 0.26, "min_quality": 1, "stall": true, "events": [{"t": 0.0, "do": "catch"}], "duration": 0.4, "recover": 0.4,
			"keys": {"pelvis": [[-0.26, O, O], [-0.09, Vector3(0, -0.12, -0.14), Vector3(0.66, 0, 0)], [0.1, Vector3(0, -0.14, -0.16), Vector3(0.72, 0, 0)], [99.0, Vector3(0, -0.14, -0.16), Vector3(0.72, 0, 0)]],
				"chest": [[-0.26, O], [-0.09, Vector3(0.58, 0, 0)], [0.1, Vector3(0.62, 0, 0)], [99.0, Vector3(0.62, 0, 0)]], "hand": balance, "hand2": balance},
			"tip": "Control + back + tap from a high ball. Duck under it and catch it on the back of the neck."},
		{"id": &"sole_stall", "title": "Sole Stall", "category": Trick.Category.BODY, "points": 15, "button": "touch", "control": true, "direction": "*",
			"ball": Trick.Ball.GROUND, "meet": Vector3(0.07, 0.11, 0.36), "reach": 0.8, "stall": true, "events": [{"t": 0.14, "do": "catch"}], "duration": 0.25, "recover": 0.18,
			"keys": {"foot": [[0.0, "s"], [0.08, "b", Vector3(0, 0.19, -0.04), Vector3(0.1, 0.05, 0), &"sole"], [0.14, "b", Vector3(0, 0.112, 0), Vector3(-0.1, 0.05, 0), &"sole"], [99.0, "b", Vector3(0, 0.112, 0), Vector3(-0.1, 0.05, 0), &"sole"]]},
			"tip": "Control + tap with the ball on the ground. The safest way to finish a combo."},
	]


# --- category D: ground to air ----------------------------------------------------------------------
func _flicks() -> Array:
	return [
		{"id": &"toe_flick", "title": "Toe Flick-Up", "category": Trick.Category.FLICK, "points": 40, "button": "jump", "direction": "N", "meet": Vector3(0.06, 0.11, 0.63),
			"events": [{"t": 0.10, "until": 0.21, "do": "roll", "v": Vector3(0, 0, -1.0)}, {"t": 0.21, "until": 0.31, "do": "roll", "v": Vector3(0, 0, -0.1)}, {"t": 0.32, "do": "launch", "apex": 0.86, "to": Vector3(-0.02, FOOT.y, FOOT.z)}],
			"duration": 0.56, "recover": 0.42,
			"keys": {"foot": [[0.0, "s"], [0.10, "b", Vector3(0, 0.112, 0.0), Vector3(-0.05, 0, 0), &"sole"], [0.20, "b", Vector3(0, 0.112, 0.01), Vector3(-0.1, 0, 0), &"sole"], [0.265, "b", Vector3(0, -0.055, -0.16), Vector3(-0.10, 0, 0), &"toe"], [0.32, "b", Vector3(0, -0.105, -0.02), Vector3(0.10, 0, 0), &"toe"], [0.38, "b", Vector3(0, -0.17, -0.02), Vector3(0.35, 0, 0), &"toe"], [0.44, "r", Vector3(0.0, 0.14, 0.24), Vector3(0.1, 0, 0)], [0.56, "h"]],
				"pelvis": [[0.0, O, O], [0.12, Vector3(0, -0.03, 0.02), Vector3(-0.04, 0, 0)], [0.38, Vector3(0, 0, -0.03), Vector3(-0.10, 0, 0)], [0.56, O, O]],
				"chest": [[0.0, O], [0.2, Vector3(0.12, 0, 0)], [0.36, Vector3(-0.10, 0, 0)], [0.56, O]]},
			"tip": "Jump button with the ball at your feet. Pull it back, then lift it with the toes."},
		{"id": &"rainbow_flick", "title": "Rainbow Flick", "category": Trick.Category.FLICK, "difficulty": 4, "points": 180, "tier": 2, "button": "jump", "direction": "F", "meet": Vector3(-0.05, 0.11, 0.34),
			"events": [{"t": 0.0, "until": 0.50, "do": "slide", "v": Vector3(0, 0, 1.95)}, {"t": 0.20, "until": 0.37, "do": "roll", "v": Vector3(0.0, 2.0, 0.35)}, {"t": 0.33, "do": "hop", "v": 2.0},
			{"t": 0.50, "do": "launch", "apex": 1.65, "to": Vector3(0.0, FOOT.y, 2.7)}], "leaves": 0.50, "way_out": Vector3(0, 0, 1.5), "duration": 1.05, "recover": 0.85,
			"keys": {"other": [[0.0, "s"], [0.07, "b", Vector3(0.17, 0.10, 0.02), O], [0.15, "f", Vector3(0.07, 0.0, 0.47), O], [0.29, "f", Vector3(0.07, 0.0, 0.47), Vector3(-0.2, 0, 0)], [0.42, "b", Vector3(0, -0.18, -0.06), Vector3(-1.0, 0, 0), &"heel"], [0.50, "b", Vector3(0, -0.108, -0.03), Vector3(-1.25, 0, 0), &"heel"], [0.57, "r", Vector3(0.03, 0.58, -0.40), Vector3(-1.3, 0, 0)], [0.75, "h"]],
			"foot": [[0.0, "s"], [0.10, "b", Vector3(0.02, 0.0, -0.17), Vector3(-0.35, 0.2, 0)], [0.18, "b", Vector3(0.02, -0.02, -0.115), Vector3(-0.45, 0.2, 0)], [0.36, "b", Vector3(0.0, -0.07, -0.09), Vector3(-0.35, 0.1, 0)], [0.43, "r", Vector3(0.02, 0.18, -0.16), Vector3(-0.5, 0, 0)], [0.53, "r", Vector3(0.02, 0.10, 0.12), Vector3(-0.3, 0, 0)], [0.64, "r", Vector3(0.02, 0.02, 0.22), O], [0.75, "h"]],
			"pelvis": [[0.0, O, O], [0.25, Vector3(0, 0.03, -0.04), O], [0.50, Vector3(0, 0.02, 0.0), Vector3(0.10, 0, 0)], [0.70, O, O]],
			"chest": [[0.0, O], [0.25, Vector3(0.0, 0.18, 0)], [0.50, Vector3(0.10, 0.12, 0)], [0.70, O]],
			"hand": [[0.0, Vector3(0.24, -0.40, 0.08)], [0.30, Vector3(0.22, -0.34, 0.20)], [0.52, Vector3(0.26, -0.28, 0.10)], [0.75, Vector3(0.24, -0.40, 0.08)]], "hand2": [[0.0, Vector3(0.24, -0.40, 0.08)], [0.30, Vector3(0.26, -0.26, 0.22)], [0.52, Vector3(0.28, -0.24, 0.02)], [0.75, Vector3(0.24, -0.40, 0.08)]]},
				"tip": "Forward + jump. Step past the ball, roll it up the back of your leg and heel it over your head."},
		{"id": &"drag_scoop", "title": "Drag-Back Scoop", "category": Trick.Category.FLICK, "difficulty": 2, "points": 60, "button": "jump", "direction": "B", "meet": Vector3(0.05, 0.11, 0.58),
			"events": [{"t": 0.10, "until": 0.30, "do": "roll", "v": Vector3(0, 0, -1.9)}, {"t": 0.10, "until": 0.40, "do": "slide", "v": Vector3(0, 0, -1.9)}, {"t": 0.42, "do": "launch", "apex": 1.05, "to": Vector3(-0.02, FOOT.y, FOOT.z)}],
			"duration": 0.66, "recover": 0.52,
			"keys": {"foot": [[0.0, "s"], [0.10, "b", Vector3(0, 0.112, 0.02), Vector3(-0.05, 0, 0), &"sole"], [0.29, "b", Vector3(0, 0.112, 0.0), Vector3(0.0, 0, 0), &"sole"], [0.36, "b", Vector3(0.0, -0.075, -0.17), Vector3(-0.05, 0, 0), &"toe"], [0.42, "b", Vector3(0, -0.108, 0.0), Vector3(0.15, 0, 0), &"toe"], [0.49, "r", Vector3(0.0, 0.26, 0.54), Vector3(0.5, 0, 0)], [0.66, "h"]],
				"pelvis": [[0.0, O, O], [0.28, Vector3(0, -0.05, -0.03), O], [0.48, Vector3(0, 0, -0.04), Vector3(-0.12, 0, 0)], [0.66, O, O]],
				"chest": [[0.0, O], [0.3, Vector3(0.18, 0, 0)], [0.48, Vector3(-0.14, 0, 0)], [0.66, O]]},
			"tip": "Back + jump. A long drag towards you turns into a scoop with the laces."},
		{"id": &"side_scoop", "title": "Side Scoop", "category": Trick.Category.FLICK, "difficulty": 2, "points": 55, "button": "jump", "direction": "S", "meet": Vector3(0.10, 0.11, 0.46),
			"events": [{"t": 0.12, "until": 0.25, "do": "roll", "v": Vector3(-1.0, 0, 0.1)}, {"t": 0.31, "do": "launch", "apex": 0.95, "to": Vector3(-0.10, FOOT.y, FOOT.z)}],
			"duration": 0.56, "recover": 0.44,
			"keys": {"foot": [[0.0, "s"], [0.06, "b", Vector3(0.22, 0.02, -0.04), Vector3(0, 0.5, 0.1), &"inside"], [0.12, "b", Vector3(0.115, -0.03, 0), Vector3(0, 0.5, 0.1), &"inside"], [0.24, "b", Vector3(0.10, -0.055, 0), Vector3(0, 0.5, 0.35), &"inside"], [0.31, "b", Vector3(0.05, -0.10, 0), Vector3(0.1, 0.5, 0.9), &"inside"], [0.39, "r", Vector3(-0.12, 0.34, 0.40), Vector3(0.1, 0.5, 0.9)], [0.56, "h"]],
				"pelvis": [[0.0, O, O], [0.28, Vector3(-0.05, -0.05, 0), Vector3(0, -0.15, -0.08)], [0.56, O, O]],
				"chest": [[0.0, O], [0.28, Vector3(0.12, 0.15, 0.10)], [0.56, O]]},
			"tip": "Side + jump. The inside of the boot rolls the ball across and lifts it."},
		{"id": &"hop_flick", "title": "Two-Foot Hop Flick", "category": Trick.Category.FLICK, "difficulty": 3, "points": 95, "tier": 1, "button": "jump", "control": true, "direction": "N", "meet": Vector3(0.0, 0.11, 0.20),
			"events": [{"t": 0.0, "until": 0.10, "do": "slide", "v": Vector3(0, 0, 1.0)}, {"t": 0.18, "do": "hop", "v": 2.6}, {"t": 0.18, "until": 0.39, "do": "roll", "v": Vector3(0, 2.2, 1.0)}, {"t": 0.40, "do": "launch", "apex": 0.55, "to": Vector3(0.0, FOOT.y, FOOT.z)}],
			"duration": 0.72, "recover": 0.62,
			"keys": {"foot": [[0.0, "s"], [0.08, "b", Vector3(0.16, -0.02, 0), O, &"inside"], [0.14, "b", Vector3(0.105, -0.03, 0), O, &"inside"], [0.30, "b", Vector3(0.105, -0.03, 0), Vector3(-0.15, 0, 0.1), &"inside"], [0.40, "b", Vector3(0.10, -0.05, 0), Vector3(0.45, 0.1, 0.2), &"inside"], [0.48, "r", Vector3(0.17, 0.36, 0.28), Vector3(0.3, 0.1, 0)], [0.72, "h"]],
				"other": [[0.0, "s"], [0.08, "b", Vector3(0.16, -0.02, 0), O, &"inside"], [0.14, "b", Vector3(0.105, -0.03, 0), O, &"inside"], [0.30, "b", Vector3(0.105, -0.03, 0), Vector3(-0.15, 0, 0.1), &"inside"], [0.40, "b", Vector3(0.10, -0.05, 0), Vector3(0.45, 0.1, 0.2), &"inside"], [0.48, "r", Vector3(0.17, 0.36, 0.28), Vector3(0.3, 0.1, 0)], [0.72, "h"]],
				"pelvis": [[0.0, O, O], [0.15, Vector3(0, -0.16, 0), Vector3(0.25, 0, 0)], [0.32, Vector3(0, 0.02, -0.02), O], [0.42, Vector3(0, 0, -0.06), Vector3(-0.20, 0, 0)], [0.72, O, O]],
				"chest": [[0.0, O], [0.15, Vector3(0.20, 0, 0)], [0.40, Vector3(0.12, 0, 0)], [0.72, O]],
				"hand": [[0.0, Vector3(0.30, -0.34, 0.10)], [0.14, Vector3(0.32, -0.30, -0.22)], [0.36, Vector3(0.34, -0.16, 0.24)], [0.72, Vector3(0.30, -0.34, 0.10)]], "hand2": [[0.0, Vector3(0.30, -0.34, 0.10)], [0.14, Vector3(0.32, -0.30, -0.22)], [0.36, Vector3(0.34, -0.16, 0.24)], [0.72, Vector3(0.30, -0.34, 0.10)]]},
			"tip": "Control + jump. Clamp the ball between your boots, hop, and let go at the top."},
		{"id": &"stomp_pop", "title": "Stomp Pop", "category": Trick.Category.FLICK, "difficulty": 3, "points": 90, "tier": 1, "button": "jump", "control": true, "direction": "B", "meet": Vector3(0.05, 0.11, 0.52),
			"events": [{"t": 0.24, "do": "launch", "apex": 0.98, "to": Vector3(-0.02, FOOT.y, FOOT.z)}],
			"duration": 0.50, "recover": 0.38,
			"keys": {"foot": [[0.0, "s"], [0.13, "b", Vector3(0.0, 0.34, -0.06), Vector3(0.15, 0, 0), &"sole"], [0.215, "b", Vector3(0, 0.10, -0.045), Vector3(-0.30, 0, 0), &"sole"], [0.28, "r", Vector3(0.10, 0.05, 0.22), Vector3(-0.1, 0.1, 0)], [0.38, "r", Vector3(0.10, 0.04, 0.12), O], [0.50, "h"]],
				"pelvis": [[0.0, O, O], [0.13, Vector3(0, 0.03, 0), O], [0.24, Vector3(0, -0.05, 0.03), O], [0.50, O, O]],
				"chest": [[0.0, O], [0.13, Vector3(-0.05, 0, 0)], [0.24, Vector3(0.2, 0, 0)], [0.5, O]]},
			"tip": "Control + back + jump. Stamp on the ball and it springs up out of the squeeze."},
		{"id": &"roll_flick", "title": "Running Roll Flick", "category": Trick.Category.FLICK, "difficulty": 3, "points": 100, "tier": 1, "button": "jump", "control": true, "direction": "F", "meet": Vector3(0.05, 0.11, 0.52),
			"events": [{"t": 0.0, "until": 0.50, "do": "slide", "v": Vector3(0, 0, 1.6)}, {"t": 0.08, "until": 0.34, "do": "roll", "v": Vector3(0, 0, 1.75)}, {"t": 0.34, "do": "launch", "apex": 1.0, "to": Vector3(-0.02, FOOT.y, 1.05)}],
			"duration": 0.60, "recover": 0.46,
			"keys": {"foot": [[0.0, "s"], [0.08, "b", Vector3(0, 0.112, -0.02), Vector3(-0.1, 0, 0), &"sole"], [0.19, "b", Vector3(0, 0.112, 0.01), Vector3(-0.15, 0, 0), &"sole"], [0.27, "b", Vector3(0.0, -0.07, -0.18), Vector3(-0.05, 0, 0), &"toe"], [0.34, "b", Vector3(0, -0.108, 0.0), Vector3(0.15, 0, 0), &"toe"], [0.41, "r", Vector3(0.0, 0.32, 0.52), Vector3(0.5, 0, 0)], [0.60, "h"]],
				"pelvis": [[0.0, O, O], [0.40, Vector3(0, 0, -0.03), Vector3(-0.10, 0, 0)], [0.60, O, O]],
				"chest": [[0.0, O], [0.2, Vector3(0.12, 0, 0)], [0.40, Vector3(-0.10, 0, 0)], [0.60, O]]},
			"tip": "Control + forward + jump. Roll the ball on while moving and lift it into stride."},
		{"id": &"sombrero_flick", "title": "Sombrero Flick", "category": Trick.Category.FLICK, "difficulty": 3, "points": 150, "button": "jump", "direction": "FS", "meet": Vector3(0.12, 0.11, 0.42),
			"events": [{"t": 0.10, "until": 0.36, "do": "roll", "v": Vector3(-1.15, 0, 0.25)}, {"t": 0.10, "until": 0.40, "do": "slide", "v": Vector3(0, 0, 0.35)}, {"t": 0.46, "do": "launch", "apex": 2.05, "to": Vector3(0.0, FOOT.y, 2.9)}],
			"leaves": 0.46, "way_out": Vector3(0, 0, 2.4), "duration": 0.95, "recover": 0.80,
			"keys": {"foot": [[0.0, "s"], [0.09, "b", Vector3(0, 0.112, 0.0), Vector3(-0.05, 0, 0), &"sole"], [0.26, "b", Vector3(0.03, 0.108, 0.0), Vector3(-0.05, 0, 0.1), &"sole"], [0.33, "b", Vector3(0.10, 0.09, 0.06), Vector3(-0.1, 0, 0), &"sole"], [0.41, "f", Vector3(-0.02, 0.0, 0.40), Vector3(0, 0.1, 0)], [0.60, "f", Vector3(-0.02, 0.0, 0.40), Vector3(-0.3, 0.1, 0)], [0.80, "h"]],
				"other": [[0.0, "s"], [0.24, "s"], [0.33, "r", Vector3(0.16, 0.12, -0.16), Vector3(-0.5, 0.1, 0)], [0.40, "b", Vector3(0.0, -0.075, -0.20), Vector3(-0.05, 0, 0), &"toe"], [0.46, "b", Vector3(0, -0.105, -0.01), Vector3(0.12, 0, 0), &"toe"], [0.51, "r", Vector3(0.12, 0.22, 0.64), Vector3(0.45, 0, 0)], [0.60, "r", Vector3(0.12, 0.20, 0.50), Vector3(0.25, 0, 0)], [0.80, "h"]],
				"pelvis": [[0.0, O, O], [0.22, Vector3(0.03, -0.05, 0), Vector3(0, 0.12, 0)], [0.46, Vector3(-0.02, -0.06, -0.03), Vector3(-0.10, -0.10, 0)], [0.80, O, O]],
				"chest": [[0.0, O], [0.24, Vector3(0.20, -0.10, 0)], [0.46, Vector3(0.10, 0.12, 0)], [0.56, Vector3(-0.08, 0.10, 0)], [0.80, O]],
				"hand": [[0.0, Vector3(0.28, -0.36, 0.10)], [0.44, Vector3(0.40, -0.20, 0.16)], [0.80, Vector3(0.28, -0.36, 0.10)]], "hand2": [[0.0, Vector3(0.28, -0.36, 0.10)], [0.44, Vector3(0.42, -0.18, -0.10)], [0.80, Vector3(0.28, -0.36, 0.10)]]},
			"tip": "Forward-side + jump. The sole rolls it across, the other foot chips it dry over the defender, and you go round and take it."},
		{"id": &"overhead_flick", "title": "Overhead Flick", "category": Trick.Category.FLICK, "difficulty": 3, "points": 130, "button": "jump", "direction": "BS", "meet": Vector3(0.05, 0.11, 0.62),
			"events": [{"t": 0.05, "until": 0.29, "do": "slide", "v": Vector3(0, 0, -0.35)}, {"t": 0.30, "do": "launch", "apex": 2.7, "to": Vector3(0.10, FOOT.y, -1.3)}, {"t": 0.64, "until": 1.17, "do": "turn", "yaw": 180.0}],
			"duration": 1.20, "recover": 0.98,
			"keys": {"foot": [[0.0, "s"], [0.10, "r", Vector3(0.12, 0.06, 0.06), Vector3(-0.3, 0, 0)], [0.21, "b", Vector3(0, -0.085, -0.19), Vector3(-0.08, 0, 0), &"toe"], [0.30, "b", Vector3(0, -0.108, 0.02), Vector3(0.16, 0, 0), &"toe"], [0.38, "r", Vector3(0.02, 0.52, 0.66), Vector3(0.85, 0, 0)], [0.46, "r", Vector3(0.02, 0.72, 0.52), Vector3(1.0, 0, 0)], [0.60, "r", Vector3(0.04, 0.26, 0.30), Vector3(0.3, 0, 0)], [0.72, "h"]],
				"pelvis": [[0.0, O, O], [0.24, Vector3(0, -0.07, 0.02), Vector3(-0.04, 0, 0)], [0.42, Vector3(0, 0.02, -0.05), Vector3(-0.26, 0, 0)], [0.70, O, O]],
				"chest": [[0.0, O], [0.22, Vector3(0.22, 0, 0)], [0.44, Vector3(-0.32, 0, 0)], [0.66, Vector3(-0.24, 0.15, 0)], [0.95, O]],
				"hand": [[0.0, Vector3(0.28, -0.36, 0.10)], [0.40, Vector3(0.42, -0.14, 0.14)], [0.95, Vector3(0.28, -0.36, 0.10)]], "hand2": [[0.0, Vector3(0.28, -0.36, 0.10)], [0.40, Vector3(0.44, -0.12, 0.08)], [0.95, Vector3(0.28, -0.36, 0.10)]]},
			"tip": "Back-side + jump. Toes under the ball, scoop and lift it over your own head, then turn round and take it."},
	]


# --- shots: the end of a combo --------------------------------------------------------------------------
func _shots() -> Array:
	var rest := Vector3(0.28, -0.36, 0.10)
	return [
		{"id": &"volley", "title": "Volley", "category": Trick.Category.SHOT, "difficulty": 2, "points": 120, "button": "shoot", "direction": "N",
			"ball": Trick.Ball.AIR, "meet": Vector3(0.12, 0.46, 0.58), "lead": 0.22, "events": [{"t": 0.0, "do": "volley"}], "duration": 0.62, "recover": 0.46,
			"keys": {"foot": [[-0.34, "s"], [-0.20, "r", Vector3(0.20, 0.28, -0.38), Vector3(-1.3, 0.25, 0)], [-0.11, "r", Vector3(0.22, 0.48, -0.40), Vector3(-1.9, 0.2, 0)], [-0.05, "r", Vector3(0.20, 0.44, -0.02), Vector3(-1.3, 0.2, 0)], [0.0, "c", Vector3(0, -0.03, -0.112), Vector3(-0.50, 0.15, 0)],
					[0.06, "r", Vector3(0.13, 0.60, 0.74), Vector3(-0.15, 0.1, 0)], [0.15, "r", Vector3(0.02, 0.86, 0.76), Vector3(0.3, 0, 0)], [0.28, "r", Vector3(-0.03, 0.56, 0.60), Vector3(0.2, 0, 0)], [0.42, "r", Vector3(0.02, 0.14, 0.34), O], [0.62, "h"]],
				"pelvis": [[-0.34, O, O], [-0.14, Vector3(-0.03, -0.05, -0.01), Vector3(0.04, 0.32, 0.02)], [0.0, Vector3(-0.04, -0.05, 0.03), Vector3(-0.24, 0.06, 0.12)], [0.15, Vector3(-0.04, 0.0, 0.04), Vector3(-0.32, -0.14, 0.10)], [0.40, Vector3(0, -0.02, 0.02), Vector3(-0.05, -0.1, 0)], [0.62, O, O]],
				"chest": [[-0.34, O], [-0.14, Vector3(-0.06, -0.18, 0.10)], [0.0, Vector3(0.30, 0.05, 0.06)], [0.15, Vector3(0.36, 0.30, 0)], [0.36, Vector3(0.16, 0.18, 0)], [0.62, O]],
				"hand": [[-0.34, rest], [-0.14, Vector3(0.26, -0.10, 0.26)], [0.05, Vector3(0.30, -0.34, -0.10)], [0.20, Vector3(0.28, -0.38, -0.26)], [0.62, rest]], "hand2": [[-0.34, rest], [-0.14, Vector3(0.48, -0.06, -0.12)], [0.02, Vector3(0.40, -0.20, 0.16)], [0.16, Vector3(0.12, -0.26, 0.32)], [0.62, rest]]},
			"tip": "Shoot while the ball is up. You wait under it by yourself; press as it comes down past your thigh and it goes where you want it."},
		{"id": &"half_volley", "title": "Half Volley", "category": Trick.Category.SHOT, "difficulty": 3, "points": 140, "button": "shoot", "direction": "N",
			"ball": Trick.Ball.AIR, "meet": Vector3(0.18, 0.17, 0.32), "lead": 0.18, "events": [{"t": 0.0, "do": "volley"}], "duration": 0.60, "recover": 0.44,
			"keys": {"foot": [[-0.28, "s"], [-0.16, "r", Vector3(0.20, 0.32, -0.42), Vector3(-1.4, 0.3, 0)], [-0.09, "r", Vector3(0.26, 0.44, -0.46), Vector3(-1.9, 0.2, 0.2)], [-0.045, "r", Vector3(0.28, 0.26, -0.16), Vector3(-1.2, 0.3, 0)], [0.0, "c", Vector3(0, -0.02, -0.112), Vector3(-0.60, 0.25, 0)],
					[0.06, "r", Vector3(0.20, 0.20, 0.58), Vector3(-0.3, 0.2, 0)], [0.14, "r", Vector3(0.08, 0.48, 0.74), Vector3(0.1, 0, 0)], [0.27, "r", Vector3(0.0, 0.36, 0.52), Vector3(0.1, 0, 0)], [0.60, "h"]],
				"pelvis": [[-0.28, O, O], [-0.10, Vector3(-0.04, -0.06, 0.01), Vector3(0.0, 0.32, -0.16)], [0.0, Vector3(-0.05, -0.10, 0.04), Vector3(-0.20, 0.08, 0.0)], [0.14, Vector3(-0.04, -0.05, 0.05), Vector3(-0.26, -0.12, 0.10)], [0.60, O, O]],
				"chest": [[-0.28, O], [-0.10, Vector3(0.02, -0.10, 0.28)], [0.0, Vector3(0.34, 0.05, 0.14)], [0.14, Vector3(0.40, 0.32, 0.02)], [0.60, O]],
				"hand": [[-0.28, rest], [-0.10, Vector3(0.24, -0.14, 0.28)], [0.08, Vector3(0.26, -0.40, -0.06)], [0.60, rest]], "hand2": [[-0.28, rest], [-0.10, Vector3(0.50, -0.08, -0.10)], [0.0, Vector3(0.34, -0.28, 0.16)], [0.14, Vector3(0.02, -0.28, 0.34)], [0.60, rest]]},
			"tip": "Shoot late, just before the ball is down. Hit as it leaves the floor, with the knee over it."},
		{"id": &"side_volley", "title": "Side Volley", "category": Trick.Category.SHOT, "difficulty": 4, "points": 220, "button": "shoot", "direction": "S",
			"ball": Trick.Ball.AIR, "meet": Vector3(0.52, 0.94, 0.46), "lead": 0.27, "events": [{"t": 0.0, "do": "volley"}], "duration": 0.70, "recover": 0.54,
			"keys": {"foot": [[-0.42, "s"], [-0.28, "r", Vector3(0.30, 0.34, -0.30), Vector3(-0.9, 0.6, -0.4)], [-0.16, "r", Vector3(0.44, 0.76, -0.44), Vector3(-0.9, 1.4, -1.1)], [-0.07, "r", Vector3(0.64, 0.90, -0.06), Vector3(-0.3, 1.4, -1.35)], [0.0, "c", Vector3(0, 0, -0.112), Vector3(-0.10, 1.05, -1.4)],
					[0.07, "r", Vector3(0.22, 0.94, 0.80), Vector3(0, 0.4, -1.3)], [0.16, "r", Vector3(-0.18, 0.74, 0.72), Vector3(0.1, -0.1, -0.9)], [0.32, "r", Vector3(-0.08, 0.30, 0.48), Vector3(0, -0.1, -0.3)], [0.44, "r", Vector3(0.04, 0.06, 0.28), O], [0.70, "h"]],
				"pelvis": [[-0.42, O, O], [-0.18, Vector3(-0.07, -0.05, 0), Vector3(0, 0.85, 0.42)], [0.0, Vector3(-0.12, 0.0, 0), Vector3(0, 0.35, 0.78)], [0.12, Vector3(-0.10, -0.02, 0.02), Vector3(0, -0.30, 0.55)], [0.34, Vector3(-0.03, -0.05, 0), Vector3(0, -0.25, 0.12)], [0.70, O, O]],
				"chest": [[-0.42, O], [-0.18, Vector3(0, -0.30, 0.25)], [0.0, Vector3(0.05, 0.20, 0.35)], [0.14, Vector3(0.12, 0.25, 0.20)], [0.60, O]],
				"hand": [[-0.42, rest], [-0.18, Vector3(0.38, 0.02, 0.22)], [0.10, Vector3(0.44, 0.0, -0.22)], [0.60, rest]], "hand2": [[-0.42, rest], [-0.18, Vector3(0.50, -0.10, -0.08)], [0.10, Vector3(0.46, -0.16, 0.18)], [0.60, rest]]},
			"tip": "Side + shoot while the ball is up. Lean away from it on the standing leg and swing round flat at hip height."},
		{"id": &"bicycle_kick", "clip": &"bicycle_kick", "clip_at": -0.566, "title": "Bicycle Kick", "category": Trick.Category.SHOT, "difficulty": 5, "points": 500, "button": "shoot", "direction": "B", "backwards": true,
			"ball": Trick.Ball.AIR, "meet": Vector3(0.09, 1.76, 0.34), "lead": 0.566, "reach": 0.7, "events": [{"t": 0.0, "do": "volley"}], "duration": 1.36, "recover": 1.15,
			"tip": "Back + shoot while the ball is up. Fall back, one leg goes up, the other kicks it over your head. A ball that is too low is flicked up first."},
		{"id": &"power_header", "title": "Power Header", "category": Trick.Category.SHOT, "difficulty": 2, "points": 110, "button": "shoot", "control": true, "direction": "*", "part": &"head",
			"ball": Trick.Ball.AIR, "meet": Vector3(0.0, 1.70, 0.25), "lead": 0.22, "events": [{"t": 0.0, "do": "volley"}], "duration": 0.55, "recover": 0.40,
			"keys": {"foot": [[-0.32, "s"], [0.55, "s"]], "pelvis": [[-0.32, O, O], [-0.13, Vector3(0, -0.07, -0.07), Vector3(0.16, 0, 0)], [0.0, Vector3(0, 0.02, 0.04), Vector3(-0.04, 0, 0)], [0.13, Vector3(0, -0.05, 0.05), Vector3(0.10, 0, 0)], [0.55, O, O]],
				"chest": [[-0.32, O], [-0.13, Vector3(-0.45, 0, 0)], [0.0, Vector3(0.20, 0, 0)], [0.10, Vector3(0.52, 0, 0)], [0.55, O]],
				"hand": [[-0.32, rest], [-0.13, Vector3(0.34, -0.06, 0.26)], [0.04, Vector3(0.36, -0.28, -0.14)], [0.55, rest]], "hand2": [[-0.32, rest], [-0.13, Vector3(0.34, -0.06, 0.26)], [0.04, Vector3(0.36, -0.28, -0.14)], [0.55, rest]]},
			"tip": "Control + shoot while the ball is up. Bend back like a bow and nod it down hard."},
		{"id": &"rabona_shot", "title": "Rabona", "category": Trick.Category.SHOT, "difficulty": 4, "points": 180, "tier": 1, "button": "shoot", "control": true, "direction": "N", "meet": Vector3(-0.27, 0.11, 0.16), "reach": 0.9,
			"events": [{"t": 0.36, "do": "strike", "power": 0.75}], "duration": 0.74, "recover": 0.56,
			"keys": {"foot": [[0.0, "s"], [0.13, "r", Vector3(0.22, 0.30, -0.44), Vector3(-0.8, 0.1, 0)], [0.25, "r", Vector3(0.02, 0.16, -0.38), Vector3(-0.5, -0.5, 0)], [0.36, "b", Vector3(0.05, -0.02, -0.105), Vector3(0.0, -0.8, 0), &"toe"], [0.44, "r", Vector3(-0.30, 0.20, 0.10), Vector3(0.1, -0.8, 0)], [0.54, "r", Vector3(-0.16, 0.16, -0.10), Vector3(0, -0.4, 0)], [0.74, "h"]],
				"pelvis": [[0.0, O, O], [0.16, Vector3(-0.04, -0.04, 0), Vector3(0, 0.25, 0.08)], [0.36, Vector3(-0.05, -0.07, 0.03), Vector3(-0.10, -0.30, 0.10)], [0.74, O, O]],
				"chest": [[0.0, O], [0.14, Vector3(-0.06, 0.25, 0)], [0.36, Vector3(0.12, 0.35, 0.18)], [0.62, O]], "hand": [[0.0, rest], [0.34, Vector3(0.46, -0.10, 0.10)], [0.66, rest]], "hand2": [[0.0, rest], [0.16, Vector3(0.44, -0.12, 0.20)], [0.36, Vector3(0.48, -0.06, -0.14)], [0.66, rest]]},
			"tip": "Control + shoot. The kicking leg swings round behind the standing one."},
		{"id": &"backheel", "title": "Backheel", "category": Trick.Category.SHOT, "difficulty": 2, "points": 70, "button": "shoot", "control": true, "direction": "B", "backwards": true, "meet": Vector3(0.12, 0.11, 0.24), "reach": 0.8,
			"events": [{"t": 0.30, "do": "strike", "power": 0.3}], "duration": 0.62, "recover": 0.44,
			"keys": {"foot": [[0.0, "s"], [0.10, "b", Vector3(0.02, 0.20, 0.02), Vector3(-0.1, 0, 0)], [0.20, "b", Vector3(0.0, 0.10, 0.27), Vector3(0.2, 0, 0), &"heel"], [0.30, "b", Vector3(0.0, -0.01, 0.112), Vector3(0.1, 0, 0), &"heel"], [0.37, "r", Vector3(0.12, 0.20, -0.26), Vector3(-0.7, 0, 0)], [0.46, "r", Vector3(0.12, 0.24, -0.34), Vector3(-0.9, 0, 0)], [0.62, "h"]],
				"chest": [[0.0, O], [0.20, Vector3(0.06, 0, 0)], [0.34, Vector3(0.22, -0.15, 0)], [0.62, O]]},
			"tip": "Control + back + shoot. Step over the ball and heel it behind you."},
	]


# --- category A: ground tricks ----------------------------------------------------------------------------
func _ground() -> Array:
	return [
		{"id": &"quick_stepover", "title": "Reverse Stepover", "points": 30, "direction": "O", "drawn": true, "draw": "Draw a second circle the same way", "meet": Vector3(0, 0.11, 0.17), "events": [], "duration": 0.60, "recover": 0.36,
			"keys": {"foot": [[0.0, "s"], [0.07, "b", Vector3(0.24, 0.07, -0.10), Vector3(-0.3, 0.1, 0), &"ankle"], [0.13, "b", Vector3(0.25, 0.05, 0.12), Vector3(0.1, 0.1, 0), &"ankle"], [0.18, "b", Vector3(0.10, 0.05, 0.24), Vector3(0.15, -0.2, 0), &"ankle"], [0.23, "b", Vector3(-0.10, 0.05, 0.22), Vector3(0.15, -0.4, 0), &"ankle"], [0.28, "b", Vector3(-0.21, 0.04, 0.08), Vector3(0.05, -0.2, 0), &"ankle"], [0.34, "f", Vector3(-0.20, 0.0, 0.14), Vector3(0, 0.0, 0)], [0.44, "f", Vector3(-0.20, 0.0, 0.14), Vector3(-0.1, 0.0, 0)], [0.60, "h"]], "other": BESIDE + [[0.40, "f", Vector3(0.38, 0.0, -0.04), Vector3(-0.1, 0.1, 0)], [0.58, "h"]]},
				"tip": "The rare one: from the outside in. The foot comes down between the ball and the standing leg."},
		{"id": &"quick_scissors", "title": "Quick Scissors", "points": 30, "direction": "O", "drawn": true, "draw": "Draw a circle", "meet": Vector3(0, 0.11, 0.17), "events": [], "duration": 0.62, "recover": 0.38,
			"keys": {"foot": AROUND + [[0.37, "f", Vector3(0.40, 0.0, 0.17), Vector3(0, 0.25, 0)], [0.48, "f", Vector3(0.40, 0.0, 0.17), Vector3(0, 0.25, 0)], [0.62, "h"]], "other": BESIDE + [[0.44, "f", Vector3(0.38, 0.0, -0.04), Vector3(-0.1, 0.1, 0)], [0.60, "h"]]},
				"tip": "One circle, one trip round the ball, and it stays where it is. The feet take turns by themselves. Draw as many as you like, then swipe the way out."},
		{"id": &"step_and_go", "title": "Step and Go", "difficulty": 2, "points": 70, "direction": "N", "follows": [&"quick_stepover", &"quick_scissors"], "meet": Vector3(0, 0.11, 0.17), "events": [{"t": 0.0, "until": 0.22, "do": "roll", "v": Vector3(0, 0, 0.6)}, {"t": 0.0, "until": 0.18, "do": "slide", "v": Vector3(0, 0, 0.6)}, {"t": 0.23, "do": "push", "v": Vector3(2.4, 0, 2.6)}], "duration": 0.44, "recover": 0.30,
			"keys": {"foot": [[0.0, "s"]] + _later(CUT_AWAY, -0.35), "other": [[0.0, "s"], [0.23, "s"], [0.39, "r", Vector3(0.12, 0.14, -0.42), Vector3(-0.8, 0.1, 0)]]},
				"tip": "After any circle round the ball: tap, and the outside of the other boot takes it away past them."},
		{"id": &"sole_circle", "title": "Sole Circle", "difficulty": 2, "points": 55, "direction": "O", "control": true, "drawn": true, "draw": "Mod + draw a circle", "meet": Vector3(0.08, 0.11, 0.36),
			"events": [{"t": 0.09, "until": 0.21, "do": "roll", "v": Vector3(1.5, 0, 0.3)}, {"t": 0.21, "until": 0.33, "do": "roll", "v": Vector3(-0.3, 0, 1.5)}, {"t": 0.33, "until": 0.45, "do": "roll", "v": Vector3(-1.5, 0, -0.3)}, {"t": 0.45, "until": 0.57, "do": "roll", "v": Vector3(0.3, 0, -1.5)}, {"t": 0.57, "until": 0.60, "do": "roll", "v": O}], "duration": 0.72, "recover": 0.60,
			"keys": {"foot": [[0.0, "s"], [0.08, "b", Vector3(0, 0.112, 0.0), Vector3(-0.05, 0, 0), &"sole"], [0.58, "b", Vector3(0, 0.112, 0.0), Vector3(-0.05, 0, 0), &"sole"], [0.72, "h"]],
				"pelvis": [[0.0, O, O], [0.21, Vector3(0.02, -0.06, 0), Vector3(0.04, -0.12, 0.05)], [0.39, Vector3(-0.03, -0.07, 0.03), Vector3(0.10, 0.0, 0)], [0.55, Vector3(-0.05, -0.06, 0), Vector3(0.04, 0.12, -0.05)], [0.72, O, O]],
				"chest": [[0.0, O], [0.21, Vector3(0.10, -0.12, -0.08)], [0.45, Vector3(0.16, 0.10, 0.08)], [0.72, O]]},
			"tip": "The sole leads the ball once round without leaving it."},
		{"id": &"hocus_pocus", "title": "Hocus Pocus", "difficulty": 4, "points": 165, "tier": 1, "direction": "O", "control": true, "drawn": true, "draw": "Mod + draw a circle the other way round", "meet": Vector3(0.10, 0.11, 0.26),
			"events": [{"t": 0.10, "until": 0.26, "do": "roll", "v": Vector3(-0.15, 0, -2.7)}, {"t": 0.26, "until": 0.41, "do": "roll", "v": Vector3(-1.85, 0, -0.1)}, {"t": 0.45, "do": "push", "v": Vector3(-0.6, 0, 2.0)}], "duration": 0.74, "recover": 0.58,
			"keys": {"foot": [[0.0, "s"], [0.06, "b", Vector3(0.10, 0.03, 0.15), Vector3(0, 0.5, 0), &"inside"], [0.10, "b", Vector3(0.05, -0.03, 0.10), Vector3(0, 0.5, 0), &"inside"], [0.26, "b", Vector3(0.09, -0.02, 0.07), Vector3(-0.1, 0.4, 0.1), &"inside"], [0.36, "b", Vector3(0.112, -0.02, 0.0), Vector3(-0.1, 0.3, 0.1), &"inside"], [0.41, "b", Vector3(0.10, 0.0, -0.09), Vector3(-0.1, 0.3, 0), &"outside"], [0.45, "b", Vector3(0.04, -0.03, -0.10), Vector3(-0.1, 0.3, 0), &"outside"], [0.52, "b", Vector3(0.03, -0.02, -0.16), Vector3(-0.1, 0.3, 0), &"outside"], [0.74, "h"]],
				"chest": [[0.0, O], [0.26, Vector3(0.18, -0.20, 0.10)], [0.45, Vector3(0.20, -0.30, 0.12)], [0.74, O]]},
			"tip": "The inside pulls it behind your standing leg, the outside sends it off on the other side."},
		{"id": &"stepover", "title": "Stepover", "points": 45, "direction": "N", "again": 0.38, "meet": Vector3(0, 0.11, 0.42), "events": [{"t": 0.0, "until": 0.57, "do": "roll", "v": Vector3(0, 0, 1.2)}, {"t": 0.0, "until": 0.16, "do": "slide", "v": Vector3(0, 0, 2.6)}, {"t": 0.16, "until": 0.54, "do": "slide", "v": Vector3(0, 0, 1.2)}, {"t": 0.58, "do": "push", "v": Vector3(-2.0, 0, 2.8)}], "duration": 0.80, "recover": 0.64,
			"keys": {"foot": AROUND + [[0.37, "f", Vector3(0.34, 0.0, 0.92), Vector3(0, 0.25, 0)]] + _drive(0.58, Vector3(0.34, 0.0, 0.92)), "other": BESIDE_ON_THE_MOVE + CUT_AWAY},
				"tip": "Trick button with the ball on the ground. Round the front from the inside out, land wide, and the other boot takes it away. Press again as the foot lands for a second one."},
		{"id": &"double_stepover", "title": "Double Stepover", "difficulty": 2, "points": 85, "direction": "N", "follows": [&"stepover"], "again": 0.38, "meet": Vector3(0, 0.11, 0.17), "events": [{"t": 0.0, "until": 0.57, "do": "roll", "v": Vector3(0, 0, 1.2)}, {"t": 0.0, "until": 0.54, "do": "slide", "v": Vector3(0, 0, 1.2)}, {"t": 0.58, "do": "push", "v": Vector3(-2.3, 0, 3.0)}], "duration": 0.80, "recover": 0.64,
			"keys": {"foot": AROUND + [[0.37, "f", Vector3(0.34, 0.0, 0.67), Vector3(0, 0.25, 0)]] + _drive(0.58, Vector3(0.34, 0.0, 0.67)), "other": [[0.0, "s"], [0.10, "f", Vector3(0.32, 0.0, 0.24), Vector3(0.1, 0.1, 0)], [0.36, "f", Vector3(0.32, 0.0, 0.24), Vector3(-0.3, 0.1, 0)]] + CUT_AWAY},
				"tip": "Press trick again as the first foot lands. The other one answers before the ball goes anywhere."},
		{"id": &"scissors", "title": "Scissors", "points": 50, "direction": "F", "again": 0.40, "meet": Vector3(0, 0.11, 0.42), "events": [{"t": 0.0, "until": 0.57, "do": "roll", "v": Vector3(0, 0, 1.0)}, {"t": 0.0, "until": 0.16, "do": "slide", "v": Vector3(0, 0, 2.4)}, {"t": 0.16, "until": 0.40, "do": "slide", "v": Vector3(0.2, 0, 0.9)}, {"t": 0.40, "until": 0.56, "do": "slide", "v": Vector3(-0.3, 0, 1.0)}, {"t": 0.58, "do": "push", "v": Vector3(-3.0, 0, 2.2)}], "duration": 0.86, "recover": 0.68,
			"keys": {"foot": AROUND + [[0.39, "f", Vector3(0.50, 0.0, 0.84), Vector3(0, 0.3, 0)]] + _drive(0.58, Vector3(0.50, 0.0, 0.84)), "other": BESIDE_ON_THE_MOVE + CUT_AWAY,
				"pelvis": [[0.16, O, O], [0.44, Vector3(0.06, -0.05, 0), Vector3(0, 0, 0.05)], [0.62, O, O]], "chest": [[0.16, O], [0.42, Vector3(0.05, 0, 0.16)], [0.58, Vector3(0.05, 0, -0.05)], [0.74, O]]},
				"tip": "Forward + trick. The big one: a wide leg, the whole body goes with it, and the other boot cuts the ball the opposite way."},
		{"id": &"drag_back", "title": "Drag-Back", "points": 45, "direction": "B", "meet": Vector3(0.08, 0.11, 0.42), "events": [{"t": 0.09, "until": 0.35, "do": "roll", "v": Vector3(0.05, 0, -2.3)}, {"t": 0.36, "do": "push", "v": Vector3(0.5, 0, -2.2)}], "duration": 0.72, "recover": 0.56,
			"keys": {"foot": [[0.0, "s"], [0.08, "b", Vector3(0, 0.113, 0.03), Vector3(-0.05, 0, 0), &"sole"], [0.24, "b", Vector3(0, 0.113, 0.02), Vector3(0.0, 0.1, 0), &"sole"], [0.34, "b", Vector3(0, 0.12, 0.05), Vector3(-0.3, 0.3, 0), &"sole"], [0.44, "r", Vector3(0.16, 0.06, -0.20), Vector3(-0.3, 0.6, 0)], [0.60, "h"]],
			"chest": [[0.0, O], [0.20, Vector3(0.10, 0.15, 0)], [0.36, Vector3(0.05, 0.5, 0)], [0.60, O]]},
				"tip": "Back + trick. Sole on top, pull it behind you and turn with it."},
		{"id": &"roulette", "title": "Roulette", "difficulty": 3, "points": 120, "tier": 1, "direction": "N", "follows": [&"drag_back"], "meet": Vector3(0.06, 0.11, 0.42), "reach": 0.7, "events": [{"t": 0.0, "until": 0.12, "do": "roll", "v": Vector3(0, 0, 1.0)}, {"t": 0.12, "until": 0.36, "do": "roll", "v": Vector3(0, 0, -0.3)}, {"t": 0.38, "until": 0.66, "do": "roll", "v": Vector3(-0.3, 0, 2.0)}, {"t": 0.0, "until": 0.12, "do": "slide", "v": Vector3(-0.4, 0, 2.2)}, {"t": 0.12, "until": 0.38, "do": "slide", "v": Vector3(-0.7, 0, 1.3)}, {"t": 0.38, "until": 0.68, "do": "slide", "v": Vector3(0.1, 0, 1.7)}, {"t": 0.1, "until": 0.76, "do": "turn", "yaw": -360.0}, {"t": 0.67, "do": "push", "v": Vector3(-0.3, 0, 2.7)}], "duration": 0.92, "recover": 0.80,
			"keys": {"foot": [[0.0, "s"], [0.06, "b", Vector3(0, 0.18, -0.02), Vector3(-0.05, 0, 0), &"sole"], [0.12, "b", Vector3(0, 0.113, 0.0), Vector3(-0.05, 0, 0), &"sole"], [0.29, "b", Vector3(0, 0.113, 0.0), Vector3(-0.1, 0.9, 0), &"sole"], [0.38, "f", Vector3(-0.40, 0.0, 0.66), Vector3(0, -2.7, 0)], [0.60, "f", Vector3(-0.40, 0.0, 0.66), Vector3(-0.2, -4.4, 0)], [0.72, "r", Vector3(0.14, 0.10, 0.10), Vector3(-0.2, 0, 0)], [0.80, "r", Vector3(0.15, 0.0, 0.36), Vector3(0.15, 0, 0)]], "other": [[0.0, "s"], [0.06, "f", Vector3(0.18, 0.05, 0.28), Vector3(-0.1, 0.2, 0)], [0.11, "f", Vector3(0.22, 0.0, 0.46), Vector3(0, 0.3, 0)], [0.29, "f", Vector3(0.22, 0.0, 0.46), Vector3(-0.2, 1.7, 0)], [0.34, "r", Vector3(0.20, 0.16, 0.06), Vector3(-0.1, 0.1, 0)], [0.39, "b", Vector3(0, 0.113, 0.0), Vector3(0, 0, 0), &"sole"], [0.62, "b", Vector3(0, 0.113, 0.0), Vector3(0, 0.4, 0), &"sole"], [0.68, "b", Vector3(0, 0.14, -0.03), Vector3(0.1, 0.3, 0), &"sole"], [0.78, "r", Vector3(0.13, 0.05, -0.20), Vector3(-0.4, 0.1, 0)]],
				"chest": [[0.0, O], [0.16, Vector3(0.05, -0.30, 0)], [0.60, Vector3(0.05, -0.25, 0)], [0.80, O]]},
				"tip": "Press trick again as a drag-back ends. Sole on top, turn your back over the ball, other sole takes it on: all the way round."},
		{"id": &"ball_roll", "title": "Ball Roll", "points": 40, "direction": "S", "again": 0.36, "meet": Vector3(0.10, 0.11, 0.42), "events": [{"t": 0.0, "until": 0.1, "do": "roll", "v": Vector3(0, 0, 1.0)}, {"t": 0.1, "until": 0.32, "do": "roll", "v": Vector3(-1.9, 0, 0.8)}, {"t": 0.32, "until": 0.43, "do": "roll", "v": Vector3(-0.5, 0, 1.0)}, {"t": 0.0, "until": 0.1, "do": "slide", "v": Vector3(0, 0, 1.8)}, {"t": 0.1, "until": 0.34, "do": "slide", "v": Vector3(-0.9, 0, 1.1)}, {"t": 0.34, "until": 0.41, "do": "slide", "v": Vector3(-0.3, 0, 1.3)}, {"t": 0.45, "do": "push", "v": Vector3(-0.3, 0, 3.0)}], "duration": 0.68, "recover": 0.52,
			"keys": {"foot": [[0.0, "s"], [0.05, "b", Vector3(0.06, 0.17, -0.02), Vector3(-0.1, 0.1, 0), &"sole"], [0.10, "b", Vector3(0.05, 0.113, 0), Vector3(-0.05, 0.1, 0), &"sole"], [0.29, "b", Vector3(-0.06, 0.112, 0), Vector3(0, -0.1, 0.1), &"sole"], [0.38, "f", Vector3(-0.18, 0.0, 0.56), Vector3(0, 0.1, 0)]] + _drive(0.45, Vector3(-0.18, 0.0, 0.56)), "other": [[0.0, "s"], [0.05, "f", Vector3(0.24, 0.04, 0.14), Vector3(-0.1, 0.1, 0)], [0.09, "f", Vector3(0.28, 0.0, 0.24), Vector3(0, 0.1, 0)], [0.24, "f", Vector3(0.28, 0.0, 0.24), Vector3(-0.3, 0.1, 0)], [0.33, "r", Vector3(0.28, 0.05, 0.06), Vector3(-0.1, 0.2, 0)], [0.40, "b", Vector3(0.15, 0.01, -0.08), Vector3(0, 0.5, 0.1), &"inside"], [0.45, "b", Vector3(0.055, -0.01, -0.096), Vector3(0, 0.75, 0.1), &"inside"], [0.50, "b", Vector3(0.05, 0.01, -0.10), Vector3(0, 0.75, 0.1), &"inside"], [0.61, "r", Vector3(0.16, 0.0, 0.40), Vector3(0.15, 0, 0)]]},
				"tip": "Side + trick. The sole rolls the ball across your body and the other foot takes it on."},
		{"id": &"body_feint", "title": "Body Feint", "points": 40, "direction": "FS", "again": 0.28, "meet": Vector3(0, 0.11, 0.42), "events": [{"t": 0.0, "until": 0.45, "do": "roll", "v": Vector3(0, 0, 1.1)}, {"t": 0.0, "until": 0.14, "do": "slide", "v": Vector3(0.3, 0, 2.4)}, {"t": 0.14, "until": 0.28, "do": "slide", "v": Vector3(0.6, 0, 1.1)}, {"t": 0.28, "until": 0.42, "do": "slide", "v": Vector3(-0.2, 0, 1.1)}, {"t": 0.46, "do": "push", "v": Vector3(-2.2, 0, 2.8)}], "duration": 0.68, "recover": 0.52,
			"keys": {"foot": [[0.0, "s"], [0.06, "s"], [0.13, "r", Vector3(0.22, 0.10, 0.08), Vector3(-0.2, 0.1, 0)], [0.22, "f", Vector3(0.48, 0.0, 0.76), Vector3(0, 0.3, 0)]] + _drive(0.46, Vector3(0.48, 0.0, 0.76)), "other": [[0.0, "s"], [0.05, "f", Vector3(0.15, 0.05, 0.22), Vector3(-0.1, 0.1, 0)], [0.10, "f", Vector3(0.18, 0.0, 0.40), Vector3(0.0, 0.1, 0)], [0.27, "f", Vector3(0.18, 0.0, 0.40), Vector3(-0.4, 0.1, 0)]] + _later(CUT_AWAY, -0.12),
				"pelvis": [[0.05, O, O], [0.25, Vector3(0.05, -0.05, 0), Vector3(0, 0, 0.06)], [0.42, O, O]], "chest": [[0.05, O], [0.24, Vector3(0.04, -0.10, 0.26)], [0.40, Vector3(0, 0, -0.08)], [0.56, O]]},
				"tip": "Forward-side + trick. Plant wide, drop the shoulder over it, then leave the other way with the outside of the other boot."},
		{"id": &"v_cut", "title": "V-Cut", "difficulty": 2, "points": 65, "direction": "BS", "meet": Vector3(0.06, 0.11, 0.46), "events": [{"t": 0.1, "until": 0.27, "do": "roll", "v": Vector3(-0.05, 0, -1.7)}, {"t": 0.1, "until": 0.3, "do": "slide", "v": Vector3(0, 0, -0.4)}, {"t": 0.37, "do": "push", "v": Vector3(-2.6, 0, 2.8)}], "duration": 0.60, "recover": 0.44,
			"keys": {"foot": [[0.0, "s"], [0.05, "b", Vector3(0, 0.17, 0.0), Vector3(-0.05, 0, 0), &"sole"], [0.10, "b", Vector3(0, 0.113, 0.03), Vector3(-0.05, 0, 0), &"sole"], [0.25, "b", Vector3(0, 0.113, 0.0), Vector3(0.05, 0.1, 0), &"sole"], [0.31, "b", Vector3(0.16, 0.05, -0.06), Vector3(0, 0.5, 0.1), &"inside"]] + _inside(0.37, 0.6).slice(1), "other": [[0.0, "s"], [0.35, "s"]] + _step(0.37).slice(1),
				"chest": [[0.0, O], [0.24, Vector3(0.10, 0.12, 0.08)], [0.40, Vector3(0.05, -0.10, -0.08)], [0.56, O]]},
				"tip": "Back-side + trick. The sole pulls it back, then the inside of the same boot opens the other side of the V."},
		{"id": &"toe_taps", "title": "Toe Taps", "points": 45, "control": true, "direction": "N", "meet": Vector3(0.0, 0.11, 0.25), "events": [{"t": 0.0, "until": 0.62, "do": "roll", "v": O}], "duration": 0.70, "recover": 0.58,
			"keys": {"foot": [[0.0, "s"], [0.08, "b", Vector3(0.02, 0.118, 0), Vector3(-0.15, 0, 0), &"sole"], [0.17, "r", Vector3(0.0, 0.05, 0.06), Vector3(-0.2, 0, 0)], [0.24, "r", Vector3(0.0, 0.0, 0.04), O], [0.34, "b", Vector3(0.02, 0.118, 0), Vector3(-0.15, 0, 0), &"sole"], [0.44, "r", Vector3(0.0, 0.04, 0.06), Vector3(-0.2, 0, 0)], [0.54, "h"]],
				"other": [[0.10, "s"], [0.21, "b", Vector3(0.02, 0.118, 0), Vector3(-0.15, 0, 0), &"sole"], [0.31, "r", Vector3(0.0, 0.05, 0.06), Vector3(-0.2, 0, 0)], [0.38, "r", Vector3(0.0, 0.0, 0.04), O], [0.48, "b", Vector3(0.02, 0.118, 0), Vector3(-0.15, 0, 0), &"sole"], [0.58, "r", Vector3(0.0, 0.04, 0.06), Vector3(-0.2, 0, 0)], [0.70, "h"]],
				"pelvis": [[0.0, O, O], [0.10, Vector3(0, 0.02, 0), O], [0.21, Vector3(0, -0.01, 0), O], [0.34, Vector3(0, 0.02, 0), O], [0.48, Vector3(0, -0.01, 0), O], [0.70, O, O]]},
			"tip": "Control + trick. Quick alternating taps on top of the ball."},
		{"id": &"elastico", "title": "Elastico", "difficulty": 3, "points": 110, "control": true, "direction": "F", "meet": Vector3(0, 0.11, 0.42), "events": [{"t": 0.0, "until": 0.12, "do": "roll", "v": Vector3(0, 0, 1.2)}, {"t": 0.12, "until": 0.3, "do": "roll", "v": Vector3(2.3, 0, 1.0)}, {"t": 0.3, "until": 0.36, "do": "roll", "v": Vector3(0.8, 0, 0.9)}, {"t": 0.0, "until": 0.12, "do": "slide", "v": Vector3(0, 0, 2.4)}, {"t": 0.12, "until": 0.32, "do": "slide", "v": Vector3(0.9, 0, 1.1)}, {"t": 0.32, "until": 0.35, "do": "slide", "v": Vector3(0, 0, 1.1)}, {"t": 0.37, "do": "push", "v": Vector3(-3.0, 0, 2.3)}], "duration": 0.60, "recover": 0.44,
			"keys": {"foot": [[0.0, "s"], [0.06, "b", Vector3(-0.15, 0.04, -0.16), Vector3(-0.3, 0, 0), &"ankle"], [0.12, "b", Vector3(-0.112, -0.02, -0.03), Vector3(0, -0.25, 0), &"outside"], [0.29, "b", Vector3(-0.105, -0.015, -0.03), Vector3(0, -0.15, -0.1), &"outside"], [0.325, "b", Vector3(0.01, 0.13, -0.03), Vector3(0, 0.1, 0), &"sole"], [0.35, "b", Vector3(0.15, 0.02, -0.03), Vector3(0, 0.3, 0.1), &"inside"]] + _inside(0.37).slice(1), "other": [[0.0, "s"], [0.05, "f", Vector3(0.20, 0.05, 0.22), Vector3(-0.1, 0.1, 0)], [0.10, "f", Vector3(0.28, 0.0, 0.40), Vector3(0, 0.1, 0)]] + _step(0.37, Vector3(0.28, 0.0, 0.40)),
				"chest": [[0.08, O], [0.28, Vector3(0, 0, 0.20)], [0.40, Vector3(0, 0.15, -0.05)], [0.56, O]]},
				"tip": "Control + forward + trick. The outside carries it wide, the boot snaps round and the inside whips it back across."},
		{"id": &"reverse_elastico", "title": "Reverse Elastico", "difficulty": 4, "points": 135, "tier": 2, "control": true, "direction": "FS", "meet": Vector3(0.08, 0.11, 0.42), "events": [{"t": 0.0, "until": 0.1, "do": "roll", "v": Vector3(0, 0, 1.2)}, {"t": 0.1, "until": 0.26, "do": "roll", "v": Vector3(-2.3, 0, 1.0)}, {"t": 0.26, "until": 0.33, "do": "roll", "v": Vector3(-0.6, 0, 0.8)}, {"t": 0.0, "until": 0.12, "do": "slide", "v": Vector3(0, 0, 1.8)}, {"t": 0.12, "until": 0.3, "do": "slide", "v": Vector3(-0.7, 0, 1.0)}, {"t": 0.34, "do": "push", "v": Vector3(3.0, 0, 2.3)}], "duration": 0.58, "recover": 0.42,
			"keys": {"foot": [[0.0, "s"], [0.05, "b", Vector3(0.17, 0.02, -0.05), Vector3(0, 0.3, 0.1), &"inside"], [0.10, "b", Vector3(0.112, -0.01, -0.03), Vector3(0, 0.3, 0.1), &"inside"], [0.25, "b", Vector3(0.105, -0.01, -0.03), Vector3(0, 0.2, 0.1), &"inside"], [0.29, "b", Vector3(0.0, 0.13, -0.03), Vector3(0, 0, 0), &"sole"], [0.32, "b", Vector3(-0.15, 0.02, -0.04), Vector3(0, -0.2, 0), &"outside"]] + _outside(0.34).slice(1), "other": [[0.0, "s"], [0.05, "f", Vector3(0.26, 0.05, 0.10), Vector3(-0.1, 0.1, 0)], [0.10, "f", Vector3(0.36, 0.0, 0.20), Vector3(0, 0.1, 0)]] + _drive(0.34, Vector3(0.36, 0.0, 0.20)),
				"chest": [[0.08, O], [0.25, Vector3(0, 0, -0.18)], [0.38, Vector3(0, 0, 0.08)], [0.52, O]]},
				"tip": "Control + forward-side + trick. The inside pulls it across, the outside of the same boot flicks it back out."},
		{"id": &"la_croqueta", "title": "La Croqueta", "difficulty": 2, "points": 70, "control": true, "direction": "S", "again": 0.21, "meet": Vector3(0.06, 0.11, 0.42), "events": [{"t": 0.0, "until": 0.1, "do": "roll", "v": Vector3(0, 0, 1.3)}, {"t": 0.1, "until": 0.25, "do": "roll", "v": Vector3(-2.7, 0, 0.9)}, {"t": 0.0, "until": 0.1, "do": "slide", "v": Vector3(0, 0, 2.2)}, {"t": 0.1, "until": 0.25, "do": "slide", "v": Vector3(-1.5, 0, 1.3)}, {"t": 0.27, "do": "push", "v": Vector3(-0.5, 0, 3.3)}], "duration": 0.50, "recover": 0.36,
			"keys": {"foot": [[0.0, "s"], [0.05, "b", Vector3(0.17, 0.01, -0.02), Vector3(0, 0.2, 0.1), &"inside"], [0.10, "b", Vector3(0.112, -0.01, 0), Vector3(0, 0.15, 0.1), &"inside"], [0.13, "b", Vector3(0.12, 0.0, 0), Vector3(0, 0.15, 0.1), &"inside"], [0.20, "f", Vector3(-0.04, 0.0, 0.46), Vector3(0, 0.1, 0)]] + _drive(0.27, Vector3(-0.04, 0.0, 0.46)), "other": [[0.0, "s"], [0.08, "s"], [0.15, "r", Vector3(0.28, 0.05, 0.06), Vector3(-0.1, 0.2, 0)], [0.22, "b", Vector3(0.15, 0.01, -0.08), Vector3(0, 0.5, 0.1), &"inside"], [0.27, "b", Vector3(0.055, -0.01, -0.096), Vector3(0, 0.75, 0.1), &"inside"], [0.32, "b", Vector3(0.05, 0.01, -0.10), Vector3(0, 0.75, 0.1), &"inside"], [0.43, "r", Vector3(0.16, 0.0, 0.40), Vector3(0.15, 0, 0)]],
				"chest": [[0.05, O], [0.20, Vector3(0, 0, -0.12)], [0.40, O]]},
				"tip": "Control + side + trick. Inside to inside, both feet hop across with it, through the gap and gone."},
		{"id": &"cruyff_turn", "title": "Cruyff-Style Turn", "difficulty": 2, "points": 75, "control": true, "direction": "B", "meet": Vector3(0.16, 0.11, 0.42),
			"events": [{"t": 0.0, "until": 0.26, "do": "slide", "v": Vector3(0, 0, 1.7)}, {"t": 0.34, "do": "push", "v": Vector3(-1.7, 0, -2.0)}], "duration": 0.78, "recover": 0.60,
			"keys": {"foot": [[0.0, "s"], [0.14, "r", Vector3(0.18, 0.34, -0.42), Vector3(-0.8, 0.1, 0)], [0.26, "b", Vector3(0.16, 0.05, 0.08), Vector3(-0.15, -0.4, 0)], [0.34, "b", Vector3(0.075, -0.03, 0.085), Vector3(0, -0.8, 0), &"inside"], [0.42, "f", Vector3(-0.10, 0.05, 0.10), Vector3(0, -1.1, 0)], [0.60, "h"]],
			"other": [[0.0, "s"], [0.10, "f", Vector3(0.08, 0.09, 0.30), O], [0.18, "f", Vector3(0.08, 0.0, 0.46), O], [0.30, "f", Vector3(0.08, 0.0, 0.46), Vector3(0, 0.5, 0)], [0.42, "f", Vector3(0.08, 0.0, 0.46), Vector3(-0.2, 1.2, 0)], [0.60, "h"]],
			"chest": [[0.0, O], [0.14, Vector3(-0.05, 0.3, 0)], [0.34, Vector3(0.10, -0.45, -0.05)], [0.60, O]], "hand2": [[0.0, Vector3(0.36, -0.36, 0.08)], [0.14, Vector3(0.45, 0.05, 0.25)], [0.36, Vector3(0.42, -0.15, -0.10)], [0.60, Vector3(0.36, -0.36, 0.08)]]},
				"tip": "Control + back + trick. Shape to strike, then hook the ball behind your standing leg."},
		{"id": &"l_cut", "title": "L-Cut", "difficulty": 2, "points": 75, "tier": 1, "control": true, "direction": "BS", "meet": Vector3(0.02, 0.11, 0.42), "events": [{"t": 0.0, "until": 0.1, "do": "slide", "v": Vector3(0, 0, 1.4)}, {"t": 0.1, "until": 0.29, "do": "roll", "v": Vector3(0, 0, -2.2)}, {"t": 0.1, "until": 0.36, "do": "slide", "v": Vector3(0, 0, 0.2)}, {"t": 0.2, "until": 0.36, "do": "turn", "yaw": -40.0}, {"t": 0.38, "do": "push", "v": Vector3(-3.2, 0, -0.2)}], "duration": 0.62, "recover": 0.46,
			"keys": {"foot": [[0.0, "s"], [0.05, "b", Vector3(0, 0.17, 0.0), Vector3(-0.05, 0, 0), &"sole"], [0.10, "b", Vector3(0, 0.113, 0.03), Vector3(-0.05, 0, 0), &"sole"], [0.27, "b", Vector3(0, 0.113, 0.0), Vector3(0.05, 0.1, 0), &"sole"], [0.33, "b", Vector3(0.17, 0.03, 0.0), Vector3(0, 0.1, 0.1), &"inside"]] + _inside(0.38, 0.1).slice(1), "other": [[0.0, "s"], [0.05, "f", Vector3(0.18, 0.05, 0.20), Vector3(-0.1, 0.1, 0)], [0.10, "f", Vector3(0.24, 0.0, 0.36), Vector3(0, 0.1, 0)]] + _step(0.38, Vector3(0.24, 0.0, 0.36)),
				"chest": [[0.0, O], [0.26, Vector3(0.10, 0.15, 0.05)], [0.42, Vector3(0.05, -0.20, -0.08)], [0.58, O]]},
				"tip": "Control + back-side + trick. Pull it back, then the inside sends it square, behind the heel you stand on."},
		{"id": &"heel_chop", "title": "Heel Chop", "difficulty": 3, "points": 100, "tier": 1, "direction": "N", "follows": [&"scissors"], "meet": Vector3(0.06, 0.11, 0.30), "events": [{"t": 0.0, "until": 0.27, "do": "roll", "v": Vector3(0, 0, 1.3)}, {"t": 0.0, "until": 0.27, "do": "slide", "v": Vector3(0, 0, 2.5)}, {"t": 0.28, "do": "push", "v": Vector3(-3.2, 0, -0.4)}], "duration": 0.56, "recover": 0.40,
			"keys": {"foot": [[0.0, "s"], [0.10, "r", Vector3(0.20, 0.16, -0.10), Vector3(-0.3, 0.1, 0)], [0.20, "b", Vector3(0.22, 0.10, 0.07), Vector3(0.1, -0.2, 0.1), &"inside"], [0.28, "b", Vector3(0.110, 0.0, 0.04), Vector3(0.1, -0.5, 0.1), &"inside"], [0.33, "b", Vector3(0.10, 0.02, 0.04), Vector3(0.1, -0.6, 0.1), &"inside"], [0.44, "r", Vector3(0.22, 0.05, -0.26), Vector3(-0.4, 0.1, 0)]], "other": [[0.0, "s"], [0.08, "f", Vector3(0.10, 0.10, 0.50), Vector3(-0.1, 0, 0)], [0.17, "f", Vector3(0.18, 0.0, 0.98), Vector3(0.05, 0.1, 0)], [0.30, "f", Vector3(0.18, 0.0, 0.98), Vector3(-0.2, 0.5, 0)], [0.38, "r", Vector3(0.16, 0.08, 0.10), Vector3(-0.1, 0.3, 0)], [0.46, "r", Vector3(0.18, 0.0, 0.36), Vector3(0.15, 0.1, 0)]],
				"pelvis": [[0.0, O, O], [0.13, Vector3(0, 0.09, 0), Vector3(-0.05, 0.1, 0)], [0.28, Vector3(0, -0.02, 0), Vector3(0.05, -0.2, 0)], [0.50, O, O]], "chest": [[0.0, O], [0.14, Vector3(-0.05, 0.15, 0.05)], [0.28, Vector3(0.12, -0.35, -0.10)], [0.50, O]]},
				"tip": "Press trick again as the scissors leg lands. Hop past the ball and chop it behind you with the inside of the heel."},
		{"id": &"roll_stepover", "title": "Roll and Stepover", "difficulty": 2, "points": 80, "direction": "N", "follows": [&"ball_roll"], "meet": Vector3(0.10, 0.11, 0.38), "events": [{"t": 0.0, "until": 0.08, "do": "roll", "v": Vector3(0, 0, 1.0)}, {"t": 0.08, "until": 0.28, "do": "roll", "v": Vector3(-1.5, 0, 0.9)}, {"t": 0.28, "until": 0.71, "do": "roll", "v": Vector3(0, 0, 1.0)}, {"t": 0.0, "until": 0.1, "do": "slide", "v": Vector3(0, 0, 2.0)}, {"t": 0.1, "until": 0.3, "do": "slide", "v": Vector3(-0.7, 0, 1.3)}, {"t": 0.3, "until": 0.5, "do": "slide", "v": Vector3(-0.3, 0, 1.1)}, {"t": 0.5, "until": 0.68, "do": "slide", "v": Vector3(0.2, 0, 1.1)}, {"t": 0.72, "do": "push", "v": Vector3(2.2, 0, 2.8)}], "duration": 0.94, "recover": 0.78,
			"keys": {"foot": [[0.0, "s"], [0.04, "b", Vector3(0.05, 0.17, -0.02), Vector3(-0.1, 0.1, 0), &"sole"], [0.08, "b", Vector3(0.04, 0.113, 0), Vector3(-0.05, 0.1, 0), &"sole"], [0.26, "b", Vector3(-0.06, 0.112, 0), Vector3(0, -0.1, 0), &"sole"], [0.34, "f", Vector3(0.18, 0.0, 0.58), Vector3(0, 0.1, 0)], [0.52, "f", Vector3(0.18, 0.0, 0.58), Vector3(-0.3, 0.1, 0)]] + _later(CUT_AWAY, 0.14), "other": [[0.0, "s"], [0.04, "f", Vector3(0.24, 0.04, 0.12), Vector3(-0.1, 0.1, 0)], [0.08, "f", Vector3(0.28, 0.0, 0.20), Vector3(0, 0.1, 0)], [0.27, "f", Vector3(0.28, 0.0, 0.20), Vector3(-0.4, 0.1, 0)]] + _later(AROUND.slice(1), 0.27) + [[0.64, "f", Vector3(0.54, 0.0, 1.04), Vector3(0, 0.25, 0)]] + _drive(0.72, Vector3(0.54, 0.0, 1.04))},
				"tip": "Press trick again as the ball comes across. The other leg goes round it while it rolls, then the first boot takes it back."},
		{"id": &"fake_shot", "title": "Fake Shot", "difficulty": 2, "points": 75, "direction": "N", "follows": [&"body_feint"], "meet": Vector3(0.06, 0.11, 0.42), "events": [{"t": 0.0, "until": 0.39, "do": "roll", "v": Vector3(0, 0, 0.9)}, {"t": 0.0, "until": 0.12, "do": "slide", "v": Vector3(0, 0, 2.0)}, {"t": 0.12, "until": 0.38, "do": "slide", "v": Vector3(0, 0, 0.9)}, {"t": 0.4, "do": "push", "v": Vector3(-3.0, 0, 1.9)}], "duration": 0.64, "recover": 0.48,
			"keys": {"foot": [[0.0, "s"], [0.10, "r", Vector3(0.17, 0.24, -0.32), Vector3(-1.0, 0.1, 0)], [0.19, "r", Vector3(0.20, 0.44, -0.44), Vector3(-1.6, 0.1, 0)], [0.29, "b", Vector3(0.17, 0.12, -0.26), Vector3(-0.5, 0.2, 0), &"ankle"]] + _inside(0.40), "other": [[0.0, "s"], [0.06, "f", Vector3(0.18, 0.06, 0.32), Vector3(-0.1, 0.1, 0)], [0.12, "f", Vector3(0.24, 0.0, 0.56), Vector3(0, 0.1, 0)]] + _step(0.40, Vector3(0.24, 0.0, 0.56)),
				"chest": [[0.0, O], [0.19, Vector3(-0.10, 0.25, 0.05)], [0.36, Vector3(0.10, -0.10, 0)], [0.56, O]], "hand2": [[0.0, Vector3(0.24, -0.38, 0.12)], [0.19, Vector3(0.46, -0.10, 0.12)], [0.40, Vector3(0.32, -0.30, 0.10)], [0.56, Vector3(0.20, -0.39, 0.15)]]},
				"tip": "Press trick again as the shoulder drops. Wind up for a shot, stop at the ball and cut it across instead."},
		{"id": &"stepover_turn", "title": "Stepover Turn", "difficulty": 2, "points": 85, "direction": "N", "follows": [&"v_cut"], "meet": Vector3(0.10, 0.11, 0.38), "events": [{"t": 0.0, "until": 0.50, "do": "roll", "v": Vector3(0, 0, 0.15)}, {"t": 0.0, "until": 0.30, "do": "slide", "v": Vector3(0, 0, 1.9)}, {"t": 0.20, "until": 0.48, "do": "turn", "yaw": -175.0}, {"t": 0.54, "do": "push", "v": Vector3(0.0, 0, -2.6)}], "duration": 0.80, "recover": 0.66,
			"keys": {"foot": [[0.0, "s"], [0.08, "b", Vector3(0.0, 0.113, 0.0), Vector3(-0.1, 0, 0), &"sole"], [0.18, "b", Vector3(-0.04, 0.07, 0.28), Vector3(0, -0.3, 0)], [0.25, "f", Vector3(-0.02, 0.0, 0.74), Vector3(0, -0.6, 0)], [0.36, "f", Vector3(-0.02, 0.0, 0.74), Vector3(-0.2, -1.8, 0)], [0.46, "f", Vector3(0.04, 0.06, 0.74), Vector3(-0.3, -2.8, 0)], [0.54, "f", Vector3(0.10, 0.02, 0.57), Vector3(-0.1, -3.1, 0)], [0.60, "f", Vector3(0.10, 0.05, 0.40), Vector3(0.1, -3.1, 0)], [0.74, "h"]],
			"other": [[0.20, "s"], [0.34, "f", Vector3(0.20, 0.10, 0.50), Vector3(-0.3, 1.4, 0)], [0.45, "f", Vector3(0.24, 0.0, 0.86), Vector3(0, 2.7, 0)], [0.62, "f", Vector3(0.24, 0.0, 0.86), Vector3(-0.3, 3.0, 0)], [0.74, "h"]]},
			"tip": "Press trick again as a V-cut ends. Step over and past the ball, spin on that foot and take it back the way you came."},
		{"id": &"foundations", "title": "Foundations", "points": 60, "direction": "N", "follows": [&"toe_taps"], "meet": Vector3(0.09, 0.11, 0.16), "events": [{"t": 0.10, "do": "push", "v": Vector3(-1.35, 0, 0)}, {"t": 0.24, "do": "push", "v": Vector3(1.35, 0, 0)}, {"t": 0.38, "do": "push", "v": Vector3(-1.35, 0, 0)}, {"t": 0.52, "do": "push", "v": Vector3(0.65, 0, 0.5)}], "duration": 0.68, "recover": 0.56,
			"keys": {"foot": [[0.0, "s"], [0.05, "b", Vector3(0.16, 0.0, -0.01), Vector3(0, 0.1, 0.1), &"inside"], [0.10, "b", Vector3(0.112, -0.01, -0.01), Vector3(0, 0.1, 0.1), &"inside"], [0.18, "r", Vector3(0.13, 0.0, 0.06), O], [0.26, "r", Vector3(0.15, 0.0, 0.06), O], [0.33, "b", Vector3(0.16, 0.0, -0.01), Vector3(0, 0.1, 0.1), &"inside"], [0.38, "b", Vector3(0.112, -0.01, -0.01), Vector3(0, 0.1, 0.1), &"inside"], [0.46, "r", Vector3(0.13, 0.0, 0.06), O], [0.62, "h"]],
				"other": [[0.0, "s"], [0.06, "r", Vector3(0.15, 0.0, 0.06), O], [0.13, "r", Vector3(0.16, 0.03, 0.06), O], [0.19, "b", Vector3(0.16, 0.0, -0.01), Vector3(0, 0.1, 0.1), &"inside"], [0.24, "b", Vector3(0.112, -0.01, -0.01), Vector3(0, 0.1, 0.1), &"inside"], [0.32, "r", Vector3(0.13, 0.0, 0.06), O], [0.40, "r", Vector3(0.15, 0.0, 0.06), O], [0.47, "b", Vector3(0.16, 0.0, -0.01), Vector3(0, 0.1, 0.1), &"inside"], [0.52, "b", Vector3(0.112, -0.01, -0.02), Vector3(0, 0.2, 0.1), &"inside"], [0.68, "h"]],
				"pelvis": [[0.0, O, O], [0.10, Vector3(-0.04, -0.05, 0), Vector3(0.05, 0, -0.06)], [0.24, Vector3(0.04, -0.05, 0), Vector3(0.05, 0, 0.06)], [0.38, Vector3(-0.04, -0.05, 0), Vector3(0.05, 0, -0.06)], [0.52, Vector3(0.04, -0.05, 0), Vector3(0.05, 0, 0.06)], [0.68, O, O]]},
			"tip": "Press trick again as toe taps end. Knock the ball from inside to inside between your feet, light and quick."},
		{"id": &"sole_elastico", "title": "Sole Elastico", "difficulty": 4, "points": 145, "tier": 2, "direction": "N", "follows": [&"elastico"], "meet": Vector3(0, 0.11, 0.42), "events": [{"t": 0.0, "until": 0.12, "do": "roll", "v": Vector3(0, 0, 1.2)}, {"t": 0.12, "until": 0.3, "do": "roll", "v": Vector3(2.3, 0, 1.0)}, {"t": 0.3, "until": 0.36, "do": "roll", "v": Vector3(0.8, 0, 0.9)}, {"t": 0.0, "until": 0.12, "do": "slide", "v": Vector3(0, 0, 2.4)}, {"t": 0.12, "until": 0.32, "do": "slide", "v": Vector3(0.9, 0, 1.1)}, {"t": 0.32, "until": 0.35, "do": "slide", "v": Vector3(0, 0, 1.1)}, {"t": 0.37, "do": "push", "v": Vector3(-3.0, 0, 2.3)}], "duration": 0.60, "recover": 0.44,
			"keys": {"foot": [[0.0, "s"], [0.07, "b", Vector3(-0.03, 0.17, -0.02), Vector3(0, 0.1, 0), &"sole"], [0.12, "b", Vector3(-0.03, 0.113, 0), Vector3(0, 0.1, 0), &"sole"], [0.28, "b", Vector3(0.05, 0.110, 0), Vector3(0, 0.2, -0.1), &"sole"], [0.335, "b", Vector3(0.16, 0.04, -0.03), Vector3(0, 0.3, 0.1), &"inside"]] + _inside(0.37).slice(1), "other": [[0.0, "s"], [0.05, "f", Vector3(0.20, 0.05, 0.22), Vector3(-0.1, 0.1, 0)], [0.10, "f", Vector3(0.28, 0.0, 0.40), Vector3(0, 0.1, 0)]] + _step(0.37, Vector3(0.28, 0.0, 0.40)),
				"chest": [[0.08, O], [0.28, Vector3(0, 0, 0.20)], [0.40, Vector3(0, 0.15, -0.05)], [0.56, O]]},
				"tip": "Press trick again as an elastico ends. The sole drags the ball out, the inside snaps it back past them."},
		{"id": &"spin_out", "title": "Spin Out", "difficulty": 4, "points": 160, "tier": 2, "direction": "N", "follows": [&"reverse_elastico"], "meet": Vector3(0.08, 0.11, 0.40), "events": [{"t": 0.0, "until": 0.08, "do": "roll", "v": Vector3(0, 0, 1.6)}, {"t": 0.09, "until": 0.30, "do": "roll", "v": Vector3(-0.5, 0, 0.7)}, {"t": 0.0, "until": 0.36, "do": "slide", "v": Vector3(0, 0, 1.6)}, {"t": 0.06, "until": 0.32, "do": "turn", "yaw": -110.0}, {"t": 0.42, "do": "push", "v": Vector3(0.3, 0, 2.2)}, {"t": 0.42, "until": 0.68, "do": "turn", "from": -110.0, "yaw": 0.0}], "duration": 0.72, "recover": 0.60,
			"keys": {"foot": [[0.0, "s"], [0.08, "b", Vector3(0, 0.113, 0.02), Vector3(-0.05, 0, 0), &"sole"], [0.29, "b", Vector3(0, 0.113, 0.0), Vector3(0, 0, 0), &"sole"], [0.36, "b", Vector3(-0.17, 0.0, -0.02), Vector3(0, -0.2, 0), &"outside"], [0.42, "b", Vector3(-0.112, -0.02, -0.02), Vector3(0, -0.2, 0), &"outside"], [0.54, "r", Vector3(0.16, 0.05, 0.06), O], [0.70, "h"]],
				"chest": [[0.0, O], [0.24, Vector3(0.16, -0.30, -0.08)], [0.46, Vector3(0.10, 0.40, 0.12)], [0.72, O]]},
			"tip": "Press trick again as a reverse elastico ends. Drag it away and turn your back, then flick it past with the outside and spin out."},
		{"id": &"double_croqueta", "title": "Double Croqueta", "difficulty": 3, "points": 110, "tier": 1, "direction": "N", "follows": [&"la_croqueta"], "meet": Vector3(0.15, 0.11, 0.32), "events": [{"t": 0.0, "until": 0.06, "do": "roll", "v": Vector3(0.9, 0, 1.0)}, {"t": 0.06, "until": 0.2, "do": "roll", "v": Vector3(-2.8, 0, 0.9)}, {"t": 0.0, "until": 0.06, "do": "slide", "v": Vector3(0.4, 0, 1.2)}, {"t": 0.06, "until": 0.2, "do": "slide", "v": Vector3(-1.4, 0, 1.3)}, {"t": 0.22, "do": "push", "v": Vector3(-0.4, 0, 3.3)}], "duration": 0.46, "recover": 0.32,
			"keys": {"foot": [[0.0, "s"], [0.03, "b", Vector3(0.15, 0.01, -0.02), Vector3(0, 0.2, 0.1), &"inside"], [0.06, "b", Vector3(0.112, -0.01, 0), Vector3(0, 0.15, 0.1), &"inside"], [0.09, "b", Vector3(0.12, 0.0, 0), Vector3(0, 0.15, 0.1), &"inside"], [0.16, "f", Vector3(0.04, 0.0, 0.26), Vector3(0, 0.1, 0)]] + _drive(0.22, Vector3(0.04, 0.0, 0.26)), "other": [[0.0, "s"], [0.05, "s"], [0.10, "r", Vector3(0.28, 0.05, 0.06), Vector3(-0.1, 0.2, 0)], [0.17, "b", Vector3(0.15, 0.01, -0.08), Vector3(0, 0.5, 0.1), &"inside"], [0.22, "b", Vector3(0.055, -0.01, -0.096), Vector3(0, 0.75, 0.1), &"inside"], [0.27, "b", Vector3(0.05, 0.01, -0.10), Vector3(0, 0.75, 0.1), &"inside"], [0.38, "r", Vector3(0.16, 0.0, 0.40), Vector3(0.15, 0, 0)]],
				"chest": [[0.03, O], [0.15, Vector3(0, 0, -0.12)], [0.34, O]]},
				"tip": "Press trick again before the croqueta is through. There and straight back: inside, inside, and gone."},
		{"id": &"rabona_cut", "title": "Rabona Cut", "difficulty": 4, "points": 170, "tier": 2, "direction": "N", "follows": [&"cruyff_turn"], "meet": Vector3(-0.27, 0.11, 0.16), "reach": 0.8, "events": [{"t": 0.36, "do": "push", "v": Vector3(-1.4, 0, 2.2)}], "duration": 0.70, "recover": 0.54,
			"keys": {"foot": [[0.0, "s"], [0.13, "r", Vector3(0.20, 0.24, -0.38), Vector3(-0.6, 0.1, 0)], [0.25, "r", Vector3(-0.02, 0.12, -0.34), Vector3(-0.4, -0.5, 0)], [0.36, "b", Vector3(0.05, -0.02, -0.105), Vector3(0.0, -0.8, 0), &"toe"], [0.44, "r", Vector3(-0.26, 0.10, 0.02), Vector3(0.1, -0.8, 0)], [0.56, "h"]],
			"chest": [[0.0, O], [0.14, Vector3(-0.06, 0.25, 0)], [0.36, Vector3(0.10, -0.40, -0.10)], [0.60, O]], "hand": [[0.0, Vector3(0.36, -0.36, 0.08)], [0.34, Vector3(0.44, -0.18, 0.12)], [0.60, Vector3(0.36, -0.36, 0.08)]], "hand2": [[0.0, Vector3(0.36, -0.36, 0.08)], [0.16, Vector3(0.42, -0.16, 0.20)], [0.36, Vector3(0.42, -0.20, -0.12)], [0.60, Vector3(0.36, -0.36, 0.08)]]},
				"tip": "Press trick again as a Cruyff-style turn ends. Swing the leg round behind the standing one and poke the ball away."},
		{"id": &"backheel_turn", "title": "Backheel Turn", "difficulty": 2, "points": 80, "tier": 1, "direction": "N", "follows": [&"l_cut"], "meet": Vector3(0.12, 0.11, 0.38), "events": [{"t": 0.0, "until": 0.22, "do": "slide", "v": Vector3(0, 0, 1.9)}, {"t": 0.26, "do": "push", "v": Vector3(0.5, 0, -2.4)}], "duration": 0.74, "recover": 0.58,
			"keys": {"foot": [[0.0, "s"], [0.09, "b", Vector3(0.02, 0.19, -0.04), Vector3(-0.1, 0, 0)], [0.18, "b", Vector3(0.0, 0.08, 0.24), Vector3(0.2, 0, 0), &"heel"], [0.26, "b", Vector3(0.0, -0.01, 0.112), Vector3(0.1, 0, 0), &"heel"], [0.36, "f", Vector3(0.18, 0.0, 0.62), Vector3(0, 0.4, 0)], [0.60, "h"]]},
			"tip": "Press trick again as an L-cut ends. Step over the ball, heel it back behind you and turn after it."},
	]
