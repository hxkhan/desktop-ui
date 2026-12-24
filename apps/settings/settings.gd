extends "res://apps/app.gd"
## A settings app whose settings are real: it changes the look every app in
## this project shares (theme, light or dark, window buttons, accent colour,
## text size) while they are open, and the options of the calculator and the
## file explorer. Run it by itself with
##   godot --path . --scene apps/settings/settings.tscn
## Options after `--`, besides those of app.gd: `--page=<id>`, `--find=<text>`.

const Calculator := preload("res://apps/calculator/calculator.gd")
const Explorer := preload("res://explorer/explorer.gd")
const Editor := preload("res://apps/editor/editor.gd")
const Specs := preload("res://tools/theme_gen/specs.gd")
const CALCULATOR_FILE := "user://calculator.cfg"
const REPOSITORY := "https://github.com/hxkhan/desktop-ui"

## Pages: id, name, glyph and tile colour.
const PAGES := [
	["appearance", "Appearance", "sun", "0a84ff"],
	["calculator", "Calculator", "calculator", "f7821b"],
	["explorer", "File Explorer", "folder", "e0a800"],
	["editor", "Text Editor", "note", "3b82c4"],
	["system", "System", "display", "5b6b8c"],
	["about", "About", "info", "8e8e93"],
]
const ACCENTS := [
	["0a84ff", "Blue"], ["7d5fd6", "Purple"], ["e0529c", "Pink"], ["e5484d", "Red"], ["f0802a", "Orange"],
	["d9a400", "Yellow"], ["2fa84f", "Green"], ["0e9aa0", "Teal"], ["7a7a82", "Graphite"],
]

var page := "appearance"
var query := ""
var _content: Control  # holds the page; rebuilt alone as the search changes
var _scroll: ScrollContainer
var _search: LineEdit
var _tree: Tree
var _cards := false


func _init() -> void:
	app_title = "Settings"
	app_glyph = "gear"
	min_size = Vector2i(720, 460)
	start_size = Vector2i(960, 660)
	mac_title_bar = false


func started() -> void:
	if args.has("page"):
		page = args.page
	query = args.get("find", "")


# --- Layout ----------------------------------------------------------------

func build(ctx: Dictionary) -> Control:
	var theme_: Theme = ctx.theme
	# Windows 11 puts each setting in a card of its own; the others group them.
	_cards = Look.family == "fluent"
	var keep := _scroll.scroll_vertical if is_instance_valid(_scroll) else 0
	var had_focus := is_instance_valid(_search) and _search.has_focus()
	var caret := _search.caret_column if is_instance_valid(_search) else 0

	var entries := []
	for p in _pages():
		entries.append([p[1], p[2], Color(p[3])] if ctx.win else [p[1], UI.tile(p[2], Color(p[3]))])
	_tree = UI.sidebar_tree(theme_, entries, _page_name(page) if query == "" else "")
	_tree.item_selected.connect(func() -> void:
		var name := _tree.get_selected().get_text(0)
		for p in _pages():
			if p[1] == name:
				show_page(p[0]))
	var box := UI.search_box(theme_, "Find a setting")
	_search = box.get_child(0).get_child(1)
	_search.text = query
	_search.clear_button_enabled = true
	_search.text_changed.connect(func(text: String) -> void:
		query = text.strip_edges()
		_fill())
	var side := UI.vbox([box, _tree], 8)
	var nav: Control
	if ctx.win:
		nav = UI.margin(side, 12, 8, 4, 8)
	else:
		nav = UI.panel("SidebarPanel", UI.margin(side, 0, ctx.inset, 0, 0))
	nav.custom_minimum_size = Vector2(228, 0)

	_content = MarginContainer.new()
	_content.size_flags_horizontal = SIZE_EXPAND_FILL
	_fill()
	var detail: Control = _content if ctx.win else UI.expand(UI.panel("DetailPanel", _content))
	_scroll.set_deferred("scroll_vertical", keep)
	if had_focus:
		(func() -> void:
			_search.grab_focus()
			_search.caret_column = caret).call_deferred()
	return UI.hbox([nav, detail], 0)


func _page_name(id: String) -> String:
	for p in _pages():
		if p[0] == id:
			return p[1]
	return ""


