extends Screen
## Title screen over the hall: free play and the next rival first, everything else in a row below.

var _play: Tile
var _tier: Label
var _xp: Label
var _bar: ProgressBar
var _middle: VBoxContainer
var _ways: HBoxContainer


func setup(_args: Dictionary) -> void:
	var all := frame(48, 26, 18)
	var top := Ui.row(all, 14)
	var mark := Wordmark.new()
	mark.custom_minimum_size = Vector2(430, 78)
	top.add_child(mark)
	Ui.spacer(top)
	var chip := PanelContainer.new()
	chip.theme_type_variation = "Chip"
	chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(chip)
	var level := Ui.column(chip, 4)
	level.custom_minimum_size.x = 230
	var names := Ui.row(level, 14)
	_tier = Ui.label(names, "", "Strong")
	Ui.spacer(names)
	_xp = Ui.label(names, "", "Small")
	_bar = Ui.bar(level, 0.0, 5)
	coins(top)
	var cog := Ui.button(top, "", interface.open.bind("settings"), "Icon")
	cog.icon = Ui.icon("cog")
	cog.expand_icon = true
	cog.custom_minimum_size = Vector2(58, 48)
	cog.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	cog.tooltip_text = "Settings"
	var row := Ui.row(all, 0)
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_middle = Ui.column(row, 14)
	_middle.custom_minimum_size.x = 600
	_ways = Ui.row(all, 14)
	_ways.custom_minimum_size.y = 118
	Events.progress_changed.connect(_fill)
	_fill()


## Everything that depends on how far the player is.
func _fill() -> void:
	var d: Dictionary = Progress.data
	var t := Progress.open_tier()
	_tier.text = Progress.TIERS[t]
	_xp.text = "%s XP" % Ui.number(d.xp)
	_bar.value = Progress.tier_ratio()
	Ui.clear(_middle)
	Ui.clear(_ways)
	_play = Tile.add(_middle, "Play", "Free play in the hall", "res://assets/closet/ball_%s.png" % Progress.ball(), interface.play, true)
	_play.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var next := Rival.next()
	var open := Progress.open(next)
	var row := Ui.row(_middle, 14)
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	row.size_flags_stretch_ratio = 1.25
	Poster.add(row, next, interface.start.bind(next) if open else interface.open.bind("challenges"), true).size_flags_stretch_ratio = 1.6
	Tile.add(row, "Cup", Cup.line(), "res://assets/ui/trophy.png", interface.open.bind("cup") if Cup.open() else Callable(), true, Ui.GOLD)
	var daily := ChallengeLibrary.find(&"daily")
	var waiting := Progress.open(daily) and not Progress.daily_done()
	Tile.add(_ways, "Freestyle Training", "The basics in two minutes", "cone", interface.start.bind(ChallengeLibrary.find(&"basics")))
	Tile.add(_ways, "Challenges", "Daily practice is waiting" if waiting else "%d of %d passed" % [Progress.passed_count(), ChallengeLibrary.all().size()], "challenge", interface.open.bind("challenges"))
	Tile.add(_ways, "Trickbook", "%d of %d mastered" % [Progress.mastered_count(), Tricks.all.size()], "book", interface.open.bind("trickbook"))
	Tile.add(_ways, "Customization", "%d of %d items are yours" % [Closet.ITEMS.filter(Progress.owns).size(), Closet.ITEMS.size()], "shirt", interface.open.bind("wardrobe"))
	Tile.add(_ways, "Statistics", "Best combo %s" % Ui.number(d.stats.best_combo), "chart", interface.open.bind("stats"))


func enter() -> void:
	super()
	var late := 0.05
	for c: Control in _middle.get_children() + _ways.get_children():
		c.offset_transform_position.y = 46.0
		c.modulate.a = 0.0
		var t := c.create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		t.tween_property(c, "offset_transform_position:y", 0.0, 0.42).set_delay(late)
		t.tween_property(c, "modulate:a", 1.0, 0.22).set_delay(late)
		late += 0.045


func first_focus() -> Control:
	return _play
