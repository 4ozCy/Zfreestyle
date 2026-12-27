class_name Objective
extends RefCounted
## One stage of a challenge. Objectives only advance through what the player actually does with the ball:
## touches, landed tricks, scored combos, held stalls, the ball crossing a gate or hitting a target.

var text := ""
var hint := ""  ## how to do it, may name keys as {action}
var goal := 1.0
var progress := 0.0
var unit := ""


func done() -> bool:
	return progress >= goal


func status() -> String:
	return "%d / %d%s" % [mini(int(progress), int(goal)), int(goal), unit]


func touched(_part: StringName, _side: int, _quality: int) -> void: pass
func landed(_trick: Trick, _quality: int) -> void: pass
func scored(_combo: Combo) -> void: pass
func banked(_combo: Combo, _points: int, _clean: bool) -> void: pass
func held(_part: StringName, _seconds: float, _delta: float) -> void: pass
func dropped() -> void: pass  ## the ball hit the floor during air play
func moved(_from: Vector3, _to: Vector3, _controlled: bool) -> void: pass
func hit(_point: Vector3) -> void: pass  ## the struck ball bounced off something here

func begin(_runner: ChallengeRunner) -> void: pass  ## the stage is set up
func tick(_delta: float) -> void: pass
func end() -> void: pass  ## won, lost or given up
func lost() -> String: return ""  ## why it can no longer be reached
func sides() -> Array[int]: return [0, 0]  ## goals or judges for the player and for the rival


static func make(d: Dictionary) -> Objective:
	var o: Objective
	match d.do:
		"touches": o = Touches.new()
		"land": o = Land.new()
		"sequence": o = Sequence.new()
		"score": o = Score.new()
		"unique": o = Unique.new()
		"bank": o = Bank.new()
		"gates": o = Gates.new()
		"targets": o = Targets.new()
		"hold": o = Hold.new()
		"battle": o = Battle.new()
		"duel": o = Duel.new()
	assert(o != null, "unknown objective " + str(d.do))
	for k: String in d:
		if k != "do":
			o.set(k, d[k])
	o.prepare()
	return o


func prepare() -> void: pass


static func names(ids: Array) -> String:
	return ", ".join(ids.map(func(id: StringName) -> String: return Tricks.get_trick(id).title))


## Keep-ups in one go. alternate: the same foot twice does not count. parts: only these touches count, others break the run.
class Touches extends Objective:
	var alternate := false
	var parts: Array = []
	var _side := -1

	func prepare() -> void:
		if text == "":
			text = "%d touches without dropping the ball" % goal

	func touched(part: StringName, side: int, _quality: int) -> void:
		if not parts.is_empty() and not part in parts:
			if progress > 0.0 and part != &"foot":  # a foot may set the ball up again, without credit
				progress = 0.0
			return
		if alternate and part == &"foot" and side == _side:
			return
		_side = side
		progress += 1.0

	func dropped() -> void:
		progress = 0.0
		_side = -1


## Land given tricks, in any order. each: how often every trick is needed.
class Land extends Objective:
	var ids: Array = []
	var each := 1
	var quality := 0
	var any := false  ## one of them is enough
	var _count := {}

	func prepare() -> void:
		goal = each if any else ids.size() * each
		if text == "":
			text = "Land %s%s" % [Objective.names(ids), " × %d" % each if each > 1 else ""]

	func landed(trick: Trick, q: int) -> void:
		if trick.id in ids and q >= quality and _count.get(trick.id, 0) < each:
			_count[trick.id] = _count.get(trick.id, 0) + 1
			progress += 1.0


## Tricks in this order within one combo; keep-ups in between are fine, other tricks or a drop start it over.
class Sequence extends Objective:
	var ids: Array = []

	func prepare() -> void:
		goal = ids.size()
		if text == "":
			text = " › ".join(ids.map(func(id: StringName) -> String: return Tricks.get_trick(id).title))

	func status() -> String:
		return "Next: %s" % Tricks.get_trick(ids[mini(int(progress), ids.size() - 1)]).title

	func landed(trick: Trick, _quality: int) -> void:
		if trick.id == ids[int(progress)]:
			progress += 1.0
		elif progress > 0.0:
			progress = 1.0 if trick.id == ids[0] else 0.0

	func banked(_combo: Combo, _points: int, _clean: bool) -> void:
		if not done():
			progress = 0.0

	func dropped() -> void:
		progress = 0.0


