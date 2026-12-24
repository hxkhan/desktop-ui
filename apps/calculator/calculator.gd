extends "res://apps/app.gd"
## A calculator: standard and scientific keypads, memory, a history of past
## calculations, and the keyboard. Run it by itself with
##   godot --path . --scene apps/calculator/calculator.tscn
## Options after `--`, besides those of app.gd: `--mode=scientific`,
## `--history`, `--keys=<what to type>`.

const Calc := preload("res://apps/calculator/engine.gd")
const FILE := "user://calculator.cfg"
const GROUP := "calculators"  # every open calculator
const KEYPAD := Vector2i(332, 0)
const SCIENTIFIC := 228
const HISTORY := 252
const HEIGHT := 548
const HISTORY_MAX := 60

## The standard keys, row by row: [label, kind]. Kinds: d a digit, o an
## operator, f a function, e equals.
const STANDARD := [
	["C", "f"], ["±", "f"], ["%", "f"], ["÷", "o"],
	["7", "d"], ["8", "d"], ["9", "d"], ["×", "o"],
	["4", "d"], ["5", "d"], ["6", "d"], ["−", "o"],
	["1", "d"], ["2", "d"], ["3", "d"], ["+", "o"],
	["0", "d"], [".", "d"], ["⌫", "f"], ["=", "e"],
]
## The scientific keys, to the left of the standard ones. A key with two
## names shows the second while 2nd is on.
const EXTRA := [
	["2nd", "t"], ["(", "f"], [")", "f"],
	["sin|asin", "f"], ["cos|acos", "f"], ["tan|atan", "f"],
	["x²|√", "f"], ["xʸ", "f"], ["x!", "f"],
	["ln|eˣ", "f"], ["log|10ˣ", "f"], ["1/x", "f"],
	["π", "f"], ["e", "f"], ["Deg", "a"],
]
const TIPS := {
	"C": "Clear (Esc)", "⌫": "Delete (Backspace)", "±": "Change sign", "=": "Equals (Enter)",
	"2nd": "Second functions", "Deg": "Angles in degrees. Click for radians", "Rad": "Angles in radians. Click for degrees",
	"xʸ": "Power (^)", "x!": "Factorial (!)", "1/x": "Reciprocal", "x²": "Square", "√": "Square root",
}

var engine := Calc.new()
## The expression being typed, as tokens (see engine.gd).
var tokens: Array = []
## After "=": the expression that was worked out, shown above its result.
var above := ""
## Whether the display shows a result (or an error) and not something typed.
var settled := false
var error := ""
var _result := ""  # the result on show, as text
var scientific := false
var show_history := false
var second := false
var group := true
var keep_history := true
var memory := 0.0
var has_memory := false
## Past calculations, newest first: [expression, result text, value].
var history: Array = []
var _prefs := true
var _line: Label
var _above: Label
var _memory_mark: Label
var _keys := {}
var _history_list: VBoxContainer
var _memory_buttons: Array = []
var _menu: PopupMenu


func _init() -> void:
	app_title = "Calculator"
	app_glyph = "calculator"
	min_size = Vector2i(300, 460)
	start_size = Vector2i(KEYPAD.x, HEIGHT + 32)


func started() -> void:
	add_to_group(GROUP)
	_prefs = not hosted and not args.has("no-prefs") and not args.has("shot") or hosted and Look.persist
	_load()
	if args.has("mode"):
		scientific = args.mode == "scientific"
	if args.has("history"):
		show_history = true
	for c in String(args.get("keys", "")):
		type_text(c)
	_fit_window()


# --- Saved state -----------------------------------------------------------

func _load() -> void:
	var cfg := ConfigFile.new()
	if not _prefs or cfg.load(FILE) != OK:
		return
	scientific = cfg.get_value("view", "scientific", false)
	show_history = cfg.get_value("view", "history", false)
	engine.degrees = cfg.get_value("options", "degrees", true)
	group = cfg.get_value("options", "group_digits", true)
	keep_history = cfg.get_value("options", "keep_history", true)
	if keep_history:
		history = cfg.get_value("history", "items", [])
	has_memory = cfg.get_value("memory", "set", false)
	memory = cfg.get_value("memory", "value", 0.0)


func save() -> void:
	if not _prefs:
		return
	var cfg := ConfigFile.new()
	cfg.set_value("view", "scientific", scientific)
	cfg.set_value("view", "history", show_history)
	cfg.set_value("options", "degrees", engine.degrees)
	cfg.set_value("options", "group_digits", group)
	cfg.set_value("options", "keep_history", keep_history)
	cfg.set_value("history", "items", history if keep_history else [])
	cfg.set_value("memory", "set", has_memory)
	cfg.set_value("memory", "value", memory)
	cfg.save(FILE)


