extends RefCounted
## A Finder style file browser: source list, toolbar, column list, path bar.

const UI := preload("res://showcase/ui.gd")

const FILES := [
	["Design", "folder", "Today at 09:41", "--", "Folder", [
		["Mockups.fig", "file", "Yesterday at 17:20", "8.4 MB", "Figma Document"],
		["Palette.ase", "file", "12 Dec 2026 at 11:02", "4 KB", "Swatch Exchange"],
	]],
	["Invoices", "folder", "18 Dec 2026 at 14:03", "--", "Folder", []],
	["Budget 2027.numbers", "file", "Today at 08:15", "312 KB", "Numbers Spreadsheet", []],
	["Holiday.jpg", "image", "21 Dec 2026 at 19:44", "4.1 MB", "JPEG image", []],
	["Meeting notes.md", "file", "Yesterday at 10:30", "6 KB", "Markdown Document", []],
	["Podcast intro.m4a", "music", "3 Dec 2026 at 22:10", "9.7 MB", "Apple MPEG-4 audio", []],
	["Roadmap.key", "file", "15 Dec 2026 at 16:55", "24.6 MB", "Keynote Presentation", []],
	["theme.tres", "file", "Today at 17:22", "11 KB", "Godot Resource", []],
]


static func build(ctx: Dictionary) -> Control:
	if ctx.win:
		return _win(ctx)
	return UI.hbox([_sidebar(ctx), UI.expand(UI.panel("DetailPanel", _main(ctx)))], 0)


# --- Windows 11 File Explorer: address row, command bar, nav pane, details ---

const WIN_FILES := [
	["Design", "folder", "24/12/2026 09:41", "File folder", ""],
	["Invoices", "folder", "18/12/2026 14:03", "File folder", ""],
	["Budget 2027.xlsx", "file", "24/12/2026 08:15", "Microsoft Excel Worksheet", "312 KB"],
	["Holiday.jpg", "image", "21/12/2026 19:44", "JPG File", "4,198 KB"],
	["Meeting notes.md", "file", "23/12/2026 10:30", "Markdown Source File", "6 KB"],
	["Podcast intro.m4a", "music", "03/12/2026 22:10", "M4A File", "9,932 KB"],
	["Roadmap.pptx", "file", "15/12/2026 16:55", "Microsoft PowerPoint Presentation", "25,190 KB"],
	["theme.tres", "file", "24/12/2026 17:22", "TRES File", "11 KB"],
]


static func _flat(theme: Theme, glyph: String, text: String = "", dim: bool = false) -> Button:
	return UI.button(text, "FlatButton", UI.icon(theme, glyph, "IconsSecondary" if dim else "Icons"))


static func _vsep() -> VSeparator:
	var s := VSeparator.new()
	s.custom_minimum_size = Vector2(9, 18)
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return s


