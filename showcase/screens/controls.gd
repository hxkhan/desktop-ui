extends RefCounted
## Gallery of every themed control.

const UI := preload("res://showcase/ui.gd")


static func build(ctx: Dictionary) -> Control:
	var theme: Theme = ctx.theme
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 20)
	grid.add_theme_constant_override("v_separation", 18)
	for c in [_buttons(theme), _selection(), _text(theme), _pickers(), _ranges(), _tabs(), _tree(theme), _list(theme), _misc(), _code(), _graph(), _split()]:
		grid.add_child(c)

	var head := UI.vbox([UI.label("Controls", "HeaderMedium"), UI.label("Every built-in Godot control, styled by the selected theme.", "SecondaryLabel")], 2)
	var body := UI.vbox([head, grid], 18)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.add_child(UI.expand(UI.margin(body, 28, 0, 28, 24)))
	return UI.panel("ContentPanel", UI.margin(scroll, 0, 14 + ctx.inset, 0, 4))


static func _card(title: String, content: Control) -> Control:
	var box := UI.panel("GroupBox", UI.margin(content, 0, 8, 0, 8))
	box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var v := UI.vbox([UI.label(title, "SectionLabel"), box], 6)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return v


static func _flow(children: Array) -> HFlowContainer:
	var f := HFlowContainer.new()
	f.add_theme_constant_override("h_separation", 8)
	f.add_theme_constant_override("v_separation", 8)
	for c in children:
		f.add_child(c)
	return f


static func _buttons(theme: Theme) -> Control:
	var disabled := UI.button("Disabled")
	disabled.disabled = true
	var toggle := UI.button("Toggle", "ToggleButton")
	toggle.toggle_mode = true
	toggle.button_pressed = true
	var prim_dis := UI.button("Primary", "PrimaryButton")
	prim_dis.disabled = true
	var link := LinkButton.new()
	link.text = "Learn more…"
	link.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var glass := UI.hbox([
		UI.button("", "GlassButton", UI.icon(theme, "sidebar")),
		UI.button("", "GlassButton", UI.icon(theme, "share")),
		UI.button("Edit", "GlassButton", UI.icon(theme, "pencil")),
		UI.button("", "FlatButton", UI.icon(theme, "ellipsis")),
	], 6)
	return _card("Buttons", UI.vbox([
		_flow([UI.button("Button"), UI.button("Primary", "PrimaryButton"), UI.button("Delete", "DangerButton")]),
		_flow([toggle, disabled, prim_dis]),
		_flow([glass, UI.button("Flat", "FlatButton"), link]),
	], 10))


static func _selection() -> Control:
	var col1 := UI.vbox([], 4)
	for spec in [["Checked", true, false], ["Unchecked", false, false], ["Disabled", true, true]]:
		var c := CheckBox.new()
		c.text = spec[0]
		c.button_pressed = spec[1]
		c.disabled = spec[2]
		col1.add_child(c)
	var grp := ButtonGroup.new()
	var col2 := UI.vbox([], 4)
	for i in 3:
		var r := CheckBox.new()
		r.text = ["Small", "Medium", "Large"][i]
		r.button_group = grp
		r.button_pressed = i == 1
		col2.add_child(r)
	var col3 := UI.vbox([], 4)
	for spec in [["Wi-Fi", true, false], ["Bluetooth", false, false], ["Locked", true, true]]:
		var s := CheckButton.new()
		s.text = spec[0]
		s.button_pressed = spec[1]
		s.disabled = spec[2]
		col3.add_child(s)
	return _card("Selection", UI.hbox([UI.expand(col1), UI.expand(col2), UI.expand(col3)], 12))


