class_name AutoQuality
extends Node
## Finds the resolution this phone draws smoothly: quickly down while the game stutters, carefully up when it runs well.

const SMOOTH := 57.0  ## frames per second that count as full speed
const POOR := 50.0
const WINDOW := 2.0  ## seconds per measurement
const PATIENCE := 4  ## smooth measurements in a row before a finer picture is tried
const HITCHES := 3  ## slowest frames of a measurement that do not count
const REST := 150  ## measurements until fewer pixels get another chance, phones slow down when they are warm

@onready var world: World = get_parent()

var _frames: PackedFloat32Array = []
var _sum := 0.0
var _last := 0
var _calm := 0
var _limit := 0  ## the finest level still worth trying
var _before := -1  ## level and frame rate before the last step down
var _before_fps := 0.0
var _settled := 0  ## measurements left to rest, because fewer pixels did not help and something else is slow


func _ready() -> void:
	Settings.changed.connect(func(key: String) -> void:
		if key == "auto_quality":
			_limit = 0
			_settled = 0)


func _process(_delta: float) -> void:
	var now := Time.get_ticks_usec()
	var frame := (now - _last) / 1e6
	_last = now
	if not Settings.values.auto_quality or world.mode != World.Mode.PLAY or get_viewport().disable_3d or frame > 0.5:  # menus, loading, back from another app
		_frames.clear()
		_sum = -2.0  # let things settle first
		return
	_sum += frame
	if _sum > 0.0:
		_frames.append(frame)
	if _sum > WINDOW:
		var finest := Settings.finest()
		_limit = maxi(_limit, finest)
		var level := judge(rate(_frames), maxi(Settings.values.auto_level, finest))
		if level != Settings.values.auto_level:
			Settings.set_value("auto_level", level)
			Settings.save()
			_sum = -0.5
		else:
			_sum = 0.0
		_frames.clear()


## Frames per second. Not from the middle frame: a phone that needs 20 ms shows frames of 16 and 33 ms in turns.
static func rate(frames: PackedFloat32Array) -> float:
	frames.sort()
	var kept := maxi(frames.size() - HITCHES, 1)
	var sum := 0.0
	for i in kept:
		sum += frames[i]
	return kept / sum


## The level to use next, 0 = finest.
func judge(fps: float, level: int) -> int:
	_settled = maxi(_settled - 1, 0)
	if fps < POOR and _settled == 0:
		_calm = 0
		if _before >= 0 and fps < _before_fps * 1.06:
			_settled = REST
			return _before
		_before = level
		_before_fps = fps
		_limit = level + 1
		return mini(level + (3 if fps < 20.0 else 2 if fps < 34.0 else 1), Settings.LINES.size() - 1)
	_before = -1
	_calm = _calm + 1 if fps > SMOOTH else 0
	if _calm >= PATIENCE and level > _limit:
		_calm = 0
		return level - 1
	return level
