class_name TrickPose
extends Node
## Translates the body's movement and the state of Freestyle into a BodyRig pose every rendered frame:
## authored trick keys, planted, flying or resting feet, and the weight that ties them together.

const READY := Vector3(0.20, -0.39, 0.15)  ## hands while playing: out, up, forward from the shoulder
const LAG := 0.04  ## seconds the torso springs trail behind their keys, so the keys are read this much ahead
const AHEAD := 0.09  ## seconds the hips are ahead of the feet: the weight is over a foot when it lands
const REST_AFTER := 1.3  ## seconds of standing before a foot settles on the ball

enum Foot { STAND = 0, REACH = -1, FLY = -2, REST = -3 }  ## what drives a foot; positive = a trick, by its number

## Jump poses at take-off, at the top and before landing: leading foot, trailing foot, pelvis, chest, hands.
const JUMP: Array = [
	[Vector3(0.10, 0.17, 0.14), Vector3(0.10, 0.05, -0.12), Vector3(-0.05, 0, 0), Vector3(-0.10, 0, 0), Vector3(0.24, 0.06, 0.30)],
	[Vector3(0.12, 0.34, 0.20), Vector3(0.12, 0.24, -0.20), Vector3(0.12, 0, 0), Vector3(0.24, 0, 0), Vector3(0.41, -0.02, 0.08)],
	[Vector3(0.13, 0.10, 0.12), Vector3(0.13, 0.08, -0.04), Vector3(0.10, 0, 0), Vector3(0.16, 0, 0), Vector3(0.38, -0.10, 0.10)],
]
const JUMP_TOES: Array[Vector2] = [Vector2(-0.45, -0.85), Vector2(-0.25, -0.75), Vector2(0.05, -0.15)]

var _playing := 0.0  ## torso and arms: 0 = clip, 1 = pose
var _planted := 0.0
var _stride := 0.0  ## keeping it up on the move: the captured walk and run under the touches
var _flying := 0.0
var _look := 0.0
var _driven: Array[int] = [Foot.STAND, Foot.STAND]
var _tricks := 0
var _lead := 0  ## the foot in front during a jump
var _air_time := 0.0
var _poise := 0.0  ## 1 = holding the ball on one leg: arms and torso balance as they were recorded
var _still := 0.0  ## seconds the body and the ball have been resting
var _clock := 0.0
var _settle := 0.0  ## time left to straighten up slowly after a stall, so the ball clears the body
var _drop := Vector4(0, 0, 0, INF)  ## where and when the ball comes down to foot height
var _soon: PackedVector3Array = [Vector3.ZERO, Vector3.ZERO]  ## where the feet will be in AHEAD seconds
var _touching: Array[float] = [0.0, 0.0]  ## reaching for the ball while dribbling
var _patch: Array[StringName] = [&"instep", &"instep"]  ## with what
var _sideways := 0.0  ## pelvis over the standing leg
var _guard := 0.0  ## low and wide in front of somebody with the ball

var _motion := Spring.new()  ## follows the velocity; its speed is the acceleration without the noise
var _bob := Spring.new()
var _turn := Spring.new()
var _pelvis := Spring.new()
var _pelvis_rot := Spring.new()
var _chest := Spring.new()
var _hands: Array[Spring] = [Spring.new(), Spring.new()]

@onready var body: Freestyler = owner
@onready var play: Freestyle = owner.get_node("Freestyle")
@onready var rig: BodyRig = owner.get_node("Avatar").rig


func _ready() -> void:
	for h in _hands:
		h.value = READY
	play.trick_started.connect(func(_t: Trick) -> void: _tricks += 1)
	play.line_changed.connect(func() -> void: _tricks += 1)
	body.landed.connect(func(strength: float) -> void: _bob.speed.y -= strength * 6.5)


