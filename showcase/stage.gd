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
var _mover: Control  # moves the window for presses on a macOS-style top bar
var _anchor: Control  # tells the frame how tall that bar is
var _bar_held := false  # a press on that bar is being followed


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
		_mover = _frame.new_drag_area()
		_mover.size = Vector2.ZERO
		_mover.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_mover)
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


func show_state(theme_: int, screen: int, windows_layout: bool) -> void:
	theme_index = theme_
	screen_index = screen
	win = windows_layout
	if is_node_ready():
		rebuild()


func rebuild() -> void:
	var info: Dictionary = THEMES[theme_index]
	theme = load("res://themes/%s.tres" % info.id)
	paint_wallpaper(_wallpaper, info)
	get_window().title = "%s · %s" % [SCREENS[screen_index].name, info.name]
	if _content:
		_content.queue_free()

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
			# `_input` moves the window instead.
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


## In the macOS layout, a press near the top that lands on nothing you can
## use (a panel, a label, empty space) moves the window, as a title bar does.
## Seen before the controls see it: the theme's panels take presses themselves,
## so one would never reach a handler on the window behind them.
func _input(event: InputEvent) -> void:
	if _frame == null or win:
		return
	var button := event as InputEventMouseButton
	if button and button.button_index == MOUSE_BUTTON_LEFT:
		if button.pressed:
			_bar_held = button.position.y <= MAC_BAR and _is_passive(get_viewport().gui_get_hovered_control())
		elif not _bar_held:
			return
		if _bar_held:
			_mover._gui_input(event)
			get_viewport().set_input_as_handled()
		if not button.pressed:
			_bar_held = false
	elif event is InputEventMouseMotion and _bar_held:
		_mover._gui_input(event)


## True for a control that does nothing when pressed.
func _is_passive(control: Control) -> bool:
	if control == null:
		return true
	if control is TabContainer or control is SplitContainer:
		return false
	return control is Container or control is Panel or control is Label or control is TextureRect or control is ColorRect
