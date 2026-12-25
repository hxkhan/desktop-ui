@tool
extends Control
## A window's own frame on Windows, used instead of the native title bar so
## that tabs and toolbars can sit where the title bar would be. The explorer
## and the showcase both use it.
## Adapted from Locus's title bar.
##
## With native/window_frame.c loaded (the usual case), Windows is told which
## strip of the window is the title bar and where the maximise button is, and
## handles them as on a native window: dragging, snapping, double-click, the
## right-click window menu, resizing from the edges and the snap layouts over
## maximise. Without it, thin strips along the edges resize it.
##
## What moves the window is one rule, the same in every layout: a press inside
## a title bar on anything that isn't a control you can use (a gap, a panel, a
## label, an icon) moves the window; a double-click there maximises it and a
## right-click opens the window menu. A title bar is any control named with
## `add_bar`: use title_bar.gd, which does that itself and brings the window
## buttons, or name a toolbar of your own. A layout with no bar at all can
## have the top of the window behave as one, with `bar_drag`.

const BUTTON_WIDTH := 46.0
const EDGE := 5.0  # how far in from the edge resizing reaches
const CORNER := 12.0
const EXTENSION := "res://addons/desktop_ui/native/window_frame.gdextension"
# Window menu commands (WM_SYSCOMMAND values)
const SC_MINIMIZE := 0xF020
const SC_MAXIMIZE := 0xF030
const SC_CLOSE := 0xF060
const SC_RESTORE := 0xF120
## Where a window keeps its frame, for a title bar to find (see `of`).
const META := &"desktop_ui_window_frame"

## The close button, or Close in the window menu. The owner closes the window.
signal close_pressed

## True when Windows handles the title bar strip (see above).
var native := false
var _handles: Control
var _restore_rect := Rect2i()  # where the window was before maximising
# The current layout's title bar strip, from `track`.
var _bar: Control
var _drag: Control
var _buttons: CaptionButtons
## For a layout with no title bar of its own, where toolbars reach the top
## edge: within this many pixels of the top, a press on anything that isn't a
## control you can use (a panel, a label, a gap) moves the window. 0 for off.
var bar_drag := 0.0
## The smallest the window can be made, until its owner says otherwise.
var min_window_size := Vector2i(760, 440)
var _mover: Control  # a DragArea of its own, to do the moving
var _bar_held := false  # such a press is being followed
var _bars: Array[Control] = []  # every control named as a title bar
static var _handles_mouse := {}  # script -> whether it has a _gui_input


## The frame of the window a node is in, or null when the system draws that
## window's frame. A window that should have one of its own gets it here.
## With `make` off, only a frame the window already has is given.
static func of(node: Node, make: bool = true) -> Node:
	var window := node.get_window()
	if window.has_meta(META) and is_instance_valid(window.get_meta(META)):
		return window.get_meta(META)
	if not make or not wanted() or window.is_embedded():
		return null
	var frame: Control = load("res://addons/desktop_ui/native/window_chrome.gd").new()
	frame.min_window_size = window.min_size.max(Vector2i(240, 120))
	window.set_meta(META, frame)
	window.add_child.call_deferred(frame, false, Node.INTERNAL_MODE_BACK)
	return frame


## Whether this window should draw its own frame: on Windows, in a window of
## its own. Elsewhere, and inside the editor, the native one stays.
static func wanted() -> bool:
	return OS.get_name() == "Windows" and DisplayServer.get_name() != "headless" and not Engine.is_embedded_in_editor()


func _init() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE


func _ready() -> void:
	var window := get_window()
	window.set_meta(META, self)
	window.borderless = true
	window.min_size = min_window_size
	if not ClassDB.class_exists("NativeWindowFrame") and FileAccess.file_exists(EXTENSION):
		GDExtensionManager.load_extension(EXTENSION)
	native = ClassDB.class_exists("NativeWindowFrame") and _hwnd() != 0
	if not native:
		_handles = _make_handles()
		add_child(_handles)
	window.size_changed.connect(_update)
	_mover = DragArea.new(self)
	_mover.size = Vector2.ZERO
	_mover.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_mover)
	set_process(native)
	_update.call_deferred()


