class_name Rival
extends Node
## The body of whoever the player can take on next. They warm up at the touchline and are the other side of a battle or a duel.

const BESIDE := 3.0  ## metres between them and where the player starts

var challenge: Challenge  ## whose rival this is, null while nobody is there
var who := {}  ## entry of Rivals.TABLE
var busy := false:  ## in a battle or a duel; afterwards the show goes on
	set(value):
		var over := busy and not value
		busy = value
		if over and challenge:
			_show()

@onready var body: Freestyler = $Body
@onready var bot: Bot = $Bot
@onready var ball: Football = $Ball


func _ready() -> void:
	_leave()


## Called by the world from time to time: whether somebody should be at the touchline.
func look_out(there: bool) -> void:
	var c := next() if there else null
	if busy or c == challenge:
		return
	if c:
		_enter(c)
		_show()
	else:
		_leave()


## The first one who is open and not beaten yet; after that the best of those beaten.
static func next() -> Challenge:
	var best: Challenge
	for c in ChallengeLibrary.all():
		if c.rival and (best == null or Progress.open(c)):
			best = c
			if Progress.open(c) and not Progress.passed(c.id):
				break
	return best


func _enter(c: Challenge) -> void:
	challenge = c
	who = Rivals.TABLE[c.rival]
	body.show()
	ball.show()
	for n: Node in [self, body, ball, bot]:
		n.process_mode = Node.PROCESS_MODE_INHERIT
	body.avatar.wear(who.look)
	Closet.dress_ball(ball, String(c.rival))
	body.play.assist = 1
	bot.sloppiness = Rivals.SLIPS[who.level]
	body.recover(_spot(c))


func _leave() -> void:
	challenge = null
	who = {}
	rest()
	body.hide()
	ball.hide()
	for n: Node in [body, ball, bot]:
		n.process_mode = Node.PROCESS_MODE_DISABLED


## In front of where the player starts, looking there; at the touchline while there is no challenge.
func _spot(c: Challenge) -> Transform3D:
	if not busy:
		return Transform3D(Basis(Vector3.UP, PI / 2.0), Pitch.TOUCHLINE)
	var turn := deg_to_rad(c.yaw)
	return Transform3D(Basis(Vector3.UP, turn + PI), c.at + Vector3(sin(turn), 0, cos(turn)) * BESIDE)


## Takes their place opposite the player.
func face(c: Challenge) -> void:
	busy = true
	if c != challenge:
		_enter(c)
	rest()
	body.recover(_spot(c))


func _show() -> void:
	body.recover(_spot(challenge))
	var all: Array[StringName] = []
	for list: Array in who.sets:
		all.append_array(list)
	bot.start(all)
	bot.loop = true


## Their part of a battle.
func perform(round_: int) -> void:
	var list: Array[StringName] = []
	list.assign(who.sets[round_ % who.sets.size()])
	bot.start(list)
	bot.loop = true


## In a duel both play with one ball; null gives them their own back.
func share(other: Football) -> void:
	body.play.cancel()
	body.ball = other if other else ball
	ball.visible = other == null
	ball.process_mode = Node.PROCESS_MODE_INHERIT if other == null else Node.PROCESS_MODE_DISABLED
	bot.set_physics_process(false)


## Stops and waits with the ball at the feet.
func rest() -> void:
	bot.set_physics_process(false)
	body.wish = Vector3.ZERO
	if not body.play.combo.is_empty():
		body.play.finish()
	if challenge:
		body.recover(_spot(challenge))
