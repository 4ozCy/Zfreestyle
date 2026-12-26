extends Node
## What the player has done, owns and wears (autoload "Progress"). It listens to Events for statistics and experience;
## screens and challenges call the few functions below. Stored as versioned JSON, see SaveFile.

const PATH := "user://progress.json"
const VERSION := 1
const TIERS: Array[String] = ["Rookie", "Street Player", "Freestyle Specialist", "Trick Master", "Legend"]
const TIER_XP: Array[int] = [0, 1200, 4500, 11000, 24000]
const TIER_COINS := 150
const MASTERY := 30  ## quality points (0-3 per landing) that master a trick
const DEFAULTS := {
	"version": VERSION, "started": false, "xp": 0, "coins": 60,
	"challenges": {}, "tricks": {}, "favourites": [], "items": [], "pickups": [],  # golden balls of the city that was here before: 24 of them were the way to the golden one
	"look": {}, "ball": "classic", "daily": {"date": "", "days": 0}, "cup": {"seats": [], "ties": [], "titles": 0}, "tutorial": 0,
	"stats": {"goals": 0, "tricks": 0, "touches": 0, "stall_time": 0.0, "best_combo": 0, "best_tricks": 0, "best_juggle": 0, "best_rally": 0, "best_show": 0, "best_multiplier": 1.0, "combos": 0, "play_time": 0.0, "distance": 0.0, "drawn": 0},
}

const NEW_TRICK := {"landed": 0, "points": 0}
const NEW_CHALLENGE := {"passed": false, "best": 0, "tries": 0}

var data := {}
var path := PATH
var juggle := 0  ## touches since the ball last came to rest
var _dirty := false
var _since_save := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	reload()
	Settings.changed.connect(func(key: String) -> void:
		if key == "unlock_all":
			Events.progress_changed.emit())
	Events.touched.connect(_on_touched)
	Events.trick_landed.connect(_on_trick_landed)
	Events.combo_banked.connect(_on_combo_banked)
	Events.ball_grounded.connect(func() -> void: juggle = 0)
	Events.stall_held.connect(func(_part: StringName, _seconds: float) -> void: data.stats.stall_time += get_physics_process_delta_time())


func reload() -> void:
	data = SaveFile.read(path, DEFAULTS)
	data.xp = maxi(data.xp, 0)
	data.coins = maxi(data.coins, 0)
	for id: String in data.tricks.keys():
		if id.begins_with("line_") and Lines.valid(id.trim_prefix("line_")):
			Tricks.line(id.trim_prefix("line_"))
		elif not Tricks.by_id.has(StringName(id)):  # no longer exists
			data.tricks.erase(id)
	_repair(data.tricks, NEW_TRICK)
	_repair(data.challenges, NEW_CHALLENGE)
	Cup.repair(data.cup)


## Drops damaged entries and fills in missing fields of the others.
static func _repair(entries: Dictionary, fresh: Dictionary) -> void:
	for id: String in entries.keys():
		if entries[id] is Dictionary:
			entries[id] = SaveFile.conform(fresh, entries[id])
		else:
			entries.erase(id)


## The ball went over that many times between the player and somebody else. True for a new record.
func rallied(passes: int) -> bool:
	if passes <= data.stats.best_rally:
		return false
	data.stats.best_rally = passes
	_dirty = true
	return true


func earn(coins: int) -> void:
	data.coins += coins
	changed()


## A street show is over and brought in that many coins.
func showed(tips: int) -> void:
	if tips > data.stats.best_show:
		data.stats.best_show = tips
		_dirty = true


## A goal in free play.
func scored() -> void:
	data.stats.goals += 1
	_dirty = true


func save() -> void:
	_dirty = false
	_since_save = 0.0
	SaveFile.write(path, data)


func changed() -> void:
	_dirty = true
	Events.progress_changed.emit()