## An option was changed from outside (the Settings app).
func options_changed(section: String, key: String, value: Variant) -> void:
	match section + "/" + key:
		"options/degrees":
			engine.degrees = value
		"options/group_digits":
			group = value
		"options/keep_history":
			keep_history = value
		"history/items":
			history = value.duplicate()
	rebuild()


# --- Window ----------------------------------------------------------------

func _wanted_size() -> Vector2i:
	var bar := 32 if _frame and win else (MAC_BAR if _frame else 0)
	return Vector2i(KEYPAD.x + (SCIENTIFIC if scientific else 0) + (HISTORY if show_history else 0), HEIGHT + bar)


func _fit_window() -> void:
	var size_ := _wanted_size()
	min_size = Vector2i(size_.x - 40, 440)
	if not embedded:
		get_window().min_size = Vector2i(200, 200)
	resize_window(size_)


func build(ctx: Dictionary) -> Control:
	var theme_: Theme = ctx.theme
	_keys.clear()
	_memory_buttons.clear()

	var modes := UI.segmented(["Standard", "Scientific"], 1 if scientific else 0)
	(modes.get_child(0) as TabBar).tab_changed.connect(func(i: int) -> void: set_scientific(i == 1))
	var history_button := UI.button("", "FlatButton", UI.icon(theme_, "clock"))
	history_button.tooltip_text = "History (Ctrl+H)"
	history_button.toggle_mode = true
	history_button.button_pressed = show_history
	history_button.focus_mode = FOCUS_NONE
	history_button.pressed.connect(func() -> void: set_history(not show_history))
	var top := UI.hbox([modes, UI.spacer(), history_button], 8)

	_above = UI.label("", "SecondaryLabel")
	_above.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_above.clip_text = true
	_above.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_above.size_flags_horizontal = SIZE_EXPAND_FILL
	_memory_mark = UI.label("M", "CaptionLabel")
	_memory_mark.tooltip_text = "A number is in memory"
	_line = Label.new()
	_line.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_line.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	_line.clip_text = true
	_line.custom_minimum_size = Vector2(0, 62)
	_line.add_theme_font_override("font", theme_.get_font("font", "TitleLabel"))
	_line.mouse_filter = MOUSE_FILTER_STOP
	_line.tooltip_text = "Ctrl+C copies, Ctrl+V pastes"
	_line.resized.connect(_fit_line)
	_line.gui_input.connect(_on_line_input)
	var display := UI.vbox([UI.hbox([_memory_mark, _above], 8), _line], 0)

	var memory_row := UI.hbox([], 2)
	for m in [["MC", "Clear memory"], ["MR", "Recall memory"], ["M+", "Add to memory"], ["M−", "Subtract from memory"], ["MS", "Store in memory"]]:
		var b := UI.button(m[0], "FlatButton")
		b.tooltip_text = m[1]
		b.focus_mode = FOCUS_NONE
		b.size_flags_horizontal = SIZE_EXPAND_FILL
		b.add_theme_font_size_override("font_size", theme_.get_font_size("font_size", "CaptionLabel"))
		b.pressed.connect(press.bind(m[0]))
		memory_row.add_child(b)
		_memory_buttons.append(b)

	var pad := UI.hbox([], 5)
	if scientific:
		var extra := _grid(EXTRA, 3, theme_)
		extra.custom_minimum_size.x = SCIENTIFIC - 5 - 14
		extra.size_flags_stretch_ratio = 3.0
		pad.add_child(extra)
	var main := _grid(STANDARD, 4, theme_)
	main.size_flags_stretch_ratio = 4.0
	pad.add_child(main)
	pad.size_flags_vertical = SIZE_EXPAND_FILL

	var left := UI.vbox([top, UI.margin(display, 6, 4, 6, 2), memory_row, pad], 6)
	left.size_flags_horizontal = SIZE_EXPAND_FILL
	var body := UI.hbox([UI.expand(UI.margin(left, 12, 4 if ctx.win or ctx.inset == 0 else ctx.inset, 12, 12))], 0)
	if show_history:
		body.add_child(_history_panel(theme_))
	return body


func built() -> void:
	_show()


