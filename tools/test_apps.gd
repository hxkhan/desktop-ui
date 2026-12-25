extends SceneTree
## Drives the Calculator and Settings apps with simulated mouse and keyboard
## input in a real window. Nothing is saved and no file is touched.
##   godot --path . --script tools/test_apps.gd -- [--theme=<id>] [--os=mac|win] [shots dir]

const Look := preload("res://apps/look.gd")
const Calculator := preload("res://apps/calculator/calculator.gd")
const Settings := preload("res://apps/settings/settings.gd")

var _fails := 0
var shots := ""
var calc: Calculator
var settings: Settings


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


func key(code: Key, unicode: int = 0, ctrl: bool = false) -> void:
	for pressed in [true, false]:
		var ev := InputEventKey.new()
		ev.keycode = code
		ev.physical_keycode = code
		ev.unicode = unicode if pressed else 0
		ev.pressed = pressed
		ev.ctrl_pressed = ctrl
		root.push_input(ev)
	await frames(1)


func type(text: String) -> void:
	for c in text:
		await key(KEY_NONE, c.unicode_at(0))


func line() -> String:
	return calc._line.text


func above() -> String:
	return calc._above.text


func keys(names: Array) -> void:
	for n in names:
		await click(calc._keys[n])


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--theme="):
			Look.set_theme_id(a.get_slice("=", 1))
			Look.win = Look.own_layout(Look.family)
		elif a.begins_with("--os="):
			Look.win = a.get_slice("=", 1) == "win"
		elif not a.begins_with("--"):
			shots = a
			DirAccess.make_dir_recursive_absolute(a)
	Look.persist = false
	Look._started = true
	_run.call_deferred()


func _run() -> void:
	await _calculator()
	calc.visible = false
	await _settings()
	print("%d failed" % _fails)
	quit(1 if _fails > 0 else 0)


