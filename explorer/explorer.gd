extends Control
## A real file explorer built on the showcase themes.
##
## Run it with:
##   godot --path . res://explorer/explorer.tscn
## Options after `--`: --dir=<folder> --theme=<id> --os=mac|win --view=details|icons
##   --preview --shot=<file.png> --no-prefs (ignore and do not write saved settings)
##   --native-frame (keep the system title bar on Windows)

const UI := preload("res://showcase/ui.gd")
const FS := preload("res://explorer/fs.gd")
const Job := preload("res://explorer/job.gd")
const Thumbs := preload("res://explorer/thumbs.gd")
const Chrome := preload("res://native/window_chrome.gd")
const TabStrip := preload("res://explorer/tab_strip.gd")
const Properties := preload("res://explorer/properties.gd")
const SysClip := preload("res://explorer/sys_clipboard.gd")
const TabDrag := preload("res://explorer/tab_drag.gd")
const GROUP := "explorers"  # every open explorer window
const UNDO_LIMIT := 50
## Names the files of a drag for the native helper; see native/window_frame.c.
const DRAG_VARIABLE := "DESKTOP_UI_DRAG_FILES"
const Bin := preload("res://explorer/bin.gd")
## Jobs that make new things, and what undoing them is called.
const MADE := {"copy": "Copy", "zip": "Compress", "unzip": "Extract"}
const FOLDER_TINT := Color("e8a33d")

const PREFS := "user://explorer.cfg"
const Look := preload("res://apps/look.gd")
const Editor := preload("res://apps/editor/editor.gd")
const SEARCH_LIMIT := 1000
const THEMES := [
	["macos27_light", "macOS 27 Light"], ["macos27_dark", "macOS 27 Dark"],
	["fluent_light", "Windows 11 Light"], ["fluent_dark", "Windows 11 Dark"],
	["cupertino_light", "Cupertino Light"], ["cupertino_dark", "Cupertino Dark"],
	["adwaita_light", "Adwaita Light"], ["adwaita_dark", "Adwaita Dark"],
	["material_light", "Material 3 Light"], ["material_dark", "Material 3 Dark"],
]

enum M {
	OPEN, OPEN_TAB, OPEN_LOCATION, REVEAL, TERMINAL, CUT, COPY, PASTE, COPY_PATH, RENAME, TRASH, DELETE,
	PIN, UNPIN, NEW_FOLDER, NEW_FILE, REFRESH, SELECT_ALL, HIDDEN, PREVIEW, VIEW_DETAILS, VIEW_ICONS,
	RECURSIVE, NEW_TAB, CLOSE_TAB, LAYOUT_MAC, LAYOUT_WIN, PLACE_OPEN_TAB, PLACE_UNPIN,
	TAB_CLOSE, TAB_CLOSE_OTHERS, TAB_CLOSE_RIGHT, TAB_DUPLICATE,
	UNDO, PROPERTIES, PLACE_PIN, TAB_TO_WINDOW, REDO, EXTRACT, COMPRESS, EDIT,
	SORT_BASE = 100, THEME_BASE = 200,
}

# Settings (saved).
var _theme_id := "fluent_light"
var _win := true
var _view := "details"
var _sort_column := 0
var _sort_ascending := true
var _show_hidden := false
var _show_preview := false
var _recursive := false
## Text files open in the Text Editor here, not in another program.
var _open_text_here := true
var _pinned: Array = []
var _use_prefs := true
## Tests turn this off so that they leave the system clipboard alone.
var _use_system_clipboard := true
## Tests turn this off so that no real drag into other programs starts.
var _use_native_drag := true
## The explorer's own title bar and window buttons; null with the system frame.
var _chrome: Chrome

# Tabs. The current tab's state lives in the three variables below.
var _tabs: Array = []
var _tab := 0
var _path := ""
var _history: Array = []
var _hist_index := -1

var _entries: Array = []
var _shown: Array = []
var _filter := ""
var _error := ""
var _notice := ""
# The clipboard and the undo history belong to the app, not to one window.
static var _clip: PackedStringArray = []
static var _clip_cut := false
static var _sysclip: SysClip
## What can be undone, oldest first: {op, label, ...}.
static var _undo_stack: Array = []
## What was undone and can be done again, oldest first. Emptied by any new
## action.
static var _redo_stack: Array = []
## Files being dragged out of the app through Windows, the window they left
## from, and until when (in ticks) a drop of them counts as that drag.
static var _dragged_out := PackedStringArray()
static var _dragged_from := 0
static var _dragged_until := 0
## Set by the window that opens this one: the tabs to start with, and whether
## to draw the window frame. Empty for the first window.
var _start_tabs: Array = []
var _own_frame := true
var _closed := false
## Opened by another app in this project (the showcase): closing the last
## window leaves that app running, and its settings are not saved.
var _hosted := false
## The running job is an undo or a redo of this record: {mode, record}.
var _replay := {}
## The files of the drag under way in this window, while it can still leave.
var _drag_files := PackedStringArray()
## Sidebar folders left open, by path.
var _expanded := {}
var _props: Properties
var _job: Job
var _thumbs := Thumbs.new()
var _search_thread: Thread
var _search_id := 0
var _searching := false
var _signature := 0
var _mirroring := false
var _row_events := {}
var _editing_path := false
var _rows_pending := false
var _building := false

var _root: Control
var _list: Tree
var _grid: ItemList
var _places: Tree
var _place_paths := {}
var _crumb_host: Control
var _crumb_scroll: ScrollContainer
var _status: Label
var _selection: Label
var _space: Label
var _title: Label
var _back: Button
var _forward: Button
var _up: Button
var _tab_bar: TabBar  # macOS layout
var _tab_strip: TabStrip  # Windows layout
var _tab_row: Control
var _progress: ProgressBar
var _cancel: Button
var _preview: Control
var _preview_host: Control
var _search_field: LineEdit
var _context: PopupMenu
var _confirm: ConfirmationDialog
var _confirm_action := Callable()
var _rename_popup: PopupPanel
var _rename_edit: LineEdit
var _rename_entry := {}
var _context_dir := ""
var _context_place := ""
var _context_tab := 0
var _context_props: Array = []
var _watch: Timer


func _ready() -> void:
	add_to_group(GROUP)
	add_to_group(Look.GROUP)
	var first := _start_tabs.is_empty()
	if get_window() == get_tree().root:
		# Closing the first window must not end the app while others are open.
		get_tree().auto_accept_quit = false
	get_window().close_requested.connect(_close_window)
	var args := {}
	for a in OS.get_cmdline_user_args():
		# Command-line options are for the first window only.
		if first and a.begins_with("--"):
			var kv := a.substr(2).split("=", true, 1)
			args[kv[0]] = kv[1] if kv.size() > 1 else ""
	_use_prefs = _use_prefs and not args.has("no-prefs") and not args.has("shot")
	if first:
		# Follow the system by default: its platform and its light or dark
		# mode. Later windows are given the settings of the one they came from.
		# Linux has its window buttons on the right too, and its own theme.
		var linux := OS.get_name() in ["Linux", "FreeBSD", "NetBSD", "OpenBSD", "BSD"]
		_win = FS.is_windows() or linux
		var dark := DisplayServer.is_dark_mode_supported() and DisplayServer.is_dark_mode()
		_theme_id = ("adwaita_" if linux else "fluent_" if _win else "macos27_") + ("dark" if dark else "light")
		_load_prefs()
		if _use_prefs:
			Look.start()
	if args.has("theme"):
		_theme_id = args.theme
	if args.has("os"):
		_win = args.os == "win"
	if args.has("view"):
		_view = args.view
	if args.has("preview"):
		_show_preview = true
	if args.has("expand"):
		for p in args.expand.split(","):
			_expanded[FS.clean(p)] = true

	if Chrome.wanted() and _own_frame and not args.has("native-frame"):
		_chrome = Chrome.new()
		_chrome.close_pressed.connect(_close_window)
		add_child(_chrome)

	_context = PopupMenu.new()
	_context.id_pressed.connect(_on_menu)
	add_child(_context)
	_confirm = ConfirmationDialog.new()
	# Clear outside its rounded corners, where its own backdrop would show.
	_confirm.transparent = true
	_confirm.confirmed.connect(_confirmed)
	add_child(_confirm)
	_rename_edit = LineEdit.new()
	_rename_edit.text_submitted.connect(_rename_submitted)
	_rename_popup = PopupPanel.new()
	_rename_popup.add_child(_rename_edit)
	add_child(_rename_popup)
	_props = Properties.new()
	_props.applied.connect(_refresh)
	add_child(_props)
	if _use_system_clipboard and SysClip.available() and not args.has("shot"):
		if _sysclip == null:
			_sysclip = SysClip.new()
		_sysclip.changed.connect(_on_system_clipboard)
		_sysclip.read()
	_watch = Timer.new()
	_watch.wait_time = 2.0
	_watch.timeout.connect(_check_for_changes)
	add_child(_watch)
	_watch.start()
	_thumbs.loaded.connect(_on_thumb)
	get_window().files_dropped.connect(_on_os_drop)
	set_process(false)

	var start: String = FS.home()
	if args.has("dir"):
		start = FS.COMPUTER if args.dir == "" else FS.clean(args.dir)
	_tabs = [{"path": start, "history": [start], "index": 0}] if first else _start_tabs
	_load_tab(0)
	_build()
	if not first:
		_show_tab()
	if args.has("select"):
		_select_names(Array(args.select.split(",")))

	if args.has("shot"):
		for i in 40:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(args.shot)
		get_tree().quit()


func _confirmed() -> void:
	if _confirm_action.is_valid():
		_confirm_action.call()


func _exit_tree() -> void:
	_search_id += 1
	if _search_thread and _search_thread.is_started():
		_search_thread.wait_to_finish()
	if _job:
		_job.cancel()
		_job.wait()
	if _sysclip:
		_sysclip.wait()
	_thumbs.stop()


func _notification(what: int) -> void:
	if what == NOTIFICATION_DRAG_END:
		_drag_files = PackedStringArray()
	if what == NOTIFICATION_APPLICATION_FOCUS_IN and is_node_ready() and not _closed:
		_check_for_changes()
		# Something may have been copied in another program meanwhile.
		if _sysclip:
			_sysclip.read()


# --- Settings ----------------------------------------------------------------

func _load_prefs() -> void:
	if not _use_prefs:
		return
	var cfg := ConfigFile.new()
	if cfg.load(PREFS) != OK:
		return
	_theme_id = cfg.get_value("view", "theme", _theme_id)
	_win = cfg.get_value("view", "windows_layout", _win)
	_view = cfg.get_value("view", "mode", _view)
	_sort_column = cfg.get_value("view", "sort_column", 0)
	_sort_ascending = cfg.get_value("view", "sort_ascending", true)
	_show_hidden = cfg.get_value("view", "hidden", false)
	_show_preview = cfg.get_value("view", "preview", false)
	_recursive = cfg.get_value("view", "search_subfolders", false)
	_open_text_here = cfg.get_value("view", "editor", true)
	_pinned = cfg.get_value("places", "pinned", [])
	if not ResourceLoader.exists("res://themes/%s.tres" % _theme_id):
		_theme_id = "fluent_light"


func _save_prefs() -> void:
	if not _use_prefs:
		return
	var cfg := ConfigFile.new()
	cfg.set_value("view", "theme", _theme_id)
	cfg.set_value("view", "windows_layout", _win)
	cfg.set_value("view", "mode", _view)
	cfg.set_value("view", "sort_column", _sort_column)
	cfg.set_value("view", "sort_ascending", _sort_ascending)
	cfg.set_value("view", "hidden", _show_hidden)
	cfg.set_value("view", "preview", _show_preview)
	cfg.set_value("view", "search_subfolders", _recursive)
	cfg.set_value("view", "editor", _open_text_here)
	cfg.set_value("places", "pinned", _pinned)
	cfg.save(PREFS)


# --- Layout ------------------------------------------------------------------

