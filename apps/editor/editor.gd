extends "res://apps/app.gd"
## A text editor: tabs, find and replace, syntax colours, and files kept in
## the encoding and line endings they came in. Run it by itself with
##   godot --path . --scene apps/editor/editor.tscn -- [files]
## Options after `--`, besides those of app.gd: `--open=<file>;<file>`,
## `--find=<text>`, `--replace`, `--wrap`, `--type=<text>`, and for captures
## `--show=<file|edit|view|more|encoding|ask|goto|alert>`.

const TabStrip := preload("res://explorer/tab_strip.gd")
const TextFile := preload("res://apps/editor/text_file.gd")
const Syntax := preload("res://apps/editor/syntax.gd")
const FILE := "user://editor.cfg"
const GROUP := "editors"  # every open editor window
const RECENT_MAX := 10
## Matches counted and stepped through at most.
const MATCH_LIMIT := 5000
## Unsaved text longer than this is not kept for the next run.
const KEEP_TEXT_LIMIT := 2_000_000
const ZOOM_MIN := 50
const ZOOM_MAX := 400
const CMD := KEY_MASK_CMD_OR_CTRL

## One open document.
class Doc:
	var path := ""
	var name := "Untitled"
	var edit: CodeEdit
	var encoding := "utf8"
	var crlf := false
	## When the file was last changed on disk, as of reading or writing it.
	var stamp := 0
	## Unsaved for a reason the text's own history doesn't know: brought
	## back from the last run, or its encoding or line endings were changed.
	var touched := false
	## Whether its tab shows the unsaved mark.
	var marked := false

	func dirty() -> bool:
		return touched or edit.get_version() != edit.get_saved_version()

	## Nothing in it and nowhere to save it: closing it loses nothing.
	func blank() -> bool:
		return path == "" and edit.get_line_count() == 1 and edit.get_line(0) == ""

var docs: Array[Doc] = []
var current := 0
var wrap := false
var numbers := true
var mono := true
var status_bar := true
var keep_session := true
var zoom := 100
var recent: Array = []
## Documents to start with, where there are no files to open (the web
## demo): [name, text] each. Set before the editor goes into the tree.
var samples: Array = []
var find_open := false
var replace_open := false
var match_case := false
var whole_word := false
var query := ""
var replacement := ""
## Where the matches of `query` are in the current document: (column, line).
var hits: Array[Vector2i] = []
## Where the options and the open tabs are kept.
var state_file := FILE
var _prefs := true
var _closed := false
var _host: Control
var _tab_strip: TabStrip  # Windows layout
var _tab_bar: TabBar  # macOS layout
var _title: Label
var _find_bar: Control
var _find_field: LineEdit
var _replace_field: LineEdit
var _replace_row: Control
var _find_count: Label
var _position: Button
var _length: Label
var _notice: Label
var _zoom_button: Button
var _language: Label
var _ends: MenuButton
var _encoding: MenuButton
var _later: Timer
var _files: FileDialog
var _file_chosen := Callable()
var _ask: ConfirmationDialog
var _ask_after := Callable()
var _alert: AcceptDialog
var _go_to: ConfirmationDialog
var _go_to_line: SpinBox
var _tab_menu: PopupMenu
var _tab_menu_for := 0


func _init() -> void:
	app_title = "Text Editor"
	app_glyph = "note"
	min_size = Vector2i(460, 320)
	start_size = Vector2i(900, 640)
	mac_title_bar = false
	win_title_bar = false


func started() -> void:
	add_to_group(GROUP)
	_prefs = not hosted and not args.has("no-prefs") and not args.has("shot") or hosted and Look.persist
	_later = Timer.new()
	_later.one_shot = true
	_later.wait_time = 0.2
	_later.timeout.connect(_settled)
	add_child(_later)
	var window := get_window()
	window.files_dropped.connect(_on_files_dropped)
	window.focus_entered.connect(check_disk)
	_load()
	if args.has("wrap"):
		wrap = true
	if not hosted:
		for a in OS.get_cmdline_user_args():
			if not a.begins_with("--"):
				open_file(a)
	for path in String(args.get("open", "")).split(";", false):
		open_file(path)
	for s in samples:
		_add_named(s[0], s[1], false)
	if not samples.is_empty():
		current = 0
	if docs.is_empty():
		new_doc()
	if args.has("type"):
		doc().edit.insert_text_at_caret(String(args.type).c_unescape())
	if args.has("find"):
		find_open = true
		query = args.find
		replace_open = args.has("replace")


# --- Saved state -----------------------------------------------------------

func _load() -> void:
	var cfg := ConfigFile.new()
	if not _prefs or cfg.load(state_file) != OK:
		return
	wrap = cfg.get_value("options", "wrap", false)
	numbers = cfg.get_value("options", "numbers", true)
	mono = cfg.get_value("options", "mono", true)
	status_bar = cfg.get_value("options", "status_bar", true)
	keep_session = cfg.get_value("options", "keep_session", true)
	zoom = cfg.get_value("options", "zoom", 100)
	match_case = cfg.get_value("find", "match_case", false)
	whole_word = cfg.get_value("find", "whole_word", false)
	recent = cfg.get_value("files", "recent", [])
	if not keep_session:
		return
	for t: Dictionary in cfg.get_value("session", "tabs", []):
		var d := _add_doc()
		var path: String = t.get("path", "")
		var read := TextFile.read(path) if path != "" and FileAccess.file_exists(path) else {}
		if read.has("text"):
			_fill(d, path, read)
		elif path != "":
			if not t.has("text"):
				_remove(d)
				continue
			d.path = path
			d.name = path.get_file()
		if t.has("text") and t.text != d.edit.text:
			d.edit.text = t.text
			d.edit.clear_undo_history()
			d.edit.tag_saved_version()
			d.touched = true
			d.encoding = t.get("encoding", d.encoding)
			d.crlf = t.get("crlf", d.crlf)
		if path == "":
			d.name = t.get("name", d.name)
		d.edit.set_caret_line(mini(t.get("line", 0), d.edit.get_line_count() - 1))
		d.edit.set_caret_column(t.get("column", 0))
	current = clampi(cfg.get_value("session", "current", 0), 0, maxi(0, docs.size() - 1))


