extends Node
## Carries a tab between explorer windows while the mouse button is held.
##
## A tab pulled out of its strip becomes a window that follows the cursor
## ("floating"). Held over another window's tab strip, that window takes the
## tab in and the drag carries on inside its strip ("docked"), from where it
## can be pulled out again. Letting go leaves things as they are.
##
## The control that was first pressed may be gone by then, so this watches the
## mouse itself rather than waiting for events.

var _floating: Node  # the explorer whose window follows the cursor
var _offset := Vector2i.ZERO  # from that window's corner to the cursor
var _docked: Node  # the explorer whose strip holds the dragged tab
var _grab := 0.0  # where on the tab the cursor holds it


## Starts carrying `explorer`'s window, which shows the one tab being dragged.
static func begin(explorer: Node, offset: Vector2i) -> Node:
	var drag := new()
	drag._floating = explorer
	drag._offset = offset
	explorer.get_tree().root.add_child(drag)
	return drag


func _process(_delta: float) -> void:
	step(DisplayServer.mouse_get_position(), DisplayServer.mouse_get_button_state() & MOUSE_BUTTON_MASK_LEFT != 0)


## One look at the mouse: where it is on the screen and whether it is held.
func step(mouse: Vector2i, held: bool) -> void:
	if not held:
		if is_instance_valid(_docked):
			_docked._end_docked_drag()
		_finish()
	elif _floating != null:
		if not is_instance_valid(_floating):
			_finish()
			return
		_floating._move_window(mouse - _offset)
		for other in get_tree().get_nodes_in_group("explorers"):
			if other != _floating and other._can_dock(mouse):
				var state: Dictionary = _floating._give_tab()
				_floating = null
				_docked = other
				_grab = other._dock_tab(state, mouse)
				return
	elif _docked != null:
		if not is_instance_valid(_docked):
			_finish()
		elif not _docked._drag_docked(mouse, _grab):
			# Pulled out again: back to a window of its own.
			var torn: Array = _docked._tear_out(_docked._tab, _grab, mouse)
			_docked = null
			_floating = torn[0]
			_offset = torn[1]


func _finish() -> void:
	_floating = null
	_docked = null
	set_process(false)
	queue_free()