## Shows a page, leaving any search.
func show_page(id: String) -> void:
	page = id
	if query != "":
		query = ""
		_search.text = ""
	_fill()


## Fills the right-hand side: the chosen page, or what the search found.
func _fill() -> void:
	for c in _content.get_children():
		c.queue_free()
	var title := _page_name(page)
	var sections: Array = []
	if query == "":
		sections = _page(page)
	else:
		title = "Results for “%s”" % query
		var found := 0
		for p in _pages():
			var rows := []
			for section in _page(p[0]):
				for row in section.rows:
					var text := "%s %s %s %s" % [row.get("title", ""), row.get("sub", ""), row.get("keys", ""), p[1]]
					if row.has("title") and _matches(text):
						rows.append(row)
			if not rows.is_empty():
				sections.append({"title": p[1], "rows": rows})
				found += rows.size()
		if found == 0:
			var none := UI.label("No setting matches. Try another word, such as “colour” or “history”.", "SecondaryLabel")
			none.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			sections.append({"rows": [{"wide": none}]})
		if _tree.get_selected():
			_tree.deselect_all()

	var body := UI.vbox([], 4 if _cards else 10)
	for section in sections:
		if section.get("title", "") != "":
			body.add_child(UI.margin(UI.label(section.title, "SectionLabel"), 2, 8, 0, 2))
		var grouped := []
		for row in section.rows:
			if row.has("wide"):
				if not grouped.is_empty():
					body.add_child(UI.group(grouped))
					grouped = []
				body.add_child(row.wide)
			elif _cards:
				body.add_child(UI.group([_row(row)]))
			else:
				grouped.append(_row(row))
		if not grouped.is_empty():
			body.add_child(UI.group(grouped))
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.size_flags_vertical = SIZE_EXPAND_FILL
	_scroll.add_child(UI.expand(UI.margin(body, 0, 0, 22, 20)))
	var heading := UI.label(title, "TitleLabel")
	heading.clip_text = true
	heading.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	var top := 6 if win or _frame == null else 14
	_content.add_child(UI.margin(UI.vbox([UI.margin(heading, 2, 0, 22, 10), _scroll], 0), 20, top, 0, 0))


## Whether every word of the search starts a word of `text`.
func _matches(text: String) -> bool:
	var words := text.to_lower().replace(",", " ").replace(".", " ").replace("'", " ").split(" ", false)
	for term in query.to_lower().split(" ", false):
		var found := false
		for word in words:
			if word.begins_with(term):
				found = true
				break
		if not found:
			return false
	return true


## One setting: its name, a line about it and its control.
func _row(row: Dictionary) -> Control:
	var control: Control = row.get("control")
	var text: Control = UI.label(row.title)
	if row.get("sub", "") != "":
		var sub := UI.label(row.sub, "CaptionLabel")
		sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		text = UI.vbox([UI.label(row.title), sub], 0)
	text.size_flags_horizontal = SIZE_EXPAND_FILL
	text.size_flags_vertical = SIZE_SHRINK_CENTER
	if control:
		control.size_flags_vertical = SIZE_SHRINK_CENTER
	if control is Label:
		# A fact: it gets most of the row, and is cut short before it wraps.
		control.size_flags_horizontal = SIZE_EXPAND_FILL
		control.size_flags_stretch_ratio = 2.5
	var parts: Array = [text, control]
	if _cards:
		parts.push_front(UI.icon_rect(UI.icon(theme, row.get("glyph", "gear"))))
	var h := UI.hbox(parts, 14)
	h.custom_minimum_size = Vector2(0, 44 if _cards else 30)
	return UI.margin(h, 2 if _cards else 0, 4, 0, 4)


## The pages there are. Inside a page (the web demo) there is no file
## explorer to have options.
func _pages() -> Array:
	return PAGES.filter(func(p: Array) -> bool: return not (embedded and p[0] == "explorer"))


## A page's sections. Inside a page, other apps can't be opened in windows,
## so the rows that do that are left out.
func _page(id: String) -> Array:
	var sections := _page_of(id)
	if not embedded:
		return sections
	var out := []
	for section: Dictionary in sections:
		var rows: Array = section.rows.filter(func(r: Dictionary) -> bool: return not String(r.get("keys", "")).begins_with("open launch"))
		if not rows.is_empty():
			var kept := section.duplicate()
			kept.rows = rows
			out.append(kept)
	return out


