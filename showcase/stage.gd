extends Control
## The showcase as a window of its own: the window itself is the demo. Its
## frame is the theme's window, its title bar and buttons are real, and it
## resizes, maximises and snaps like any other window.
##
## A wallpaper fills the window behind everything, so that themes with glass
## have something to blur; it shows only through translucent panels.
## The control panel (main.gd) picks what is shown, with `show_state`.

const UI := preload("res://showcase/ui.gd")
const Frame := preload("res://native/window_chrome.gd")
const Look := preload("res://apps/look.gd")
const TrafficLights := preload("res://showcase/traffic_lights.gd")
const CaptionButtons := preload("res://showcase/caption_buttons.gd")
## How much of the top of a macOS-style window moves it, where no control is
## in the way.
const MAC_BAR := 52.0

const THEMES := [
	{"id": "macos27_light", "name": "macOS 27 · Light", "wall": ["0b3fae", "3f9bf0", "d9ecff", "06246e"]},
	{"id": "macos27_dark", "name": "macOS 27 · Dark", "wall": ["0a1440", "23408f", "6f7fd6", "04071c"]},
	{"id": "fluent_light", "name": "Windows 11 · Light", "win": true, "wall": ["0a4fb0", "4aa3ee", "cfe6ff", "0b2a78"]},
	{"id": "fluent_dark", "name": "Windows 11 · Dark", "win": true, "wall": ["061b4a", "123e9c", "3f7fe0", "030a22"]},
	{"id": "cupertino_light", "name": "Cupertino · Light", "wall": ["3b3b3b", "444444", "505050", "333333"]},
	{"id": "cupertino_dark", "name": "Cupertino · Dark", "wall": ["101012", "17171a", "202024", "0a0a0c"]},
	{"id": "adwaita_light", "name": "Adwaita · Light", "win": true, "wall": ["1a5fb4", "62a0ea", "d5e6fb", "123f7c"]},
	{"id": "adwaita_dark", "name": "Adwaita · Dark", "win": true, "wall": ["16103a", "3a2f8a", "7d6fd8", "090620"]},
	{"id": "material_light", "name": "Material 3 · Light", "win": true, "wall": ["5a3fb0", "9a80e8", "ece2ff", "33207a"]},
	{"id": "material_dark", "name": "Material 3 · Dark", "win": true, "wall": ["1c1238", "44307e", "8f74d6", "0b0718"]},
]

const SCREENS := [
	{"id": "controls", "name": "Controls", "script": preload("res://showcase/screens/controls.gd")},
	{"id": "settings", "name": "Settings", "script": preload("res://showcase/screens/settings.gd")},
	{"id": "files", "name": "Files", "script": preload("res://showcase/screens/files.gd")},
	{"id": "dialogs", "name": "Dialogs", "script": preload("res://showcase/screens/dialogs.gd")},
	{"id": "states", "name": "States", "script": preload("res://showcase/screens/states.gd")},
]

## The close button was pressed.
signal close_pressed

var theme_index := 0
var screen_index := 0
var win := false
var _wallpaper: ColorRect
var _frame: Frame
var _content: Control
var _anchor: Control  # tells the frame how tall that bar is


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_wallpaper = make_wallpaper()
	add_child(_wallpaper)
	# Glass panels blur this copy of the wallpaper, taken before the window is
	# drawn, so they see through the window rather than blurring its own fill.
	var copy := BackBufferCopy.new()
	copy.copy_mode = BackBufferCopy.COPY_MODE_VIEWPORT
	add_child(copy)
	if Frame.wanted():
		_frame = Frame.new()
		_frame.close_pressed.connect(close_pressed.emit)
		add_child(_frame)
		_anchor = Control.new()
		_anchor.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_anchor.size = Vector2(0, MAC_BAR)
		add_child(_anchor)
	rebuild()


static func make_wallpaper() -> ColorRect:
	var rect := ColorRect.new()
	rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://showcase/wallpaper.gdshader")
	rect.material = mat
	return rect


