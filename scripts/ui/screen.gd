class_name Screen
extends Control
## Base of everything the interface opens: builds its content in setup(), fades in, takes focus, leaves with Back.

@export var pauses := true  ## stop the game while open
@export var shows_hud := false

var interface: Interface
var covers := false  ## nothing of the hall is to be seen, so it need not be drawn
var _coins: Label
var _focus_at := Vector2.INF  ## centre of the last focused control
var _unfocused := 0  ## frames without any focus


## Fills the screen. Overridden by every screen.
func setup(_args: Dictionary) -> void:
	pass


## Back was pressed; return true when the screen handled it itself.
func back() -> bool:
	return false


func first_focus() -> Control:
	return find_next_valid_focus()


func enter() -> void:
	modulate.a = 0.0
	position.x = 60.0
	var t := create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	t.tween_property(self, "modulate:a", 1.0, 0.18)
	t.tween_property(self, "position:x", 0.0, 0.26)
	t.chain().tween_callback(interface.look)
	focus()


func focus() -> void:
	if Settings.use_touch():
		return
	var f := _nearest(_focus_at) if _focus_at != Vector2.INF else first_focus()
	if f:
		f.grab_focus()


## Rebuilding a list frees the focused button. Gamepads need a new one in the same place, or they are stuck.
func _process(_delta: float) -> void:
	if not visible:
		return
	var now := get_viewport().gui_get_focus_owner()
	if now:
		_unfocused = 0
		if is_ancestor_of(now):
			_focus_at = now.get_global_rect().get_center()
		return
	_unfocused += 1
	if _unfocused >= 3:  # containers need a moment to place the new buttons
		focus()


func _nearest(at: Vector2) -> Control:
	var best: Control
	for c: Control in find_children("*", "Control", true, false):
		if c.focus_mode == Control.FOCUS_ALL and c.is_visible_in_tree() and (best == null or c.get_global_rect().get_center().distance_squared_to(at) < best.get_global_rect().get_center().distance_squared_to(at)):
			best = c
	return best


func leave() -> void:
	set_process(false)
	set_process_input(false)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_ALWAYS
	var t := create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	t.tween_property(self, "modulate:a", 0.0, 0.14)
	t.tween_property(self, "position:x", 20.0, 0.14)
	t.chain().tween_callback(queue_free)


## The frame of full-size pages: title and coins on top, content, input hints below. Returns the content row.
func page(title: String, line := "") -> HBoxContainer:
	covers = true
	var ground := Backdrop.new()
	ground.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(ground)
	var v := frame(40, 28, 18)
	var head := Ui.row(v, 18)
	var b := Ui.button(head, "", interface.back, "Icon")
	b.icon = Ui.icon("back")
	b.expand_icon = true
	b.custom_minimum_size = Vector2(52, 52)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.focus_mode = Control.FOCUS_NONE
	b.tooltip_text = "Back"
	Ui.label(head, title, "Title").uppercase = true
	var l := Ui.label(head, line, "Muted")
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	Ui.spacer(head)
	coins(head)
	var body := Ui.row(v, 32)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	return body


## A column over the whole screen that keeps clear of its edges, notches included.
func frame(aside: int, above: int, gap: int) -> VBoxContainer:
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var safe := Interface.safe_margins(self)
	for side: String in safe:
		margin.add_theme_constant_override("margin_" + side, safe[side] + (aside if side in ["left", "right"] else above))
	add_child(margin)
	var v := Ui.column(margin, gap)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return v


func coins(parent: Node) -> void:
	var chip := PanelContainer.new()
	chip.theme_type_variation = "Chip"
	chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	parent.add_child(chip)
	var h := Ui.row(chip, 8)
	Ui.picture(h, "coin", 22, Ui.GOLD)
	_coins = Ui.label(h, "", "Strong")
	Events.progress_changed.connect(_count_coins)
	_count_coins()


func _count_coins() -> void:
	_coins.text = Ui.number(Progress.data.coins)
