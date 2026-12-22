extends RefCounted
## Finds things in the system's bin and puts them back, so that a delete can
## be undone. Windows keeps each binned item as a pair of files: `$R…` is the
## item and `$I…` records where it came from. Linux keeps a `.trashinfo` file
## beside each one. On macOS the bin does not record where things came from in
## a form that can be read here, so nothing is put back there.

const FS := preload("res://explorer/fs.gd")
## Seconds between 1601, where Windows counts from, and 1970.
const WINDOWS_EPOCH := 11644473600


## Whether things deleted from `folder` go to a bin at all. On Windows,
## network places and most removable drives have none: a delete there is final.
static func available(folder: String) -> bool:
	if not FS.is_windows():
		return true
	return folder.length() >= 3 and folder[1] == ":" and DirAccess.dir_exists_absolute(folder.left(2) + "/$Recycle.Bin")


## Puts back what was at `path`, if it went to the bin at or after `since`
## (unix time). Never overwrites: returns false if something is there now.
static func restore(path: String, since: int) -> bool:
	if FS.exists(path) or not DirAccess.dir_exists_absolute(path.get_base_dir()):
		return false
	if FS.is_windows():
		return _restore_windows(path, since)
	if OS.get_name() == "macOS":
		return false
	return _restore_linux(path, since)


static func _restore_windows(path: String, since: int) -> bool:
	if path.length() < 3 or path[1] != ":":
		return false
	var bins := path.left(2) + "/$Recycle.Bin"
	var wanted := path.to_lower()
	var best := ""
	var best_time := -1
	# One folder per user; only this user's can be read.
	var all := DirAccess.open(bins)
	if all == null:
		return false
	all.include_hidden = true
	for user in all.get_directories():
		var folder := bins.path_join(user)
		var dir := DirAccess.open(folder)
		if dir == null:
			continue
		dir.include_hidden = true
		for name in dir.get_files():
			if not name.begins_with("$I"):
				continue
			var info := _read_info(folder.path_join(name))
			if info.is_empty() or info.path.to_lower() != wanted:
				continue
			if info.time >= since - 2 and info.time > best_time:
				best = folder.path_join(name)
				best_time = info.time
	if best == "":
		return false
	var item := best.get_base_dir().path_join("$R" + best.get_file().substr(2))
	if not FS.exists(item) or DirAccess.rename_absolute(item, path) != OK:
		return false
	DirAccess.remove_absolute(best)
	return true


## Reads a `$I` file: {path, time}. Empty if it can't be understood.
static func _read_info(file: String) -> Dictionary:
	var f := FileAccess.open(file, FileAccess.READ)
	if f == null or f.get_length() < 28:
		return {}
	var version := f.get_64()
	f.get_64()  # size
	var time := int(f.get_64() / 10000000) - WINDOWS_EPOCH
	var bytes: PackedByteArray
	if version == 2:
		bytes = f.get_buffer(f.get_32() * 2)
	elif version == 1:
		bytes = f.get_buffer(520)
	else:
		return {}
	var text := bytes.get_string_from_utf16()
	return {"path": FS.clean(text), "time": time}


static func _restore_linux(path: String, since: int) -> bool:
	var data := OS.get_environment("XDG_DATA_HOME")
	if data == "":
		data = OS.get_environment("HOME").path_join(".local/share")
	var trash := data.path_join("Trash")
	var best := ""
	var best_time := -1
	for name in DirAccess.get_files_at(trash.path_join("info")):
		if not name.ends_with(".trashinfo"):
			continue
		var file := trash.path_join("info").path_join(name)
		var time := FileAccess.get_modified_time(file)
		if time < since - 2 or time <= best_time:
			continue
		for line in FileAccess.get_file_as_string(file).split("\n"):
			if line.begins_with("Path=") and FS.clean(line.substr(5).strip_edges().uri_decode()) == path:
				best = name
				best_time = time
	if best == "":
		return false
	var item := trash.path_join("files").path_join(best.trim_suffix(".trashinfo"))
	if not FS.exists(item) or DirAccess.rename_absolute(item, path) != OK:
		return false
	DirAccess.remove_absolute(trash.path_join("info").path_join(best))
	return true
