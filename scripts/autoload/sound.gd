extends Node
## The sound bank, and everything heard that has no place in the world: interface, signals of success and failure, music.
## Sounds of the ball, the feet and the hall live with those nodes and take their streams from here.

const EFFECTS := "res://assets/audio/effects/"
const MUSIC := "res://assets/audio/music/"
const LAYERS: Array[String] = ["base", "drums", "lead"]
const LEVELS := {  ## dB, how loud each sound sits in the mix
	&"hover": -17.0, &"click": -10.0, &"back": -11.0, &"open": -13.0, &"notice": -11.0, &"tick": -9.0, &"note": -15.0,
	&"trick_good": -14.0, &"trick_great": -12.0, &"trick_perfect": -10.0, &"miss": -13.0, &"drop": -10.0, &"bank": -9.0, &"milestone": -7.0,
	&"gate": -9.0, &"start": -7.0, &"stage": -8.0, &"passed": -5.0, &"failed": -8.0, &"coin": -15.0, &"unlock": -10.0, &"tier": -4.0, &"applause": -9.0, &"roar": -4.0, &"ooh": -8.0, &"groan": -9.0,
	&"cloth": -21.0, &"squeak": -17.0, &"land": -8.0, &"kick_sole": -10.0, &"kick_foot": -4.0, &"kick_thigh": -4.0, &"kick_chest": -3.0, &"kick_head": -4.0, &"strike": -1.0,
}
const MENU_GAP := 0.06  ## one interface action makes one sound
const TUNE: Array[int] = [0, 2, 4, 7, 9, 12, 14, 16, 19, 21, 24]  ## semitones: clean touches in a row climb this scale, which fits all songs
const CLIMB: Array[int] = [0, 2, 5, 7, 12]  ## semitones the trick signal climbs with the multiplier

## 0 = only the base of the song (paused), 0.25 = strolling, 1 = everything. Set by whoever knows what is going on.
var energy := 0.8

var _bank := {}
var _last := {}  ## sound -> time it was last started
var _last_menu := 0.0
var _song := ""
var _front := 0
var _layers: Array[float] = [1.0, 0.0, 0.0]
var _duck := 0.0
var _multiplier := 1.0
var _combo := Combo.new()
var _clean := 0  ## clean touches in a row
var _voice := AudioStreamPlayer.new()
var _decks: Array[AudioStreamPlayer] = [AudioStreamPlayer.new(), AudioStreamPlayer.new()]


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_load_bank()
	_voice.stream = AudioStreamPolyphonic.new()
	_voice.stream.polyphony = 12
	_voice.bus = &"Effects"
	add_child(_voice)
	for d in _decks:
		d.bus = &"Music"
		d.volume_linear = 0.0
		add_child(d)
	get_tree().node_added.connect(_on_node_added)
	_listen()


## Files that differ only in a trailing number are takes of one sound and take turns.
func _load_bank() -> void:
	var takes := {}
	for file in ResourceLoader.list_directory(EFFECTS):
		if file.get_extension() in ["wav", "ogg"]:
			takes.get_or_add(file.get_basename().rstrip("0123456789").trim_suffix("_"), []).append(load(EFFECTS + file))
	for name: String in takes:
		var stream: AudioStream = takes[name][0]
		if takes[name].size() > 1:
			stream = AudioStreamRandomizer.new()
			stream.random_pitch = 1.05
			stream.random_volume_offset_db = 1.2
			for t: AudioStream in takes[name]:
				stream.add_stream(-1, t)
		_bank[StringName(name)] = stream


func has(sound: StringName) -> bool:
	return _bank.has(sound)


func stream(sound: StringName) -> AudioStream:
	return _bank[sound]


## Plays through a player whose stream is an AudioStreamPolyphonic, so sounds of one source can overlap.
## The same sound from the same source is not started twice within `gap` seconds.
func emit(from: Node, sound: StringName, volume := 1.0, pitch := 1.0, gap := 0.05) -> void:
	var key := [from, sound].hash()
	var now := Time.get_ticks_msec() / 1000.0
	if now - _last.get(key, -1.0) < gap or volume < 0.01:
		return
	_last[key] = now
	if not from.playing:
		from.play()
	from.get_stream_playback().play_stream(_bank[sound], 0.0, linear_to_db(volume) + LEVELS.get(sound, 0.0), pitch)


func play(sound: StringName, volume := 1.0, pitch := 1.0, gap := 0.05) -> void:
	emit(_voice, sound, volume, pitch, gap)


func menu(sound: StringName) -> void:
	var now := Time.get_ticks_msec() / 1000.0
	if now - _last_menu > MENU_GAP:
		_last_menu = now
		play(sound)


# --- interface -----------------------------------------------------------------------------------------
func _on_node_added(node: Node) -> void:
	if node is BaseButton:
		node.pressed.connect(menu.bind(&"click"))
		node.focus_entered.connect(menu.bind(&"hover"))
	elif node is Slider:
		node.value_changed.connect(func(_v: float) -> void: menu(&"hover"))