## Saves the options, and the open tabs for the next run.
func save_state() -> void:
	if not _prefs:
		return
	var cfg := ConfigFile.new()
	cfg.set_value("options", "wrap", wrap)
	cfg.set_value("options", "numbers", numbers)
	cfg.set_value("options", "mono", mono)
	cfg.set_value("options", "status_bar", status_bar)
	cfg.set_value("options", "keep_session", keep_session)
	cfg.set_value("options", "zoom", zoom)
	cfg.set_value("find", "match_case", match_case)
	cfg.set_value("find", "whole_word", whole_word)
	cfg.set_value("files", "recent", recent)
	var tabs := []
	if keep_session:
		for d in docs:
			if d.blank():
				continue
			var t := {"path": d.path, "name": d.name, "line": d.edit.get_caret_line(), "column": d.edit.get_caret_column()}
			if d.dirty() or d.path == "":
				var text := d.edit.text
				if text.length() > KEEP_TEXT_LIMIT:
					continue
				t.merge({"text": text, "encoding": d.encoding, "crlf": d.crlf})
			tabs.append(t)
	cfg.set_value("session", "tabs", tabs)
	cfg.set_value("session", "current", current)
	cfg.save(state_file)


## An option was changed from outside (the Settings app).
func option_changed(key: String, value: Variant) -> void:
	match key:
		"wrap": wrap = value
		"numbers": numbers = value
		"mono": mono = value
		"status_bar": status_bar = value
		"keep_session": keep_session = value
	rebuild()


func _set_option(key: String, value: Variant) -> void:
	option_changed(key, value)
	save_state()


# --- Documents -------------------------------------------------------------

func doc() -> Doc:
	return docs[current]


func _add_doc() -> Doc:
	var d := Doc.new()
	d.crlf = OS.get_name() == "Windows"
	var taken := {}
	for other in docs:
		taken[other.name] = true
	var n := 1
	while taken.has(d.name):
		n += 1
		d.name = "Untitled %d" % n
	var e := CodeEdit.new()
	e.theme_type_variation = "DocumentEdit"
	e.caret_blink = true
	e.highlight_current_line = true
	e.highlight_all_occurrences = false
	e.indent_automatic = true
	e.scroll_past_end_of_file = false
	e.size_flags_horizontal = SIZE_EXPAND_FILL
	e.size_flags_vertical = SIZE_EXPAND_FILL
	e.caret_changed.connect(_show_position)
	e.text_changed.connect(_on_text_changed.bind(d))
	e.gui_input.connect(_on_edit_input)
	d.edit = e
	docs.append(d)
	if is_instance_valid(_host):
		_host.add_child(e)
		_style(d)
	return d


func _remove(d: Doc) -> void:
	d.edit.queue_free()
	docs.erase(d)


func _fill(d: Doc, path: String, read: Dictionary) -> void:
	d.path = path
	d.name = path.get_file()
	d.encoding = read.encoding
	d.crlf = read.crlf
	d.stamp = FileAccess.get_modified_time(path)
	d.touched = false
	d.edit.text = read.text
	d.edit.clear_undo_history()
	d.edit.tag_saved_version()


## The look and options of a document's text box, as they are now.
func _style(d: Doc) -> void:
	var e := d.edit
	e.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY if wrap else TextEdit.LINE_WRAPPING_NONE
	e.gutters_draw_line_numbers = numbers
	if mono:
		e.remove_theme_font_override("font")
	else:
		e.add_theme_font_override("font", theme.get_font("font", "Label"))
	e.add_theme_font_size_override("font_size", roundi(theme.get_font_size("font_size", "Label") * zoom / 100.0))
	e.syntax_highlighter = Syntax.make(d.name, theme)


## A document with a name and text but no file: a sample, or a file a
## browser handed over.
func _add_named(name: String, text: String, crlf: bool, encoding: String = "utf8") -> Doc:
	var d: Doc = doc() if not docs.is_empty() and doc().blank() and not doc().dirty() else _add_doc()
	d.name = name
	d.crlf = crlf
	d.encoding = encoding
	d.edit.text = text
	d.edit.clear_undo_history()
	d.edit.tag_saved_version()
	current = docs.find(d)
	return d


## A new, empty document in a tab of its own.
func new_doc() -> Doc:
	var d := _add_doc()
	current = docs.size() - 1
	_refresh()
	return d


static func _same_file(a: String, b: String) -> bool:
	return a == b or OS.get_name() == "Windows" and a.nocasecmp_to(b) == 0


## Opens a file in a new tab, or shows the tab that already has it.
func open_file(path: String) -> bool:
	path = ProjectSettings.globalize_path(path).simplify_path()
	for i in docs.size():
		if _same_file(docs[i].path, path):
			switch_tab(i)
			return true
	var read := TextFile.read(path)
	if read.has("error"):
		_tell(read.error)
		return false
	# An untouched empty tab is taken over, not left behind.
	var d: Doc = doc() if not docs.is_empty() and doc().blank() and not doc().dirty() else _add_doc()
	_fill(d, path, read)
	_remember(path)
	current = docs.find(d)
	_refresh()
	return true


func _remember(path: String) -> void:
	for r in recent.duplicate():
		if _same_file(r, path):
			recent.erase(r)
	recent.push_front(path)
	recent.resize(mini(recent.size(), RECENT_MAX))


## Saves a document where it lives; asks where when it has no file yet.
## `after` runs once it is saved.
func save(index: int = -1, after: Callable = Callable()) -> void:
	var d := docs[current if index < 0 else index]
	if OS.has_feature("web"):
		_download(d)
		if after.is_valid():
			after.call()
	elif d.path == "":
		ask_save_as(docs.find(d), after)
	elif save_to(d.path, docs.find(d)) and after.is_valid():
		after.call()


## Writes a document to a file, which becomes its own.
func save_to(path: String, index: int = -1) -> bool:
	var d := docs[current if index < 0 else index]
	path = ProjectSettings.globalize_path(path).simplify_path()
	var wrote := TextFile.write(path, d.edit.text, d.encoding, d.crlf)
	if wrote.error != "":
		_tell(wrote.error)
		return false
	d.path = path
	d.name = path.get_file()
	d.encoding = wrote.encoding
	d.stamp = FileAccess.get_modified_time(path)
	d.touched = false
	d.edit.tag_saved_version()
	_remember(path)
	save_state()
	_style(d)
	_show_titles()
	_show_file_facts()
	_say("Saved " + d.name)
	return true


func save_all() -> void:
	for i in docs.size():
		if docs[i].dirty() and docs[i].path != "":
			save_to(docs[i].path, i)