func _calculator() -> void:
	calc = Calculator.new()
	calc.hosted = true
	root.add_child(calc)
	await frames(6)
	check("starts at 0", line() == "0", line())
	await keys(["7", "×", "6"])
	check("clicking keys types an expression", line() == "7 × 6", line())
	check("what it comes to so far shows above", above() == "= 42", above())
	await keys(["="])
	check("= gives the result, with the expression above", line() == "42" and above() == "7 × 6 =", [line(), above()])
	await keys(["+", "8", "="])
	check("an operator carries on from the result", line() == "50", line())
	await keys(["3"])
	check("a digit after a result starts again", line() == "3", line())
	await keys(["C"])
	await type("12+3*4")
	check("the keyboard types", line() == "12 + 3 × 4", line())
	await key(KEY_ENTER)
	check("Enter works it out, multiplication first", line() == "24", line())
	await key(KEY_ESCAPE)
	check("Esc clears", line() == "0" and above() == "", [line(), above()])
	await type("1234567")
	check("digits are grouped in threes", line() == "1,234,567", line())
	await key(KEY_BACKSPACE)
	check("Backspace takes off a digit", line() == "123,456", line())
	await keys(["±"])
	check("± changes the sign", line() == "−123,456", line())
	await keys(["C", "5", "÷", "0", "="])
	check("dividing by zero says so", line() == "Can't divide by zero", line())
	await keys(["9"])
	check("the next key clears the error", line() == "9", line())
	await keys(["C", "2", "0", "0", "+", "1", "0", "%", "="])
	check("200 + 10% is 220", line() == "220", line())
	await keys(["C", "1", ".", "5", "+", ".", "2", "5", "="])
	check("decimal points", line() == "1.75", line())
	await keys(["C", "+", "×", "−", "4"])
	check("a second operator replaces the first", line() == "0 − 4", line())
	await keys(["C", "8"])
	await click(calc._memory_buttons[4])
	await keys(["C"])
	check("MS stores, and marks it", calc.has_memory and calc._memory_mark.modulate.a == 1.0)
	await click(calc._memory_buttons[1])
	check("MR brings it back", line() == "8", line())
	await click(calc._memory_buttons[2])
	await keys(["C"])
	await click(calc._memory_buttons[1])
	check("M+ adds to it", line() == "16", line())
	await click(calc._memory_buttons[0])
	check("MC clears it", not calc.has_memory and calc._memory_buttons[1].disabled)
	await keys(["C"])
	await type("999999999999999")
	var big: int = calc._line.get_theme_font_size("font_size")
	check("a long number shrinks to fit", big < calc.theme.get_font_size("font_size", "Label") * 3 and calc._line.get_theme_font("font").get_string_size(line(), HORIZONTAL_ALIGNMENT_LEFT, -1, big).x <= calc._line.size.x, big)
	await type("5")
	check("no more than 15 digits", line() == "999,999,999,999,999", line())
	await shot("calculator_standard")

	# Scientific
	await keys(["C"])
	calc.set_scientific(true)
	await frames(6)
	check("scientific adds keys and widens the window", calc._keys.has("sin") and root.size.x >= 520, root.size)
	await keys(["sin", "3", "0", "="])
	check("sin(30) in degrees is 0.5", line() == "0.5" and above() == "sin(30) =", [line(), above()])
	await keys(["2nd"])
	check("2nd shows the second functions", calc._keys.has("asin") and calc._keys.has("√"))
	await keys(["asin", "0", ".", "5", "="])
	check("asin(0.5) is 30, and 2nd lasts one key", line() == "30" and calc._keys.has("sin"), line())
	await keys(["Deg"])
	check("Deg switches to radians", not calc.engine.degrees and calc._keys.has("Rad"))
	await keys(["C", "cos", "π", "="])
	check("cos(π) in radians is −1", line() == "−1", line())
	await keys(["Rad", "C", "2", "xʸ", "1", "0", "="])
	check("2 to the 10th", line() == "1,024", line())
	await keys(["C", "(", "2", "+", "3", ")", "x²", "="])
	check("brackets and squares", line() == "25", line())
	await keys(["C", "4", "1/x", "="])
	check("1/x", line() == "0.25" and above() == "1 ÷ 4 =", [line(), above()])
	await keys(["C", "2", "π"])
	check("a constant after a number is multiplied", line() == "2 × π", line())
	await keys(["C", "5", "x!", "="])
	check("5! is 120", line() == "120", line())
	await keys(["C", "2nd"])
	await keys(["√", "1", "6", "="])
	check("√ closes its bracket by itself", line() == "4" and above() == "√(16) =", [line(), above()])
	await keys(["C", "9", "xʸ", "2", "0", "="])
	check("a very large result is in scientific notation", line() == "1.215766546 × 10¹⁹", line())
	await keys(["+", "1", "="])
	check("and can be carried on from", calc.error == "", calc.error)

	# History
	check("results are kept in the history", calc.history.size() >= 10 and calc.history[1][0] == "9^20", calc.history.slice(0, 2))
	calc.set_history(true)
	await frames(6)
	check("the history panel lists them", calc._history_list.get_child_count() == calc.history.size())
	await shot("calculator_scientific")
	await keys(["C", "1", "+"])
	var wanted: String = calc.history[3][1]
	await click(calc._history_list.get_child(3))
	check("clicking one uses its result", line() == "1 + " + wanted, [line(), wanted])
	await key(KEY_H, 0, true)
	check("Ctrl+H hides the history", not calc.show_history)
	calc.set_history(true)
	await frames(4)
	calc.clear_history()
	await frames(3)
	check("the history can be cleared", calc.history.is_empty())
	calc.set_scientific(false)
	calc.set_history(false)
	await frames(4)
	check("back to the small window", root.size.x < 400, root.size)