## Seen before the controls see it: a theme's panels take presses themselves,
## so one would never reach a handler on the window behind them.
func _input(event: InputEvent) -> void:
	var button := event as InputEventMouseButton
	if button and button.button_index == MOUSE_BUTTON_LEFT:
		if button.pressed:
			_bar_held = moves_window(button.position)
		if not _bar_held:
			return
		_mover._gui_input(event)
		get_viewport().set_input_as_handled()
		if not button.pressed:
			_bar_held = false
	elif button and button.button_index == MOUSE_BUTTON_RIGHT and not button.pressed and moves_window(button.position):
		_mover._gui_input(event)
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseMotion and _bar_held:
		_mover._gui_input(event)


## Names a control as a title bar: presses on its empty parts move the window.
## Any number can be named; one that is freed is forgotten.
func add_bar(bar: Control) -> void:
	if not bar in _bars:
		_bars.append(bar)


## Whether a press at a point in the window moves it: inside a title bar (or
## the top strip, see `bar_drag`) and on nothing that can be used.
func moves_window(at: Vector2) -> bool:
	var under := get_viewport().gui_get_hovered_control()
	if not is_passive(under) and not _on_empty_end(under, at):
		return false
	if bar_drag > 0 and at.y <= bar_drag:
		return true
	_bars = _bars.filter(func(b: Control) -> bool: return is_instance_valid(b))
	for bar in _bars:
		if bar.is_visible_in_tree() and bar.get_global_rect().has_point(at) and (under == null or under == bar or bar.is_ancestor_of(under)):
			return true
	return false


## True at the part of a menu bar or a row of tabs past its last item, which
## is as empty as a gap.
func _on_empty_end(control: Control, at: Vector2) -> bool:
	var local := control.get_global_transform().affine_inverse() * at
	if control is MenuBar:
		var used: float = control.get_minimum_size().x
		return local.x < control.size.x - used if control.is_layout_rtl() else local.x > used
	if control is TabBar:
		return control.get_tab_idx_at_point(local) < 0 and not control.gui_input.get_connections().size() > 0
	return false


## True for a control that does nothing when pressed: anything but the
## controls made to be used, and those that handle the mouse themselves.
static func is_passive(control: Control) -> bool:
	if control == null:
		return true
	if control is BaseButton or control is LineEdit or control is TextEdit or control is Range or control is TabBar \
			or control is TabContainer or control is SplitContainer or control is Tree or control is ItemList \
			or control is MenuBar or control is GraphEdit or control is RichTextLabel or control is ColorPicker:
		return false
	if not control.gui_input.get_connections().is_empty():
		return false
	var script: Script = control.get_script()
	if script == null:
		return true
	if not _handles_mouse.has(script):
		var found := false
		var s := script
		while s != null and not found:
			for method in s.get_script_method_list():
				if method.name == "_gui_input":
					found = true
			s = s.get_base_script()
		_handles_mouse[script] = found
	return not _handles_mouse[script]


func _hwnd() -> int:
	return DisplayServer.window_get_native_handle(DisplayServer.WINDOW_HANDLE, get_window().get_window_id())


## Names the current layout's title bar: `bar` gives its height, `drag` is the
## empty stretch that moves the window, and `buttons` (optional) are the
## caption buttons directly to its right.
func track(bar: Control, drag: Control, buttons: CaptionButtons = null) -> void:
	add_bar(bar)
	_bar = bar
	_drag = drag
	_buttons = buttons
	if not drag.item_rect_changed.is_connected(_update):
		drag.item_rect_changed.connect(_update)
	_update.call_deferred()


