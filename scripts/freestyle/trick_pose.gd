class_name TrickPose
extends Node
## Translates the state of Freestyle into a BodyRig pose every rendered frame.

const SWITCH_TIME := 0.09

var _stance := 0.0
var _look := 0.0
var _arms := 0.0
var _last: Array[Transform3D] = [Transform3D.IDENTITY, Transform3D.IDENTITY]  ## previous output per foot
var _from: Array[Transform3D] = [Transform3D.IDENTITY, Transform3D.IDENTITY]
var _switch: Array[float] = [1.0, 1.0]
var _driven: Array[int] = [0, 0]  ## 0 = standing, otherwise a number per trick instance
var _stamp := 0
var _pelvis := Vector3.ZERO
var _pelvis_rot := Vector3.ZERO
var _chest := Vector3.ZERO
var _hands: Array[Vector3] = [Vector3(0.36, -0.36, 0.08), Vector3(0.36, -0.36, 0.08)]
var _clock := 0.0
var _settle := 0.0  ## time left to straighten up slowly after a stall, so the ball clears the body

@onready var body: Freestyler = owner
@onready var play: Freestyle = owner.get_node("Freestyle")
@onready var rig: BodyRig = owner.get_node("Avatar").rig


func _ready() -> void:
	play.trick_started.connect(func(_t: Trick) -> void: _stamp += 1)


func _process(delta: float) -> void:
	if body.ball == null:
		return
	_clock += delta
	var root := rig.get_skeleton().get_global_transform_interpolated().orthonormalized()
	var inv := root.affine_inverse()
	var ball_world := body.ball.get_global_transform_interpolated().origin
	var ball := inv * ball_world
	var cur := play.cur
	var t := play.t - (1.0 - Engine.get_physics_interpolation_fraction()) / Engine.physics_ticks_per_second
	var active := play.mode in [Freestyle.Mode.AIR, Freestyle.Mode.STALL] and body.velocity.length() < 3.6 or cur != null
	_stance = move_toward(_stance, 1.0 if active else 0.0, delta / (0.10 if active else 0.18))

	var p := rig.pose
	p.stance = smoothstep(0.0, 1.0, _stance)
	p.body = p.stance
	var contact := inv * play.contact if cur and cur.ball == Trick.Ball.AIR else ball
	for i in 2:
		_foot(i, cur, t, ball, contact, root, p, delta)
	_torso(cur, t, ball, delta, p)
	var near := clampf(remap(ball.length(), 3.5, 6.0, 1.0, 0.0), 0.0, 1.0)
	var want := near * (0.9 if active else 0.55 if play.mode == Freestyle.Mode.GROUND else 0.35) if ball.z > -0.4 and not body.avatar.gesturing() else 0.0
	_look = move_toward(_look, want, delta * 4.0)
	p.look = _look
	p.look_at = ball_world
	if cur and cur.part == &"head" and t > -0.12:  # offer the forehead
		p.look_at = root * (rig.carry.get(&"head", Vector3(0, 1.9, 0.1)) + Vector3(0, 0.25, 1.0))
	elif cur and cur.part == &"neck":
		p.look = 0.0


func _foot(i: int, cur: Trick, t: float, ball: Vector3, contact: Vector3, root: Transform3D, p: BodyRig.Pose, delta: float) -> void:
	var target := rig.stance_foot(i, root)
	var source := 0
	var weight := 0.0
	var keys: Array = [] if cur == null else cur.keys.get("foot" if i == play.side else "other", [])
	if TrickMotion.active(keys, t):
		var f := TrickMotion.Frame.new()
		f.side = BodyRig.SIDE[i]
		f.contact = contact
		f.ball = contact if cur.ball == Trick.Ball.AIR and t < 0.0 else ball
		f.stance = target
		target = TrickMotion.foot(keys, t, f)
		source = _stamp
		weight = 1.0
	elif play.mode == Freestyle.Mode.AIR and (cur == null or t > cur.recover) and i == 1 - play.side:
		var ready := _ready_foot(i, target, root)
		if ready != target:
			target = ready
			source = -1
			weight = 1.0
	elif _stance < 0.5 and i == play.dribble.foot and play.mode == Freestyle.Mode.GROUND:
		weight = _dribble_foot(i, ball, p)
		if weight > 0.0:
			return
	if source != _driven[i]:
		_from[i] = _last[i]
		_switch[i] = 0.0
		if source == 0:  # back on the ground: stand where the foot came down
			var w := root * _last[i].origin
			rig.plant_foot(i, w, root.basis.get_euler().y + _last[i].basis.get_euler().y)
			target = rig.stance_foot(i, root)
		_driven[i] = source
	if _switch[i] < 1.0:
		_switch[i] = minf(_switch[i] + delta / SWITCH_TIME, 1.0)
		target = _from[i].interpolate_with(target, smoothstep(0.0, 1.0, _switch[i]))
		weight = 1.0
	target.origin.y = maxf(target.origin.y, BodyRig.ANKLE + minf(rig.ground[i], 0.0)) if body.is_on_floor() else target.origin.y
	p.foot_xf[i] = target
	p.foot_weight[i] = weight
	p.knee_out[i] = clampf(target.basis.y.x * BodyRig.SIDE[i] * 1.1, -0.9, 0.9) * weight
	_last[i] = target if weight > 0.0 or _stance > 0.5 else rig.stance_foot(i, root)