## Reads the current document from its file again, dropping unsaved changes.
func reload() -> void:
	var d := doc()
	var read := TextFile.read(d.path) if d.path != "" else {"error": "This document has no file yet."}
	if read.has("error"):
		_tell(read.error)
		return
	var line := d.edit.get_caret_line()
	_fill(d, d.path, read)
	d.edit.set_caret_line(mini(line, d.edit.get_line_count() - 1))
	_show_titles()
	_show_file_facts()


## Looks for files changed by another program since they were read.
func check_disk() -> void:
	for d in docs:
		if d.path == "" or not FileAccess.file_exists(d.path):
			continue
		var stamp := FileAccess.get_modified_time(d.path)
		if stamp == d.stamp:
			continue
		d.stamp = stamp
		if d.dirty():
			_say(d.name + " was changed on disk by another program")
			continue
		var read := TextFile.read(d.path)
		if read.has("text"):
			var line := d.edit.get_caret_line()
			_fill(d, d.path, read)
			d.edit.set_caret_line(mini(line, d.edit.get_line_count() - 1))
			_say(d.name + " changed on disk and was read again")
	_show_titles()


func switch_tab(index: int) -> void:
	if index < 0 or index >= docs.size():
		return
	current = index
	_show_current()


func _show_current() -> void:
	if not is_instance_valid(_host):
		return
	for i in docs.size():
		docs[i].edit.visible = i == current
	if _tab_strip and _tab_strip.current != current:
		_tab_strip.set_current(current)
	if _tab_bar and _tab_bar.current_tab != current:
		_tab_bar.current_tab = current
	_show_titles()
	_search_changed()
	_show_position()
	_show_file_facts()
	_focus_text.call_deferred()


func _focus_text() -> void:
	if is_instance_valid(_host) and not docs.is_empty() and not _dialog_open() and not (find_open and _find_field.has_focus()):
		doc().edit.grab_focus()


## Closes a tab, asking first when it has unsaved changes. `after` runs once
## it is closed.
func close_tab(index: int, after: Callable = Callable()) -> void:
	if index < 0 or index >= docs.size():
		return
	var d := docs[index]
	var go := func() -> void:
		_drop(d)
		if after.is_valid():
			after.call()
	if d.dirty() and not d.blank():
		switch_tab(index)
		_ask_to_save(d, go)
	else:
		go.call()


func _drop(d: Doc) -> void:
	var index := docs.find(d)
	if index < 0:
		return
	_remove(d)
	if index < current or current >= docs.size():
		current = maxi(0, current - 1)
	if docs.is_empty() and embedded:
		# There is no window to close with the last tab.
		new_doc()
	elif docs.is_empty():
		_leave()
	else:
		_refresh()


func _move_tab(from: int, to: int) -> void:
	if from == to or from < 0 or to < 0 or from >= docs.size() or to >= docs.size():
		return
	var d := docs[from]
	var shown := doc()
	docs.remove_at(from)
	docs.insert(to, d)
	current = docs.find(shown)
	_refresh()


## Closes the window. Unsaved documents are kept for the next run when tabs
## are reopened; otherwise each is asked about first.
func close() -> void:
	if _closed:
		return
	if not (_prefs and keep_session):
		for i in docs.size():
			if docs[i].dirty() and not docs[i].blank():
				close_tab(i, close)
				return
	_leave()


func _leave() -> void:
	if _closed:
		return
	save_state()
	_closed = true
	var window := get_window()
	if window == get_tree().root:
		get_tree().quit()
	else:
		window.queue_free()


func _on_files_dropped(files: PackedStringArray) -> void:
	for f in files:
		if not DirAccess.dir_exists_absolute(f):
			open_file(f)


## Draws the window again after the set of tabs changed.
func _refresh() -> void:
	if is_instance_valid(_host):
		rebuild()


# --- Window ----------------------------------------------------------------

func build(ctx: Dictionary) -> Control:
	theme = ctx.theme
	_host = MarginContainer.new()
	_host.size_flags_vertical = SIZE_EXPAND_FILL
	for i in docs.size():
		var e := docs[i].edit
		if e.get_parent():
			e.get_parent().remove_child(e)
		_host.add_child(e)
		e.visible = i == current
		_style(docs[i])
		docs[i].marked = docs[i].dirty()

	_tab_strip = null
	_tab_bar = null
	var tabs: Control
	if ctx.win:
		_tab_strip = TabStrip.new(theme)
		_tab_strip.glyph = "note"
		_tab_strip.set_tabs(_tab_titles(), current)
		_tab_strip.tab_selected.connect(switch_tab)
		_tab_strip.tab_close_pressed.connect(close_tab)
		_tab_strip.new_tab_pressed.connect(new_doc)
		_tab_strip.tab_moved.connect(_move_tab)
		_tab_strip.tab_menu_requested.connect(_on_tab_menu)
		tabs = _tab_strip
	else:
		_tab_bar = TabBar.new()
		_tab_bar.tab_close_display_policy = TabBar.CLOSE_BUTTON_SHOW_ACTIVE_ONLY
		_tab_bar.clip_tabs = true
		_tab_bar.max_tab_width = 220
		_tab_bar.focus_mode = FOCUS_NONE
		_tab_bar.size_flags_horizontal = SIZE_EXPAND_FILL
		for t in _tab_titles():
			_tab_bar.add_tab(t)
		_tab_bar.current_tab = current
		_tab_bar.tab_changed.connect(switch_tab)
		_tab_bar.tab_close_pressed.connect(close_tab)
		_tab_bar.drag_to_rearrange_enabled = true
		_tab_bar.active_tab_rearranged.connect(func(to: int) -> void: _move_tab(current, to))
		_tab_bar.tab_rmb_clicked.connect(func(i: int) -> void: _on_tab_menu(i, get_local_mouse_position()))
		tabs = _tab_bar

	_find_bar = _build_find()
	var status := _build_status()
	var page: Control = UI.panel("LayerPanel" if ctx.win else "DetailPanel", UI.vbox([_find_bar, UI.expand(_host, true, true), status], 0))
	page.size_flags_vertical = SIZE_EXPAND_FILL
	var body: Control
	if ctx.win:
		var top: Control
		if ctx.frame:
			var drag: Control = ctx.frame.new_drag_area()
			var buttons: Control = ctx.frame.new_caption_buttons()
			top = UI.hbox([UI.margin(tabs, 8, 8, 0, 0), drag, buttons], 0)
			ctx.frame.track(top, drag, buttons)
		else:
			top = UI.margin(UI.hbox([tabs, UI.spacer()], 0), 8, 8, 8, 0)
		var menus := UI.hbox([
			_menu("File", _file_menu), _menu("Edit", _edit_menu), _menu("View", _view_menu), UI.spacer(),
			_tool("search", "Find (Ctrl+F)", show_find.bind(false)), _tool("gear", "Settings", open_settings),
		], 2)
		menus.get_child(menus.get_child_count() - 1).visible = not embedded
		var bar := PanelContainer.new()
		bar.add_theme_stylebox_override("panel", UI.chrome_box(theme))
		bar.add_child(UI.margin(menus, 8, 3, 8, 3))
		body = UI.vbox([top, bar, HSeparator.new(), page], 0)
	else:
		_title = UI.label("", "SectionLabel")
		_title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		_title.custom_minimum_size = Vector2(60, 0)
		_title.size_flags_horizontal = SIZE_EXPAND_FILL
		_title.mouse_filter = MOUSE_FILTER_IGNORE
		var files := UI.panel("GlassPanel", UI.hbox([
			_tool("plus", "New tab (Cmd+T)", new_doc), _tool("folder", "Open (Cmd+O)", ask_open), _tool("save", "Save (Cmd+S)", save.bind(-1, Callable())),
		], 0))
		var more_button := _menu("", _all_menus)
		more_button.icon = UI.icon(theme, "ellipsis", "Icons")
		more_button.tooltip_text = "More"
		var more := UI.panel("GlassPanel", UI.hbox([_tool("search", "Find (Cmd+F)", show_find.bind(false)), more_button], 0))
		var toolbar := UI.hbox([UI.spacer(Vector2(62 if ctx.inset > 0 else 0, 0)), _title, files, more], 10)
		toolbar.get_child(0).size_flags_horizontal = SIZE_SHRINK_BEGIN
		# Tabs appear once there is more than one, as in TextEdit.
		var tab_row := UI.margin(UI.hbox([tabs, _tool("plus", "New tab (Cmd+T)", new_doc)], 4), 12, 0, 12, 6)
		tab_row.visible = docs.size() > 1
		body = UI.vbox([UI.margin(toolbar, 14, 10, 14, 9), tab_row, HSeparator.new(), page], 0)
	return body