static func _text(theme: Theme) -> Control:
	var name := LineEdit.new()
	name.placeholder_text = "Name"
	var mail := LineEdit.new()
	mail.text = "johnny@example.com"
	mail.clear_button_enabled = true
	var spin := SpinBox.new()
	spin.value = 12
	spin.suffix = "pt"
	var ro := LineEdit.new()
	ro.text = "Read only"
	ro.editable = false
	var edit := TextEdit.new()
	edit.text = "Multi-line text.\nThe quick brown fox jumps over\nthe lazy dog and keeps running\nuntil the scroll bar appears."
	# Tall enough for three whole lines, whatever the theme's text size.
	var line := theme.get_font("font", "TextEdit").get_height(theme.get_font_size("font_size", "TextEdit")) + theme.get_constant("line_spacing", "TextEdit")
	edit.custom_minimum_size = Vector2(0, floorf(line * 3.0 + theme.get_stylebox("normal", "TextEdit").get_minimum_size().y) - 3.0)
	return _card("Text Input", UI.vbox([
		UI.hbox([UI.expand(name), UI.expand(mail)]),
		UI.hbox([UI.expand(UI.search_box(theme)), spin, UI.expand(ro)]),
		edit,
	], 8))


static func _pickers() -> Control:
	var menu := MenuButton.new()
	menu.text = "Actions"
	menu.flat = false
	for i in ["Duplicate", "Rename…", "Move to Trash"]:
		menu.get_popup().add_item(i)
	var off := UI.option(["Unavailable"])
	off.disabled = true
	var color := ColorPickerButton.new()
	color.color = Color("ff9f0a")
	color.custom_minimum_size = Vector2(44, 26)
	var color2 := ColorPickerButton.new()
	color2.color = Color("30d158")
	color2.custom_minimum_size = Vector2(44, 26)
	return _card("Menus & Pickers", UI.vbox([
		UI.row("Pop-up button", UI.option(["Automatic", "Light", "Dark"])),
		UI.row("Pull-down menu", menu),
		UI.row("Disabled", off),
		UI.row("Colour well", UI.hbox([color, color2])),
	], 0))


static func _ranges() -> Control:
	var s1 := HSlider.new()
	s1.value = 40
	var s2 := HSlider.new()
	s2.max_value = 5
	s2.value = 2
	s2.tick_count = 6
	s2.ticks_on_borders = true
	var s3 := HSlider.new()
	s3.value = 70
	s3.editable = false
	var p1 := ProgressBar.new()
	p1.value = 62
	p1.show_percentage = false
	var p2 := ProgressBar.new()
	p2.value = 30
	var v := VSlider.new()
	v.value = 55
	v.custom_minimum_size = Vector2(0, 90)
	var col := UI.vbox([s1, s2, s3, p1, p2], 12)
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	return _card("Sliders & Progress", UI.hbox([UI.expand(col), v], 16))


static func _tabs() -> Control:
	var tc := TabContainer.new()
	tc.tab_alignment = TabBar.ALIGNMENT_CENTER
	for n in ["General", "Advanced", "About"]:
		var page := UI.vbox([UI.label(n + " settings"), UI.label("Content of the %s tab." % n.to_lower(), "SecondaryLabel")], 2)
		page.name = n
		tc.add_child(page)
	tc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	return _card("Tabs", UI.vbox([UI.hbox([UI.segmented(["Day", "Week", "Month", "Year"], 1), UI.spacer()]), tc], 10))


static func _tree(theme: Theme) -> Control:
	var tree := Tree.new()
	tree.columns = 2
	tree.select_mode = Tree.SELECT_ROW
	tree.column_titles_visible = true
	tree.set_column_title(0, "Name")
	tree.set_column_title(1, "Size")
	tree.set_column_title_alignment(0, HORIZONTAL_ALIGNMENT_LEFT)
	tree.set_column_title_alignment(1, HORIZONTAL_ALIGNMENT_LEFT)
	tree.set_column_expand(1, false)
	tree.set_column_custom_minimum_width(1, 70)
	tree.hide_root = true
	tree.custom_minimum_size = Vector2(0, 150)
	var root := tree.create_item()
	var folder := UI.icon(theme, "folder", "IconsAccent")
	var file := UI.icon(theme, "file", "IconsSecondary")
	var proj := _item(tree, root, "Project", "--", folder)
	_item(tree, proj, "theme.tres", "11 KB", file)
	var sel := _item(tree, proj, "showcase.tscn", "4 KB", file)
	var assets := _item(tree, proj, "assets", "--", folder)
	_item(tree, assets, "icon.svg", "1 KB", file)
	_item(tree, root, "Documents", "--", folder).collapsed = true
	sel.select(0)
	return _card("Tree", tree)


