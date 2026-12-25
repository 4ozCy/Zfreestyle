class_name Trick
extends Resource
## One freestyle move, as pure data. The controller (freestyle.gd) runs any trick from these fields.
##
## Coordinates are in the player's root space: x = towards the working foot's outside, y = up, z = forward.
## Time 0 is the first ball contact for aerial tricks and the start of the movement for ground tricks.

enum Category { GROUND, JUGGLING, AERIAL, FLICK, BODY }
enum Ball { GROUND, AIR }

const CATEGORY_NAMES: Array[String] = ["Ground", "Juggling", "Aerial", "Flick-ups", "Body & stalls"]

@export var id: StringName
@export var title := ""
@export var category := Category.GROUND
@export_range(1, 5) var difficulty := 1
@export var points := 50
@export_range(0, 4) var tier := 0  ## progression tier that unlocks it
@export_multiline var tip := ""

@export_group("Input")
@export_enum("touch", "trick", "jump") var button := "trick"
@export var control := false  ## control modifier held
@export_enum("N", "F", "B", "S", "FS", "BS", "*") var direction := "N"
@export var follows: Array[StringName] = []  ## only as a chain straight after one of these

@export_group("Conditions")
@export var ball := Ball.GROUND
@export var part: StringName = &"foot"
@export var meet := Vector3(0, 0.11, 0.42)  ## where the ball should be when the body meets it
@export var reach := 0.55  ## how far off that point still works
@export var lead := Freestyle.LEAD  ## ideal time between the press and the contact
@export_range(0, 3) var min_quality := 0  ## timing below this fails the trick

@export_group("Motion")
@export var events: Array[Dictionary] = []  ## ball and root interactions over time
@export var keys: Dictionary = {}  ## limb -> keyframes, see TrickMotion
@export var duration := 0.35
@export var recover := 0.25  ## from here the next action may start
@export var stall := false  ## ends holding the ball on the body part


func is_basic() -> bool:
	return category == Category.JUGGLING or category == Category.BODY and not stall


## Human-readable input, using the current bindings.
func input_text() -> String:
	var dirs := {"N": "", "*": "", "F": "Forward + ", "B": "Back + ", "S": "Side + ", "FS": "Forward-side + ", "BS": "Back-side + "}
	var s: String = ("%s + " % Ui.key("control") if control else "") + String(dirs[direction]) + Ui.key(button)
	return s if follows.is_empty() else "%s, right after %s" % [s, Tricks.get_trick(follows[0]).title]