func built() -> void:
	_show_current()
	if find_open:
		_find_field.grab_focus.call_deferred()
	if args.has("show"):
		_show_for_capture.call_deferred(args.show)
		args.erase("show")


## For captures: opens a menu or a dialog by name.
func _show_for_capture(what: String) -> void:
	match what:
		"ask": _ask_to_save(doc(), Callable())
		"goto": ask_go_to()
		"alert": _tell("data.bin doesn't look like a text file.")
		_:
			for b: MenuButton in _shell.find_children("*", "MenuButton", true, false):
				if b.text.to_lower() == what or (what == "more" and b.text == "") or (what == "encoding" and b == _encoding):
					b.show_popup()
					return


func _tool(glyph: String, tip: String, action: Callable, icons: String = "Icons") -> Button:
	var b := UI.button("", "FlatButton", UI.icon(theme, glyph, icons))
	b.tooltip_text = tip
	b.focus_mode = FOCUS_NONE
	b.pressed.connect(action)
	return b


func _tab_titles() -> Array:
	var out := []
	for d in docs:
		out.append(("• " if d.dirty() else "") + d.name)
	return out


func _show_titles() -> void:
	if not is_instance_valid(_host) or docs.is_empty():
		return
	var titles := _tab_titles()
	for i in docs.size():
		docs[i].marked = docs[i].dirty()
		if _tab_strip and i < _tab_strip.tab_count():
			_tab_strip.set_title(i, titles[i])
		if _tab_bar and i < _tab_bar.tab_count:
			_tab_bar.set_tab_title(i, titles[i])
	var d := doc()
	if not embedded:
		get_window().title = "%s – %s" % [d.name, app_title]
	if is_instance_valid(_title):
		_title.text = d.name + (" — Edited" if d.dirty() else "")


func _on_text_changed(d: Doc) -> void:
	if d.dirty() != d.marked:
		_show_titles()
	_later.start()


## A moment after the last change: what is too slow to do on every key.
func _settled() -> void:
	if docs.is_empty():
		return
	_show_titles()
	_show_length()
	if find_open:
		_collect()
		_show_count()


func _on_edit_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.is_command_or_control_pressed():
		if event.button_index == MOUSE_BUTTON_WHEEL_UP or event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			set_zoom(zoom + (10 if event.button_index == MOUSE_BUTTON_WHEEL_UP else -10))
			doc().edit.accept_event()


func set_zoom(to: int) -> void:
	zoom = clampi(to, ZOOM_MIN, ZOOM_MAX)
	for d in docs:
		_style(d)
	if is_instance_valid(_zoom_button):
		_zoom_button.text = "%d%%" % zoom


func open_settings() -> void:
	for node in get_tree().get_nodes_in_group(Look.GROUP):
		if node.has_method("show_page"):
			node.show_page("editor")
			node.get_window().grab_focus()
			return
	var at := get_window().position + Vector2i(60, 60)
	var settings: Node = App.open(self, load("res://apps/settings/settings.gd"), at, Vector2i(960, 660))
	settings.show_page("editor")


# --- Menus -----------------------------------------------------------------
# Each menu is a list of items: [text, shortcut, action, options], null for a
# line, or [text, items] for a menu inside it. Options: check (shown ticked
# or not), off (greyed out), tip.

func _file_menu() -> Array:
	var d := doc()
	var again := []
	for path: String in recent:
		again.append([path.get_file(), 0, open_file.bind(path)])
	if again.is_empty():
		again.append(["No recent files", 0, Callable(), {"off": true}])
	else:
		again.append(null)
		again.append(["Clear this list", 0, func() -> void:
			recent.clear()
			save_state()])
	if OS.has_feature("web"):
		# A browser has no folders to save into: files come in through its
		# file picker and go out as downloads.
		return [
			["New tab", 0, new_doc],
			["Open…", 0, ask_open],
			null,
			["Download", CMD | KEY_S, save.bind(-1, Callable())],
			null,
			["Close tab", 0, func() -> void: close_tab(current)],
		]
	return [
		["New tab", CMD | KEY_T, new_doc],
		["Open…", CMD | KEY_O, ask_open],
		["Open recent", again],
		null,
		["Save", CMD | KEY_S, save.bind(-1, Callable())],
		["Save as…", CMD | KEY_MASK_SHIFT | KEY_S, ask_save_as.bind(-1, Callable())],
		["Save all", 0, save_all],
		["Read again from disk", 0, reload, {"off": d.path == ""}],
		null,
		["Show in File Explorer", 0, show_in_explorer, {"off": d.path == ""}],
		["Copy path", 0, func() -> void: DisplayServer.clipboard_set(d.path), {"off": d.path == ""}],
		null,
		["Close tab", CMD | KEY_W, func() -> void: close_tab(current)],
		["Close window", 0, close],
	]


