extends SceneTree
## Drives the Text Editor with simulated mouse and keyboard input in a real
## window. Files are written only inside the sandbox folder given.
##   godot --path . --script tools/test_editor.gd -- <empty sandbox dir> [--theme=<id>] [--os=mac|win] [--shots=<dir>]

const Look := preload("res://apps/look.gd")
const Editor := preload("res://apps/editor/editor.gd")
const TextFile := preload("res://apps/editor/text_file.gd")
const Syntax := preload("res://apps/editor/syntax.gd")

var _fails := 0
var box := ""
var shots := ""
var ed: Editor


func check(what: String, ok: bool, got: Variant = null) -> void:
	print(("PASS  " if ok else "FAIL  ") + what + ("" if ok or got == null else "   (got %s)" % [got]))
	if not ok:
		_fails += 1


func frames(n: int = 3) -> void:
	for i in n:
		await process_frame


func shot(name: String) -> void:
	if shots == "":
		return
	await frames(4)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(shots.path_join(name + ".png"))


func click(control: Control) -> void:
	var at := control.get_global_rect().get_center()
	var motion := InputEventMouseMotion.new()
	motion.position = at
	motion.global_position = at
	root.push_input(motion)
	for pressed in [true, false]:
		var ev := InputEventMouseButton.new()
		ev.position = at
		ev.global_position = at
		ev.button_index = MOUSE_BUTTON_LEFT
		ev.pressed = pressed
		ev.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
		root.push_input(ev)
		await frames(1)
	await frames(2)


func key(code: Key, unicode: int = 0, ctrl: bool = false, shift: bool = false, alt: bool = false) -> void:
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
	for c in text:
		await key(KEY_NONE, c.unicode_at(0))


func write(name: String, bytes: PackedByteArray) -> String:
	var path := box.path_join(name)
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_buffer(bytes)
	f.close()
	return path


func text() -> String:
	return ed.doc().edit.text


func titles() -> Array:
	return ed._tab_titles()


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--theme="):
			Look.set_theme_id(a.get_slice("=", 1))
			Look.win = Look.own_layout(Look.family)
		elif a.begins_with("--os="):
			Look.win = a.get_slice("=", 1) == "win"
		elif a.begins_with("--shots="):
			shots = a.get_slice("=", 1)
			DirAccess.make_dir_recursive_absolute(shots)
		elif not a.begins_with("--"):
			box = a.replace("\\", "/")
	Look.persist = false
	Look._started = true
	_run.call_deferred()


func _run() -> void:
	var dir := DirAccess.open(box)
	if box == "" or dir == null or not (dir.get_files().is_empty() and dir.get_directories().is_empty()):
		print("ABORT  give an empty folder to work in")
		quit(2)
		return
	_files()
	await _editing()
	await _finding()
	await _saving()
	await _tabs_and_looks()
	_session()
	print("%d failed" % _fails)
	quit(1 if _fails > 0 else 0)


## Encodings and line endings, without the window.
func _files() -> void:
	var sample := "héllo wörld\nsecond line ✓\n"
	for e in TextFile.ENCODINGS:
		if e[0] == "latin1":
			continue
		for crlf in [false, true]:
			var back := TextFile.decode(TextFile.encode(sample, e[0], crlf).bytes)
			check("%s %s comes back the same" % [e[1], "CRLF" if crlf else "LF"], back.get("text") == sample and back.encoding == e[0] and back.crlf == crlf, back)
	var latin := TextFile.encode("café\n", "latin1", false)
	check("Latin-1 writes one byte a character", latin.bytes.size() == 5 and latin.encoding == "latin1", latin)
	var read := TextFile.decode(latin.bytes)
	check("bytes that aren't UTF-8 are read as Latin-1", read.get("text") == "café\n" and read.encoding == "latin1", read)
	check("text Latin-1 can't hold is saved as UTF-8", TextFile.encode("✓", "latin1", false).encoding == "utf8")
	check("a file with zero bytes is refused", TextFile.decode(PackedByteArray([80, 75, 3, 4, 0, 0, 1])).has("error"))
	check("an empty file is fine", TextFile.decode(PackedByteArray()).get("text") == "")
	check("old Mac line ends are read", TextFile.decode("a\rb".to_utf8_buffer()).get("text") == "a\nb")
	check("a missing file gives an error", TextFile.read(box.path_join("nope.txt")).has("error"))
	check("code files are for the editor", Editor.handles("C:/x/main.gd") and Editor.handles("notes.TXT") and Editor.handles(".gitignore"))
	check("pictures are not", not Editor.handles("photo.png") and not Editor.handles("archive.zip"))
	check("languages are named", Syntax.language("a.py") == "Python" and Syntax.language("a.txt") == "Plain text")


