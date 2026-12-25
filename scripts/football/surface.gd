class_name Surface
extends PhysicsMaterial
## Physics material that also tells the ball how it rolls and everyone what it sounds like.

enum Step { CONCRETE, SAND, GRASS, WOOD, METAL, WATER }

@export var step := Step.CONCRETE
@export_range(0.0, 12.0, 0.05, "suffix:m/s²") var roll_drag := 0.9
@export var dust := Color(0.75, 0.72, 0.68, 0.5)

static var _default: Surface


## The surface of a collider, or plain concrete.
static func of(collider: Object) -> Surface:
	if collider is StaticBody3D and collider.physics_material_override is Surface:
		return collider.physics_material_override
	if _default == null:
		_default = Surface.new()
	return _default
