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
const Frame := preload("res://native/window_chrome.gd")
const TrafficLights := preload("res://showcase/traffic_lights.gd")
const CaptionButtons := preload("res://showcase/caption_buttons.gd")
const THEMES := Stage.THEMES
const SCREENS := Stage.SCREENS
const PANEL_SIZE := Vector2i(300, 414)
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
	_win = THEMES[_theme_index].get("win", false)
	if args.has("os"):
		_win = args.os == "win"
	if args.has("screen"):
		_screen_index = maxi(0, _index_of(SCREENS, args.screen))
	if args.has("shot") or args.has("shot-all"):
		_popup = args.get("popup", "default")
	if two_windows:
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
	theme = load("res://themes/%s.tres" % info.id)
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

	# Mock window.
	var win := _win
	var ctx := {"theme": theme, "popup": _popup, "win": win, "inset": 0 if win else 38}
	var screen: Control = SCREENS[_screen_index].script.build(ctx)
	var window: PanelContainer
	if win:
		# Windows: a title bar row with caption buttons above the content.
		# A screen may supply its own title bar content, such as a tab strip.
		var title: HBoxContainer
		if ctx.has("title"):
			title = UI.hbox([ctx.title, UI.spacer(), CaptionButtons.new()], 8)
		else:
			title = UI.hbox([
				UI.spacer(Vector2(14, 0)),
				UI.icon_rect(UI.tile("grid", theme.get_color("font_color", "LinkButton"), 16)),
				UI.center_v(UI.label(SCREENS[_screen_index].name, "CaptionLabel")),
				UI.spacer(),
				CaptionButtons.new(),
			], 8)
		screen.size_flags_vertical = Control.SIZE_EXPAND_FILL
		window = UI.glass(theme, "WindowFrame", UI.vbox([title, screen], 0), 6.0, 1.1)
	else:
		window = UI.glass(theme, "WindowFrame", screen, 6.0, 1.1)
		var lights := TrafficLights.new()
		window.add_child(lights)
		window.sort_children.connect(func() -> void:
			lights.position = Vector2(19, 19)
			lights.size = lights.custom_minimum_size)
	window.size_flags_vertical = Control.SIZE_EXPAND_FILL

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
	var dark := DisplayServer.is_dark_mode_supported() and DisplayServer.is_dark_mode()
	theme = load("res://themes/fluent_%s.tres" % ("dark" if dark else "light"))
	var themes := OptionButton.new()
	for t in THEMES:
		themes.add_item(t.name)
	themes.selected = _theme_index
	themes.item_selected.connect(func(i: int) -> void:
		_theme_index = i
		_apply())
	var styles := OptionButton.new()
	styles.add_item("macOS layout")
	styles.add_item("Windows layout")
	styles.selected = 1 if _win else 0
	styles.tooltip_text = "Window chrome and demo layouts"
	styles.item_selected.connect(func(i: int) -> void:
		_win = i == 1
		_apply())
	var screens := ItemList.new()
	screens.auto_height = true
	screens.focus_mode = Control.FOCUS_NONE
	# Icons also keep the names clear of the theme's selection marker, which
	# sits at the left edge of the row.
	var glyphs := {"controls": "sliders", "settings": "gear", "files": "folder", "dialogs": "info", "states": "eye"}
	for sc in SCREENS:
		screens.add_item(sc.name, UI.icon(theme, glyphs.get(sc.id, "grid"), "Icons"))
	screens.select(_screen_index)
	screens.item_selected.connect(func(i: int) -> void:
		_screen_index = i
		_apply())
	# The real file explorer, in the theme and layout chosen here. It works on
	# real files, so it is a window of its own and not one of the screens.
	var explorer := Button.new()
	explorer.text = "Open File Explorer"
	explorer.icon = UI.icon(theme, "folder", "Icons")
	explorer.tooltip_text = "The real file explorer, in this theme and OS style"
	explorer.pressed.connect(_open_explorer)
	var rows := UI.vbox([
		UI.label("Theme", "CaptionLabel"), themes,
		UI.spacer(Vector2(0, 4)),
		UI.label("OS style", "CaptionLabel"), styles,
		UI.spacer(Vector2(0, 4)),
		UI.label("Screen", "CaptionLabel"), screens,
		UI.spacer(Vector2(0, 8)),
		explorer,
	], 6)
	var root := UI.panel("WindowBackground", UI.margin(rows, 16, 14, 16, 16))
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(root)
	_chrome = root


func _apply() -> void:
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
