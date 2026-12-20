extends Control
## The showcase for the web: everything in the one canvas a browser gives it.
## The control panel sits to the left of a mock of the theme's window, both
## over the wallpaper. The desktop showcase (main.gd) uses two real windows
## instead, and can open the real file explorer, which a browser can't run.
##
## This is the main scene of web exports (`run/main_scene.web` in
## project.godot). To try it on the desktop:
##   godot --path . res://showcase/web.tscn

const UI := preload("res://showcase/ui.gd")
const Stage := preload("res://showcase/stage.gd")
const THEMES := Stage.THEMES
const SOURCE := "https://github.com/hxkhan/desktop-ui"
## The layout is made for at least this much room, and some screens need
## more; with less, it is scaled down to fit rather than cut off.
const ROOM := Vector2(1180, 680)
const PANEL_WIDTH := 252

var _theme_index := 0
var _screen_index := 0
var _win := false
var _wallpaper: ColorRect
var _layout: Control
var _window_slot: Control  # holds the mock window, in the showcased theme


func _ready() -> void:
	_wallpaper = Stage.make_wallpaper()
	add_child(_wallpaper)
	# Glass panels blur this copy of the wallpaper, taken before the windows
	# are drawn, so they see through to it rather than blurring their own fill.
	var copy := BackBufferCopy.new()
	copy.copy_mode = BackBufferCopy.COPY_MODE_VIEWPORT
	add_child(copy)

	# Start on the visitor's own look.
	_theme_index = Stage.system_theme()
	_win = THEMES[_theme_index].get("win", false)
	var panel_theme: Theme = load("res://themes/fluent_%s.tres" % ("dark" if Stage.system_dark() else "light"))
	var selectors := Stage.make_selectors(panel_theme, _theme_index, _screen_index, _win, func(what: String, i: int) -> void:
		match what:
			"theme": _theme_index = i
			"win": _win = i == 1
			"screen": _screen_index = i
		_show.call_deferred())
	var source := LinkButton.new()
	source.text = "Source on GitHub"
	source.underline = LinkButton.UNDERLINE_MODE_ON_HOVER
	source.pressed.connect(func() -> void: OS.shell_open(SOURCE))
	var rows := UI.vbox([
		UI.label("Desktop UI", "SectionLabel"),
		UI.label("Themes for Godot", "CaptionLabel"),
		UI.spacer(Vector2(0, 6)),
		selectors,
		UI.spacer(Vector2(0, 6)),
		source,
	], 6)
	var panel := UI.panel("WindowFrame", UI.margin(rows, 16, 14, 16, 16))
	panel.theme = panel_theme
	panel.custom_minimum_size.x = PANEL_WIDTH
	panel.size_flags_vertical = Control.SIZE_SHRINK_BEGIN

	_window_slot = MarginContainer.new()
	_window_slot.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_layout = UI.margin(UI.hbox([panel, _window_slot], 20), 24, 24, 28, 36)
	_layout.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_layout)

	get_window().size_changed.connect(_fit)
	_fit()
	_show()


## Shows the chosen screen in the chosen theme and OS style.
func _show() -> void:
	var info: Dictionary = THEMES[_theme_index]
	Stage.paint_wallpaper(_wallpaper, info)
	for old in _window_slot.get_children():
		old.queue_free()
	var shown: Theme = load("res://themes/%s.tres" % info.id)
	# Set before the window goes in, so that it is built in this theme.
	_window_slot.theme = shown
	_window_slot.add_child(Stage.make_mock_window(shown, _screen_index, _win))
	# Screens differ in how much room they need.
	_fit.call_deferred()


## Scales everything to the pixel density of the screen, and down further
## when the page is smaller than the layout needs.
func _fit() -> void:
	var window := get_window()
	var density := maxf(DisplayServer.screen_get_scale(window.current_screen), 1.0) if OS.has_feature("web") else 1.0
	# Whatever the current screen needs at the least, if that is more.
	var room := ROOM.max(_layout.get_combined_minimum_size()) if _layout else ROOM
	var fit := minf(window.size.x / room.x, window.size.y / room.y)
	window.content_scale_factor = clampf(fit, 0.4, density)
