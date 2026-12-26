class_name ChallengeCard
extends Screen
## Shown at a challenge marker: what it asks, what it pays, start or walk on.

var _start: Button


func setup(args: Dictionary) -> void:
	var c: Challenge = args.challenge
	var column: VBoxContainer = $Card/Column
	details(column, c)
	var r := Ui.row(column)
	r.alignment = BoxContainer.ALIGNMENT_END
	Ui.button(r, "Not now", interface.back)
	_start = Ui.button(r, "Start", interface.start.bind(c), "Primary")


func first_focus() -> Control:
	return _start


## Everything there is to say about a challenge; the challenge list shows the same.
static func details(column: VBoxContainer, c: Challenge) -> void:
	var head := column
	if c.rival:
		var banner := Control.new()
		var who := Poster.picture(c.rival)  # drawing alone does not keep it loaded
		banner.custom_minimum_size.y = 190
		banner.clip_contents = true
		banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
		banner.draw.connect(func() -> void: Poster.paint(banner, Rect2(Vector2.ZERO, banner.size), who, Poster.tint(c.rival), 0.74))
		column.add_child(banner)
		head = Ui.column(banner, -4)
		head.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		head.offset_left = 18
		head.offset_bottom = -10
		head.alignment = BoxContainer.ALIGNMENT_END
	Ui.label(head, c.kind_text(), "Accent")
	var title := Ui.label(head, c.title, "Title")
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title.uppercase = true
	Ui.paragraph(column, c.brief, "", 440)
	var goals := Ui.column(column, 4)
	for i in c.stages.size():
		var o := Objective.make(c.stages[i])
		var r := Ui.row(goals, 10)
		Ui.label(r, "%d." % (i + 1) if c.stages.size() > 1 else "Goal", "Strong", Ui.MUTED).size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		var l := Ui.paragraph(r, o.text, "Strong")
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if c.rules_text() != "":
		Ui.paragraph(column, c.rules_text() + ".", "Muted", 440)
	column.add_child(HSeparator.new())
	var pay := Ui.row(column, 10)
	Ui.label(pay, c.reward_text(), "Strong", Ui.GOLD)
	Ui.spacer(pay)
	var daily := c.kind == Challenge.Kind.DAILY
	if Progress.daily_done() if daily else Progress.passed(c.id):
		Ui.picture(pay, "check", 20, Ui.GOOD)
		Ui.label(pay, "Paid today" if daily else "Beaten" if c.rival else "Best %s" % Ui.number(Progress.best(c.id)), "Muted")


## What opens a challenge that is still closed.
static func needs(c: Challenge) -> String:
	var need: Array[String] = []
	if Progress.tier() < c.tier:
		need.append("reach %s" % Progress.TIERS[c.tier])
	for id in c.after:
		if not Progress.passed(id):
			need.append("pass %s" % ChallengeLibrary.find(id).title)
	return ("Opens when you " + " and ".join(need)) if need else ""
