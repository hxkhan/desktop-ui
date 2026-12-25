extends RefCounted
## Design tokens for each generated theme. Edit values here, then run
## tools/build_themes.gd to regenerate the .tres files in res://addons/desktop_ui/themes.

const FONT_REGULAR := "res://addons/desktop_ui/fonts/Inter-Regular.ttf"
const FONT_MEDIUM := "res://addons/desktop_ui/fonts/Inter-Medium.ttf"


static func all() -> Array:
	return [cupertino(false), cupertino(true), macos27(false), macos27(true), fluent(false), fluent(true),
		adwaita(false), adwaita(true), material(false), material(true)]


## The spec of one theme by id, such as "fluent_dark". `tint` replaces its
## accent colour and `bigger` is added to its text sizes, for an app that
## lets these be chosen; a theme built this way is not saved.
static func by_id(id: String, tint: Variant = null, bigger: int = 0) -> Dictionary:
	var dark := id.ends_with("_dark")
	var spec := {}
	match id.get_slice("_", 0):
		"cupertino": spec = cupertino(dark, tint)
		"macos27": spec = macos27(dark, tint)
		"fluent": spec = fluent(dark, tint)
		"adwaita": spec = adwaita(dark, tint)
		"material": spec = material(dark, tint)
	if not spec.is_empty() and bigger != 0:
		spec.font_size += bigger
		spec.small_size += bigger
		if spec.has("title_size"):
			spec.title_size += bigger * 2
	return spec


## The label colour that reads on a fill of `c`.
static func _on(c: Color) -> Color:
	return Color.BLACK if c.get_luminance() > 0.36 else Color.WHITE


## `c` moved to the hue of `like`, keeping its own strength and brightness.
static func _hue(c: Color, like: Variant) -> Color:
	if like == null:
		return c
	return Color.from_hsv((like as Color).h, c.s, c.v, c.a)


static func _ink(dark: bool, a: float) -> Color:
	return Color(1, 1, 1, a) if dark else Color(0, 0, 0, a)


