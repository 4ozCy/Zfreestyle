class_name SaveFile
extends RefCounted
## Versioned JSON saves: written to a temporary file first, with the previous save kept as a backup.
## Loading only accepts values shaped like the defaults, so a damaged or older file never breaks the game.

static func write(path: String, data: Dictionary) -> Error:
	var tmp := path + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		push_error("Cannot write %s: %s" % [tmp, error_string(FileAccess.get_open_error())])
		return FileAccess.get_open_error()
	f.store_string(JSON.stringify(data, "\t"))
	f.close()
	if _parse(tmp).is_empty():  # full disk or a crash halfway: keep the old save
		push_error("Save verification failed for %s" % path)
		return ERR_FILE_CORRUPT
	if FileAccess.file_exists(path):
		DirAccess.rename_absolute(path, path + ".bak")
	return DirAccess.rename_absolute(tmp, path)


## The stored data merged over `defaults`. Falls back to the backup, then to the defaults.
static func read(path: String, defaults: Dictionary) -> Dictionary:
	for p: String in [path, path + ".bak"]:
		var data := _parse(p)
		if not data.is_empty():
			return conform(defaults, data)
		if FileAccess.file_exists(p):  # never overwrite something unreadable, the player may want it back
			push_warning("Unreadable save %s kept as %s.corrupt" % [p, p])
			DirAccess.rename_absolute(p, p + ".corrupt")
	return defaults.duplicate(true)


static func _parse(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(path)) != OK or not json.data is Dictionary:
		return {}
	return json.data


## Takes known keys whose type matches; an empty default dictionary or array accepts any entries.
static func conform(defaults: Dictionary, data: Dictionary) -> Dictionary:
	var out := defaults.duplicate(true)
	for key: String in defaults:
		if not data.has(key):
			continue
		var want: Variant = defaults[key]
		var got: Variant = data[key]
		if want is int and (got is float or got is int):
			out[key] = int(got)
		elif want is float and (got is float or got is int):
			out[key] = float(got)
		elif want is Dictionary and got is Dictionary:
			out[key] = got if want.is_empty() else conform(want, got)
		elif typeof(want) == typeof(got):
			out[key] = got
	return out
