class_name Interface
extends CanvasLayer
## Opens and closes screens over the running world and decides what that means for pause and player control.

const SCREENS := {
	"menu": preload("res://scenes/ui/main_menu.tscn"), "pause": preload("res://scenes/ui/pause_menu.tscn"), "confirm": preload("res://scenes/ui/confirm.tscn"),
	"trickbook": preload("res://scenes/ui/trickbook.tscn"), "challenges": preload("res://scenes/ui/challenges.tscn"), "card": preload("res://scenes/ui/challenge_card.tscn"),
	"result": preload("res://scenes/ui/challenge_result.tscn"), "wardrobe": preload("res://scenes/ui/wardrobe.tscn"),
	"stats": preload("res://scenes/ui/statistics.tscn"), "settings": preload("res://scenes/ui/settings.tscn"), "speed": preload("res://scenes/ui/speed_test.tscn"),
	"replay": preload("res://scenes/ui/replay.tscn"), "lineup": preload("res://scenes/ui/lineup.tscn"), "highlight": preload("res://scenes/ui/highlight.tscn"), "cup": preload("res://scenes/ui/cup.tscn"),
}

@export var world: World

var stack: Array[Screen] = []

@onready var hud: Hud = $Hud
@onready var _wipe: Wipe = $Wipe


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if not world.is_node_ready():  # children are ready before the world is
		await world.ready
	hud.world = world
	$Touch.world = world
	world.runner.cut = through_dark
	$Screens.resized.connect(_fit)
	_fit()
	Settings.device_changed.connect(_update)
	Events.challenge_finished.connect(_on_challenge_finished)
	world.runner.moment.connect(_on_moment)
	world.runner.closed.connect(_update)
	world.player.recovered.connect(_update)
	world.runner.closed.connect($Corner/Toasts.match_over)
	Events.challenge_started.connect(func(_c: Challenge) -> void: _update())
	$Touch.edit_finished.connect(finish_touch_edit)
	_title()
	_wipe.to(2.0, 0.8)


## Keeps the HUD and the buttons clear of cutouts, also after the system has finished resizing the window.
func _fit() -> void:
	var safe := safe_margins(hud)
	for c: Control in [hud, $Touch, $Corner]:
		c.offset_left = safe.left
		c.offset_right = -safe.right
		c.offset_top = safe.top
		c.offset_bottom = -safe.bottom


func _title() -> void:
	open("menu")
	if SpeedTest.due():
		open("speed")


# --- screens -----------------------------------------------------------------------------------
func open(name: String, args := {}) -> Screen:
	if not stack.is_empty() and stack[-1].name == name:
		return stack[-1]
	Sound.menu(&"open")
	var s := SCREENS[name].instantiate() as Screen
	s.name = name
	s.interface = self
	if not stack.is_empty():
		stack[-1].hide()
	stack.append(s)
	$Screens.add_child(s)
	s.setup(args)
	s.enter()
	_update()
	return s


func back() -> void:
	if stack.is_empty() or stack[-1].back() or stack.size() == 1 and stack[0].name == "menu":
		return
	Sound.menu(&"back")
	stack.pop_back().leave()
	if not stack.is_empty():
		stack[-1].show()
		stack[-1].focus()
	Settings.save()
	_update()
	look()


func close_all() -> void:
	for s in stack:
		s.leave()
	stack.clear()
	Settings.save()
	_update()


func playing() -> bool:
	return world.mode == World.Mode.PLAY


func ask(title: String, text: String, yes: String, action: Callable, no := "Cancel", other := Callable()) -> void:
	open("confirm", {"title": title, "text": text, "yes": yes, "action": action, "no": no, "other": other})


func _update() -> void:
	var free := stack.is_empty()
	var paused := playing() and not free and stack.any(func(s: Screen) -> bool: return s.pauses)
	get_tree().paused = paused
	# demonstrations inside screens have a physics space of their own, which must keep running
	PhysicsServer3D.set_active(true)
	PhysicsServer3D.space_set_active(world.get_world_3d().space, not paused)
	var over := world.runner.state == ChallengeRunner.State.DONE  # nobody runs off while it is celebrated
	world.control.enabled = playing() and free and not over
	hud.visible = playing() and (free or stack[-1].shows_hud)
	$Touch.visible = $Touch.editing or playing() and free and not over and Settings.use_touch()
	get_viewport().disable_3d = false
	$Corner/Toasts.position.y = 112 if $Touch.visible else 34  # below the round buttons


## A page has come to rest: whatever is behind it need not be drawn any more.
func look() -> void:
	get_viewport().disable_3d = not stack.is_empty() and stack[-1].covers


## Lets the player drag the on-screen buttons, then returns to the settings.
func edit_touch() -> void:
	stack[-1].hide()
	$Touch.edit(true)
	_update()


func finish_touch_edit() -> void:
	$Touch.edit(false)
	Settings.save()
	stack[-1].show()
	stack[-1].focus()
	_update()
	look()


