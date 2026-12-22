extends SceneTree
## Drives the explorer with simulated mouse and keyboard input in a real window.
##   godot --path . --script tools/test_explorer_input.gd -- <empty sandbox dir> [shots dir] [--theme=<id>] [--os=mac|win]
## Saves a few captures to the shots dir when one is given.

const FS := preload("res://explorer/fs.gd")

var _fails := 0
var ex: Node
var shots := ""
var _last := Vector2.ZERO


func check(what: String, ok: bool) -> void:
	print(("PASS  " if ok else "FAIL  ") + what)
	if not ok:
		_fails += 1


## Stops the whole run unless the explorer is inside the sandbox with exactly
## the expected selection. Called before anything that deletes or moves.
func guard(box: String, expected: Array) -> void:
	var inside: bool = ex._path == box or ex._path.begins_with(box + "/")
	if not inside or sel() != expected:
		print("ABORT  unsafe state before a destructive step: path=%s selection=%s" % [ex._path, sel()])
		quit(2)
		await create_timer(60).timeout


func frames(n: int = 3) -> void:
	for i in n:
		await process_frame


func shot(name: String) -> void:
	if shots == "":
		return
	await frames(4)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(shots.path_join(name + ".png"))


func mouse(pos: Vector2, button: int = MOUSE_BUTTON_LEFT, pressed: bool = true, double: bool = false, ctrl: bool = false, shift: bool = false) -> void:
	var ev := InputEventMouseButton.new()
	ev.position = pos
	ev.global_position = pos
	ev.button_index = button
	ev.pressed = pressed
	ev.double_click = double
	ev.ctrl_pressed = ctrl
	ev.shift_pressed = shift
	ev.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed and button == MOUSE_BUTTON_LEFT else 0
	root.push_input(ev)


func move(pos: Vector2, held: bool = false) -> void:
	var ev := InputEventMouseMotion.new()
	ev.position = pos
	ev.global_position = pos
	ev.relative = pos - _last
	_last = pos
	ev.button_mask = MOUSE_BUTTON_MASK_LEFT if held else 0
	root.push_input(ev)


func click(pos: Vector2, button: int = MOUSE_BUTTON_LEFT, ctrl: bool = false, shift: bool = false) -> void:
	move(pos)
	mouse(pos, button, true, false, ctrl, shift)
	await frames(1)
	mouse(pos, button, false, false, ctrl, shift)
	await frames(2)


func key(code: Key, ctrl: bool = false, shift: bool = false, alt: bool = false, unicode: int = 0) -> void:
	for pressed in [true, false]:
		var ev := InputEventKey.new()
		ev.keycode = code
		ev.physical_keycode = code
		ev.unicode = unicode if pressed else 0
		ev.pressed = pressed
		ev.ctrl_pressed = ctrl
		ev.shift_pressed = shift
		ev.alt_pressed = alt
		root.push_input(ev)
	await frames(2)


func type(text: String) -> void:
	for ch in text:
		await key(KEY_NONE, false, false, false, ch.unicode_at(0))


## Centre of a row's name cell, in window coordinates.
func row(name: String) -> Vector2:
	var it: TreeItem = ex._list.get_root().get_first_child()
	while it:
		if it.get_text(0) == name:
			var r: Rect2 = ex._list.get_item_area_rect(it, 0)
			return ex._list.global_position + r.position + Vector2(60, r.size.y / 2) - Vector2(0, ex._list.get_scroll().y)
		it = it.get_next()
	return Vector2(-1, -1)


func place(name: String) -> Vector2:
	var it: TreeItem = ex._places.get_root().get_first_child()
	while it:
		if it.get_text(0) == name:
			var r: Rect2 = ex._places.get_item_area_rect(it, 0)
			return ex._places.global_position + r.get_center()
		it = it.get_next()
	return Vector2(-1, -1)


func tab_count() -> int:
	return ex._tab_strip.tab_count() if ex._tab_strip else ex._tab_bar.tab_count


