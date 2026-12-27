extends Screen
## A goal once more, from behind the net. Ends by itself or at a tap; `then` runs while the wipe hides the picture.

const BEFORE := 1.3  ## seconds
const AFTER := 0.45

var _until := 0.0
var _then: Callable


func setup(args: Dictionary) -> void:
	_then = args.then
	var replay := interface.world.replay
	replay.begin()
	replay.speed = 2  # half
	replay.post = args.post
	replay.time = maxf(args.at - replay.start() - BEFORE, 0.0)
	_until = replay.time + BEFORE + AFTER
	var all := frame(48, 34, 6)
	var tag := Ui.label(all, "Replay", "Title", Ui.INK)
	tag.uppercase = true
	tag.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	tag.add_theme_stylebox_override("normal", Ui.slab(Ui.ACCENT, 26, 0))
	Ui.label(all, "Tap to go on", "Overlay")


func enter() -> void:
	focus()


func _process(delta: float) -> void:
	super(delta)
	if interface.world.replay.time >= minf(_until, interface.world.replay.length()):
		go()


func go() -> void:
	set_process(false)
	if _then.is_valid():
		interface.through_dark(_then)
		_then = Callable()


func leave() -> void:
	interface.world.replay.end()
	super()


func back() -> bool:
	go()
	return true


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		go()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_accept"):
		get_viewport().set_input_as_handled()
		go()
