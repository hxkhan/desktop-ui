extends Control
## macOS window buttons, drawn rather than themed since they are window chrome.

const COLORS := [Color("ff5f57"), Color("febc2e"), Color("28c840")]


func _init() -> void:
	custom_minimum_size = Vector2(54, 14)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	for i in 3:
		var c := Vector2(7 + i * 20, 7)
		draw_circle(c, 6.5, COLORS[i].darkened(0.12), true, -1.0, true)
		draw_circle(c, 6.0, COLORS[i], true, -1.0, true)
