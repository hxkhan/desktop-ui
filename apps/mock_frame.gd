extends Node
## Stands in for the window frame (native/window_chrome.gd) where an app has
## no window of its own: inside a page, as in the web demo. It hands out
## window buttons that are only drawn, and nothing moves.

const TrafficLights := preload("res://showcase/traffic_lights.gd")
const CaptionButtons := preload("res://showcase/caption_buttons.gd")

@warning_ignore("unused_signal")
signal close_pressed

var bar_drag := 0.0


func new_drag_area() -> Control:
	var area := Control.new()
	area.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	area.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return area


func new_caption_buttons() -> Control:
	return CaptionButtons.new()


func new_traffic_lights() -> Control:
	return TrafficLights.new()


func track(_bar: Control, _drag: Control, _buttons: Control = null) -> void:
	pass
