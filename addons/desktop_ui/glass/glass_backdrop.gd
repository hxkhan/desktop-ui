extends ColorRect
## Blurred backdrop for a translucent panel. Add it with
## `GlassBackdrop.attach(panel)`: it sits behind the panel's own style box,
## follows its size and copies its corner radii.
##
## It blurs the most recent screen copy. To see through a window to the scene
## behind it, put a BackBufferCopy (copy mode: Viewport) after the background
## and before the window; otherwise the copy is taken at the first glass panel.
##
## Themes cannot carry shaders, so this is the one piece of the glass look that
## lives outside the .tres files.

const GLASS_SHADER := preload("res://addons/desktop_ui/glass/glass.gdshader")


static func attach(panel: Control, blur: float = 3.5, saturation: float = 1.3) -> ColorRect:
	var backdrop: ColorRect = load("res://addons/desktop_ui/glass/glass_backdrop.gd").new()
	var mat := ShaderMaterial.new()
	mat.shader = GLASS_SHADER
	mat.set_shader_parameter("blur", blur)
	mat.set_shader_parameter("saturation", saturation)
	backdrop.material = mat
	backdrop.show_behind_parent = true
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(backdrop, false, Node.INTERNAL_MODE_FRONT)
	return backdrop


func _ready() -> void:
	var parent := get_parent() as Control
	if parent is Container:
		(parent as Container).sort_children.connect(_fit)
	parent.resized.connect(_fit)
	parent.theme_changed.connect(_fit)
	_fit()


func _fit() -> void:
	var parent := get_parent() as Control
	position = Vector2.ZERO
	size = parent.size
	var r := Vector4.ZERO
	var style := parent.get_theme_stylebox("panel")
	var limit := minf(size.x, size.y) * 0.5
	if style is StyleBoxFlat:
		var sb := style as StyleBoxFlat
		r = Vector4(
			minf(sb.corner_radius_bottom_right, limit), minf(sb.corner_radius_top_right, limit),
			minf(sb.corner_radius_bottom_left, limit), minf(sb.corner_radius_top_left, limit))
	elif style and style.has_meta("radii"):
		# Vector nine-patch from the theme generator: [tl, tr, br, bl].
		var m: Array = style.get_meta("radii")
		r = Vector4(minf(m[2], limit), minf(m[1], limit), minf(m[3], limit), minf(m[0], limit))
	var mat := material as ShaderMaterial
	mat.set_shader_parameter("rect_size", size)
	mat.set_shader_parameter("radii", r)