func _build() -> void:
	_building = true
	var keep := _selected_names()
	# With the accent colour and text size chosen in the Settings app.
	theme = Look.theme_for(_theme_id)
	if _root:
		_root.queue_free()
	_place_paths.clear()

	_back = _tool("arrow_left" if _win else "chevron_left", "Back (Alt+Left)", _go_back)
	_forward = _tool("arrow_right" if _win else "chevron_right", "Forward (Alt+Right)", _go_forward)
	_up = _tool("arrow_up", "Up one level (Alt+Up)", _go_up)
	_crumb_host = UI.hbox([], 2)
	_crumb_host.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	# A long path scrolls inside its box instead of widening the window.
	_crumb_scroll = ScrollContainer.new()
	_crumb_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	_crumb_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_crumb_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_crumb_scroll.add_child(_crumb_host)
	_status = UI.label("", "CaptionLabel")
	_selection = UI.label("", "CaptionLabel")
	_space = UI.label("", "CaptionLabel")
	_title = UI.label("", "SectionLabel")
	_progress = ProgressBar.new()
	_progress.custom_minimum_size = Vector2(140, 0)
	_progress.show_percentage = false
	_progress.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_progress.visible = _job != null
	_cancel = UI.button("Cancel", "FlatButton")
	_cancel.visible = _job != null
	_cancel.pressed.connect(_cancel_job)
	_list = _make_list()
	_grid = _make_grid()
	_list.visible = _view == "details"
	_grid.visible = _view == "icons"
	_places = _make_places()
	_preview_host = UI.vbox([], 8)
	var preview_scroll := ScrollContainer.new()
	preview_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	preview_scroll.add_child(UI.expand(UI.margin(_preview_host, 14, 12, 14, 12)))
	preview_scroll.custom_minimum_size = Vector2(264, 0)
	_preview = UI.hbox([VSeparator.new(), preview_scroll], 0)
	_preview.visible = _show_preview

	_tab_bar = null
	_tab_strip = null
	var titles := []
	for t in _tabs:
		titles.append(FS.title(t.path))
	if _win:
		_tab_strip = TabStrip.new(theme)
		_tab_strip.set_tabs(titles, _tab)
		_tab_strip.tab_selected.connect(_switch_tab)
		_tab_strip.tab_close_pressed.connect(_close_tab)
		_tab_strip.new_tab_pressed.connect(_new_home_tab)
		_tab_strip.tab_moved.connect(_move_tab)
		_tab_strip.tab_menu_requested.connect(_on_tab_menu)
		_tab_strip.tab_torn.connect(_on_tab_torn)
		_tab_row = _tab_strip
	else:
		_tab_bar = TabBar.new()
		_tab_bar.tab_close_display_policy = TabBar.CLOSE_BUTTON_SHOW_ACTIVE_ONLY
		_tab_bar.clip_tabs = true
		_tab_bar.max_tab_width = 220
		_tab_bar.focus_mode = Control.FOCUS_NONE
		_tab_bar.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		for title in titles:
			_tab_bar.add_tab(title)
		_tab_bar.current_tab = _tab
		_tab_bar.tab_changed.connect(_switch_tab)
		_tab_bar.tab_close_pressed.connect(_close_tab)
		_tab_bar.drag_to_rearrange_enabled = true
		_tab_bar.active_tab_rearranged.connect(_on_bar_rearranged)
		_tab_bar.tab_rmb_clicked.connect(_on_bar_menu)
		_tab_row = UI.hbox([_tab_bar, _tool("plus", "New tab (Ctrl+T)", _new_home_tab)], 4)

	var search := UI.search_box(theme, "Search")
	search.custom_minimum_size = Vector2(220, 0)
	_search_field = search.get_child(0).get_child(1)
	_search_field.text = _filter
	_search_field.clear_button_enabled = true
	_search_field.text_changed.connect(_on_filter)

	var body: Control = _build_win(search) if _win else _build_mac(search)
	_root = UI.panel("WindowBackground", body)
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_root)
	move_child(_root, 0)
	_building = false
	_reload(keep)


func _views() -> Control:
	var stack := UI.hbox([UI.expand(_list, true, true), UI.expand(_grid, true, true)], 0)
	stack.size_flags_vertical = Control.SIZE_EXPAND_FILL
	return stack


func _build_win(search: Control) -> Control:
	var address := UI.hbox([_back, _forward, _up, _tool("reload", "Refresh (F5)", _refresh), UI.expand(UI.panel("SearchBox", _crumb_scroll)), search], 6)
	var bar := PanelContainer.new()
	bar.add_theme_stylebox_override("panel", UI.chrome_box(theme))
	bar.add_child(UI.margin(address, 10, 7, 10, 7))

	var commands := UI.hbox([
		_menu_button("New", "plus", "IconsAccent", [["Folder", M.NEW_FOLDER, "new_folder"], ["Text document", M.NEW_FILE, "file"]]),
		_vsep(),
		_tool("scissors", "Cut (Ctrl+X)", _cut), _tool("copy", "Copy (Ctrl+C)", _copy.bind(false)), _tool("paste", "Paste (Ctrl+V)", _paste.bind("")),
		_tool("pencil", "Rename (F2)", _start_rename), _tool("share", "Show in system file manager", _reveal), _tool("trash", "Delete (Del)", _ask_trash),
		_vsep(), _sort_button(), _view_button(), UI.spacer(), _options_button(),
	], 4)

	var status := UI.hbox([_status, _vsep(), _selection, _progress, _cancel, UI.spacer(), _space], 8)
	var content := UI.hbox([UI.margin(_places, 6, 6, 4, 6), VSeparator.new(), UI.expand(UI.margin(_views(), 8, 4, 8, 0)), _preview], 0)
	content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var layer := UI.panel("LayerPanel", UI.vbox([
		UI.margin(commands, 10, 5, 10, 5), HSeparator.new(), content, HSeparator.new(), UI.margin(status, 14, 4, 14, 6),
	], 0))
	# The tab strip is the title bar: tabs, then empty space that moves the
	# window, then the window buttons.
	var top: Control
	if _chrome:
		var drag := _chrome.new_drag_area()
		var buttons := _chrome.new_caption_buttons()
		top = UI.hbox([UI.margin(_tab_row, 8, 8, 0, 0), drag, buttons], 0)
		_chrome.track(top, drag, buttons)
		_chrome.bar_drag = 0.0
	else:
		top = UI.margin(UI.hbox([_tab_row, UI.spacer()], 0), 8, 8, 8, 0)
	return UI.vbox([top, bar, HSeparator.new(), UI.expand(layer, true, true)], 0)


func _build_mac(search: Control) -> Control:
	var sep := VSeparator.new()
	sep.custom_minimum_size = Vector2(1, 14)
	sep.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var nav := UI.panel("GlassPanel", UI.hbox([_back, sep, _forward], 0))
	var views := UI.panel("GlassPanel", UI.hbox([
		_tool("grid", "Icons", _set_view.bind("icons"), "Icons" if _view == "icons" else "IconsSecondary"),
		_tool("list", "List", _set_view.bind("details"), "Icons" if _view == "details" else "IconsSecondary"),
		_tool("sidebar", "Preview", _toggle_preview, "Icons" if _show_preview else "IconsSecondary"),
	], 0))
	var actions := UI.panel("GlassPanel", UI.hbox([
		_up, _tool("new_folder", "New folder", _new_folder),
		_tool("share", "Show in system file manager", _reveal), _sort_button(), _options_button(),
	], 0))
	# The empty stretch of the toolbar moves the window, as in Finder.
	var gap: Control = _chrome.new_drag_area() if _chrome else UI.spacer()
	var toolbar := UI.hbox([nav, _title, gap, views, actions, search], 10)
	var footer := UI.hbox([_crumb_scroll, _selection, _progress, _cancel, _status, _space], 12)
	# Tabs appear once there is more than one, as in Finder.
	_tab_row.visible = _tabs.size() > 1
	var toolbar_box := UI.margin(toolbar, 14, 11, 14, 8)
	var tabs := UI.hbox([_tab_row, UI.spacer()], 0)
	tabs.visible = _tab_row.visible
	var main := UI.vbox([
		toolbar_box,
		UI.margin(tabs, 12, 0, 12, 4),
		UI.expand(UI.hbox([UI.expand(UI.margin(_views(), 10, 0, 10, 0)), _preview], 0), true, true),
		HSeparator.new(),
		UI.margin(footer, 12, 3, 16, 5),
	], 0)
	var side_content: Control = _places
	if _chrome:
		_chrome.track(toolbar_box, gap)
		# The rest of the top, around the buttons and above the sidebar, too.
		_chrome.bar_drag = 52.0
		var lights := UI.hbox([_chrome.new_traffic_lights(), _chrome.new_drag_area()], 0)
		side_content = UI.vbox([UI.margin(lights, 10, 10, 0, 8), UI.expand(_places, true, true)], 0)
	var side := UI.panel("SidebarPanel", side_content)
	return UI.hbox([side, UI.expand(UI.panel("DetailPanel", main))], 0)


func _tool(glyph: String, tip: String, action: Callable, icons: String = "Icons") -> Button:
	var b := UI.button("", "FlatButton", UI.icon(theme, glyph, icons))
	b.tooltip_text = tip
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(action)
	return b


func _vsep() -> VSeparator:
	var s := VSeparator.new()
	s.custom_minimum_size = Vector2(9, 18)
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return s


## A flat menu button; items are [label, id, glyph].
func _menu_button(text: String, glyph: String, icons: String, items: Array) -> MenuButton:
	var b := MenuButton.new()
	b.theme_type_variation = "FlatMenuButton"
	b.icon = UI.icon(theme, glyph, icons)
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	var pm := b.get_popup()
	for i in items:
		pm.add_icon_item(UI.icon(theme, i[2], "IconsSecondary"), i[0], i[1])
	pm.id_pressed.connect(_on_menu)
	return b


func _sort_button() -> MenuButton:
	var b := _menu_button("Sort" if _win else "", "sort", "Icons", [])
	b.tooltip_text = "Sort by"
	var pm := b.get_popup()
	var names := ["Name", "Date modified", "Type" if _win else "Kind", "Size"]
	for i in names.size():
		pm.add_radio_check_item(names[i], M.SORT_BASE + i)
		pm.set_item_checked(i, i == _sort_column)
	pm.add_separator()
	pm.add_radio_check_item("Ascending", M.SORT_BASE + 10)
	pm.add_radio_check_item("Descending", M.SORT_BASE + 11)
	pm.set_item_checked(5, _sort_ascending)
	pm.set_item_checked(6, not _sort_ascending)
	return b


func _view_button() -> MenuButton:
	var b := _menu_button("View", "list" if _view == "details" else "grid", "Icons", [])
	var pm := b.get_popup()
	pm.add_radio_check_item("Details", M.VIEW_DETAILS)
	pm.set_item_checked(0, _view == "details")
	pm.add_radio_check_item("Icons", M.VIEW_ICONS)
	pm.set_item_checked(1, _view == "icons")
	pm.add_separator()
	pm.add_check_item("Preview pane", M.PREVIEW)
	pm.set_item_checked(3, _show_preview)
	pm.add_check_item("Hidden items", M.HIDDEN)
	pm.set_item_checked(4, _show_hidden)
	return b


## Theme, layout and less common options.
func _options_button() -> MenuButton:
	var b := _menu_button("", "ellipsis", "Icons", [])
	b.tooltip_text = "More options"
	var pm := b.get_popup()
	pm.add_item("New tab", M.NEW_TAB)
	pm.add_item("Select all", M.SELECT_ALL)
	pm.add_check_item("Show hidden items", M.HIDDEN)
	pm.set_item_checked(pm.item_count - 1, _show_hidden)
	pm.add_check_item("Search subfolders", M.RECURSIVE)
	pm.set_item_checked(pm.item_count - 1, _recursive)
	pm.add_separator("Theme")
	for i in THEMES.size():
		pm.add_radio_check_item(THEMES[i][1], M.THEME_BASE + i)
		pm.set_item_checked(pm.item_count - 1, THEMES[i][0] == _theme_id)
	pm.add_separator("Layout")
	pm.add_radio_check_item("macOS", M.LAYOUT_MAC)
	pm.set_item_checked(pm.item_count - 1, not _win)
	pm.add_radio_check_item("Windows", M.LAYOUT_WIN)
	pm.set_item_checked(pm.item_count - 1, _win)
	return b