func _process(delta: float) -> void:
	if body.ball == null:
		return
	_clock += delta
	var root := rig.get_skeleton().get_global_transform_interpolated().orthonormalized()
	var inv := root.affine_inverse()
	var ball_world := body.ball.get_global_transform_interpolated().origin
	var ball := inv * ball_world
	rig.ball = ball
	var cur := play.cur
	var t := play.t - (1.0 - Engine.get_physics_interpolation_fraction()) / Engine.physics_ticks_per_second
	var speed := body.velocity.slide(Vector3.UP).length()
	var captured := cur != null and cur.is_captured(t)
	var active := (play.mode in [Freestyle.Mode.AIR, Freestyle.Mode.STALL] and speed < 3.6 or cur != null) and not captured
	var on_the_run := active and play.mode == Freestyle.Mode.AIR and body.wish != Vector3.ZERO and speed > (0.9 if _stride > 0.0 else 1.3) and (cur == null or cur.is_basic())
	_stride = move_toward(_stride, 1.0 if on_the_run else 0.0, delta / 0.18)
	var grounded := body.is_on_floor()
	_air_time = 0.0 if grounded or active else _air_time + delta
	var flying := _air_time > 0.05 and body.floor_y < body.global_position.y + 0.5
	var standing := grounded and speed < 0.4 and body.avatar.motion.resting()
	var planted := (active or standing) and not on_the_run
	_playing = move_toward(_playing, 1.0 if active else 0.0, delta / (0.14 if active else 0.12 if captured else 0.26))
	if _planted == 0.0 and planted:
		rig.plant_foot(0, root)
		rig.plant_foot(1, root)
	_planted = move_toward(_planted, 1.0 if planted else 0.0, delta / (0.10 if active else 0.16))
	_flying = move_toward(_flying, 1.0 if flying else 0.0, delta / (0.10 if flying else 0.22))
	var resting: bool = standing and not active and play.mode == Freestyle.Mode.GROUND and body.ball.linear_velocity.length() < 0.2
	_still = _still + delta if resting else 0.0
	_drop = body.ball.fall(Tricks.FOOT.y) if active and play.mode == Freestyle.Mode.AIR and (cur == null or t > 0.0) else Vector4(0, 0, 0, INF)

	var p := rig.pose
	p.stance = smoothstep(0.0, 1.0, _planted)
	p.body = smoothstep(0.0, 1.0, maxf(_playing, _flying)) * (1.0 - 0.75 * _stride)
	p.arms = smoothstep(0.0, 1.0, maxf(_playing, _flying)) * (1.0 - 0.6 * _stride)
	_poise = move_toward(_poise, 1.0 if play.mode == Freestyle.Mode.STALL and play.stall_part in [&"foot", &"thigh"] else 0.0, delta / 0.4)
	p.body *= 1.0 - 0.55 * _poise
	p.arms *= 1.0 - 0.55 * _poise
	var contact := inv * play.contact if cur and cur.ball == Trick.Ball.AIR else ball
	for i in 2:
		_foot(i, cur, t, flying, ball, contact, root, delta, p)
	_weight(cur, t, inv, delta, p)
	_torso(cur, t, inv, delta, p)
	var near := clampf(remap(ball.length(), 3.5, 6.0, 1.0, 0.0), 0.0, 1.0)
	var want := near * (0.9 if active else 0.55 if play.mode == Freestyle.Mode.GROUND else 0.35) if ball.z > -0.4 and not flying and not captured and (play.mode == Freestyle.Mode.STALL or not body.avatar.gesturing()) else 0.0
	_look = move_toward(_look, want, delta * 3.0)
	p.look = smoothstep(0.0, 1.0, _look)
	p.look_at = ball_world
	if cur and cur.part == &"head" and t > -0.12:  # offer the forehead
		p.look_at = root * (rig.carry.get(&"head", Vector3(0, 1.9, 0.1)) + Vector3(0, 0.25, 1.0))
	elif cur and cur.part == &"neck":
		p.look_at = root * Vector3(0, 0.6, 1.4)


