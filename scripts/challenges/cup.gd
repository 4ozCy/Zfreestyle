class_name Cup
extends RefCounted
## The knockout cup of the hall: eight names, three rounds, one trophy. Everybody plays the game they are good at, so a tie is
## a duel or a battle. Kept in Progress.data.cup: `seats` from top to bottom, the player first, and the scores of the seven `ties`.

const ID := &"cup"
const YOU := "you"
const ROUNDS: Array[String] = ["Quarter-final", "Semi-final", "Final"]
const FIRST: Array[int] = [0, 4, 6]  ## tie of each round, always the player's
const TIES := 7
const XP: Array[int] = [200, 400, 1200]
const COINS: Array[int] = [60, 120, 500]
const BRIEFS: Array[String] = ["Eight are in the draw and one of them is you. Lose and you are out.", "Four are left. Two more wins and the trophy is yours.", "One more win. The whole hall has come to see it."]
const OPENS: Array[StringName] = [&"milo", &"tess"]  ## one of each game
const JUDGES := 3


static func open() -> bool:
	return Settings.values.unlock_all or OPENS.all(Progress.passed)


## How things stand, in a few words.
static func line() -> String:
	if not open():
		return "Beat %s" % " and ".join(OPENS.filter(func(id: StringName) -> bool: return not Progress.passed(id)).map(func(id: StringName) -> String: return Rivals.TABLE[id].name))
	if running():
		return "%s: %s" % [ROUNDS[stage()], Rivals.TABLE[StringName(who(FIRST[stage()], 1))].name]
	var titles: int = Progress.data.cup.titles
	return "Win the trophy" if titles == 0 else "Won once" if titles == 1 else "Won %d times" % titles


## A new cup. The first opponent is a beginner or not much more, the best of the hall waits in the other half.
static func draw() -> void:
	var others := Rivals.TABLE.keys()
	others.erase(&"vega")
	others.shuffle()
	var first: StringName = others.filter(func(id: StringName) -> bool: return Rivals.TABLE[id].level < 2)[0]
	others.erase(first)
	others.resize(5)
	others.sort_custom(func(a: StringName, b: StringName) -> bool: return Rivals.TABLE[a].level < Rivals.TABLE[b].level)
	Progress.data.cup.seats = [YOU, String(first), String(others[0]), String(others[2]), "vega", String(others[1]), String(others[3]), String(others[4])]
	Progress.data.cup.ties = []
	for i in TIES:
		Progress.data.cup.ties.append([])
	Progress.changed()


## Throws away a cup that cannot be read or gone on with, so that a new one is drawn.
static func repair(cup: Dictionary) -> void:
	var seats: Array = cup.seats
	var played: Array = cup.ties.filter(func(score: Variant) -> bool: return score is Array and score)
	var fine: bool = seats.size() == TIES + 1 and seats[0] is String and seats[0] == YOU and cup.ties.size() == TIES and played.size() in [0, FIRST[1], FIRST[2], TIES]
	for i in range(1, seats.size()):
		fine = fine and seats[i] is String and Rivals.TABLE.has(StringName(seats[i])) and seats.count(seats[i]) == 1
	for score: Variant in cup.ties:
		fine = fine and score is Array and (score.is_empty() or score.size() == 2 and score.all(func(x: Variant) -> bool: return x is float or x is int) and score[0] != score[1])
	for i in FIRST.size() - 1:  # whole rounds, and the player still in
		fine = fine and (played.size() < FIRST[i + 1] or cup.ties.slice(0, played.size()) == played and (played.size() == TIES or played[FIRST[i]][0] > played[FIRST[i]][1]))
	if not fine:
		cup.seats = []
		cup.ties = []


## Who plays in a tie, "" while nobody knows.
static func who(tie: int, side: int) -> String:
	return Progress.data.cup.seats[tie * 2 + side] if tie < FIRST[1] else winner((tie - FIRST[1]) * 2 + side)


static func winner(tie: int) -> String:
	var score: Array = Progress.data.cup.ties[tie]
	return "" if score.is_empty() else who(tie, 0 if score[0] > score[1] else 1)


## The round the player is in, or went out in.
static func stage() -> int:
	return 0 if winner(FIRST[0]) != YOU else 1 if winner(FIRST[1]) != YOU else 2


static func running() -> bool:
	return Progress.data.cup.seats.size() > 0 and Progress.data.cup.ties[FIRST[stage()]].is_empty()


static func won() -> bool:
	return Progress.data.cup.seats.size() > 0 and winner(FIRST[2]) == YOU


## The player's next tie.
static func tie() -> Challenge:
	var r := stage()
	var c: Challenge = ChallengeLibrary.find(StringName(who(FIRST[r], 1))).duplicate()
	c.id = ID
	c.heading = ROUNDS[r]
	c.brief = BRIEFS[r]
	c.stages = [c.stages[-1]]
	c.xp = XP[r]
	c.coins = COINS[r]
	return c


## The player's tie is over. The others of the round are played as well, and all that is left once the player is out.
static func book(success: bool, score: Array[int]) -> void:
	var ties: Array = Progress.data.cup.ties
	var r := stage()
	var top := _top(who(FIRST[r], 1))
	score = score.duplicate()
	if score[0] == score[1] or success != (score[0] > score[1]):  # somebody has left
		score.assign([top, 0] if success else [0, top])
	ties[FIRST[r]] = score
	for i in FIRST[r + 1] if success and r < 2 else TIES:
		if ties[i].is_empty():
			ties[i] = _played(who(i, 0), who(i, 1))


static func _top(id: String) -> int:
	return Duel.POINTS if Rivals.TABLE[StringName(id)].has("moves") else JUDGES


## A tie nobody watches: the better one usually wins.
static func _played(a: String, b: String) -> Array:
	var top := _top(a)
	var less := randi_range(0, top - 1) if top == Duel.POINTS else randi_range(0, 1)
	var more := top if top == Duel.POINTS else JUDGES - less
	var ahead: float = Rivals.TABLE[StringName(a)].level - Rivals.TABLE[StringName(b)].level
	return [more, less] if randf() < 1.0 / (1.0 + exp(-ahead)) else [less, more]