## Forgets a title bar named with `track` or `add_bar`, when it goes.
func untrack(bar: Control) -> void:
	_bars.erase(bar)
	if _bar == bar:
		_bar = null
		_drag = null
		_buttons = null
		_update.call_deferred()


func _update() -> void:
	if not is_inside_tree():
		return  # the window has just closed
	var maximized := is_maximized()
	if _handles:
		_handles.visible = not maximized
	if _buttons and is_instance_valid(_buttons):
		_buttons.show_restore(maximized)
	if not native:
		return
	var scale := get_window().content_scale_factor
	if not is_instance_valid(_bar) or not is_instance_valid(_drag) or not _drag.is_inside_tree():
		# No strip for Windows to handle: it keeps the frame (resizing, the
		# rounded corners) and every press comes to this window.
		ClassDB.class_call_static("NativeWindowFrame", "set_caption", _hwnd(), int(32 * scale), 0, 0, 0, 0, int(EDGE * scale))
		ClassDB.class_call_static("NativeWindowFrame", "set_rounded", _hwnd(), not maximized)
		return
	var height := int((_bar.global_position.y + _bar.size.y) * scale)
	var from := int(_drag.global_position.x * scale)
	var to := int((_drag.global_position.x + _drag.size.x) * scale)
	var button := int(BUTTON_WIDTH * scale) if is_instance_valid(_buttons) else 0
	# The maximise button is the second of the three caption buttons, which
	# need not come straight after the empty stretch.
	var first := int(_buttons.global_position.x * scale) if button > 0 else to
	ClassDB.class_call_static("NativeWindowFrame", "set_caption", _hwnd(), height, from, to, first + button, button, int(EDGE * scale))
	ClassDB.class_call_static("NativeWindowFrame", "set_rounded", _hwnd(), not maximized)


# Windows has the mouse over the maximise button, so ask it how to draw it.
func _process(_delta: float) -> void:
	if is_instance_valid(_buttons):
		_buttons.maximize.native_state = ClassDB.class_call_static("NativeWindowFrame", "caption_button_state", _hwnd())


## Puts the window's corner at a point on the screen. With the native frame
## this goes through Windows: Godot's own call would also resize the window.
func move_to(at: Vector2i) -> void:
	if native:
		ClassDB.class_call_static("NativeWindowFrame", "move_window", _hwnd(), at.x, at.y)
	else:
		get_window().position = at


## Puts the window at a rectangle on the screen.
func place(rect: Rect2i) -> void:
	if native:
		ClassDB.class_call_static("NativeWindowFrame", "place_window", _hwnd(), rect.position.x, rect.position.y, rect.size.x, rect.size.y)
	else:
		get_window().position = rect.position
		get_window().size = rect.size


func minimize() -> void:
	get_window().mode = Window.MODE_MINIMIZED


func close() -> void:
	if not close_pressed.get_connections().is_empty():
		close_pressed.emit()
		return
	# Nobody asked to be told: do what the system's close button would.
	var window := get_window()
	if not window.close_requested.get_connections().is_empty():
		window.close_requested.emit()
	elif window == get_tree().root:
		get_tree().quit()
	else:
		window.queue_free()


## True when the window fills its screen's work area (all but the taskbar),
## however it got there.
func is_maximized() -> bool:
	var window := get_window()
	var area := _work_area()
	# Godot keeps a borderless window a couple of pixels short of the work
	# area (so an auto-hiding taskbar can still pop up); allow for that.
	return window.mode == Window.MODE_MAXIMIZED or (window.position == area.position
		and absi(window.size.x - area.size.x) <= 4 and absi(window.size.y - area.size.y) <= 4)


func toggle_maximized() -> void:
	var window := get_window()
	if native:
		ClassDB.class_call_static("NativeWindowFrame", "set_maximized", _hwnd(), not is_maximized())
	elif is_maximized():
		restore()
	else:
		_restore_rect = Rect2i(window.position, window.size)
		var area := _work_area()
		window.position = area.position
		window.size = area.size


