extends "res://tests/test_case.gd"
## Sounds exist for everything that asks for one, sit on the right bus, and are not repeated every frame.

func test_bank_is_complete() -> void:
	for table: Dictionary in [BallFeedback.TOUCHES, BallFeedback.GROUND, BodyFeedback.STEPS]:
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


func test_places_sound_different() -> void:
	var plaza := Ambience.levels(Vector3(0, 2, 8), 0.0)
	var pier := Ambience.levels(Vector3(30, 2, 100), 0.0)
	var turf := Ambience.levels(Vector3(-87, 2, -77), 0.0)
	var dark := Ambience.levels(Vector3(-87, 2, -77), 1.0)
	check(pier.Sea > plaza.Sea * 5.0 and plaza.City > pier.City * 2.0, "the sea takes over on the pier")
	check(plaza.Crowd > 0.2 and turf.Crowd < 0.01, "people are heard on the plaza only")
	check(turf.Birds > plaza.Birds and dark.Birds < 0.01 and dark.Night > 0.2, "birds by day, crickets by night")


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
