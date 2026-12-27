extends "res://tests/test_case.gd"
## Sounds exist for everything that asks for one, sit on the right bus, and are not repeated every frame.

func test_bank_is_complete() -> void:
	for table: Dictionary in [BallFeedback.TOUCHES, BallFeedback.GROUND]:
		for sound: StringName in table.values():
			check(Sound.has(sound), "%s has a file" % sound)
	for sound: StringName in Sound.LEVELS:
		check(Sound.has(sound), "%s has a file" % sound)
	var asks := RegEx.create_from_string("Sound\\.(?:play|menu|stream)\\(&\"(\\w+)\"|Sound\\.emit\\(self, &\"(\\w+)\"")
	for folder: String in ["world", "football", "player", "ui", "challenges", "autoload"]:
		for file in DirAccess.get_files_at("res://scripts/" + folder):
			if file.ends_with(".gd"):
				for m in asks.search_all(FileAccess.get_file_as_string("res://scripts/%s/%s" % [folder, file])):
					var sound := m.get_string(1) + m.get_string(2)
					check(Sound.has(sound), "%s, used in %s, has a file" % [sound, file])
	for part: String in ["thigh", "chest", "neck", "head", "sole", "strike"]:
		check(BallFeedback.TOUCHES.has(StringName(part)), "%s touches sound different from the foot" % part)


func test_volumes_reach_the_buses() -> void:
	for key: String in Settings.BUSES:
		var bus := AudioServer.get_bus_index(Settings.BUSES[key])
		check(bus >= 0, "bus %s exists" % Settings.BUSES[key])
		Settings.set_value(key, 0.5)
		near(AudioServer.get_bus_volume_linear(bus), 0.5, 0.01, "%s follows its slider" % key)
		Settings.set_value(key, 0.0)
		check(AudioServer.is_bus_mute(bus), "%s is silent at zero" % key)
		Settings.set_value(key, Settings.DEFAULTS[key])


## A bounce is one event, and a ball that rolls or rests makes none.
func test_contacts_do_not_rattle() -> void:
	floor_box()
	var b := new_ball(Vector3(0, 2.0, 0))
	var heard := [0]
	b.bounced.connect(func(_s: float, _x: Surface) -> void: heard[0] += 1)
	await seconds(0.9)
	check(heard[0] == 1, "one sound for the first impact, got %d" % heard[0])
	await seconds(5)
	between(heard[0], 4, 16, "a dropped ball bounces a few times")
	heard[0] = 0
	b.place(Vector3(0, 0.11, 0), Vector3(6, 0, 0))
	await seconds(3)
	check(heard[0] <= 1, "a rolling ball does not rattle, got %d" % heard[0])


func test_steps_match_the_stride() -> void:
	floor_box()
	var p := new_player()
	var steps := [0]
	p.stepped.connect(func(_s: Surface, _v: float) -> void: steps[0] += 1)
	await seconds(1)
	check(steps[0] == 0, "no steps while standing")
	p.wish = Vector3.BACK
	await seconds(4)
	between(steps[0], 8, 14, "steps in four seconds of jogging")


func test_soles_squeak_in_a_turn() -> void:
	floor_box()
	var p := new_player()
	var voice: BodyFeedback = p.get_node("Feedback")
	p.sprinting = true
	p.wish = Vector3.BACK
	await seconds(2.5)
	check(voice._push < BodyFeedback.GRIP, "not in a straight run (%.1f m/s²)" % voice._push)
	p.wish = Vector3.FORWARD
	var most := [0.0]
	await until(func() -> bool:
		most[0] = maxf(most[0], voice._push)
		return false, 0.6)
	check(most[0] > BodyFeedback.GRIP, "but when turning round (%.1f m/s²)" % most[0])


func test_music_follows_the_game() -> void:
	Sound.song("boardwalk")
	Sound.energy = 0.0
	await seconds(2)
	near(Sound._layers[1] + Sound._layers[2], 0.0, 0.01, "only the base while paused")
	Sound.energy = 1.0
	await seconds(2)
	near(Sound._layers[1] + Sound._layers[2], 2.0, 0.01, "all layers in a big combo")
	var decks: Array[AudioStreamPlayer] = Sound._decks
	check(decks[Sound._front].playing and decks[Sound._front].volume_linear > 0.9, "the song plays")
	Sound.song("harbour_lights")
	await seconds(2.5)
	check(decks.filter(func(d: AudioStreamPlayer) -> bool: return d.playing).size() == 1, "after the change only the new song plays")


## Clean touches climb a scale and then stay up there; a sloppy one or the floor begins it anew.
func test_clean_touches_make_a_tune() -> void:
	var touch := func(quality: int) -> int:
		Events.touched.emit(&"foot", 0, quality)
		return Sound._clean
	Events.ball_grounded.emit()
	for i in 40:
		check(touch.call(3 if i % 2 else 2) == i + 1, "note %d" % (i + 1))
		await get_tree().process_frame
	check(touch.call(1) == 0, "a merely good touch ends it")
	touch.call(3)
	Events.ball_grounded.emit()
	check(Sound._clean == 0, "so does the floor")
	check(Sound.TUNE == Sound.TUNE.filter(func(n: int) -> bool: return n % 12 in [0, 2, 4, 7, 9]), "only notes that fit every song")
