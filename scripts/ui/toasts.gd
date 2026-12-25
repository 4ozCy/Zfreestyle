class_name Toasts
extends VBoxContainer
## Short messages in the corner: unlocks, finds, tiers, anything a screen wants to say.

const MOST := 4


func _ready() -> void:
	alignment = BoxContainer.ALIGNMENT_BEGIN
	Events.unlocked.connect(func(title: String) -> void: say(title, "star", Ui.GOLD))
	Events.notice.connect(func(text: String) -> void: say(text, "", Ui.TEXT))
	Events.place_found.connect(func(_id: String, title: String) -> void: say("Found %s" % title, "pin", Ui.GOOD))
	Events.item_collected.connect(func(_id: String) -> void: say("Golden ball %d of %d" % [Progress.data.pickups.size(), Places.PICKUPS.size()], "ball", Ui.GOLD))
	Events.tier_reached.connect(func(tier: int) -> void: say("You are now a %s" % Progress.TIERS[tier] if tier < 4 else "You are a Legend", "star", Ui.ACCENT, 5.5))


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
