class_name MapView
extends Control
## The drawn city plan. Turns world positions into positions on this control.

const PICTURE := preload("res://assets/environment/map.jpg")
const CENTER := Vector2(0, 8)  ## world x, z in the middle of the picture
const SPAN := 264.0  ## metres across the picture, see tools/build_map.gd

var zoom := 1.0
var origin := CENTER  ## world position in the middle of this control
var turn := 0.0  ## clockwise turn of the plan
var backdrop := Color("2f6878")


func scale_factor() -> float:  ## pixels per metre
	return minf(size.x, size.y) / SPAN * zoom


func place(at: Vector3) -> Vector2:
	return size / 2.0 + (Vector2(at.x, at.z) - origin).rotated(turn) * scale_factor()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), backdrop)
	var k := scale_factor()
	draw_set_transform(size / 2.0, turn, Vector2(k, k))
	draw_texture_rect(PICTURE, Rect2(CENTER - origin - Vector2(SPAN, SPAN) / 2.0, Vector2(SPAN, SPAN)), false, Color(0.80, 0.82, 0.86))
	draw_set_transform(Vector2.ZERO)