func _edit_menu() -> Array:
	var e := doc().edit
	var picked := e.has_selection()
	return [
		["Undo", CMD | KEY_Z, e.undo, {"off": not e.has_undo()}],
		["Redo", CMD | KEY_Y, e.redo, {"off": not e.has_redo()}],
		null,
		["Cut", CMD | KEY_X, e.cut, {"off": not picked}],
		["Copy", CMD | KEY_C, e.copy, {"off": not picked}],
		["Paste", CMD | KEY_V, e.paste, {"off": not DisplayServer.clipboard_has()}],
		["Delete", KEY_DELETE, e.delete_selection, {"off": not picked}],
		null,
		["Find…", CMD | KEY_F, show_find.bind(false)],
		["Find next", KEY_F3, find_step.bind(1)],
		["Find previous", KEY_MASK_SHIFT | KEY_F3, find_step.bind(-1)],
		["Replace…", CMD | KEY_H, show_find.bind(true)],
		["Go to line…", CMD | KEY_G, ask_go_to],
		null,
		["Select all", CMD | KEY_A, e.select_all],
		["Time and date", KEY_F5, insert_time],
	]


func _view_menu() -> Array:
	return [
		["Zoom in", 0, func() -> void: set_zoom(zoom + 10), {"off": zoom >= ZOOM_MAX, "tip": "Ctrl and +, or Ctrl and the mouse wheel"}],
		["Zoom out", 0, func() -> void: set_zoom(zoom - 10), {"off": zoom <= ZOOM_MIN, "tip": "Ctrl and -, or Ctrl and the mouse wheel"}],
		["Actual size", CMD | KEY_0, set_zoom.bind(100), {"off": zoom == 100}],
		null,
		["Word wrap", KEY_MASK_ALT | KEY_Z, func() -> void: _set_option("wrap", not wrap), {"check": wrap}],
		["Line numbers", 0, func() -> void: _set_option("numbers", not numbers), {"check": numbers}],
		["Fixed-width font", 0, func() -> void: _set_option("mono", not mono), {"check": mono}],
		["Status bar", 0, func() -> void: _set_option("status_bar", not status_bar), {"check": status_bar}],
	]


## Everything, for the one menu of the macOS layout.
func _all_menus() -> Array:
	var out := _file_menu()
	if not OS.has_feature("web"):
		out.resize(out.size() - 3)  # closing is the window's own buttons there
	out.append_array([null, ["Edit", _edit_menu()], ["View", _view_menu()]])
	if not embedded:
		out.append_array([null, ["Settings…", 0, open_settings]])
	return out


## A menu button whose items are worked out each time it opens.
func _menu(text: String, items: Callable) -> MenuButton:
	var b := MenuButton.new()
	b.theme_type_variation = "FlatMenuButton"
	b.text = text
	b.focus_mode = FOCUS_NONE
	b.switch_on_hover = true
	var pm := b.get_popup()
	pm.about_to_popup.connect(func() -> void: _fill_menu(pm, items.call()))
	pm.id_pressed.connect(_on_menu_item.bind(pm))
	return b


func _fill_menu(pm: PopupMenu, items: Array) -> void:
	pm.clear(true)
	var actions := []
	for it: Variant in items:
		if it == null:
			pm.add_separator()
			continue
		var id := actions.size()
		if it[1] is Array:
			var inner := PopupMenu.new()
			inner.id_pressed.connect(_on_menu_item.bind(inner))
			_fill_menu(inner, it[1])
			pm.add_submenu_node_item(it[0], inner, id)
			actions.append(Callable())
			continue
		var o: Dictionary = it[3] if it.size() > 3 else {}
		if o.has("check"):
			pm.add_check_item(it[0], id, it[1])
			pm.set_item_checked(pm.get_item_index(id), o.check)
		else:
			pm.add_item(it[0], id, it[1])
		pm.set_item_disabled(pm.get_item_index(id), o.get("off", false))
		pm.set_item_tooltip(pm.get_item_index(id), o.get("tip", ""))
		actions.append(it[2])
	pm.set_meta("actions", actions)


func _on_menu_item(id: int, pm: PopupMenu) -> void:
	var action: Callable = pm.get_meta("actions")[id]
	if action.is_valid():
		action.call()


func _on_tab_menu(index: int, at: Vector2) -> void:
	if _tab_menu == null:
		_tab_menu = PopupMenu.new()
		_tab_menu.id_pressed.connect(_on_menu_item.bind(_tab_menu))
		add_child(_tab_menu)
	_tab_menu_for = index
	var d := docs[index]
	_fill_menu(_tab_menu, [
		["Save", 0, save.bind(index, Callable())],
		["Copy path", 0, func() -> void: DisplayServer.clipboard_set(d.path), {"off": d.path == ""}],
		null,
		["Close tab", 0, close_tab.bind(index, Callable())],
		["Close other tabs", 0, _close_others.bind(d), {"off": docs.size() < 2}],
	])
	_tab_menu.popup(Rect2i(get_window().position + Vector2i(at), Vector2i.ZERO))


func _close_others(keep: Doc) -> void:
	for i in docs.size():
		if docs[i] != keep:
			close_tab(i, _close_others.bind(keep))
			return


func show_in_explorer() -> void:
	var d := doc()
	if d.path == "":
		return
	var explorer: Script = load("res://explorer/explorer.gd")
	var at := get_window().position + Vector2i(60, 60)
	var shown: Node = explorer.open_hosted(self, Look.theme_id(), Look.win, at, Vector2i(1000, 660))
	shown._go(d.path.get_base_dir())
	shown._select_names([d.path.get_file()])


func insert_time() -> void:
	var t := Time.get_datetime_dict_from_system()
	doc().edit.insert_text_at_caret("%02d:%02d %04d-%02d-%02d" % [t.hour, t.minute, t.year, t.month, t.day])


