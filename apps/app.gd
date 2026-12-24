extends Control
## What the apps (Calculator, Settings, Text Editor) share: a window in the chosen
## theme and OS layout, with its own title bar and buttons on Windows, that
## follows the shared look (see look.gd) as it changes.
##
## An app extends this, sets `app_title`, `app_glyph` and `min_size`, and
## returns its contents from `build`. Run its scene by itself, or open it from
## another app with `open`. Options after `--` when run by itself:
## `--theme=<id>`, `--os=mac|win`, `--accent=<hex>`, `--text=<points bigger>`, `--no-prefs`,
## `--native-frame`, `--size=<W>x<H>`, `--shot=<file.png>`.

const UI := preload("res://showcase/ui.gd")
const Frame := preload("res://native/window_chrome.gd")
const Look := preload("res://apps/look.gd")
const App := preload("res://apps/app.gd")
const MockFrame := preload("res://apps/mock_frame.gd")
## Height of the strip at the top of a macOS-style window.
const MAC_BAR := 38

var app_title := "App"
var app_glyph := "grid"
var min_size := Vector2i(320, 400)
## The window's size when the app is run by itself.
var start_size := Vector2i(900, 620)
## In the macOS layout, whether the title is shown in a strip of its own at
## the top. Off for an app whose own content reaches the top edge; it then
## leaves `ctx.inset` clear at the top left for the window buttons.
var mac_title_bar := true
## In the Windows layout, whether this draws the title bar. Off for an app
## whose own top row is the title bar (tabs, say): it then makes the window
## buttons and the stretch that moves the window from `ctx.frame`, which is
## null when the system draws the window's frame.
var win_title_bar := true
## Opened by another app: closing the window leaves that app running.
var hosted := false
## Shown inside a page and not in a window of its own (the web demo): it
## draws the theme's window around itself, with stand-in window buttons, and
## is sized by whoever holds it.
var embedded := false
## The size an embedded app asks to be, when it wants a size of its own.
var wanted_size := Vector2i.ZERO
## An embedded app's size, or what it needs at the least, changed.
signal size_wanted
## Options given after `--` when run by itself.
var args := {}
var win := true
var _frame: Node  # the window frame, or its stand-in
var _shell: Control
var _anchor: Control


func _ready() -> void:
	add_to_group(Look.GROUP)
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	if embedded:
		hosted = true
		Look.start()
		_frame = MockFrame.new()
		add_child(_frame)
		started()
		rebuild()
		return
	if not hosted:
		for a in OS.get_cmdline_user_args():
			if a.begins_with("--"):
				var kv := a.substr(2).split("=", true, 1)
				args[kv[0]] = kv[1] if kv.size() > 1 else ""
		if args.has("no-prefs") or args.has("shot"):
			Look.persist = false
		Look.start()
		if args.has("theme"):
			Look.set_theme_id(args.theme)
			Look.win = Look.own_layout(Look.family)
		if args.has("os"):
			Look.win = args.os == "win"
		if args.has("accent"):
			Look.accent = Color(args.accent)
		if args.has("text"):
			Look.bigger = int(args.text)
	var window := get_window()
	window.title = app_title
	window.close_requested.connect(close)
	if Frame.wanted() and not args.has("native-frame"):
		_frame = Frame.new()
		_frame.close_pressed.connect(close)
		add_child(_frame)
		_anchor = Control.new()
		_anchor.mouse_filter = MOUSE_FILTER_IGNORE
		_anchor.size = Vector2(0, MAC_BAR)
		add_child(_anchor)
	window.min_size = min_size
	if not hosted and window.mode == Window.MODE_WINDOWED and not Engine.is_embedded_in_editor():
		var area := DisplayServer.screen_get_usable_rect(window.current_screen)
		if args.has("size"):
			start_size = Vector2i(int(args.size.get_slice("x", 0)), int(args.size.get_slice("x", 1)))
		window.size = start_size.min(area.size - Vector2i(40, 80))
		window.position = area.position + (area.size - window.size) / 2
	started()
	rebuild()
	if args.has("shot"):
		for i in 30:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(args.shot)
		get_tree().quit()


## Called once, before the first build. For an app's own set-up.
func started() -> void:
	pass


## The app's contents. `ctx` has theme, win (the Windows layout) and inset
## (space to leave at the top left for the macOS window buttons).
func build(_ctx: Dictionary) -> Control:
	return Control.new()


## Called after each build, once the contents are in the window.
func built() -> void:
	pass


func _look_changed() -> void:
	rebuild()