func _process(delta: float) -> void:
	_since_save += delta
	if _dirty and _since_save > 20.0:
		save()


func _notification(what: int) -> void:
	if what in [NOTIFICATION_WM_CLOSE_REQUEST, NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_WM_GO_BACK_REQUEST] and data.get("started", false):
		save()


func reset() -> void:
	data = DEFAULTS.duplicate(true)
	juggle = 0
	save()
	Events.progress_changed.emit()


# --- experience ------------------------------------------------------------------------------
func tier() -> int:
	var t := 0
	for i in TIER_XP.size():
		if data.xp >= TIER_XP[i]:
			t = i
	return t


## The tier that counts on screen and opens content: the player's own, or Legend with the cheat.
func open_tier() -> int:
	return TIERS.size() - 1 if Settings.values.unlock_all else tier()


## 0..1 towards the next tier.
func tier_ratio() -> float:
	var t := open_tier()
	return 1.0 if t == TIERS.size() - 1 else inverse_lerp(TIER_XP[t], TIER_XP[t + 1], data.xp)


func add_xp(amount: int) -> void:
	var before := tier()
	data.xp += maxi(amount, 0)
	for t in range(before + 1, tier() + 1):
		data.coins += TIER_COINS * t
		if not Settings.values.unlock_all:  # a Legend does not become a Street Player
			Events.tier_reached.emit(t)
	changed()


# --- statistics ----------------------------------------------------------------------------------
func _on_touched(_part: StringName, _side: int, _quality: int) -> void:
	juggle += 1
	data.stats.touches += 1
	data.stats.best_juggle = maxi(data.stats.best_juggle, juggle)
	_dirty = true


func _on_trick_landed(trick: Trick, quality: int) -> void:
	var t: Dictionary = data.tricks.get_or_add(String(trick.id), NEW_TRICK.duplicate())
	t.landed += 1
	var before := mastered(trick.id)
	t.points = mini(t.points + quality, MASTERY)
	data.stats.tricks += 1
	if t.landed == 1:
		add_xp(30 * trick.difficulty)
		Events.unlocked.emit("First %s" % trick.title)
	if mastered(trick.id) and not before:
		add_xp(60 * trick.difficulty)
		Events.unlocked.emit("%s mastered" % trick.title)
	_dirty = true


func _on_combo_banked(combo: Combo, points: int, clean: bool) -> void:
	juggle = 0
	var s: Dictionary = data.stats
	s.combos += 1
	s.best_combo = maxi(s.best_combo, points)
	s.best_tricks = maxi(s.best_tricks, combo.sequence.size())
	s.best_multiplier = maxf(s.best_multiplier, combo.multiplier)
	if points >= 100:
		add_xp(int(points / (25.0 if clean else 50.0)))


func mastery(id: StringName) -> float:
	return float(data.tricks.get(String(id), {}).get("points", 0)) / MASTERY


func mastered(id: StringName) -> bool:
	return mastery(id) >= 1.0


func mastered_count() -> int:
	return Tricks.all.filter(func(t: Trick) -> bool: return mastered(t.id)).size()


func landed_count() -> int:
	return Tricks.all.filter(func(t: Trick) -> bool: return data.tricks.has(String(t.id))).size()


## Lines without a place in the catalogue that the player has landed, the most valuable first.
func own_lines() -> Array[Trick]:
	var out: Array[Trick] = []
	for id: String in data.tricks:
		if id.begins_with("line_"):
			out.append(Tricks.line(id.trim_prefix("line_")))
	out.sort_custom(func(a: Trick, b: Trick) -> bool: return a.points > b.points)
	return out


# --- challenges ------------------------------------------------------------------------------------
func passed(id: StringName) -> bool:
	return data.challenges.get(String(id), {}).get("passed", false)


func best(id: StringName) -> int:
	return int(data.challenges.get(String(id), {}).get("best", 0))


