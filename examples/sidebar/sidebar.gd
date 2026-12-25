extends PanelContainer
## A macOS-style window made with Desktop UI: a sidebar that runs the full
## height with the window buttons at its top, and a toolbar beside it. Both
## are TitleBar nodes, so the empty parts of either move the window.
##
## The scene holds the whole layout. This script only fills in what a scene
## can't say: icons taken from the theme, and the switch between light and dark.
##
## Run it by itself: godot --path . --scene examples/sidebar/sidebar.tscn

const THEMES := "res://addons/desktop_ui/themes/%s_%s.tres"

## Which family of themes to use: macos27, cupertino, fluent, adwaita or material.
@export var family := "macos27"

@onready var _toolbar: Control = $Columns/Main/Rows/Bar/Toolbar
@onready var _dark: CheckButton = $Columns/Main/Rows/Page/Column/Dark


func _ready() -> void:
	_dark.toggled.connect(_set_dark)
	_show_icons()


func _set_dark(on: bool) -> void:
	theme = load(THEMES % [family, "dark" if on else "light"])
	_show_icons()


## The themes carry a set of line icons, in the theme's own colours.
func _show_icons() -> void:
	for button: Button in _toolbar.get_node("Actions/Row").get_children():
		button.icon = get_theme_icon(button.name.to_lower(), "Icons")
	(_toolbar.get_node("Search/Row/Icon") as TextureRect).texture = get_theme_icon("search", "IconsSecondary")
