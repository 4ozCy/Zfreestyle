class_name Toasts
extends VBoxContainer
## Short messages in the corner: unlocks, finds, tiers, anything a screen wants to say.

const MOST := 4

var _match := false
var _later: Array[String] = []  ## unlocked during a match, told afterwards


func _ready() -> void:
	alignment = BoxContainer.ALIGNMENT_BEGIN
	Events.challenge_started.connect(func(_c: Challenge) -> void: _match = true)
	Events.unlocked.connect(func(title: String) -> void:
		if _match:
			_later.append(title)
		else:
			say(title, "star", Ui.GOLD))
	Events.notice.connect(func(text: String) -> void: say(text, "", Ui.TEXT))
	Events.tier_reached.connect(func(tier: int) -> void: say("You are now a %s" % Progress.TIERS[tier] if tier < 4 else "You are a Legend", "star", Ui.ACCENT, 5.5))


func match_over() -> void:
	_match = false
	for title in _later.slice(-MOST):
		say(title, "star", Ui.GOLD)
	_later.clear()


func say(text: String, icon := "", color := Ui.TEXT, seconds := 3.2) -> void:
	while get_child_count() >= MOST:
		var old := get_child(0)
		remove_child(old)
		old.queue_free()
	var p := PanelContainer.new()
	p.theme_type_variation = "Chip"
	p.size_flags_horizontal = Control.SIZE_SHRINK_END
	add_child(p)
	var r := Ui.row(p, 10)
	if icon:
		Ui.picture(r, icon, 20, color)
	Ui.label(r, text, "Strong")
	p.modulate.a = 0.0
	var t := p.create_tween()
	t.tween_property(p, "modulate:a", 1.0, 0.18)
	t.tween_interval(seconds)
	t.tween_property(p, "modulate:a", 0.0, 0.4)
	t.tween_callback(p.queue_free)