static func _win(ctx: Dictionary) -> Control:
	var theme: Theme = ctx.theme
	var crumbs := UI.hbox([
		UI.icon_rect(UI.icon(theme, "display", "IconsSecondary")),
		UI.icon_rect(UI.icon(theme, "chevron_right", "IconsSecondary")),
		UI.label("Documents"),
		UI.icon_rect(UI.icon(theme, "chevron_right", "IconsSecondary")),
		UI.label("Projects"),
		UI.spacer(),
	], 8)
	var search := UI.search_box(theme, "Search Projects")
	search.custom_minimum_size = Vector2(240, 0)
	var address := UI.hbox([
		_flat(theme, "arrow_left"), _flat(theme, "arrow_right", "", true), _flat(theme, "arrow_up"), _flat(theme, "reload"),
		UI.expand(UI.panel("SearchBox", crumbs)), search,
	], 6)

	var new := UI.button("New", "FlatButton", UI.icon(theme, "plus", "IconsAccent"))
	var commands := UI.hbox([
		new, _vsep(),
		_flat(theme, "copy"), _flat(theme, "file"), _flat(theme, "pencil"), _flat(theme, "share"), _flat(theme, "trash"),
		_vsep(),
		_flat(theme, "sort", "Sort"), _flat(theme, "list", "View"), _vsep(), _flat(theme, "ellipsis"),
		UI.spacer(),
		_flat(theme, "sidebar", "Details"),
	], 4)

	var nav := UI.sidebar_tree(theme, [
		["Home", "home", Color("d9822b")], ["Gallery", "image", Color("1aa0e8")], ["OneDrive", "cloud", Color("0a84ff")],
		"",
		["Desktop", "desktop", Color("1aa0e8")], ["Downloads", "download", Color("2aa876")],
		["Documents", "file", Color("7a8aa8")], ["Pictures", "image", Color("1aa0e8")], ["Music", "music", Color("e0524d")],
		"",
		["This PC", "display", Color("1aa0e8")], ["Local Disk (C:)", "display", Color("8a8a8a")], ["Network", "globe", Color("1aa0e8")],
	], "Documents")
	nav.custom_minimum_size = Vector2(196, 0)

	var tree := Tree.new()
	tree.theme_type_variation = "PlainTree"
	tree.select_mode = Tree.SELECT_ROW
	tree.columns = 4
	tree.hide_root = true
	tree.column_titles_visible = true
	tree.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var titles := ["Name", "Date modified", "Type", "Size"]
	var widths := [0, 160, 250, 100]
	for i in 4:
		tree.set_column_title(i, titles[i])
		tree.set_column_title_alignment(i, HORIZONTAL_ALIGNMENT_LEFT)
		if i > 0:
			tree.set_column_expand(i, false)
			tree.set_column_custom_minimum_width(i, widths[i])
	var root := tree.create_item()
	var dim := theme.get_color("font_color", "SecondaryLabel")
	for f in WIN_FILES:
		var it := tree.create_item(root)
		it.set_text(0, f[0])
		it.set_icon(0, UI.glyph("folder", Color("e8a33d"), 16, true) if f[1] == "folder" else UI.icon(theme, f[1], "IconsSecondary"))
		for i in 3:
			it.set_text(i + 1, f[i + 2])
			it.set_custom_color(i + 1, dim)
		it.set_text_alignment(3, HORIZONTAL_ALIGNMENT_RIGHT)
		if f[0] == "Budget 2027.xlsx":
			it.select(0)

	var status := UI.hbox([
		UI.label("8 items", "CaptionLabel"), _vsep(), UI.label("1 item selected  312 KB", "CaptionLabel"),
		UI.spacer(),
		UI.icon_rect(UI.icon(theme, "list")), UI.icon_rect(UI.icon(theme, "grid", "IconsSecondary")),
	], 8)
	var body := UI.hbox([UI.margin(nav, 6, 6, 4, 6), VSeparator.new(), UI.expand(UI.margin(tree, 8, 4, 8, 0))], 0)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var layer := UI.panel("LayerPanel", UI.vbox([
		UI.margin(commands, 10, 5, 10, 5),
		HSeparator.new(),
		body,
		HSeparator.new(),
		UI.margin(status, 14, 4, 14, 6),
	], 0))
	# Tab strip for the title bar: the active tab joins the address row below.
	var close := UI.icon_rect(UI.icon(theme, "close", "IconsSecondary"))
	var tab := PanelContainer.new()
	tab.add_theme_stylebox_override("panel", UI.chrome_box(theme, 8))
	tab.add_child(UI.margin(UI.hbox([
		UI.icon_rect(UI.glyph("folder", Color("e8a33d"), 16, true)), UI.center_v(UI.label("Projects", "CaptionLabel")),
		UI.spacer(Vector2(70, 0)), close,
	], 8), 12, 6, 10, 6))
	tab.size_flags_vertical = Control.SIZE_SHRINK_END
	ctx["title"] = UI.hbox([UI.spacer(Vector2(8, 0)), tab, UI.center_v(_flat(theme, "plus"))], 4)

	var bar := PanelContainer.new()
	bar.add_theme_stylebox_override("panel", UI.chrome_box(theme))
	bar.add_child(UI.margin(address, 10, 7, 10, 7))
	return UI.vbox([UI.margin(bar, 1, 0, 1, 0), HSeparator.new(), UI.expand(UI.margin(layer, 1, 0, 1, 1), true, true)], 0)


