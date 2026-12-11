extends RefCounted
## A System Settings style preferences window: source list + grouped rows.

const UI := preload("res://showcase/ui.gd")

const SIDEBAR := [
	["Wi-Fi", "wifi", "0a84ff"], ["Bluetooth", "paperplane", "0a84ff"], ["Network", "globe", "0a84ff"], ["Battery", "battery", "34c759"],
	[],
	["General", "gear", "8e8e93"], ["Accessibility", "person", "0a84ff"], ["Appearance", "moon", "1c1c1e"],
	["Desktop", "desktop", "1c1c1e"], ["Displays", "sun", "0a84ff"], ["Sound", "speaker", "ff375f"],
	["Notifications", "bell", "ff3b30"], ["Privacy & Security", "lock", "0a84ff"],
]

const ACCENTS := ["0088ff", "a550a7", "f74f9e", "ff383c", "f7821b", "ffc600", "62ba46", "8c8c8c"]


static func build(ctx: Dictionary) -> Control:
	var theme: Theme = ctx.theme
	var split := UI.hbox([_sidebar(ctx), UI.expand(UI.panel("DetailPanel", _content(ctx)))], 0)
	return split


static func _sidebar(ctx: Dictionary) -> Control:
	var theme: Theme = ctx.theme
	var entries := []
	for e in SIDEBAR:
		if e.is_empty():
			entries.append("")
		else:
			entries.append([e[0], UI.tile(e[1], Color(e[2]))])
	var tree := UI.sidebar_tree(theme, entries, "Appearance")
	var account := UI.hbox([
		UI.icon_rect(UI.tile("person", Color("8e8e93"), 32)),
		UI.vbox([UI.label("Johnny Appleseed"), UI.label(UI.os(ctx, "Apple Account", "Microsoft account"), "CaptionLabel")], 0),
	], 8)
	var v := UI.vbox([UI.search_box(theme), UI.margin(account, 4, 4, 0, 4), tree], 8)
	var p := UI.glass(theme, "SidebarPanel", UI.margin(v, 0, ctx.inset, 0, 0), 4.5)
	p.custom_minimum_size = Vector2(228, 0)
	return p


static func _content(ctx: Dictionary) -> Control:
	var theme: Theme = ctx.theme
	var nav := UI.nav_buttons(theme)
	var toolbar := UI.hbox([nav, UI.label("Appearance", "SectionLabel")], 12)

	var mode := UI.segmented(["Light", "Dark", "Auto"], 0)
	var glass := HSlider.new()
	glass.value = 80
	glass.custom_minimum_size = Vector2(220, 0)
	var glass_row := UI.hbox([UI.icon_rect(UI.icon(theme, "copy", "IconsSecondary")), glass, UI.icon_rect(UI.icon(theme, "image", "IconsSecondary"))], 8)

	var dots := UI.hbox([], 8)
	for i in ACCENTS.size():
		var d := UI.icon_rect(UI.dot(Color(ACCENTS[i]), 18, i == 0))
		dots.add_child(d)

	var tint := CheckButton.new()
	tint.button_pressed = true
	var jump := CheckButton.new()

	var grp := ButtonGroup.new()
	var radios := UI.vbox([], 2)
	for i in 3:
		var r := CheckBox.new()
		r.text = ["Automatically based on mouse or trackpad", "When scrolling", "Always"][i]
		r.button_group = grp
		r.button_pressed = i == 0
		radios.add_child(r)

	var body := UI.vbox([
		UI.group([
			UI.row("Appearance", mode),
			UI.row(UI.os(ctx, "Liquid Glass", "Transparency effects"), glass_row, "Controls how much of the background shows through."),
		]),
		UI.label("Theme", "SectionLabel"),
		UI.group([
			UI.row("Color", dots),
			UI.row("Highlight color", UI.option(["Automatic", "Blue", "Purple", "Graphite"])),
			UI.row("Icon & widget style", UI.option(["Default", "Dark", "Clear", "Tinted"])),
		]),
		UI.label("Windows", "SectionLabel"),
		UI.group([
			UI.row("Sidebar icon size", UI.option(["Small", "Medium", "Large"], 1)),
			UI.row("Tint window background with wallpaper color", tint),
			UI.row("Jump to the spot that's clicked", jump),
		]),
		UI.group([UI.row("Show scroll bars", radios)]),
	], 12)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.add_child(UI.expand(UI.margin(body, 20, 4, 20, 20)))
	return UI.vbox([UI.margin(toolbar, 14, 11, 14, 8), scroll], 0)