# --- feet -------------------------------------------------------------------------
func _foot(i: int, cur: Trick, t: float, flying: bool, ball: Vector3, contact: Vector3, root: Transform3D, delta: float, p: BodyRig.Pose) -> void:
	var keys: Array = [] if cur == null else cur.keys.get("foot" if i == play.side else "other", [])
	var working := TrickMotion.active(keys, t) and not (cur.clip == &"" and cur.is_captured(t))
	var source: int = _tricks if working else Foot.STAND
	if working and source != _driven[i]:
		rig.plant_foot(i, root)  # the trick starts from wherever the foot is, even in mid-stride
	var target := rig.stance_foot(i, root)
	var weight := 0.0
	_soon[i] = target.origin
	if working:
		var f := TrickMotion.Frame.new()
		f.side = BodyRig.SIDE[i]
		f.contact = contact
		f.ball = contact if cur.ball == Trick.Ball.AIR and t < 0.0 else ball
		f.stance = target
		f.rush = play.rush
		f.start = root.affine_inverse() * play.start_frame()
		target = TrickMotion.foot(keys, t, f)
		_soon[i] = TrickMotion.foot(keys, minf(t + AHEAD, keys[-1][0]), f).origin
	elif flying:
		if _driven[i] != Foot.FLY and _driven[1 - i] != Foot.FLY:
			_lead = 0 if body.avatar.motion.phase < 0.5 else 1
		target = _flying_foot(i)
		source = Foot.FLY
	elif play.mode == Freestyle.Mode.AIR and (cur == null or t > cur.recover) and i == 1 - play.side and _within_reach(root):
		var at := root.affine_inverse() * Vector3(_drop.x, _drop.y, _drop.z)
		var up := BodyRig.foot_at(at + Vector3(0, -0.20, -0.06), Vector3(0.1, 0, 0), &"instep", BodyRig.SIDE[i])
		target = target.interpolate_with(up, smoothstep(0.42, 0.08, _drop.w) * 0.75)  # lifts to meet the ball before the player commits
		source = Foot.REACH
	elif _still > REST_AFTER and i == (0 if ball.x > 0.0 else 1) and absf(ball.x) < 0.3 and ball.z > 0.22 and ball.z < 0.62:
		target = BodyRig.foot_at(ball + Vector3(0, 0.112, -0.02), Vector3(-0.12, 0.05, 0), &"sole", BodyRig.SIDE[i])
		source = Foot.REST
	elif cur == null:
		weight = _dribble_foot(i, ball, delta, p)
	if source != _driven[i]:
		_driven[i] = source
		rig.release_foot(i)
		if source == Foot.STAND:
			rig.plant_foot(i, root)
			target = rig.stance_foot(i, root)
	if weight > 0.0:
		return
	if source != Foot.STAND:
		weight = 1.0
		if body.is_on_floor():
			target.origin.y = maxf(target.origin.y, BodyRig.ANKLE + minf(rig.ground[i], 0.0))
	p.foot_xf[i] = target
	p.foot_weight[i] = weight
	p.knee_out[i] = clampf(target.basis.y.x * BodyRig.SIDE[i] * 1.1, -0.9, 0.9) * weight


func _within_reach(root: Transform3D) -> bool:
	return _drop.w < 0.45 and (root.origin - Vector3(_drop.x, 0, _drop.z)).slide(Vector3.UP).length() < 0.75


## Between the three jump poses, by how fast the body still rises or already falls.
func _in_jump(column: int) -> Vector3:
	var u := clampf(body.velocity.y / body.jump_velocity, -1.0, 1.0)
	return (JUMP[1][column] as Vector3).lerp(JUMP[0 if u > 0.0 else 2][column], u * u)


func _flying_foot(i: int) -> Transform3D:
	var u := clampf(body.velocity.y / body.jump_velocity, -1.0, 1.0)
	var toes := JUMP_TOES[1].lerp(JUMP_TOES[0 if u > 0.0 else 2], u * u)
	var leading := i == _lead
	return BodyRig.foot_at(_in_jump(0 if leading else 1) * Vector3(BodyRig.SIDE[i], 1, 1), Vector3(toes.x if leading else toes.y, 0.1, 0), &"ankle", BodyRig.SIDE[i])


## Lets the stride meet the ball on dribbling touches.
func _dribble_foot(i: int, ball: Vector3, delta: float, p: BodyRig.Pose) -> float:
	var d := play.dribble
	var near := 0.0
	if i == d.foot and _playing < 0.5 and play.mode == Freestyle.Mode.GROUND:
		near = maxf(smoothstep(0.14, 0.0, d.next_touch), smoothstep(0.16, 0.03, d.since_touch)) * smoothstep(1.1, 0.8, ball.length())
	if _touching[i] > 0.0 and rig.contact[i] and (near <= 0.0 or d.since_touch > 0.02 and d.since_touch < d.next_touch):  # comes down where it is after the touch
		_touching[i] = 0.0
		rig.release_foot(i)
	else:
		_touching[i] = move_toward(_touching[i], near, delta / 0.12)
	var w := smoothstep(0.0, 1.0, _touching[i])
	if w <= 0.0:
		return 0.0
	var dir := rig.get_skeleton().global_basis.inverse() * d.push_dir
	var s := BodyRig.SIDE[i]
	if w < 0.1:  # one touch, one part of the shoe
		_patch[i] = &"sole" if dir.z < -0.2 else &"instep" if dir.z > 0.75 else &"inside" if dir.x * s < 0.0 else &"outside"
	var patch := _patch[i]
	var behind := ball - Vector3(dir.x, 0, dir.z).normalized() * 0.115
	if patch == &"sole":
		behind = ball + Vector3(0, 0.112, 0)
	var xf := BodyRig.foot_at(behind, Vector3(-0.1, 0.25 if patch == &"inside" else 0.0, 0.0), patch, s)
	xf.origin.y = maxf(xf.origin.y, BodyRig.ANKLE)
	p.foot_xf[i] = xf
	p.foot_weight[i] = w * 0.75
	p.knee_out[i] = 0.0
	return w


