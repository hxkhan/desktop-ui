extends Control
## Theme showcase: pick a theme, an OS style and a demo screen.
##
## On Windows this is two windows. This one is a small control panel with
## the selectors, in the system's own title bar and in the Windows theme that
## matches the system's light or dark mode. It drives the showcase window
## (stage.gd), whose frame is the demo itself.
##
## Elsewhere, for captures, and with --single-window, it is one window: the
## selectors float over a wallpaper above a mock window.
##
## Screenshot mode (used to review themes):
##   godot --path . -- --shot-all=<dir>            every theme x screen
##   godot --path . -- --theme=<id> --screen=<id> --shot=<file.png>
##   add --os=mac|win to pick the OS style (default: the theme's own)
##   add --hover=x,y to move the pointer there first (--click to press it too)
##   add --scale=2 for a high-DPI capture, --size=WxH for another window size
##   add --popup=files|alert|color to capture the Dialogs screen with that popup open

const UI := preload("res://showcase/ui.gd")
const Stage := preload("res://showcase/stage.gd")
const Explorer := preload("res://explorer/explorer.gd")
const Frame := preload("res://addons/desktop_ui/native/window_chrome.gd")
const Look := preload("res://apps/look.gd")
const App := preload("res://apps/app.gd")
const Calculator := preload("res://apps/calculator/calculator.gd")
const Settings := preload("res://apps/settings/settings.gd")
const Editor := preload("res://apps/editor/editor.gd")
const THEMES := Stage.THEMES
const SCREENS := Stage.SCREENS
const PANEL_SIZE := Vector2i(300, 532)
const STAGE_SIZE := Vector2i(1280, 800)

var _theme_index := 0
var _screen_index := 0
## OS style: window chrome and demo layouts. Independent of the theme.
var _win := false
var _wallpaper: ColorRect
var _chrome: Control
var _stage: Stage  # the showcase window's contents, in two-window mode
var _popup := ""


func _ready() -> void:
	var args := _args()
	var two_windows := Frame.wanted()
	for flag in ["shot", "shot-all", "size", "scale", "single-window", "native-frame"]:
		two_windows = two_windows and not args.has(flag)
	if not two_windows:
		_wallpaper = Stage.make_wallpaper()
		add_child(_wallpaper)
		# Glass panels blur this copy of the wallpaper, taken before the window
		# is drawn, so they see through the window rather than its own fill.
		var copy := BackBufferCopy.new()
		copy.copy_mode = BackBufferCopy.COPY_MODE_VIEWPORT
		add_child(copy)
	if args.has("size") or args.has("scale"):
		var f := float(args.get("scale", "1"))
		var wh: PackedStringArray = args.get("size", "1280x800").split("x")
		get_window().content_scale_factor = f
		get_window().size = Vector2i(int(int(wh[0]) * f), int(int(wh[1]) * f))
	if args.has("theme"):
		_theme_index = maxi(0, _index_of(THEMES, args.theme))
	elif not args.has("shot") and not args.has("shot-all"):
		# Start on the system's own look. Captures keep a fixed default, so
		# that they come out the same on every machine.
		_theme_index = Stage.system_theme()
	_win = THEMES[_theme_index].get("win", false)
	if args.has("os"):
		_win = args.os == "win"
	if args.has("screen"):
		_screen_index = maxi(0, _index_of(SCREENS, args.screen))
	if args.has("shot") or args.has("shot-all"):
		_popup = args.get("popup", "default")
	if two_windows:
		# The apps opened from here share the look picked here, and can change
		# it (the Settings app); none of it is saved from the showcase.
		Look.persist = false
		Look.start()
		Look.set_theme_id(THEMES[_theme_index].id)
		Look.win = _win
		add_to_group(Look.GROUP)
		_open_stage()
		_build_panel()
		return
	_rebuild()

	if args.has("shot-all"):
		await _shoot_all(args["shot-all"])
		get_tree().quit()
	elif args.has("shot"):
		await _settle()
		if args.has("hover"):
			var xy: PackedStringArray = args.hover.split(",")
			var at := Vector2(float(xy[0]), float(xy[1]))
			var move := InputEventMouseMotion.new()
			move.position = at
			move.global_position = at
			get_viewport().push_input(move)
			if args.has("click"):
				var press := InputEventMouseButton.new()
				press.button_index = MOUSE_BUTTON_LEFT
				press.pressed = true
				press.position = at
				press.global_position = at
				get_viewport().push_input(press)
			# Long enough for a tooltip to appear.
			await get_tree().create_timer(1.2).timeout
			await _settle()
		_save(args.shot)
		get_tree().quit()


