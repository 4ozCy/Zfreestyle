extends Control
## First scene: loads the city piece by piece between frames and hands over to it.
## Not in threads: these scripts refer to each other, and the threaded loader can deadlock on that.

const PARTS: Array[String] = [
	"res://scenes/player/freestyler.tscn", "res://scenes/football/football.tscn", "res://scenes/world/bystander.tscn", "res://scenes/world/city.scn",
	"res://scenes/ui/main_menu.tscn", "res://scenes/world/ambience.tscn", "res://scenes/world/world.tscn",
]

var _loaded: Array[PackedScene] = []  ## holding them keeps them in the cache for the world
var _drawn := 0

@onready var _bar: ProgressBar = $Column/Bar


func _process(_delta: float) -> void:
	_drawn += 1
	if _drawn < 3:  # let this screen appear first
		return
	if _loaded.size() == PARTS.size():
		set_process(false)
		get_tree().change_scene_to_packed(_loaded[-1])
		return
	var part := load(PARTS[_loaded.size()]) as PackedScene
	if part == null:
		set_process(false)
		$Column/Text.text = "The city could not be loaded. Installing the game again should fix it."
		return
	_loaded.append(part)
	_bar.value = float(_loaded.size()) / PARTS.size()
