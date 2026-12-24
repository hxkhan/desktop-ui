extends AcceptDialog
## The Properties window for one or more files and folders: kind, place, size
## (folders are added up in the background), date, and the read-only and
## hidden attributes where the system has them.

## An attribute was changed.
signal applied

const UI := preload("res://showcase/ui.gd")
const FS := preload("res://explorer/fs.gd")

var _paths: Array = []
var _win := true
var _thread: Thread
var _run_id := 0
var _size: Label
var _contains: Label
var _read_only: CheckBox
var _hidden: CheckBox
var _body: Control


func _init() -> void:
	title = "Properties"
	# Clear outside its rounded corners, where its own backdrop would show.
	transparent = true
	confirmed.connect(_apply)
	visibility_changed.connect(_on_visibility)


func _exit_tree() -> void:
	_stop()


## Whether the read-only and hidden attributes exist here.
static func has_attributes() -> bool:
	return OS.get_name() in ["Windows", "macOS"]


func show_for(paths: Array, theme_: Theme, win: bool) -> void:
	_stop()
	_paths = paths
	_win = win
	theme = theme_
	if _body:
		_body.queue_free()
	var one := paths.size() == 1
	var first: Dictionary = FS.entry(paths[0])
	var name: String = FS.title(paths[0]) if one else "%d items" % paths.size()
	title = name + " Properties" if one else "Properties"

	var icon := UI.icon_rect(UI.glyph(first.glyph if one else "copy", Color("e8a33d") if first.dir and one else theme.get_color("font_color", "Label"), 32, first.dir and one))
	icon.custom_minimum_size = Vector2(40, 40)
	var heading := UI.label(name, "SectionLabel")
	heading.clip_text = true
	heading.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 20)
	grid.add_theme_constant_override("v_separation", 8)
	var kinds := {}
	var folders := 0
	for p in paths:
		var e: Dictionary = FS.entry(p)
		kinds[FS.kind(e, win)] = true
		if e.dir:
			folders += 1
	_row(grid, "Type", kinds.keys()[0] if kinds.size() == 1 else "Multiple types")
	var where: String = FS.clean(String(paths[0]).get_base_dir())
	_row(grid, "Location", where.replace("/", "\\") if FS.is_windows() else where)
	_size = _row(grid, "Size", "")
	_contains = null
	if folders > 0 or not one:
		_contains = _row(grid, "Contains", "")
	if one:
		_row(grid, "Modified", FS.date_text(first.mtime, win))

	var rows: Array = [UI.hbox([icon, heading], 12), HSeparator.new(), grid]
	_read_only = null
	_hidden = null
	if one and has_attributes():
		_read_only = CheckBox.new()
		_read_only.text = "Read-only"
		_read_only.button_pressed = FileAccess.get_read_only_attribute(paths[0])
		_hidden = CheckBox.new()
		_hidden.text = "Hidden"
		_hidden.button_pressed = FileAccess.get_hidden_attribute(paths[0])
		var label := UI.label("Attributes", "SecondaryLabel")
		label.custom_minimum_size.x = 80
		rows.append(HSeparator.new())
		rows.append(UI.hbox([label, _read_only, _hidden], 16))
	_body = UI.margin(UI.vbox(rows, 12), 8, 6, 8, 6)
	add_child(_body)

	_show_size(0, 0, 0, false)
	_run_id += 1
	_thread = Thread.new()
	_thread.start(_measure.bind(_run_id, paths.duplicate()))
	reset_size()
	popup_centered(Vector2i(400, 0))


func _row(grid: GridContainer, name: String, value: String) -> Label:
	var key := UI.label(name, "SecondaryLabel")
	key.custom_minimum_size.x = 80
	var v := UI.label(value)
	v.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	v.custom_minimum_size.x = 260
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_child(key)
	grid.add_child(v)
	return v


func _on_visibility() -> void:
	if not visible:
		_stop()


func _stop() -> void:
	_run_id += 1
	if _thread and _thread.is_started():
		_thread.wait_to_finish()
	_thread = null


## Adds up everything under `paths`, reporting as it goes.
func _measure(id: int, paths: Array) -> void:
	var totals := [0, 0, 0]  # bytes, files, folders
	var last := [Time.get_ticks_msec()]
	for p in paths:
		_walk(id, p, totals, last, true)
	if id == _run_id:
		_show_size.call_deferred(totals[0], totals[1], totals[2], true, id)


func _walk(id: int, path: String, totals: Array, last: Array, top: bool) -> void:
	if id != _run_id:
		return
	if not DirAccess.dir_exists_absolute(path):
		totals[0] += FileAccess.get_size(path)
		totals[1] += 1
		return
	if not top:
		totals[2] += 1
	var d := DirAccess.open(path)
	if d == null:
		return
	d.include_hidden = true
	for f in d.get_files():
		totals[0] += FileAccess.get_size(path.path_join(f))
		totals[1] += 1
	if Time.get_ticks_msec() - last[0] > 150:
		last[0] = Time.get_ticks_msec()
		_show_size.call_deferred(totals[0], totals[1], totals[2], false, id)
	for sub in d.get_directories():
		_walk(id, path.path_join(sub), totals, last, false)


func _show_size(bytes: int, files: int, folders: int, done: bool, id: int = -1) -> void:
	if id != -1 and id != _run_id:
		return
	var text := FS.bytes(bytes, _win)
	if bytes >= 1024:
		text += "  (%s bytes)" % _grouped(bytes)
	_size.text = text if done else text + "  ·  calculating…"
	if _contains:
		_contains.text = "%s file%s, %s folder%s" % [_grouped(files), "" if files == 1 else "s", _grouped(folders), "" if folders == 1 else "s"]


static func _grouped(n: int) -> String:
	var s := str(n)
	var out := ""
	while s.length() > 3:
		out = "," + s.right(3) + out
		s = s.left(s.length() - 3)
	return s + out


func _apply() -> void:
	if _read_only == null:
		return
	var path: String = _paths[0]
	var touched := false
	if _read_only.button_pressed != FileAccess.get_read_only_attribute(path):
		FileAccess.set_read_only_attribute(path, _read_only.button_pressed)
		touched = true
	if _hidden.button_pressed != FileAccess.get_hidden_attribute(path):
		FileAccess.set_hidden_attribute(path, _hidden.button_pressed)
		touched = true
	if touched:
		applied.emit()