func _editing() -> void:
	ed = Editor.new()
	ed.hosted = true
	root.add_child(ed)
	await frames(8)
	check("starts with one empty tab", ed.docs.size() == 1 and titles() == ["Untitled"] and not ed.doc().dirty(), titles())
	check("the text box has the keyboard", ed.doc().edit.has_focus())
	await type("hello world")
	check("typing goes into the document", text() == "hello world", text())
	check("the tab shows it is unsaved", titles() == ["• Untitled"], titles())
	check("the status bar shows the caret", ed._position.text == "Ln 1, Col 12", ed._position.text)
	await create_timer(0.35).timeout
	check("and the length", ed._length.text == "11 characters", ed._length.text)
	await key(KEY_Z, 0, true)
	check("Ctrl+Z undoes", text() != "hello world", text())
	ed.doc().edit.text = "hello world"
	var a := box.path_join("a.txt")
	check("saving to a file works", ed.save_to(a) and FileAccess.file_exists(a))
	check("the tab takes the file's name", titles() == ["a.txt"] and not ed.doc().dirty(), titles())
	check("the file holds the text", FileAccess.get_file_as_string(a) == "hello world")
	await key(KEY_N, 0, true)
	await frames(6)
	check("Ctrl+N adds a tab and shows it", ed.docs.size() == 2 and ed.current == 1 and titles()[1] == "Untitled", titles())
	check("only the shown document is visible", ed.docs[1].edit.visible and not ed.docs[0].edit.visible)
	var code := write("demo.gd", "extends Node\n# A comment\nfunc go() -> int:\n\treturn 42\n\nvar theme := \"theme\"\nvar Theme2 := 1\n".to_utf8_buffer())
	check("opening a file takes over the empty tab", ed.open_file(code) and ed.docs.size() == 2 and titles()[1] == "demo.gd", titles())
	await frames(6)
	check("its language is recognised", ed._language.text == "GDScript" and ed.doc().edit.syntax_highlighter != null, ed._language.text)
	check("its line endings and encoding are shown", ed._ends.text == "Unix (LF)" and ed._encoding.text == "UTF-8", [ed._ends.text, ed._encoding.text])
	check("opening it again shows the same tab", ed.open_file(code) and ed.docs.size() == 2)
	await key(KEY_TAB, 0, true)
	check("Ctrl+Tab goes to the next tab", ed.current == 0, ed.current)
	await key(KEY_TAB, 0, true, true)
	check("Ctrl+Shift+Tab goes back", ed.current == 1, ed.current)
	var zip := write("data.bin", PackedByteArray([1, 0, 2, 0, 0, 9]))
	check("a file that isn't text is not opened", not ed.open_file(zip) and ed.docs.size() == 2)
	await frames(3)
	check("and a message says why", ed._alert != null and ed._alert.visible and ed._alert.dialog_text.contains("text file"))
	ed._alert.hide()
	await frames(3)
	await shot("editor")


