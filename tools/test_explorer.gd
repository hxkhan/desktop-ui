extends SceneTree
## Exercises the explorer against a sandbox folder.
##   godot --headless --path . --script tools/test_explorer.gd -- <empty sandbox dir> [--trash]
## --trash also moves one sandbox file to the system bin.

var _fails := 0


func check(what: String, ok: bool) -> void:
	print(("PASS  " if ok else "FAIL  ") + what)
	if not ok:
		_fails += 1


func exists(box: String, rel: String) -> bool:
	var p := box.path_join(rel)
	return DirAccess.dir_exists_absolute(p) or FileAccess.file_exists(p)


func names(ex: Node) -> Array:
	var out := []
	var it: TreeItem = ex._list.get_root().get_first_child()
	while it:
		out.append(it.get_text(0))
		it = it.get_next()
	return out


## The sidebar row called `name`.
func place(ex: Node, name: String) -> TreeItem:
	for it in ex._place_rows():
		if it.get_text(0) == name:
			return it
	return null


func kids(it: TreeItem) -> Array:
	var out := []
	for c in it.get_children():
		out.append(c.get_text(0))
	return out


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var box: String = args[0].replace("\\", "/")
	DirAccess.make_dir_recursive_absolute(box.path_join("Alpha"))
	DirAccess.make_dir_recursive_absolute(box.path_join("beta"))
	for f in [["notes.txt", 10], ["Zebra.png", 3000], ["apple.md", 200], [".hidden", 1]]:
		var fa := FileAccess.open(box.path_join(f[0]), FileAccess.WRITE)
		fa.store_string("x".repeat(f[1]))
		fa.close()

	var ex: Node = load("res://explorer/explorer.tscn").instantiate()
	ex._use_prefs = false
	ex._use_system_clipboard = false
	root.add_child(ex)
	await process_frame
	ex._go(box)
	check("lists folders first, then files, hidden excluded", names(ex) == ["Alpha", "beta", "apple.md", "notes.txt", "Zebra.png"])

	ex._show_hidden = true
	ex._reload()
	check("show hidden adds dotfile", ".hidden" in names(ex))
	ex._show_hidden = false

	ex._sort_column = 3
	ex._sort_ascending = false
	ex._reload()
	check("sort by size descending", names(ex) == ["Alpha", "beta", "Zebra.png", "apple.md", "notes.txt"])
	ex._sort_column = 0
	ex._sort_ascending = true

	ex._on_filter("a")
	check("search filters by name", names(ex) == ["Alpha", "beta", "apple.md", "Zebra.png"])
	ex._on_filter("zeb")
	check("search is case-insensitive", names(ex) == ["Zebra.png"])
	ex._on_filter("")

	ex._go(box.path_join("Alpha"))
	check("enter folder", ex._path.ends_with("/Alpha") and names(ex).is_empty())
	ex._go_up()
	check("up returns to parent", ex._path == box)
	ex._go_back()
	check("back goes to Alpha", ex._path.ends_with("/Alpha"))
	ex._go_forward()
	check("forward returns", ex._path == box)
	check("status counts items", ex._status.text == "5 items")

	ex._new_folder()
	check("new folder created and selected", DirAccess.dir_exists_absolute(box.path_join("New folder")) and ex._selected().get("name", "") == "New folder")
	ex._new_folder()
	check("second new folder gets a free name", DirAccess.dir_exists_absolute(box.path_join("New folder (2)")))

	var e: Dictionary = ex._selected()
	check("rename works", ex._rename(e, "Renamed") and DirAccess.dir_exists_absolute(box.path_join("Renamed")) and not DirAccess.dir_exists_absolute(e.path))
	check("rename to an existing name is refused", not ex._rename(ex._selected(), "beta") and DirAccess.dir_exists_absolute(box.path_join("Renamed")))
	check("rename to an invalid name is refused", not ex._rename(ex._selected(), "a/b"))

	ex._go("C:/this/does/not/exist")
	check("missing path keeps location and reports", ex._path == box and ex._status.text.begins_with("Can't find"))

	var crumbs: Array = ex.FS.crumbs(box)
	check("breadcrumb ends at the folder", crumbs[-1][1] == box)
	check("size text", ex.FS.bytes(3000, true) == "3 KB" and ex.FS.bytes(1500000, true) == "1,465 KB" and ex.FS.bytes(1500000, false) == "1.5 MB")

	# --- Selection, clipboard and file jobs ---
	ex._select_names(["apple.md", "Zebra.png"])
	check("multi-select", ex._selected_entries().size() == 2 and ex._selection.text.begins_with("2 items selected"))
	ex._copy()
	ex._paste(box.path_join("Alpha"))
	ex._finish_job()
	check("copy and paste into a folder", exists(box, "Alpha/apple.md") and exists(box, "Alpha/Zebra.png") and exists(box, "apple.md"))

	ex._select_names(["apple.md"])
	ex._copy()
	ex._paste()
	ex._finish_job()
	check("paste beside the original makes a copy", exists(box, "apple - Copy.md") and ex._selected().get("name", "") == "apple - Copy.md")
	ex._paste()
	ex._finish_job()
	check("a second copy gets a number", exists(box, "apple - Copy (2).md"))

	ex._select_names(["apple - Copy.md", "apple - Copy (2).md"])
	ex._cut()
	ex._paste(box.path_join("beta"))
	ex._finish_job()
	check("cut and paste moves", exists(box, "beta/apple - Copy.md") and not exists(box, "apple - Copy.md") and not exists(box, "apple - Copy (2).md"))
	check("clipboard is emptied after a move", ex._clip.is_empty())

	# Nothing is overwritten: a clash gets a new name.
	ex._select_names(["apple.md"])
	ex._copy()
	ex._paste(box.path_join("Alpha"))
	ex._finish_job()
	check("a name clash keeps both files", exists(box, "Alpha/apple.md") and exists(box, "Alpha/apple (2).md"))

	DirAccess.make_dir_recursive_absolute(box.path_join("Alpha/deep/deeper"))
	FileAccess.open(box.path_join("Alpha/deep/deeper/needle.txt"), FileAccess.WRITE).store_string("hay")
	ex._select_names(["Alpha"])
	ex._copy()
	ex._paste(box.path_join("beta"))
	ex._finish_job()
	check("folders copy with their contents", exists(box, "beta/Alpha/deep/deeper/needle.txt") and exists(box, "Alpha/deep/deeper/needle.txt"))
	ex._paste(box.path_join("Alpha/deep"))
	ex._finish_job()
	check("a folder can't be copied into itself", not exists(box, "Alpha/deep/Alpha") and ex._status.text.contains("inside itself"))

	ex._run_job("move", PackedStringArray([box.path_join("beta/Alpha")]), box.path_join("Renamed"))
	ex._finish_job()
	check("drop moves a folder", exists(box, "Renamed/Alpha/deep/deeper/needle.txt") and not exists(box, "beta/Alpha"))

	ex._go(box.path_join("Renamed"))
	ex._select_names(["Alpha"])
	ex._delete(ex._selected_entries())
	ex._finish_job()
	check("permanent delete removes a folder tree", not exists(box, "Renamed/Alpha") and names(ex).is_empty())
	ex._go(box)

	ex._new_file()
	check("new text document", exists(box, "New Text Document.txt") and ex._selected().get("name", "") == "New Text Document.txt")

	# --- Deep search ---
	ex._recursive = true
	ex._on_filter("needle")
	ex._finish_search()
	await process_frame
	check("search in subfolders finds a nested file", names(ex) == ["Alpha/deep/deeper/needle.txt"])
	ex._on_filter("")
	ex._recursive = false
	check("clearing search restores the folder", "Alpha" in names(ex))

	# --- Tabs ---
	ex._new_tab(box.path_join("beta"))
	check("new tab opens a folder", ex._tabs.size() == 2 and ex._tab == 1 and ex._path.ends_with("/beta"))
	ex._switch_tab(0)
	check("switching tabs restores its folder and history", ex._path == box and ex._history.size() > 1)
	ex._close_tab(0)
	check("closing a tab keeps the other", ex._tabs.size() == 1 and ex._path.ends_with("/beta"))
	ex._go(box)

	ex._new_home_tab()
	check("a new tab starts at Home and comes forward", ex._tabs.size() == 2 and ex._tab == 1 and ex._path == ex.FS.home())
	ex._switch_tab(0)
	ex._new_tab(box.path_join("Alpha"), true)
	check("a background tab opens without leaving this one", ex._tabs.size() == 3 and ex._tab == 0 and ex._path == box and ex._tabs[2].path.ends_with("/Alpha"))
	ex._select_names(["apple.md"])
	ex._search_field.text = "app"
	ex._on_filter("app")
	ex._select_names(["apple.md"])
	ex._switch_tab(2)
	check("another tab has its own folder and no search", ex._path.ends_with("/Alpha") and ex._filter == "" and ex._search_field.text == "")
	ex._switch_tab(0)
	check("coming back restores the search and selection", ex._filter == "app" and ex._search_field.text == "app" and ex._selected().get("name", "") == "apple.md")
	ex._search_field.text = ""
	ex._on_filter("")
	ex._move_tab(0, 2)
	check("moving the current tab keeps it current", ex._tab == 2 and ex._path == box and ex._tabs[0].path == ex.FS.home())
	ex._move_tab(0, 1)
	check("moving another tab keeps the current one", ex._tab == 2 and ex._path == box and ex._tabs[1].path == ex.FS.home())
	ex._duplicate_tab(2)
	check("duplicating a tab opens a copy beside it", ex._tabs.size() == 4 and ex._tab == 3 and ex._path == box and ex._history.size() > 1)
	ex._switch_tab(1)
	ex._close_tab(1)
	check("closing the current tab moves to the one on its right", ex._tabs.size() == 3 and ex._tab == 1 and ex._path == box)
	ex._close_tab(0)
	check("closing a tab on the left keeps the current one", ex._tabs.size() == 2 and ex._tab == 0 and ex._path == box)
	ex._new_tab(box.path_join("beta"), true)
	ex._keep_tabs(0, 1)
	check("closing tabs to the right", ex._tabs.size() == 2 and ex._tab == 0)
	ex._keep_tabs(0, 0)
	check("closing other tabs leaves one", ex._tabs.size() == 1 and ex._path == box)
	if ex._tab_strip:
		check("the tab strip matches", ex._tab_strip.tab_count() == 1)

	# --- Views and sidebar ---
	ex._set_view("icons")
	check("icon view lists the same items", ex._grid.item_count == ex._shown.size() and ex._grid.item_count > 0)
	ex._select_names(["Zebra.png"])
	check("icon view selection", ex._selected().get("name", "") == "Zebra.png")
	ex._set_view("details")
	ex._context_dir = box.path_join("beta")
	ex._on_menu(ex.M.PIN)
	await process_frame
	check("pin adds a folder to the sidebar", ex._place_paths.get("beta", "") == box.path_join("beta"))
	ex._on_menu(ex.M.UNPIN)
	await process_frame
	check("unpin removes it", not ex._place_paths.has("beta"))
	ex._show_preview = true
	ex._select_names(["apple.md"])
	check("preview pane describes the selection", ex._preview_host.get_child_count() > 3)
	ex._show_preview = false

	FileAccess.open(box.path_join("outside.txt"), FileAccess.WRITE).store_string("made by another program")
	ex._rename_popup.hide()
	ex._check_for_changes()
	check("changes made elsewhere show up", "outside.txt" in names(ex))

	# --- Sidebar tree ---
	DirAccess.make_dir_recursive_absolute(box.path_join("tree/one/deep"))
	DirAccess.make_dir_recursive_absolute(box.path_join("tree/two"))
	ex._context_dir = box.path_join("tree")
	ex._on_menu(ex.M.PIN)
	await process_frame
	var pin := place(ex, "tree")
	check("a pinned folder has a pin mark and an arrow", pin != null and pin.get_button_count(0) == 1 and pin.collapsed and pin.get_child_count() == 1)
	pin.collapsed = false
	check("opening it lists its folders", kids(pin) == ["one", "two"])
	check("only a folder with folders inside has an arrow", pin.get_child(0).get_child_count() == 1 and pin.get_child(1).get_child_count() == 0)
	DirAccess.make_dir_absolute(box.path_join("tree/three"))
	ex._refresh()
	check("a new folder appears in the open tree", kids(pin) == ["one", "three", "two"])
	ex._go(box.path_join("tree/two"))
	check("the sidebar marks the open folder", pin.get_child(2).is_selected(0))
	ex._build()
	pin = place(ex, "tree")
	check("the tree stays open when the window is rebuilt", not pin.collapsed and kids(pin) == ["one", "three", "two"])
	pin.collapsed = true
	check("closing it is remembered", not ex._expanded.has(box.path_join("tree")))

	# --- Properties ---
	ex._show_properties([box.path_join("tree")])
	for i in 200:
		if not "calculating" in ex._props._size.text:
			break
		await process_frame
	check("properties adds up a folder", ex._props.visible and ex._props._contains.text == "0 files, 4 folders" and not "calculating" in ex._props._size.text)
	ex._props.hide()
	ex._select_names([])
	ex._show_properties([box.path_join("apple.md"), box.path_join("tree")])
	check("properties takes several items", ex._props.visible and ex._props._read_only == null)
	ex._props.hide()

	# --- Undo ---
	ex._go(box.path_join("tree"))
	ex._undo_stack.clear()
	ex._new_folder()
	await process_frame
	ex._rename_popup.hide()
	ex._select_names(["New folder"])
	ex._rename(ex._selected(), "Renamed")
	check("rename and new folder can be undone", ex._undo_stack.size() == 2 and exists(box, "tree/Renamed"))
	ex._undo()
	check("undo takes back the rename", exists(box, "tree/New folder") and not exists(box, "tree/Renamed"))
	ex._undo()
	check("undo removes the new folder", not exists(box, "tree/New folder") and ex._undo_stack.is_empty())
	FileAccess.open(box.path_join("tree/m.txt"), FileAccess.WRITE).store_string("moved about")
	FileAccess.open(box.path_join("tree/blank.txt"), FileAccess.WRITE).close()
	ex._run_job("move", PackedStringArray([box.path_join("tree/m.txt"), box.path_join("tree/one")]), box.path_join("tree/two"))
	ex._finish_job()
	check("a move is recorded", exists(box, "tree/two/m.txt") and exists(box, "tree/two/one/deep") and not exists(box, "tree/one") and ex._undo_stack.size() == 1)
	ex._undo()
	ex._finish_job()
	check("undo moves everything back", exists(box, "tree/m.txt") and exists(box, "tree/one/deep") and not exists(box, "tree/two/m.txt") and not exists(box, "tree/two/one") and ex._undo_stack.is_empty())
	ex._run_job("copy", PackedStringArray([box.path_join("tree/blank.txt")]), box.path_join("tree/two"))
	ex._finish_job()
	check("a copy is recorded", exists(box, "tree/two/blank.txt"))
	ex._undo()
	check("undo removes the copy and keeps the original", not exists(box, "tree/two/blank.txt") and exists(box, "tree/blank.txt"))
	FileAccess.open(box.path_join("tree/two/m.txt"), FileAccess.WRITE).store_string("in the way")
	ex._run_job("move", PackedStringArray([box.path_join("tree/m.txt")]), box.path_join("tree/one"))
	ex._finish_job()
	DirAccess.rename_absolute(box.path_join("tree/two/m.txt"), box.path_join("tree/m.txt"))
	ex._undo()
	ex._finish_job()
	check("undo never overwrites what has taken the old place", exists(box, "tree/one/m.txt") and FileAccess.get_file_as_string(box.path_join("tree/m.txt")) == "in the way" and ex._error != "")
	if "--trash" in args:
		ex._run_job("copy", PackedStringArray([box.path_join("tree/m.txt")]), box.path_join("tree/two"))
		ex._finish_job()
		ex._undo()
		check("undoing a copy with contents sends it to the bin", not exists(box, "tree/two/m.txt") and exists(box, "tree/m.txt"))
	ex._go(box)
	ex._context_dir = box.path_join("tree")
	ex._on_menu(ex.M.UNPIN)
	await process_frame

	if "--trash" in args:
		ex._select_names(["notes.txt"])
		ex._trash(ex._selected_entries())
		check("move to bin removes the file", not FileAccess.file_exists(box.path_join("notes.txt")) and not "notes.txt" in names(ex))

	# --- Windows ---
	ex._go(box)
	ex._new_tab(box.path_join("Alpha"), true)
	var second: Node = ex._move_tab_to_window(1)
	await process_frame
	await process_frame
	check("a tab moves to a window of its own", second != null and ex._tabs.size() == 1 and second._tabs.size() == 1 and second._path.ends_with("/Alpha") and second.get_window() != root and get_nodes_in_group("explorers").size() == 2)
	check("a window's only tab stays put", ex._move_tab_to_window(0) == null)
	ex._clip = PackedStringArray(["somewhere"])
	check("windows share the clipboard and undo history", second._clip == ex._clip and second._undo_stack == ex._undo_stack)
	ex._clip = PackedStringArray()
	second._go(box.path_join("beta"))
	second._store_tab()
	ex._adopt_tab(second._give_tab(), 0)
	await process_frame
	await process_frame
	check("a tab joins another window with its history", ex._tabs.size() == 2 and ex._tab == 0 and ex._path.ends_with("/beta") and ex._history.size() == 2 and not is_instance_valid(second) and get_nodes_in_group("explorers").size() == 1)
	var third: Node = ex._move_tab_to_window(0)
	await process_frame
	third._close_tab(0)
	await process_frame
	await process_frame
	check("closing a window's last tab closes only that window", not is_instance_valid(third) and is_instance_valid(ex) and ex._tabs.size() == 1)

	ex.queue_free()
	await process_frame
	print("%d failed" % _fails)
	quit(1 if _fails > 0 else 0)