## The free foot lifts to meet a falling ball before the player commits to a touch.
func _ready_foot(i: int, stand: Transform3D, root: Transform3D) -> Transform3D:
	var f := body.ball.fall(Freestyle.FOOT.y, 0.4)
	if f.w == INF:
		return stand
	var at := root.affine_inverse() * Vector3(f.x, f.y, f.z)
	if at.slide(Vector3.UP).length() > 0.75:
		return stand
	var up := BodyRig.foot_at(at + Vector3(0, -0.20, -0.06), Vector3(0.1, 0, 0), &"instep", BodyRig.SIDE[i])
	return stand.interpolate_with(up, smoothstep(0.34, 0.06, f.w) * 0.6)


## Lets the stride meet the ball on dribbling touches.
func _dribble_foot(i: int, ball: Vector3, p: BodyRig.Pose) -> float:
	var d := play.dribble
	var w := maxf(smoothstep(0.12, 0.0, d.next_touch), smoothstep(0.16, 0.03, d.since_touch))
	if w <= 0.0 or ball.length() > 1.1:
		p.foot_weight[i] = 0.0
		return 0.0
	var dir := rig.get_skeleton().global_basis.inverse() * d.push_dir
	var s := BodyRig.SIDE[i]
	var patch := &"instep" if dir.z > 0.75 else &"inside" if dir.x * s < 0.0 else &"outside"
	if dir.z < -0.2:
		patch = &"sole"
	var behind := ball - Vector3(dir.x, 0, dir.z).normalized() * 0.115
	if patch == &"sole":
		behind = ball + Vector3(0, 0.112, 0)
	var xf := BodyRig.foot_at(behind, Vector3(-0.1, 0.25 if patch == &"inside" else 0.0, 0.0), patch, s)
	xf.origin.y = maxf(xf.origin.y, BodyRig.ANKLE)
	p.foot_xf[i] = xf
	p.foot_weight[i] = w * 0.75
	p.knee_out[i] = 0.0
	_last[i] = xf
	return w


func _torso(cur: Trick, t: float, ball: Vector3, delta: float, p: BodyRig.Pose) -> void:
	var s := BodyRig.SIDE[play.side]
	var m := Vector3(1, s, s)
	var breathe := sin(_clock * 2.1)
	var pelvis := Vector3(0, -0.045 + breathe * 0.006, -0.01)
	var pelvis_rot := Vector3(0.05, 0, 0)
	var chest := Vector3(0.10 + breathe * 0.01, 0, 0)
	var hands: Array[Vector3] = [Vector3(0.35, -0.35, 0.09 + breathe * 0.01), Vector3(0.35, -0.35, 0.09 - breathe * 0.01)]
	# weight shifts onto the standing leg while the other one works
	for i in 2:
		var lift := clampf((p.foot_xf[i].origin.y - BodyRig.ANKLE) / 0.3, 0.0, 1.0) * p.foot_weight[i]
		var other := clampf((p.foot_xf[1 - i].origin.y - BodyRig.ANKLE) / 0.3, 0.0, 1.0) * p.foot_weight[1 - i]
		if lift > other:
			pelvis.x -= BodyRig.SIDE[i] * 0.055 * lift
			chest.z -= BodyRig.SIDE[i] * 0.05 * lift
			hands[1 - i] += Vector3(0.05, 0.10, 0.03) * lift
			hands[i] += Vector3(0.06, 0.08, -0.05) * lift
	if cur:
		var k := cur.keys
		if k.has("pelvis"):
			pelvis += TrickMotion.value(k.pelvis, t, 1) * Vector3(s, 1, 1)
			pelvis_rot += TrickMotion.value(k.pelvis, t, 2) * m
		if k.has("chest"):
			chest += TrickMotion.value(k.chest, t) * m
		for h: Array in [["hand", play.side], ["hand2", 1 - play.side]]:
			if k.has(h[0]) and TrickMotion.active(k[h[0]], t):
				hands[h[1]] = TrickMotion.value(k[h[0]], t)
		if play.mode == Freestyle.Mode.STALL and play.stall_part != &"sole":  # arms and hips fight for balance
			var b := play.balance
			chest += Vector3(b.y * 0.10, 0, b.x * -0.14)
			hands[0].y += b.x * 0.22
			hands[1].y -= b.x * 0.22
			hands[0].z -= b.y * 0.15
			hands[1].z -= b.y * 0.15
	var reach := Vector3.ZERO
	if cur and cur.ball == Trick.Ball.AIR and cur.part != &"foot":  # move the body part to the ball, not the ball to the body
		var miss := rig.get_skeleton().get_global_transform_interpolated().affine_inverse() * play.contact - cur.meet * Vector3(s, 1, 1)
		reach = miss.limit_length(0.14) * smoothstep(-0.14, -0.01, t) * smoothstep(0.22, 0.03, t)
	_settle = 0.4 if play.mode == Freestyle.Mode.STALL and play.stall_part in [&"chest", &"neck"] else _settle - delta
	var ease := 1.0 - exp((-5.0 if cur == null and _settle > 0.0 else -22.0) * delta)
	_pelvis = _pelvis.lerp(pelvis, ease)
	_pelvis_rot = _pelvis_rot.lerp(pelvis_rot, ease)
	_chest = _chest.lerp(chest, ease)
	for i in 2:
		_hands[i] = _hands[i].lerp(hands[i], 1.0 - exp(-14.0 * delta))
	p.pelvis = _pelvis + reach
	p.pelvis_rot = _pelvis_rot
	p.chest_rot = _chest
	p.hands = _hands
	_arms = move_toward(_arms, p.stance, delta * 7.0)
	p.arms = _arms