## The original theme of this project: iOS / iPadOS flavoured controls, white
## bordered buttons and 8px corners, sized like the other desktop themes.
static func cupertino(dark: bool, tint: Variant = null) -> Dictionary:
	var accent := Color("0a84ff") if dark else Color("007aff")
	if tint != null:
		accent = tint
	var text := Color("f2f2f7") if dark else Color("1a1a1a")
	var border := Color("3a3a3c") if dark else Color("d9d9d9")
	var border_hi := Color("48484a") if dark else Color("d0d0d0")
	var surface := Color("2c2c2e") if dark else Color("ffffff")
	return {
		"id": "cupertino_dark" if dark else "cupertino_light",
		"name": "Cupertino Dark" if dark else "Cupertino Light",
		"dark": dark,
		"font_regular": FONT_REGULAR, "font_medium": FONT_MEDIUM,
		"font_size": 14, "small_size": 12, "spacing": 6,
		"text": text,
		"text2": Color(text, 0.6), "text3": Color(text, 0.33), "text_dis": Color(text, 0.3),
		"accent": accent,
		"accent_hi": accent.lightened(0.12), "accent_lo": accent.darkened(0.1),
		"on_accent": Color.WHITE if tint == null else _on(accent),
		"danger": Color("ff453a") if dark else Color("ff3b30"),
		"sel_text": Color(accent, 0.28),
		"style": "apple", "popup_glyph": "updown",
		"focus_mode": "border", "focus_border": Color("3d9aff"), "focus_ring": Color("3d9aff"), "focus_w": 2, "btn_ring": Color(accent, 0.55),
		"pad_h": 14, "pad_v": 6, "pad_h_small": 9,
		"r_ctl": 8, "r_field": 8, "r_group": 8, "r_menu": 10, "r_window": 12, "r_row": 6, "r_glass": 8, "r_search": 8,
		"btn": {
			"bg": surface, "hover": Color("343436") if dark else Color("fafafa"),
			"pressed": Color("3a3a3c") if dark else Color("ebebeb"),
			"dis": Color("3a3a3c") if dark else Color("b7b7b7"),
			"border": border, "border_hover": border_hi, "border_dis": Color("3a3a3c") if dark else Color("b7b7b7"), "border_w": 1,
			"font_hover": accent, "font_pressed": accent.darkened(0.1),
			"font_dis": Color("8e8e93") if dark else Color.WHITE,
			"shadow": Color(0, 0, 0, 0),
		},
		"glass": {
			"bg": surface, "hover": Color("343436") if dark else Color("fafafa"),
			"pressed": Color("3a3a3c") if dark else Color("ebebeb"),
			"border": border, "shadow": Color(0, 0, 0, 0.06), "shadow_size": 3,
			"clear": surface, "clear_border": border,
		},
		"check": {"size": 18, "radius": 3.5, "bg": surface, "border": accent},
		"switch": {"w": 40, "h": 24, "knob_w": 20, "off": _ink(dark, 0.16)},
		"field": {"bg": Color("1c1c1e") if dark else Color.WHITE, "border": Color("3a3a3c") if dark else Color("e0e0e0"), "dis_bg": _ink(dark, 0.04), "pad_h": 10},
		"caret_w": 2,
		"slider": {"thick": 3, "knob_w": 16, "knob_h": 16, "knob": Color.WHITE, "knob_dis": Color("8e8e93") if dark else Color("ececec"), "knob_border": Color(0, 0, 0, 0.25)},
		"track": Color("48484a") if dark else Color("d0d0d0"),
		"row_sel": accent, "row_hover": _ink(dark, 0.05), "row_sel_font": Color.WHITE, "row_pad": 4, "menu_pad": 8,
		"tabs": {"sel": _ink(dark, 0.08), "hover": _ink(dark, 0.04), "sel_border": Color(0, 0, 0, 0), "sel_shadow": Color(0, 0, 0, 0), "font_sel": accent},
		"menu": {
			"bg": Color("2c2c2e") if dark else Color("f7f7f7"), "border": border,
			"hover": _ink(dark, 0.08), "font_hover": accent, "shadow": Color(0, 0, 0, 0.1),
		},
		"tooltip": {"bg": Color("3a3a3c") if dark else Color("f2f2f2"), "border": border, "font": text},
		"group": Color("1c1c1e") if dark else Color("f7f7f7"),
		"group_border": Color("2c2c2e") if dark else Color("e6e6e6"),
		"group_pad_h": 14, "group_pad_v": 8,
		"bg": Color("000000") if dark else Color("ffffff"),
		"window_border": _ink(dark, 0.12), "window_shadow": Color(0, 0, 0, 0.3),
		"sidebar": Color("1c1c1e") if dark else Color("f2f2f7"), "sidebar_border": _ink(dark, 0.08),
		"detail": {"bg": Color("000000") if dark else Color("ffffff"), "corners": [0, 12, 12, 0], "borders": [0, 0, 0, 0], "border": Color(0, 0, 0, 0)},
		"toolbar": Color("1c1c1e") if dark else Color("fafafa"), "toolbar_border": _ink(dark, 0.1),
		"search": {"bg": _ink(dark, 0.07), "border": Color(0, 0, 0, 0), "shadow": Color(0, 0, 0, 0)},
		"sep": _ink(dark, 0.1),
		"title_h": 36,
	}