# --- weight ------------------------------------------------------------------------
## Leaning into every change of speed, giving in the knees, shoulders that turn before the hips.
func _weight(cur: Trick, t: float, inv: Transform3D, delta: float, p: BodyRig.Pose) -> void:
	_motion.step(body.velocity.slide(Vector3.UP), 2.6, 1.0, delta)
	var push := (inv.basis * _motion.speed).limit_length(14.0) * lerpf(0.25, 0.5, _playing)  # captured motion brings its own lean
	var lean := Vector2(push.x, push.z) * 0.019
	var gap := 0.0
	if body.wish.length() > 0.1 and play.root_motion == Vector3.INF and not body.close_control:
		gap = clampf(angle_difference(body.heading, atan2(body.wish.x, body.wish.z)) * 0.45, -0.5, 0.5)

	var sink := -0.0045 * push.length()
	var load := smoothstep(0.42, 0.12, _drop.w)  # the knees take the falling ball's rhythm
	var strike := 0.0
	if cur and cur.ball == Trick.Ball.AIR and not cur.stall:
		strike = smoothstep(-0.10, 0.0, t) * smoothstep(0.24, 0.06, t)
		load = maxf(load, smoothstep(0.0, -0.10, t))
	sink += -0.05 * load + 0.02 * strike
	_bob.step(Vector3(0, sink, 0), 2.3, 0.5, delta)
	_bob.value.y = maxf(_bob.value.y, -0.24)
	for i in 2:
		p.heel[i] = strike * 0.7 * (1.0 - p.foot_weight[i]) if play.mode != Freestyle.Mode.STALL else 0.0
	_turn.step(Vector3(-lean.y * 0.3, gap, 0), 3.0, 0.75, delta)

	var steady := 1.0  # a ball on its way to the chest or head needs the body where the trick expects it
	if cur and cur.ball == Trick.Ball.AIR and cur.part != &"foot":
		steady = 1.0 - smoothstep(-0.16, -0.03, t) * smoothstep(0.20, 0.05, t)
	var aside := 0.0
	if play.mode == Freestyle.Mode.AIR:  # over the standing leg before the other one works
		aside = -BodyRig.SIDE[play.side if cur and t < 0.0 else 1 - play.side] * 0.045 * load
	elif _still > REST_AFTER:
		aside = -BodyRig.SIDE[0 if _driven[0] == Foot.REST else 1] * 0.05
	_sideways = lerpf(_sideways, aside, 1.0 - exp(-7.0 * delta))
	_guard = move_toward(_guard, 1.0 if body.guarding and cur == null else 0.0, delta * 5.0)
	rig.spread = _guard * 0.17
	p.sway = Vector3(lean.x * 0.35 + _sideways, _bob.value.y - _guard * 0.09, lean.y * 0.35 - _guard * 0.04) * steady
	p.sway_rot = Vector3(lean.y, 0, -lean.x - _sideways * 0.9) * steady
	p.sway_chest = (_turn.value + Vector3(_guard * 0.24, 0, _sideways * 1.6)) * steady


