extends Control
## The showcase for the web: everything in the one canvas a browser gives it.
## The control panel sits beside a mock of the theme's window, both over the
## wallpaper. The desktop showcase (main.gd) uses two real windows instead.
##
## Below the demo screens the panel lists the apps: the text editor, the
## calculator and the settings app run here for real, each inside the mock
## window, and Settings restyles the whole page. The file explorer is left
## out, as a browser has no files for it to browse.
##
## The page is drawn at the screen's pixel density, so the panel is always
## its natural size. The mock window is shown at its natural size too where
## there is room, and is otherwise scaled down to fit. On a narrow page, such
## as a phone held upright, the panel becomes a compact bar above the window.
##
## This is the main scene of web exports (`run/main_scene.web` in
## project.godot). To try it on the desktop:
##   godot --path . res://showcase/web.tscn

const UI := preload("res://showcase/ui.gd")
const Stage := preload("res://showcase/stage.gd")
const Look := preload("res://apps/look.gd")
## The apps, listed after the screens: id, name, glyph, script.
const APPS := [
	{"id": "editor", "name": "Text Editor", "glyph": "note", "script": preload("res://apps/editor/editor.gd")},
	{"id": "calculator", "name": "Calculator", "glyph": "calculator", "script": preload("res://apps/calculator/calculator.gd")},
	{"id": "settings_app", "name": "Settings app", "glyph": "gear", "script": preload("res://apps/settings/settings.gd")},
]
## What the text editor opens with, as a browser has no files to open.
const SAMPLES := [
	["welcome.md", "# Text Editor\n\nThis is the real editor, running in your browser.\n\n- Type here. A dot on the tab marks unsaved changes.\n- Ctrl+F finds, Ctrl+H replaces, Ctrl+G goes to a line.\n- File > Open brings in a file of your own; Download saves one.\n- The other tab shows colours for code.\n\nPick Settings in the panel to change the theme, the accent colour\nand the text size of everything on this page.\n"],
	["player.gd", "extends CharacterBody2D\n## Moves with the arrow keys and jumps with Space.\n\nconst SPEED := 220.0\nconst JUMP := -380.0\n\nvar coins := 0\n\n\nfunc _physics_process(delta: float) -> void:\n\tif not is_on_floor():\n\t\tvelocity += get_gravity() * delta\n\tif Input.is_action_just_pressed(\"ui_accept\") and is_on_floor():\n\t\tvelocity.y = JUMP\n\tvar direction := Input.get_axis(\"ui_left\", \"ui_right\")\n\tvelocity.x = direction * SPEED if direction else move_toward(velocity.x, 0, SPEED)\n\tmove_and_slide()\n\n\nfunc collect(value: int = 1) -> void:\n\tcoins += value\n\tprint(\"Coins: %d\" % coins)  # shown in the output\n"],
]
const THEMES := Stage.THEMES
const SCREENS := Stage.SCREENS
const SOURCE := "https://github.com/hxkhan/desktop-ui"
const PANEL_WIDTH := 252
## The mock window is no bigger than this, the size of the desktop showcase's
## window; on a larger page the panel and the window sit together in the middle.
const WINDOW_MAX := Vector2(1280, 800)
## The mock window is laid out at least this tall, then scaled if need be.
const WINDOW_MIN_HEIGHT := 620.0
const GAP := 20
const EDGE := 24
## Pages narrower than this get the compact bar above the window.
const NARROW := 760.0
## Open stand-ins for the system fonts a browser can't supply, by weight.
const WEB_FONTS := {
	400: "res://fonts/Selawik-Regular.ttf",
	600: "res://fonts/Selawik-Semibold.ttf",
}

## For code, in place of the system's fixed-width font.
const CODE_FONT := "res://fonts/JetBrainsMono-Regular.ttf"
## Has the symbols the stand-ins lack.
const SYMBOL_FONT := "res://addons/desktop_ui/fonts/Inter-Regular.ttf"

var _theme_index := 0
var _screen_index := 0
var _win := false
var _narrow := false
var _wallpaper: ColorRect
var _panel: Control
var _slot: Control  # holds the mock window; scaled to fit the page
var _mock: Control
var _apps := {}  # id -> the app, kept while another screen is shown
var _screens: ItemList
var _app_list: ItemList
var _code_font: FontVariation


func _ready() -> void:
	_wallpaper = Stage.make_wallpaper()
	add_child(_wallpaper)
	# Glass panels blur this copy of the wallpaper, taken before the windows
	# are drawn, so they see through to it rather than blurring their own fill.
	var copy := BackBufferCopy.new()
	copy.copy_mode = BackBufferCopy.COPY_MODE_VIEWPORT
	add_child(copy)
	# Start on the visitor's own look. The apps follow the shared look
	# (apps/look.gd), which Settings changes; nothing here is saved.
	_theme_index = Stage.system_theme()
	_win = THEMES[_theme_index].get("win", false)
	Look.persist = false
	Look.start()
	if OS.has_feature("web") or OS.get_cmdline_user_args().has("--web-fonts"):
		Look.prepare = _swap_system_fonts
	Look.set_theme_id(THEMES[_theme_index].id)
	Look.win = _win
	add_to_group(Look.GROUP)
	_slot = Control.new()
	add_child(_slot)
	get_window().size_changed.connect(_arrange)
	_show()


