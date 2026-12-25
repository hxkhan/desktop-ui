extends HBoxContainer
## A window's title bar, as one control. Put it at the top of a window and add
## your own controls to it (tabs, a search field, toolbar buttons): they sit
## between the title and the window buttons.
##
##     const TitleBar := preload("res://native/title_bar.gd")
##     var bar := TitleBar.new()
##     bar.title = "My app"
##     bar.add_child(my_button)
##     add_child(bar)
##
## It always behaves the same way. A press on any part of it that isn't a
## control you can use (the title, the icon, a gap, a label, a panel behind a
## group of buttons) moves the window; a double-click there maximises it and
## a right-click opens the window menu. Buttons, fields, tabs and the like
## work as usual.
##
## On Windows the window gets a frame of its own (window_chrome.gd) the first
## time a title bar is shown in it, with resizing, snapping and rounded
## corners as on a native window. Where the system draws the window's frame
## (other systems, a window inside the editor) the bar leaves out the title
## and the window buttons, which the system already shows, and keeps yours.
##
## Set the options before the bar enters the tree.

const Frame := preload("res://native/window_chrome.gd")

enum Buttons {
	AUTO,  ## Windows' buttons on the right
	WINDOWS,  ## minimise, maximise and close on the right
	MAC,  ## close, minimise and zoom on the left
	NONE,  ## no window buttons: a toolbar that moves the window
}

## Which window buttons to show, and so how the bar is laid out.
var buttons: Buttons = Buttons.AUTO
## The window's name. Empty for none.
var title := "":
	set(value):
		title = value
		if _label:
			_label.text = value
## A small picture before the title (Windows layout).
var icon: Texture2D
## Space before the first thing in the bar.
var lead := 0.0
## The title label's theme type. Empty picks one for the layout.
var title_variation := ""
## Draws the title and the window buttons without a window to act on: for a
## window that is only a picture of one, as in a mock-up or inside a page.
var mock := false
## Gives the window a frame of its own if it has none yet (on Windows). Off
## for a window whose frame is somebody else's decision.
var own_frame := true
## The window's frame, or null where the system draws it. Set on entering.
var frame: Node
## The empty stretch before the window buttons (Windows layout).
var stretch: Control

var _label: Label
var _caption: Control
var _outer: Control = self
var _built := false


func _init() -> void:
	add_theme_constant_override("separation", 8)
	mouse_filter = MOUSE_FILTER_PASS


## This bar inside margins, which then belong to the title bar as well: a
## press in them moves the window too. Add what this returns to the window in
## place of the bar.
func padded(left: int, top: int, right: int, bottom: int) -> MarginContainer:
	var box := MarginContainer.new()
	box.add_theme_constant_override("margin_left", left)
	box.add_theme_constant_override("margin_top", top)
	box.add_theme_constant_override("margin_right", right)
	box.add_theme_constant_override("margin_bottom", bottom)
	box.add_child(self)
	_outer = box
	return box


func _enter_tree() -> void:
	if not mock:
		frame = Frame.of(self, own_frame)
	if not _built:
		_built = true
		_build()
	if frame == null:
		return
	if _caption:
		frame.track(_outer, stretch, _caption)
	else:
		frame.add_bar(_outer)


func _exit_tree() -> void:
	if frame and is_instance_valid(frame):
		frame.untrack(_outer)


func _build() -> void:
	var drawn := frame != null or mock  # the window's frame is ours to draw
	var kind := buttons
	if kind == Buttons.AUTO:
		kind = Buttons.WINDOWS
	var front: Array[Control] = []
	var back: Array[Control] = []
	if lead > 0:
		var gap := Control.new()
		gap.custom_minimum_size = Vector2(lead - 8, 0)
		gap.mouse_filter = MOUSE_FILTER_IGNORE
		front.append(gap)
	if kind == Buttons.MAC and drawn:
		var lights: Control = Frame.TrafficLights.new(frame if frame else Inert.new())
		lights.size_flags_vertical = SIZE_SHRINK_CENTER
		if mock:
			lights.mouse_filter = MOUSE_FILTER_IGNORE
		front.append(lights)
	if icon and drawn and kind == Buttons.WINDOWS:
		var picture := TextureRect.new()
		picture.texture = icon
		picture.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
		picture.mouse_filter = MOUSE_FILTER_IGNORE
		front.append(picture)
	if drawn or kind != Buttons.WINDOWS:
		_label = Label.new()
		_label.text = title
		_label.theme_type_variation = title_variation if title_variation != "" else ("CaptionLabel" if kind == Buttons.WINDOWS else "SectionLabel")
		_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_label.mouse_filter = MOUSE_FILTER_IGNORE
		if kind == Buttons.WINDOWS:
			_label.visible = title != ""
		else:
			# Takes the room that's left, so the controls sit at the far end.
			_label.size_flags_horizontal = SIZE_EXPAND_FILL
			_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			_label.custom_minimum_size = Vector2(40, 0)
		front.append(_label)
	if kind == Buttons.WINDOWS:
		if frame:
			stretch = frame.new_drag_area()
		else:
			stretch = Control.new()
			stretch.size_flags_horizontal = SIZE_EXPAND_FILL
			stretch.mouse_filter = MOUSE_FILTER_IGNORE
		stretch.custom_minimum_size = Vector2(24, 0)
		back.append(stretch)
		if drawn:
			_caption = Frame.CaptionButtons.new(frame if frame else Inert.new())
			if mock:
				for b: Control in _caption.get_children():
					b.mouse_filter = MOUSE_FILTER_IGNORE
			back.append(_caption)
	for i in front.size():
		add_child(front[i], false, INTERNAL_MODE_FRONT)
	for c in back:
		add_child(c, false, INTERNAL_MODE_BACK)


## Takes the place of a frame for window buttons that are only drawn.
class Inert extends Control:
	func minimize() -> void:
		pass

	func toggle_maximized() -> void:
		pass

	func close() -> void:
		pass
