class_name Phone
extends RefCounted
## What Android can do for the frame rate and the engine does not offer: a smaller picture that the display
## enlarges at no cost, and a start with the other graphics driver.

const DRIVERS := {"Vulkan": "mobile", "OpenGL": "gl_compatibility"}
const CHOICE := "user://renderer.cfg"  ## the engine reads it at start, see application/config/project_settings_override

static var _view: Object  ## the Java view the game is drawn on
static var _picture := Vector2i.ZERO  ## size asked for last, zero = as large as the view


static func here() -> bool:
	if _view == null and Engine.has_singleton("AndroidRuntime"):
		var activity: Object = Engine.get_singleton("AndroidRuntime").getActivity()
		_view = activity.getGodot().getRenderView().getView() if activity else null
	return _view != null


## The part of the screen the game covers, in real pixels.
static func screen() -> Vector2i:
	return Vector2i(_view.getWidth(), _view.getHeight()) if here() else DisplayServer.window_get_size()


## Draws everything `lines` pixels high.
static func draw_in(lines: int) -> void:
	var full := screen()
	var want := Vector2i(roundi(float(full.x) * lines / full.y), lines) if lines < full.y else Vector2i.ZERO
	if want == _picture:
		return
	_picture = want
	var runtime := Engine.get_singleton("AndroidRuntime")
	var holder: Object = _view.getHolder()
	runtime.getActivity().runOnUiThread(runtime.createRunnableFromGodotCallable(func() -> void:
		if want == Vector2i.ZERO:
			holder.setSizeFromLayout()
		else:
			holder.setFixedSize(want.x, want.y)))


## Android reports fingers in pixels of the screen, also when the picture is smaller.
static func fit(event: InputEvent) -> void:
	if _picture == Vector2i.ZERO or not (event is InputEventScreenTouch or event is InputEventScreenDrag or event is InputEventMouse):
		return
	var k := Vector2(_picture) / Vector2(screen())
	event.position *= k
	if event is InputEventScreenDrag or event is InputEventMouseMotion:
		event.relative *= k


static func driver() -> String:
	return "OpenGL" if RenderingServer.get_current_rendering_method() == "gl_compatibility" else "Vulkan"


## Starts the game again, once with another driver or with the usual one. Not with OS.create_instance: its helper
## process can be gone before Android has brought up the new game, and the screen stays black.
static func restart(with := "") -> void:
	var activity: Object = Engine.get_singleton("AndroidRuntime").getActivity()
	var intent: Object = JavaClassWrapper.wrap("android.content.Intent").Intent()
	intent.setClassName(activity.getPackageName(), "com.godot.game.GodotApp")
	intent.addFlags(0x10008000)  # a new task instead of the old one
	if with:
		intent.putExtra("command_line_params", PackedStringArray(["--rendering-method", DRIVERS[with]]))
	activity.startActivity(intent)
	JavaClassWrapper.wrap("java.lang.Runtime").getRuntime().exit(0)


## The driver for all further starts.
static func choose(name: String) -> void:
	var f := FileAccess.open(CHOICE, FileAccess.WRITE)
	if f:
		f.store_string("[rendering]\n\nrenderer/rendering_method.mobile=\"%s\"\n" % DRIVERS[name])