func _page_of(id: String) -> Array:
	match id:
		"appearance":
			return _appearance()
		"calculator":
			return _calculator()
		"explorer":
			return _explorer()
		"editor":
			return _editor()
		"system":
			return _system()
		"about":
			return _about()
	return []


# --- Controls --------------------------------------------------------------

func _switch(on: bool, changed: Callable) -> CheckButton:
	var b := CheckButton.new()
	b.button_pressed = on
	b.toggled.connect(changed)
	return b


func _choice(items: Array, selected: int, changed: Callable) -> Control:
	var bar := UI.segmented(items, selected)
	(bar.get_child(0) as TabBar).tab_changed.connect(changed)
	return bar


func _action(text: String, pressed: Callable, variation: String = "") -> Button:
	var b := UI.button(text, variation)
	b.pressed.connect(pressed)
	return b


func _value(text: String) -> Label:
	var l := UI.label(text, "SecondaryLabel")
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	l.clip_text = true
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	l.mouse_filter = MOUSE_FILTER_PASS
	l.tooltip_text = text
	return l


## Changes the shared look and has every open app follow.
func _look(change: Callable) -> void:
	change.call()
	# After this call returns: the control that was used is about to go.
	Look.announce.call_deferred(get_tree())


# --- Appearance ------------------------------------------------------------

func _appearance() -> Array:
	var cards := HFlowContainer.new()
	cards.add_theme_constant_override("h_separation", 10)
	cards.add_theme_constant_override("v_separation", 10)
	for f in Look.FAMILIES:
		var card := ThemeCard.new(f[0], f[1], Look.theme_for("%s_%s" % [f[0], "dark" if Look.dark() else "light"]), theme, f[0] == Look.family)
		card.pressed.connect(func() -> void:
			_look(func() -> void:
				Look.family = f[0]
				Look.win = f[2]))
		cards.add_child(card)

	var swatches := UI.hbox([], 2)
	var own := Specs.by_id(Look.theme_id()).accent as Color
	swatches.add_child(_swatch(own, "The theme's own", Look.accent == null, func() -> void: Look.accent = null))
	var custom := Look.accent != null
	for a in ACCENTS:
		var c := Color(a[0])
		var chosen: bool = Look.accent != null and (Look.accent as Color).is_equal_approx(c)
		custom = custom and not chosen
		swatches.add_child(_swatch(c, a[1], chosen, func() -> void: Look.accent = c))
	var picker := ColorPickerButton.new()
	picker.color = Look.accent if Look.accent != null else own
	picker.edit_alpha = false
	picker.custom_minimum_size = Vector2(40, 26)
	picker.tooltip_text = "Another colour" + (" (in use)" if custom else "")
	picker.popup_closed.connect(func() -> void:
		if Look.accent == null or not (Look.accent as Color).is_equal_approx(picker.color):
			_look(func() -> void: Look.accent = picker.color))
	swatches.add_child(UI.spacer(Vector2(6, 0)))
	swatches.add_child(picker)

	var sizes := Look.TEXT_SIZES.map(func(s: Array) -> String: return s[0])
	var size_now := 1
	for i in Look.TEXT_SIZES.size():
		if Look.TEXT_SIZES[i][1] == Look.bigger:
			size_now = i

	return [
		{"title": "Theme", "rows": [
			{"wide": UI.margin(cards, 0, 2, 0, 6), "title": "Theme", "keys": "macos windows cupertino adwaita material style skin"},
			{"title": "Mode", "sub": "Auto follows the system's light or dark mode.", "glyph": "moon", "keys": "light dark night",
				"control": _choice(["Light", "Dark", "Auto"], ["light", "dark", "auto"].find(Look.mode), func(i: int) -> void:
					_look(func() -> void: Look.mode = ["light", "dark", "auto"][i]))},
			{"title": "Window buttons", "sub": "Where a window's buttons sit, and how toolbars are laid out.", "glyph": "sidebar", "keys": "os layout title bar traffic lights close minimise maximise",
				"control": _choice(["macOS", "Windows"], 1 if Look.win else 0, func(i: int) -> void:
					_look(func() -> void: Look.win = i == 1))},
		]},
		{"title": "Colour and text", "rows": [
			{"title": "Accent colour", "sub": "Used for selection, switches and the main button.", "glyph": "eyedropper", "keys": "color tint highlight", "control": swatches},
			{"title": "Text size", "glyph": "text_size", "keys": "font bigger smaller large zoom",
				"control": _choice(sizes, size_now, func(i: int) -> void:
					_look(func() -> void: Look.bigger = Look.TEXT_SIZES[i][1]))},
		]},
		{"title": "Preview", "rows": [{"wide": _preview()}]},
		{"rows": [
			{"title": "Reset appearance", "sub": "Back to this system's theme, with its own colour and text size.", "glyph": "reload", "keys": "defaults restore",
				"control": _action("Reset", func() -> void:
					_look(func() -> void:
						Look.accent = null
						Look.bigger = 0
						Look.mode = "auto"
						Look.family = Look.system_family()
						Look.win = Look.own_layout(Look.family)))},
		]},
	]