func _input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed) or _closed or docs.is_empty() or _dialog_open():
		return
	var k: Key = event.keycode
	var shift: bool = event.shift_pressed
	var done := true
	if event.is_command_or_control_pressed() and not event.alt_pressed:
		match k:
			KEY_N, KEY_T: new_doc()
			KEY_O: ask_open()
			KEY_S:
				if shift:
					ask_save_as()
				else:
					save()
			KEY_W: close_tab(current)
			KEY_F: show_find(false)
			KEY_H: show_find(true)
			KEY_G: ask_go_to()
			KEY_EQUAL, KEY_PLUS, KEY_KP_ADD: set_zoom(zoom + 10)
			KEY_MINUS, KEY_KP_SUBTRACT: set_zoom(zoom - 10)
			KEY_0, KEY_KP_0: set_zoom(100)
			KEY_TAB, KEY_PAGEDOWN, KEY_PAGEUP:
				var back: bool = k == KEY_PAGEUP or (k == KEY_TAB and shift)
				switch_tab(posmod(current + (-1 if back else 1), docs.size()))
			_: done = false
	elif k == KEY_F3:
		find_step(-1 if shift else 1)
	elif k == KEY_F5:
		insert_time()
	elif k == KEY_ESCAPE and find_open:
		hide_find()
	elif k == KEY_Z and event.alt_pressed:
		_set_option("wrap", not wrap)
	else:
		done = false
	if done:
		get_viewport().set_input_as_handled()


# --- Find and replace ------------------------------------------------------

func _build_find() -> Control:
	var open_replace := _tool("chevron_down" if replace_open else "chevron_right", "Replace (Ctrl+H)", func() -> void: show_find(not replace_open))
	_find_field = LineEdit.new()
	_find_field.placeholder_text = "Find"
	_find_field.text = query
	_find_field.custom_minimum_size = Vector2(260, 0)
	_find_field.clear_button_enabled = true
	_find_field.text_changed.connect(func(t: String) -> void:
		query = t
		_search_changed())
	_find_field.text_submitted.connect(func(_t: String) -> void: find_step(-1 if Input.is_key_pressed(KEY_SHIFT) else 1))
	_find_count = UI.label("", "CaptionLabel")
	_find_count.custom_minimum_size = Vector2(76, 0)
	var case := _toggle("Aa", "Match case", match_case, func(on: bool) -> void:
		match_case = on
		_search_changed())
	var word := _toggle("W", "Whole words only", whole_word, func(on: bool) -> void:
		whole_word = on
		_search_changed())
	var row := UI.hbox([
		open_replace, _find_field, _tool("arrow_up", "Previous (Shift+F3)", find_step.bind(-1)), _tool("arrow_down", "Next (F3)", find_step.bind(1)),
		case, word, UI.center_v(_find_count), UI.spacer(), _tool("close", "Close (Esc)", hide_find),
	], 4)
	_replace_field = LineEdit.new()
	_replace_field.placeholder_text = "Replace with"
	_replace_field.text = replacement
	_replace_field.custom_minimum_size = Vector2(260, 0)
	_replace_field.text_changed.connect(func(t: String) -> void: replacement = t)
	_replace_field.text_submitted.connect(func(_t: String) -> void: replace_one())
	var one := UI.button("Replace")
	one.pressed.connect(replace_one)
	var all := UI.button("Replace all")
	all.pressed.connect(replace_all)
	var indent := UI.spacer(Vector2(0, 0))
	indent.size_flags_horizontal = SIZE_SHRINK_BEGIN
	_replace_row = UI.hbox([indent, _replace_field, one, all], 4)
	_replace_row.visible = replace_open
	# Lined up under the find box, whatever the theme makes the button's width.
	open_replace.resized.connect(func() -> void: indent.custom_minimum_size.x = open_replace.size.x)
	var bar := UI.vbox([UI.margin(UI.vbox([row, _replace_row], 6), 8, 6, 8, 6), HSeparator.new()], 0)
	bar.visible = find_open
	return bar


func _toggle(text: String, tip: String, on: bool, changed: Callable) -> Button:
	var b := UI.button(text, "ToggleButton")
	b.toggle_mode = true
	b.button_pressed = on
	b.tooltip_text = tip
	b.focus_mode = FOCUS_NONE
	b.toggled.connect(changed)
	return b


## Opens the find bar, looking for the selected text when there is some.
func show_find(with_replace: bool = false) -> void:
	var e := doc().edit
	if e.has_selection() and e.get_selection_from_line() == e.get_selection_to_line():
		query = e.get_selected_text()
	var redraw := replace_open != with_replace
	find_open = true
	replace_open = with_replace
	if redraw:
		rebuild()
	_find_bar.visible = true
	_find_field.text = query
	_find_field.grab_focus()
	_find_field.select_all()
	_search_changed()


func hide_find() -> void:
	find_open = false
	_find_bar.visible = false
	_search_changed()
	doc().edit.grab_focus()


func _flags() -> int:
	return (TextEdit.SEARCH_MATCH_CASE if match_case else 0) | (TextEdit.SEARCH_WHOLE_WORDS if whole_word else 0)


## The query, its options or the document changed.
func _search_changed() -> void:
	for d in docs:
		var shown := find_open and d == doc()
		d.edit.set_search_text(query if shown else "")
		d.edit.set_search_flags(_flags())
		d.edit.queue_redraw()
	_collect()
	_show_count()


func _collect() -> void:
	hits.clear()
	if query == "" or not find_open or docs.is_empty():
		return
	var e := doc().edit
	var line := 0
	var column := 0
	while hits.size() < MATCH_LIMIT:
		var found := e.search(query, _flags(), line, column)
		# Past the last one the search starts again from the top.
		if found.x < 0 or found.y < line or (found.y == line and found.x < column):
			break
		hits.append(found)
		line = found.y
		column = found.x + query.length()
		if column >= e.get_line(line).length():
			line += 1
			column = 0
			if line >= e.get_line_count():
				break


## Which match is selected, or -1.
func hit_index() -> int:
	var e := doc().edit
	if not e.has_selection():
		return -1
	return hits.find(Vector2i(e.get_selection_from_column(), e.get_selection_from_line()))


func _show_count() -> void:
	if not is_instance_valid(_find_count):
		return
	var at := hit_index()
	var many := "%d+" % MATCH_LIMIT if hits.size() >= MATCH_LIMIT else str(hits.size())
	if query == "":
		_find_count.text = ""
	elif hits.is_empty():
		_find_count.text = "No results"
	elif at >= 0:
		_find_count.text = "%d of %s" % [at + 1, many]
	else:
		_find_count.text = many + (" result" if hits.size() == 1 else " results")
	_find_count.add_theme_color_override("font_color", theme.get_color("font_color", "DangerButton" if query != "" and hits.is_empty() else "CaptionLabel"))


