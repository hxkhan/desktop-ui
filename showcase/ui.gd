extends RefCounted
## Tiny construction helpers shared by the demo screens.

const Glyphs := preload("res://tools/theme_gen/builder.gd")
const GlassBackdrop := preload("res://addons/desktop_ui/glass/glass_backdrop.gd")

static var _tiles := {}


static func label(text: String, variation: String = "") -> Label:
	var l := Label.new()
	l.text = text
	if variation != "":
		l.theme_type_variation = variation
	return l


static func button(text: String, variation: String = "", icon: Texture2D = null) -> Button:
	var b := Button.new()
	b.text = text
	b.icon = icon
	if variation != "":
		b.theme_type_variation = variation
	return b


static func hbox(children: Array, sep: int = -1) -> HBoxContainer:
	var c := HBoxContainer.new()
	return _fill(c, children, sep)


static func vbox(children: Array, sep: int = -1) -> VBoxContainer:
	var c := VBoxContainer.new()
	return _fill(c, children, sep)


static func _fill(c: BoxContainer, children: Array, sep: int) -> BoxContainer:
	if sep >= 0:
		c.add_theme_constant_override("separation", sep)
	for ch in children:
		if ch != null:
			c.add_child(ch)
	return c


static func margin(child: Control, l: int, t: int, r: int, b: int) -> MarginContainer:
	var m := MarginContainer.new()
	m.add_theme_constant_override("margin_left", l)
	m.add_theme_constant_override("margin_top", t)
	m.add_theme_constant_override("margin_right", r)
	m.add_theme_constant_override("margin_bottom", b)
	m.add_child(child)
	return m


static func panel(variation: String, child: Control = null) -> PanelContainer:
	var p := PanelContainer.new()
	p.theme_type_variation = variation
	if child:
		p.add_child(child)
	return p


static func spacer(min_size: Vector2 = Vector2.ZERO) -> Control:
	var s := Control.new()
	s.custom_minimum_size = min_size
	s.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if min_size == Vector2.ZERO:
		s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return s


static func expand(c: Control, horizontal: bool = true, vertical: bool = false) -> Control:
	if horizontal:
		c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if vertical:
		c.size_flags_vertical = Control.SIZE_EXPAND_FILL
	return c


static func center_v(c: Control) -> Control:
	c.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return c


static func icon(theme: Theme, name: String, type: String = "Icons") -> Texture2D:
	return theme.get_icon(name, type)


static func icon_rect(tex: Texture2D) -> TextureRect:
	var t := TextureRect.new()
	t.texture = tex
	t.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	t.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return t


## Rounded colour tile with a white glyph, like a System Settings icon.
static func tile(glyph: String, color: Color, size: int = 20) -> Texture2D:
	var key := "%s|%s|%d" % [glyph, color.to_html(), size]
	if not _tiles.has(key):
		var src := '<svg xmlns="http://www.w3.org/2000/svg" width="%d" height="%d" viewBox="0 0 20 20"><rect width="20" height="20" rx="5.5" fill="#%s"/><g transform="translate(3.6 3.6) scale(0.8)" fill="none" stroke="#fff" stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round">%s</g></svg>' % [size, size, color.to_html(false), Glyphs.GLYPHS[glyph]]
		_tiles[key] = DPITexture.create_from_string(src)
	return _tiles[key]


## A line glyph in any colour, for the colourful icons of a Windows nav list.
static func glyph(name: String, color: Color, size: int = 16, filled: bool = false) -> Texture2D:
	var key := "glyph|%s|%s|%d|%s" % [name, color.to_html(), size, filled]
	if not _tiles.has(key):
		var paint := ("#" + color.lightened(0.25).to_html(false)) if filled else "none"
		var src := '<svg xmlns="http://www.w3.org/2000/svg" width="%d" height="%d" viewBox="0 0 16 16"><g fill="%s" stroke="#%s" stroke-width="1.5" stroke-linecap="round" stroke-linejoin="round">%s</g></svg>' % [size, size, paint, color.to_html(false), Glyphs.GLYPHS[name]]
		_tiles[key] = DPITexture.create_from_string(src)
	return _tiles[key]


## Rounded colour square, like a Windows accent colour swatch.
static func swatch(color: Color, size: int = 28, selected: bool = false) -> Texture2D:
	var key := "swatch|%s|%d|%s" % [color.to_html(), size, selected]
	if not _tiles.has(key):
		var inner := '<rect x="1" y="1" width="26" height="26" rx="4" fill="#%s"/>' % color.to_html(false)
		if selected:
			inner += '<path d="M8.5 14.5l3.8 3.8 7.4-8" fill="none" stroke="#fff" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"/>'
		var src := '<svg xmlns="http://www.w3.org/2000/svg" width="%d" height="%d" viewBox="0 0 28 28">%s</svg>' % [size, size, inner]
		_tiles[key] = DPITexture.create_from_string(src)
	return _tiles[key]


static func dot(color: Color, size: int = 12, ring: bool = false) -> Texture2D:
	var key := "dot|%s|%d|%s" % [color.to_html(), size, ring]
	if not _tiles.has(key):
		var inner := '<circle cx="6" cy="6" r="5" fill="#%s"/>' % color.to_html(false)
		if ring:
			inner = '<circle cx="6" cy="6" r="5.4" fill="none" stroke="#%s" stroke-width="1.1"/><circle cx="6" cy="6" r="3.7" fill="#%s"/>' % [color.to_html(false), color.to_html(false)]
		var src := '<svg xmlns="http://www.w3.org/2000/svg" width="%d" height="%d" viewBox="0 0 12 12">%s</svg>' % [size, size, inner]
		_tiles[key] = DPITexture.create_from_string(src)
	return _tiles[key]