func _make_list() -> Tree:
	var t := Tree.new()
	t.theme_type_variation = "FileTree"
	t.select_mode = Tree.SELECT_MULTI
	t.columns = 4
	t.hide_root = true
	t.column_titles_visible = true
	t.allow_rmb_select = true
	t.allow_reselect = true
	var titles := ["Name", "Date modified", "Type", "Size"] if _win else ["Name", "Date Modified", "Kind", "Size"]
	var widths := [0, 170, 190, 100]
	for i in 4:
		t.set_column_title(i, titles[i])
		t.set_column_title_alignment(i, HORIZONTAL_ALIGNMENT_LEFT)
		if i > 0:
			t.set_column_expand(i, false)
			t.set_column_custom_minimum_width(i, widths[i])
	t.item_activated.connect(_open_selected)
	t.multi_selected.connect(_on_tree_multi)
	t.column_title_clicked.connect(_on_title_clicked)
	t.item_mouse_selected.connect(_on_list_click)
	t.empty_clicked.connect(_on_empty_click)
	t.set_drag_forwarding(_drag_start, _can_drop.bind(t), _drop.bind(t))
	t.gui_input.connect(_on_middle_click.bind(t))
	return t


func _make_grid() -> ItemList:
	var g := ItemList.new()
	g.theme_type_variation = "PlainList"
	g.select_mode = ItemList.SELECT_MULTI
	g.icon_mode = ItemList.ICON_MODE_TOP
	g.max_columns = 0
	g.same_column_width = true
	g.fixed_column_width = 108
	g.fixed_icon_size = Vector2i(64, 64)
	g.max_text_lines = 2
	g.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	g.allow_rmb_select = true
	g.allow_reselect = true
	g.item_activated.connect(_on_grid_activated)
	g.multi_selected.connect(_on_grid_multi)
	g.item_clicked.connect(_on_grid_click)
	g.empty_clicked.connect(_on_grid_empty)
	g.set_drag_forwarding(_drag_start, _can_drop.bind(g), _drop.bind(g))
	g.gui_input.connect(_on_middle_click.bind(g))
	return g


func _on_grid_activated(_index: int) -> void:
	_open_selected()


func _on_grid_multi(_index: int, _selected_now: bool) -> void:
	_selection_changed.call_deferred()


func _on_grid_click(_index: int, pos: Vector2, button: int) -> void:
	if button == MOUSE_BUTTON_RIGHT:
		_popup_context(_grid.get_screen_position() + pos, true)


func _on_grid_empty(pos: Vector2, button: int) -> void:
	_grid.deselect_all()
	_selection_changed()
	if button == MOUSE_BUTTON_RIGHT:
		_popup_context.call_deferred(_grid.get_screen_position() + pos, false)


func _make_places() -> Tree:
	var entries := []
	var pinned_names := []
	if not _win:
		entries.append("Favorites")
	for p in FS.places():
		entries.append([p[0], p[1], Color(p[2])])
		_place_paths[p[0]] = p[3]
	for p in _pinned:
		var path: String = p
		var name := FS.title(path)
		if DirAccess.dir_exists_absolute(path) and not _place_paths.has(name):
			entries.append([name, "folder", FOLDER_TINT])
			_place_paths[name] = path
			pinned_names.append(name)
	entries.append("" if _win else "Locations")
	if _win:
		entries.append(["This PC", "display", Color("1aa0e8")])
		_place_paths["This PC"] = FS.COMPUTER
	for d in FS.drives():
		entries.append([d[0], d[1], Color(d[2])])
		_place_paths[d[0]] = d[3]
	var t := UI.sidebar_tree(theme, entries, "")
	t.custom_minimum_size = Vector2(212, 0)
	t.allow_rmb_select = true
	# Room for the arrow that opens a place's folders.
	t.add_theme_constant_override("item_margin", 14)
	_places = t
	var it := t.get_root().get_first_child()
	while it:
		var name := it.get_text(0)
		if _place_paths.has(name):
			var path: String = _place_paths[name]
			it.set_meta("path", path)
			if name in pinned_names:
				it.add_button(0, UI.icon(theme, "pin", "IconsSecondary"), 0, true, "Pinned")
			if path != FS.COMPUTER:
				_add_stub(it)
		it = it.get_next()
	t.item_collapsed.connect(_on_place_toggled)
	t.item_selected.connect(_tint_places)
	t.item_mouse_selected.connect(_on_place_clicked)
	t.set_drag_forwarding(Callable(), _can_drop.bind(t), _drop.bind(t))
	t.gui_input.connect(_on_middle_click.bind(t))
	return t


## The folder a sidebar row stands for, or "" for a heading. This PC is
## COMPUTER, which is also "", so check `_is_place` to tell them apart.
func _place_path(it: TreeItem) -> String:
	return it.get_meta("path", "") if it else ""


func _is_place(it: TreeItem) -> bool:
	return it != null and it.has_meta("path")


## Gives a row an arrow. Its folders are read when it is first opened, or now
## if it was left open.
func _add_stub(it: TreeItem) -> void:
	_places.create_item(it)
	it.set_meta("loaded", false)
	if _expanded.has(_place_path(it)):
		_fill_place(it)
	else:
		it.collapsed = true


func _fill_place(it: TreeItem) -> void:
	for c in it.get_children():
		c.free()
	it.set_meta("loaded", true)
	var path := _place_path(it)
	for name in FS.subfolders(path, _show_hidden):
		var c := _places.create_item(it)
		c.set_text(0, name)
		c.set_icon(0, UI.glyph("folder", FOLDER_TINT))
		c.set_meta("path", path.path_join(name))
		if FS.has_subfolders(path.path_join(name), _show_hidden):
			_add_stub(c)


func _on_place_toggled(it: TreeItem) -> void:
	if not _is_place(it):
		return
	if it.collapsed:
		_expanded.erase(_place_path(it))
		return
	_expanded[_place_path(it)] = true
	if not it.get_meta("loaded", true):
		_fill_place(it)
		_mark_place()


## Every sidebar row that stands for a folder, top to bottom.
func _place_rows(under: TreeItem = null, out: Array = []) -> Array:
	var it := (under if under else _places.get_root()).get_first_child()
	while it:
		if _is_place(it):
			out.append(it)
			_place_rows(it, out)
		it = it.get_next()
	return out


## Re-reads the open sidebar folders whose contents have changed.
func _sync_places() -> void:
	for it in _place_rows():
		# A row may have gone with its parent earlier in this pass.
		if not is_instance_valid(it) or it.collapsed or not it.get_meta("loaded", false):
			continue
		var names := PackedStringArray()
		for c in it.get_children():
			names.append(c.get_text(0))
		if names != FS.subfolders(_place_path(it), _show_hidden):
			_fill_place(it)


## Folder icons under a place turn white on a filled selection.
func _tint_places() -> void:
	var filled := not theme.get_color("font_selected_color", "Tree").is_equal_approx(theme.get_color("font_color", "Tree"))
	for it in _place_rows():
		if it.get_parent() != _places.get_root():
			it.set_icon(0, UI.icon(theme, "folder", "IconsOnAccent") if filled and it.is_selected(0) else UI.glyph("folder", FOLDER_TINT))


# --- Tabs --------------------------------------------------------------------

## Makes the tab strip as wide as its tabs, up to the window, so that the
## new-tab button sits beside the last tab and tabs only scroll when they must.
func _fit_tabs() -> void:
	_tab_bar.clip_tabs = false
	_tab_bar.custom_minimum_size.x = 0
	var wanted := _tab_bar.get_combined_minimum_size().x
	_tab_bar.clip_tabs = true
	_tab_bar.custom_minimum_size.x = minf(wanted, maxf(200.0, size.x - 80.0))


func _store_tab() -> void:
	if _tab < _tabs.size() and _list != null:
		_tabs[_tab] = {
			"path": _path, "history": _history.duplicate(), "index": _hist_index,
			"filter": _filter, "selected": _selected_names(), "scroll": _scroll_value(),
		}


func _load_tab(i: int) -> void:
	_tab = i
	var t: Dictionary = _tabs[i]
	_path = t.path
	_history = t.history.duplicate()
	_hist_index = t.index
	_filter = t.get("filter", "")


## Shows the current tab as it was left: folder, search, selection and scroll.
func _show_tab() -> void:
	var t: Dictionary = _tabs[_tab]
	if _tab_strip:
		_tab_strip.set_current(_tab)
	_search_field.text = _filter
	_thumbs.clear_queue()
	_notice = ""
	_reload(t.get("selected", []))
	_restore_scroll(t.get("scroll", 0.0))


func _scroll_bar() -> VScrollBar:
	var view: Control = _list if _view == "details" else _grid
	for c in view.get_children(true):
		if c is VScrollBar:
			return c
	return null


func _scroll_value() -> float:
	var bar := _scroll_bar()
	return bar.value if bar else 0.0


func _restore_scroll(value: float) -> void:
	if value <= 0.0:
		return
	# The list knows its full height only after it has been laid out.
	await get_tree().process_frame
	await get_tree().process_frame
	var bar := _scroll_bar()
	if bar:
		bar.value = value


## Brings the tab strip in line with `_tabs`.
func _tabs_changed() -> void:
	if _tab_strip:
		var titles := []
		for t in _tabs:
			titles.append(FS.title(t.path))
		_tab_strip.set_tabs(titles, _tab)
	else:
		# The macOS strip appears and disappears with the tab count.
		_build()


## Opens a tab on `path`. A background tab opens without leaving this one, as
## "Open in new tab" and a middle-click do.
func _new_tab(path: String, background: bool = false) -> void:
	_store_tab()
	_tabs.append({"path": path, "history": [path], "index": 0})
	if not background:
		_load_tab(_tabs.size() - 1)
	_tabs_changed()
	if not background or _tab_bar:
		_show_tab()


## Ctrl+T and the + button: a new tab starts at Home.
func _new_home_tab() -> void:
	_new_tab(FS.home())


func _duplicate_tab(i: int) -> void:
	if i < 0 or i >= _tabs.size():
		return
	_store_tab()
	_tabs.insert(i + 1, _tabs[i].duplicate(true))
	_load_tab(i + 1)
	_tabs_changed()
	_show_tab()


func _switch_tab(i: int) -> void:
	if _building or i == _tab or i < 0 or i >= _tabs.size():
		return
	_store_tab()
	_load_tab(i)
	_show_tab()


## Switches through whichever tab strip is showing.
func _select_tab(i: int) -> void:
	if _tab_bar:
		_tab_bar.current_tab = i
	else:
		_switch_tab(i)


## Closing the current tab moves to the one on its right, as browsers do.
func _close_tab(i: int) -> void:
	if i < 0 or i >= _tabs.size():
		return
	if _tabs.size() <= 1:
		_close_window()
		return
	_store_tab()
	var was_current := i == _tab
	_tabs.remove_at(i)
	_load_tab(clampi(_tab - 1 if i < _tab else _tab, 0, _tabs.size() - 1))
	_tabs_changed()
	if was_current or _tab_bar:
		_show_tab()


# --- Windows -----------------------------------------------------------------

## Closes this window. The app ends with its last window.
func _close_window() -> void:
	if _closed:
		return
	var window := get_window()
	var others := get_tree().get_nodes_in_group(GROUP).filter(func(e: Node) -> bool: return e != self)
	if others.is_empty() and not _hosted:
		_closed = true
		remove_from_group(GROUP)
		get_tree().quit()
	elif window == get_tree().root:
		_become(others[0])
	else:
		_closed = true
		remove_from_group(GROUP)
		window.queue_free()