func _swatch(color: Color, name: String, chosen: bool, pick: Callable) -> Button:
	var b := UI.button("", "FlatButton", UI.dot(color, 20, chosen))
	b.tooltip_text = name
	b.add_theme_constant_override("icon_max_width", 20)
	for s in ["normal", "hover", "pressed", "focus", "hover_pressed"]:
		b.add_theme_stylebox_override(s, StyleBoxEmpty.new())
	b.custom_minimum_size = Vector2(26, 26)
	b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.pressed.connect(func() -> void: _look(pick))
	return b


## A few controls, to see a change of colour or size on.
func _preview() -> Control:
	var field := LineEdit.new()
	field.text = "Sample text"
	field.custom_minimum_size = Vector2(150, 0)
	var slider := HSlider.new()
	slider.value = 60
	slider.custom_minimum_size = Vector2(130, 0)
	slider.size_flags_vertical = SIZE_SHRINK_CENTER
	var check := CheckBox.new()
	check.text = "Check box"
	check.button_pressed = true
	var toggle := CheckButton.new()
	toggle.button_pressed = true
	var bar := ProgressBar.new()
	bar.value = 45
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(110, 0)
	bar.size_flags_vertical = SIZE_SHRINK_CENTER
	var flow := HFlowContainer.new()
	flow.add_theme_constant_override("h_separation", 14)
	flow.add_theme_constant_override("v_separation", 10)
	for c: Control in [UI.button("Button"), UI.button("Default", "PrimaryButton"), field, check, toggle, slider, bar]:
		c.size_flags_vertical = SIZE_SHRINK_CENTER
		flow.add_child(c)
	return UI.group([UI.margin(flow, 2, 8, 2, 8)])


# --- Calculator ------------------------------------------------------------

func _calculator_option(key: String, fallback: Variant) -> Variant:
	var cfg := ConfigFile.new()
	cfg.load(CALCULATOR_FILE)
	return cfg.get_value("options", key, fallback)


func _set_calculator(section: String, key: String, value: Variant) -> void:
	if Look.persist:
		var cfg := ConfigFile.new()
		cfg.load(CALCULATOR_FILE)
		cfg.set_value(section, key, value)
		cfg.save(CALCULATOR_FILE)
	get_tree().call_group(Calculator.GROUP, "options_changed", section, key, value)


func _calculator() -> Array:
	return [
		{"rows": [
			{"title": "Angles", "sub": "What sin, cos and tan take, and their inverses give.", "glyph": "clock", "keys": "degrees radians trigonometry",
				"control": _choice(["Degrees", "Radians"], 0 if _calculator_option("degrees", true) else 1, func(i: int) -> void:
					_set_calculator("options", "degrees", i == 0))},
			{"title": "Group digits", "sub": "Shows 1,234,567 instead of 1234567.", "glyph": "list", "keys": "thousands separator comma",
				"control": _switch(_calculator_option("group_digits", true), func(on: bool) -> void:
					_set_calculator("options", "group_digits", on))},
			{"title": "Keep history", "sub": "Remembers past calculations between runs.", "glyph": "clock", "keys": "remember save",
				"control": _switch(_calculator_option("keep_history", true), func(on: bool) -> void:
					_set_calculator("options", "keep_history", on))},
			{"title": "Clear history", "sub": "Forgets every past calculation.", "glyph": "trash", "keys": "delete erase",
				"control": _action("Clear", func() -> void: _set_calculator("history", "items", []))},
		]},
		{"rows": [
			{"title": "Calculator", "sub": "Standard and scientific, with memory and history.", "glyph": "calculator", "keys": "open launch start app",
				"control": _action("Open", open_calculator)},
		]},
	]