## One "label ......... control" row of a settings group.
static func row(title: String, control: Control, subtitle: String = "") -> Control:
	var text: Control = label(title)
	if subtitle != "":
		text = vbox([label(title), label(subtitle, "CaptionLabel")], 1)
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if control:
		control.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var h := hbox([text, control], 12)
	return margin(h, 0, 6, 0, 6)


## A grouped box of rows divided by hairlines.
static func group(rows: Array) -> PanelContainer:
	var v := vbox([], 0)
	for i in rows.size():
		if i > 0:
			v.add_child(HSeparator.new())
		v.add_child(rows[i])
	return panel("GroupBox", v)


## Flat fill for demo chrome that no theme variation covers, such as a
## window tab. Lighter than the window on light themes, a faint lift on dark.
static func chrome_box(theme: Theme, top_radius: int = 0) -> StyleBoxFlat:
	var dark := theme.get_color("font_color", "Label").get_luminance() > 0.5
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(1, 1, 1, 0.055) if dark else Color(1, 1, 1, 0.65)
	sb.corner_radius_top_left = top_radius
	sb.corner_radius_top_right = top_radius
	sb.corner_detail = 8
	return sb


## Picks the wording for the platform the current theme imitates.
static func os(ctx: Dictionary, mac: String, win: String) -> String:
	return win if ctx.win else mac


## Panel that gets a blurred backdrop when its style is translucent.
static func glass(theme: Theme, variation: String, child: Control = null, blur: float = 3.5, saturation: float = 1.3) -> PanelContainer:
	var p := panel(variation, child)
	var style := theme.get_stylebox("panel", variation)
	var alpha := 1.0
	if style is StyleBoxFlat:
		alpha = (style as StyleBoxFlat).bg_color.a
	elif style and style.has_meta("bg_alpha"):
		alpha = style.get_meta("bg_alpha")
	if alpha > 0.05 and alpha < 0.99:
		GlassBackdrop.attach(p, blur, saturation)
	return p


## Back / forward pair in one glass capsule.
static func nav_buttons(theme: Theme) -> PanelContainer:
	var sep := VSeparator.new()
	sep.custom_minimum_size = Vector2(1, 14)
	sep.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return panel("GlassPanel", hbox([
		button("", "FlatButton", icon(theme, "chevron_left")),
		sep,
		button("", "FlatButton", icon(theme, "chevron_right", "IconsSecondary")),
	], 0))


static func search_box(theme: Theme, placeholder: String = "Search") -> PanelContainer:
	var le := LineEdit.new()
	le.theme_type_variation = "BareLineEdit"
	le.placeholder_text = placeholder
	le.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return panel("SearchBox", hbox([icon_rect(icon(theme, "search", "IconsSecondary")), le], 5))


## A TabBar dressed as a segmented control.
static func segmented(items: Array, selected: int = 0) -> PanelContainer:
	var tb := TabBar.new()
	for i in items:
		tb.add_tab(i)
	tb.current_tab = selected
	tb.clip_tabs = false
	tb.scrolling_enabled = false
	tb.focus_mode = Control.FOCUS_NONE
	tb.theme_type_variation = "SegmentedTabs"
	var p := panel("SegmentedBar", tb)
	p.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return p


static func option(items: Array, selected: int = 0) -> OptionButton:
	var o := OptionButton.new()
	for i in items:
		o.add_item(i)
	o.selected = selected
	o.fit_to_longest_item = false
	return o


## Source-list tree whose icons turn white on the selected row.
## Each entry: [text, glyph], [text, glyph, Color] or [text, Texture2D]; a plain
## String adds a header.
static func sidebar_tree(theme: Theme, entries: Array, selected: String) -> Tree:
	var tree := Tree.new()
	tree.theme_type_variation = "SidebarTree"
	tree.hide_root = true
	tree.scroll_horizontal_enabled = false
	tree.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var root := tree.create_item()
	var colors := {}
	for e in entries:
		var it := tree.create_item(root)
		if e is String:
			it.set_selectable(0, false)
			if e == "":
				it.set_custom_minimum_height(4)
			else:
				it.set_text(0, e)
				it.set_custom_color(0, theme.get_color("font_color", "CaptionLabel"))
				it.set_custom_font_size(0, theme.get_font_size("font_size", "CaptionLabel"))
			continue
		it.set_text(0, e[0])
		if e[1] is String:
			it.set_metadata(0, e[1])
			if e.size() > 2:
				colors[e[0]] = e[2]
		else:
			it.set_icon(0, e[1])
		if e[0] == selected:
			it.select(0)
	# Only themes that fill the selected row with the accent need white icons.
	var on_sel := "IconsOnAccent"
	var filled := true
	if theme.get_color("font_selected_color", "Tree").is_equal_approx(theme.get_color("font_color", "Tree")):
		on_sel = "IconsAccent"
		filled = false
	var refresh := func() -> void:
		var it := root.get_first_child()
		while it:
			if it.get_metadata(0) is String:
				var sel := it.is_selected(0)
				if colors.has(it.get_text(0)) and not (sel and filled):
					it.set_icon(0, glyph(it.get_metadata(0), colors[it.get_text(0)]))
				else:
					it.set_icon(0, icon(theme, it.get_metadata(0), on_sel if sel else "IconsAccent"))
			it = it.get_next()
	tree.item_selected.connect(refresh)
	refresh.call()
	return tree