func _finding() -> void:
	ed.doc().edit.set_caret_line(0)
	ed.doc().edit.set_caret_column(0)
	await key(KEY_F, 0, true)
	await frames(4)
	check("Ctrl+F opens the find bar with the keyboard in it", ed.find_open and ed._find_bar.visible and ed._find_field.has_focus())
	await type("theme")
	check("matches are counted as you type", ed.hits.size() == 3 and ed._find_count.text == "3 results", [ed.hits.size(), ed._find_count.text])
	await key(KEY_ENTER)
	check("Enter selects the first", ed.doc().edit.get_selected_text() == "theme" and ed._find_count.text == "1 of 3", ed._find_count.text)
	await key(KEY_F3)
	await key(KEY_F3)
	check("F3 steps on", ed._find_count.text == "3 of 3" and ed.doc().edit.get_selected_text() == "Theme", ed._find_count.text)
	await key(KEY_F3)
	check("and round to the top", ed._find_count.text == "1 of 3", ed._find_count.text)
	await key(KEY_F3, 0, false, true)
	check("Shift+F3 steps back", ed._find_count.text == "3 of 3", ed._find_count.text)
	var toggles: Array = ed._find_bar.find_children("*", "Button", true, false).filter(func(b: Button) -> bool: return b.toggle_mode)
	await click(toggles[0])
	check("Match case narrows it", ed.match_case and ed.hits.size() == 2, ed.hits.size())
	await click(toggles[1])
	check("Whole words narrows it too", ed.whole_word and ed.hits.size() == 2, ed.hits.size())
	await click(toggles[0])
	check("whole words without case leaves Theme2 out", ed.hits.size() == 2, ed.hits.size())
	await click(toggles[1])
	check("back to all three", ed.hits.size() == 3, ed.hits.size())
	await key(KEY_H, 0, true)
	await frames(6)
	check("Ctrl+H shows the replace row", ed.replace_open and ed._replace_row.visible)
	ed._replace_field.text = "look"
	ed.replacement = "look"
	ed.doc().edit.set_caret_line(0)
	ed.doc().edit.set_caret_column(0)
	ed.doc().edit.deselect()
	ed.find_step(1)
	var buttons: Array = ed._replace_row.find_children("*", "Button", true, false)
	await click(buttons[0])
	check("Replace changes the selected match", text().contains("var look := \"theme\"") and ed.hits.size() == 2, text())
	check("and moves to the next", ed.doc().edit.get_selected_text() == "theme", ed.doc().edit.get_selected_text())
	await click(buttons[1])
	check("Replace all changes the rest", text().contains("var look := \"look\"") and text().contains("var look2") and ed.hits.is_empty(), text())
	check("with nothing left to find", ed._find_count.text == "No results", ed._find_count.text)
	ed.doc().edit.undo()
	check("Replace all is one step to undo", text().contains("\"theme\"") and text().contains("Theme2"), text())
	ed.doc().edit.undo()
	await shot("find")
	await key(KEY_ESCAPE)
	check("Esc closes the find bar and returns to the text", not ed.find_open and not ed._find_bar.visible and ed.doc().edit.has_focus())
	ed.go_to_line(4)
	await frames(2)
	check("going to a line moves the caret", ed.doc().edit.get_caret_line() == 3 and ed._position.text == "Ln 4, Col 1", ed._position.text)
	await key(KEY_G, 0, true)
	await frames(3)
	check("Ctrl+G asks for a line", ed._go_to != null and ed._go_to.visible and ed._go_to_line.max_value == ed.doc().edit.get_line_count())
	ed._go_to.hide()
	await frames(3)


func _saving() -> void:
	var size_before: int = ed.doc().edit.get_theme_font_size("font_size")
	await key(KEY_EQUAL, 0, true)
	check("Ctrl+= zooms in", ed.zoom == 110 and ed.doc().edit.get_theme_font_size("font_size") > size_before and ed._zoom_button.text == "110%", ed.zoom)
	await click(ed._zoom_button)
	check("clicking the zoom returns to actual size", ed.zoom == 100 and ed.doc().edit.get_theme_font_size("font_size") == size_before, ed.zoom)
	await key(KEY_Z, 0, false, false, true)
	await frames(6)
	check("Alt+Z turns word wrap on", ed.wrap and ed.doc().edit.wrap_mode == TextEdit.LINE_WRAPPING_BOUNDARY)
	ed.option_changed("numbers", false)
	await frames(6)
	check("line numbers can be turned off", not ed.doc().edit.gutters_draw_line_numbers)
	ed.option_changed("numbers", true)
	ed.option_changed("wrap", false)
	await frames(6)
	check("the document survives the window being redrawn", text().begins_with("extends Node") and ed.doc().edit.has_redo())
	# Line endings and encoding.
	ed.set_line_ends(true)
	check("changing the line endings counts as a change", ed.doc().dirty() and titles()[1] == "• demo.gd", titles())
	await key(KEY_S, 0, true)
	await frames(4)
	var raw := FileAccess.get_file_as_bytes(ed.doc().path)
	check("Ctrl+S saves with the new line endings", not ed.doc().dirty() and raw.get_string_from_utf8().contains("extends Node\r\n"))
	ed.set_encoding("utf16le")
	ed.save()
	raw = FileAccess.get_file_as_bytes(ed.doc().path)
	check("and in another encoding", raw[0] == 0xFF and raw[1] == 0xFE and ed._encoding.text == "UTF-16 LE", ed._encoding.text)
	var kept := text()
	ed.reload()
	check("which reads back the same", text() == kept and ed.doc().encoding == "utf16le" and ed.doc().crlf)
	# Changed by another program.
	write("demo.gd", "changed elsewhere\n".to_utf8_buffer())
	ed.doc().stamp -= 5
	ed.check_disk()
	check("a file changed on disk is read again", text() == "changed elsewhere\n" and not ed.doc().dirty(), text())
	await frames(3)
	await type("x")
	write("demo.gd", "changed again\n".to_utf8_buffer())
	ed.doc().stamp -= 5
	ed.check_disk()
	check("but not over unsaved changes", text().contains("x") and not text().contains("again") and ed.doc().dirty(), text())