func _settings() -> void:
	settings = Settings.new()
	settings.hosted = true
	root.size = Vector2i(980, 680)
	root.add_child(settings)
	await frames(8)
	check("opens on Appearance", settings.page == "appearance" and settings._tree.get_selected().get_text(0) == "Appearance")
	for p in Settings.PAGES:
		settings.show_page(p[0])
		await frames(3)
		check("the %s page has settings" % p[1], settings._scroll.get_child(0).get_child(0).get_child_count() > 0)
	settings.show_page("appearance")
	await frames(4)

	# The look
	var before := Look.theme_id()
	var other := "adwaita" if Look.family != "adwaita" else "fluent"
	var card: Control = settings.find_child(other, true, false)
	check("there is a card for each theme", card != null)
	await click(card)
	await frames(6)
	check("clicking a theme's card switches to it", Look.family == other and settings.theme == Look.theme(), [before, Look.theme_id()])
	check("the calculator follows", calc.theme == Look.theme())
	check("and takes that theme's own layout", Look.win == Look.own_layout(other))
	var mode: TabBar = _row("Mode").find_children("", "TabBar", true, false)[0]
	mode.current_tab = 1
	await frames(6)
	check("Mode: Dark", Look.mode == "dark" and Look.theme_id().ends_with("_dark"), Look.theme_id())
	_row("Mode").find_children("", "TabBar", true, false)[0].current_tab = 0
	await frames(6)
	check("Mode: Light", Look.theme_id().ends_with("_light"), Look.theme_id())
	var buttons: TabBar = _row("Window buttons").find_children("", "TabBar", true, false)[0]
	var was := Look.win
	buttons.current_tab = 0 if was else 1
	await frames(6)
	check("Window buttons switches the layout", Look.win != was and settings.win == Look.win and calc.win == Look.win)
	var swatch: Button = _row("Accent colour").find_children("", "Button", true, false)[4]
	await click(swatch)
	await frames(6)
	check("clicking a swatch sets the accent colour", Look.accent != null and (Look.accent as Color).is_equal_approx(Color(Settings.ACCENTS[3][0])), Look.accent)
	check("the theme is rebuilt in that colour", settings.theme.get_stylebox("normal", "PrimaryButton").get_meta("bg", Color.BLACK).is_equal_approx(Look.accent) or _bg(settings.theme.get_stylebox("normal", "PrimaryButton")).is_equal_approx(Look.accent), _bg(settings.theme.get_stylebox("normal", "PrimaryButton")))
	check("the calculator's = key is that colour too", calc.theme == settings.theme)
	var base := (load("res://addons/desktop_ui/themes/%s.tres" % Look.theme_id()) as Theme).get_font_size("font_size", "Label")
	_row("Text size").find_children("", "TabBar", true, false)[0].current_tab = 2
	await frames(6)
	check("Text size: Large", Look.bigger == 2 and settings.theme.get_font_size("font_size", "Label") == base + 2, settings.theme.get_font_size("font_size", "Label"))
	await shot("settings_changed")
	await click(_row("Reset appearance").find_children("", "Button", true, false)[0])
	await frames(6)
	check("Reset puts it all back", Look.accent == null and Look.bigger == 0 and Look.mode == "auto" and Look.family == Look.system_family())
	check("an unchanged look uses the saved theme", settings.theme == load("res://addons/desktop_ui/themes/%s.tres" % Look.theme_id()))

	# The other apps' options
	calc.press("C")
	calc.type_text("1234567")
	settings.show_page("calculator")
	await frames(4)
	await click(_row("Group digits").find_children("", "CheckButton", true, false)[0])
	check("Group digits off reaches the calculator", not calc.group and line() == "1234567", line())
	_row("Angles").find_children("", "TabBar", true, false)[0].current_tab = 1
	await frames(3)
	check("Angles: Radians reaches the calculator", not calc.engine.degrees)
	calc.press("=")
	calc.type_text("2+2=")
	await click(_row("Clear history").find_children("", "Button", true, false)[0])
	check("Clear history empties it", calc.history.is_empty())

	# Search
	settings._search.grab_focus()
	await type("history")
	await frames(4)
	var found := _titles()
	check("searching finds settings on any page", "Keep history" in found and "Clear history" in found and not "Mode" in found, found)
	check("the search box keeps the keyboard", settings._search.has_focus() and settings._search.text == "history")
	settings._search.text = ""
	settings._search.text_changed.emit("")
	await type("colour")
	await frames(4)
	check("it looks in descriptions and other words for it", "Accent colour" in _titles(), _titles())
	await shot("settings_search")
	settings._search.text = "zzzz"
	settings._search.text_changed.emit("zzzz")
	await frames(4)
	check("nothing found says so", _titles().is_empty() and settings._scroll.find_children("", "Label", true, false).size() == 1)
	settings.show_page("system")
	await frames(4)
	check("choosing a page leaves the search", settings.query == "" and settings._search.text == "" and "Processor" in _titles(), _titles())
	var facts := settings.system_facts()
	check("System has this machine's details", facts.size() == 3 and facts[0][1][2][1] != "" and facts[1][1][0][1].contains("×"), facts)
	await shot("settings_system")


func _bg(style: StyleBox) -> Color:
	return (style as StyleBoxFlat).bg_color if style is StyleBoxFlat else style.get_meta("bg", Color.BLACK)


## The titles of the settings on show.
func _titles() -> Array:
	var out := []
	for row in _rows():
		out.append(row[0])
	return out


## [title, row control] of each setting on show.
func _rows() -> Array:
	var out := []
	for box: HBoxContainer in settings._scroll.find_children("", "HBoxContainer", true, false):
		for child in box.get_children():
			var label: Label = child as Label
			if child is VBoxContainer and child.get_child_count() == 2 and child.get_child(0) is Label:
				label = child.get_child(0)
			if label and child.size_flags_horizontal & Control.SIZE_EXPAND and box.get_child_count() >= 2:
				out.append([label.text, box])
				break
	return out


func _row(title: String) -> Control:
	for row in _rows():
		if row[0] == title:
			return row[1]
	print("ABORT  no setting called " + title)
	quit(2)
	return null
