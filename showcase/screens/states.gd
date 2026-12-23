extends RefCounted
## Every interactive state side by side, so hover / pressed / disabled / focus
## styling can be reviewed without touching the mouse.

const UI := preload("res://showcase/ui.gd")

const BUTTONS := [
	["Button", "Button", ""], ["Primary", "Button", "PrimaryButton"], ["Danger", "Button", "DangerButton"],
	["Subtle", "Button", "SubtleButton"], ["Tint", "Button", "TintButton"],
	["Flat", "Button", "FlatButton"], ["Glass", "Button", "GlassButton"], ["Pop-up", "OptionButton", ""],
]
const STATES := ["normal", "hover", "pressed", "disabled", "focus"]
const FONT := {"normal": "font_color", "hover": "font_hover_color", "pressed": "font_pressed_color", "disabled": "font_disabled_color", "focus": "font_focus_color"}


static func build(ctx: Dictionary) -> Control:
	var theme: Theme = ctx.theme
	var grid := GridContainer.new()
	grid.columns = STATES.size() + 1
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	grid.add_child(Control.new())
	for s in STATES:
		grid.add_child(UI.label(s.capitalize(), "CaptionLabel"))
	for b in BUTTONS:
		grid.add_child(UI.center_v(UI.label(b[0], "SecondaryLabel")))
		for s in STATES:
			grid.add_child(_button(theme, b[1], b[2], s))
	grid.add_child(UI.center_v(UI.label("Text field", "SecondaryLabel")))
	for s in ["normal", "", "", "read_only", "focus"]:
		grid.add_child(_field(theme, s) if s != "" else Control.new())
	grid.add_child(UI.center_v(UI.label("Check box", "SecondaryLabel")))
	for s in [["unchecked", false], ["checked", false], ["radio_checked", false], ["checked_disabled", true], ["unchecked_disabled", true]]:
		grid.add_child(_icon_label(theme, "CheckBox", s[0], s[1]))
	grid.add_child(UI.center_v(UI.label("Switch", "SecondaryLabel")))
	for s in [["unchecked", false], ["checked", false], ["", false], ["checked_disabled", true], ["unchecked_disabled", true]]:
		grid.add_child(_icon_label(theme, "CheckButton", s[0], s[1]) if s[0] != "" else Control.new())

	var rows := UI.vbox([
		_swatches(theme, "Tabs", "TabBar", [["tab_unselected", "font_unselected_color"], ["tab_hovered", "font_hovered_color"], ["tab_selected", "font_selected_color"]], 0),
		_swatches(theme, "Tree rows", "Tree", [["", "font_color"], ["hovered", "font_hovered_color"], ["selected", "font_selected_color"]], 100),
		_swatches(theme, "Menu items", "PopupMenu", [["", "font_color"], ["hover", "font_hover_color"], ["", "font_disabled_color"]], 100),
		_swatches(theme, "Menu bar", "MenuBar", [["normal", "font_color"], ["hover", "font_hover_color"], ["pressed", "font_pressed_color"]], 0),
		_swatches(theme, "Scroll thumb", "HScrollBar", [["grabber", ""], ["grabber_highlight", ""], ["grabber_pressed", ""]], 90),
		_swatches(theme, "Stepper", "SpinBox", [["up_background", ""], ["up_background_hovered", ""], ["up_background_pressed", ""]], 22),
	], 12)

	var link_row := UI.hbox([UI.center_v(UI.label("Link", "SecondaryLabel"))], 18)
	for c in ["font_color", "font_hover_color", "font_pressed_color"]:
		var l := UI.label("Learn more…")
		l.add_theme_color_override("font_color", _color(theme, c, "LinkButton"))
		link_row.add_child(l)
	rows.add_child(link_row)

	var head := UI.vbox([UI.label("States", "HeaderMedium"), UI.label("Normal, hover, pressed, disabled and focus styling of each control.", "SecondaryLabel")], 2)
	var cols := UI.hbox([UI.panel("GroupBox", UI.margin(grid, 4, 10, 4, 10)), UI.expand(UI.panel("GroupBox", UI.margin(rows, 4, 10, 4, 10)))], 20)
	for c in cols.get_children():
		c.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	return UI.panel("ContentPanel", UI.margin(UI.vbox([head, cols], 18), 28, 14 + ctx.inset, 28, 24))


