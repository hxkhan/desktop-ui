extends SceneTree
## Crops and magnifies regions of a screenshot for pixel-level review.
##   godot --headless --script tools/zoom.gd -- <in.png> <out.png> <scale> x,y,w,h [x,y,w,h ...]
func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var src := Image.load_from_file(a[0])
	var scale := int(a[2])
	var tiles: Array[Image] = []
	var total_w := 0
	var max_h := 0
	for i in range(3, a.size()):
		var r := a[i].split(",")
		var t := src.get_region(Rect2i(int(r[0]), int(r[1]), int(r[2]), int(r[3])))
		t.resize(t.get_width() * scale, t.get_height() * scale, Image.INTERPOLATE_NEAREST)
		tiles.append(t)
		total_w += t.get_width() + 8
		max_h = maxi(max_h, t.get_height())
	var out := Image.create(total_w, max_h, false, src.get_format())
	out.fill(Color(1, 0, 1))
	var x := 0
	for t in tiles:
		out.blit_rect(t, Rect2i(Vector2i.ZERO, t.get_size()), Vector2i(x, 0))
		x += t.get_width() + 8
	out.save_png(a[1])
	quit()