## Reach a combo score before the ball is lost.
class Score extends Objective:
	func prepare() -> void:
		if text == "":
			text = "Reach %d points in one combo" % goal

	func scored(combo: Combo) -> void:
		progress = combo.score()

	func banked(_combo: Combo, _points: int, _clean: bool) -> void:
		if not done():
			progress = 0.0


## Different tricks in one run. repeats: more of any trick than this start it over. category / ball narrow what counts.
class Unique extends Objective:
	var repeats := 3
	var category := -1
	var ball := -1
	var one_combo := false
	var _count := {}

	func prepare() -> void:
		if text == "":
			text = "%d different %stricks%s" % [goal, "" if category < 0 else Trick.CATEGORY_NAMES[category].to_lower() + " ", " in one combo" if one_combo else ""]

	func landed(trick: Trick, _quality: int) -> void:
		if category >= 0 and trick.category != category or ball >= 0 and trick.ball != ball:
			return
		_count[trick.id] = _count.get(trick.id, 0) + 1
		if _count[trick.id] > repeats:
			_count.clear()
		progress = _count.size()

	func banked(_combo: Combo, _points: int, _clean: bool) -> void:
		if one_combo and not done():
			_count.clear()
			progress = 0.0


## Finish a combo cleanly that meets every minimum.
class Bank extends Objective:
	var points := 1000
	var unique := 0
	var difficulty := 0
	var touches := 0
	var why := ""

	func prepare() -> void:
		goal = 1.0
		if text == "":
			var needs: Array[String] = ["%d points" % points]
			if unique > 0:
				needs.append("%d different tricks" % unique)
			if difficulty > 0:
				needs.append("one of difficulty %d" % difficulty)
			text = "Finish a combo under control: " + ", ".join(needs)

	func status() -> String:
		return why

	func scored(combo: Combo) -> void:
		why = "%d / %d" % [combo.score(), points] + ("  ·  %d / %d tricks" % [combo.unique_tricks(), unique] if unique else "")

	func banked(combo: Combo, total: int, clean: bool) -> void:
		var short := "not under control" if not clean else "%d points" % total if total < points \
			else "only %d tricks" % combo.unique_tricks() if combo.unique_tricks() < unique else "too easy" if combo.hardest < difficulty else ""
		if short == "":
			progress = 1.0
		why = short.capitalize() if short else "Done"


## Take the ball through gates in order, under control.
class Gates extends Objective:
	var points: Array = []
	var width := 2.4
	var start := Vector3.ZERO

	func prepare() -> void:
		goal = points.size()
		if text == "":
			text = "Take the ball through every gate"

	## Centre and direction of travel of gate i.
	func gate(i: int) -> Transform3D:
		var p: Vector3 = points[i]
		var before: Vector3 = points[i - 1] if i > 0 else start
		var after: Vector3 = points[i + 1] if i + 1 < points.size() else p + (p - before)
		var way := ((p - before).slide(Vector3.UP).normalized() + (after - p).slide(Vector3.UP).normalized()).normalized()
		return Transform3D(Basis.looking_at(way, Vector3.UP, true), p)

	func moved(from: Vector3, to: Vector3, controlled: bool) -> void:
		if not controlled or done():
			return
		var g := gate(int(progress)).affine_inverse()
		var a := g * from
		var b := g * to
		if a.z < 0.0 and b.z >= 0.0:
			var c := a.lerp(b, a.z / (a.z - b.z))
			if absf(c.x) < width * 0.5 and c.y > -0.5 and c.y < 2.6:
				progress += 1.0


## Hit marked discs with a struck ball: [x, y, z, radius] each.
class Targets extends Objective:
	var points: Array = []
	var any := false  ## any `goal` hits instead of each disc once
	var down: Array[int] = []

	func prepare() -> void:
		if not any:
			goal = points.size()
		if text == "":
			text = "Hit every target"

	func hit(point: Vector3) -> void:
		for i in points.size():
			var t: Array = points[i]
			if (any or not i in down) and point.distance_to(Vector3(t[0], t[1], t[2])) < float(t[3]) + Football.RADIUS:
				down.append(i)
				progress += 1.0
				return


## Balance the ball on a body part without a break.
class Hold extends Objective:
	var part: StringName = &"foot"
	var _last := 0.0

	func prepare() -> void:
		unit = " s"
		if text == "":
			text = "Hold a %s stall for %d seconds" % [part, goal]

	func status() -> String:
		return "%.1f / %d s" % [minf(progress, goal), int(goal)]

	func held(p: StringName, seconds: float, _delta: float) -> void:
		if p == part:
			progress = seconds