func _grid(keys: Array, columns: int, theme_: Theme) -> GridContainer:
	var grid := GridContainer.new()
	grid.columns = columns
	grid.add_theme_constant_override("h_separation", 5)
	grid.add_theme_constant_override("v_separation", 5)
	grid.size_flags_horizontal = SIZE_EXPAND_FILL
	grid.size_flags_vertical = SIZE_EXPAND_FILL
	var base := theme_.get_font_size("font_size", "Label")
	for k in keys:
		var names: PackedStringArray = k[0].split("|")
		var name: String = names[1] if second and names.size() > 1 else names[0]
		if k[1] == "a":
			name = "Deg" if engine.degrees else "Rad"
		var b := Button.new()
		b.text = name
		b.focus_mode = FOCUS_NONE
		b.size_flags_horizontal = SIZE_EXPAND_FILL
		b.size_flags_vertical = SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(0, 34)
		b.clip_text = true
		b.tooltip_text = TIPS.get(name, "")
		match k[1]:
			"d":
				b.add_theme_font_size_override("font_size", base + 5)
			"o":
				b.theme_type_variation = "TintButton"
				b.add_theme_font_size_override("font_size", base + 7)
			"e":
				b.theme_type_variation = "PrimaryButton"
				b.add_theme_font_size_override("font_size", base + 7)
			"t":
				# Lit while the second functions are on show.
				b.theme_type_variation = "PrimaryButton" if second else "SubtleButton"
			_:
				b.theme_type_variation = "SubtleButton"
				b.add_theme_font_size_override("font_size", base + (3 if columns == 4 else 1))
		if name == "⌫":
			b.text = ""
			b.icon = UI.icon(theme_, "backspace")
			b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
			b.expand_icon = false
		b.pressed.connect(press.bind(name))
		grid.add_child(b)
		_keys[name] = b
	return grid


func _history_panel(theme_: Theme) -> Control:
	_history_list = UI.vbox([], 2)
	_fill_history(theme_)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = SIZE_EXPAND_FILL
	scroll.add_child(UI.expand(_history_list))
	var clear := UI.button("", "FlatButton", UI.icon(theme_, "trash"))
	clear.tooltip_text = "Clear history"
	clear.focus_mode = FOCUS_NONE
	clear.pressed.connect(clear_history)
	var head := UI.hbox([UI.center_v(UI.label("History", "SectionLabel")), UI.spacer(), clear], 8)
	var side := UI.vbox([UI.margin(head, 8, 0, 0, 0), scroll], 6)
	var panel := UI.hbox([VSeparator.new(), UI.expand(UI.margin(side, 6, 4, 6, 12))], 0)
	panel.custom_minimum_size = Vector2(HISTORY, 0)
	return panel


func _fill_history(theme_: Theme) -> void:
	for c in _history_list.get_children():
		c.queue_free()
	if history.is_empty():
		var none := UI.label("Nothing yet. What you work out shows up here.", "CaptionLabel")
		none.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_history_list.add_child(UI.margin(none, 8, 8, 8, 0))
		return
	for item in history:
		var b := Button.new()
		b.theme_type_variation = "FlatButton"
		b.focus_mode = FOCUS_NONE
		b.tooltip_text = "Use this result"
		var expression := UI.label(item[0] + " =", "CaptionLabel")
		var result := UI.label(_shown(item[1]), "SectionLabel")
		for l: Label in [expression, result]:
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			l.clip_text = true
			l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			l.mouse_filter = MOUSE_FILTER_IGNORE
		result.add_theme_font_size_override("font_size", theme_.get_font_size("font_size", "Label") + 3)
		var text := UI.margin(UI.vbox([expression, result], 0), 8, 5, 8, 5)
		text.mouse_filter = MOUSE_FILTER_IGNORE
		text.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		b.add_child(text)
		b.custom_minimum_size = Vector2(0, text.get_combined_minimum_size().y)
		b.pressed.connect(use_result.bind(item[2]))
		_history_list.add_child(b)


# --- Display ---------------------------------------------------------------

## A number's text as the display shows it: with or without the commas, as
## chosen, and "1.2e19" as 1.2 × 10¹⁹.
func _shown(text: String) -> String:
	if not group:
		text = text.replace(",", "")
	var e := text.find("e")
	if e > 0 and text[e - 1].is_valid_int() and e + 1 < text.length() and (text[e + 1].is_valid_int() or text[e + 1] == "-"):
		var power := ""
		for c in text.substr(e + 1):
			power += "⁻" if c == "-" else "⁰¹²³⁴⁵⁶⁷⁸⁹"[int(c)]
		text = text.left(e) + " × 10" + power
	return text