## Centre of a tab, in window coordinates.
func tab_centre(index: int) -> Vector2:
	if ex._tab_strip:
		return ex._tab_strip.tab_rect(index).get_center() - Vector2(20, 0)
	return ex._tab_bar.global_position + ex._tab_bar.get_tab_rect(index).get_center()


func sel() -> Array:
	return ex._selected_names()


func exists(box: String, rel: String) -> bool:
	var p := box.path_join(rel)
	return DirAccess.dir_exists_absolute(p) or FileAccess.file_exists(p)


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var box: String = args[0].replace("\\", "/")
	# Only ever work in a folder that is new or empty.
	var existing := DirAccess.open(box)
	if existing != null and (not existing.get_files().is_empty() or not existing.get_directories().is_empty()):
		print("ABORT  the sandbox folder is not empty: " + box)
		quit(2)
		return
	if args.size() > 1 and not args[1].begins_with("--"):
		shots = args[1].replace("\\", "/")
	DirAccess.make_dir_recursive_absolute(box.path_join("Alpha"))
	DirAccess.make_dir_recursive_absolute(box.path_join("beta"))
	for f in [["notes.txt", 10], ["apple.md", 200], ["zebra.txt", 3000]]:
		FileAccess.open(box.path_join(f[0]), FileAccess.WRITE).store_string("x".repeat(f[1]))
	var img := Image.create(320, 200, false, Image.FORMAT_RGB8)
	img.fill(Color("3a7bd5"))
	img.save_png(box.path_join("picture.png"))

	ex = load("res://explorer/explorer.tscn").instantiate()
	ex._use_prefs = false
	ex._use_system_clipboard = false
	root.add_child(ex)
	await frames(5)
	ex._go(box)
	await frames(5)

	# The window's own frame (Windows only)
	if ex._chrome:
		await frames(3)
		check("the window draws its own frame", root.borderless)
		check("Windows handles the title bar strip", ex._chrome.native)
		var drag: Control = ex._chrome._drag
		check("the title bar has an empty stretch to drag", is_instance_valid(drag) and drag.size.x > 100 and drag.global_position.y < 24)
		if ex._win:
			var buttons: Control = ex._chrome._buttons
			check("window buttons sit in the top-right corner", is_instance_valid(buttons) and absf(buttons.global_position.x + buttons.size.x - root.size.x) < 1 and buttons.global_position.y == 0)
			check("tabs share the title bar row", absf(ex._tab_row.global_position.y - buttons.global_position.y) < 12 and ex._tab_row.global_position.x + ex._tab_row.size.x <= drag.global_position.x + 1)

	# Mouse selection
	await click(row("apple.md"))
	check("click selects a row", sel() == ["apple.md"])
	await click(row("zebra.txt"), MOUSE_BUTTON_LEFT, true)
	check("ctrl+click adds to the selection", sel() == ["apple.md", "zebra.txt"])
	await click(row("Alpha"))
	await click(row("apple.md"), MOUSE_BUTTON_LEFT, false, true)
	check("shift+click selects a range", sel() == ["Alpha", "beta", "apple.md"])
	check("status shows the selection", ex._selection.text.begins_with("3 items selected"))

	# Context menu
	await click(row("notes.txt"), MOUSE_BUTTON_RIGHT)
	check("right-click selects the row and opens the menu", ex._context.visible and sel() == ["notes.txt"])
	var labels := []
	for i in ex._context.item_count:
		labels.append(ex._context.get_item_text(i))
	check("a deep path does not push the window wider", ex._root.get_combined_minimum_size().x <= root.size.x and ex._search_field.global_position.x + ex._search_field.size.x <= root.size.x)
	check("item menu has the file actions", "Cut" in labels and "Rename" in labels and "Delete permanently" in labels)
	await shot("menu_item")
	ex._context.hide()
	var empty: Vector2 = ex._list.global_position + Vector2(300, ex._list.size.y * 0.6)
	move(empty)
	mouse(empty, MOUSE_BUTTON_RIGHT, true)
	await frames(1)
	mouse(empty, MOUSE_BUTTON_RIGHT, false)
	await frames(2)
	check("right-click on empty space opens the folder menu", ex._context.visible and ex._context.get_item_text(0) == "New folder" and sel().is_empty())
	await shot("menu_empty")
	# Pick "New folder" through the menu itself.
	ex._context.hide()
	ex._context.id_pressed.emit(ex.M.NEW_FOLDER)
	await frames(4)
	check("new folder starts renaming", ex._rename_popup.visible and ex._rename_edit.text == "New folder")
	await shot("rename")
	ex._rename_edit.text = "Gamma"
	await key(KEY_ENTER)
	check("typing a name and Enter renames", exists(box, "Gamma") and not exists(box, "New folder") and sel() == ["Gamma"])

	# Keyboard
	await click(row("apple.md"))
	await key(KEY_F2)
	check("F2 opens rename with the name stem selected", ex._rename_popup.visible and ex._rename_edit.get_selected_text() == "apple")
	await key(KEY_ESCAPE)
	await frames(3)
	check("Escape cancels rename", not ex._rename_popup.visible and exists(box, "apple.md"))

	await click(row("apple.md"))
	await key(KEY_C, true)
	check("Ctrl+C copies", ex._clip.size() == 1)
	await click(row("Alpha"))
	mouse(row("Alpha"), MOUSE_BUTTON_LEFT, true, true)
	await frames(1)
	mouse(row("Alpha"), MOUSE_BUTTON_LEFT, false)
	await frames(4)
	check("double-click opens a folder", ex._path.ends_with("/Alpha"))
	await key(KEY_V, true)
	ex._finish_job()
	await frames(3)
	check("Ctrl+V pastes", exists(box, "Alpha/apple.md") and sel() == ["apple.md"])
	await key(KEY_LEFT, false, false, true)
	check("Alt+Left goes back", ex._path == box)
	await key(KEY_RIGHT, false, false, true)
	check("Alt+Right goes forward", ex._path.ends_with("/Alpha"))
	await key(KEY_BACKSPACE)
	check("Backspace goes up and selects where you were", ex._path == box and sel() == ["Alpha"])
	await key(KEY_ENTER)
	check("Enter opens the selection", ex._path.ends_with("/Alpha"))
	ex._go(box)
	await frames(3)
	await key(KEY_A, true)
	check("Ctrl+A selects everything", ex._path == box and sel().size() == ex._shown.size())

	await click(row("zebra.txt"))
	await guard(box, ["zebra.txt"])
	await key(KEY_DELETE)
	check("Delete asks before moving to the bin", ex._confirm.visible and ex._confirm.dialog_text.contains("zebra.txt"))
	await shot("confirm")
	ex._confirm.hide()
	await guard(box, ["zebra.txt"])
	await key(KEY_DELETE, false, true)
	check("Shift+Delete asks about permanent deletion", ex._confirm.visible and ex._confirm.dialog_text.contains("Permanently"))
	await guard(box, ["zebra.txt"])
	if not ex._confirm.dialog_text.contains("\"zebra.txt\""):
		print("ABORT  the delete dialog is not about zebra.txt")
		quit(2)
		return
	ex._confirm.get_ok_button().pressed.emit()
	ex._confirm.hide()
	ex._finish_job()
	await frames(3)
	check("confirming deletes the file", not exists(box, "zebra.txt"))

	# Address bar
	await key(KEY_L, true)
	await frames(3)
	var edit: LineEdit = null
	for c in ex._crumb_host.get_children():
		if c is LineEdit and not c.is_queued_for_deletion():
			edit = c
	check("Ctrl+L turns the breadcrumb into a text box", edit != null and edit.has_focus())
	if edit:
		edit.text = box.path_join("beta")
		await key(KEY_ENTER)
		await frames(3)
	check("typing a path and Enter goes there", ex._path.ends_with("/beta"))
	await frames(6)  # the breadcrumb scrolls to its end a frame after it is rebuilt
	var crumb: Button = null
	for c in ex._crumb_host.get_children():
		if c is Button and c.text == box.get_file() and not c.is_queued_for_deletion():
			crumb = c
	if crumb:
		await click(crumb.global_position + crumb.size / 2)
	check("clicking a breadcrumb goes to that folder", ex._path == box)

	# Sorting, search, sidebar, tabs
	var header := Vector2(ex._list.global_position.x + ex._list.size.x - 40, ex._list.global_position.y + 10)
	await click(header)
	await frames(3)
	check("clicking a column header sorts by it", ex._sort_column == 3 and ex._sort_ascending)
	await click(Vector2(ex._list.global_position.x + ex._list.size.x - 40, ex._list.global_position.y + 10))
	await frames(3)
	check("clicking it again reverses the order", ex._sort_column == 3 and not ex._sort_ascending)
	ex._sort_column = 0
	ex._sort_ascending = true
	ex._build()
	await frames(3)

	await key(KEY_F, true)
	check("Ctrl+F focuses search", ex._search_field.has_focus())
	await type("pic")
	check("typing filters the list", ex._shown.size() == 1 and ex._shown[0].name == "picture.png")
	ex._search_field.text = ""
	ex._on_filter("")
	ex._search_field.release_focus()

	# Drag and drop
	ex._list.deselect_all()
	if ex._path != box:
		print("ABORT  not in the sandbox before drag and drop")
		quit(2)
		return
	var from := row("notes.txt")
	var to := row("beta")
	move(from)
	mouse(from, MOUSE_BUTTON_LEFT, true)
	await frames(2)
	for i in 12:
		move(from.lerp(to, (i + 1) / 12.0), true)
		await frames(1)
	check("dragging a row starts a drag", root.gui_is_dragging())
	# Godot delivers a drop at the real cursor position, which a test can't
	# place without moving the user's mouse, so the drop itself is called directly.
	var data: Variant = root.gui_get_drag_data()
	var at: Vector2 = to - ex._list.global_position
	mouse(to, MOUSE_BUTTON_LEFT, false)
	await frames(2)
	root.gui_cancel_drag()
	check("a folder row accepts the dragged file", ex._path == box and ex._can_drop(at, data, ex._list))
	check("a file row does not", not ex._can_drop(row("apple.md") - ex._list.global_position, data, ex._list))
	if ex._path == box and ex._can_drop(at, data, ex._list):
		ex._drop(at, data, ex._list)
	ex._finish_job()
	await frames(3)
	check("dropping on a folder moves the file into it", exists(box, "beta/notes.txt") and not exists(box, "notes.txt"))

	await key(KEY_T, true)
	await frames(4)
	check("Ctrl+T opens a tab", ex._tabs.size() == 2 and tab_count() == 2)
	await click(place("This PC" if ex._win else "Home"))
	await frames(3)
	check("clicking a sidebar place goes there", ex._path == ("" if ex._win else ex.FS.home()))
	await shot("tabs")
	await click(tab_centre(0))
	await frames(3)
	check("clicking a tab switches to it", ex._tab == 0 and ex._path == box)
	await key(KEY_W, true)
	await frames(4)
	check("Ctrl+W closes the tab", ex._tabs.size() == 1 and tab_count() == 1)

	# Tabs behave like Explorer's and a browser's.
	ex._go(box)
	await frames(3)
	move(row("Alpha"))
	mouse(row("Alpha"), MOUSE_BUTTON_MIDDLE, true)
	await frames(1)
	mouse(row("Alpha"), MOUSE_BUTTON_MIDDLE, false)
	await frames(4)
	check("middle-click opens a folder in a background tab", ex._tabs.size() == 2 and tab_count() == 2 and ex._tab == 0 and ex._path == box and ex._tabs[1].path.ends_with("/Alpha"))
	await key(KEY_TAB, true)
	check("Ctrl+Tab goes to the next tab", ex._tab == 1 and ex._path.ends_with("/Alpha"))
	await key(KEY_TAB, true, true)
	check("Ctrl+Shift+Tab goes back", ex._tab == 0 and ex._path == box)
	await key(KEY_T, true)
	await frames(4)
	check("Ctrl+T opens Home in front", ex._tabs.size() == 3 and ex._tab == 2 and ex._path == ex.FS.home())
	await key(KEY_1, true)
	check("Ctrl+1 picks the first tab", ex._tab == 0 and ex._path == box)
	await key(KEY_9, true)
	check("Ctrl+9 picks the last tab", ex._tab == 2)
	await key(KEY_1, true)
	if ex._tab_strip:
		# Drag the first tab to the end.
		var start := tab_centre(0)
		var finish := tab_centre(2)
		move(start)
		mouse(start, MOUSE_BUTTON_LEFT, true)
		await frames(2)
		for i in 10:
			move(start.lerp(finish, (i + 1) / 10.0), true)
			await frames(1)
		mouse(finish, MOUSE_BUTTON_LEFT, false)
		await frames(3)
		check("dragging a tab reorders the strip", ex._tab == 2 and ex._path == box and ex._tabs[2].path == box and ex._tabs[0].path.ends_with("/Alpha"))
		await click(tab_centre(0), MOUSE_BUTTON_RIGHT)
		await frames(3)
		check("right-click on a tab opens its menu", ex._context.visible and ex._context.get_item_text(1) == "Close other tabs")
		await shot("tab_menu")
		ex._context.hide()
		ex._context.id_pressed.emit(ex.M.TAB_CLOSE_OTHERS)
		await frames(4)
		check("close other tabs keeps the clicked one", ex._tabs.size() == 1 and tab_count() == 1 and ex._path.ends_with("/Alpha"))
		ex._go(box)
		await frames(3)
	else:
		ex._keep_tabs(0, 0)
		await frames(4)
		ex._go(box)
		await frames(3)

	# Undo and Properties from the keyboard.
	ex._undo_stack.clear()
	ex._select_names(["Gamma"])
	await guard(box, ["Gamma"])
	ex._rename(ex._selected(), "Delta")
	await frames(2)
	await key(KEY_Z, true)
	await frames(2)
	check("Ctrl+Z undoes a rename", exists(box, "Gamma") and not exists(box, "Delta"))
	await key(KEY_Y, true)
	await frames(2)
	check("Ctrl+Y redoes it", exists(box, "Delta") and not exists(box, "Gamma"))
	await key(KEY_Z, true)
	await frames(2)
	await key(KEY_Z, true, true)
	await frames(2)
	check("Ctrl+Shift+Z redoes it too", exists(box, "Delta") and not exists(box, "Gamma"))
	await key(KEY_Z, true)
	await frames(2)
	# A folder, so that a stray Enter could only step into it, never launch a file.
	await click(row("Alpha"))
	await key(KEY_ENTER, false, false, true)
	await frames(6)
	check("Alt+Enter opens Properties", ex._props.visible and ex._props.title == "Alpha Properties" and ex._path == box)
	await shot("properties")
	ex._props.hide()
	await frames(2)

	# Tearing a tab out and docking it. The drag reads the real cursor, so it
	# is stepped by hand here with made-up cursor positions.
	if ex._tab_strip:
		ex._new_tab(box.path_join("Alpha"), true)
		await frames(4)
		var win: Window = ex.get_window()
		var torn: Array = ex._tear_out(1, 60.0, win.position + Vector2i(700, 300))
		var second: Node = torn[0]
		var drag: Node = ex.TabDrag.begin(second, torn[1])
		drag.set_process(false)
		await frames(8)
		check("pulling a tab out gives it a window", second != ex and second._tabs.size() == 1 and second._path.ends_with("/Alpha") and ex._tabs.size() == 1 and second.get_window() != win)
		check("the new window has the same frame", (second._chrome != null) == (ex._chrome != null) and (second._chrome == null or second._chrome.native == ex._chrome.native) and not second.get_window().is_embedded())
		for i in 3:
			drag.step(win.position + Vector2i(900, 400), true)
			await frames(4)
		check("the new window is the size of the one it left", Vector2(second.get_window().size - win.size).length() < 6.0)
		var want: Vector2i = win.position + Vector2i(900, 400) - torn[1]
		check("the new window follows the cursor", Vector2(DisplayServer.window_get_position(second.get_window().get_window_id()) - want).length() < 3.0)
		if shots != "":
			await RenderingServer.frame_post_draw
			second.get_window().get_texture().get_image().save_png(shots.path_join("torn.png"))
		drag.step(win.position + Vector2i(tab_centre(0)) + Vector2i(200, 0), true)
		await frames(8)
		check("held over another window's tabs, it joins them", ex._tabs.size() == 2 and ex._tab == 1 and ex._path.ends_with("/Alpha") and not is_instance_valid(second) and get_nodes_in_group("explorers").size() == 1)
		for i in 6:
			drag.step(win.position + Vector2i(tab_centre(0)) - Vector2i(40, 0), true)
			await frames(2)
		check("and carries on along the strip", ex._tab == 0 and ex._tabs[0].path.ends_with("/Alpha") and ex._path.ends_with("/Alpha"))
		drag.step(win.position + Vector2i(tab_centre(0)) + Vector2i(0, 220), true)
		await frames(8)
		check("pulled down again, it leaves again", ex._tabs.size() == 1 and ex._path == box and get_nodes_in_group("explorers").size() == 2)
		drag.step(win.position + Vector2i(600, 420), false)
		await frames(4)
		check("letting go leaves it as a window", not is_instance_valid(drag) and get_nodes_in_group("explorers").size() == 2)
		var third: Node = get_nodes_in_group("explorers").filter(func(e: Node) -> bool: return e != ex)[0]
		var whole: Array = third._tear_out(0, 60.0, third.get_window().position + Vector2i(80, 24))
		check("a window with one tab is dragged whole", whole[0] == third and whole[1] == Vector2i(80, 24))
		drag = ex.TabDrag.begin(third, whole[1])
		drag.set_process(false)
		drag.step(win.position + Vector2i(tab_centre(0)), true)
		await frames(8)
		drag.step(win.position + Vector2i(tab_centre(0)), false)
		await frames(4)
		check("and joins another window when dropped on its tabs", ex._tabs.size() == 2 and not is_instance_valid(third) and get_nodes_in_group("explorers").size() == 1)
		ex._move_tab_to_window(ex._tab)
		await frames(8)
		var fourth: Node = get_nodes_in_group("explorers").filter(func(e: Node) -> bool: return e != ex)[0]
		fourth._close_window()
		await frames(4)
		check("closing the other window leaves this one", not is_instance_valid(fourth) and ex._tabs.size() == 1 and win.visible)
		ex._go(box)
		await frames(3)

	if ex._tab_strip:
		await key(KEY_T, true)
		await frames(4)
		var x_button: Rect2 = ex._tab_strip.tab_rect(1)
		await click(Vector2(x_button.end.x - 18, x_button.get_center().y))
		await frames(4)
		check("a tab's close button closes it", ex._tabs.size() == 1 and tab_count() == 1)

	# Icon view with a real thumbnail, and the preview pane
	ex._go(box)
	ex._show_preview = true
	ex._set_view("icons")
	await frames(30)
	var index := -1
	for i in ex._grid.item_count:
		if ex._grid.get_item_text(i) == "picture.png":
			index = i
	check("icon view shows a thumbnail for an image", index >= 0 and ex._grid.get_item_icon(index) is ImageTexture)
	var cell: Rect2 = ex._grid.get_item_rect(index)
	await click(ex._grid.global_position + cell.get_center())
	check("clicking an icon selects it", sel() == ["picture.png"])
	var facts := ""
	for l in ex._preview_host.find_children("*", "Label", true, false):
		facts += l.text + "|"
	check("preview shows the image size", facts.contains("320 × 200"))
	await key(KEY_F2)
	check("F2 renames in icon view", ex._rename_popup.visible)
	check("the rename box sits on the icon", cell.grow(40).has_point(Vector2(ex._rename_popup.position) - ex._grid.global_position + Vector2(20, 20)))
	await shot("icons")
	ex._rename_popup.hide()

	# The first window can't close while another is open (the app lives in
	# it), so it takes the other one's place and that one closes.
	ex._set_view("details")
	ex._new_tab(box.path_join("Alpha"), true)
	await frames(3)
	var last: Node = ex._move_tab_to_window(1)
	await frames(8)
	# Dragging files out of the window. No real drag into other programs is
	# started here: this checks that the drag is handed over when it leaves,
	# and what a drop on another of the app's windows does.
	ex._use_native_drag = false
	ex._go(box)
	await frames(3)
	var loose := ""
	for e in ex._shown:
		if not e.dir and e.size > 0:
			loose = e.name
			break
	var grab := row(loose)
	await click(grab)
	mouse(grab)
	await frames(1)
	for i in 12:
		move(grab.lerp(Vector2(-40, grab.y), (i + 1) / 12.0), true)
		await frames(1)
	check("a file drag that leaves the window is handed over", ex._dragged_out == PackedStringArray([box.path_join(loose)]) and not root.gui_is_dragging() and ex._drag_files.is_empty())
	mouse(Vector2(-40, grab.y), MOUSE_BUTTON_LEFT, false)
	await frames(2)
	ex._on_os_drop(PackedStringArray([box.path_join(loose)]))
	check("dropped back on its own window, nothing happens", ex._job == null and exists(box, loose) and not exists(box, loose.get_basename() + " - Copy." + loose.get_extension()))
	ex._dragged_until = Time.get_ticks_msec() + 1500
	last._on_os_drop(PackedStringArray([box.path_join(loose).replace("/", "\\")]))
	last._finish_job()
	# Nothing is overwritten, so it may land under a new name.
	var landed: String = last._undo_stack.back().pairs[0][1]
	check("dropped on another of the app's windows, it moves there", landed.begins_with(box.path_join("Alpha/")) and FS.exists(landed) and not exists(box, loose))
	last._undo()
	last._finish_job()
	check("and that move can be undone", exists(box, loose) and not FS.exists(landed))
	last._on_os_drop(PackedStringArray([box.path_join(loose)]))
	last._finish_job()
	var copied: String = last._undo_stack.back().paths[0]
	check("files from other programs are still copied in", exists(box, loose) and FS.exists(copied) and copied.begins_with(box.path_join("Alpha/")))
	last._run_job("delete", PackedStringArray([copied]))
	last._finish_job()
	await frames(2)
	var last_id: int = last.get_window().get_window_id()
	var where := Rect2i(DisplayServer.window_get_position(last_id), DisplayServer.window_get_size(last_id))
	ex._close_window()
	await frames(8)
	var now := Rect2i(DisplayServer.window_get_position(0), DisplayServer.window_get_size(0))
	check("closing the first window leaves the other's tabs open", not is_instance_valid(last) and ex._tabs.size() == 1 and ex._path.ends_with("/Alpha") and get_nodes_in_group("explorers") == [ex])
	check("in the place where the other window was", Vector2(now.position - where.position).length() < 3.0 and Vector2(now.size - where.size).length() < 3.0)

	ex.queue_free()
	await frames(2)
	print("%d failed" % _fails)
	quit(1 if _fails > 0 else 0)
