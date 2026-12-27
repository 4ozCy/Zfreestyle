class_name Surface
extends PhysicsMaterial
## Physics material that also tells the ball how it rolls and everyone what it sounds like.

enum Step { FLOOR, BOARD, NET }

@export var step := Step.FLOOR
@export_range(0.0, 12.0, 0.05, "suffix:m/s²") var roll_drag := 0.9

static var _default: Surface


## The surface of a collider, or a plain floor.
static func of(collider: Object) -> Surface:
	if collider is StaticBody3D and collider.physics_material_override is Surface:
		return collider.physics_material_override
	if _default == null:
		_default = Surface.new()
	return _default