## The app lives in its first window, which can't be closed or hidden while
## others are open. So when it is closed, it takes the place of another
## window instead (its tabs, where it is and how big) and that one closes.
func _become(other: Node) -> void:
	var theirs: Window = other.get_window()
	var id := theirs.get_window_id()
	var rect := Rect2i(DisplayServer.window_get_position(id), DisplayServer.window_get_size(id))
	var maximized: bool = other._is_maximized()
	other._store_tab()
	_tabs = other._tabs.duplicate(true)
	_view = other._view
	_sort_column = other._sort_column
	_sort_ascending = other._sort_ascending
	_show_preview = other._show_preview
	_expanded = other._expanded.duplicate()
	_load_tab(other._tab)
	other._closed = true
	other.remove_from_group(GROUP)
	theirs.queue_free()
	if _is_maximized() != maximized:
		if _chrome:
			_chrome.toggle_maximized()
		else:
			get_window().mode = Window.MODE_MAXIMIZED if maximized else Window.MODE_WINDOWED
	if not maximized:
		if _chrome:
			_chrome.place(rect)
		else:
			get_window().position = rect.position
			get_window().size = rect.size
	_build()
	_show_tab()
	get_window().grab_focus()


## Opens another explorer window showing `state`, a tab as `_tabs` holds it.
func _open_window(state: Dictionary, at: Vector2i) -> Node:
	var here := get_window()
	var window := Window.new()
	# A real window of its own; this can only be set while it is hidden.
	window.visible = false
	window.force_native = true
	window.gui_embed_subwindows = true
	window.title = FS.title(state.path)
	var wanted := here.size if not _is_maximized() else Vector2i(1100, 720)
	window.size = wanted
	window.position = at
	# Without a title bar from the start, so that it comes up at this size.
	window.borderless = _chrome != null
	var explorer: Node = load("res://explorer/explorer.tscn").instantiate()
	explorer._start_tabs = [state.duplicate(true)]
	explorer._use_prefs = _use_prefs
	explorer._hosted = _hosted
	explorer._use_system_clipboard = _use_system_clipboard
	explorer._own_frame = _chrome != null
	explorer._expanded = _expanded.duplicate()
	explorer._copy_settings(self)
	explorer._view = _view
	explorer._show_preview = _show_preview
	get_tree().root.add_child(window)
	window.show()
	# Added once the window exists, so that the frame can take hold of it.
	window.add_child(explorer)
	return explorer


## Opens an explorer window from another app in this project, in a theme and
## layout of its choosing. `host` is any node in the tree.
static func open_hosted(host: Node, theme_id: String, windows_layout: bool, at: Vector2i, size_: Vector2i) -> Node:
	var framed: bool = Chrome.wanted()
	var window := Window.new()
	# A real window of its own; this can only be set while it is hidden.
	window.visible = false
	window.force_native = true
	window.gui_embed_subwindows = true
	window.title = FS.title(FS.home())
	window.size = size_
	window.position = at
	window.borderless = framed
	var explorer: Node = load("res://explorer/explorer.tscn").instantiate()
	explorer._start_tabs = [{"path": FS.home(), "history": [FS.home()], "index": 0}]
	explorer._hosted = true
	explorer._use_prefs = false
	explorer._own_frame = framed
	explorer._theme_id = theme_id
	explorer._win = windows_layout
	host.get_tree().root.add_child(window)
	window.show()
	# Added once the window exists, so that the frame can take hold of it.
	window.add_child(explorer)
	return explorer


## The look the apps share was changed in the Settings app: follow it.
func _look_changed() -> void:
	_theme_id = Look.theme_id()
	_win = Look.win
	_save_prefs()
	_build()


## One of the options the Settings app offers was changed there.
func option_changed(key: String, value: Variant) -> void:
	match key:
		"mode":
			_view = value
		"hidden":
			_show_hidden = value
		"preview":
			_show_preview = value
		"search_subfolders":
			_recursive = value
		"editor":
			_open_text_here = value
	_build()
	_refresh()


## Shows every open window in another theme and layout.
static func restyle(host: Node, theme_id: String, windows_layout: bool) -> void:
	for explorer in host.get_tree().get_nodes_in_group(GROUP):
		if explorer._theme_id != theme_id or explorer._win != windows_layout:
			explorer._theme_id = theme_id
			explorer._win = windows_layout
			explorer._build.call_deferred()


## Puts this window's corner at a point on the screen.
func _move_window(at: Vector2i) -> void:
	if _chrome:
		_chrome.move_to(at)
	else:
		get_window().position = at


func _is_maximized() -> bool:
	return _chrome.is_maximized() if _chrome else get_window().mode == Window.MODE_MAXIMIZED


## Takes on the settings that every window shares.
func _copy_settings(from: Node) -> void:
	_theme_id = from._theme_id
	_win = from._win
	_show_hidden = from._show_hidden
	_recursive = from._recursive
	_pinned = from._pinned.duplicate()
	_sort_column = from._sort_column
	_sort_ascending = from._sort_ascending


## Removes a tab and hands back its state, leaving the window open. There
## must be another tab to show.
func _take_tab(i: int) -> Dictionary:
	_store_tab()
	var state: Dictionary = _tabs[i]
	var was_current := i == _tab
	_tabs.remove_at(i)
	_load_tab(clampi(_tab - 1 if i < _tab else _tab, 0, _tabs.size() - 1))
	_tabs_changed()
	if was_current or _tab_bar:
		_show_tab()
	return state


## Puts a tab from another window at `i` and shows it.
func _adopt_tab(state: Dictionary, i: int) -> void:
	_store_tab()
	i = clampi(i, 0, _tabs.size())
	_tabs.insert(i, state.duplicate(true))
	_load_tab(i)
	_tabs_changed()
	_show_tab()


func _move_tab_to_window(i: int) -> Node:
	if _tabs.size() < 2 or i < 0 or i >= _tabs.size():
		return null
	return _open_window(_take_tab(i), get_window().position + Vector2i(48, 48))


func _scale() -> float:
	return get_window().content_scale_factor


## A tab was dragged out of the strip: it becomes a window under the cursor.
func _on_tab_torn(index: int, grab: float) -> void:
	if index < 0 or index >= _tabs.size():
		return
	var torn := _tear_out(index, grab, DisplayServer.mouse_get_position())
	TabDrag.begin(torn[0], torn[1])


## Gives tab `index` a window of its own with the cursor (`mouse`, on the
## screen) holding its tab. Returns that window's explorer and the distance
## from its corner to the cursor. A window with one tab is itself that window.
func _tear_out(index: int, grab: float, mouse: Vector2i) -> Array:
	# In its new window the tab is the first, where this strip begins.
	var offset := Vector2i((_tab_strip.global_position + Vector2(grab, TabStrip.HEIGHT / 2.0)) * _scale())
	if _tabs.size() < 2:
		if _is_maximized():
			if _chrome:
				_chrome.toggle_maximized()
			else:
				get_window().mode = Window.MODE_WINDOWED
		else:
			offset = mouse - get_window().position
		return [self, offset]
	return [_open_window(_take_tab(index), mouse - offset), offset]


## The strip of this window that takes in a dragged tab, on the screen.
func _dock_rect() -> Rect2i:
	var window := get_window()
	var bottom := int((_tab_strip.global_position.y + TabStrip.HEIGHT) * _scale())
	return Rect2i(window.position, Vector2i(window.size.x - int(150 * _scale()), bottom))


func _can_dock(mouse: Vector2i) -> bool:
	var window := get_window()
	return not _closed and _tab_strip != null and window.visible and window.mode != Window.MODE_MINIMIZED and _dock_rect().has_point(mouse)


## Hands this window's tab to another window and closes this one.
func _give_tab() -> Dictionary:
	_store_tab()
	var state: Dictionary = _tabs[_tab]
	_close_window()
	return state


## Takes in a tab dragged over the strip, where the cursor is. Returns where
## on the tab the cursor holds it.
func _dock_tab(state: Dictionary, mouse: Vector2i) -> float:
	var x := float(mouse.x - get_window().position.x) / _scale() - _tab_strip.global_position.x
	_adopt_tab(state, int(x / _tab_strip.tab_width()))
	get_window().grab_focus()
	return _tab_strip.tab_width() / 2.0


## Moves the docked tab along the strip. False once the cursor has left it.
func _drag_docked(mouse: Vector2i, grab: float) -> bool:
	if _tab_strip == null:
		return true
	var local := Vector2(mouse - get_window().position) / _scale()
	if absf(local.y - (_tab_strip.global_position.y + TabStrip.HEIGHT / 2.0)) > TabStrip.TEAR:
		_tab_strip.end_drag()
		return false
	_tab_strip.drag_current(local.x, grab)
	return true


func _end_docked_drag() -> void:
	if _tab_strip:
		_tab_strip.end_drag()


## Closes every tab outside first..last.
func _keep_tabs(first: int, last: int) -> void:
	_store_tab()
	var current := clampi(_tab, first, last) - first
	_tabs = _tabs.slice(first, last + 1)
	_load_tab(current)
	_tabs_changed()
	_show_tab()


## A tab was dragged to a new place in the strip.
func _move_tab(from: int, to: int) -> void:
	if from == to or from < 0 or to < 0 or from >= _tabs.size() or to >= _tabs.size():
		return
	_store_tab()
	var moved: Dictionary = _tabs.pop_at(from)
	_tabs.insert(to, moved)
	if _tab == from:
		_tab = to
	elif from < _tab and _tab <= to:
		_tab -= 1
	elif to <= _tab and _tab < from:
		_tab += 1
	if _tab_strip:
		_tab_strip.set_current(_tab)


func _on_bar_rearranged(to: int) -> void:
	_move_tab(_tab, to)


func _on_tab_menu(index: int, at: Vector2) -> void:
	_context_tab = index
	_context.clear()
	_context.add_item("Close tab", M.TAB_CLOSE)
	_context.add_item("Close other tabs", M.TAB_CLOSE_OTHERS)
	_context.set_item_disabled(1, _tabs.size() < 2)
	_context.add_item("Close tabs to the right", M.TAB_CLOSE_RIGHT)
	_context.set_item_disabled(2, index >= _tabs.size() - 1)
	_context.add_separator()
	_context.add_item("Duplicate tab", M.TAB_DUPLICATE)
	_context.add_item("Move to new window", M.TAB_TO_WINDOW)
	_context.set_item_disabled(_context.item_count - 1, _tabs.size() < 2)
	_context.popup(Rect2i(Vector2i(get_screen_position() + at - global_position), Vector2i.ZERO))


func _on_bar_menu(index: int) -> void:
	_on_tab_menu(index, _tab_bar.global_position + _tab_bar.get_local_mouse_position())


## A middle-click on a folder opens it in a background tab.
func _on_middle_click(event: InputEvent, view: Control) -> void:
	var mb := event as InputEventMouseButton
	if mb == null or not mb.pressed or mb.button_index != MOUSE_BUTTON_MIDDLE:
		return
	if view == _places:
		var place := _places.get_item_at_position(mb.position)
		if _is_place(place):
			_new_tab(_place_path(place), true)
	elif view == _list:
		var it := _list.get_item_at_position(mb.position)
		if it and it.get_metadata(0).dir:
			_new_tab(it.get_metadata(0).path, true)
	else:
		var i := _grid.get_item_at_position(mb.position, true)
		if i >= 0 and _grid.get_item_metadata(i).dir:
			_new_tab(_grid.get_item_metadata(i).path, true)
	view.accept_event()


# --- Navigation --------------------------------------------------------------

func _go(path: String, record: bool = true) -> void:
	if not FS.is_virtual(path) and not DirAccess.dir_exists_absolute(path):
		_error = "Can't find \"%s\"." % path
		_update_status()
		return
	_path = path
	if record:
		_history.resize(_hist_index + 1)
		_history.append(path)
		_hist_index = _history.size() - 1
	_filter = ""
	_notice = ""
	if _search_field.text != "":
		_search_field.text = ""
	_thumbs.clear_queue()
	_reload()


func _go_back() -> void:
	if _hist_index > 0:
		_hist_index -= 1
		_go(_history[_hist_index], false)


func _go_forward() -> void:
	if _hist_index < _history.size() - 1:
		_hist_index += 1
		_go(_history[_hist_index], false)


func _go_up() -> void:
	if FS.has_parent(_path):
		var from := _path.get_file()
		_go(FS.parent(_path))
		_select_names([from])


func _refresh() -> void:
	_reload(_selected_names())


