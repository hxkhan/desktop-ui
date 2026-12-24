extends HBoxContainer
## Windows File Explorer's tab strip: the active tab is a rounded shape that
## flares out at the bottom and joins the address bar below it; the others are
## flat, with a hover fill and thin dividers. Tabs are wide while there is
## room and shrink together when there isn't.

signal tab_selected(index: int)
signal tab_close_pressed(index: int)
signal new_tab_pressed
## A tab was dragged from one position to another.
signal tab_moved(from: int, to: int)
## Right-click on a tab; `at` is in window coordinates.
signal tab_menu_requested(index: int, at: Vector2)
## A tab was dragged up or down out of the strip; `grab` is where on the tab
## the cursor holds it.
signal tab_torn(index: int, grab: float)

const UI := preload("res://showcase/ui.gd")
const HEIGHT := 32.0
const RADIUS := 8.0
const MAX_WIDTH := 240.0
const MIN_WIDTH := 72.0
## How far above or below the strip's middle a dragged tab comes away.
const TEAR := 40.0
## Room kept free to the right of the tabs: the window buttons and a stretch
## of title bar to drag the window by.
const RESERVED := 3 * 46.0 + 96.0

var current := 0
## The picture on each tab, for an app whose tabs aren't folders: a glyph's
## name, drawn in the text colour. Set before the tabs.
var glyph := ""
var _tabs: Array[Tab] = []
var _plus: Button
var _fill: Color
var _ink: Color
var _dragged: Tab  # the tab under the cursor while it is being dragged
var _settling := false  # tabs are still sliding to their slots


func _init(theme_: Theme) -> void:
	theme = theme_
	add_theme_constant_override("separation", 0)
	custom_minimum_size.y = HEIGHT
	_ink = theme.get_color("font_color", "Label")
	# The same fill as the address bar, so the active tab reads as part of it.
	_fill = UI.chrome_box(theme).bg_color
	_plus = Button.new()
	_plus.theme_type_variation = "FlatButton"
	_plus.icon = UI.icon(theme, "plus", "Icons")
	_plus.tooltip_text = "New tab (Ctrl+T)"
	_plus.focus_mode = Control.FOCUS_NONE
	_plus.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_plus.pressed.connect(new_tab_pressed.emit)
	var holder := MarginContainer.new()
	holder.add_theme_constant_override("margin_left", 6)
	holder.add_child(_plus)
	add_child(holder)


func _ready() -> void:
	get_window().size_changed.connect(_fit)
	# The strip places its own tabs, so that a dragged one can follow the
	# cursor while the others slide out of its way.
	sort_children.connect(_place)
	set_process(false)
	_fit()


func set_tabs(titles: Array, selected: int) -> void:
	for t in _tabs:
		t.queue_free()
	_tabs.clear()
	current = selected
	for i in titles.size():
		var tab := Tab.new(self, titles[i])
		_tabs.append(tab)
		add_child(tab)
		move_child(tab, i)
	_dragged = null
	_settling = false
	_fit()
	_refresh()


func set_current(index: int) -> void:
	current = index
	_refresh()


func set_title(index: int, title: String) -> void:
	if index < _tabs.size():
		_tabs[index].set_title(title)


func tab_count() -> int:
	return _tabs.size()


## A tab's rectangle in window coordinates.
func tab_rect(index: int) -> Rect2:
	return _tabs[index].get_global_rect()


func _index_of(tab: Tab) -> int:
	return _tabs.find(tab)


## Where tab `index` rests.
func _slot_x(index: int) -> float:
	return index * _tabs[0].size.x if not _tabs.is_empty() else 0.0


## Puts every tab where it is shown: in its slot, or wherever it has slid to.
func _place() -> void:
	for i in _tabs.size():
		var tab := _tabs[i]
		if tab != _dragged and not _settling:
			tab.shown_x = _slot_x(i)
		tab.position.x = tab.shown_x
	queue_redraw()


## A dragged tab follows the cursor; it takes the slot its middle is over, and
## the tabs it passes slide the other way.
func _drag_to(tab: Tab, mouse_x: float, grab: float) -> void:
	var from := _tabs.find(tab)
	if from < 0:
		return
	_dragged = tab
	tab.z_index = 1
	var width := maxf(tab.size.x, 1.0)
	tab.shown_x = clampf(mouse_x - global_position.x - grab, 0.0, _slot_x(_tabs.size() - 1))
	var to := clampi(roundi(tab.shown_x / width), 0, _tabs.size() - 1)
	if to != from:
		_tabs.remove_at(from)
		_tabs.insert(to, tab)
		move_child(tab, to)
		if current == from:
			current = to
		elif from < current and current <= to:
			current -= 1
		elif to <= current and current < from:
			current += 1
		tab_moved.emit(from, to)
	_settling = true
	set_process(true)
	_place()