func restore() -> void:
	var window := get_window()
	if window.mode == Window.MODE_MAXIMIZED:
		window.mode = Window.MODE_WINDOWED
	var rect := _restore_rect
	if not rect.has_area() or rect.size.x >= _work_area().size.x - 4:
		# Never seen windowed (say it started maximised): a smaller, centred one.
		var area := _work_area()
		rect = Rect2i(area.position + area.size / 6, area.size * 2 / 3)
	window.size = rect.size
	window.position = rect.position


func _work_area() -> Rect2i:
	return DisplayServer.screen_get_usable_rect(get_window().current_screen)


## Shows Windows' window menu at a point on the screen (in pixels) and does
## what's picked. Move and Size are handled by Windows itself.
func show_window_menu(at: Vector2i) -> void:
	if not native:
		return
	var command: int = ClassDB.class_call_static("NativeWindowFrame", "show_window_menu", _hwnd(), at.x, at.y, is_maximized())
	match command:
		SC_RESTORE, SC_MAXIMIZE:
			toggle_maximized()
		SC_MINIMIZE:
			minimize()
		SC_CLOSE:
			close()


func new_drag_area() -> DragArea:
	return DragArea.new(self)


func new_caption_buttons() -> CaptionButtons:
	return CaptionButtons.new(self)


func new_traffic_lights() -> TrafficLights:
	return TrafficLights.new(self)


## Thin invisible strips along the window's edges and corners for resizing it,
## which a window without the native frame doesn't get by itself.
func _make_handles() -> Control:
	var host := Control.new()
	host.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	host.mouse_filter = MOUSE_FILTER_IGNORE
	# edge, anchors (left, top, right, bottom), offsets (left, top, right, bottom), cursor
	for spec in [
		[DisplayServer.WINDOW_EDGE_TOP, [0, 0, 1, 0], [CORNER, 0, -CORNER, EDGE], CURSOR_VSIZE],
		[DisplayServer.WINDOW_EDGE_BOTTOM, [0, 1, 1, 1], [CORNER, -EDGE, -CORNER, 0], CURSOR_VSIZE],
		[DisplayServer.WINDOW_EDGE_LEFT, [0, 0, 0, 1], [0, CORNER, EDGE, -CORNER], CURSOR_HSIZE],
		[DisplayServer.WINDOW_EDGE_RIGHT, [1, 0, 1, 1], [-EDGE, CORNER, 0, -CORNER], CURSOR_HSIZE],
		[DisplayServer.WINDOW_EDGE_TOP_LEFT, [0, 0, 0, 0], [0, 0, CORNER, EDGE], CURSOR_FDIAGSIZE],
		[DisplayServer.WINDOW_EDGE_TOP_LEFT, [0, 0, 0, 0], [0, 0, EDGE, CORNER], CURSOR_FDIAGSIZE],
		[DisplayServer.WINDOW_EDGE_TOP_RIGHT, [1, 0, 1, 0], [-CORNER, 0, 0, EDGE], CURSOR_BDIAGSIZE],
		[DisplayServer.WINDOW_EDGE_TOP_RIGHT, [1, 0, 1, 0], [-EDGE, 0, 0, CORNER], CURSOR_BDIAGSIZE],
		[DisplayServer.WINDOW_EDGE_BOTTOM_LEFT, [0, 1, 0, 1], [0, -CORNER, CORNER, 0], CURSOR_BDIAGSIZE],
		[DisplayServer.WINDOW_EDGE_BOTTOM_RIGHT, [1, 1, 1, 1], [-CORNER, -CORNER, 0, 0], CURSOR_FDIAGSIZE],
	]:
		var strip := Control.new()
		for i in 4:
			var side: Side = [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM][i]
			strip.set_anchor(side, spec[1][i])
			strip.set_offset(side, spec[2][i])
		strip.mouse_default_cursor_shape = spec[3]
		strip.gui_input.connect(_on_handle_input.bind(spec[0]))
		host.add_child(strip)
	return host