func _rebuild() -> void:
	var info: Dictionary = THEMES[_theme_index]
	theme = load("res://addons/desktop_ui/themes/%s.tres" % info.id)
	Stage.paint_wallpaper(_wallpaper, info)

	if _chrome:
		_chrome.queue_free()

	# Switcher bar.
	var themes := OptionButton.new()
	for t in THEMES:
		themes.add_item(t.name)
	themes.selected = _theme_index
	themes.item_selected.connect(func(i: int) -> void:
		_theme_index = i
		_rebuild.call_deferred())
	var styles := OptionButton.new()
	styles.add_item("macOS layout")
	styles.add_item("Windows layout")
	styles.selected = 1 if _win else 0
	styles.tooltip_text = "Window chrome and demo layouts"
	styles.item_selected.connect(func(i: int) -> void:
		_win = i == 1
		_rebuild.call_deferred())
	var names := SCREENS.map(func(s: Dictionary) -> String: return s.name)
	var tabs := UI.segmented(names, _screen_index)
	(tabs.get_child(0) as TabBar).tab_changed.connect(func(i: int) -> void:
		_screen_index = i
		_rebuild.call_deferred())
	var bar := UI.glass(theme, "GlassBar", UI.margin(UI.hbox([themes, styles, tabs], 8), 6, 4, 6, 4), 3.0)
	bar.size_flags_horizontal = Control.SIZE_SHRINK_CENTER

	var window := Stage.make_mock_window(theme, _screen_index, _win, _popup)
	var root := UI.margin(UI.vbox([bar, window], 16), 36, 18, 36, 40)
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(root)
	_chrome = root


# --- Two windows -------------------------------------------------------------

## Opens the showcase window beside where the control panel will sit.
func _open_stage() -> void:
	var area := DisplayServer.screen_get_usable_rect(get_window().current_screen)
	var gap := 16
	var total := PANEL_SIZE.x + gap + STAGE_SIZE.x
	var corner := area.position + Vector2i(maxi(24, (area.size.x - total) / 2), maxi(48, (area.size.y - STAGE_SIZE.y) / 2))
	var panel := get_window()
	panel.title = "Desktop UI"
	panel.unresizable = true
	panel.size = PANEL_SIZE
	panel.position = corner

	var window := Window.new()
	# A real window of its own; this can only be set while it is hidden.
	window.visible = false
	window.force_native = true
	window.gui_embed_subwindows = true
	window.borderless = true
	window.size = Vector2i(mini(STAGE_SIZE.x, area.size.x - PANEL_SIZE.x - gap - 48), mini(STAGE_SIZE.y, area.size.y - 96))
	window.position = corner + Vector2i(PANEL_SIZE.x + gap, 0)
	window.close_requested.connect(get_tree().quit)
	add_child(window)
	window.show()
	_stage = Stage.new()
	_stage.show_state(_theme_index, _screen_index, _win)
	_stage.close_pressed.connect(get_tree().quit)
	# Added once the window exists, so that the frame can take hold of it.
	window.add_child(_stage)