## Selects the next match (or the previous: -1), going round at the ends.
func find_step(direction: int = 1) -> void:
	if not find_open:
		show_find(replace_open)
	if hits.is_empty():
		return
	var e := doc().edit
	var here := Vector2i(e.get_caret_column(), e.get_caret_line())
	var on_hit := hit_index()
	var to := 0
	if on_hit >= 0:
		to = posmod(on_hit + direction, hits.size())
	else:
		if e.has_selection():
			here = Vector2i(e.get_selection_from_column(), e.get_selection_from_line())
		# The first match at or after the caret; before it when going back.
		to = hits.size()
		for i in hits.size():
			if hits[i].y > here.y or (hits[i].y == here.y and hits[i].x >= here.x):
				to = i
				break
		to = posmod(to if direction > 0 else to - 1, hits.size())
	var hit := hits[to]
	e.select(hit.y, hit.x, hit.y, hit.x + query.length())
	e.center_viewport_to_caret()
	_show_count()


## Replaces the selected match and moves to the next.
func replace_one() -> void:
	var e := doc().edit
	if hit_index() < 0:
		find_step(1)
		return
	e.begin_complex_operation()
	e.delete_selection()
	e.insert_text_at_caret(replacement)
	e.end_complex_operation()
	_collect()
	find_step(1)


## Replaces every match, as one step to undo. Returns how many.
func replace_all() -> int:
	_collect()
	var e := doc().edit
	var n := hits.size()
	if n == 0:
		return 0
	e.begin_complex_operation()
	for i in range(n - 1, -1, -1):
		var hit := hits[i]
		e.remove_text(hit.y, hit.x, hit.y, hit.x + query.length())
		e.insert_text(replacement, hit.y, hit.x)
	e.end_complex_operation()
	_collect()
	_show_count()
	_show_titles()
	_say("Replaced %d" % n)
	return n


# --- Status bar ------------------------------------------------------------

func _build_status() -> Control:
	var small := theme.get_font_size("font_size", "CaptionLabel")
	_position = UI.button("", "FlatButton")
	_position.tooltip_text = "Go to line (Ctrl+G)"
	_position.focus_mode = FOCUS_NONE
	_position.pressed.connect(ask_go_to)
	_length = UI.label("", "CaptionLabel")
	_notice = UI.label("", "CaptionLabel")
	_notice.size_flags_horizontal = SIZE_EXPAND_FILL
	_notice.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_notice.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_zoom_button = UI.button("%d%%" % zoom, "FlatButton")
	_zoom_button.tooltip_text = "Zoom. Click for actual size"
	_zoom_button.focus_mode = FOCUS_NONE
	_zoom_button.pressed.connect(set_zoom.bind(100))
	_language = UI.label("", "CaptionLabel")
	_ends = _menu("", func() -> Array:
		return [
			["Windows (CRLF)", 0, set_line_ends.bind(true), {"check": doc().crlf}],
			["Unix (LF)", 0, set_line_ends.bind(false), {"check": not doc().crlf}],
		])
	_ends.tooltip_text = "Line endings"
	_encoding = _menu("", func() -> Array:
		var out := []
		for e in TextFile.ENCODINGS:
			out.append([e[1], 0, set_encoding.bind(e[0]), {"check": doc().encoding == e[0]}])
		return out)
	_encoding.tooltip_text = "Encoding to save in"
	for b: Button in [_position, _zoom_button, _ends, _encoding]:
		b.add_theme_font_size_override("font_size", small)
		b.add_theme_font_override("font", theme.get_font("font", "Label"))
	var row := UI.hbox([_position, _sep(), UI.center_v(_length), _notice, UI.center_v(_language), _sep(), _zoom_button, _sep(), _ends, _sep(), _encoding], 6)
	var bar := UI.vbox([HSeparator.new(), UI.margin(row, 8, 1, 8, 2)], 0)
	bar.visible = status_bar
	return bar


func _sep() -> VSeparator:
	var s := VSeparator.new()
	s.custom_minimum_size = Vector2(1, 14)
	s.size_flags_vertical = SIZE_SHRINK_CENTER
	return s


func _show_position() -> void:
	if not is_instance_valid(_position) or docs.is_empty():
		return
	var e := doc().edit
	_position.text = "Ln %d, Col %d" % [e.get_caret_line() + 1, e.get_caret_column() + 1]
	_show_length()
	if find_open:
		_show_count()


func _show_length() -> void:
	if not is_instance_valid(_length) or docs.is_empty():
		return
	var e := doc().edit
	if e.has_selection():
		var n := e.get_selected_text().length()
		_length.text = "%s selected" % _grouped(n)
		return
	var total := maxi(0, e.get_line_count() - 1)
	for i in e.get_line_count():
		total += e.get_line(i).length()
	_length.text = "%s character%s" % [_grouped(total), "" if total == 1 else "s"]


func _show_file_facts() -> void:
	if not is_instance_valid(_ends) or docs.is_empty():
		return
	var d := doc()
	_ends.text = "Windows (CRLF)" if d.crlf else "Unix (LF)"
	_encoding.text = TextFile.encoding_name(d.encoding)
	_language.text = Syntax.language(d.name)


static func _grouped(n: int) -> String:
	var s := str(n)
	var out := ""
	for i in s.length():
		if i > 0 and (s.length() - i) % 3 == 0:
			out += ","
		out += s[i]
	return out


func set_line_ends(crlf: bool) -> void:
	var d := doc()
	if d.crlf != crlf:
		d.crlf = crlf
		d.touched = true
	_show_file_facts()
	_show_titles()


func set_encoding(id: String) -> void:
	var d := doc()
	if d.encoding != id:
		d.encoding = id
		d.touched = true
	_show_file_facts()
	_show_titles()


## A passing remark in the status bar.
func _say(text: String) -> void:
	if not is_instance_valid(_notice):
		return
	_notice.text = text
	var shown := _notice
	get_tree().create_timer(4.0).timeout.connect(func() -> void:
		if is_instance_valid(shown) and shown.text == text:
			shown.text = "")


# --- Dialogs ---------------------------------------------------------------

func _dialog_open() -> bool:
	for d: Variant in [_files, _ask, _alert, _go_to]:
		if d != null and d.visible:
			return true
	return false