func _on_handle_input(event: InputEvent, edge: DisplayServer.WindowResizeEdge) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		get_window().start_resize(edge)


## An empty stretch that moves the window, as a title bar does: drag to move,
## double-click to maximise, right-click for the window menu. A stretch like
## this in a title bar is the one Windows is told about and handles itself.
## Anywhere else it still moves the window when pressed.
class DragArea extends Control:
	var _chrome: Control
	var _drag_from: Variant = null  # where a press on a maximised window started

	func _init(chrome: Control) -> void:
		_chrome = chrome
		size_flags_horizontal = SIZE_EXPAND_FILL
		mouse_filter = MOUSE_FILTER_STOP

	func _gui_input(event: InputEvent) -> void:
		var mb := event as InputEventMouseButton
		if mb and mb.button_index == MOUSE_BUTTON_RIGHT and not mb.pressed:
			_chrome.show_window_menu(DisplayServer.mouse_get_position())
			accept_event()
		elif mb and mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed and mb.double_click:
				_drag_from = null
				_chrome.toggle_maximized()
			elif mb.pressed and _chrome.is_maximized():
				_drag_from = mb.position  # restore only if it's really dragged
			elif mb.pressed:
				get_window().start_drag()
			else:
				_drag_from = null
			accept_event()
		elif event is InputEventMouseMotion and _drag_from != null and event.position.distance_to(_drag_from) > 4:
			# Dragging a maximised window: restore it under the cursor, then move it.
			_drag_from = null
			var window := get_window()
			var mouse := DisplayServer.mouse_get_position()
			var across := float(mouse.x - window.position.x) / window.size.x
			var down := mouse.y - window.position.y
			_chrome.restore()
			window.position = Vector2i(mouse.x - int(across * window.size.x), mouse.y - down)
			window.start_drag()
			accept_event()


## Minimise, maximise and close, as on a Windows title bar.
class CaptionButtons extends HBoxContainer:
	var maximize: WindowButton
	## The glyph colour, for buttons that sit on something other than the
	## theme's window fill. Null follows the theme.
	var ink: Variant = null:
		set(value):
			ink = value
			for b in get_children():
				b.ink = value

	func _init(chrome: Control) -> void:
		add_theme_constant_override("separation", 0)
		var minimize := WindowButton.new(WindowButton.Kind.MINIMIZE, "Minimise")
		minimize.pressed.connect(chrome.minimize)
		add_child(minimize)
		maximize = WindowButton.new(WindowButton.Kind.MAXIMIZE, "Maximise")
		maximize.pressed.connect(chrome.toggle_maximized)
		add_child(maximize)
		var close := WindowButton.new(WindowButton.Kind.CLOSE, "Close")
		close.pressed.connect(chrome.close)
		add_child(close)

	func show_restore(maximized: bool) -> void:
		maximize.kind = WindowButton.Kind.RESTORE if maximized else WindowButton.Kind.MAXIMIZE
		maximize.tooltip_text = "Restore" if maximized else "Maximise"


