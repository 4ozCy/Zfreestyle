class_name Combo
extends RefCounted
## Scores one uninterrupted run of controlled play.

const MAX_MULTIPLIER := 8.0
const QUALITY_FACTOR: Array[float] = [0.5, 1.0, 1.25, 1.5]
const QUALITY_NAMES: Array[String] = ["Sloppy", "Good", "Great", "Perfect"]
const REPEAT_DECAY := 0.65  ## each repeat of a trick is worth this much of the previous one
const REPEAT_FLOOR := 0.1
const CLEAN_BONUS := 1.2
const STALL_POINTS := 30.0  ## per second, fading

var sequence: Array[StringName] = []
var counts := {}
var base := 0.0
var multiplier := 1.0
var touches := 0
var rhythm := 0  ## great or perfect contacts in a row
var best_rhythm := 0
var duration := 0.0
var stall_time := 0.0
var last_gain := 0
var hardest := 0


func is_empty() -> bool:
	return base < 1.0


## Adds an executed trick or basic touch and returns the points it was worth.
func add(trick: Trick, quality: int) -> int:
	var times: int = counts.get(trick.id, 0)
	counts[trick.id] = times + 1
	var gain := trick.points * QUALITY_FACTOR[quality] * maxf(pow(REPEAT_DECAY if not trick.is_basic() else 0.9, times), REPEAT_FLOOR)
	if trick.is_basic():
		touches += 1
		multiplier += 0.02
	else:
		sequence.append(trick.id)
		hardest = maxi(hardest, trick.difficulty)
		if times == 0:  # variety and difficulty raise the multiplier, repetition does not
			multiplier += 0.15 + 0.1 * trick.difficulty
	rhythm = rhythm + 1 if quality >= 2 else 0
	best_rhythm = maxi(best_rhythm, rhythm)
	if rhythm > 0 and rhythm % 5 == 0:
		multiplier += 0.15
	multiplier = minf(multiplier, MAX_MULTIPLIER)
	base += gain
	last_gain = int(gain)
	return last_gain


func hold(seconds: float) -> void:
	base += STALL_POINTS * seconds / (1.0 + stall_time * 0.35)
	stall_time += seconds
	multiplier = minf(multiplier + seconds * 0.12, MAX_MULTIPLIER)


## A bounce or a mistimed trick costs momentum, not the combo.
func stumble() -> void:
	multiplier = maxf(multiplier * 0.75, 1.0)
	rhythm = 0


func unique_tricks() -> int:
	return counts.keys().filter(func(id: StringName) -> bool: return not Tricks.get_trick(id).is_basic()).size()


func score() -> int:
	return int(base * multiplier)


## Points banked at the end: a controlled finish keeps the multiplier, a dropped ball does not.
func total(clean: bool) -> int:
	return int(base * multiplier * CLEAN_BONUS) if clean else int(base)
