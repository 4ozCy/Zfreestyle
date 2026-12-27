class_name MotionLibrary
extends Resource
## Three minutes of captured movement, 30 poses a second, and what is needed to find the right moment in it.
## Built by tools/motion_library.py and tools/build_motion.gd. Every moment exists twice: numbers from `count` on mean its mirror image.

const FPS := 30.0
const BLOCK := 16  ## moments that are ruled out together
const TAKES := {&"any": 1, &"guard": 2}

@export var count := 0
@export var width := 0  ## numbers that describe a moment
@export var horizon: PackedFloat32Array = []  ## seconds ahead at which the path is compared
@export var clips := {}  ## name -> [first frame, frames]
@export var bones: PackedStringArray = []
@export var flip: PackedInt32Array = []  ## the bone on the other side
@export var turns: PackedVector4Array = []  ## local rotation of every bone in every frame
@export var hips: PackedVector3Array = []  ## from the point on the floor below the body
@export var speeds: PackedVector3Array = []  ## left, forward, turning
@export var phases: PackedFloat32Array = []
@export var rates: PackedFloat32Array = []  ## strides per second
@export var left: PackedInt32Array = []  ## frames until the take ends
@export var contacts: PackedByteArray = []  ## bit 0 left foot, bit 1 right foot stands
@export var use: PackedByteArray = []
@export var scale: PackedFloat32Array = []
@export var moments: PackedFloat32Array = []
@export var low: PackedFloat32Array = []  ## bounds of every block
@export var high: PackedFloat32Array = []


## Where a clip leaves the body, seen from where it starts: metres to the left, forward, and radians turned.
func path(clip: StringName, from := 0.0, to := INF) -> Vector3:
	var out := Vector3.ZERO
	var span: PackedInt32Array = clips[clip]
	for i in range(span[0] + int(from * FPS), span[0] + int(minf(to * FPS, span[1] - 1))):
		var step := speeds[i] / FPS
		out.z += step.z
		out += Vector3(step.x * cos(out.z) + step.y * sin(out.z), step.y * cos(out.z) - step.x * sin(out.z), 0)
	return out


## The moment closest to `want` that may be used for `kind`, or -1 when nothing beats `best`.
func search(want: PackedFloat32Array, kind: int, best: float) -> int:
	var found := -1
	for block in low.size() / width:
		var at := block * width
		var far := 0.0
		for k in width:
			var v := want[k]
			var off := maxf(low[at + k] - v, v - high[at + k])
			if off > 0.0:
				far += off * off
				if far >= best:
					break
		if far >= best:
			continue
		for i in range(block * BLOCK, mini((block + 1) * BLOCK, count * 2)):
			var frame := i % count
			if use[frame] & kind == 0 or left[frame] < 8:
				continue
			at = i * width
			far = 0.0
			for k in width:
				var off := want[k] - moments[at + k]
				far += off * off
				if far >= best:
					break
			if far < best:
				best = far
				found = i
	return found


func distance(moment: int, want: PackedFloat32Array) -> float:
	var out := 0.0
	for k in width:
		var off := want[k] - moments[moment * width + k]
		out += off * off
	return out
