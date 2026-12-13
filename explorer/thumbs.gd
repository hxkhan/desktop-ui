extends RefCounted
## Loads image thumbnails on a worker thread and caches them.

signal loaded(path: String, texture: Texture2D)

const EXTENSIONS := ["png", "jpg", "jpeg", "webp", "bmp", "tga", "svg"]
const MAX_BYTES := 40 * 1024 * 1024
const SIZE := 256

var _cache := {}
var _pending := {}
var _queue: Array = []
var _mutex := Mutex.new()
var _wake := Semaphore.new()
var _thread: Thread
var _quit := false


static func can_load(entry: Dictionary) -> bool:
	var name: String = entry.name
	var size: int = entry.size
	return not entry.dir and name.get_extension().to_lower() in EXTENSIONS and size > 0 and size <= MAX_BYTES


## Returns the cached thumbnail, or null after queueing it; `loaded` fires later.
func request(entry: Dictionary) -> Texture2D:
	var path: String = entry.path
	var key := "%s|%d" % [path, entry.mtime]
	if _cache.has(key):
		return _cache[key]
	if _pending.has(key):
		return null
	_pending[key] = true
	if _thread == null:
		_thread = Thread.new()
		_thread.start(_run)
	_mutex.lock()
	_queue.append([path, key])
	_mutex.unlock()
	_wake.post()
	return null


## Drops queued work, e.g. when leaving a folder.
func clear_queue() -> void:
	_mutex.lock()
	for job in _queue:
		_pending.erase(job[1])
	_queue.clear()
	_mutex.unlock()


func stop() -> void:
	_quit = true
	_wake.post()
	if _thread and _thread.is_started():
		_thread.wait_to_finish()


func _run() -> void:
	while true:
		_wake.wait()
		if _quit:
			return
		_mutex.lock()
		var job: Variant = _queue.pop_front() if not _queue.is_empty() else null
		_mutex.unlock()
		if job == null:
			continue
		var img := Image.new()
		if img.load(job[0]) != OK or img.is_empty():
			_deliver.call_deferred(job[0], job[1], null)
			continue
		var w := img.get_width()
		var h := img.get_height()
		var scale := minf(1.0, float(SIZE) / float(maxi(w, h)))
		if scale < 1.0:
			img.resize(maxi(1, int(w * scale)), maxi(1, int(h * scale)), Image.INTERPOLATE_LANCZOS)
		_deliver.call_deferred(job[0], job[1], img)


func _deliver(path: String, key: String, img: Image) -> void:
	_pending.erase(key)
	if img == null:
		return
	var tex := ImageTexture.create_from_image(img)
	_cache[key] = tex
	loaded.emit(path, tex)