## Re-reads the current folder; `select` names the entries to highlight.
func _reload(select: Array = []) -> void:
	_error = ""
	var found: Variant = FS.list(_path, _show_hidden)
	if found == null:
		_entries = []
		_error = "Can't reach \"%s\"." % FS.title(_path) if FS.is_server(_path) else "This folder can't be opened."
	else:
		_entries = found
	_signature = _signature_of(_entries)
	FS.sort(_entries, _sort_column, _sort_ascending, _win)
	_shown = []
	for e in _entries:
		var n: String = e.name
		if _filter == "" or n.containsn(_filter):
			_shown.append(e)
	_fill(select)
	_search_id += 1
	_searching = false
	if _filter != "" and _recursive and not FS.is_virtual(_path):
		_start_search()

	_back.disabled = _hist_index <= 0
	_forward.disabled = _hist_index >= _history.size() - 1
	_up.disabled = not FS.has_parent(_path)
	_title.text = FS.title(_path)
	get_window().title = FS.title(_path)
	if _tab_strip:
		_tab_strip.set_title(_tab, FS.title(_path))
	elif _tab < _tab_bar.tab_count:
		_tab_bar.set_tab_title(_tab, FS.title(_path))
		_fit_tabs()
	_space.text = FS.free_space(_path)
	_sync_places()
	_show_crumbs()
	_mark_place()
	_selection_changed()


## Puts `_shown` into the visible view.
func _fill(select: Array = []) -> void:
	_row_events.clear()
	_list.clear()
	_grid.clear()
	var root := _list.create_item()
	var dim := theme.get_color("font_color", "SecondaryLabel")
	var first: TreeItem = null
	for e in _shown:
		var label: String = e.get("rel", e.name)
		var picked: bool = e.name in select
		var faded: bool = e.hidden or (_clip_cut and e.path in _clip)
		if _view == "details":
			var it := _list.create_item(root)
			it.set_metadata(0, e)
			it.set_text(0, label)
			it.set_icon(0, _icon_for(e))
			it.set_text(1, FS.date_text(e.mtime, _win))
			it.set_text(2, FS.kind(e, _win))
			it.set_text(3, FS.size_text(e, _win))
			it.set_text_alignment(3, HORIZONTAL_ALIGNMENT_RIGHT)
			for c in [1, 2, 3]:
				it.set_custom_color(c, dim)
			if faded:
				it.set_custom_color(0, dim)
			if picked:
				_select_row(it, true)
				if first == null:
					first = it
		else:
			var i := _grid.add_item(e.name, _big_icon_for(e))
			_grid.set_item_metadata(i, e)
			_grid.set_item_tooltip(i, label)
			if faded:
				_grid.set_item_custom_fg_color(i, dim)
			if picked:
				_grid.select(i, false)
	if first:
		_scroll_to_selection.call_deferred()
	for i in 4:
		var mark := ""
		if i == _sort_column:
			mark = "  ↑" if _sort_ascending else "  ↓"
		var base: String = _list.get_column_title(i).trim_suffix("  ↑").trim_suffix("  ↓")
		_list.set_column_title(i, base + mark)


## Deferred, so it looks the row up again: the list may have been refilled.
func _scroll_to_selection() -> void:
	var it: TreeItem = _list.get_root().get_first_child() if _list.get_root() else null
	while it:
		if it.is_selected(0):
			_list.scroll_to_item(it)
			return
		it = it.get_next()


func _icon_for(e: Dictionary) -> Texture2D:
	if e.get("drive", false):
		return UI.glyph("display", Color("8a8a8a"))
	if e.dir:
		return UI.glyph("folder", Color("e8a33d") if _win else theme.get_color("font_color", "LinkButton"), 16, _win)
	return UI.icon(theme, e.glyph, "IconsSecondary")


func _big_icon_for(e: Dictionary) -> Texture2D:
	if e.get("drive", false):
		return UI.glyph("display", Color("8a8a8a"), 48)
	if e.dir:
		return UI.glyph("folder", Color("e8a33d") if _win else theme.get_color("font_color", "LinkButton"), 48, true)
	if Thumbs.can_load(e):
		var tex := _thumbs.request(e)
		if tex:
			return tex
	return UI.glyph(e.glyph, theme.get_color("font_color", "SecondaryLabel"), 48)


func _on_thumb(path: String, tex: Texture2D) -> void:
	for i in _grid.item_count:
		var e: Dictionary = _grid.get_item_metadata(i)
		if e.path == path:
			_grid.set_item_icon(i, tex)
	var sel := _selected_entries()
	if _show_preview and sel.size() == 1 and sel[0].path == path:
		_update_preview()


func _signature_of(entries: Array) -> int:
	var names := PackedStringArray()
	for e in entries:
		names.append("%s|%d|%d" % [e.name, e.mtime, e.size])
	return hash(names)


## Picks up changes made by other programs.
func _check_for_changes() -> void:
	if _building or FS.is_virtual(_path) or _job != null or _rename_popup.visible or _context.visible or _entries.size() > 3000:
		return
	var found: Variant = FS.list(_path, _show_hidden)
	if found != null and _signature_of(found) != _signature:
		_reload(_selected_names())


func _show_crumbs() -> void:
	_editing_path = false
	for c in _crumb_host.get_children():
		_crumb_host.remove_child(c)
		c.queue_free()
	var parts := FS.crumbs(_path)
	for i in parts.size():
		if i > 0:
			_crumb_host.add_child(UI.icon_rect(UI.icon(theme, "chevron_right", "IconsSecondary")))
		var b := UI.button(parts[i][0], "FlatButton")
		b.focus_mode = Control.FOCUS_NONE
		if not _win:
			b.add_theme_font_size_override("font_size", theme.get_font_size("font_size", "CaptionLabel"))
		b.pressed.connect(_go.bind(parts[i][1], true))
		_crumb_host.add_child(b)
		if _win:
			_slim(b)
	# Clicking the empty part of the address box lets you type a path.
	var blank := Control.new()
	blank.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	blank.mouse_default_cursor_shape = Control.CURSOR_IBEAM
	blank.gui_input.connect(_on_blank_input)
	_crumb_host.add_child(blank)
	_show_path_end.call_deferred()


## Takes a button's vertical padding down to a sliver. The crumbs sit inside
## the address box, which has padding of its own; with a full button's padding
## on top of that, the box grew far taller than the theme's text fields.
func _slim(button: Button) -> void:
	if not button.is_inside_tree():
		button.tree_entered.connect(_slim.bind(button), CONNECT_ONE_SHOT)
		return
	for state in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		var box := button.get_theme_stylebox(state).duplicate() as StyleBox
		box.content_margin_top = 2
		box.content_margin_bottom = 2
		button.add_theme_stylebox_override(state, box)


## Keeps the current folder, the end of the path, in view.
func _show_path_end() -> void:
	await get_tree().process_frame
	if is_instance_valid(_crumb_scroll):
		_crumb_scroll.scroll_horizontal = int(_crumb_scroll.get_h_scroll_bar().max_value)


func _on_blank_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_edit_path()


func _edit_path() -> void:
	# The text field is shorter than the crumbs; it is held at their height
	# so that the bar doesn't shift when you start typing.
	var height := _crumb_host.size.y
	for c in _crumb_host.get_children():
		_crumb_host.remove_child(c)
		c.queue_free()
	_editing_path = true
	var edit := LineEdit.new()
	edit.theme_type_variation = "BareLineEdit"
	edit.text = _path.replace("/", "\\") if FS.is_windows() else _path
	edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	edit.custom_minimum_size.y = height
	edit.text_submitted.connect(_path_typed)
	edit.focus_exited.connect(_path_edit_left)
	_crumb_host.add_child(edit)
	edit.grab_focus.call_deferred()
	edit.select_all.call_deferred()


## Clicking away from the typed path brings the breadcrumb back.
func _path_edit_left() -> void:
	if _editing_path:
		_show_crumbs.call_deferred()


func _path_typed(text: String) -> void:
	_go(FS.clean(text.strip_edges().trim_prefix("\"").trim_suffix("\"")))


func _mark_place() -> void:
	var marked := false
	for it in _place_rows():
		if not marked and _place_path(it) == _path:
			it.select(0)
			marked = true
		elif it.is_selected(0):
			it.deselect(0)
	_places.item_selected.emit()


# --- Selection ---------------------------------------------------------------

func _select_row(it: TreeItem, on: bool) -> void:
	_mirroring = true
	for c in 4:
		if on:
			it.select(c)
		else:
			it.deselect(c)
	_mirroring = false


## Tree selects single cells in multi mode; keep whole rows in step. The
## change is applied after Tree has finished its own pass over the cells,
## because it would otherwise undo it.
func _on_tree_multi(item: TreeItem, _column: int, selected: bool) -> void:
	if _mirroring:
		return
	if selected or not _row_events.has(item):
		_row_events[item] = selected
	if not _rows_pending:
		_rows_pending = true
		_apply_rows.call_deferred()


func _apply_rows() -> void:
	_rows_pending = false
	if _row_events.is_empty():
		return
	for item in _row_events:
		if is_instance_valid(item):
			_select_row(item, _row_events[item])
	_row_events.clear()
	_selection_changed()


func _selected_entries() -> Array:
	var out := []
	if _list == null:
		return out
	if _view == "details":
		var it: TreeItem = _list.get_root().get_first_child() if _list.get_root() else null
		while it:
			if it.is_selected(0):
				out.append(it.get_metadata(0))
			it = it.get_next()
	else:
		for i in _grid.get_selected_items():
			out.append(_grid.get_item_metadata(i))
	return out


func _selected_names() -> Array:
	var out := []
	for e in _selected_entries():
		out.append(e.name)
	return out


## The single selected entry, or an empty dictionary.
func _selected() -> Dictionary:
	var sel := _selected_entries()
	if sel.size() == 1:
		return sel[0]
	return {}


func _select_names(names: Array) -> void:
	_fill(names)
	_selection_changed()


func _select_all() -> void:
	var names := []
	for e in _shown:
		names.append(e.name)
	_select_names(names)


func _selection_changed() -> void:
	_update_status()
	if _show_preview:
		_update_preview()


func _update_status() -> void:
	var shown := _shown.size()
	var text := "%d item%s" % [shown, "" if shown == 1 else "s"]
	if _searching:
		text = "Searching…"
	elif _filter != "" and _recursive:
		text = "%d result%s" % [shown, "" if shown == 1 else "s"]
		if shown >= SEARCH_LIMIT:
			text += " (first %d)" % SEARCH_LIMIT
	if _error != "":
		text = _error
	elif _notice != "":
		text = _notice
	_status.text = text
	var sel := _selected_entries()
	if sel.is_empty():
		_selection.text = ""
		return
	var total := 0
	var files := 0
	for e in sel:
		if not e.dir:
			total += e.size
			files += 1
	_selection.text = "%d item%s selected" % [sel.size(), "" if sel.size() == 1 else "s"]
	if files > 0:
		_selection.text += "  " + FS.bytes(total, _win)


# --- Preview pane ------------------------------------------------------------

func _toggle_preview() -> void:
	_show_preview = not _show_preview
	_save_prefs()
	_build()


