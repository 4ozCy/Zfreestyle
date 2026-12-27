extends Node
## Plays any challenge like a good player: tricks through Bot, courses by dribbling, targets by aiming and charging.

var world: World
var bot := Bot.new()
var _for: Objective
var _wait := 0.0
var _power := -1.0
var _retry := false
var _aim := Vector3.ZERO


func _ready() -> void:
	bot.body = world.player
	bot.set_physics_process(false)
	add_child(bot)


func _physics_process(delta: float) -> void:
	var runner := world.runner
	if not runner.running():
		world.player.wish = Vector3.ZERO
		return
	if runner.objective != _for:
		_for = runner.objective
		_plan(_for, runner.challenge.tier)
	if _for is Duel:
		return
	if _for is Objective.Gates:
		_drive(_for)
	elif _for is Objective.Targets:
		_shoot(_for, delta)
	elif _for is Battle:
		bot.set_physics_process(_for.on() == 0)


## Tricks a player of this tier owns.
static func known(tier: int, category := -1, ball := -1) -> Array[StringName]:
	var out: Array[StringName] = []
	for t in Tricks.all:
		if t.tier <= tier and not t.is_basic() and t.id != &"sole_stall" and (category < 0 or t.category == category) and (ball < 0 or t.ball == ball):
			out.append(t.id)
	return out


func _plan(o: Objective, tier: int) -> void:
	if o is Duel:  # the moves of a good player, as far as this tier has them
		bot.set_physics_process(false)
		var moves := [&"stepover", &"scissors", &"la_croqueta", &"elastico"].filter(func(id: StringName) -> bool: return id in known(tier))
		o.brains[0] = DuelBrain.new(o, 0, 4, moves)
		return
	var r: Array[StringName] = []
	bot.touches_between = 1
	bot.stall_for = 0.8
	if o is Objective.Touches:
		r.append(&"head_juggle" if &"head" in o.parts else &"instep_juggle")
	elif o is Objective.Land:
		for i: int in o.each:
			r.append_array(o.ids)
	elif o is Objective.Sequence:
		r.assign(o.ids)
	elif o is Objective.Hold:
		r = [StringName("%s_stall" % o.part)]
		bot.stall_for = o.goal + 0.5
	elif o is Objective.Unique:
		r = known(tier, o.category, o.ball)
		if o.category < 0:
			r.sort_custom(func(a: StringName, b: StringName) -> bool: return Tricks.get_trick(a).difficulty < Tricks.get_trick(b).difficulty)
	elif o is Battle:  # everything there is, the hardest first and without filling touches
		bot.touches_between = 0
		r = known(tier, Trick.Category.AERIAL) + known(tier, Trick.Category.BODY)
		r.sort_custom(func(a: StringName, b: StringName) -> bool: return Tricks.get_trick(a).difficulty > Tricks.get_trick(b).difficulty)
	else:  # score and clean finishes: flick up, everything aerial, stalls, set it down for a ground trick
		r = known(tier, Trick.Category.AERIAL) + known(tier, Trick.Category.BODY)
		r.push_front(&"toe_flick")
		if o is Objective.Bank:
			r.append_array([&"foot_stall", &"ball_roll"])
	bot.routine = r
	bot.index = 0
	bot._home = world.runner.challenge.at
	bot.set_physics_process(not r.is_empty() and not (o is Objective.Gates or o is Objective.Targets))


func _drive(o: Objective.Gates) -> void:
	var p := world.player
	if o.done():
		return
	if p.play.ball_distance() > 2.2:
		p.wish = (world.ball.global_position - p.global_position).slide(Vector3.UP).normalized()
		return
	var g := o.gate(int(o.progress))
	var at := world.ball.global_position.lerp(p.global_position, 0.5)
	var local := g.affine_inverse() * world.ball.global_position
	if local.z > -0.1 and local.z < 6.0 and local.length() < 6.0:  # missed it: go round to the near side
		_retry = true
	if _retry and local.z < -1.2:
		_retry = false
	var goal := g * (Vector3(1.8 * signf(local.x) if absf(local.x) < o.width and local.z > 0.0 else 0.0, 0, -2.0) if _retry else Vector3(0, 0, 0.9))
	p.wish = (goal - at).slide(Vector3.UP).normalized()


func _shoot(o: Objective.Targets, delta: float) -> void:
	var p := world.player
	p.wish = Vector3.ZERO
	_wait -= delta
	if _wait > 0.0:
		return
	if _power >= 0.0:  # charging
		p.aim = _aim
		if p.play.charge >= _power * 0.8:
			p.play.release("shoot")
			_power = -1.0
			_wait = 1.8
		return
	if p.play.ball_distance() > 1.6:
		p.recall_ball()
		_wait = 0.8
		return
	if p.play.mode != Freestyle.Mode.GROUND or p.play.ball_in_air() or world.ball.linear_velocity.length() > 0.4:
		return
	var i := 0
	while not o.any and i in o.down:
		i += 1
	var goal := Vector3(o.points[i][0], o.points[i][1], o.points[i][2])
	var from := world.ball.global_position
	_aim = (goal - from).slide(Vector3.UP).normalized()
	p.heading = atan2(_aim.x, _aim.z)
	var best := INF
	var range_ := (goal - from).slide(Vector3.UP).length() - Football.RADIUS
	for step in 41:
		var path := world.ball.predict(120, from, p.play.strike_velocity(_aim, step / 40.0))
		for q in path:
			if (q - from).slide(Vector3.UP).length() >= range_:
				if absf(q.y - goal.y) < best:
					best = absf(q.y - goal.y)
					_power = step / 40.0
				break
	p.play.press("shoot")
