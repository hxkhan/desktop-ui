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
	var theme: Theme = ctx.theme
	return UI.hbox([_sidebar(ctx), UI.expand(UI.panel("DetailPanel", _main(ctx)))], 0)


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