## A theme by id, with the accent colour and text size chosen in Settings.
func _theme(id: String) -> Theme:
	return Look.theme_for(id)


## In a browser, fonts that ask for the system's own are swapped for bundled
## ones, as there is no system font to find there.
func _swap_system_fonts(target: Theme) -> void:
	if target.default_font is SystemFont:
		target.default_font = _web_font(target.default_font)
	for type in target.get_font_type_list():
		for item in target.get_font_list(type):
			var font := target.get_font(item, type)
			if font is SystemFont:
				target.set_font(item, type, _web_font(font))


## The bundled font to use for a system one.
func _web_font(wanted: SystemFont) -> Font:
	if "monospace" in wanted.font_names:
		if _code_font == null:
			_code_font = FontVariation.new()
			_code_font.base_font = load(CODE_FONT)
			# Without its ligatures: "->" stays two characters, as typed.
			var text := TextServerManager.get_primary_interface()
			_code_font.opentype_features = {text.name_to_tag("calt"): 0, text.name_to_tag("liga"): 0}
			_code_font.fallbacks = [load(SYMBOL_FONT)]
		return _code_font
	var font: FontFile = load(WEB_FONTS[600 if wanted.font_weight >= 500 else 400])
	# Selawik has no minus sign or other mathematical symbols; Inter does.
	if font.fallbacks.is_empty():
		font.fallbacks = [load(SYMBOL_FONT)]
	return font


## A selector changed. "screen" counts on from the demo screens into APPS.
func _on_selected(what: String, i: int) -> void:
	match what:
		"screen":
			_screen_index = i
			# One list each for screens and apps: only one of them has the choice.
			if _screens and i >= SCREENS.size():
				_screens.deselect_all()
			if _app_list and i < SCREENS.size():
				_app_list.deselect_all()
			_show.call_deferred()
		"theme", "win":
			if what == "theme":
				_theme_index = i
			else:
				_win = i == 1
			Look.set_theme_id(THEMES[_theme_index].id)
			Look.win = _win
			Look.announce.call_deferred(get_tree())


## The look changed: here, or in the Settings app.
func _look_changed() -> void:
	var changed_elsewhere := false
	for i in THEMES.size():
		if THEMES[i].id == Look.theme_id() and (i != _theme_index or Look.win != _win):
			_theme_index = i
			_win = Look.win
			changed_elsewhere = true
	if changed_elsewhere:
		_build_panel()
	_show()


## Shows the chosen screen or app in the chosen theme and OS style.
func _show() -> void:
	var info: Dictionary = THEMES[_theme_index]
	Stage.paint_wallpaper(_wallpaper, info)
	if _mock and not _mock in _apps.values():
		_mock.queue_free()
	for app: Control in _apps.values():
		app.visible = false
		# Out of sight, an app must not answer the keyboard either.
		app.process_mode = Node.PROCESS_MODE_DISABLED
	var shown := _theme(info.id)
	# Set before the window goes in, so that it is built in this theme.
	_slot.theme = shown
	if _screen_index < SCREENS.size():
		_mock = Stage.make_mock_window(shown, _screen_index, _win)
		_slot.add_child(_mock)
	else:
		_mock = _app(APPS[_screen_index - SCREENS.size()])
		_mock.visible = true
		_mock.process_mode = Node.PROCESS_MODE_INHERIT
	_mock.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_arrange()


## An app, made the first time it is asked for and kept from then on, so
## that what was typed in it is still there on coming back.
func _app(info: Dictionary) -> Control:
	if not _apps.has(info.id):
		var app: Control = info.script.new()
		app.embedded = true
		if info.id == "editor":
			app.samples = SAMPLES
		_slot.add_child(app)
		app.size_wanted.connect(_arrange)
		_apps[info.id] = app
	return _apps[info.id]


## What the shown window needs at the least, and the size it asks to be
## (zero for as large as there is room for).
func _wants() -> Array:
	if _mock in _apps.values():
		return [_mock.minimum_size(), Vector2(_mock.wanted_size)]
	return [_mock.get_combined_minimum_size(), Vector2.ZERO]


