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
	if ctx.win:
		return _win(ctx)
	return UI.hbox([_sidebar(ctx), UI.expand(UI.panel("DetailPanel", _content(ctx)))], 0)


# --- Windows 11 Settings: nav list on the window, one card per setting -------

const WIN_NAV := [
	["Home", "home", "d9822b"], ["System", "display", "0a84ff"], ["Bluetooth & devices", "paperplane", "0a84ff"],
	["Network & internet", "wifi", "1aa0e8"], ["Personalization", "pencil", "c8763a"], ["Apps", "grid", "5b6b8c"],
	["Accounts", "person", "2aa876"], ["Time & language", "clock", "1aa0e8"], ["Gaming", "star", "8a8a8a"],
	["Accessibility", "eye", "0a84ff"], ["Privacy & security", "lock", "7a7a7a"], ["Windows Update", "reload", "0a84ff"],
]

const WIN_SWATCHES := [
	"ffb900", "ff8c00", "f7630c", "ca5010", "da3b01", "ef6950", "d13438", "ff4343",
	"e74856", "e81123", "ea005e", "c30052", "e3008c", "bf0077", "c239b3", "9a0089",
	"0078d4", "0063b1", "8e8cd8", "6b69d6", "8764b8", "744da9", "b146c2", "881798",
]


static func _win(ctx: Dictionary) -> Control:
	var theme: Theme = ctx.theme
	var entries := []
	for e in WIN_NAV:
		entries.append([e[0], e[1], Color(e[2])])
	var tree := UI.sidebar_tree(theme, entries, "Personalization")
	var account := UI.hbox([
		UI.icon_rect(UI.tile("person", Color("8e8e93"), 44)),
		UI.center_v(UI.vbox([UI.label("Johnny Appleseed", "SectionLabel"), UI.label("johnny@example.com", "CaptionLabel")], 0)),
	], 12)
	var side := UI.vbox([UI.margin(account, 6, 4, 0, 10), UI.search_box(theme, "Find a setting"), tree], 8)
	var nav := UI.margin(side, 12, 8, 4, 8)
	nav.custom_minimum_size = Vector2(288, 0)

	var parent := UI.label("Personalization", "TitleLabel")
	parent.add_theme_color_override("font_color", theme.get_color("font_color", "SecondaryLabel"))
	var title := UI.hbox([parent, UI.icon_rect(UI.icon(theme, "chevron_right", "IconsSecondary")), UI.label("Colors", "TitleLabel")], 12)

	var grid := GridContainer.new()
	grid.columns = 8
	grid.add_theme_constant_override("h_separation", 4)
	grid.add_theme_constant_override("v_separation", 4)
	for i in WIN_SWATCHES.size():
		grid.add_child(UI.icon_rect(UI.swatch(Color(WIN_SWATCHES[i]), 34, i == 16)))
	var accent := UI.group([
		_card_row(theme, "eyedropper", "Accent color", "", UI.option(["Manual", "Automatic"])),
		UI.margin(UI.vbox([UI.label("Windows colors"), grid], 10), 34, 10, 0, 10),
	])

	var body := UI.vbox([
		_card(theme, "sun", "Choose your mode", "Change the colors that appear in Windows and your apps", UI.option(["Light", "Dark", "Custom"])),
		_card(theme, "copy", "Transparency effects", "Windows and surfaces appear translucent", _toggle(true)),
		accent,
		_card(theme, "desktop", "Show accent color on Start and taskbar", "", _toggle(false)),
		_card(theme, "sidebar", "Show accent color on title bars and window borders", "", _toggle(true)),
		UI.margin(UI.label("Related settings", "SectionLabel"), 0, 14, 0, 4),
		_card(theme, "eye", "Contrast themes", "Color themes for low vision, light sensitivity", UI.icon_rect(UI.icon(theme, "chevron_right", "IconsSecondary"))),
	], 4)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.add_child(UI.expand(UI.margin(body, 0, 0, 24, 20)))
	var content := UI.vbox([UI.margin(title, 2, 4, 24, 14), scroll], 0)
	return UI.hbox([nav, UI.expand(UI.margin(content, 16, 4, 0, 0))], 0)


static func _toggle(on: bool) -> CheckButton:
	var t := CheckButton.new()
	t.button_pressed = on
	t.text = "On" if on else "Off"
	t.toggled.connect(func(v: bool) -> void: t.text = "On" if v else "Off")
	return t


static func _card_row(theme: Theme, glyph: String, title: String, subtitle: String, control: Control) -> Control:
	var text: Control = UI.label(title)
	if subtitle != "":
		text = UI.vbox([UI.label(title), UI.label(subtitle, "CaptionLabel")], 0)
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	control.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var h := UI.hbox([UI.icon_rect(UI.icon(theme, glyph)), text, control], 16)
	h.custom_minimum_size = Vector2(0, 48)
	return UI.margin(h, 2, 4, 0, 4)


## One setting in its own card.
static func _card(theme: Theme, glyph: String, title: String, subtitle: String, control: Control) -> Control:
	return UI.group([_card_row(theme, glyph, title, subtitle, control)])


static func _sidebar(ctx: Dictionary) -> Control:
	var theme: Theme = ctx.theme
	var dark := theme.get_color("font_color", "Label").get_luminance() > 0.5
	var entries := []
	for e in SIDEBAR:
		if e.is_empty():
			entries.append("")
		else:
			# The near-black tiles would vanish into a dark sidebar.
			var tile := Color(e[2])
			if dark and tile.get_luminance() < 0.05:
				tile = Color("5a5a5f")
			entries.append([e[0], UI.tile(e[1], tile)])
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