static func _sidebar(ctx: Dictionary) -> Control:
	var theme: Theme = ctx.theme
	var sections := [
		[UI.os(ctx, "Favorites", "Quick access"), [["Recents", "clock"], ["Applications", "grid"], ["Desktop", "desktop"], ["Documents", "file"], ["Downloads", "download"]]],
		[UI.os(ctx, "Locations", "This PC"), [[UI.os(ctx, "iCloud Drive", "OneDrive"), "cloud"], [UI.os(ctx, "Macintosh HD", "Local Disk (C:)"), "display"], ["Network", "globe"]]],
		["Tags", [["Red", "ff3b30"], ["Orange", "ff9500"], ["Green", "34c759"], ["Blue", "0a84ff"]]],
	]
	var entries := []
	for s in sections:
		entries.append(s[0])
		for e in s[1]:
			entries.append([e[0], UI.dot(Color(e[1]), 12)] if s[0] == "Tags" else e)
	var tree := UI.sidebar_tree(theme, entries, "Documents")
	var p := UI.glass(theme, "SidebarPanel", UI.margin(tree, 0, ctx.inset, 0, 0), 4.5)
	p.custom_minimum_size = Vector2(200, 0)
	return p


static func _main(ctx: Dictionary) -> Control:
	var theme: Theme = ctx.theme
	var nav := UI.nav_buttons(theme)
	var view := UI.panel("GlassPanel", UI.hbox([
		UI.button("", "FlatButton", UI.icon(theme, "grid", "IconsSecondary")),
		UI.button("", "FlatButton", UI.icon(theme, "list")),
		UI.button("", "FlatButton", UI.icon(theme, "sidebar", "IconsSecondary")),
	], 0))
	var actions := UI.panel("GlassPanel", UI.hbox([
		UI.button("", "FlatButton", UI.icon(theme, "share")),
		UI.button("", "FlatButton", UI.icon(theme, "tag")),
		UI.button("", "FlatButton", UI.icon(theme, "ellipsis")),
	], 0))
	var search := UI.search_box(theme)
	search.custom_minimum_size = Vector2(190, 0)
	var toolbar := UI.hbox([nav, UI.label("Documents", "SectionLabel"), UI.spacer(), view, actions, search], 10)

	var tree := Tree.new()
	tree.theme_type_variation = "PlainTree"
	tree.select_mode = Tree.SELECT_ROW
	tree.columns = 4
	tree.hide_root = true
	tree.column_titles_visible = true
	tree.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var titles := ["Name", "Date Modified", "Size", "Kind"]
	var widths := [0, 190, 90, 190]
	for i in 4:
		tree.set_column_title(i, titles[i])
		tree.set_column_title_alignment(i, HORIZONTAL_ALIGNMENT_LEFT)
		if i > 0:
			tree.set_column_expand(i, false)
			tree.set_column_custom_minimum_width(i, widths[i])
	var root := tree.create_item()
	for f in FILES:
		var it := _add(tree, root, f, theme)
		for child in f[5]:
			_add(tree, it, child, theme)
		if f[0] == "Budget 2027.numbers":
			it.select(0)

	var status := UI.hbox([
		UI.label(UI.os(ctx, "Macintosh HD", "This PC  ›  Local Disk (C:)") + "  ›  Users  ›  johnny  ›  Documents", "CaptionLabel"),
		UI.spacer(),
		UI.label("10 items, 412.6 GB available", "CaptionLabel"),
	])
	return UI.vbox([
		UI.margin(toolbar, 14, 11, 14, 8),
		UI.expand(UI.margin(tree, 10, 0, 10, 0), true, true),
		HSeparator.new(),
		UI.margin(status, 16, 6, 16, 8),
	], 0)


static func _add(tree: Tree, parent: TreeItem, f: Array, theme: Theme) -> TreeItem:
	var it := tree.create_item(parent)
	it.set_text(0, f[0])
	it.set_icon(0, UI.icon(theme, f[1], "IconsAccent" if f[1] == "folder" else "IconsSecondary"))
	var dim := theme.get_color("font_color", "SecondaryLabel")
	for i in 3:
		it.set_text(i + 1, f[i + 2])
		it.set_custom_color(i + 1, dim)
	return it
