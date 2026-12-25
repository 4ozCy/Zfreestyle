extends Screen
## Title screen over the living plaza.

@onready var _entries: VBoxContainer = $Column/Scroll/Entries


func setup(_args: Dictionary) -> void:
	var started: bool = Progress.data.started
	if started:
		_entry("Continue", interface.play)
	_entry("Play", interface.play.bind(Transform3D(Basis(Vector3.UP, PI), Places.HOME)))
	_entry("Freestyle Training", interface.start.bind(ChallengeLibrary.find(&"basics")))
	_entry("Challenges", interface.open.bind("challenges"))
	_entry("Trickbook", interface.open.bind("trickbook"))
	_entry("Customization", interface.open.bind("wardrobe"))
	_entry("World Map", interface.open.bind("map"))
	_entry("Statistics", interface.open.bind("stats"))
	_entry("Settings", interface.open.bind("settings"))
	if not OS.has_feature("web") and not OS.has_feature("mobile"):  # phones have their own way out
		_entry("Quit", func() -> void:
			Progress.save()
			get_tree().quit())
	_entries.get_child(0).add_theme_font_size_override("font_size", 46)
	Events.progress_changed.connect(_profile)
	_profile()
	$Corner.text = "Zfreestyle %s" % ProjectSettings.get_setting("application/config/version")
	$Column.offset_left += Interface.safe_margins(self).left


func _entry(text: String, pressed: Callable) -> void:
	var b := Ui.button(_entries, text, pressed, "MenuEntry")
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	b.custom_minimum_size.x = 360


func _profile() -> void:
	var p: VBoxContainer = $Column/Profile
	Ui.clear(p)
	var r := Ui.row(p, 10)
	Ui.label(r, Progress.TIERS[Progress.tier()], "Subheading")
	Ui.spacer(r)
	Ui.picture(r, "coin", 20, Ui.GOLD)
	Ui.label(r, Ui.number(Progress.data.coins), "Strong").size_flags_vertical = Control.SIZE_SHRINK_CENTER
	Ui.bar(p, Progress.tier_ratio(), 4)


func first_focus() -> Control:
	return _entries.get_child(0)