func passed_count() -> int:
	return data.challenges.keys().filter(func(id: String) -> bool: return passed(id)).size()


func open(c: Challenge) -> bool:
	return Settings.values.unlock_all or tier() >= c.tier and c.after.all(passed)


func daily_done() -> bool:
	return data.daily.date == Time.get_date_string_from_system()


## Books a finished run and pays the reward the first time (the daily challenge once per day).
func record(c: Challenge, success: bool, score: int, sides: Array[int] = [0, 0]) -> Dictionary:
	if c.id == Cup.ID:
		return _record_tie(c, success, sides)
	var e: Dictionary = data.challenges.get_or_add(String(c.id), NEW_CHALLENGE.duplicate())
	e.tries += 1
	var out := {"xp": 0, "coins": 0, "items": [], "record": success and score > e.best}
	if success:
		e.best = maxi(e.best, score)
		var first: bool = not daily_done() if c.kind == Challenge.Kind.DAILY else not e.passed
		e.passed = true
		if c.kind == Challenge.Kind.DAILY and first:
			data.daily = {"date": Time.get_date_string_from_system(), "days": int(data.daily.days) + 1}
		if first:
			out.xp = c.xp
			out.coins = c.coins
			data.coins += c.coins
			for i in Closet.ITEMS:
				if i.get("challenge", "") == String(c.id):
					out.items.append(i)
			add_xp(c.xp)
	changed()
	save()
	return out


## A tie of the cup pays every time it is won.
func _record_tie(c: Challenge, success: bool, sides: Array[int]) -> Dictionary:
	var out := {"xp": 0, "coins": 0, "items": [], "record": false}
	Cup.book(success, sides)
	if success:
		out.xp = c.xp
		out.coins = c.coins
		data.coins += c.coins
		if Cup.won():
			data.cup.titles += 1
			out.items = Closet.ITEMS.filter(func(i: Dictionary) -> bool: return i.get("titles", 0) == data.cup.titles)
		add_xp(c.xp)
	changed()
	save()
	return out


# --- wardrobe ----------------------------------------------------------------------------------------
func owns(item: Dictionary) -> bool:
	if Settings.values.unlock_all:
		return true
	if item.has("price"):
		return Closet.key(item) in data.items
	if item.has("challenge"):
		return passed(item.challenge)
	if item.has("titles"):
		return data.cup.titles >= item.titles
	if item.has("goals"):
		return data.stats.goals >= item.goals or data.pickups.size() >= 24
	return true


func buy(item: Dictionary) -> bool:
	if owns(item) or not item.has("price") or data.coins < item.price:
		return false
	data.coins -= item.price
	data.items.append(Closet.key(item))
	changed()
	save()
	return true


func wear(slot: String, value: Variant) -> void:
	if slot == "ball":
		data.ball = value
	else:
		data.look[slot] = value.to_html(false) if value is Color else String(value)
	changed()


## The saved look with colours as Color, ready for Wardrobe.apply.
func look() -> Dictionary:
	var out := {}
	for k: String in Wardrobe.DEFAULT_LOOK:
		var v: Variant = data.look.get(k)
		if not v is String:
			out[k] = Wardrobe.DEFAULT_LOOK[k]
		elif Wardrobe.DEFAULT_LOOK[k] is Color:
			out[k] = Color.from_string(v, Wardrobe.DEFAULT_LOOK[k])
		elif k == "face":
			out[k] = StringName(v) if StringName(v) in Wardrobe.FACES else Wardrobe.DEFAULT_LOOK[k]
		elif k == "number":
			out[k] = clampi(int(v), 0, 99)
		else:
			var item := Closet.find(k, v)  # clothes worn with the cheat stay in the closet without it
			out[k] = StringName(v) if not item.is_empty() and owns(item) else Wardrobe.DEFAULT_LOOK[k]
	return out


func ball() -> String:
	return data.ball if owns(Closet.find("ball", data.ball)) else "classic"