## Draws the window again in the look as it is now.
func rebuild() -> void:
	theme = Look.theme()
	win = Look.win
	if _shell:
		_shell.queue_free()
	var own_bar: bool = _frame != null and (win or mac_title_bar)
	var ctx := {"theme": theme, "win": win, "inset": MAC_BAR if _frame and not win and not mac_title_bar else 0, "popup": "", "frame": _frame}
	var body := build(ctx)
	body.size_flags_vertical = SIZE_EXPAND_FILL
	var rows: Array = [body]
	var lights: Control = null
	if _frame and win and not win_title_bar:
		_frame.bar_drag = 0.0
	elif _frame and win:
		var drag: Control = _frame.new_drag_area()
		var buttons: Control = _frame.new_caption_buttons()
		var bar := UI.hbox([
			UI.spacer(Vector2(14, 0)),
			UI.icon_rect(UI.tile(app_glyph, theme.get_color("font_color", "LinkButton"), 16)),
			UI.center_v(UI.label(app_title, "CaptionLabel")),
			drag, buttons,
		], 8)
		_frame.bar_drag = 0.0
		_frame.track(bar, drag, buttons)
		rows.push_front(bar)
	elif _frame:
		lights = _frame.new_traffic_lights()
		if own_bar:
			var name := UI.label(app_title, "SectionLabel")
			name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			name.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			name.custom_minimum_size = Vector2(0, MAC_BAR)
			name.mouse_filter = MOUSE_FILTER_IGNORE
			rows.push_front(name)
		# No strip to hand to Windows here: a press on an empty part of the
		# top of the window moves it.
		_frame.bar_drag = MAC_BAR
		_frame.track(_anchor, _anchor)
	var shell: PanelContainer
	if embedded:
		# The theme's own window, over whatever the page shows behind it.
		shell = UI.glass(theme, "WindowFrame", UI.vbox(rows, 0), 6.0, 1.1)
	else:
		shell = PanelContainer.new()
		# The system draws the window's corners, border and shadow, so the
		# theme's window panel is reduced to its fill, made solid: nothing is
		# behind an app's window for a translucent one to show.
		var style := theme.get_stylebox("panel", "WindowFrame")
		var fill := StyleBoxFlat.new()
		var bg: Color = (style as StyleBoxFlat).bg_color if style is StyleBoxFlat else style.get_meta("bg", Color.WHITE)
		fill.bg_color = Color(bg, 1.0)
		shell.add_theme_stylebox_override("panel", fill)
		shell.add_child(UI.vbox(rows, 0))
	if lights:
		shell.add_child(lights)
		shell.sort_children.connect(func() -> void:
			lights.position = Vector2(13, 12) if own_bar else Vector2(19, 19)
			lights.size = lights.custom_minimum_size)
	add_child(shell)
	move_child(shell, 0)
	shell.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_shell = shell
	built()
	_fit_minimum.call_deferred()


## Keeps the window from being made smaller than its contents need, which
## changes with the theme and the text size.
func _fit_minimum() -> void:
	if not is_instance_valid(_shell):
		return
	if embedded:
		size_wanted.emit()
		return
	var window := get_window()
	var need := min_size.max(Vector2i(_shell.get_combined_minimum_size().ceil()))
	window.min_size = need
	if window.mode == Window.MODE_WINDOWED and (window.size.x < need.x or window.size.y < need.y):
		resize_window(window.size.max(need))


## Closes the window; quits when it is the app's only one.
func close() -> void:
	if embedded:
		return
	var window := get_window()
	if window == get_tree().root:
		get_tree().quit()
	else:
		window.queue_free()


## What the window's contents need at the least.
func minimum_size() -> Vector2:
	var need := Vector2(min_size)
	return need.max(_shell.get_combined_minimum_size()) if is_instance_valid(_shell) else need


## Sets the window's size, keeping its top-left corner where it is.
func resize_window(to: Vector2i) -> void:
	if embedded:
		wanted_size = to
		size_wanted.emit()
		return
	var window := get_window()
	if window.mode != Window.MODE_WINDOWED or window.size == to:
		return
	if _frame:
		_frame.place(Rect2i(DisplayServer.window_get_position(window.get_window_id()), to))
	else:
		window.size = to


## Opens an app in a window of its own, from another app. `host` is any node
## in the tree; `script` is the app's script.
static func open(host: Node, script: Script, at: Vector2i, size_: Vector2i) -> Node:
	var window := Window.new()
	# A real window of its own; this can only be set while it is hidden.
	window.visible = false
	window.force_native = true
	window.gui_embed_subwindows = true
	window.size = size_
	window.position = at
	window.borderless = Frame.wanted()
	var app: Node = script.new()
	app.hosted = true
	host.get_tree().root.add_child(window)
	window.show()
	# Added once the window exists, so that the frame can take hold of it.
	window.add_child(app)
	return app