## Places the panel and the window for the page as it is now.
func _arrange() -> void:
	var window := get_window()
	var density := maxf(DisplayServer.screen_get_scale(window.current_screen), 1.0) if OS.has_feature("web") else 1.0
	window.content_scale_factor = density
	var page := Vector2(window.size) / density
	var narrow := page.x < NARROW
	if _panel == null or narrow != _narrow:
		_narrow = narrow
		_build_panel()
	var panel_size := _panel.get_combined_minimum_size()

	# The room the window may take.
	var room: Rect2
	if narrow:
		_panel.position = Vector2(10, 10)
		_panel.size = Vector2(page.x - 20, panel_size.y)
		var top := panel_size.y + 22
		room = Rect2(10, top, page.x - 20, page.y - top - 14)
	else:
		room = Rect2(EDGE + PANEL_WIDTH + GAP, EDGE, page.x - EDGE * 2 - PANEL_WIDTH - GAP, page.y - EDGE - 36)
	if _mock == null or room.size.x < 40 or room.size.y < 40:
		return

	# Its natural size, and how far that has to shrink to fit.
	var wants := _wants()
	var need: Vector2 = wants[0]
	var fixed: Vector2 = wants[1]
	if fixed != Vector2.ZERO:
		need = need.max(fixed)
	else:
		need.y = maxf(need.y, WINDOW_MIN_HEIGHT)
	var shrink := minf(1.0, minf(room.size.x / need.x, room.size.y / need.y))
	# A narrow page is tall: let the window use the height.
	var most := Vector2(WINDOW_MAX.x, 1400.0) if narrow else WINDOW_MAX
	var natural := (room.size / shrink).min(most).max(need) if fixed == Vector2.ZERO else need
	var shown := natural * shrink
	_slot.size = natural
	_slot.scale = Vector2(shrink, shrink)
	if narrow:
		_slot.position = (room.position + Vector2((room.size.x - shown.x) / 2, 0)).round()
	else:
		# The panel and the window together, in the middle of the page.
		var left := roundf(maxf(EDGE, (page.x - (PANEL_WIDTH + GAP + shown.x)) / 2))
		var top := roundf(room.position.y + maxf(0, (room.size.y - shown.y) / 2))
		_panel.position = Vector2(left, top)
		_panel.size = Vector2(PANEL_WIDTH, panel_size.y)
		_slot.position = Vector2(left + PANEL_WIDTH + GAP, top)


## The control panel: a card with the selectors, or on a narrow page a
## compact bar with all three as drop-downs.
func _build_panel() -> void:
	if _panel:
		_panel.queue_free()
	_screens = null
	_app_list = null
	var panel_theme := _theme("fluent_%s" % ("dark" if Stage.system_dark() else "light"))
	var source := LinkButton.new()
	source.text = "Source on GitHub"
	source.underline = LinkButton.UNDERLINE_MODE_ON_HOVER
	source.pressed.connect(func() -> void: OS.shell_open(SOURCE))
	var rows: Control
	if _narrow:
		var themes := _drop_down(THEMES.map(func(t: Dictionary) -> String: return t.name), _theme_index, "theme")
		var styles := _drop_down(["macOS layout", "Windows layout"], 1 if _win else 0, "win")
		var screens := _drop_down((SCREENS + APPS).map(func(s: Dictionary) -> String: return s.name), _screen_index, "screen")
		source.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		rows = UI.vbox([
			UI.hbox([UI.label("Desktop UI", "SectionLabel"), UI.spacer(), source], 8),
			UI.hbox([themes, styles], 8),
			screens,
		], 8)
		rows = UI.margin(rows, 12, 10, 12, 12)
	else:
		var selectors := Stage.make_selectors(panel_theme, _theme_index, _screen_index, _win, _on_selected)
		_screens = selectors.get_child(selectors.get_child_count() - 1)
		_app_list = ItemList.new()
		_app_list.auto_height = true
		_app_list.focus_mode = Control.FOCUS_NONE
		for a in APPS:
			_app_list.add_item(a.name, UI.icon(panel_theme, a.glyph, "Icons"))
		if _screen_index >= SCREENS.size():
			_app_list.select(_screen_index - SCREENS.size())
		_app_list.item_selected.connect(func(i: int) -> void: _on_selected("screen", SCREENS.size() + i))
		selectors.add_child(UI.spacer(Vector2(0, 4)))
		selectors.add_child(UI.label("Apps", "CaptionLabel"))
		selectors.add_child(_app_list)
		rows = UI.vbox([
			UI.label("Desktop UI", "SectionLabel"),
			UI.label("Themes for Godot", "CaptionLabel"),
			UI.spacer(Vector2(0, 6)),
			selectors,
			UI.spacer(Vector2(0, 6)),
			source,
		], 6)
		rows = UI.margin(rows, 16, 14, 16, 16)
	var panel := PanelContainer.new()
	panel.add_child(rows)
	panel.theme = panel_theme
	# The theme's window panel carries a shadow sized for a full window, which
	# is a dark slab behind something this small. A lighter one of its own.
	var frame := panel_theme.get_stylebox("panel", "WindowFrame")
	var card := StyleBoxFlat.new()
	card.bg_color = frame.get_meta("bg", Color(0.13, 0.13, 0.13))
	card.set_corner_radius_all(int((frame.get_meta("radii", [8.0]) as Array)[0]))
	card.corner_detail = 12
	card.shadow_color = Color(0, 0, 0, 0.22)
	card.shadow_size = 16
	card.shadow_offset = Vector2(0, 5)
	panel.add_theme_stylebox_override("panel", card)
	add_child(panel)
	_panel = panel


func _drop_down(items: Array, selected: int, what: String) -> OptionButton:
	var button := OptionButton.new()
	for item in items:
		button.add_item(item)
	button.selected = selected
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.clip_text = true
	button.item_selected.connect(func(i: int) -> void: _on_selected(what, i))
	return button