## Drags the current tab from outside, for a drag that began in another
## window. `x` is in this window's coordinates.
func drag_current(x: float, grab: float) -> void:
	if current < 0 or current >= _tabs.size() or _tabs[current].size.x < 1.0:
		return  # not laid out yet
	_drag_to(_tabs[current], x, grab)


func tab_width() -> float:
	if _tabs.is_empty():
		return MAX_WIDTH
	return maxf(_tabs[0].size.x, _tabs[0].custom_minimum_size.x)


func end_drag() -> void:
	_drag_ended()


## The dragged tab was let go: it slides into its slot.
func _drag_ended() -> void:
	if _dragged:
		_dragged.z_index = 0
	_dragged = null


func _process(delta: float) -> void:
	var moving := _dragged != null
	for i in _tabs.size():
		var tab := _tabs[i]
		if tab == _dragged:
			continue
		var target := _slot_x(i)
		tab.shown_x = lerpf(tab.shown_x, target, minf(1.0, delta * 22.0))
		if absf(tab.shown_x - target) < 0.5:
			tab.shown_x = target
		else:
			moving = true
	_settling = moving
	_place()
	if not moving:
		set_process(false)


func _refresh() -> void:
	for t in _tabs:
		t.queue_redraw()
	queue_redraw()


## Shares the room out: full width while it fits, narrower together after.
func _fit() -> void:
	if _tabs.is_empty() or not is_inside_tree():
		return
	var room := float(get_window().size.x) / get_window().content_scale_factor - RESERVED - 60.0
	var width := clampf(floorf(room / _tabs.size()), MIN_WIDTH, MAX_WIDTH)
	for t in _tabs:
		t.custom_minimum_size = Vector2(width, HEIGHT)


func _draw() -> void:
	if current < 0 or current >= _tabs.size():
		return
	# Thin dividers between tabs that are neither active nor hovered.
	for i in _tabs.size() - 1:
		if _settling or i == current or i + 1 == current or _tabs[i].hovered or _tabs[i + 1].hovered:
			continue
		var x := _tabs[i].position.x + _tabs[i].size.x
		draw_line(Vector2(x, 9), Vector2(x, HEIGHT - 9), Color(_ink, 0.18), 1.0)
	# The active tab's bottom corners curve outwards into the bar below.
	var tab := _tabs[current]
	var bottom := tab.position.y + tab.size.y
	draw_colored_polygon(_flare(Vector2(tab.position.x, bottom), -1.0), _fill)
	draw_colored_polygon(_flare(Vector2(tab.position.x + tab.size.x, bottom), 1.0), _fill)


## The concave corner beside a tab's bottom edge; `side` is -1 left, 1 right.
func _flare(corner: Vector2, side: float) -> PackedVector2Array:
	var points := PackedVector2Array([corner])
	var centre := corner + Vector2(side * RADIUS, -RADIUS)
	for i in 9:
		var a := PI / 2.0 * (i / 8.0)
		# From straight below the centre round to level with it, on the tab's side.
		points.append(centre + Vector2(-side * sin(a), cos(a)) * RADIUS)
	return points