func _text() -> String:
	if error != "":
		return error
	if tokens.is_empty():
		return "0"
	if settled:
		return _shown(_result).replace("-", "−")
	return _shown(Calc.describe(tokens))


func _show() -> void:
	if _line == null:
		return
	_line.text = _text()
	var top := above
	if not settled and error == "" and _is_sum():
		# What it comes to so far.
		var r := engine.evaluate(tokens)
		top = ("= " + _shown(Calc.format(r.value))) if r.ok else ""
	_above.text = _shown(top)
	_memory_mark.modulate.a = 1.0 if has_memory else 0.0
	for i in _memory_buttons.size():
		# MC and MR need something in memory.
		if i < 2:
			_memory_buttons[i].disabled = not has_memory
	_line.add_theme_color_override("font_color", theme.get_color("font_color", "DangerButton") if error != "" else theme.get_color("font_color", "Label"))
	_fit_line()


## Whether what is typed is more than a single number.
func _is_sum() -> bool:
	return tokens.size() > 1 or (tokens.size() == 1 and not Calc.is_number(tokens[0]))


## A right-click on the number offers to copy it or paste one.
func _on_line_input(event: InputEvent) -> void:
	var mb := event as InputEventMouseButton
	if mb == null or mb.button_index != MOUSE_BUTTON_RIGHT or not mb.pressed:
		return
	if _menu == null:
		_menu = PopupMenu.new()
		_menu.add_item("Copy", 0, KEY_MASK_CTRL | KEY_C)
		_menu.add_item("Paste", 1, KEY_MASK_CTRL | KEY_V)
		_menu.id_pressed.connect(func(id: int) -> void:
			if id == 0:
				DisplayServer.clipboard_set(value_text())
			else:
				type_text(DisplayServer.clipboard_get()))
		add_child(_menu)
	_menu.set_item_disabled(1, not DisplayServer.clipboard_has())
	_menu.position = get_window().position + Vector2i(mb.global_position)
	_menu.reset_size()
	_menu.popup()


## Shrinks the big line's text until it fits the width.
func _fit_line() -> void:
	if _line == null or _line.size.x <= 0:
		return
	var font := _line.get_theme_font("font")
	var biggest := theme.get_font_size("font_size", "Label") * 3
	if error != "":
		biggest = theme.get_font_size("font_size", "Label") * 2
	var size_ := biggest
	while size_ > 13 and font.get_string_size(_line.text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_).x > _line.size.x - 2:
		size_ -= 1
	if _line.get_theme_font_size("font_size") != size_:
		_line.add_theme_font_size_override("font_size", size_)


# --- Keys ------------------------------------------------------------------

func set_scientific(on: bool) -> void:
	if scientific == on:
		return
	scientific = on
	second = false
	save()
	_fit_window()
	rebuild()


func set_history(on: bool) -> void:
	if show_history == on:
		return
	show_history = on
	save()
	_fit_window()
	rebuild()


func clear_history() -> void:
	history.clear()
	save()
	if _history_list:
		_fill_history(theme)


## Puts a past result (or any number) in as the next number.
func use_result(value: float) -> void:
	_begin_value()
	_push_number(value)
	_show()


## Presses the key with this name, as its button does.
func press(key: String) -> void:
	if error != "" and key not in ["2nd", "Deg", "Rad", "MC", "MR"]:
		tokens.clear()
		error = ""
		above = ""
		settled = false
		if key in ["C", "⌫"]:
			_show()
			return
	match key:
		"0", "1", "2", "3", "4", "5", "6", "7", "8", "9":
			_digit(key)
		".":
			_point()
		"+", "−", "×", "÷":
			_operator(key)
		"xʸ":
			_operator("^")
		"=":
			_equals()
		"C":
			tokens.clear()
			above = ""
			settled = false
		"⌫":
			_backspace()
		"±":
			_negate()
		"%":
			_postfix("%")
		"x!":
			_postfix("!")
		"x²":
			_postfix("²")
		"(":
			_begin_value()
			tokens.append("(")
		")":
			if _open_brackets() > 0 and _ends_value():
				tokens.append(")")
		"π", "e":
			_begin_value()
			tokens.append(key)
		"sin", "cos", "tan", "asin", "acos", "atan", "ln", "log", "√":
			_begin_value()
			tokens.append(key + "(")
		"eˣ":
			_begin_value()
			tokens.append_array(["e", "^"])
		"10ˣ":
			_begin_value()
			tokens.append_array(["10", "^"])
		"1/x":
			_reciprocal()
		"2nd":
			second = not second
			rebuild()
			return
		"Deg", "Rad":
			engine.degrees = not engine.degrees
			save()
			rebuild()
			return
		"MC":
			has_memory = false
			memory = 0.0
			save()
		"MR":
			if has_memory:
				use_result(memory)
		"M+", "M−", "MS":
			_to_memory(key)
	if second and key not in ["MC", "MR", "M+", "M−", "MS"]:
		# 2nd lasts for one key.
		second = false
		rebuild()
		return
	_show()