func _tabs_and_looks() -> void:
	ed.close_tab(1)
	await frames(4)
	check("closing an unsaved tab asks first", ed.docs.size() == 2 and ed._ask != null and ed._ask.visible and ed._ask.dialog_text.contains("demo.gd"))
	ed._ask.custom_action.emit(&"discard")
	await frames(6)
	check("Don't save closes it", ed.docs.size() == 1 and titles() == ["a.txt"], titles())
	check("the file keeps what was saved", FileAccess.get_file_as_string(box.path_join("demo.gd")) == "changed again\n")
	ed.new_doc()
	ed.new_doc()
	await frames(6)
	check("new tabs are numbered", titles() == ["a.txt", "Untitled", "Untitled 2"], titles())
	ed._move_tab(2, 0)
	await frames(6)
	check("a tab can be moved, and stays the one shown", titles() == ["Untitled 2", "a.txt", "Untitled"] and ed.current == 0, [titles(), ed.current])
	ed.close_tab(2)
	await frames(6)
	check("an empty tab closes without asking", ed.docs.size() == 2 and (ed._ask == null or not ed._ask.visible))
	ed.switch_tab(1)
	await frames(3)
	ed.doc().edit.set_caret_column(0)
	await type("!")
	var shown: Theme = ed.theme
	var was_win: bool = Look.win
	Look.set_theme_id("material_dark" if Look.theme_id() != "material_dark" else "fluent_light")
	Look.win = not was_win
	Look.announce(self)
	await frames(10)
	check("the editor follows a change of theme and layout", ed.theme != shown and ed.win != was_win)
	check("with its documents and their history intact", ed.docs.size() == 2 and text().begins_with("!") and ed.doc().edit.has_undo() and ed.doc().dirty(), text())
	check("the other layout's tabs are in place", (ed._tab_strip != null) == Look.win and (ed._tab_bar != null) != Look.win)
	await shot("editor_other_look")
	Look.set_theme_id(Look.theme_id())
	Look.win = was_win
	Look.announce(self)
	await frames(10)
	var file_menu: Array = ed._file_menu()
	var edit_menu: Array = ed._edit_menu()
	check("the menus list their commands", file_menu[0][0] == "New tab" and edit_menu[0][0] == "Undo" and not edit_menu[0][3].off, edit_menu[0])
	var pm := PopupMenu.new()
	ed._fill_menu(pm, file_menu)
	var recent: PopupMenu = pm.get_item_submenu_node(2)
	check("recent files are remembered, newest first", recent != null and recent.get_item_text(0) == "demo.gd" and recent.get_item_text(1) == "a.txt", recent.get_item_text(0) if recent else "")
	pm.free()
	var same: Node = Editor.edit(ed, box.path_join("demo.gd"))
	await frames(6)
	check("a file sent from another app opens in the window already there", same == ed and ed.docs.size() == 3 and ed.doc().name == "demo.gd", titles())
	ed.close()
	await frames(4)
	check("closing the window asks about unsaved documents", ed._ask.visible and ed.docs.size() == 3)
	ed._ask.hide()
	await frames(3)


## The tabs kept for the next run.
func _session() -> void:
	ed.state_file = box.path_join("state.cfg")
	ed._prefs = true
	ed.switch_tab(0)
	ed.doc().edit.text = "a note not saved anywhere"
	ed.save_state()
	var next := Editor.new()
	next.state_file = ed.state_file
	next._load()
	var names := []
	for d in next.docs:
		names.append(d.name)
	check("the next run reopens the tabs", names == ["Untitled 2", "a.txt", "demo.gd"], names)
	check("unsaved text comes back, still unsaved", next.docs.size() == 3 and next.docs[0].edit.text == "a note not saved anywhere" and next.docs[0].dirty())
	check("unsaved changes to a file come back too", next.docs.size() == 3 and next.docs[1].edit.text.begins_with("!") and next.docs[1].dirty() and next.docs[1].path == box.path_join("a.txt"))
	check("a saved file is read from disk", next.docs.size() == 3 and next.docs[2].edit.text == "changed again\n" and not next.docs[2].dirty())
	check("options are kept", next.recent.size() == 2 and next.zoom == 100)
	for d in next.docs:
		d.edit.free()
	next.free()
	ed._prefs = false