func open_calculator() -> Node:
	var at := get_window().position + Vector2i(60, 60)
	return App.open(self, Calculator, at, Vector2i(332, 580))


# --- Text Editor -----------------------------------------------------------

func _editor_option(key: String, fallback: Variant) -> Variant:
	var cfg := ConfigFile.new()
	cfg.load(Editor.FILE)
	return cfg.get_value("options", key, fallback)


func _set_editor(key: String, value: Variant) -> void:
	if Look.persist:
		var cfg := ConfigFile.new()
		cfg.load(Editor.FILE)
		cfg.set_value("options", key, value)
		cfg.save(Editor.FILE)
	get_tree().call_group(Editor.GROUP, "option_changed", key, value)


func _editor() -> Array:
	return [
		{"rows": [
			{"title": "Word wrap", "sub": "Long lines continue on the next line instead of running off the side.", "glyph": "list", "keys": "lines break",
				"control": _switch(_editor_option("wrap", false), func(on: bool) -> void: _set_editor("wrap", on))},
			{"title": "Line numbers", "sub": "Numbers each line down the left side.", "glyph": "sort", "keys": "gutter",
				"control": _switch(_editor_option("numbers", true), func(on: bool) -> void: _set_editor("numbers", on))},
			{"title": "Fixed-width font", "sub": "Every character as wide as the next, as code is usually shown.", "glyph": "text_size", "keys": "monospace typeface code",
				"control": _switch(_editor_option("mono", true), func(on: bool) -> void: _set_editor("mono", on))},
			{"title": "Status bar", "sub": "The line and column, length, line endings and encoding, along the bottom.", "glyph": "info", "keys": "position encoding",
				"control": _switch(_editor_option("status_bar", true), func(on: bool) -> void: _set_editor("status_bar", on))},
			{"title": "Reopen tabs", "sub": "Brings back the open documents next time, unsaved changes included.", "glyph": "clock", "keys": "session restore remember unsaved",
				"control": _switch(_editor_option("keep_session", true), func(on: bool) -> void: _set_editor("keep_session", on))},
		]},
		{"rows": [
			{"title": "Text Editor", "sub": "Tabs, find and replace, and colours for code.", "glyph": "note", "keys": "open launch start app notepad",
				"control": _action("Open", open_editor)},
		]},
	]


func open_editor() -> Node:
	var at := get_window().position + Vector2i(60, 60)
	return App.open(self, Editor, at, Vector2i(900, 640))


# --- File Explorer ---------------------------------------------------------

func _explorer_option(key: String, fallback: Variant) -> Variant:
	var cfg := ConfigFile.new()
	cfg.load(Explorer.PREFS)
	return cfg.get_value("view", key, fallback)


func _set_explorer(key: String, value: Variant) -> void:
	if Look.persist:
		var cfg := ConfigFile.new()
		cfg.load(Explorer.PREFS)
		cfg.set_value("view", key, value)
		cfg.save(Explorer.PREFS)
	get_tree().call_group(Explorer.GROUP, "option_changed", key, value)