# --- signals of play -------------------------------------------------------------------------------------
func _listen() -> void:
	Events.touched.connect(_on_touched)
	Events.ball_grounded.connect(func() -> void: _clean = 0)
	Events.saved.connect(func() -> void:
		play(&"gate", 0.7)
		if Feel.at_stake(_combo):
			play(&"ooh"))
	Events.trick_landed.connect(_on_trick)
	Events.trick_failed.connect(func(_t: Trick, _why: String) -> void: play(&"miss", 0.8, 1.0, 0.5))
	Events.combo_changed.connect(func(c: Combo) -> void:
		_combo = c
		_multiplier = 1.0 if c.is_empty() else c.multiplier)
	Events.combo_milestone.connect(func(_points: int) -> void: play(&"milestone"))
	Events.combo_banked.connect(func(_c: Combo, points: int, clean: bool) -> void:
		if not clean and points >= 1500:
			play(&"groan")
		if points >= 40:
			play(&"bank" if clean else &"drop", clampf(points / 1500.0, 0.45, 1.0)))
	Events.challenge_started.connect(func(_c: Challenge) -> void:
		get_tree().create_timer(ChallengeRunner.COUNTDOWN - 0.66, false).timeout.connect(play.bind(&"start")))  # its beat falls on "go"
	Events.challenge_finished.connect(func(_c: Challenge, passed: bool, _r: Dictionary) -> void:
		_step_back(3.0 if passed else 1.6)
		play(&"passed" if passed else &"failed"))
	Events.unlocked.connect(func(_title: String) -> void: play(&"unlock", 0.7, 1.0, 1.0))
	Events.notice.connect(func(_text: String) -> void: play(&"notice", 0.8, 1.0, 0.4))
	Events.tier_reached.connect(func(_tier: int) -> void:
		_step_back(3.5)
		play(&"tier"))


## Every clean touch is a note, one higher than the last; up there it goes back and forth. A sloppy one is only the ball.
func _on_touched(_part: StringName, _side: int, quality: int) -> void:
	if quality < 2:
		_clean = 0
		return
	var top := TUNE.size() - 1
	var step := _clean if _clean < top else top - 4 + absi((_clean - top) % 8 - 4)
	play(&"note", 0.7 if quality == 2 else 1.0, 2.0 ** (TUNE[step] / 12.0))
	_clean += 1


## Better timing rings fuller, hard tricks one step more so, and the note climbs with the multiplier.
func _on_trick(trick: Trick, quality: int) -> void:
	if quality == 0:
		return
	var rich := mini(quality + (1 if trick.difficulty >= 4 else 0), 3)
	var step := CLIMB[clampi(int((_multiplier - 1.0) * 1.6), 0, CLIMB.size() - 1)]
	play([&"trick_good", &"trick_great", &"trick_perfect"][rich - 1], 1.0, 2.0 ** (step / 12.0))


# --- music ------------------------------------------------------------------------------------------------
## Fades over to a song. Its three layers play in sync; `energy` decides how much of them is heard.
func song(name: String) -> void:
	if name == _song:
		return
	_song = name
	_front = 1 - _front
	var layered := AudioStreamSynchronized.new()
	layered.stream_count = LAYERS.size()
	for i in LAYERS.size():
		layered.set_sync_stream(i, load(MUSIC + "%s_%s.ogg" % [name, LAYERS[i]]))
		layered.set_sync_stream_volume(i, linear_to_db(_layers[i]))
	_decks[_front].stream = layered
	_decks[_front].play()


## Moves a volume and then leaves it alone: every change, even to the same value, gives the engine's mixer new memory to swap.
func fade(player: AudioStreamPlayer, to: float, step: float) -> void:
	if absf(player.volume_linear - to) > 0.0005:
		player.volume_linear = move_toward(player.volume_linear, to, step)


## Makes room for a fanfare.
func _step_back(seconds: float) -> void:
	_duck = seconds


func _process(delta: float) -> void:
	_duck -= delta
	var want: Array[float] = [1.0, clampf(energy * 2.2, 0.0, 1.0), clampf(energy * 1.3 - 0.05, 0.0, 1.0)]
	for i in LAYERS.size():
		_layers[i] = move_toward(_layers[i], want[i], delta * 0.7)
	for i in _decks.size():
		var d := _decks[i]
		var full := (0.3 if _duck > 0.0 else 1.0) if i == _front else 0.0
		fade(d, full, delta * (1.6 if _duck > 0.0 else 0.5))
		if d.playing:
			for n in LAYERS.size():
				d.stream.set_sync_stream_volume(n, linear_to_db(maxf(_layers[n], 0.0001)))
			if i != _front and d.volume_linear <= 0.0005:
				d.stop()