func _update_preview() -> void:
	for c in _preview_host.get_children():
		c.queue_free()
	var sel := _selected_entries()
	if sel.is_empty():
		_preview_host.add_child(_wrapped(FS.title(_path), "SectionLabel"))
		_preview_host.add_child(_wrapped("%d item%s" % [_shown.size(), "" if _shown.size() == 1 else "s"], "SecondaryLabel"))
		_preview_host.add_child(_wrapped("Select a file to preview it.", "CaptionLabel"))
		return
	if sel.size() > 1:
		_preview_host.add_child(_wrapped("%d items selected" % sel.size(), "SectionLabel"))
		var folders := 0
		var total := 0
		for e in sel:
			if e.dir:
				folders += 1
			else:
				total += e.size
		var files: int = sel.size() - folders
		var parts := PackedStringArray()
		if folders > 0:
			parts.append("%d folder%s" % [folders, "" if folders == 1 else "s"])
		if files > 0:
			parts.append("%d file%s, %s" % [files, "" if files == 1 else "s", FS.bytes(total, _win)])
		_preview_host.add_child(_wrapped(", ".join(parts), "SecondaryLabel"))
		return
	var e: Dictionary = sel[0]
	var picture := TextureRect.new()
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	picture.custom_minimum_size = Vector2(0, 150)
	picture.texture = _big_icon_for(e)
	var is_image: bool = picture.texture is ImageTexture
	if not is_image:
		picture.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
		picture.custom_minimum_size = Vector2(0, 80)
	_preview_host.add_child(picture)
	var name: String = e.name
	_preview_host.add_child(_wrapped(name, "SectionLabel"))
	var facts := [["Type" if _win else "Kind", FS.kind(e, _win)]]
	if e.dir:
		var inside: Variant = FS.list(e.path, _show_hidden)
		if inside != null:
			var n: int = inside.size()
			facts.append(["Contains", "%d item%s" % [n, "" if n == 1 else "s"]])
	else:
		facts.append(["Size", FS.bytes(e.size, _win)])
	if e.mtime > 0:
		facts.append(["Modified", FS.date_text(e.mtime, _win)])
	if is_image and e.size < 20 * 1024 * 1024:
		var img := Image.new()
		if img.load(e.path) == OK:
			facts.append(["Dimensions", "%d × %d" % [img.get_width(), img.get_height()]])
	var where: String = e.path
	where = where.get_base_dir()
	facts.append(["Location", where.replace("/", "\\") if FS.is_windows() else where])
	for f in facts:
		_preview_host.add_child(UI.vbox([UI.label(f[0], "CaptionLabel"), _wrapped(f[1])], 0))
	if FS.is_text(e) and e.size > 0:
		var code := CodeEdit.new()
		code.editable = false
		code.custom_minimum_size = Vector2(0, 220)
		code.text = FS.read_head(e.path)
		code.context_menu_enabled = false
		code.add_theme_color_override("font_readonly_color", theme.get_color("font_color", "Label"))
		code.add_theme_font_size_override("font_size", theme.get_font_size("font_size", "CaptionLabel"))
		_preview_host.add_child(code)


func _wrapped(text: String, variation: String = "") -> Label:
	var l := UI.label(text, variation)
	l.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY if " " not in text else TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(200, 0)
	return l


# --- Search ------------------------------------------------------------------

func _on_filter(text: String) -> void:
	_filter = text.strip_edges()
	_reload()


func _start_search() -> void:
	_searching = true
	var id := _search_id
	if _search_thread and _search_thread.is_started():
		_search_thread.wait_to_finish()
	_search_thread = Thread.new()
	_search_thread.start(_search_worker.bind(id, _path, _filter, _show_hidden))


func _search_worker(id: int, root: String, query: String, hidden: bool) -> void:
	var found := FS.search(root, query, hidden, SEARCH_LIMIT, _search_stale.bind(id))
	_search_done.call_deferred(id, found)


func _search_stale(id: int) -> bool:
	return id != _search_id


func _search_done(id: int, found: Array) -> void:
	if id != _search_id:
		return
	_searching = false
	FS.sort(found, _sort_column, _sort_ascending, _win)
	_shown = found
	_fill()
	_selection_changed()


## Blocks until a running search has delivered its results. For tests.
func _finish_search() -> void:
	if _search_thread and _search_thread.is_started():
		_search_thread.wait_to_finish()


# --- Input -------------------------------------------------------------------

func _on_title_clicked(column: int, button: int) -> void:
	if button != MOUSE_BUTTON_LEFT:
		return
	if column == _sort_column:
		_sort_ascending = not _sort_ascending
	else:
		_sort_column = column
		_sort_ascending = true
	_save_prefs()
	_build.call_deferred()


func _on_place_clicked(pos: Vector2, button: int) -> void:
	var it := _places.get_selected()
	if not _is_place(it):
		return
	var path := _place_path(it)
	if button == MOUSE_BUTTON_LEFT:
		_go(path)
	elif button == MOUSE_BUTTON_RIGHT:
		_context_place = path
		_context.clear()
		_context.add_item("Open in new tab", M.PLACE_OPEN_TAB)
		if path in _pinned:
			_context.add_item("Unpin from sidebar", M.PLACE_UNPIN)
		elif it.get_parent() != _places.get_root():
			_context.add_item("Pin to sidebar", M.PLACE_PIN)
		if path != FS.COMPUTER:
			_context.add_separator()
			_context.add_item("Properties", M.PROPERTIES)
		_context_props = [path] if path != FS.COMPUTER else []
		_context.popup(Rect2i(Vector2i(_places.get_screen_position() + pos), Vector2i.ZERO))
		_mark_place.call_deferred()


func _on_list_click(pos: Vector2, button: int) -> void:
	_apply_rows()
	if button == MOUSE_BUTTON_RIGHT:
		_popup_context(_list.get_screen_position() + pos, true)


func _on_empty_click(pos: Vector2, button: int) -> void:
	_list.deselect_all()
	_selection_changed()
	if button == MOUSE_BUTTON_RIGHT:
		# Opened after input handling ends; opened inside it, the menu closes again.
		_popup_context.call_deferred(_list.get_screen_position() + pos, false)


func _menu_item(glyph: String, text: String, id: int, enabled: bool = true) -> void:
	_context.add_icon_item(UI.icon(theme, glyph, "IconsSecondary"), text, id)
	_context.set_item_disabled(_context.item_count - 1, not enabled)


func _popup_context(screen_pos: Vector2, on_item: bool) -> void:
	_context.clear()
	var sel := _selected_entries()
	var real := not FS.is_virtual(_path)
	var bin := "Recycle Bin" if _win else "Trash"
	_context_dir = _path
	if on_item and not sel.is_empty():
		var one: bool = sel.size() == 1
		var one_dir: bool = one and sel[0].dir
		_menu_item("folder", "Open", M.OPEN)
		if one_dir:
			_menu_item("plus", "Open in new tab", M.OPEN_TAB)
			_context_dir = sel[0].path
		if one and not one_dir:
			_menu_item("pencil", "Open in Text Editor", M.EDIT)
		if one and sel[0].has("rel"):
			_menu_item("folder", "Open file location", M.OPEN_LOCATION)
		_menu_item("share", "Show in system file manager", M.REVEAL)
		_context.add_separator()
		_menu_item("scissors", "Cut", M.CUT, real)
		_menu_item("copy", "Copy", M.COPY, real)
		if one_dir:
			_menu_item("paste", "Paste into folder", M.PASTE, not _clip.is_empty())
		_menu_item("copy", "Copy path", M.COPY_PATH)
		if real:
			_context.add_separator()
			_menu_item("pencil", "Rename", M.RENAME, one)
			_menu_item("trash", "Move to " + bin, M.TRASH, Bin.available(_path))
			_menu_item("close", "Delete permanently", M.DELETE)
			_context.add_separator()
			if _all_zips(sel):
				_menu_item("archive", "Extract all", M.EXTRACT, not sel[0].has("rel"))
			_menu_item("archive", "Compress to ZIP file", M.COMPRESS, not sel[0].has("rel"))
		if one_dir:
			_context.add_separator()
			var pinned: bool = sel[0].path in _pinned
			_menu_item("pin", "Unpin from sidebar" if pinned else "Pin to sidebar", M.UNPIN if pinned else M.PIN)
		_context_props = []
		for e in sel:
			_context_props.append(e.path)
		if real:
			_context.add_separator()
			_menu_item("info", "Properties", M.PROPERTIES)
	else:
		if not _undo_stack.is_empty():
			_menu_item("reload", "Undo " + _undo_stack.back().label, M.UNDO, _job == null)
		if not _redo_stack.is_empty():
			_menu_item("reload", "Redo " + _redo_stack.back().label, M.REDO, _job == null)
		if not (_undo_stack.is_empty() and _redo_stack.is_empty()):
			_context.add_separator()
		_menu_item("new_folder", "New folder", M.NEW_FOLDER, real)
		_menu_item("file", "New text document", M.NEW_FILE, real)
		_context.add_separator()
		_menu_item("paste", "Paste", M.PASTE, real and not _clip.is_empty())
		_menu_item("check", "Select all", M.SELECT_ALL)
		_context.add_separator()
		_menu_item("share", "Show in system file manager", M.REVEAL, real)
		_menu_item("terminal", "Open in terminal", M.TERMINAL, real)
		_menu_item("reload", "Refresh", M.REFRESH)
		_context_props = [_path] if real and not FS.is_root(_path) else []
		if not _context_props.is_empty():
			_context.add_separator()
			_menu_item("info", "Properties", M.PROPERTIES)
	_context.popup(Rect2i(Vector2i(screen_pos), Vector2i.ZERO))


func _on_menu(id: int) -> void:
	match id:
		M.OPEN: _open_selected()
		M.OPEN_TAB: _new_tab.call_deferred(_context_dir, true)
		M.OPEN_LOCATION:
			var e := _selected()
			if not e.is_empty():
				var where: String = e.path
				_go(FS.clean(where.get_base_dir()))
				_select_names([where.get_file()])
		M.REVEAL: _reveal()
		M.EDIT:
			var file := _selected()
			if not file.is_empty():
				Editor.edit(self, file.path)
		M.TERMINAL: _open_terminal()
		M.CUT: _cut()
		M.COPY: _copy()
		M.PASTE: _paste(_context_dir)
		M.COPY_PATH: _copy_path()
		M.RENAME: _start_rename()
		M.TRASH: _ask_trash()
		M.DELETE: _ask_delete()
		M.PIN:
			if not _context_dir in _pinned:
				_pinned.append(_context_dir)
			_changed_setting()
		M.UNPIN:
			_pinned.erase(_context_dir)
			_changed_setting()
		M.PLACE_OPEN_TAB: _new_tab.call_deferred(_context_place, true)
		M.PLACE_UNPIN:
			_pinned.erase(_context_place)
			_changed_setting()
		M.PLACE_PIN:
			if not _context_place in _pinned:
				_pinned.append(_context_place)
			_changed_setting()
		M.UNDO: _undo()
		M.REDO: _redo()
		M.EXTRACT: _archive("unzip")
		M.COMPRESS: _archive("zip")
		M.PROPERTIES: _show_properties.call_deferred(_context_props)
		M.NEW_FOLDER: _new_folder()
		M.NEW_FILE: _new_file()
		M.REFRESH: _refresh()
		M.SELECT_ALL: _select_all()
		M.NEW_TAB: _new_home_tab.call_deferred()
		M.TAB_CLOSE: _close_tab.call_deferred(_context_tab)
		M.TAB_CLOSE_OTHERS: _keep_tabs.call_deferred(_context_tab, _context_tab)
		M.TAB_CLOSE_RIGHT: _keep_tabs.call_deferred(0, _context_tab)
		M.TAB_DUPLICATE: _duplicate_tab.call_deferred(_context_tab)
		M.TAB_TO_WINDOW: _move_tab_to_window.call_deferred(_context_tab)
		M.CLOSE_TAB: _close_tab.call_deferred(_tab)
		M.PREVIEW: _toggle_preview.call_deferred()
		M.VIEW_DETAILS: _set_view.call_deferred("details")
		M.VIEW_ICONS: _set_view.call_deferred("icons")
		M.HIDDEN:
			_show_hidden = not _show_hidden
			_changed_setting()
		M.RECURSIVE:
			_recursive = not _recursive
			_changed_setting()
		M.LAYOUT_MAC, M.LAYOUT_WIN:
			_win = id == M.LAYOUT_WIN
			_changed_setting()
		_:
			if id >= M.THEME_BASE:
				_theme_id = THEMES[id - M.THEME_BASE][0]
			elif id >= M.SORT_BASE + 10:
				_sort_ascending = id == M.SORT_BASE + 10
			elif id >= M.SORT_BASE:
				_sort_column = id - M.SORT_BASE
			_changed_setting()


func _changed_setting() -> void:
	_save_prefs()
	_build.call_deferred()
	# The theme, layout and pinned folders are the same in every window.
	for other in get_tree().get_nodes_in_group(GROUP):
		if other != self:
			var sort := [other._sort_column, other._sort_ascending]
			other._copy_settings(self)
			other._sort_column = sort[0]
			other._sort_ascending = sort[1]
			other._build.call_deferred()