func _explorer() -> Array:
	return [
		{"rows": [
			{"title": "Show as", "sub": "How a folder's contents are laid out.", "glyph": "grid", "keys": "view details icons list",
				"control": _choice(["Details", "Icons"], 1 if _explorer_option("mode", "details") == "icons" else 0, func(i: int) -> void:
					_set_explorer("mode", ["details", "icons"][i]))},
			{"title": "Hidden items", "sub": "Shows files and folders that are marked hidden.", "glyph": "eye", "keys": "dot files show",
				"control": _switch(_explorer_option("hidden", false), func(on: bool) -> void: _set_explorer("hidden", on))},
			{"title": "Preview pane", "sub": "Shows the selected file beside the list.", "glyph": "sidebar", "keys": "details panel",
				"control": _switch(_explorer_option("preview", false), func(on: bool) -> void: _set_explorer("preview", on))},
			{"title": "Open text files here", "sub": "A double-click opens text and code in the Text Editor, not in another program.", "glyph": "note", "keys": "editor notepad default program",
				"control": _switch(_explorer_option("editor", true), func(on: bool) -> void: _set_explorer("editor", on))},
			{"title": "Search subfolders", "sub": "Looks through the folders inside this one as well.", "glyph": "search", "keys": "find recursive deep",
				"control": _switch(_explorer_option("search_subfolders", false), func(on: bool) -> void: _set_explorer("search_subfolders", on))},
		]},
		{"rows": [
			{"title": "File Explorer", "sub": "Browses the real files on this computer.", "glyph": "folder", "keys": "open launch start app files finder",
				"control": _action("Open", open_explorer)},
		]},
	]


func open_explorer() -> Node:
	var at := get_window().position + Vector2i(60, 60)
	var explorer := Explorer.open_hosted(self, Look.theme_id(), Look.win, at, Vector2i(1000, 660))
	for key in ["mode", "hidden", "preview", "search_subfolders"]:
		var value: Variant = _explorer_option(key, null)
		if value != null:
			explorer.option_changed(key, value)
	return explorer


# --- System and About ------------------------------------------------------

func system_facts() -> Array:
	var screen := get_window().current_screen
	var size_ := DisplayServer.screen_get_size(screen)
	var memory: int = OS.get_memory_info().get("physical", 0)
	var facts := [
		["Device", [
			["Name", OS.get_environment("COMPUTERNAME") if OS.has_environment("COMPUTERNAME") else OS.get_environment("HOSTNAME")],
			["System", ("%s %s" % [OS.get_distribution_name(), OS.get_version_alias()]).strip_edges()],
			["Processor", OS.get_processor_name()],
			["Cores", str(OS.get_processor_count())],
			["Memory", "%.1f GB" % (memory / 1073741824.0) if memory > 0 else ""],
		]],
		["Display", [
			["Size", "%d × %d" % [size_.x, size_.y]],
			["Scale", "%d%%" % roundi(DisplayServer.screen_get_scale(screen) * 100.0)],
			["Refresh rate", "%d Hz" % roundi(DisplayServer.screen_get_refresh_rate(screen))],
			["Graphics", RenderingServer.get_video_adapter_name()],
			["Renderer", "%s (%s)" % [RenderingServer.get_current_rendering_method().capitalize(), RenderingServer.get_current_rendering_driver_name()]],
		]],
		["Region", [
			["Language", "%s (%s)" % [TranslationServer.get_locale_name(OS.get_locale()), OS.get_locale()]],
			["System mode", "Dark" if Look.system_dark() else "Light"],
		]],
	]
	return facts


func _system() -> Array:
	var out := []
	var plain := ""
	for group in system_facts():
		var rows := []
		for fact in group[1]:
			if fact[1] != "":
				rows.append({"title": fact[0], "glyph": "info", "keys": "about device computer " + group[0], "control": _value(fact[1])})
				plain += "%s: %s\n" % [fact[0], fact[1]]
		out.append({"title": group[0], "rows": rows})
	out.append({"rows": [{"title": "Copy details", "sub": "Puts everything on this page on the clipboard.", "glyph": "copy", "keys": "clipboard",
		"control": _action("Copy", func() -> void: DisplayServer.clipboard_set(plain))}]})
	return out


func _about() -> Array:
	var name := UI.vbox([UI.label("Desktop UI", "TitleLabel"), UI.label("Desktop themes for Godot, and apps built with them.", "SecondaryLabel")], 2)
	var head := UI.hbox([UI.icon_rect(UI.tile("grid", Look.accent_color(), 52)), UI.center_v(name)], 16)
	var link := LinkButton.new()
	link.text = REPOSITORY.trim_prefix("https://")
	link.tooltip_text = "Opens in your browser"
	link.pressed.connect(func() -> void: OS.shell_open(REPOSITORY))
	return [
		{"rows": [{"wide": UI.margin(head, 2, 4, 0, 10)}]},
		{"rows": [
			{"title": "Themes", "glyph": "sun", "control": _value("%d, each in light and dark" % Look.FAMILIES.size())},
			{"title": "Apps", "glyph": "grid", "control": _value("File Explorer, Text Editor, Calculator, Settings")},
			{"title": "Engine", "glyph": "gear", "keys": "version", "control": _value("Godot %s" % Engine.get_version_info().string)},
			{"title": "Font", "glyph": "text_size", "keys": "typeface inter", "control": _value("Inter, under the SIL Open Font License")},
			{"title": "Source", "glyph": "globe", "keys": "github code website", "control": link},
		]},
	]


