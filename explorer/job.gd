extends RefCounted
## A background file job: copy, move or permanently delete a set of items, or
## pack them into a ZIP archive or unpack one.
## Nothing is ever overwritten: a clashing name gets a new one instead.

const FS := preload("res://explorer/fs.gd")

var label := ""
var total := 0
var done := 0
var finished := false
var cancelled := false
## Top-level names created in the destination, for selecting afterwards.
var created: Array[String] = []
var errors: Array[String] = []
## What a move did, as [from, to] pairs, so that it can be undone.
var moved: Array = []
var dest := ""

var _thread: Thread
var _mutex := Mutex.new()
var op := ""
var sources: PackedStringArray
var _pairs: Array = []


## op is "copy", "move", "delete", "zip" (pack the sources into one archive
## in dest_dir) or "unzip" (unpack each source archive into a new folder in
## dest_dir); dest_dir is ignored for "delete".
func start(op_: String, sources_: PackedStringArray, dest_dir: String = "") -> void:
	op = op_
	sources = sources_
	dest = dest_dir
	label = {"copy": "Copying", "move": "Moving", "delete": "Deleting", "zip": "Compressing", "unzip": "Extracting"}[op_]
	_thread = Thread.new()
	_thread.start(_run)


## Moves each [from, to] pair back: `to` is a full path, not a folder. This is
## how a move is undone.
func start_restore(pairs: Array) -> void:
	op = "restore"
	_pairs = pairs
	label = "Undoing"
	_thread = Thread.new()
	_thread.start(_run)


func cancel() -> void:
	cancelled = true


func wait() -> void:
	if _thread and _thread.is_started():
		_thread.wait_to_finish()


func progress() -> float:
	return float(done) / float(total) if total > 0 else 0.0


func _run() -> void:
	var sources_done := false
	var n := 0
	for s in sources:
		n += _count(s)
	for pair in _pairs:
		n += _count(pair[0])
	total = maxi(n, 1)
	for pair in _pairs:
		if cancelled:
			break
		var from: String = pair[0]
		var to: String = pair[1]
		if not FS.exists(from):
			_fail("\"%s\" is no longer there." % from.get_file())
		elif FS.exists(to):
			_fail("\"%s\" already exists in its old place." % to.get_file())
		elif not DirAccess.dir_exists_absolute(to.get_base_dir()):
			_fail("The folder \"%s\" came from is gone." % from.get_file())
		else:
			_move(from, to)
	if op == "zip":
		_zip()
		sources_done = true
	elif op == "unzip":
		total = 0
		for src in sources:
			var reader := ZIPReader.new()
			if reader.open(src) == OK:
				total += reader.get_files().size()
				reader.close()
		total = maxi(total, 1)
		for src in sources:
			_unzip(src)
		sources_done = true
	for src in sources:
		if cancelled or sources_done:
			break
		if op == "delete":
			_delete(src)
			continue
		var name := src.get_file()
		var from_dir := FS.clean(src.get_base_dir())
		var is_dir := DirAccess.dir_exists_absolute(src)
		if is_dir and (dest == src or dest.begins_with(src + "/")):
			_fail("\"%s\" can't be put inside itself." % name)
			done += _count(src)
			continue
		if op == "move" and from_dir == dest:
			done += _count(src)
			continue
		var new_name := FS.free_name(dest, name, from_dir == dest)
		var target := dest.path_join(new_name)
		var ok := false
		if op == "move":
			ok = _move(src, target)
			if ok:
				_mutex.lock()
				moved.append([src, target])
				_mutex.unlock()
		else:
			var before := errors.size()
			_copy(src, target)
			ok = errors.size() == before and not cancelled
		if ok or DirAccess.dir_exists_absolute(target) or FileAccess.file_exists(target):
			_mutex.lock()
			created.append(new_name)
			_mutex.unlock()
	finished = true


## Moves one item: a rename where that works, else a copy and a delete.
func _move(src: String, target: String) -> bool:
	if DirAccess.rename_absolute(src, target) == OK:
		done += _count(target)
		return true
	var before := errors.size()
	_copy(src, target)
	var ok := errors.size() == before and not cancelled
	if ok:
		_delete(src, false)
	return ok


func _count(path: String) -> int:
	if not DirAccess.dir_exists_absolute(path):
		return 1
	var n := 1
	var d := DirAccess.open(path)
	if d == null:
		return n
	d.include_hidden = true
	for f in d.get_files():
		n += 1
	for sub in d.get_directories():
		n += _count(path.path_join(sub))
	return n