## macOS 27 "Golden Gate": Liquid Glass era. Capsule controls with tinted fills,
## an edge-to-edge sidebar, glass toolbar buttons and compact 13px type.
static func macos27(dark: bool, tint: Variant = null) -> Dictionary:
	var accent := Color("0091ff") if dark else Color("0088ff")
	if tint != null:
		accent = tint
	var text := Color(1, 1, 1, 0.88) if dark else Color(0, 0, 0, 0.86)
	var clear := Color(0, 0, 0, 0)
	return {
		"id": "macos27_dark" if dark else "macos27_light",
		"name": "macOS 27 Dark" if dark else "macOS 27 Light",
		"dark": dark,
		"font_regular": FONT_REGULAR, "font_medium": FONT_MEDIUM,
		"font_size": 13, "small_size": 11, "spacing": 8,
		"text": text,
		"text2": _ink(dark, 0.55), "text3": _ink(dark, 0.3), "text_dis": _ink(dark, 0.28),
		"accent": accent,
		"accent_hi": accent.lightened(0.1), "accent_lo": accent.darkened(0.12),
		"on_accent": Color.WHITE if tint == null else _on(accent),
		"danger": Color("ff4245") if dark else Color("ff383c"),
		"sel_text": Color(accent, 0.3),
		"style": "apple", "popup_glyph": "updown",
		"focus_mode": "ring", "focus_border": accent, "focus_ring": Color(accent, 0.65 if dark else 0.45), "focus_w": 3,
		"pad_h": 14, "pad_v": 5, "pad_h_small": 8,
		"r_ctl": 100, "r_field": 8, "r_group": 12, "r_menu": 12, "r_window": 16, "r_row": 8, "r_glass": 100, "r_search": 100,
		"btn": {
			"bg": _ink(dark, 0.10 if dark else 0.06), "hover": _ink(dark, 0.14 if dark else 0.09),
			"pressed": _ink(dark, 0.2 if dark else 0.14), "dis": _ink(dark, 0.04),
			"border": clear, "border_hover": clear, "border_dis": clear, "border_w": 0,
			"font_hover": text, "font_pressed": text, "font_dis": _ink(dark, 0.28),
			"shadow": clear,
		},
		"glass": {
			"bg": Color(1, 1, 1, 0.1) if dark else Color(1, 1, 1, 0.85),
			"hover": Color(1, 1, 1, 0.16) if dark else Color(0.955, 0.955, 0.96, 1.0),
			"pressed": Color(1, 1, 1, 0.24) if dark else Color(0.9, 0.9, 0.91, 1.0),
			"border": Color(1, 1, 1, 0.14) if dark else Color(0, 0, 0, 0.05),
			"shadow": Color(0, 0, 0, 0.25) if dark else Color(0, 0, 0, 0.06), "shadow_size": 4,
			"clear": Color(0.2, 0.2, 0.22, 0.45) if dark else Color(1, 1, 1, 0.42),
			"clear_border": Color(1, 1, 1, 0.2) if dark else Color(1, 1, 1, 0.55),
		},
		"check": {"size": 16, "radius": 4.5, "bg": Color(1, 1, 1, 0.08) if dark else Color.WHITE, "border": _ink(dark, 0.24)},
		"switch": {"w": 38, "h": 22, "knob_w": 23, "off": _ink(dark, 0.18 if dark else 0.13)},
		"field": {"bg": Color(1, 1, 1, 0.06) if dark else Color.WHITE, "border": _ink(dark, 0.13), "dis_bg": _ink(dark, 0.03), "pad_h": 8},
		"caret_w": 1,
		"slider": {"thick": 6, "knob_w": 24, "knob_h": 16, "knob": Color.WHITE, "knob_dis": Color("9a9a9e") if dark else Color("f0f0f0"), "knob_border": Color(0, 0, 0, 0.12)},
		"track": _ink(dark, 0.16 if dark else 0.1),
		"row_sel": accent, "row_hover": _ink(dark, 0.05), "row_sel_font": Color.WHITE, "row_pad": 4, "menu_pad": 8,
		"tabs": {
			"sel": Color(1, 1, 1, 0.2) if dark else Color.WHITE, "hover": _ink(dark, 0.05),
			"sel_border": _ink(dark, 0.06), "sel_shadow": Color(0, 0, 0, 0.12), "font_sel": text,
		},
		"menu": {
			"bg": Color(0.2, 0.2, 0.21, 0.98) if dark else Color(0.965, 0.965, 0.97, 0.98),
			"border": _ink(dark, 0.14 if dark else 0.1),
			"hover": accent, "font_hover": Color.WHITE, "shadow": Color(0, 0, 0, 0.11),
		},
		"tooltip": {"bg": Color("2e2e30") if dark else Color("f4f4f5"), "border": _ink(dark, 0.14), "font": text},
		"group": _ink(dark, 0.05 if dark else 0.035),
		"group_border": _ink(dark, 0.05 if dark else 0.03),
		"group_pad_h": 12, "group_pad_v": 4,
		"bg": Color("1e1e20") if dark else Color("ffffff"),
		"window_border": Color(1, 1, 1, 0.16) if dark else Color(0, 0, 0, 0.14),
		"window_shadow": Color(0, 0, 0, 0.4 if dark else 0.24),
		"sidebar": Color(0.15, 0.15, 0.17, 0.8) if dark else Color(0.95, 0.95, 0.97, 0.84),
		"sidebar_border": clear,
		"detail": {"bg": Color("1e1e20") if dark else Color("ffffff"), "corners": [0, 16, 16, 0], "borders": [1, 0, 0, 0], "border": Color("111113") if dark else Color("e2e2e6")},
		"toolbar": clear, "toolbar_border": clear,
		"search": {
			"bg": Color(1, 1, 1, 0.08) if dark else Color(1, 1, 1, 0.6),
			"border": Color(1, 1, 1, 0.1) if dark else Color(0, 0, 0, 0.08),
			"shadow": Color(0, 0, 0, 0.12 if dark else 0.05),
		},
		"sep": _ink(dark, 0.1 if dark else 0.08),
		"title_h": 34,
	}


