extends RefCounted
## A background file job: copy, move or permanently delete a set of items.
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
var dest := ""

var _thread: Thread
var _mutex := Mutex.new()
var _op := ""
var _sources: PackedStringArray


## op is "copy", "move" or "delete"; dest_dir is ignored for "delete".
func start(op: String, sources: PackedStringArray, dest_dir: String = "") -> void:
	_op = op
	_sources = sources
	dest = dest_dir
	label = {"copy": "Copying", "move": "Moving", "delete": "Deleting"}[op]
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
	var n := 0
	for s in _sources:
		n += _count(s)
	total = maxi(n, 1)
	for src in _sources:
		if cancelled:
			break
		if _op == "delete":
			_delete(src)
			continue
		var name := src.get_file()
		var from_dir := FS.clean(src.get_base_dir())
		var is_dir := DirAccess.dir_exists_absolute(src)
		if is_dir and (dest == src or dest.begins_with(src + "/")):
			_fail("\"%s\" can't be put inside itself." % name)
			done += _count(src)
			continue
		if _op == "move" and from_dir == dest:
			done += _count(src)
			continue
		var new_name := FS.free_name(dest, name, from_dir == dest)
		var target := dest.path_join(new_name)
		var ok := false
		if _op == "move" and DirAccess.rename_absolute(src, target) == OK:
			done += _count(target)
			ok = true
		else:
			var before := errors.size()
			_copy(src, target)
			ok = errors.size() == before and not cancelled
			if ok and _op == "move":
				_delete(src, false)
		if ok or DirAccess.dir_exists_absolute(target) or FileAccess.file_exists(target):
			_mutex.lock()
			created.append(new_name)
			_mutex.unlock()
	finished = true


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
