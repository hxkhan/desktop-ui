extends SceneTree
## Regenerates every theme in res://themes from tools/theme_gen/specs.gd.
##   godot --headless --path . --script tools/build_themes.gd

const Specs := preload("res://tools/theme_gen/specs.gd")
const Builder := preload("res://tools/theme_gen/builder.gd")


func _init() -> void:
	DirAccess.make_dir_recursive_absolute("res://themes")
	for spec in Specs.all():
		var theme: Theme = Builder.new().build(spec)
		var path := "res://themes/%s.tres" % spec.id
		var err := ResourceSaver.save(theme, path)
		print("%s -> %s (%s)" % [spec.name, path, error_string(err)])
	quit()