## Windows 11 (Fluent 2 / WinUI 3): Mica window, 4px corners, bordered
## controls, accent underlines and the system Segoe UI Variable font.
static func fluent(dark: bool, tint: Variant = null) -> Dictionary:
	var accent := Color("60cdff") if dark else Color("005fb8")
	if tint != null:
		# Fluent's dark mode uses a light tone of the accent, with dark labels.
		accent = Color.from_hsv(tint.h, minf(tint.s, 0.62), 1.0) if dark else tint
	var text := Color(1, 1, 1, 1.0) if dark else Color(0, 0, 0, 0.9)
	var clear := Color(0, 0, 0, 0)
	var stroke := Color(1, 1, 1, 0.09) if dark else Color(0, 0, 0, 0.09)
	var control := Color(1, 1, 1, 0.06) if dark else Color(1, 1, 1, 0.7)
	var control_hover := Color(1, 1, 1, 0.085) if dark else Color(0.976, 0.976, 0.976, 0.5)
	var control_pressed := Color(1, 1, 1, 0.035) if dark else Color(0.976, 0.976, 0.976, 0.3)
	var flyout := Color("2c2c2c") if dark else Color("f9f9f9")
	return {
		"id": "fluent_dark" if dark else "fluent_light",
		"name": "Windows 11 Dark" if dark else "Windows 11 Light",
		"dark": dark,
		"font_system": ["Segoe UI Variable Text", "Segoe UI Variable", "Segoe UI", "sans-serif"],
		"font_size": 14, "small_size": 12, "spacing": 8,
		"text": text,
		"text2": _ink(dark, 0.79 if dark else 0.61), "text3": _ink(dark, 0.54 if dark else 0.45), "text_dis": _ink(dark, 0.36),
		"accent": accent,
		"accent_hi": Color(accent, 0.9), "accent_lo": Color(accent, 0.8),
		"on_accent": _on(accent),
		"danger": Color("ff99a4") if dark else Color("c42b1c"),
		"sel_text": Color(accent, 0.35),
		"style": "fluent", "popup_glyph": "chevron_down",
		"focus_mode": "ring", "focus_border": accent, "focus_ring": text, "focus_w": 2,
		"pad_h": 12, "pad_v": 6, "pad_h_small": 9,
		"r_ctl": 4, "r_field": 4, "r_group": 6, "r_menu": 8, "r_window": 8, "r_row": 4, "r_glass": 4, "r_search": 4,
		"btn": {
			"bg": control, "hover": control_hover, "pressed": control_pressed, "dis": control_pressed,
			"border": stroke, "border_hover": stroke, "border_dis": Color(stroke, 0.05), "border_w": 1,
			"font_hover": text, "font_pressed": _ink(dark, 0.79 if dark else 0.61), "font_dis": _ink(dark, 0.36),
			"shadow": clear,
		},
		"glass": {
			"bg": control, "hover": control_hover, "pressed": control_pressed,
			"border": stroke, "shadow": clear, "shadow_size": 0,
			"clear": Color(0.13, 0.13, 0.13, 0.7) if dark else Color(0.95, 0.95, 0.95, 0.72),
			"clear_border": Color(1, 1, 1, 0.1) if dark else Color(0, 0, 0, 0.1),
		},
		"check": {"size": 20, "radius": 3.2, "bg": Color(0, 0, 0, 0.1) if dark else Color(0, 0, 0, 0.02), "border": _ink(dark, 0.62 if dark else 0.6)},
		"switch": {"w": 40, "h": 20, "knob_w": 12, "off": clear},
		"field": {
			"bg": control, "border": stroke, "dis_bg": control_pressed, "pad_h": 10,
			"strong": _ink(dark, 0.54 if dark else 0.45), "focus_bg": Color("1e1e1e") if dark else Color.WHITE,
		},
		"caret_w": 1,
		"slider": {"thick": 4, "knob_w": 20, "knob_h": 20, "knob": Color("454545") if dark else Color.WHITE, "knob_dis": Color("454545") if dark else Color.WHITE, "knob_border": Color(0, 0, 0, 0.2)},
		"track": _ink(dark, 0.54 if dark else 0.45), "progress_track": _ink(dark, 0.14 if dark else 0.1),
		"row_sel": _ink(dark, 0.06 if dark else 0.045), "row_hover": _ink(dark, 0.045 if dark else 0.035), "row_sel_font": text, "row_pad": 6, "menu_pad": 10,
		"tabs": {"sel": clear, "hover": _ink(dark, 0.05 if dark else 0.035), "sel_border": clear, "sel_shadow": clear, "font_sel": text},
		"menu": {
			"bg": flyout, "border": Color(1, 1, 1, 0.1) if dark else Color(0, 0, 0, 0.08),
			"hover": _ink(dark, 0.06 if dark else 0.045), "font_hover": text, "shadow": Color(0, 0, 0, 0.26 if dark else 0.14),
		},
		"tooltip": {"bg": flyout, "border": Color(1, 1, 1, 0.1) if dark else Color(0, 0, 0, 0.08), "font": text},
		"group": Color(1, 1, 1, 0.05) if dark else Color(1, 1, 1, 0.7),
		"group_border": Color(0, 0, 0, 0.1) if dark else Color(0, 0, 0, 0.06),
		"group_pad_h": 14, "group_pad_v": 6,
		"bg": Color("202020") if dark else Color("f3f3f3"),
		# Mica: the frame is slightly translucent over a heavily blurred
		# backdrop, so the window picks up a hint of the wallpaper.
		"frame_bg": Color(0.125, 0.125, 0.125, 0.95) if dark else Color(0.953, 0.953, 0.953, 0.97),
		"layer": Color("191919") if dark else Color("fdfdfd"),
		"content_bg": clear,
		"title_size": 28,
		"window_border": Color(1, 1, 1, 0.14) if dark else Color(0, 0, 0, 0.2),
		"window_shadow": Color(0, 0, 0, 0.4 if dark else 0.26),
		"sidebar": clear, "sidebar_border": clear,
		"detail": {
			"bg": Color(1, 1, 1, 0.035) if dark else Color(1, 1, 1, 0.5), "corners": [8, 0, 8, 0], "borders": [1, 1, 0, 0],
			"border": Color(0, 0, 0, 0.2) if dark else Color(0, 0, 0, 0.06),
		},
		"toolbar": clear, "toolbar_border": clear,
		"search": {"bg": control, "border": stroke, "shadow": clear},
		"sep": _ink(dark, 0.08),
		"title_h": 32,
	}


