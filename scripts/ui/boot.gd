extends Control
## First scene: loads the city in the background and hands over to it.

const WORLD := "res://scenes/world/world.tscn"


func _ready() -> void:
	ResourceLoader.load_threaded_request(WORLD, "", OS.has_feature("threads"))


func _process(_delta: float) -> void:
	var progress := []
	match ResourceLoader.load_threaded_get_status(WORLD, progress):
		ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			$Column/Bar.value = maxf($Column/Bar.value, progress[0])
		ResourceLoader.THREAD_LOAD_LOADED:
			set_process(false)
			$Column/Bar.value = 1.0
			await get_tree().process_frame
			get_tree().change_scene_to_packed(ResourceLoader.load_threaded_get(WORLD))
		_:
			set_process(false)
			$Column/Text.text = "The city could not be loaded. Installing the game again should fix it."
