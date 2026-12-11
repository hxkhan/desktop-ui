extends Control
## Windows caption buttons (minimise, maximise, close), drawn as window chrome.

const W := 46.0
const H := 32.0


func _init() -> void:
	custom_minimum_size = Vector2(W * 3, H)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	var c := get_theme_color("font_color", "Label")
	var y := H / 2.0
	var x := W / 2.0
	draw_line(Vector2(x - 5, y), Vector2(x + 5, y), c, 1.0)
	x += W
	draw_rect(Rect2(x - 5, y - 5, 10, 10), c, false, 1.0)
	x += W
	draw_line(Vector2(x - 5, y - 5), Vector2(x + 5, y + 5), c, 1.0, true)
	draw_line(Vector2(x + 5, y - 5), Vector2(x - 5, y + 5), c, 1.0, true)
