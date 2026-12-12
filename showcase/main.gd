extends Control
## Theme showcase: pick a theme and a demo screen, shown inside a mock window.
##
## Screenshot mode (used to review themes):
##   godot --path . -- --shot-all=<dir>            every theme x screen
##   godot --path . -- --theme=<id> --screen=<id> --shot=<file.png>
##   add --os=mac|win to pick the OS style (default: the theme's own)
##   add --hover=x,y to move the pointer there first (--click to press it too)
##   add --scale=2 for a high-DPI capture, --size=WxH for another window size
##   add --popup=files|alert|color to capture the Dialogs screen with that popup open

const UI := preload("res://showcase/ui.gd")
const TrafficLights := preload("res://showcase/traffic_lights.gd")
const CaptionButtons := preload("res://showcase/caption_buttons.gd")

const THEMES := [
	{"id": "macos27_light", "name": "macOS 27 · Light", "wall": ["0b3fae", "3f9bf0", "d9ecff", "06246e"]},
	{"id": "macos27_dark", "name": "macOS 27 · Dark", "wall": ["0a1440", "23408f", "6f7fd6", "04071c"]},
	{"id": "fluent_light", "name": "Windows 11 · Light", "win": true, "wall": ["0a4fb0", "4aa3ee", "cfe6ff", "0b2a78"]},
	{"id": "fluent_dark", "name": "Windows 11 · Dark", "win": true, "wall": ["061b4a", "123e9c", "3f7fe0", "030a22"]},
	{"id": "cupertino_light", "name": "Cupertino · Light", "wall": ["3b3b3b", "444444", "505050", "333333"]},
	{"id": "cupertino_dark", "name": "Cupertino · Dark", "wall": ["101012", "17171a", "202024", "0a0a0c"]},
]

const SCREENS := [
	{"id": "controls", "name": "Controls", "script": preload("res://showcase/screens/controls.gd")},
	{"id": "settings", "name": "Settings", "script": preload("res://showcase/screens/settings.gd")},
	{"id": "files", "name": "Files", "script": preload("res://showcase/screens/files.gd")},
	{"id": "dialogs", "name": "Dialogs", "script": preload("res://showcase/screens/dialogs.gd")},
	{"id": "states", "name": "States", "script": preload("res://showcase/screens/states.gd")},
]

var _theme_index := 0
var _screen_index := 0
## OS style: window chrome and demo layouts. Independent of the theme.
var _win := false
var _wallpaper: ColorRect
var _chrome: Control
var _popup := ""


func _ready() -> void:
	_wallpaper = ColorRect.new()
	_wallpaper.set_anchors_preset(Control.PRESET_FULL_RECT)
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://showcase/wallpaper.gdshader")
	_wallpaper.material = mat
	add_child(_wallpaper)
	# Glass panels blur this copy of the wallpaper, taken before the window is
	# drawn, so they see through the window rather than blurring its own fill.
	var copy := BackBufferCopy.new()
	copy.copy_mode = BackBufferCopy.COPY_MODE_VIEWPORT
	add_child(copy)

	var args := _args()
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
	var mat: ShaderMaterial = _wallpaper.material
	for i in 4:
		mat.set_shader_parameter("color_" + "abcd"[i], Color(info.wall[i]))
	mat.set_shader_parameter("flow", 0.0 if info.id.begins_with("cupertino") else 1.0)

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