## Whether the expression ends in something that has a value: a number, a
## constant, a closing bracket or a postfix.
func _ends_value() -> bool:
	if tokens.is_empty():
		return false
	var last: String = tokens.back()
	return Calc.is_number(last) or last == ")" or Calc.CONSTANTS.has(last) or last in Calc.POSTFIX


func _open_brackets() -> int:
	var open := 0
	for t: String in tokens:
		if t.ends_with("("):
			open += 1
		elif t == ")":
			open -= 1
	return open


## Called before a new value is typed: a result on show gives way to it, and
## a value already there is multiplied by it.
func _begin_value() -> void:
	if settled:
		tokens.clear()
		above = ""
		settled = false
	elif _ends_value():
		tokens.append("×")


func _digit(d: String) -> void:
	if settled:
		tokens.clear()
		above = ""
		settled = false
	if not tokens.is_empty() and Calc.is_number(tokens.back()):
		var n: String = tokens.back()
		if n.replace("-", "").replace(".", "").length() >= 15:
			return
		if n == "0":
			n = d
		elif n == "-0":
			n = "-" + d
		else:
			n += d
		tokens[-1] = n
		return
	if _ends_value():
		tokens.append("×")
	tokens.append(d)


func _point() -> void:
	if settled:
		tokens.clear()
		above = ""
		settled = false
	if not tokens.is_empty() and Calc.is_number(tokens.back()):
		if "." not in tokens.back():
			tokens[-1] = tokens.back() + "."
		return
	if _ends_value():
		tokens.append("×")
	tokens.append("0.")


func _operator(op: String) -> void:
	settled = false
	above = ""
	if tokens.is_empty():
		if op == "−":
			tokens.append("-")
			return
		tokens.append("0")
	var last: String = tokens.back()
	if last in Calc.BINARY:
		# A second operator replaces the first.
		tokens[-1] = op
	elif last == "-":
		pass
	elif last.ends_with("("):
		if op == "−":
			tokens.append("-")
	else:
		tokens.append(op)


func _postfix(mark: String) -> void:
	if _ends_value():
		settled = false
		above = ""
		tokens.append(mark)


func _negate() -> void:
	if tokens.is_empty():
		return
	var last: String = tokens.back()
	if Calc.is_number(last):
		# A number that follows a minus sign of its own flips that instead.
		tokens[-1] = last.substr(1) if last.begins_with("-") else "-" + last
		settled = false
		above = ""
	elif settled or _ends_value():
		var r := engine.evaluate(tokens)
		if r.ok:
			tokens.clear()
			_push_number(-r.value)
			settled = false
			above = ""


func _reciprocal() -> void:
	if not _ends_value():
		return
	# One over the last value: wrap it in brackets if it is more than a number.
	settled = false
	above = ""
	var start := _last_value_start()
	var value := tokens.slice(start)
	tokens.resize(start)
	tokens.append_array(["1", "÷"])
	if value.size() == 1:
		tokens.append_array(value)
	else:
		tokens.append("(")
		tokens.append_array(value)
		tokens.append(")")


## Where the value the expression ends in starts.
func _last_value_start() -> int:
	var i := tokens.size() - 1
	while i >= 0 and tokens[i] in Calc.POSTFIX:
		i -= 1
	if i >= 0 and tokens[i] == ")":
		var depth := 0
		while i >= 0:
			if tokens[i] == ")":
				depth += 1
			elif tokens[i].ends_with("("):
				depth -= 1
				if depth == 0:
					break
			i -= 1
	return maxi(i, 0)


func _backspace() -> void:
	if settled:
		# A result is taken back whole, leaving what was worked out.
		above = ""
		settled = false
		tokens.clear()
		return
	if tokens.is_empty():
		return
	var last: String = tokens.back()
	if Calc.is_number(last) and last.length() > 1 and last != "-0" and not (last.length() == 2 and last.begins_with("-")):
		tokens[-1] = last.left(-1)
	else:
		tokens.pop_back()