# --- Theme cards -----------------------------------------------------------

## A small picture of a theme with its name under it.
class ThemeCard extends Button:
	const PICTURE := Vector2(116, 72)
	var _look: Theme
	var _mine: Theme
	var _name: String
	var _chosen: bool

	func _init(id: String, title: String, look: Theme, mine: Theme, chosen: bool) -> void:
		_look = look
		_mine = mine
		_name = title
		_chosen = chosen
		name = id
		flat = true
		focus_mode = FOCUS_NONE
		tooltip_text = title
		for s in ["normal", "hover", "pressed", "focus", "hover_pressed"]:
			add_theme_stylebox_override(s, StyleBoxEmpty.new())
		custom_minimum_size = PICTURE + Vector2(0, 24)
		mouse_entered.connect(queue_redraw)
		mouse_exited.connect(queue_redraw)

	func _fill(type: String, fallback: Color) -> Color:
		var style := _look.get_stylebox("panel", type)
		if style is StyleBoxFlat:
			return (style as StyleBoxFlat).bg_color
		return style.get_meta("bg", fallback) if style else fallback

	func _draw() -> void:
		var accent := _look.get_color("font_color", "LinkButton")
		var ink := _look.get_color("font_color", "Label")
		var window := Color(_fill("WindowFrame", Color.WHITE), 1.0)
		var side := _fill("SidebarPanel", window)
		side = window.blend(side)
		var mine_accent := _mine.get_color("font_color", "LinkButton")
		var mine_ink := _mine.get_color("font_color", "Label")
		var box := StyleBoxFlat.new()
		box.set_corner_radius_all(8)
		box.corner_detail = 8
		box.anti_aliasing_size = 0.6
		box.bg_color = window
		box.set_border_width_all(2 if _chosen else 1)
		box.border_color = mine_accent if _chosen else Color(mine_ink, 0.3 if is_hovered() else 0.16)
		var r := Rect2(Vector2.ZERO, PICTURE)
		draw_style_box(box, r)
		# A sidebar, a selected row, some lines and a button.
		var bar := StyleBoxFlat.new()
		bar.bg_color = side.darkened(0.04) if side.is_equal_approx(window) else side
		bar.corner_radius_top_left = 6
		bar.corner_radius_bottom_left = 6
		draw_style_box(bar, Rect2(2, 2, 34, PICTURE.y - 4))
		var pill := StyleBoxFlat.new()
		pill.set_corner_radius_all(3)
		pill.bg_color = accent
		draw_style_box(pill, Rect2(7, 12, 24, 7))
		pill.bg_color = Color(ink, 0.25)
		draw_style_box(pill, Rect2(7, 25, 20, 4))
		draw_style_box(pill, Rect2(7, 34, 22, 4))
		pill.bg_color = Color(ink, 0.8)
		draw_style_box(pill, Rect2(46, 12, 34, 5))
		pill.bg_color = Color(ink, 0.25)
		draw_style_box(pill, Rect2(46, 24, 58, 4))
		draw_style_box(pill, Rect2(46, 33, 44, 4))
		pill.bg_color = accent
		pill.set_corner_radius_all(5 if _look.get_stylebox("normal", "Button").get_meta("radii", [4])[0] < 12 else 8)
		draw_style_box(pill, Rect2(76, 48, 30, 14))
		var font := _mine.get_font("bold_font" if false else "font", "SectionLabel" if _chosen else "Label")
		var size_ := _mine.get_font_size("font_size", "CaptionLabel")
		draw_string(font, Vector2(0, PICTURE.y + 17), _name, HORIZONTAL_ALIGNMENT_CENTER, PICTURE.x, size_, mine_accent.lerp(mine_ink, 0.25) if _chosen else mine_ink)
