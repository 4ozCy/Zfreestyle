extends "res://tests/test_case.gd"
## Combo scoring as plain arithmetic.

func _run(ids: Array, quality := 2) -> Combo:
	var c := Combo.new()
	for id: StringName in ids:
		c.add(Tricks.get_trick(id), quality)
	return c


func test_variety_beats_repetition() -> void:
	var same := _run([&"around_the_world", &"around_the_world", &"around_the_world", &"around_the_world"])
	var mixed := _run([&"around_the_world", &"crossover", &"hop_the_world", &"air_elastico"])
	check(mixed.score() > same.score() * 2, "four different tricks (%d) beat four times the same (%d)" % [mixed.score(), same.score()])
	check(mixed.multiplier > same.multiplier, "variety raises the multiplier")


func test_repeats_fade() -> void:
	var c := Combo.new()
	var last := 1 << 30
	for i in 6:
		var gain := c.add(Tricks.get_trick(&"stepover"), 2)
		check(gain <= last, "repeat %d is worth no more than the one before" % i)
		last = gain
	check(last < 12, "the sixth stepover is nearly worthless (%d)" % last)


func test_quality_and_finish() -> void:
	check(_run([&"crossover"], 3).score() > _run([&"crossover"], 1).score(), "a perfect trick beats a good one")
	var c := _run([&"crossover", &"around_the_world", &"foot_stall"], 3)
	check(c.total(true) > c.score() and c.total(false) < c.score(), "a clean finish pays extra, a drop loses the multiplier")
	var before := c.multiplier
	c.stumble()
	check(c.multiplier < before and c.multiplier >= 1.0 and c.rhythm == 0, "a stumble costs momentum")


func test_limits() -> void:
	var c := Combo.new()
	for i in 40:
		for t in Tricks.all:
			c.add(t, 3)
	check(c.multiplier <= Combo.MAX_MULTIPLIER, "the multiplier has a ceiling")
	c = Combo.new()
	c.hold(10.0)
	var ten := c.base
	c.hold(10.0)
	check(c.base - ten < ten, "a longer stall pays less and less")
	check(Combo.new().is_empty() and Combo.new().score() == 0, "an empty combo is worth nothing")