func _set_view(mode: String) -> void:
	_view = mode
	_save_prefs()
	_build()


func _input(event: InputEvent) -> void:
	# Taken before the file list sees it, which would open the item on Enter.
	var k := event as InputEventKey
	if k and k.pressed and not k.echo and k.alt_pressed and (k.keycode == KEY_ENTER or k.keycode == KEY_KP_ENTER):
		_show_properties()
		get_viewport().set_input_as_handled()
		return
	# A drag of files that leaves the window carries on in other programs.
	var mm := event as InputEventMouseMotion
	if mm and not _drag_files.is_empty() and get_viewport().gui_is_dragging():
		if not get_viewport().get_visible_rect().grow(-2).has_point(mm.position) and _drag_out():
			get_viewport().set_input_as_handled()
		return
	var mb := event as InputEventMouseButton
	if mb and mb.pressed and mb.button_index == MOUSE_BUTTON_XBUTTON1:
		_go_back()
	elif mb and mb.pressed and mb.button_index == MOUSE_BUTTON_XBUTTON2:
		_go_forward()


func _unhandled_key_input(event: InputEvent) -> void:
	var k := event as InputEventKey
	if k == null or not k.pressed or k.echo:
		return
	var cmd := k.is_command_or_control_pressed()
	var handled := true
	if k.alt_pressed and k.keycode == KEY_LEFT:
		_go_back()
	elif k.alt_pressed and k.keycode == KEY_RIGHT:
		_go_forward()
	elif (k.alt_pressed and k.keycode == KEY_UP) or k.keycode == KEY_BACKSPACE:
		_go_up()
	elif k.keycode == KEY_F5 or (cmd and k.keycode == KEY_R):
		_refresh()
	elif k.keycode == KEY_F2:
		_start_rename()
	elif k.keycode == KEY_DELETE and k.shift_pressed:
		_ask_delete()
	elif k.keycode == KEY_DELETE:
		_ask_trash()
	elif cmd and (k.keycode == KEY_Y or (k.shift_pressed and k.keycode == KEY_Z)):
		_redo()
	elif cmd and k.keycode == KEY_Z:
		_undo()
	elif k.keycode == KEY_ENTER or k.keycode == KEY_KP_ENTER:
		_open_selected()
	elif k.keycode == KEY_ESCAPE:
		# Escape calls off a cut; a copy stays on the clipboard.
		if _clip_cut and _sysclip:
			_sysclip.clear()
		if _clip_cut or _sysclip == null:
			_clip = PackedStringArray()
		_clip_cut = false
		_notice = ""
		_refresh()
	elif cmd and k.shift_pressed and k.keycode == KEY_N:
		_new_folder()
	elif cmd and k.keycode == KEY_L:
		_edit_path()
	elif cmd and k.keycode == KEY_F:
		_search_field.grab_focus()
	elif cmd and k.keycode == KEY_A:
		_select_all()
	elif cmd and k.keycode == KEY_C:
		_copy()
	elif cmd and k.keycode == KEY_X:
		_cut()
	elif cmd and k.keycode == KEY_V:
		_paste()
	elif cmd and k.keycode == KEY_T:
		_new_home_tab()
	elif cmd and k.keycode == KEY_W:
		_close_tab(_tab)
	elif cmd and k.keycode == KEY_TAB:
		_select_tab(posmod(_tab + (-1 if k.shift_pressed else 1), _tabs.size()))
	elif cmd and k.keycode >= KEY_1 and k.keycode <= KEY_9:
		# Ctrl+1 to 8 pick a tab by position; Ctrl+9 is the last one.
		_select_tab(_tabs.size() - 1 if k.keycode == KEY_9 else mini(k.keycode - KEY_1, _tabs.size() - 1))
	else:
		handled = false
	if handled:
		accept_event()


# --- Drag and drop -----------------------------------------------------------

func _drag_start(_pos: Vector2) -> Variant:
	_apply_rows()
	var sel := _selected_entries()
	if sel.is_empty() or FS.is_virtual(_path):
		return null
	var paths := PackedStringArray()
	for e in sel:
		paths.append(e.path)
	var caption: String = sel[0].name if sel.size() == 1 else "%d items" % sel.size()
	var tip := UI.panel("GlassPanel", UI.margin(UI.label(caption), 8, 2, 8, 2))
	tip.theme = theme
	set_drag_preview(tip)
	_drag_files = paths
	return {"type": "files", "files": paths}


## Whether a drag can carry on outside the app. Windows only, through the
## native helper; elsewhere a drag stays inside the app's own windows.
func _can_drag_out() -> bool:
	if not FS.is_windows() or DisplayServer.get_name() == "headless":
		return false
	if not ClassDB.class_exists("NativeWindowFrame") and FileAccess.file_exists(Chrome.EXTENSION):
		GDExtensionManager.load_extension(Chrome.EXTENSION)
	return ClassDB.class_exists("NativeWindowFrame") and ClassDB.class_has_method("NativeWindowFrame", "drag_files")


## The drag has left the window: hands it to Windows, which carries it to
## whatever it is dropped on (the desktop, another folder window, an e-mail)
## and returns when the button is let go. Returns false if it couldn't.
func _drag_out() -> bool:
	var files := _drag_files
	_drag_files = PackedStringArray()
	var named := PackedStringArray()
	for f in files:
		named.append(f.replace("/", "\\"))
	var list := "|".join(named)
	# The helper reads the names from the environment, which has a size limit.
	if files.is_empty() or list.length() > 30000 or not _can_drag_out():
		return false
	get_viewport().gui_cancel_drag()
	_dragged_out = files
	_dragged_from = get_instance_id()
	_dragged_until = Time.get_ticks_msec() + 3600000
	OS.set_environment(DRAG_VARIABLE, list)
	var hwnd := DisplayServer.window_get_native_handle(DisplayServer.WINDOW_HANDLE, get_window().get_window_id())
	if _use_native_drag:
		ClassDB.class_call_static("NativeWindowFrame", "drag_files", hwnd, false)
	OS.unset_environment(DRAG_VARIABLE)
	# A drop on one of this app's own windows may only be reported next.
	_dragged_until = Time.get_ticks_msec() + 1500
	# Windows saw the button go up; Godot didn't.
	var up := InputEventMouseButton.new()
	up.button_index = MOUSE_BUTTON_LEFT
	up.pressed = false
	up.position = get_viewport().get_mouse_position()
	Input.parse_input_event(up)
	# The target may have moved the files away.
	_refresh.call_deferred()
	return true


## The folder a drop at `pos` on `target` would land in, or "".
func _drop_folder(pos: Vector2, target: Control) -> String:
	if target == _places:
		return _place_path(_places.get_item_at_position(pos))
	if target == _list:
		var it := _list.get_item_at_position(pos)
		if it:
			var e: Dictionary = it.get_metadata(0)
			return e.path if e.dir else ""
	elif target == _grid:
		var i := _grid.get_item_at_position(pos, true)
		if i >= 0:
			var e: Dictionary = _grid.get_item_metadata(i)
			return e.path if e.dir else ""
	return _path


func _can_drop(pos: Vector2, data: Variant, target: Control) -> bool:
	if not (data is Dictionary) or data.get("type", "") != "files":
		return false
	var folder := _drop_folder(pos, target)
	if folder == "" or FS.is_virtual(folder):
		return false
	if target is Tree:
		(target as Tree).drop_mode_flags = Tree.DROP_MODE_ON_ITEM
	var copying := Input.is_key_pressed(KEY_CTRL)
	for p in data.files:
		var src: String = p
		if src == folder or (FS.clean(src.get_base_dir()) == folder and not copying):
			return false
	return true


func _drop(pos: Vector2, data: Variant, target: Control) -> void:
	var folder := _drop_folder(pos, target)
	if folder == "":
		return
	_run_job("copy" if Input.is_key_pressed(KEY_CTRL) else "move", data.files, folder)


## Files dragged in from another program are copied here. Files dragged out
## of this app and dropped on another of its windows are moved, as a drag
## inside one window is, or copied with Ctrl held; dropped back on the window
## they came from, nothing happens.
func _on_os_drop(files: PackedStringArray) -> void:
	if FS.is_virtual(_path):
		return
	var clean := PackedStringArray()
	for f in files:
		clean.append(FS.clean(f))
	if Time.get_ticks_msec() < _dragged_until and clean == _dragged_out:
		_dragged_until = 0
		if _dragged_from == get_instance_id() or FS.clean(clean[0].get_base_dir()) == _path:
			return
		_run_job("copy" if Input.is_key_pressed(KEY_CTRL) else "move", clean, _path)
		return
	_run_job("copy", clean, _path)


# --- File actions ------------------------------------------------------------

func _open_selected() -> void:
	_apply_rows()
	var sel := _selected_entries()
	if sel.is_empty():
		return
	if sel.size() == 1 and sel[0].dir:
		_go(sel[0].path)
		return
	for e in sel:
		if e.dir:
			continue
		if _open_text_here and Editor.handles(e.path):
			Editor.edit(self, e.path)
		else:
			OS.shell_open(e.path)


## Shows the selected item, or the current folder, in the system file manager.
func _reveal() -> void:
	var sel := _selected_entries()
	if not sel.is_empty():
		OS.shell_show_in_file_manager(sel[0].path)
	elif not FS.is_virtual(_path):
		OS.shell_show_in_file_manager(_path, true)


func _open_terminal() -> void:
	if FS.is_virtual(_path):
		return
	if FS.is_windows():
		OS.create_process("cmd.exe", ["/c", "start", "", "/D", _path.replace("/", "\\"), "powershell.exe"])
	elif OS.get_name() == "macOS":
		OS.create_process("open", ["-a", "Terminal", _path])
	else:
		OS.create_process("x-terminal-emulator", ["--working-directory=" + _path])


func _copy_path() -> void:
	var lines := PackedStringArray()
	for e in _selected_entries():
		lines.append(e.path)
	if lines.is_empty():
		lines.append(_path)
	var text := "\n".join(lines)
	DisplayServer.clipboard_set(text.replace("/", "\\") if FS.is_windows() else text)


func _copy(cut: bool = false) -> void:
	var sel := _selected_entries()
	if sel.is_empty() or FS.is_virtual(_path):
		return
	_clip = PackedStringArray()
	for e in sel:
		_clip.append(e.path)
	_clip_cut = cut
	if _sysclip:
		_sysclip.set_files(_clip, cut)
	_notice = "%d item%s %s" % [sel.size(), "" if sel.size() == 1 else "s", "ready to move" if cut else "copied"]
	_fill(_selected_names())
	_update_status()


func _cut() -> void:
	_copy(true)


## Pastes into `into`, or into the current folder when it is empty.
func _paste(into: String = "") -> void:
	var dest := into if into != "" else _path
	if _sysclip:
		# Take in whatever another program has just put on the clipboard.
		_sysclip.wait()
	if _clip.is_empty() or FS.is_virtual(dest):
		return
	var sources := PackedStringArray()
	for p in _clip:
		if FS.exists(p):
			sources.append(p)
	if sources.is_empty():
		_error = "The copied items no longer exist."
		_update_status()
		return
	var op := "move" if _clip_cut else "copy"
	if _clip_cut:
		_clip = PackedStringArray()
		_clip_cut = false
		if _sysclip:
			_sysclip.clear()
	_run_job(op, sources, dest)


## The system clipboard was read: it decides what Paste will paste.
func _on_system_clipboard(paths: PackedStringArray, cut: bool) -> void:
	var redraw := _clip_cut or cut
	_clip = paths
	_clip_cut = cut
	if redraw and not _building and _job == null:
		_fill(_selected_names())
		_update_status()


func _show_properties(paths: Array = []) -> void:
	if paths.is_empty():
		for e in _selected_entries():
			paths.append(e.path)
	if paths.is_empty() and not FS.is_virtual(_path) and not FS.is_root(_path):
		paths = [_path]
	if not paths.is_empty():
		_props.show_for(paths, theme, _win)


# --- Undo --------------------------------------------------------------------

