class_name Challenge
extends Resource
## One challenge as pure data; ChallengeRunner judges any of them. See challenge_library.gd for the catalogue.

enum Kind { KEEP_UP, EXECUTION, COMBO, VARIETY, PRECISION, TIME_ATTACK, GROUND, AIR, STALL, CREATIVE, DAILY, MASTER, BATTLE, DUEL }

const KIND_NAMES: Array[String] = ["Keep-up", "Trick execution", "Combo score", "Variety", "Precision", "Time attack", "Ground control", "Air control", "Stall", "Creative", "Daily practice", "Master", "Freestyle battle", "1 v 1"]

@export var id: StringName
@export var title := ""
@export var kind := Kind.KEEP_UP
@export_multiline var brief := ""
@export var at := Vector3.ZERO  ## where the player starts
@export var yaw := 180.0  ## facing, degrees; 180 looks north
@export var rival := &""  ## who to beat, see Rivals
@export var heading := ""  ## said instead of the kind
@export_group("Rules")
@export var stages: Array[Dictionary] = []  ## see Objective.make
@export var time := 0.0  ## seconds, 0 = no limit
@export var lives := 0  ## drops that end the run, 0 = start the stage over as often as needed
@export var area := 0.0  ## radius the ball must stay in, 0 = anywhere
@export var no_ground := false  ## any floor bounce ends the run
@export_group("Unlocking")
@export_range(0, 4) var tier := 0
@export var after: Array[StringName] = []
@export_group("Reward")
@export var xp := 150
@export var coins := 40


func kind_text() -> String:
	return heading if heading else KIND_NAMES[kind]


func rules_text() -> String:
	var r: Array[String] = []
	if time > 0.0:
		r.append("%d seconds" % time)
	if no_ground:
		r.append("the ball may not touch the floor")
	elif lives == 1:
		r.append("one drop ends it")
	elif lives > 1:
		r.append("%d drops end it" % lives)
	if area > 0.0:
		r.append("stay inside the circle")
	return ", ".join(r).capitalize() if r.is_empty() else ", ".join(r).left(1).to_upper() + ", ".join(r).substr(1)


func reward_text() -> String:
	var r: Array[String] = ["%d XP" % xp, "%d coins" % coins]
	for i in Closet.ITEMS:
		if i.get("challenge", "") == String(id):
			r.append(i.title)
	return "  ·  ".join(r)