static func _button(theme: Theme, cls: String, variation: String, state: String) -> Control:
	var b: Button = ClassDB.instantiate(cls)
	var type := variation if variation != "" else cls
	b.theme_type_variation = variation
	if b is OptionButton:
		b.add_item("Option")
	else:
		b.text = "Label"
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.focus_mode = Control.FOCUS_NONE
	b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	var style := "normal" if state == "focus" else state
	for s in ["normal", "hover", "pressed", "disabled"]:
		b.add_theme_stylebox_override(s, _style(theme, style, type))
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_disabled_color"]:
		b.add_theme_color_override(c, _color(theme, FONT[state], type))
	if state == "focus":
		_overlay(b, _style(theme, "focus", type))
	return b


static func _field(theme: Theme, state: String) -> Control:
	var le := LineEdit.new()
	le.text = "Text"
	le.custom_minimum_size = Vector2(84, 0)
	le.mouse_filter = Control.MOUSE_FILTER_IGNORE
	le.focus_mode = Control.FOCUS_NONE
	if state == "read_only":
		le.editable = false
	if state == "focus":
		var fsb := theme.get_stylebox("focus", "LineEdit")
		if fsb is StyleBoxTexture or (fsb is StyleBoxFlat and (fsb as StyleBoxFlat).draw_center):
			le.add_theme_stylebox_override("normal", theme.get_stylebox("focus", "LineEdit"))
		else:
			_overlay(le, theme.get_stylebox("focus", "LineEdit"))
	return le


static func _overlay(target: Control, sb: StyleBox) -> void:
	var p := Panel.new()
	p.add_theme_stylebox_override("panel", sb)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.set_anchors_preset(Control.PRESET_FULL_RECT)
	target.add_child(p)


static func _icon_label(theme: Theme, type: String, icon: String, disabled: bool) -> Control:
	var l := UI.label("Label")
	if disabled:
		l.add_theme_color_override("font_color", _color(theme, "font_disabled_color", type))
	return UI.hbox([UI.icon_rect(theme.get_icon(icon, type)), l], 7)


static func _swatches(theme: Theme, title: String, type: String, items: Array, min_w: int) -> Control:
	var t := UI.label(title, "SecondaryLabel")
	t.custom_minimum_size = Vector2(90, 0)
	var h := UI.hbox([UI.center_v(t)], 8)
	for it in items:
		var p := PanelContainer.new()
		p.add_theme_stylebox_override("panel", _style(theme, it[0], type) if it[0] != "" else StyleBoxEmpty.new())
		p.custom_minimum_size = Vector2(min_w, 24 if it[1] != "" else 8)
		p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		if it[1] != "":
			var l := UI.label((it[0].trim_prefix("tab_") if it[0] != "" else it[1].trim_prefix("font_").trim_suffix("_color").replace("color", "normal")).capitalize())
			l.add_theme_color_override("font_color", _color(theme, it[1], type))
			var pad := 8 if type in ["Tree", "PopupMenu"] else 0
			p.add_child(UI.margin(l, pad, 0, pad, 0))
		h.add_child(p)
	return h


## Theme lookups that follow type variations and class inheritance.
static func _style(theme: Theme, item: String, type: String) -> StyleBox:
	var t := type
	while t != "":
		if theme.has_stylebox(item, t):
			return theme.get_stylebox(item, t)
		t = _parent(theme, t)
	return ThemeDB.get_default_theme().get_stylebox(item, type)


static func _color(theme: Theme, item: String, type: String) -> Color:
	var t := type
	while t != "":
		if theme.has_color(item, t):
			return theme.get_color(item, t)
		t = _parent(theme, t)
	return ThemeDB.get_default_theme().get_color(item, type)


static func _parent(theme: Theme, type: String) -> String:
	var base := String(theme.get_type_variation_base(type))
	if base != "":
		return base
	return String(ClassDB.get_parent_class(type)) if ClassDB.class_exists(type) else ""