## GNOME (libadwaita): flat controls filled with a tenth of the text colour,
## 9px corners, bold button labels, white cards on an off-white window, and
## no borders anywhere. Its own font, Adwaita Sans, is Inter.
static func adwaita(dark: bool, tint: Variant = null) -> Dictionary:
	var accent := Color("3584e4")
	if tint != null:
		accent = tint
	var text := Color.WHITE if dark else Color(0, 0, 0.02, 0.8)
	var clear := Color(0, 0, 0, 0)
	var window := Color("222226") if dark else Color("fafafb")
	var view := Color("1d1d20") if dark else Color("ffffff")
	var bar := Color("2e2e32") if dark else Color("ebebed")
	var card := Color(1, 1, 1, 0.08) if dark else Color("ffffff")
	var popover := Color("36363a") if dark else Color("ffffff")
	var fill := _ink(dark, 0.1)
	var edge := Color(0, 0, 0, 0.36) if dark else Color(0, 0, 0.02, 0.1)
	return {
		"id": "adwaita_dark" if dark else "adwaita_light",
		"name": "Adwaita Dark" if dark else "Adwaita Light",
		"dark": dark,
		"font_regular": FONT_REGULAR, "font_medium": FONT_MEDIUM,
		"font_size": 14, "small_size": 12, "spacing": 6,
		"text": text,
		"text2": Color(text, text.a * 0.6), "text3": Color(text, text.a * 0.45), "text_dis": Color(text, text.a * 0.4),
		"accent": accent,
		"accent_hi": accent.lightened(0.1), "accent_lo": accent.darkened(0.12),
		"on_accent": Color.WHITE if tint == null else _on(accent),
		"danger": Color("ff938c") if dark else Color("c30000"),
		"sel_text": Color(accent, 0.3),
		"style": "adwaita", "popup_glyph": "chevron_down",
		"focus_mode": "ring", "focus_border": accent, "focus_ring": Color(accent, 0.5), "focus_w": 2,
		"pad_h": 12, "pad_v": 7, "pad_h_small": 8,
		"r_ctl": 9, "r_field": 9, "r_group": 12, "r_menu": 12, "r_card": 15, "r_window": 15, "r_row": 6, "r_glass": 9, "r_search": 9,
		"btn_font": "bold",
		"btn": {
			"bg": fill, "hover": _ink(dark, 0.15), "pressed": _ink(dark, 0.3), "dis": _ink(dark, 0.05),
			"border": clear, "border_hover": clear, "border_dis": clear, "border_w": 0,
			"font_hover": text, "font_pressed": text, "font_dis": Color(text, text.a * 0.4),
			"shadow": clear,
		},
		"glass": {
			"bg": fill, "hover": _ink(dark, 0.15), "pressed": _ink(dark, 0.3),
			"border": clear, "shadow": clear, "shadow_size": 0,
			"clear": Color(bar, 0.92), "clear_border": edge,
		},
		"check": {"size": 18, "radius": 5, "bg": clear, "border": _ink(dark, 0.3), "border_w": 1.8},
		"switch": {"w": 42, "h": 24, "knob_w": 20, "off": _ink(dark, 0.15)},
		"field": {"bg": fill, "border": clear, "dis_bg": _ink(dark, 0.05), "pad_h": 10},
		"list": {"bg": view if not dark else Color(0, 0, 0, 0.16), "border": edge},
		"caret_w": 1,
		"slider": {"thick": 6, "knob_w": 18, "knob_h": 18, "knob": Color("d2d2d2") if dark else Color.WHITE, "knob_dis": Color("7a7a7e") if dark else Color("f0f0f0"), "knob_border": Color(0, 0, 0, 0.14)},
		"track": _ink(dark, 0.15),
		"row_sel": fill, "row_hover": _ink(dark, 0.07), "row_sel_font": text, "row_pad": 6, "menu_pad": 9,
		"tabs": {"sel": fill, "hover": _ink(dark, 0.07), "sel_border": clear, "sel_shadow": clear, "font_sel": text},
		"menu": {
			"bg": popover, "border": edge,
			"hover": fill, "font_hover": text, "shadow": Color(0, 0, 0, 0.18),
		},
		"tooltip": {"bg": Color(0.05, 0.05, 0.06, 0.9), "border": Color(1, 1, 1, 0.1), "font": Color.WHITE},
		"group": card, "group_border": Color(1, 1, 1, 0.03) if dark else Color(0, 0, 0.02, 0.09),
		"group_pad_h": 12, "group_pad_v": 6,
		"bg": window,
		"layer": view,
		"window_border": Color(1, 1, 1, 0.12) if dark else Color(0, 0, 0, 0.16),
		"window_shadow": Color(0, 0, 0, 0.42 if dark else 0.26),
		"sidebar": bar, "sidebar_border": edge,
		"detail": {"bg": window, "corners": [0, 15, 15, 0], "borders": [0, 0, 0, 0], "border": clear},
		"toolbar": clear, "toolbar_border": clear,
		"search": {"bg": fill, "border": clear, "shadow": clear},
		"sep": Color(1, 1, 1, 0.1) if dark else Color(0, 0, 0.02, 0.12),
		"title_h": 38,
	}