## One tab: folder icon, title and close button.
class Tab extends MarginContainer:
	var hovered := false
	var shown_x := 0.0  # where the strip draws this tab
	var _grab := 0.0  # where on the tab the press landed
	var _strip: Control
	var _label: Label
	var _icon: TextureRect
	var _close: Button
	var _press_x := NAN  # where a press on this tab started, while it is held
	var _dragging := false
	var _held_since := 0  # when dragged files arrived over this tab

	func _init(strip: Control, title: String) -> void:
		_strip = strip
		mouse_filter = Control.MOUSE_FILTER_STOP
		add_theme_constant_override("margin_left", 12)
		add_theme_constant_override("margin_right", 6)
		add_theme_constant_override("margin_top", 0)
		add_theme_constant_override("margin_bottom", 0)
		_icon = TextureRect.new()
		var icon := _icon
		icon.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_label = Label.new()
		_label.clip_text = true
		_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_label.add_theme_font_size_override("font_size", 12)
		_close = Button.new()
		_close.icon = UI.glyph("close", _strip._ink, 10)
		_close.focus_mode = Control.FOCUS_NONE
		_close.tooltip_text = "Close tab (Ctrl+W)"
		_close.custom_minimum_size = Vector2(24, 24)
		_close.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_close.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		# Its own styles, and not a flat button's: those draw nothing at all,
		# under the pointer included.
		for state in ["normal", "focus", "disabled"]:
			_close.add_theme_stylebox_override(state, StyleBoxEmpty.new())
		for state in ["hover", "pressed", "hover_pressed"]:
			var hot := StyleBoxFlat.new()
			hot.bg_color = Color(_strip._ink, 0.1 if state == "hover" else 0.18)
			hot.set_corner_radius_all(4)
			_close.add_theme_stylebox_override(state, hot)
		_close.pressed.connect(_on_close)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(icon)
		row.add_child(_label)
		row.add_child(_close)
		add_child(row)
		set_title(title)
		mouse_entered.connect(_set_hovered.bind(true))
		mouse_exited.connect(_set_hovered.bind(false))

	func set_title(title: String) -> void:
		_label.text = title
		tooltip_text = title
		# The drive list has a computer; everything else is a folder.
		if _strip.glyph != "":
			_icon.texture = UI.glyph(_strip.glyph, Color(_strip._ink, 0.75), 16)
		elif title == "This PC":
			_icon.texture = UI.glyph("display", Color("1aa0e8"), 16)
		else:
			_icon.texture = UI.glyph("folder", Color("e8a33d"), 16, true)

	func _on_close() -> void:
		_strip.tab_close_pressed.emit(_strip._index_of(self))

	func _set_hovered(on: bool) -> void:
		# Moving onto the close button leaves the tab's own area but not the tab.
		hovered = on
		if not on:
			_held_since = 0
		_strip._refresh()

	func _gui_input(event: InputEvent) -> void:
		var mb := event as InputEventMouseButton
		var mm := event as InputEventMouseMotion
		if mb and mb.button_index == MOUSE_BUTTON_LEFT:
			# Chosen on press, as browser tabs are; holding on lets it be dragged.
			_press_x = mb.global_position.x if mb.pressed else NAN
			_grab = mb.position.x
			_dragging = false
			if mb.pressed:
				_strip.tab_selected.emit(_strip._index_of(self))
			else:
				_strip._drag_ended()
			accept_event()
		elif mb and mb.pressed and mb.button_index == MOUSE_BUTTON_MIDDLE:
			_on_close()
			accept_event()
		elif mb and mb.pressed and mb.button_index == MOUSE_BUTTON_RIGHT:
			_strip.tab_menu_requested.emit(_strip._index_of(self), mb.global_position)
			accept_event()
		elif mm and not is_nan(_press_x) and mm.button_mask & MOUSE_BUTTON_MASK_LEFT:
			if absf(mm.global_position.y - (_strip.global_position.y + HEIGHT / 2.0)) > TEAR:
				# Pulled out of the strip. This tab may be freed by what
				# follows, so that waits until this event is over.
				_press_x = NAN
				_dragging = false
				_strip._drag_ended()
				_strip.tab_torn.emit.call_deferred(_strip._index_of(self), _grab)
				return
			if absf(mm.global_position.x - _press_x) > 8.0:
				_dragging = true
			if _dragging:
				_strip._drag_to(self, mm.global_position.x, _grab)

	## Files held over a tab for a moment bring it forward, so they can be
	## dropped into its folder.
	func _can_drop_data(_at: Vector2, data: Variant) -> bool:
		if data is Dictionary and data.get("type", "") == "files":
			var now := Time.get_ticks_msec()
			if _held_since == 0:
				_held_since = now
			elif now - _held_since > 500:
				_held_since = 0
				_strip.tab_selected.emit(_strip._index_of(self))
		return false

	func _draw() -> void:
		var active: bool = _strip._index_of(self) == _strip.current
		var box := StyleBoxFlat.new()
		box.corner_detail = 8
		if active:
			box.bg_color = _strip._fill
			box.corner_radius_top_left = int(RADIUS)
			box.corner_radius_top_right = int(RADIUS)
			draw_style_box(box, Rect2(Vector2.ZERO, size))
		elif hovered:
			box.bg_color = Color(_strip._ink, 0.06)
			box.set_corner_radius_all(6)
			draw_style_box(box, Rect2(2, 1, size.x - 4, size.y - 5))
		_label.add_theme_color_override("font_color", _strip._ink if active else Color(_strip._ink, 0.78))
