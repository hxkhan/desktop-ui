extends RefCounted
## The look the apps share: which theme, light or dark, which OS layout, the
## accent colour and the text size. The Settings app changes it; every app
## that is open follows. It is saved between runs.
##
## A node in the group GROUP has its `_look_changed()` called after a change.

const Specs := preload("res://tools/theme_gen/specs.gd")
const Builder := preload("res://tools/theme_gen/builder.gd")
const GROUP := "follows_look"
const FILE := "user://look.cfg"
## Theme families: id, name, and whether its own layout is the Windows one.
const FAMILIES := [
	["macos27", "macOS 27", false], ["fluent", "Windows 11", true], ["cupertino", "Cupertino", false],
	["adwaita", "Adwaita", true], ["material", "Material 3", true],
]
## Text sizes: name and points added to the theme's own.
const TEXT_SIZES := [["Small", -1], ["Default", 0], ["Large", 2], ["Larger", 4]]

static var family := "fluent"
## "light", "dark" or "auto" (follow the system).
static var mode := "auto"
static var win := true
## Null for the theme's own accent colour.
static var accent: Variant = null
## Points added to the theme's text size.
static var bigger := 0
## Off for tests and captures, which must not change what is saved.
static var persist := true
## Called with each theme before it is first used, to adjust it: the web
## demo swaps fonts a browser can't supply.
static var prepare := Callable()
static var _started := false
static var _prepared := {}
static var _built := {}


## Sets the defaults for this system, then what was saved. Safe to call often.
static func start() -> void:
	if _started:
		return
	_started = true
	family = system_family()
	win = own_layout(family)
	if not persist:
		return
	var cfg := ConfigFile.new()
	if cfg.load(FILE) != OK:
		return
	var saved: String = cfg.get_value("look", "family", family)
	if own_layout(saved) != null:
		family = saved
	mode = cfg.get_value("look", "mode", mode)
	win = cfg.get_value("look", "windows_layout", win)
	var tint: String = cfg.get_value("look", "accent", "")
	accent = Color(tint) if tint != "" else null
	bigger = cfg.get_value("look", "bigger", 0)


static func save() -> void:
	if not persist:
		return
	var cfg := ConfigFile.new()
	cfg.set_value("look", "family", family)
	cfg.set_value("look", "mode", mode)
	cfg.set_value("look", "windows_layout", win)
	cfg.set_value("look", "accent", (accent as Color).to_html(false) if accent != null else "")
	cfg.set_value("look", "bigger", bigger)
	cfg.save(FILE)


## The theme family that belongs to the system this runs on.
static func system_family() -> String:
	var system := OS.get_name()
	if system == "Windows":
		return "fluent"
	if system == "Android":
		return "material"
	if system in ["Linux", "FreeBSD", "NetBSD", "OpenBSD", "BSD"]:
		return "adwaita"
	return "macos27"


## Whether a family's own layout is the Windows one; null if there is no
## such family.
static func own_layout(id: String) -> Variant:
	for f in FAMILIES:
		if f[0] == id:
			return f[2]
	return null


static func system_dark() -> bool:
	return DisplayServer.is_dark_mode_supported() and DisplayServer.is_dark_mode()


static func dark() -> bool:
	return system_dark() if mode == "auto" else mode == "dark"


## The id of the theme in use, such as "fluent_dark".
static func theme_id() -> String:
	return "%s_%s" % [family, "dark" if dark() else "light"]


## Picks a theme by id: its family, and light or dark for good.
static func set_theme_id(id: String) -> void:
	var cut := id.rfind("_")
	if cut > 0 and own_layout(id.left(cut)) != null:
		family = id.left(cut)
		mode = "dark" if id.ends_with("_dark") else "light"


static func theme() -> Theme:
	return theme_for(theme_id())


## A theme by id, with the chosen accent colour and text size. With neither
## changed this is the saved .tres; otherwise it is built now, once.
static func theme_for(id: String) -> Theme:
	if accent == null and bigger == 0:
		return _ready_theme(load("res://addons/desktop_ui/themes/%s.tres" % id))
	var key := "%s|%s|%d" % [id, (accent as Color).to_html() if accent != null else "", bigger]
	if not _built.has(key):
		var spec := Specs.by_id(id, accent, bigger)
		if spec.is_empty():
			return _ready_theme(load("res://addons/desktop_ui/themes/%s.tres" % id))
		_built[key] = Builder.new().build(spec)
	return _ready_theme(_built[key])


static func _ready_theme(made: Theme) -> Theme:
	if prepare.is_valid() and not _prepared.has(made):
		_prepared[made] = true
		prepare.call(made)
	return made


## The accent colour in use, the theme's own or the chosen one.
static func accent_color() -> Color:
	return theme().get_color("font_color", "LinkButton")


## Tells every open app that the look changed.
static func announce(tree: SceneTree) -> void:
	save()
	tree.call_group(GROUP, "_look_changed")