static func _item(tree: Tree, parent: TreeItem, text: String, size: String, icon: Texture2D) -> TreeItem:
	var it := tree.create_item(parent)
	it.set_text(0, text)
	it.set_icon(0, icon)
	it.set_text(1, size)
	return it


static func _list(theme: Theme) -> Control:
	var list := ItemList.new()
	# As tall as its rows, which differ from theme to theme.
	list.auto_height = true
	var names := [["Inbox", "paperplane"], ["Starred", "star"], ["Scheduled", "clock"], ["Photos", "image"], ["Music", "music"], ["Trash", "trash"]]
	for n in names:
		list.add_item(n[0], UI.icon(theme, n[1], "IconsSecondary"))
	list.select(1)
	list.set_item_disabled(5, true)
	return _card("Item List", list)


static func _misc() -> Control:
	var fold := FoldableContainer.new()
	fold.title = "Foldable container"
	fold.add_child(UI.label("Hidden details live here.", "SecondaryLabel"))
	var rich := RichTextLabel.new()
	rich.bbcode_enabled = true
	rich.fit_content = true
	rich.text = "Rich text with [b]bold[/b], [i]italic[/i], [code]code[/code] and a [url]link[/url]."
	var tip := UI.button("Hover for a tooltip")
	tip.tooltip_text = "Tooltips are themed too"
	var sb := HScrollBar.new()
	sb.max_value = 100
	sb.page = 35
	sb.value = 20
	return _card("More", UI.vbox([rich, HSeparator.new(), fold, UI.hbox([tip, UI.spacer()]), sb], 9))


static func _code() -> Control:
	var code := CodeEdit.new()
	code.custom_minimum_size = Vector2(0, 170)
	code.gutters_draw_line_numbers = true
	code.gutters_draw_fold_gutter = true
	code.highlight_current_line = true
	code.scroll_fit_content_height = false
	code.text = "func _ready() -> void:\n\tvar theme := load(\"res://addons/desktop_ui/themes/macos27_light.tres\")\n\tget_window().theme = theme\n\tfor child in get_children():\n\t\tprint(child.name)\n"
	code.set_caret_line(2)
	return _card("Code Editor", code)


static func _graph() -> Control:
	var graph := GraphEdit.new()
	graph.custom_minimum_size = Vector2(0, 170)
	graph.minimap_enabled = false
	graph.show_menu = false
	graph.zoom = 0.85
	var titles := ["Texture", "Output"]
	for i in 2:
		var node := GraphNode.new()
		node.name = "n%d" % i
		node.title = titles[i]
		node.position_offset = Vector2(24 + i * 190, 26 + i * 22)
		node.add_child(UI.label("Color" if i == 0 else "Albedo"))
		node.add_child(UI.label("Alpha" if i == 0 else "Opacity"))
		node.set_slot(0, i == 1, 0, Color("ffcc00"), i == 0, 0, Color("ffcc00"))
		node.set_slot(1, i == 1, 0, Color("8e8e93"), i == 0, 0, Color("8e8e93"))
		node.selected = i == 1
		graph.add_child(node)
	graph.connect_node("n0", 0, "n1", 0)
	return _card("Graph", graph)


static func _split() -> Control:
	var left := UI.panel("", UI.margin(UI.label("Drag the divider", "SecondaryLabel"), 10, 8, 10, 8))
	var lines := UI.vbox([], 4)
	for i in 12:
		lines.add_child(UI.label("Scrollable line %d" % (i + 1)))
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_ALWAYS
	scroll.add_child(UI.expand(lines))
	var right := UI.panel("", UI.margin(scroll, 10, 8, 4, 8))
	var split := HSplitContainer.new()
	split.custom_minimum_size = Vector2(0, 170)
	split.add_child(UI.expand(left))
	split.add_child(UI.expand(right))
	return _card("Split & Scroll", split)
