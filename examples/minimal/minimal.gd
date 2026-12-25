extends PanelContainer
## The least a window made with Desktop UI needs: a theme on the root control
## and a TitleBar at the top. Everything else here is ordinary Godot controls
## in a scene, styled by the theme alone.
##
## Run it by itself: godot --path . --scene examples/minimal/minimal.tscn

const THEMES := "res://addons/desktop_ui/themes/%s_%s.tres"

## Which family of themes the switch in the title bar goes between:
## macos27, fluent, cupertino, adwaita or material.
@export var family := "fluent"

@onready var _dark: Button = $Rows/Bar/TitleBar/Dark


func _ready() -> void:
	_dark.toggled.connect(_set_dark)


func _set_dark(on: bool) -> void:
	theme = load(THEMES % [family, "dark" if on else "light"])