func _copy(src: String, dst: String) -> void:
	if cancelled:
		return
	if DirAccess.dir_exists_absolute(src):
		if DirAccess.make_dir_absolute(dst) != OK:
			_fail("Couldn't create \"%s\"." % dst.get_file())
			return
		done += 1
		var d := DirAccess.open(src)
		if d == null:
			_fail("Couldn't read \"%s\"." % src.get_file())
			return
		d.include_hidden = true
		for sub in d.get_directories():
			_copy(src.path_join(sub), dst.path_join(sub))
		for f in d.get_files():
			_copy(src.path_join(f), dst.path_join(f))
	else:
		if DirAccess.copy_absolute(src, dst) != OK:
			_fail("Couldn't copy \"%s\"." % src.get_file())
		done += 1


func _delete(path: String, count: bool = true) -> void:
	if cancelled:
		return
	if DirAccess.dir_exists_absolute(path):
		var d := DirAccess.open(path)
		if d != null:
			d.include_hidden = true
			for sub in d.get_directories():
				_delete(path.path_join(sub), count)
			for f in d.get_files():
				_delete(path.path_join(f), count)
	if DirAccess.remove_absolute(path) != OK:
		_fail("Couldn't delete \"%s\"." % path.get_file())
	if count:
		done += 1


func _fail(message: String) -> void:
	_mutex.lock()
	errors.append(message)
	_mutex.unlock()


# --- ZIP archives ------------------------------------------------------------

const CHUNK := 4 * 1024 * 1024


## Packs the sources into one archive in `dest`, named after the first.
func _zip() -> void:
	var first := sources[0]
	var stem := first.get_file()
	if not DirAccess.dir_exists_absolute(first) and stem.get_basename() != "":
		stem = stem.get_basename()
	var name := FS.free_name(dest, stem + ".zip")
	var target := dest.path_join(name)
	var zip := ZIPPacker.new()
	if zip.open(target) != OK:
		_fail("Couldn't create \"%s\"." % name)
		return
	for src in sources:
		_zip_add(zip, src, src.get_file())
	zip.close()
	if cancelled:
		DirAccess.remove_absolute(target)
		return
	_mutex.lock()
	created.append(name)
	_mutex.unlock()


func _zip_add(zip: ZIPPacker, path: String, rel: String) -> void:
	if cancelled:
		return
	if DirAccess.dir_exists_absolute(path):
		done += 1
		var d := DirAccess.open(path)
		if d == null:
			_fail("Couldn't read \"%s\"." % path.get_file())
			return
		d.include_hidden = true
		var subs := d.get_directories()
		var files := d.get_files()
		if subs.is_empty() and files.is_empty():
			# An empty folder is kept as an entry of its own.
			zip.start_file(rel + "/")
			zip.close_file()
		for sub in subs:
			_zip_add(zip, path.path_join(sub), rel.path_join(sub))
		for f in files:
			_zip_add(zip, path.path_join(f), rel.path_join(f))
		return
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null or zip.start_file(rel) != OK:
		_fail("Couldn't add \"%s\"." % path.get_file())
		done += 1
		return
	var left := f.get_length()
	while left > 0 and not cancelled:
		var part := f.get_buffer(mini(left, CHUNK))
		if part.is_empty():
			break
		zip.write_file(part)
		left -= part.size()
	zip.close_file()
	done += 1


## Unpacks an archive into a new folder in `dest`, named after it. Entries
## that would land outside that folder are left out.
func _unzip(src: String) -> void:
	if cancelled:
		return
	var reader := ZIPReader.new()
	if reader.open(src) != OK:
		_fail("\"%s\" isn't a ZIP archive that can be read." % src.get_file())
		return
	var stem := src.get_file().get_basename()
	var name := FS.free_name(dest, stem if stem != "" else src.get_file() + " extracted")
	var base := dest.path_join(name)
	if DirAccess.make_dir_absolute(base) != OK:
		_fail("Couldn't create \"%s\"." % name)
		reader.close()
		return
	_mutex.lock()
	created.append(name)
	_mutex.unlock()
	for entry in reader.get_files():
		if cancelled:
			break
		done += 1
		var rel := entry.replace("\\", "/")
		if rel.begins_with("/") or ":" in rel or ".." in rel.split("/"):
			_fail("\"%s\" was left out: it points outside the folder." % rel.get_file())
			continue
		var target := base.path_join(rel)
		if rel.ends_with("/"):
			DirAccess.make_dir_recursive_absolute(target)
			continue
		DirAccess.make_dir_recursive_absolute(target.get_base_dir())
		var f := FileAccess.open(target, FileAccess.WRITE)
		if f == null:
			_fail("Couldn't write \"%s\"." % rel.get_file())
			continue
		f.store_buffer(reader.read_file(entry))
		f.close()
	reader.close()
