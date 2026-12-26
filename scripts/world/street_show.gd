class_name StreetShow
extends Node
## A good combo in the street makes people stop and stand in a circle. A clean finish earns tips from everyone, a drop
## costs a spectator. It is over when the player walks off or nothing happens for a while.

signal changed(people: int, tips: int)  ## 0 people: it is over

const START := 600  ## points of a running combo that turn heads
const RING := 4.4  ## metres from the middle to the people
const PLACES := 10
const REACH := 18.0  ## metres from which somebody comes
const FIRST := 3  ## people who stop at once
const LEASH := 5.0  ## metres the player can move away from the middle
const PATIENCE := 18.0  ## seconds without a combo
const VIEW := 0.65  ## metres kept free around the line from the camera to the player

var people: Array[Bystander] = []
var tips := 0
var middle := Vector3.INF  ## INF while there is no show
var _idle := 0.0
var _ask := 0.0  ## seconds until somebody can be called again

@onready var world: World = get_parent()
@onready var _crowd: Crowd = world.get_node("City/Crowd")
@onready var _player: Freestyler = world.get_node("Player")
@onready var _coins: Coins = $Coins


func _ready() -> void:
	Events.combo_changed.connect(_on_combo)
	Events.combo_milestone.connect(func(_points: int) -> void: _call_over(1))
	Events.combo_banked.connect(_on_banked)
	Events.challenge_started.connect(func(_c: Challenge) -> void: end())
	world.mode_changed.connect(end)  # also after travelling


func active() -> bool:
	return middle != Vector3.INF


func _on_combo(combo: Combo) -> void:
	_idle = 0.0
	if not active() and _ask <= 0.0 and combo.score() >= START and not world.runner.active():
		_ask = 2.0
		middle = _player.global_position
		tips = 0
		_call_over(FIRST)
		if people.is_empty():  # nobody around
			middle = Vector3.INF


func _on_banked(combo: Combo, points: int, clean: bool) -> void:
	if not active() or people.is_empty() or combo.score() < START:
		return
	if not clean:
		_send_off(people.pick_random())
		if people.is_empty():
			end()
		else:
			changed.emit(people.size(), tips)
		return
	var each := maxi(roundi(sqrt(points / 1000.0)), 1)
	tips += each * people.size()
	Progress.earn(each * people.size())
	for b in people:
		_coins.throw(b.global_position + Vector3.UP * 1.2, middle, each)
	_call_over(1)
	changed.emit(people.size(), tips)


## Everybody goes back to what they were doing.
func end() -> void:
	if not active():
		return
	middle = Vector3.INF
	for b in people.duplicate():
		_send_off(b)
	Progress.showed(tips)
	changed.emit(0, tips)


func _send_off(b: Bystander) -> void:
	people.erase(b)
	b.avatar.show()
	b.go_back()


## The closest people for whom there is a place in the circle and a free way to it.
func _call_over(count: int) -> void:
	if not active():
		return
	var space := world.get_world_3d().direct_space_state
	var free := range(PLACES).map(func(i: int) -> Vector3: return Vector3.BACK.rotated(Vector3.UP, TAU * i / PLACES))
	for b in people:
		free = free.filter(func(way: Vector3) -> bool: return (b.home(middle) - middle).normalized().dot(way) < 0.9)
	var around := _crowd.bodies().filter(func(b: Bystander) -> bool: return b.visible and not b.visiting() and b.global_position.distance_to(middle) < REACH)
	around.sort_custom(func(a: Bystander, b: Bystander) -> bool: return a.global_position.distance_squared_to(middle) < b.global_position.distance_squared_to(middle))
	var view := (-world.camera.global_basis.z).slide(Vector3.UP).normalized()
	for b: Bystander in around:
		if count == 0:
			break
		var from := (b.global_position - middle).slide(Vector3.UP).normalized()
		var wish := from + view  # close by, and where the player sees them
		free.sort_custom(func(x: Vector3, y: Vector3) -> bool: return x.dot(wish) > y.dot(wish))
		for way: Vector3 in free:
			if way.dot(from) < -0.2:  # they would have to go through the middle
				continue
			var at := Crowd.place_for(space, middle, way, RING)
			var back := b.global_position - at
			if at != Vector3.INF and Crowd.place_for(space, at, back.slide(Vector3.UP).normalized(), back.slide(Vector3.UP).length()) != Vector3.INF:
				b.visit(at, middle)
				people.append(b)
				free.erase(way)
				count -= 1
				break
	changed.emit(people.size(), tips)


func _physics_process(delta: float) -> void:
	_ask -= delta
	if not active():
		return
	if _player.play.combo.is_empty():
		_idle += delta
	people = people.filter(func(b: Bystander) -> bool: return b.visiting())
	if people.is_empty() or _idle > PATIENCE or _player.global_position.distance_to(middle) > LEASH:
		end()


## Whoever stands between the camera and the player is left out of the picture.
func _process(_delta: float) -> void:
	var camera := world.camera.global_position
	var line := _player.global_position - camera
	for b in people:
		var at := b.global_position - camera
		var along := clampf(at.slide(Vector3.UP).dot(line.slide(Vector3.UP)) / maxf(line.slide(Vector3.UP).length_squared(), 0.01), 0.0, 1.0)
		b.avatar.visible = (at - line * along).slide(Vector3.UP).length() > VIEW