func _torso(cur: Trick, t: float, inv: Transform3D, delta: float, p: BodyRig.Pose) -> void:
	var s := BodyRig.SIDE[play.side]
	var m := Vector3(1, s, s)
	var breathe := sin(_clock * 2.1)
	var pelvis := Vector3(0, -0.045 + breathe * 0.005, -0.01)
	var pelvis_rot := Vector3(0.05, 0, 0)
	var chest := Vector3(0.09 + breathe * 0.012, 0, 0)
	var hands: Array[Vector3] = [READY, READY]
	# the arms answer the legs: opposite hand forward, same side back and out
	for i in 2:
		var lift := clampf((p.foot_xf[i].origin.y - BodyRig.ANKLE) / 0.3, 0.0, 1.0) * p.foot_weight[i]
		var other := clampf((p.foot_xf[1 - i].origin.y - BodyRig.ANKLE) / 0.3, 0.0, 1.0) * p.foot_weight[1 - i]
		if lift > other:
			pelvis.x -= BodyRig.SIDE[i] * 0.055 * lift
			pelvis_rot.y += BodyRig.SIDE[i] * -0.10 * lift
			chest.z -= BodyRig.SIDE[i] * 0.07 * lift
			chest.y += BodyRig.SIDE[i] * 0.16 * lift
			var high := smoothstep(0.45, 0.95, p.foot_xf[i].origin.y) * p.foot_weight[i]  # the body leans back against a leg that goes up
			pelvis_rot.x -= 0.10 * high
			chest.x -= 0.10 * high
			pelvis.z += 0.03 * high
			hands[1 - i] += Vector3(0.02, 0.09, 0.09) * lift
			hands[i] += Vector3(0.10, 0.03, -0.20) * lift
	if cur and cur.ball == Trick.Ball.GROUND:  # over the foot that carries, shoulders against hips, arms against legs
		var load := [0.0, 0.0]
		for i in 2:
			load[i] = 0.02 + smoothstep(BodyRig.ANKLE + 0.12, BodyRig.ANKLE + 0.01, _soon[i].y - rig.ground[i])
		var over: Vector3 = (_soon[0] * load[0] + _soon[1] * load[1]) / (load[0] + load[1])
		var stride := _soon[0].z - _soon[1].z
		var wide := (_soon[0] - _soon[1]).slide(Vector3.UP).length()
		over.x = clampf(over.x, -0.34, 0.34)
		pelvis += Vector3(over.x * 0.75, -0.03 - 0.16 * smoothstep(0.25, 0.8, wide), clampf(over.z, -0.25, 0.25) * 0.7)
		pelvis_rot += Vector3(0.08, -0.40 * stride, over.x * 0.45)
		chest += Vector3(0.10 + 0.20 * smoothstep(0.3, 0.8, wide), 0.85 * stride, over.x * 0.6)
		for i in 2:
			var away := maxf(-over.x * BodyRig.SIDE[i], 0.0)
			hands[i] += Vector3(0.35 * away, 0.12 * away, -0.45 * stride * BodyRig.SIDE[i])
	var early := t + LAG
	if _flying > _playing:
		pelvis_rot = _in_jump(2)
		chest = _in_jump(3)
		hands = [_in_jump(4), _in_jump(4)]
		hands[1 - _lead].z += 0.10
		hands[_lead].z -= 0.12
	elif cur:
		var k := cur.keys
		if k.has("pelvis"):
			pelvis += TrickMotion.value(k.pelvis, early, 1) * Vector3(s, 1, 1)
			pelvis_rot += TrickMotion.value(k.pelvis, early, 2) * m
		if k.has("chest"):
			chest += TrickMotion.value(k.chest, early) * m
		for h: Array in [["hand", play.side], ["hand2", 1 - play.side]]:
			if k.has(h[0]) and TrickMotion.active(k[h[0]], early):
				hands[h[1]] = hands[h[1]].lerp(TrickMotion.value(k[h[0]], early), 0.8)
		if play.mode == Freestyle.Mode.STALL and play.stall_part != &"sole":  # arms and hips fight for balance
			var b := play.balance
			chest += Vector3(b.y * 0.10, 0, b.x * -0.14)
			hands[0].y += b.x * 0.22
			hands[1].y -= b.x * 0.22
			hands[0].z -= b.y * 0.15
			hands[1].z -= b.y * 0.15
	# nobody balances without moving
	var drift := Vector3(sin(_clock * 1.7), sin(_clock * 2.3 + 1.0), sin(_clock * 1.1 + 2.0))
	chest += Vector3(drift.y, drift.z, drift.x) * 0.018
	hands[0] += drift * 0.022
	hands[1] += Vector3(drift.z, drift.x, drift.y) * 0.022
	# loose arms: they lag behind the body and float up when it drops
	var drag := (inv.basis * _motion.speed).limit_length(14.0) * -0.005
	for i in 2:
		hands[i] += Vector3(drag.x * BodyRig.SIDE[i], clampf(-_bob.speed.y * 0.12, -0.08, 0.16), drag.z)
	var reach := Vector3.ZERO
	if cur and cur.ball == Trick.Ball.AIR and cur.part != &"foot":  # move the body part to the ball, not the ball to the body
		var miss := inv * play.contact - cur.meet * Vector3(s, 1, 1)
		reach = miss.limit_length(0.14) * smoothstep(-0.14, -0.01, t) * smoothstep(0.22, 0.03, t)
	_settle = 0.4 if play.mode == Freestyle.Mode.STALL and play.stall_part in [&"chest", &"neck"] else _settle - delta
	var quick := 1.3 if cur == null and _settle > 0.0 else 4.6
	p.pelvis = _pelvis.step(pelvis, quick, 0.8, delta) + reach
	p.pelvis_rot = _pelvis_rot.step(pelvis_rot, quick, 0.8, delta)
	p.chest_rot = _chest.step(chest, quick, 0.75, delta)
	for i in 2:
		p.hands[i] = _hands[i].step(hands[i], 3.2, 0.6, delta)