func _push_number(value: float) -> void:
	var text := Calc.format(value, false)
	if "e" in text:
		# Scientific notation becomes a power of ten.
		var parts := text.split("e")
		tokens.append_array(["(", parts[0], "×", "10", "^", parts[1], ")"])
	else:
		tokens.append(text)


func _equals() -> void:
	if tokens.is_empty() or settled:
		return
	var r := engine.evaluate(tokens)
	var expression := _shown(Calc.describe(tokens)) + ")".repeat(maxi(_open_brackets(), 0))
	if not r.ok:
		if r.error == "":
			return
		error = r.error
		above = expression + " ="
		tokens.clear()
		return
	var result := Calc.format(r.value)
	if _is_sum():
		history.push_front([Calc.describe(tokens) + ")".repeat(maxi(_open_brackets(), 0)), result, r.value])
		if history.size() > HISTORY_MAX:
			history.resize(HISTORY_MAX)
		save()
		if _history_list:
			_fill_history(theme)
	above = expression + " ="
	tokens.clear()
	_push_number(r.value)
	_result = result
	settled = true


func _to_memory(key: String) -> void:
	var r := engine.evaluate(tokens) if not tokens.is_empty() else {"ok": true, "value": 0.0}
	if not r.ok:
		return
	match key:
		"M+":
			memory += r.value
		"M−":
			memory -= r.value
		"MS":
			memory = r.value
	has_memory = true
	save()


## The value on show, as plain text for the clipboard.
func value_text() -> String:
	var r := engine.evaluate(tokens)
	return Calc.format(r.value, false) if r.ok else "0"


## Types text as if on the keyboard; what isn't a key is skipped.
func type_text(text: String) -> void:
	for c in text:
		match c:
			"*", "x", "X":
				press("×")
			"/":
				press("÷")
			"-":
				press("−")
			"^":
				press("xʸ")
			"!":
				press("x!")
			",":
				pass
			"\n", "\r", " ", "\t":
				pass
			_:
				if c in "0123456789.+%()=":
					press(c)
	_show()


func _unhandled_key_input(event: InputEvent) -> void:
	var k := event as InputEventKey
	if k == null or not k.pressed:
		return
	var key := ""
	if k.ctrl_pressed or k.meta_pressed:
		match k.keycode:
			KEY_C:
				DisplayServer.clipboard_set(value_text())
			KEY_V:
				type_text(DisplayServer.clipboard_get())
			KEY_H:
				set_history(not show_history)
			_:
				return
		get_viewport().set_input_as_handled()
		return
	match k.keycode:
		KEY_ENTER, KEY_KP_ENTER:
			key = "="
		KEY_BACKSPACE:
			key = "⌫"
		KEY_ESCAPE, KEY_DELETE:
			key = "C"
		KEY_KP_ADD:
			key = "+"
		KEY_KP_SUBTRACT:
			key = "−"
		KEY_KP_MULTIPLY:
			key = "×"
		KEY_KP_DIVIDE:
			key = "÷"
		KEY_KP_PERIOD:
			key = "."
		_:
			if k.keycode >= KEY_KP_0 and k.keycode <= KEY_KP_9:
				key = str(k.keycode - KEY_KP_0)
			elif k.unicode > 0:
				var c := char(k.unicode)
				key = {"*": "×", "x": "×", "/": "÷", "-": "−", "^": "xʸ", "!": "x!", ",": ".", "p": "π", "s": "sin", "c": "cos", "t": "tan", "l": "ln", "r": "√"}.get(c, c)
	if key == "" or not (key in "0123456789.+%()=e" or key in ["×", "÷", "−", "xʸ", "x!", "⌫", "C", "π", "sin", "cos", "tan", "ln", "√"]):
		return
	get_viewport().set_input_as_handled()
	_flash(key)
	press(key)


## Shows a key as pressed for a moment, for a press that came from the keyboard.
func _flash(key: String) -> void:
	var b: Button = _keys.get(key)
	if b == null or not is_instance_valid(b):
		return
	var style := b.get_theme_stylebox("pressed")
	b.add_theme_stylebox_override("normal", style)
	# By id: the key may be gone by then, if the press rebuilt the keypad.
	var id := b.get_instance_id()
	get_tree().create_timer(0.09).timeout.connect(func() -> void:
		var still := instance_from_id(id) as Button
		if still:
			still.remove_theme_stylebox_override("normal"))
