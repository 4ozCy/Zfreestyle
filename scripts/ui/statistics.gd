extends Screen
## The player's record: tier, bests, challenges, places, tricks.


func setup(_args: Dictionary) -> void:
	var d: Dictionary = Progress.data
	var s: Dictionary = d.stats
	var t := Progress.open_tier()
	var body := page("Statistics")
	var left := Ui.column(body, 16)
	left.custom_minimum_size.x = 520
	var card := Ui.panel(left)
	Ui.label(card, "Reputation", "Accent")
	Ui.label(card, Progress.TIERS[t], "Title")
	Ui.bar(card, Progress.tier_ratio(), 7)
	Ui.label(card, "%s XP" % Ui.number(d.xp) + (", %s to %s" % [Ui.number(Progress.TIER_XP[t + 1] - d.xp), Progress.TIERS[t + 1]] if t < 4 else ", Legend with the cheat" if Settings.values.unlock_all else ", as far as it goes"), "Muted")
	if t < 4:
		var opens := Tricks.all.filter(func(x: Trick) -> bool: return x.tier == t + 1).map(func(x: Trick) -> String: return x.title)
		var runs := ChallengeLibrary.all().filter(func(c: Challenge) -> bool: return c.tier == t + 1).size()
		Ui.paragraph(card, "%s opens %s%d coins." % [Progress.TIERS[t + 1], ("%s, " % ", ".join(opens) if opens else "") + ("%d challenges and " % runs if runs else ""), Progress.TIER_COINS * (t + 1)], "", 460)
	var ladder := Ui.panel(left)
	for i in Progress.TIERS.size():
		var r := Ui.row(ladder, 12)
		Ui.picture(r, "check" if i <= t else "lock", 18, Ui.GOOD if i <= t else Ui.MUTED)
		Ui.label(r, Progress.TIERS[i], "Strong", Ui.TEXT if i <= t else Ui.MUTED)
		Ui.spacer(r)
		Ui.label(r, "%s XP" % Ui.number(Progress.TIER_XP[i]), "Muted")
	var right := Ui.column(body, 16)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 16)
	grid.add_theme_constant_override("v_separation", 16)
	right.add_child(grid)
	_figure(grid, "Best combo", Ui.number(s.best_combo))
	_figure(grid, "Longest juggle", "%s touches" % Ui.number(s.best_juggle))
	_figure(grid, "Longest rally", "%s passes" % Ui.number(s.best_rally))
	_figure(grid, "Best street show", "%s coins" % Ui.number(s.best_show))
	_figure(grid, "Best multiplier", "×%.1f" % s.best_multiplier)
	_figure(grid, "Tricks landed", Ui.number(s.tricks))
	_figure(grid, "Tricks mastered", "%d of %d" % [Progress.mastered_count(), Tricks.all.size()])
	_figure(grid, "Most tricks in a combo", str(int(s.best_tricks)))
	_figure(grid, "Challenges passed", "%d of %d" % [Progress.passed_count(), ChallengeLibrary.all().size()])
	_figure(grid, "Places found", "%d of %d" % [d.places.size(), Places.SPOTS.size()])
	_figure(grid, "Golden balls", "%d of %d" % [d.pickups.size(), Places.PICKUPS.size()])
	_figure(grid, "Time in stalls", "%d s" % int(s.stall_time))
	_figure(grid, "Distance", "%.1f km" % (s.distance / 1000.0))
	_figure(grid, "Time played", "%d h %02d min" % [int(s.play_time) / 3600, int(s.play_time) / 60 % 60])
	var best := Ui.panel(right)
	Ui.label(best, "Challenge records", "Accent")
	var passed := ChallengeLibrary.all().filter(func(c: Challenge) -> bool: return Progress.best(c.id) > 0 and not c.rival)
	passed.sort_custom(func(a: Challenge, b: Challenge) -> bool: return Progress.best(a.id) > Progress.best(b.id))
	if passed.is_empty():
		Ui.label(best, "Nothing passed yet. First Touches is waiting on the plaza.", "Muted")
	for c: Challenge in passed.slice(0, 5):
		var r := Ui.row(best)
		Ui.label(r, c.title)
		Ui.spacer(r)
		Ui.label(r, Ui.number(Progress.best(c.id)), "Strong")


func _figure(parent: Node, title: String, value: String) -> void:
	var v := Ui.panel(parent, "Inset")
	v.get_parent().size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 0)
	Ui.label(v, value, "Heading")
	Ui.label(v, title, "Small")