## Colours a wallpaper for one of THEMES.
static func paint_wallpaper(rect: ColorRect, info: Dictionary) -> void:
	var mat: ShaderMaterial = rect.material
	for i in 4:
		mat.set_shader_parameter("color_" + "abcd"[i], Color(info.wall[i]))
	mat.set_shader_parameter("flow", 0.0 if info.id.begins_with("cupertino") else 1.0)


## The theme to start on: the one for the system this runs on (in a browser,
## the visitor's system), in its light or dark mode. Windows gets Windows 11,
## Linux gets Adwaita, Android gets Material 3 and everything else macOS 27.
static func system_theme() -> int:
	var family := "macos27_"
	if OS.get_name() == "Windows" or OS.has_feature("web_windows"):
		family = "fluent_"
	elif OS.get_name() == "Android" or OS.has_feature("web_android"):
		family = "material_"
	elif OS.get_name() in ["Linux", "FreeBSD", "NetBSD", "OpenBSD", "BSD"] or OS.has_feature("web_linuxbsd"):
		family = "adwaita_"
	var id := family + ("dark" if system_dark() else "light")
	for i in THEMES.size():
		if THEMES[i].id == id:
			return i
	return 0


## Whether the system, or in a browser the page, asks for dark mode.
static func system_dark() -> bool:
	if OS.has_feature("web"):
		# Godot doesn't report this in a browser; the page can.
		return bool(JavaScriptBridge.eval("window.matchMedia('(prefers-color-scheme: dark)').matches", true))
	return DisplayServer.is_dark_mode_supported() and DisplayServer.is_dark_mode()


## The theme, OS style and screen selectors, as a column for a settings
## panel in `panel_theme`. `changed` is called with "theme", "win" or "screen"
## and the new index (for "win": 1 for the Windows layout, 0 for macOS).
static func make_selectors(panel_theme: Theme, theme_: int, screen: int, windows_layout: bool, changed: Callable) -> VBoxContainer:
	var themes := OptionButton.new()
	for t in THEMES:
		themes.add_item(t.name)
	themes.selected = theme_
	themes.item_selected.connect(func(i: int) -> void: changed.call("theme", i))
	var styles := OptionButton.new()
	styles.add_item("macOS layout")
	styles.add_item("Windows layout")
	styles.selected = 1 if windows_layout else 0
	styles.tooltip_text = "Window chrome and demo layouts"
	styles.item_selected.connect(func(i: int) -> void: changed.call("win", i))
	var screens := ItemList.new()
	screens.auto_height = true
	screens.focus_mode = Control.FOCUS_NONE
	# Icons also keep the names clear of the theme's selection marker, which
	# sits at the left edge of the row.
	var glyphs := {"controls": "sliders", "settings": "gear", "files": "folder", "dialogs": "info", "states": "eye"}
	for sc in SCREENS:
		screens.add_item(sc.name, UI.icon(panel_theme, glyphs.get(sc.id, "grid"), "Icons"))
	if screen < SCREENS.size():
		screens.select(screen)
	screens.item_selected.connect(func(i: int) -> void: changed.call("screen", i))
	return UI.vbox([
		UI.label("Theme", "CaptionLabel"), themes,
		UI.spacer(Vector2(0, 4)),
		UI.label("OS style", "CaptionLabel"), styles,
		UI.spacer(Vector2(0, 4)),
		UI.label("Screen", "CaptionLabel"), screens,
	], 6)