# --- moving between menu and play ---------------------------------------------------------------------
## Runs the change while a wipe hides the picture.
func through_dark(change: Callable) -> void:
	if _wipe.waiting.is_valid():  # two at once: the first one still counts
		_wipe.waiting.call()
	_wipe.at = 0.0
	_wipe.waiting = change
	var t := _wipe.to(1.0, 0.26)
	t.tween_callback(func() -> void:
		_wipe.waiting = Callable()
		change.call())
	t.tween_interval(0.07)
	t.tween_property(_wipe, "at", 2.0, 0.34).set_ease(Tween.EASE_OUT)


func play() -> void:
	through_dark(func() -> void:
		var first: bool = not Progress.data.started
		world.enter()
		close_all()
		if first:
			ask("First time here?", "The basics take two minutes: moving with the ball, keeping it up, a first trick and a clean finish.", "Learn the basics", start.bind(ChallengeLibrary.find(&"basics")), "Just play"))


func start(c: Challenge) -> void:
	if c.rival and not (stack and stack[-1].name == "lineup"):
		through_dark(func() -> void:
			close_all()
			open("lineup", {"challenge": c}))
		return
	through_dark(func() -> void:
		if not playing():
			world.enter()
		close_all()
		world.runner.start(c))


func to_menu() -> void:
	through_dark(func() -> void:
		world.runner.give_up()
		Progress.save()
		close_all()
		world.to_menu()
		_title())


func _on_challenge_finished(c: Challenge, passed: bool, result: Dictionary) -> void:
	_update()
	await get_tree().create_timer(1.6 if passed else 0.7).timeout
	if not (playing() and world.runner.state == ChallengeRunner.State.DONE and stack.is_empty()):
		return
	var cup := c.id == Cup.ID and Cup.won()
	var show_result := func() -> void: open("result", {"challenge": c, "passed": passed, "result": result})
	var celebrate := func() -> void:
		close_all()
		world.celebrate(6.0, cup)
		show_result.call()
	if passed and world.runner.objective is Duel and world.replay.highlight() > 0.0:
		_show_again(celebrate)
	elif cup:
		through_dark(celebrate)
	else:
		show_result.call()


## The player's goals in a duel are shown once more before the next kick-off.
func _on_moment(mine: bool) -> void:
	$Touch.hide()  # until the next kick-off
	if not mine:
		return
	await get_tree().create_timer(3.0, false).timeout
	var duel := world.runner.objective as Duel
	if playing() and stack.is_empty() and duel and world.runner.running() and duel.resting():
		_show_again(func() -> void:
			close_all()
			duel.kick_off())


func _show_again(then: Callable) -> void:
	var duel: Duel = world.runner.objective
	through_dark(func() -> void:
		if stack.is_empty() and world.runner.objective == duel:  # nobody has paused or left meanwhile
			open("highlight", {"at": world.replay.highlight(), "post": duel.post(), "then": then}))


# --- input ----------------------------------------------------------------------------------------------
func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause") or event.is_action_pressed("ui_cancel") and not stack.is_empty():
		get_viewport().set_input_as_handled()
		_step_back()
	elif not playing():
		return
	elif (event is InputEventMouseButton and event.pressed or event.is_action_pressed("touch")) and stack.is_empty() and world.runner.objective is Duel:
		world.runner.objective.hurry()
	elif event.is_action_pressed("trickbook"):
		_toggle("trickbook")
	elif event.is_action_pressed("challenges"):
		_toggle("challenges")
	elif event.is_action_pressed("interact") and stack.is_empty():
		interact()
	elif event.is_action_pressed("replay") and stack.is_empty() and world.replay.ready_to_show():
		open("replay")


func _step_back() -> void:
	if $Touch.editing:
		finish_touch_edit()
	elif stack.is_empty():
		open("pause")
	else:
		back()


func _toggle(name: String) -> void:
	get_viewport().set_input_as_handled()
	if stack.is_empty():
		open(name)
	elif stack[-1].name == name:
		back()


func interact() -> void:
	match world.near.get("kind", ""):
		"challenge":
			open("card", {"challenge": ChallengeLibrary.find(world.near.id)})
		"person":
			world.partner.ask(world.near.id)
			Events.notice.emit("Flick it up, then %s sends it over" % Ui.key("touch"))
		"partner":
			world.partner.leave()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:  # Android back button
		if stack.size() == 1 and stack[0].name == "menu":
			get_tree().quit()
		else:
			_step_back()
	elif what in [NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED] and is_node_ready() and playing() and stack.is_empty() and OS.has_feature("mobile"):
		open("pause")


## Space the content keeps from the screen edges, including notches and rounded corners.
static func safe_margins(c: Control) -> Dictionary:
	var out := {"left": 0, "top": 0, "right": 0, "bottom": 0}
	if not OS.has_feature("mobile"):
		return out
	var window := Phone.screen()
	var safe := DisplayServer.get_display_safe_area()
	var k := c.get_viewport_rect().size.x / maxf(window.x, 1.0)
	out.left = int(maxi(maxi(safe.position.x, window.x - safe.end.x), 0) * k)  # both sides alike: the phone may be turned round
	out.right = out.left
	out.top = int(maxi(safe.position.y, 0) * k)
	out.bottom = int(maxi(window.y - safe.end.y, 0) * k)
	return out