## The selectors, laid out as a small settings window.
func _build_panel() -> void:
	theme = load("res://addons/desktop_ui/themes/fluent_%s.tres" % ("dark" if Stage.system_dark() else "light"))
	if _chrome:
		_chrome.queue_free()
	var selectors := Stage.make_selectors(theme, _theme_index, _screen_index, _win, func(what: String, i: int) -> void:
		match what:
			"theme": _theme_index = i
			"win": _win = i == 1
			"screen":
				_screen_index = i
				_stage.show_state(_theme_index, _screen_index, _win)
				return
		_apply())
	# The apps built with these themes, in the theme and layout chosen here.
	# They are real (the explorer works on real files), so each is a window
	# of its own and not one of the screens.
	var apps := UI.vbox([UI.label("Apps", "CaptionLabel")], 6)
	for a in [
		["File Explorer", "folder", "Browses the real files on this computer", _open_explorer],
		["Text Editor", "note", "Tabs, find and replace, and colours for code", _open_app.bind(Editor, Vector2i(900, 640))],
		["Calculator", "calculator", "Standard and scientific, with memory and history", _open_app.bind(Calculator, Vector2i(332, 580))],
		["Settings", "gear", "Changes the theme, accent colour and text size of everything here", _open_app.bind(Settings, Vector2i(960, 660))],
	]:
		var b := Button.new()
		b.text = a[0]
		b.icon = UI.icon(theme, a[1], "Icons")
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.tooltip_text = a[2]
		b.pressed.connect(a[3])
		apps.add_child(b)
	var rows := UI.vbox([selectors, UI.spacer(Vector2(0, 6)), apps], 6)
	var root := UI.panel("WindowBackground", UI.margin(rows, 16, 14, 16, 16))
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(root)
	_chrome = root


## A selector changed: everything that is open follows.
func _apply() -> void:
	Look.set_theme_id(THEMES[_theme_index].id)
	Look.win = _win
	Look.announce(get_tree())


## The look changed, here or in the Settings app.
func _look_changed() -> void:
	var index := _index_of(THEMES, Look.theme_id())
	if index >= 0 and (index != _theme_index or Look.win != _win):
		# Changed elsewhere: the selectors must show it.
		_theme_index = index
		_win = Look.win
		_build_panel()
	_stage.show_state(_theme_index, _screen_index, _win)
	Explorer.restyle(self, THEMES[_theme_index].id, _win)


func _open_explorer() -> void:
	var stage := _stage.get_window()
	var id := stage.get_window_id()
	# Each one a step further in, so that they don't cover each other exactly.
	var step := 40 * (1 + get_tree().get_nodes_in_group(Explorer.GROUP).size() % 5)
	var at := DisplayServer.window_get_position(id) + Vector2i(step, step)
	var room := DisplayServer.window_get_size(id) - Vector2i(120, 120)
	Explorer.open_hosted(self, THEMES[_theme_index].id, _win, at, Vector2i(mini(1100, room.x), mini(720, room.y)))


func _open_app(script: Script, size_: Vector2i) -> void:
	var id := _stage.get_window().get_window_id()
	var step := 40 * (1 + get_tree().get_nodes_in_group(Look.GROUP).size() % 5)
	App.open(self, script, DisplayServer.window_get_position(id) + Vector2i(step + 40, step), size_)


func _args() -> Dictionary:
	var out := {}
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--"):
			var kv := a.substr(2).split("=", true, 1)
			out[kv[0]] = kv[1] if kv.size() > 1 else ""
	return out


func _index_of(list: Array, id: String) -> int:
	for i in list.size():
		if list[i].id == id:
			return i
	return -1


func _settle() -> void:
	for i in 8:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw


func _save(path: String) -> void:
	get_viewport().get_texture().get_image().save_png(path)
	print("saved ", path)


func _shoot_all(dir: String) -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	for t in THEMES.size():
		for s in SCREENS.size():
			_theme_index = t
			_screen_index = s
			_win = THEMES[t].get("win", false)
			_rebuild()
			await _settle()
			_save("%s/%s_%s.png" % [dir, THEMES[t].id, SCREENS[s].id])