## A demo screen inside a mock of the theme's window, with stand-in window
## buttons: for where the showcase has no window of its own to be the demo.
static func make_mock_window(theme_: Theme, screen_index_: int, windows_layout: bool, popup: String = "") -> PanelContainer:
	var ctx := {"theme": theme_, "popup": popup, "win": windows_layout, "inset": 0 if windows_layout else 38}
	var screen: Control = SCREENS[screen_index_].script.build(ctx)
	var window: PanelContainer
	if windows_layout:
		# Windows: a title bar row with caption buttons above the content.
		# A screen may supply its own title bar content, such as a tab strip.
		var title: HBoxContainer
		if ctx.has("title"):
			title = UI.hbox([ctx.title, UI.spacer(), CaptionButtons.new()], 8)
		else:
			title = UI.hbox([
				UI.spacer(Vector2(14, 0)),
				UI.icon_rect(UI.tile("grid", theme_.get_color("font_color", "LinkButton"), 16)),
				UI.center_v(UI.label(SCREENS[screen_index_].name, "CaptionLabel")),
				UI.spacer(),
				CaptionButtons.new(),
			], 8)
		screen.size_flags_vertical = Control.SIZE_EXPAND_FILL
		window = UI.glass(theme_, "WindowFrame", UI.vbox([title, screen], 0), 6.0, 1.1)
	else:
		window = UI.glass(theme_, "WindowFrame", screen, 6.0, 1.1)
		var lights := TrafficLights.new()
		window.add_child(lights)
		window.sort_children.connect(func() -> void:
			lights.position = Vector2(19, 19)
			lights.size = lights.custom_minimum_size)
	window.size_flags_vertical = Control.SIZE_EXPAND_FILL
	return window


func show_state(theme_: int, screen: int, windows_layout: bool) -> void:
	theme_index = theme_
	screen_index = screen
	win = windows_layout
	if is_node_ready():
		rebuild()


func rebuild() -> void:
	var info: Dictionary = THEMES[theme_index]
	# With the accent colour and text size chosen in the Settings app, if any.
	theme = Look.theme_for(info.id)
	paint_wallpaper(_wallpaper, info)
	get_window().title = "%s · %s" % [SCREENS[screen_index].name, info.name]
	if _content:
		_content.queue_free()

	if _frame:
		_frame.bar_drag = 0.0 if win else MAC_BAR
	var ctx := {"theme": theme, "popup": "", "win": win, "inset": 0 if win else 38}
	var screen: Control = SCREENS[screen_index].script.build(ctx)
	var window: PanelContainer
	if win:
		# Windows: a title bar row above the content, with the window buttons.
		# A screen may supply its own title bar content, such as a tab strip.
		var lead: Array = [ctx.title] if ctx.has("title") else [
			UI.spacer(Vector2(14, 0)),
			UI.icon_rect(UI.tile("grid", theme.get_color("font_color", "LinkButton"), 16)),
			UI.center_v(UI.label(SCREENS[screen_index].name, "CaptionLabel")),
		]
		var title: HBoxContainer
		if _frame:
			var drag := _frame.new_drag_area()
			var buttons := _frame.new_caption_buttons()
			title = UI.hbox(lead + [drag, buttons], 8)
			_frame.track(title, drag, buttons)
		else:
			title = UI.hbox(lead + [UI.spacer(), CaptionButtons.new()], 8)
		screen.size_flags_vertical = Control.SIZE_EXPAND_FILL
		window = UI.glass(theme, "WindowFrame", UI.vbox([title, screen], 0), 6.0, 1.1)
	else:
		window = UI.glass(theme, "WindowFrame", screen, 6.0, 1.1)
		var lights: Control = _frame.new_traffic_lights() if _frame else TrafficLights.new()
		window.add_child(lights)
		window.sort_children.connect(func() -> void:
			lights.position = Vector2(19, 19)
			lights.size = lights.custom_minimum_size)
		if _frame:
			# No strip to hand to Windows here: toolbars reach the top edge.
			# The frame moves the window for presses on empty parts of it.
			_frame.track(_anchor, _anchor)
	# The system draws this window's corners, border and shadow, so the
	# theme's window panel is reduced to its fill.
	var style := theme.get_stylebox("panel", "WindowFrame")
	var fill := StyleBoxFlat.new()
	if style is StyleBoxFlat:
		fill.bg_color = (style as StyleBoxFlat).bg_color
	else:
		fill.bg_color = style.get_meta("bg", theme.get_stylebox("panel", "WindowBackground").get("bg_color"))
	window.add_theme_stylebox_override("panel", fill)
	add_child(window)
	window.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_content = window
