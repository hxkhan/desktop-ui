extends RefCounted
## Design tokens for each generated theme. Edit values here, then run
## tools/build_themes.gd to regenerate the .tres files in res://themes.

const FONT_REGULAR := "res://SF-PRO-DISPLAY-REGULAR.OTF"
const FONT_MEDIUM := "res://SF-PRO-DISPLAY-MEDIUM.OTF"


static func all() -> Array:
	return [cupertino(false), cupertino(true), macos27(false), macos27(true), fluent(false), fluent(true)]


static func _ink(dark: bool, a: float) -> Color:
	return Color(1, 1, 1, a) if dark else Color(0, 0, 0, a)


## The original theme of this project: roomy iOS / iPadOS flavoured controls,
## white bordered buttons and 8px corners.
static func cupertino(dark: bool) -> Dictionary:
	var accent := Color("0a84ff") if dark else Color("007aff")
	var text := Color("f2f2f7") if dark else Color("1a1a1a")
	var border := Color("3a3a3c") if dark else Color("d9d9d9")
	var border_hi := Color("48484a") if dark else Color("d0d0d0")
	var surface := Color("2c2c2e") if dark else Color("ffffff")
	return {
		"id": "cupertino_dark" if dark else "cupertino_light",
		"name": "Cupertino Dark" if dark else "Cupertino Light",
		"dark": dark,
		"font_regular": FONT_REGULAR, "font_medium": FONT_MEDIUM,
		"font_size": 16, "small_size": 13, "spacing": 6,
		"text": text,
		"text2": Color(text, 0.6), "text3": Color(text, 0.33), "text_dis": Color(text, 0.3),
		"accent": accent,
		"accent_hi": accent.lightened(0.12), "accent_lo": accent.darkened(0.1),
		"on_accent": Color.WHITE,
		"danger": Color("ff453a") if dark else Color("ff3b30"),
		"sel_text": Color(accent, 0.28),
		"style": "apple", "popup_glyph": "updown",
		"focus_mode": "border", "focus_border": Color("3d9aff"), "focus_ring": Color("3d9aff"), "focus_w": 2,
		"pad_h": 16, "pad_v": 8, "pad_h_small": 10,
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
		"check": {"size": 20, "radius": 3.5, "bg": surface, "border": accent},
		"switch": {"w": 46, "h": 26, "knob_w": 22, "off": _ink(dark, 0.16)},
		"field": {"bg": Color("1c1c1e") if dark else Color.WHITE, "border": Color("3a3a3c") if dark else Color("e0e0e0"), "dis_bg": _ink(dark, 0.04), "pad_h": 12},
		"caret_w": 2,
		"slider": {"thick": 3, "knob_w": 18, "knob_h": 18, "knob": Color.WHITE, "knob_dis": Color("8e8e93") if dark else Color("ececec"), "knob_border": Color(0, 0, 0, 0.25)},
		"track": Color("48484a") if dark else Color("d0d0d0"),
		"row_sel": accent, "row_hover": _ink(dark, 0.05), "row_sel_font": Color.WHITE, "row_pad": 5, "menu_pad": 10,
		"tabs": {"sel": _ink(dark, 0.08), "hover": _ink(dark, 0.04), "sel_border": Color(0, 0, 0, 0), "sel_shadow": Color(0, 0, 0, 0), "font_sel": accent},
		"menu": {
			"bg": Color("2c2c2e") if dark else Color("f7f7f7"), "border": border,
			"hover": _ink(dark, 0.08), "font_hover": accent, "shadow": Color(0, 0, 0, 0.1),
		},
		"tooltip": {"bg": Color("3a3a3c") if dark else Color("f2f2f2"), "border": border, "font": text},
		"group": Color("1c1c1e") if dark else Color("f7f7f7"),
		"group_border": Color("2c2c2e") if dark else Color("e6e6e6"),
		"group_pad_h": 16, "group_pad_v": 12,
		"bg": Color("000000") if dark else Color("ffffff"),
		"window_border": _ink(dark, 0.12), "window_shadow": Color(0, 0, 0, 0.3),
		"sidebar": Color("1c1c1e") if dark else Color("f2f2f7"), "sidebar_border": _ink(dark, 0.08),
		"detail": {"bg": Color("000000") if dark else Color("ffffff"), "corners": [0, 12, 12, 0], "borders": [0, 0, 0, 0], "border": Color(0, 0, 0, 0)},
		"toolbar": Color("1c1c1e") if dark else Color("fafafa"), "toolbar_border": _ink(dark, 0.1),
		"search": {"bg": _ink(dark, 0.07), "border": Color(0, 0, 0, 0), "shadow": Color(0, 0, 0, 0)},
		"sep": _ink(dark, 0.1),
		"title_h": 40,
	}


## macOS 27 "Golden Gate": Liquid Glass era. Capsule controls with tinted fills,
## an edge-to-edge sidebar, glass toolbar buttons and compact 13px type.
static func macos27(dark: bool) -> Dictionary:
	var accent := Color("0091ff") if dark else Color("0088ff")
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
		"on_accent": Color.WHITE,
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
			"shadow": Color(0, 0, 0, 0.25) if dark else Color(0, 0, 0, 0.07), "shadow_size": 6,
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
static func fluent(dark: bool) -> Dictionary:
	var accent := Color("60cdff") if dark else Color("005fb8")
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
		"on_accent": Color.BLACK if dark else Color.WHITE,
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
			"bg": flyout, "border": Color(0, 0, 0, 0.35) if dark else Color(0, 0, 0, 0.08),
			"hover": _ink(dark, 0.06 if dark else 0.045), "font_hover": text, "shadow": Color(0, 0, 0, 0.26 if dark else 0.14),
		},
		"tooltip": {"bg": flyout, "border": Color(0, 0, 0, 0.35) if dark else Color(0, 0, 0, 0.08), "font": text},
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