## Something went wrong that the user has to know about.
func _tell(text: String) -> void:
	if not is_instance_valid(_host):
		push_warning(text)
		return
	if _alert == null:
		_alert = AcceptDialog.new()
		_alert.title = app_title
		_alert.unresizable = true
		_alert.transparent = true
		add_child(_alert)
	_alert.dialog_text = text
	_alert.popup_centered()


func _file_dialog(mode: FileDialog.FileMode, title: String, chosen: Callable) -> void:
	if _files == null:
		_files = FileDialog.new()
		_files.access = FileDialog.ACCESS_FILESYSTEM
		_files.use_native_dialog = true
		_files.transparent = true
		_files.filters = PackedStringArray(["*.* ; All files", "*.txt, *.md, *.log ; Text", "*.gd, *.py, *.js, *.ts, *.c, *.cpp, *.h, *.cs, *.json ; Code"])
		_files.file_selected.connect(func(path: String) -> void: _file_chosen.call(PackedStringArray([path])))
		_files.files_selected.connect(func(paths: PackedStringArray) -> void: _file_chosen.call(paths))
		add_child(_files)
	_files.file_mode = mode
	_files.title = title
	_file_chosen = chosen
	var d := doc()
	if d.path != "":
		_files.current_dir = d.path.get_base_dir()
	elif _files.current_dir == "" or _files.current_dir.begins_with("res://"):
		_files.current_dir = OS.get_system_dir(OS.SYSTEM_DIR_DOCUMENTS)
	if mode == FileDialog.FILE_MODE_SAVE_FILE:
		_files.current_file = d.name if d.path != "" else d.name + ".txt"
	_files.popup_centered(Vector2i(760, 520))


func ask_open() -> void:
	if OS.has_feature("web"):
		_pick_in_browser()
		return
	_file_dialog(FileDialog.FILE_MODE_OPEN_FILES, "Open", func(paths: PackedStringArray) -> void:
		for p in paths:
			open_file(p))


func ask_save_as(index: int = -1, after: Callable = Callable()) -> void:
	if index >= 0:
		switch_tab(index)
	var d := doc()
	if OS.has_feature("web"):
		save(docs.find(d), after)
		return
	_file_dialog(FileDialog.FILE_MODE_SAVE_FILE, "Save as", func(paths: PackedStringArray) -> void:
		if save_to(paths[0], docs.find(d)) and after.is_valid():
			after.call())


func _ask_to_save(d: Doc, after: Callable) -> void:
	if _ask == null:
		_ask = ConfirmationDialog.new()
		_ask.title = app_title
		_ask.unresizable = true
		_ask.transparent = true
		_ask.ok_button_text = "Save"
		_ask.add_button("Don't save", false, "discard")
		_ask.confirmed.connect(func() -> void: save(current, _ask_after))
		_ask.custom_action.connect(func(_action: StringName) -> void:
			_ask.hide()
			_ask_after.call())
		add_child(_ask)
	_ask_after = after
	_ask.dialog_text = "Save the changes to %s?" % d.name
	_ask.popup_centered()


func ask_go_to() -> void:
	if _go_to == null:
		_go_to = ConfirmationDialog.new()
		_go_to.title = "Go to line"
		_go_to.unresizable = true
		_go_to.transparent = true
		_go_to.ok_button_text = "Go to"
		_go_to_line = SpinBox.new()
		_go_to_line.min_value = 1
		_go_to_line.custom_minimum_size = Vector2(220, 0)
		_go_to.add_child(_go_to_line)
		_go_to.register_text_enter(_go_to_line.get_line_edit())
		_go_to.confirmed.connect(func() -> void: go_to_line(int(_go_to_line.value)))
		add_child(_go_to)
	var e := doc().edit
	_go_to_line.max_value = e.get_line_count()
	_go_to_line.value = e.get_caret_line() + 1
	_go_to.popup_centered()
	_go_to_line.get_line_edit().grab_focus()
	_go_to_line.get_line_edit().select_all()


func go_to_line(line: int) -> void:
	var e := doc().edit
	e.deselect()
	e.set_caret_line(clampi(line, 1, e.get_line_count()) - 1)
	e.set_caret_column(0)
	e.center_viewport_to_caret()
	e.grab_focus()


# --- In a browser ----------------------------------------------------------

var _picked: JavaScriptObject  # kept, or the browser's call has nowhere to land

## Hands a document to the browser as a download.
func _download(d: Doc) -> void:
	var out := TextFile.encode(d.edit.text, d.encoding, d.crlf)
	var name := d.name if d.name.get_extension() != "" else d.name + ".txt"
	JavaScriptBridge.download_buffer(out.bytes, name, "text/plain")
	d.touched = false
	d.edit.tag_saved_version()
	_show_titles()
	_say("Downloaded " + name)


## Asks the browser for files; each arrives in `_on_picked`.
func _pick_in_browser() -> void:
	_picked = JavaScriptBridge.create_callback(_on_picked)
	JavaScriptBridge.get_interface("window").desktopUiPicked = _picked
	JavaScriptBridge.eval("""(function () {
		var input = document.createElement('input');
		input.type = 'file';
		input.multiple = true;
		input.onchange = function () {
			Array.from(input.files).forEach(function (file) {
				var reader = new FileReader();
				reader.onload = function () { window.desktopUiPicked(file.name, new Uint8Array(reader.result)); };
				reader.readAsArrayBuffer(file);
			});
		};
		input.click();
	})()""", true)


func _on_picked(from_browser: Array) -> void:
	var name := str(from_browser[0])
	var read := TextFile.decode(JavaScriptBridge.js_buffer_to_packed_byte_array(from_browser[1]), name)
	if read.has("error"):
		_tell(read.error)
		return
	_add_named(name, read.text, read.crlf, read.encoding)
	_refresh()


# --- From other apps -------------------------------------------------------

## Whether a file is one to open here without being asked: text and code,
## but not a picture that happens to be text.
static func handles(path: String) -> bool:
	return Syntax.is_text(path) and path.get_extension().to_lower() != "svg"


## Opens a file in an editor window: the one already open, or a new one.
static func edit(host: Node, path: String) -> Node:
	var editor: Node = host.get_tree().get_first_node_in_group(GROUP)
	if editor == null:
		var from := host.get_window()
		editor = App.open(host, load("res://apps/editor/editor.gd"), from.position + Vector2i(48, 48), Vector2i(900, 640))
	editor.open_file(path)
	editor.get_window().grab_focus()
	return editor