## Material 3 (Android, ChromeOS), in its baseline purple: fully rounded
## buttons, tonal fills, outlined text fields, underlined tabs and surfaces
## tinted with the primary colour. Sized at Material's compact density, for a
## desktop. Its own font is Roboto; Inter stands in for it here.
static func material(dark: bool, tint: Variant = null) -> Dictionary:
	# Every tone of the palette follows the accent's hue.
	var primary := _hue(Color("d0bcff") if dark else Color("6750a4"), tint)
	var on_primary := (Color("381e72") if dark else Color.WHITE) if tint == null else (_hue(Color("381e72"), tint) if dark else Color.WHITE)
	var surface := _hue(Color("141218") if dark else Color("fef7ff"), tint)
	var low := _hue(Color("1d1b20") if dark else Color("f7f2fa"), tint)
	var container := _hue(Color("211f26") if dark else Color("f3edf7"), tint)
	var high := _hue(Color("2b2930") if dark else Color("ece6f0"), tint)
	var highest := _hue(Color("36343b") if dark else Color("e6e0e9"), tint)
	var on_surface := _hue(Color("e6e0e9") if dark else Color("1d1b20"), tint)
	var variant := _hue(Color("cac4d0") if dark else Color("49454f"), tint)
	var outline := _hue(Color("938f99") if dark else Color("79747e"), tint)
	var outline_soft := _hue(Color("49454f") if dark else Color("cac4d0"), tint)
	var tonal := _hue(Color("4a4458") if dark else Color("e8def8"), tint)
	var on_tonal := _hue(Color("e8def8") if dark else Color("1d192b"), tint)
	var clear := Color(0, 0, 0, 0)
	return {
		"id": "material_dark" if dark else "material_light",
		"name": "Material 3 Dark" if dark else "Material 3 Light",
		"dark": dark,
		"font_regular": FONT_REGULAR, "font_medium": FONT_MEDIUM,
		"font_size": 14, "small_size": 12, "spacing": 8,
		"text": on_surface,
		"text2": variant, "text3": outline, "text_dis": Color(on_surface, 0.38),
		"tint_strength": 0.36,
		"segment": {"sel": tonal, "font": on_tonal},
		"accent": primary,
		# A state layer of the label's colour: 8% on hover, 12% when pressed.
		"accent_hi": primary.blend(Color(on_primary, 0.08)), "accent_lo": primary.blend(Color(on_primary, 0.14)),
		"on_accent": on_primary,
		"danger": Color("f2b8b5") if dark else Color("b3261e"),
		"sel_text": Color(primary, 0.3),
		"style": "material", "popup_glyph": "chevron_down",
		"focus_mode": "border", "focus_border": primary, "focus_ring": primary, "focus_w": 2, "btn_ring": Color(primary, 0.7),
		"pad_h": 18, "pad_v": 7, "pad_h_small": 9,
		"r_ctl": 100, "r_field": 4, "r_group": 12, "r_menu": 4, "r_menu_row": 0, "r_card": 28, "r_window": 12, "r_row": 100, "r_glass": 100, "r_search": 100,
		"btn_font": "medium",
		"tab_style": "underline",
		"btn": {
			"bg": tonal, "hover": tonal.blend(Color(on_tonal, 0.08)), "pressed": tonal.blend(Color(on_tonal, 0.14)),
			"dis": Color(on_surface, 0.12),
			"border": clear, "border_hover": clear, "border_dis": clear, "border_w": 0,
			"font": on_tonal, "font_hover": on_tonal, "font_pressed": on_tonal, "font_dis": Color(on_surface, 0.38),
			"shadow": clear,
		},
		"glass": {
			"bg": high, "hover": highest, "pressed": highest.blend(Color(on_surface, 0.1)),
			"border": clear, "shadow": clear, "shadow_size": 0,
			"clear": Color(container, 0.94), "clear_border": clear,
		},
		"check": {"size": 18, "radius": 2, "bg": clear, "border": variant, "border_w": 1.8},
		"switch": {"kind": "material", "w": 44, "h": 26, "knob_w": 0, "off": highest, "outline": outline},
		"field": {"bg": clear, "border": outline, "dis_bg": Color(on_surface, 0.04), "pad_h": 12},
		"list": {"bg": surface, "border": outline_soft},
		"caret_w": 1,
		"slider": {"thick": 4, "knob_w": 18, "knob_h": 18, "knob": primary, "knob_dis": outline, "knob_border": clear},
		"track": highest, "progress_track": tonal,
		"row_sel": tonal, "row_hover": Color(on_surface, 0.08), "row_sel_font": on_surface, "row_pad": 6, "menu_pad": 12,
		"tabs": {"sel": clear, "hover": Color(on_surface, 0.08), "sel_border": clear, "sel_shadow": clear, "font_sel": primary},
		"menu": {
			"bg": container, "card": high, "border": clear,
			"hover": Color(on_surface, 0.08), "font_hover": on_surface, "shadow": Color(0, 0, 0, 0.3 if dark else 0.17),
		},
		"tooltip": {"bg": Color("e6e0e9") if dark else Color("322f35"), "border": clear, "font": Color("322f35") if dark else Color("f5eff7")},
		"group": low, "group_border": Color(outline_soft, 0.55),
		"group_pad_h": 16, "group_pad_v": 8,
		"bg": surface,
		"window_border": Color(1, 1, 1, 0.1) if dark else Color(0, 0, 0, 0.07),
		"window_shadow": Color(0, 0, 0, 0.4 if dark else 0.17),
		"sidebar": low, "sidebar_border": clear,
		"detail": {"bg": surface, "corners": [0, 12, 12, 0], "borders": [0, 0, 0, 0], "border": clear},
		"toolbar": clear, "toolbar_border": clear,
		"search": {"bg": high, "border": clear, "shadow": clear},
		"sep": outline_soft,
		"title_h": 38,
	}