## A Windows-style caption button: a wide flat area with a thin glyph; close
## turns red on hover.
class WindowButton extends Button:
	enum Kind { MINIMIZE, MAXIMIZE, RESTORE, CLOSE }

	var kind: Kind:
		set(value):
			kind = value
			queue_redraw()
	## Hovered (1) and pressed (2), when Windows has the mouse over the button.
	var native_state := 0:
		set(value):
			if value != native_state:
				native_state = value
				queue_redraw()
	var ink: Variant = null:
		set(value):
			ink = value
			queue_redraw()

	func _init(button_kind: Kind, tip: String) -> void:
		kind = button_kind
		tooltip_text = tip
		focus_mode = FOCUS_NONE
		custom_minimum_size = Vector2(46, 32)
		size_flags_vertical = SIZE_FILL
		for state in ["normal", "hover", "pressed", "hover_pressed", "focus"]:
			add_theme_stylebox_override(state, StyleBoxEmpty.new())
		mouse_entered.connect(queue_redraw)
		mouse_exited.connect(queue_redraw)

	func _draw() -> void:
		var text: Color = ink if ink != null else get_theme_color("font_color", "Label")
		var hot: bool = is_hovered() or native_state & 1
		var down: bool = is_pressed() or native_state & 2
		var color := text
		if hot and kind == Kind.CLOSE:
			draw_rect(Rect2(Vector2.ZERO, size), Color("c42b1c").darkened(0.15 if down else 0.0))
			color = Color.WHITE  # on red, in every theme
		elif hot:
			draw_rect(Rect2(Vector2.ZERO, size), Color(text, 0.06 if down else 0.1))
		# Each glyph is 10 px square, its lines on whole pixels, as Windows' are.
		var o := (size / 2.0).floor() - Vector2(5, 5)
		match kind:
			Kind.MINIMIZE:
				draw_line(o + Vector2(0, 5.5), o + Vector2(10, 5.5), color, 1.0)
			Kind.MAXIMIZE:
				draw_rect(Rect2(o + Vector2(0.5, 0.5), Vector2(9, 9)), color, false, 1.0)
			Kind.RESTORE:
				draw_rect(Rect2(o + Vector2(0.5, 2.5), Vector2(7, 7)), color, false, 1.0)
				draw_polyline([o + Vector2(2.5, 2.5), o + Vector2(2.5, 0.5), o + Vector2(9.5, 0.5), o + Vector2(9.5, 7.5), o + Vector2(7.5, 7.5)], color, 1.0)
			Kind.CLOSE:
				draw_line(o, o + Vector2(10, 10), color, 1.0, true)
				draw_line(o + Vector2(10, 0), o + Vector2(0, 10), color, 1.0, true)


## macOS window buttons that work: close, minimise and zoom.
class TrafficLights extends Control:
	const COLORS := [Color("ff5f57"), Color("febc2e"), Color("28c840")]
	var _chrome: Control
	var _hover := false

	func _init(chrome: Control) -> void:
		_chrome = chrome
		custom_minimum_size = Vector2(54, 14)
		mouse_filter = MOUSE_FILTER_STOP
		mouse_entered.connect(_set_hover.bind(true))
		mouse_exited.connect(_set_hover.bind(false))

	func _set_hover(on: bool) -> void:
		_hover = on
		queue_redraw()

	func _gui_input(event: InputEvent) -> void:
		var mb := event as InputEventMouseButton
		if mb == null or mb.button_index != MOUSE_BUTTON_LEFT or mb.pressed:
			return
		match clampi(int(mb.position.x / 20.0), 0, 2):
			0: _chrome.close()
			1: _chrome.minimize()
			2: _chrome.toggle_maximized()
		accept_event()

	func _draw() -> void:
		for i in 3:
			var c := Vector2(7 + i * 20, 7)
			draw_circle(c, 6.5, COLORS[i].darkened(0.12), true, -1.0, true)
			draw_circle(c, 6.0, COLORS[i], true, -1.0, true)
			if not _hover:
				continue
			# The symbols macOS shows while the mouse is over the group.
			var ink := Color(0, 0, 0, 0.55)
			match i:
				0:
					draw_line(c + Vector2(-2.5, -2.5), c + Vector2(2.5, 2.5), ink, 1.2, true)
					draw_line(c + Vector2(2.5, -2.5), c + Vector2(-2.5, 2.5), ink, 1.2, true)
				1:
					draw_line(c + Vector2(-3, 0), c + Vector2(3, 0), ink, 1.2, true)
				2:
					draw_line(c + Vector2(-3, 0), c + Vector2(3, 0), ink, 1.2, true)
					draw_line(c + Vector2(0, -3), c + Vector2(0, 3), ink, 1.2, true)