## Records something that can be undone. A new action ends the chance to
## redo; `replayed` is for a redo putting its own record back.
func _did(record: Dictionary, replayed: bool = false) -> void:
	_undo_stack.append(record)
	if _undo_stack.size() > UNDO_LIMIT:
		_undo_stack.pop_front()
	if not replayed:
		_redo_stack.clear()


## Takes back the last rename, new item, copy, move or move to the bin. What
## was deleted for good is not undone here.
func _undo() -> void:
	if _undo_stack.is_empty() or _job != null:
		return
	var r: Dictionary = _undo_stack.pop_back()
	var ok := false
	match r.op:
		"rename":
			var from: String = r.from
			var to: String = r.to
			var free: bool = not FS.exists(from) or from.to_lower() == to.to_lower()
			ok = FS.exists(to) and free and DirAccess.rename_absolute(to, from) == OK
			_reload([from.get_file()] if ok else [])
			if ok:
				_notice = "Rename undone."
			else:
				_error = "Couldn't undo the rename."
		"create":
			r.dir = DirAccess.dir_exists_absolute(r.path)
			ok = _discard([r.path], "New item removed.")
		"made":
			ok = _discard(r.paths, r.label + " undone.")
		"trash":
			var back := []
			for p in r.paths:
				if Bin.restore(p, r.time):
					back.append(String(p).get_file())
			ok = back.size() == r.paths.size()
			_reload(back)
			if ok:
				_notice = "Put back."
			else:
				var lost: int = r.paths.size() - back.size()
				_error = "Couldn't put back %d item%s from the bin." % [lost, "" if lost == 1 else "s"]
		"move":
			var pairs := []
			for pair in r.pairs:
				pairs.append([pair[1], pair[0]])
			_replay = {"mode": "undo", "record": r}
			_start_job(func(job: Job) -> void: job.start_restore(pairs))
			return
	if ok:
		_redo_stack.append(r)
	_update_status()


## Does again what was last undone.
func _redo() -> void:
	if _redo_stack.is_empty() or _job != null:
		return
	var r: Dictionary = _redo_stack.pop_back()
	var ok := false
	match r.op:
		"rename":
			var from: String = r.from
			var to: String = r.to
			var free: bool = not FS.exists(to) or from.to_lower() == to.to_lower()
			ok = FS.exists(from) and free and DirAccess.rename_absolute(from, to) == OK
			_reload([to.get_file()] if ok else [])
			if not ok:
				_error = "Couldn't redo the rename."
		"create":
			var path: String = r.path
			if not FS.exists(path):
				if r.get("dir", false):
					ok = DirAccess.make_dir_absolute(path) == OK
				else:
					var f := FileAccess.open(path, FileAccess.WRITE)
					ok = f != null
			_reload([path.get_file()] if ok else [])
			if not ok:
				_error = "Couldn't make \"%s\" again." % path.get_file()
		"made":
			# Done afresh; the job records the new result when it ends.
			_replay = {"mode": "redo", "record": r}
			var again: Dictionary = r.again
			_start_job(func(job: Job) -> void: job.start(again.op, PackedStringArray(again.sources), again.dest))
			return
		"trash":
			var gone := []
			for p in r.paths:
				if FS.exists(p) and OS.move_to_trash(p) == OK:
					gone.append(p)
			ok = gone.size() == r.paths.size()
			_reload()
			if not gone.is_empty():
				_did({"op": "trash", "label": "Delete", "paths": gone, "time": r.time}, true)
			if not ok:
				_error = "Couldn't move everything to the bin again."
			_update_status()
			return
		"move":
			_replay = {"mode": "redo", "record": r}
			_start_job(func(job: Job) -> void: job.start_restore(r.pairs))
			return
	if ok:
		_did(r, true)
	_update_status()


## Removes what an undone action made. Anything with contents goes to the bin
## rather than being deleted, in case it was changed since; where there is no
## bin it is left in place.
func _discard(paths: Array, done: String) -> bool:
	var failed := 0
	for p in paths:
		var path: String = p
		if not FS.exists(path):
			continue
		var err := FAILED
		if FS.is_blank(path):
			err = DirAccess.remove_absolute(path)
		elif Bin.available(path.get_base_dir()):
			err = OS.move_to_trash(path)
		if err != OK:
			failed += 1
	_reload()
	if failed > 0:
		_error = "Couldn't undo: %d item%s left in place." % [failed, "" if failed == 1 else "s"]
	else:
		_notice = done
	return failed == 0


func _run_job(op: String, sources: PackedStringArray, dest: String = "") -> void:
	if _job != null:
		_error = "Wait for the current operation to finish."
		_update_status()
		return
	_start_job(func(job: Job) -> void: job.start(op, sources, dest))


func _start_job(begin: Callable) -> void:
	if _job != null:
		return
	_job = Job.new()
	begin.call(_job)
	_progress.value = 0
	_progress.visible = true
	_cancel.visible = true
	_notice = _job.label + "…"
	_update_status()
	set_process(true)


func _cancel_job() -> void:
	if _job:
		_job.cancel()


func _process(_delta: float) -> void:
	if _job == null:
		set_process(false)
		return
	_progress.value = _job.progress() * 100.0
	if not _job.finished:
		return
	var job := _job
	job.wait()
	_job = null
	_progress.visible = false
	_cancel.visible = false
	_notice = ""
	var pick: Array = Array(job.created) if job.dest == _path and job.dest != "" else []
	_reload(pick)
	var replay := _replay
	_replay = {}
	var clean := job.errors.is_empty() and not job.cancelled
	var redone: bool = replay.get("mode", "") == "redo"
	if job.op == "restore":
		# A move being undone or redone.
		if clean and redone:
			_did(replay.record, true)
		elif clean:
			_redo_stack.append(replay.record)
			_notice = "Move undone."
	elif not job.moved.is_empty():
		_did({"op": "move", "label": "Move", "pairs": job.moved}, redone)
	elif job.op in MADE and not job.created.is_empty():
		var made := []
		for n in job.created:
			made.append(job.dest.path_join(n))
		_did({"op": "made", "label": MADE[job.op], "paths": made, "again": {"op": job.op, "sources": Array(job.sources), "dest": job.dest}}, redone)
	if not job.errors.is_empty():
		_error = job.errors[0]
		if job.errors.size() > 1:
			_error += " (and %d more)" % (job.errors.size() - 1)
	elif job.cancelled:
		_notice = "Cancelled."
	_update_status()


## Blocks until the running job ends. For tests.
func _finish_job() -> void:
	while _job != null:
		_process(0.0)
		OS.delay_msec(5)


func _new_folder() -> void:
	if FS.is_virtual(_path):
		return
	var name := FS.free_name(_path, "New folder")
	if DirAccess.make_dir_absolute(_path.path_join(name)) != OK:
		_error = "Couldn't create a folder here."
		_update_status()
		return
	_did({"op": "create", "label": "New folder", "path": _path.path_join(name)})
	_created(name)


func _new_file() -> void:
	if FS.is_virtual(_path):
		return
	var name := FS.free_name(_path, "New Text Document.txt")
	var f := FileAccess.open(_path.path_join(name), FileAccess.WRITE)
	if f == null:
		_error = "Couldn't create a file here."
		_update_status()
		return
	f.close()
	_did({"op": "create", "label": "New file", "path": _path.path_join(name)})
	_created(name)


func _created(name: String) -> void:
	if _search_field.text != "":
		_search_field.text = ""
	_filter = ""
	_reload([name])
	_start_rename.call_deferred()


func _start_rename() -> void:
	var e := _selected()
	if e.is_empty() or FS.is_virtual(_path) or e.has("rel") or not is_inside_tree():
		return
	_rename_entry = e
	var rect := Rect2()
	if _view == "details":
		var it: TreeItem = _list.get_root().get_first_child()
		while it and not it.is_selected(0):
			it = it.get_next()
		if it == null:
			return
		rect = _list.get_item_area_rect(it, 0)
		rect.position += _list.get_screen_position() - Vector2(0, _list.get_scroll().y)
		rect.position.x += 22
		rect.size.x -= 22
	else:
		var i: int = _grid.get_selected_items()[0]
		rect = _grid.get_item_rect(i)
		rect.position += _grid.get_screen_position()
		rect.position.y += rect.size.y - 34
	var name: String = e.name
	_rename_edit.text = name
	_rename_edit.custom_minimum_size = Vector2(clampf(rect.size.x, 160, 420), 0)
	_rename_popup.popup(Rect2i(Vector2i(rect.position) - Vector2i(12, 12), Vector2i.ZERO))
	_rename_edit.grab_focus()
	var stem := name.length()
	if not e.dir and name.get_extension() != "" and not name.begins_with("."):
		stem = name.get_basename().length()
	_rename_edit.select(0, stem)


func _rename_submitted(text: String) -> void:
	_rename_popup.hide()
	if not _rename_entry.is_empty():
		_rename(_rename_entry, text.strip_edges())
	_rename_entry = {}


## Renames an entry of the current folder. Returns false if nothing changed.
func _rename(e: Dictionary, name: String) -> bool:
	if name == e.name:
		return false
	var target := _path.path_join(name)
	# A change of letter case only is still the same file on Windows.
	var same_file: bool = name.to_lower() == String(e.name).to_lower()
	if not FS.valid_name(name) or (not same_file and FS.exists(target)):
		_error = "That name can't be used."
		_update_status()
		return false
	var err := DirAccess.rename_absolute(e.path, target)
	if err == OK:
		_did({"op": "rename", "label": "Rename", "from": e.path, "to": target})
	_reload([name if err == OK else e.name])
	if err != OK:
		_error = "Couldn't rename \"%s\"." % e.name
		_update_status()
	return err == OK


func _all_zips(sel: Array) -> bool:
	for e in sel:
		if e.dir or String(e.name).get_extension().to_lower() != "zip":
			return false
	return not sel.is_empty()


## Packs the selection into a ZIP archive here ("zip"), or unpacks each
## selected archive into a folder of its own here ("unzip").
func _archive(op: String) -> void:
	var sel := _selected_entries()
	if sel.is_empty() or FS.is_virtual(_path) or (op == "unzip" and not _all_zips(sel)):
		return
	var paths := PackedStringArray()
	for e in sel:
		paths.append(e.path)
	_run_job(op, paths, _path)


func _describe(sel: Array) -> String:
	if sel.size() == 1:
		return "\"%s\"" % sel[0].name
	return "these %d items" % sel.size()


func _ask_trash() -> void:
	var sel := _selected_entries()
	if sel.is_empty() or FS.is_virtual(_path):
		return
	if not Bin.available(_path):
		# No bin here: say so, and delete for good only if that is accepted.
		_ask_delete("This place has no bin, so this can't be undone.")
		return
	var bin := "Recycle Bin" if _win else "Trash"
	_confirm.title = "Delete"
	_confirm.dialog_text = "Move %s to the %s?" % [_describe(sel), bin]
	_confirm.ok_button_text = "Move to " + bin
	_confirm_action = _trash.bind(sel)
	_confirm.popup_centered()


func _trash(sel: Array) -> void:
	var failed := 0
	var gone := []
	var time := int(Time.get_unix_time_from_system())
	for e in sel:
		if OS.move_to_trash(e.path) == OK:
			gone.append(e.path)
		else:
			failed += 1
	if not gone.is_empty():
		_did({"op": "trash", "label": "Delete", "paths": gone, "time": time})
	_reload()
	if failed > 0:
		_error = "Couldn't move %d item%s to the bin." % [failed, "" if failed == 1 else "s"]
		_update_status()


func _ask_delete(why: String = "This can't be undone.") -> void:
	var sel := _selected_entries()
	if sel.is_empty() or FS.is_virtual(_path):
		return
	_confirm.title = "Delete permanently"
	_confirm.dialog_text = "Permanently delete %s?\n%s" % [_describe(sel), why]
	_confirm.ok_button_text = "Delete"
	_confirm_action = _delete.bind(sel)
	_confirm.popup_centered()


func _delete(sel: Array) -> void:
	var paths := PackedStringArray()
	for e in sel:
		paths.append(e.path)
	_run_job("delete", paths)
