class_name Stroke
extends RefCounted
## Reads what a thumb draws while it is still drawing: straight swipes and full circles, any number of them in a row.
## Points are in interface units, y down. A stroke comes out as Vector2i: a swipe has x and y from -1 to 1 (y up),
## a full circle is (2, 0) clockwise or (-2, 0) the other way.

const STEP := 7.0  ## the thumb trembles, so shorter moves do not count
const BEGIN := 26.0  ## from here on it is a drawing and not a press
const SHORT := 40.0  ## the shortest swipe
const LONG := 118.0  ## a straight line this long is a swipe without waiting for its end
const STRAIGHT := 0.5  ## radians a swipe may bend
const CORNER := 1.2  ## radians from one step to the next that end a swipe
const FIRST := 4.0  ## radians after which a circle is sure to become one

var drawing := false
var control := false  ## Mod was on when the finger came down
var _at := Vector2.INF
var _from := Vector2.ZERO  ## where the current stroke began
var _way := Vector2.ZERO
var _turned := 0.0  ## radians since then, + = clockwise
var _circles := 0  ## of the current stroke
var _swiped := false  ## the current straight line has been reported


## The next point of the finger; answers with what became clear by it.
func feed(p: Vector2) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	if _at == Vector2.INF:
		_at = p
		_from = p
	if p.distance_to(_from) > BEGIN:
		drawing = true
	if p.distance_to(_at) < STEP:
		return out
	var way := (p - _at).normalized()
	if _way != Vector2.ZERO:
		var bend := _way.angle_to(way)
		if absf(bend) > CORNER:
			out.append_array(_end())
			_from = _at
		else:
			_turned += bend
	_way = way
	_at = p
	if absf(_turned) - _circles * TAU > FIRST:
		_circles += 1
		out.append(Vector2i(2 if _turned > 0.0 else -2, 0))
	elif _circles == 0 and not _swiped and absf(_turned) < STRAIGHT and _from.distance_to(p) > LONG:
		_swiped = true
		out.append(_swipe(p - _from))
	return out


## The finger is up: what was left open.
func finish() -> Array[Vector2i]:
	return _end()


func _end() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	if _circles == 0 and not _swiped and _from.distance_to(_at) > SHORT:
		out.append(_swipe(_at - _from))
	_turned = 0.0
	_circles = 0
	_swiped = false
	return out


## To the nearest of eight directions.
static func _swipe(v: Vector2) -> Vector2i:
	var a := snappedf(v.angle(), PI / 4.0)
	return Vector2i(roundi(cos(a)), -roundi(sin(a)))
