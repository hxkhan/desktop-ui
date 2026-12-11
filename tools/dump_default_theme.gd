extends SceneTree
# Prints every item of Godot's built-in theme, as a reference for theme authors.
func _init() -> void:
	var t := ThemeDB.get_default_theme()
	var types := Array(t.get_type_list())
	types.sort()
	for ty in types:
		print("## ", ty)
		for pair in [["style", t.get_stylebox_list(ty)], ["icon", t.get_icon_list(ty)], ["color", t.get_color_list(ty)], ["const", t.get_constant_list(ty)], ["font", t.get_font_list(ty)], ["fsize", t.get_font_size_list(ty)]]:
			if pair[1].size() > 0:
				var items := []
				for n in pair[1]:
					if pair[0] == "const":
						items.append("%s=%d" % [n, t.get_constant(n, ty)])
					elif pair[0] == "fsize":
						items.append("%s=%d" % [n, t.get_font_size(n, ty)])
					else:
						items.append(n)
				print("  ", pair[0], ": ", ", ".join(items))
	quit()
