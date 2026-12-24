extends RefCounted
## Builds a complete Theme from a spec dictionary (see specs.gd).
## Every built-in Control type is covered, plus a set of type variations:
##   Buttons : PrimaryButton, ToggleButton, DangerButton, SubtleButton, TintButton, FlatButton, GlassButton
##   Panels  : WindowFrame, WindowPanel, WindowBody, ContentPanel, DetailPanel,
##             SidebarPanel, ToolbarPanel, GroupBox, GlassPanel, GlassBar,
##             SearchBox, SegmentedBar, CardPanel
##   Text    : HeaderLarge/Medium/Small, SectionLabel, SecondaryLabel, CaptionLabel
##   Inputs  : BareLineEdit, SidebarTree, SidebarList, PlainTree, PlainList
## Line glyphs are published under the "Icons" theme type.

const Kit := preload("res://tools/theme_gen/kit.gd")

const CLEAR := Color(0, 0, 0, 0)

## 16x16 line glyphs (stroke only).
const GLYPHS := {
	"save": '<path d="M3 2.5h7.5L13.5 5.5v7.5a.5.5 0 01-.5.5H3a.5.5 0 01-.5-.5V3a.5.5 0 01.5-.5z"/><path d="M5.2 2.6v3.2h4.6V2.6M4.8 13.4V9.4h6.4v4"/>',
	"note": '<path d="M4 2h5l3 3v8a1 1 0 01-1 1H4a1 1 0 01-1-1V3a1 1 0 011-1zM9 2v3h3"/><path d="M5.6 8.2h4.8M5.6 10.8h4.8"/>',
	"backspace": '<path d="M6 3.5h6.5a1.5 1.5 0 011.5 1.5v6a1.5 1.5 0 01-1.5 1.5H6L2 8z"/><path d="M7.8 6.3l3.4 3.4M11.2 6.3L7.8 9.7"/>',
	"calculator": '<rect x="3.5" y="2" width="9" height="12" rx="1.6"/><path d="M5.8 5h4.4"/><path d="M5.9 8.1h.01M8 8.1h.01M10.1 8.1h.01M5.9 11h.01M8 11h.01M10.1 11h.01" stroke-width="1.7"/>',
	"text_size": '<path d="M2 12.5l3.2-8h.6l3.2 8M3.2 9.8h4.6"/><path d="M10.2 12.5l1.9-4.6h.4l1.9 4.6M10.9 10.9h3"/>',
	"chevron_down": '<path d="M4 6l4 4 4-4"/>',
	"chevron_up": '<path d="M4 10l4-4 4 4"/>',
	"chevron_right": '<path d="M6 4l4 4-4 4"/>',
	"chevron_left": '<path d="M10 4L6 8l4 4"/>',
	"updown": '<path d="M5 6.5l3-3 3 3M5 9.5l3 3 3-3"/>',
	"check": '<path d="M3.5 8.5l3 3 6-7"/>',
	"close": '<path d="M4 4l8 8M12 4l-8 8"/>',
	"plus": '<path d="M8 3v10M3 8h10"/>',
	"minus": '<path d="M3 8h10"/>',
	"search": '<circle cx="7" cy="7" r="4.25"/><path d="M10.2 10.2L13.5 13.5"/>',
	"folder": '<path d="M2 4.5a1 1 0 011-1h3l1.5 1.5H13a1 1 0 011 1V12a1 1 0 01-1 1H3a1 1 0 01-1-1z"/>',
	"file": '<path d="M4 2h5l3 3v8a1 1 0 01-1 1H4a1 1 0 01-1-1V3a1 1 0 011-1zM9 2v3h3"/>',
	"reload": '<path d="M13 8a5 5 0 11-1.5-3.5M13 2.5V5h-2.5"/>',
	"arrow_up": '<path d="M8 13V3M4 7l4-4 4 4"/>',
	"arrow_down": '<path d="M8 3v10M4 9l4 4 4-4"/>',
	"arrow_left": '<path d="M13 8H3M7 4L3 8l4 4"/>',
	"arrow_right": '<path d="M3 8h10M9 4l4 4-4 4"/>',
	"star": '<path d="M8 2l1.8 3.8 4.2.5-3.1 2.9.8 4.1L8 11.3l-3.7 2 .8-4.1L2 6.3l4.2-.5z"/>',
	"eye": '<path d="M1.5 8S4 3.5 8 3.5 14.5 8 14.5 8 12 12.5 8 12.5 1.5 8 1.5 8z"/><circle cx="8" cy="8" r="2"/>',
	"grid": '<rect x="2.5" y="2.5" width="4" height="4" rx="1"/><rect x="9.5" y="2.5" width="4" height="4" rx="1"/><rect x="2.5" y="9.5" width="4" height="4" rx="1"/><rect x="9.5" y="9.5" width="4" height="4" rx="1"/>',
	"list": '<path d="M3 4h10M3 8h10M3 12h10"/>',
	"sort": '<path d="M4 3v10M2 11l2 2 2-2M9 4h5M9 8h4M9 12h2"/>',
	"sliders": '<path d="M2 5h6M12 5h2M2 11h2M8 11h6"/><circle cx="10" cy="5" r="1.75"/><circle cx="6" cy="11" r="1.75"/>',
	"trash": '<path d="M3 4.5h10M6 4.5V3h4v1.5M4.5 4.5l.5 8.5h6l.5-8.5"/>',
	"copy": '<rect x="5.5" y="5.5" width="8" height="8" rx="1.5"/><path d="M3.5 10.5h-1v-8h8v1"/>',
	"scissors": '<circle cx="4" cy="4.5" r="1.75"/><circle cx="4" cy="11.5" r="1.75"/><path d="M5.5 5.5L13.5 12M5.5 10.5L13.5 4"/>',
	"paste": '<rect x="3.5" y="3" width="9" height="11" rx="1.5"/><rect x="6" y="1.75" width="4" height="2.5" rx="0.75"/>',
	"terminal": '<rect x="1.75" y="2.75" width="12.5" height="10.5" rx="1.5"/><path d="M4.5 6.5l2 1.75-2 1.75M8.5 10.5h3"/>',
	"archive": '<path d="M2.5 3h11v3h-11zM3.5 6v7h9V6M6.5 8.5h3"/>',
	"pin": '<path d="M6 2.5h4l-.5 4 2 2.5h-7l2-2.5zM8 9v4.5"/>',
	"sidebar": '<rect x="2" y="3" width="12" height="10" rx="2"/><path d="M6 3v10"/>',
	"share": '<path d="M8 10V2M5 4.5L8 2l3 2.5M5 7.5H3.5v6h9v-6H11"/>',
	"ellipsis": '<circle cx="3.5" cy="8" r="0.6"/><circle cx="8" cy="8" r="0.6"/><circle cx="12.5" cy="8" r="0.6"/>',
	"new_folder": '<path d="M2 4.5a1 1 0 011-1h3l1.5 1.5H13a1 1 0 011 1V12a1 1 0 01-1 1H3a1 1 0 01-1-1zM8 7.5v3M6.5 9h3"/>',
	"info": '<circle cx="8" cy="8" r="6"/><path d="M8 7.5v3.5M8 5v.2"/>',
	"bell": '<path d="M4 11V7.5a4 4 0 018 0V11l1 1.5H3zM6.5 13.5a1.5 1.5 0 003 0"/>',
	"person": '<circle cx="8" cy="5.5" r="2.75"/><path d="M2.5 13.5a5.5 5.5 0 0111 0"/>',
	"gear": '<circle cx="8" cy="8" r="2.25"/><path d="M8 1.75v2M8 12.25v2M1.75 8h2M12.25 8h2M3.6 3.6L5 5M11 11l1.4 1.4M12.4 3.6L11 5M5 11l-1.4 1.4"/>',
	"moon": '<path d="M13 9.5A5.5 5.5 0 016.5 3 5.5 5.5 0 1013 9.5z"/>',
	"sun": '<circle cx="8" cy="8" r="2.75"/><path d="M8 1.5v1.5M8 13v1.5M1.5 8H3M13 8h1.5M3.4 3.4l1 1M11.6 11.6l1 1M12.6 3.4l-1 1M4.4 11.6l-1 1"/>',
	"wifi": '<path d="M2 6.5a8.5 8.5 0 0112 0M4.2 8.8a5.4 5.4 0 017.6 0M6.4 11a2.3 2.3 0 013.2 0"/>',
	"lock": '<rect x="3.5" y="7" width="9" height="6.5" rx="1.5"/><path d="M5.5 7V5a2.5 2.5 0 015 0v2"/>',
	"display": '<rect x="2" y="3" width="12" height="8" rx="1.5"/><path d="M6 13.5h4M8 11v2.5"/>',
	"speaker": '<path d="M2.5 6.5h2L8 3.5v9l-3.5-3h-2zM10.5 6a3 3 0 010 4M12.3 4.2a5.5 5.5 0 010 7.6"/>',
	"battery": '<rect x="1.5" y="5" width="11" height="6" rx="1.5"/><path d="M14.5 7v2M3.5 7v2M5.5 7v2M7.5 7v2"/>',
	"globe": '<circle cx="8" cy="8" r="6"/><path d="M2 8h12M8 2c2 1.8 2 10.2 0 12M8 2c-2 1.8-2 10.2 0 12"/>',
	"clock": '<circle cx="8" cy="8" r="6"/><path d="M8 4.5V8l2.5 1.5"/>',
	"tag": '<path d="M2.5 8.5v-6h6l5.5 5.5-6 6z"/><circle cx="5.5" cy="5.5" r="0.9"/>',
	"cloud": '<path d="M4.5 12.5a3 3 0 01-.4-5.97A4 4 0 0111.9 7.5a2.5 2.5 0 01-.4 5z"/>',
	"download": '<path d="M8 2.5v8M4.5 7.5L8 10.5l3.5-3M3 13.5h10"/>',
	"desktop": '<rect x="2" y="3" width="12" height="8" rx="1.5"/><path d="M5.5 13.5h5"/>',
	"image": '<rect x="2" y="3" width="12" height="10" rx="1.5"/><circle cx="5.5" cy="6.5" r="1"/><path d="M2.5 11.5l3.5-3 2.5 2 2-1.5 3 2.5"/>',
	"music": '<path d="M6 12V4l7-1.5V10.5"/><circle cx="4.25" cy="12" r="1.75"/><circle cx="11.25" cy="10.5" r="1.75"/>',
	"home": '<path d="M2.5 7.5L8 2.5l5.5 5M4 6.5v7h8v-7"/>',
	"paperplane": '<path d="M14 2L2 7l4.5 2L8.5 14zM6.5 9L14 2"/>',
	"eyedropper": '<path d="M11.2 2.3a1.75 1.75 0 012.5 2.5L11.8 6.7 9.3 4.2zM10 5l-6.3 6.3-.7 2.7 2.7-.7L12 7"/>',
	"pencil": '<path d="M3 13l.6-2.9L11 2.7l2.3 2.3-7.4 7.4zM9.7 4l2.3 2.3"/>',
}

var k: Kit
var S: Dictionary
var regular: Font
var medium: Font
var bold: Font
var ctl_h := 28.0


func build(spec: Dictionary) -> Theme:
	S = spec
	k = Kit.new()
	_fonts()
	_base()
	_buttons()
	_toggles()
	_text_inputs()
	_ranges()
	_scrollbars()
	_lists()
	_tabs()
	_menus()
	_panels()
	_windows()
	_misc()
	_icon_library()
	return k.theme


func ink(a: float) -> Color:
	return Color(1, 1, 1, a) if S.dark else Color(0, 0, 0, a)


func g(name: String, c: Color, size: float = 16.0, width: float = 1.5) -> DPITexture:
	return k.glyph(GLYPHS[name], c, size, width)


func focus_ring(radius: int) -> StyleBox:
	# A theme that marks a focused field with its border alone may still
	# ring its buttons, which have no border to change ("btn_ring").
	if S.focus_mode != "ring" and not S.has("btn_ring"):
		return k.empty()
	var w: int = S.focus_w
	return k.flat(CLEAR, radius + 3 if radius < 50 else radius, {
		"draw_center": false, "border": w, "expand": 3, "border_color": S.focus_ring if S.focus_mode == "ring" else S.btn_ring,
	})


# --- Fonts & base -----------------------------------------------------------

func _fonts() -> void:
	if S.has("font_system"):
		regular = _system_font(400)
		medium = _system_font(600)
		bold = _system_font(600)
	else:
		regular = load(S.font_regular)
		medium = load(S.font_medium)
		var b := FontVariation.new()
		b.base_font = medium
		b.variation_embolden = 0.55
		bold = b
	k.theme.default_font = regular
	k.theme.default_font_size = S.font_size
	# Height of a standard control: capsule shapes take their radius from it.
	ctl_h = ceilf(regular.get_height(S.font_size)) + S.pad_v * 2.0
	k.capsule_h = ctl_h


func _system_font(weight: int) -> SystemFont:
	var f := SystemFont.new()
	f.font_names = PackedStringArray(S.font_system)
	f.font_weight = weight
	f.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_AUTO
	return f


func _base() -> void:
	var sep: int = S.spacing
	for t in ["BoxContainer", "HBoxContainer", "VBoxContainer"]:
		k.cn(t, "separation", sep)
	for t in ["GridContainer", "FlowContainer", "HFlowContainer", "VFlowContainer"]:
		k.cn(t, "h_separation", sep)
		k.cn(t, "v_separation", sep)

	k.co("Label", "font_color", S.text)
	k.co("Label", "font_shadow_color", CLEAR)
	k.cn("Label", "line_spacing", 3)

	var heads := {"HeaderLarge": S.font_size * 2, "HeaderMedium": int(S.font_size * 1.55), "HeaderSmall": int(S.font_size * 1.2)}
	for h in heads:
		k.variation(h, "Label")
		k.fs(h, "font_size", heads[h])
		k.fn(h, "font", bold)
		k.co(h, "font_color", S.text)
	# Page title, as at the top of a settings page.
	k.variation("TitleLabel", "Label")
	k.fn("TitleLabel", "font", bold)
	k.fs("TitleLabel", "font_size", S.get("title_size", int(S.font_size * 1.55)))
	k.variation("SectionLabel", "Label")
	k.fn("SectionLabel", "font", bold)
	k.variation("SecondaryLabel", "Label")
	k.co("SecondaryLabel", "font_color", S.text2)
	k.variation("CaptionLabel", "Label")
	k.co("CaptionLabel", "font_color", S.text2)
	k.fs("CaptionLabel", "font_size", S.small_size)

	k.co("RichTextLabel", "default_color", S.text)
	k.co("RichTextLabel", "font_selected_color", S.text)
	k.co("RichTextLabel", "selection_color", S.sel_text)
	k.co("RichTextLabel", "table_border", S.sep)
	k.co("RichTextLabel", "table_odd_row_bg", CLEAR)
	k.co("RichTextLabel", "table_even_row_bg", ink(0.03))
	k.fn("RichTextLabel", "bold_font", bold)
	var mono := SystemFont.new()
	mono.font_names = PackedStringArray(["SF Mono", "Menlo", "Cascadia Mono", "Consolas", "monospace"])
	k.fn("RichTextLabel", "mono_font", mono)
	k.fn("CodeEdit", "font", mono)
	k.fs("CodeEdit", "font_size", S.font_size - 1)
	k.st("RichTextLabel", "focus", k.empty())
	k.st("RichTextLabel", "normal", k.empty())

	k.co_many("LinkButton", ["font_color", "font_focus_color"], S.accent)
	k.co("LinkButton", "font_hover_color", S.accent_hi)
	k.co("LinkButton", "font_pressed_color", S.accent_lo)
	k.st("LinkButton", "focus", k.empty())


# --- Buttons ----------------------------------------------------------------

func _button_box(bg: Color, border: Color, shadow: bool = false, extra: Dictionary = {}) -> StyleBox:
	var o := {"mh": S.pad_h, "mv": S.pad_v, "border": S.btn.border_w, "border_color": border}
	if shadow:
		o.merge({"shadow": 3, "shadow_color": S.btn.shadow, "shadow_offset": Vector2(0, 1)})
	o.merge(extra, true)
	return k.flat(bg, S.r_ctl, o)


func _buttons() -> void:
	var b: Dictionary = S.btn
	var sh: bool = b.shadow.a > 0.0
	k.st("Button", "normal", _button_box(b.bg, b.border, sh))
	k.st("Button", "hover", _button_box(b.hover, b.border_hover, sh))
	k.st("Button", "pressed", _button_box(b.pressed, b.border_hover, sh))
	k.st("Button", "hover_pressed", _button_box(b.pressed, b.border_hover, sh))
	k.st("Button", "disabled", _button_box(b.dis, b.border_dis))
	k.st("Button", "focus", focus_ring(S.r_ctl))
	k.co_many("Button", ["font_color", "font_focus_color"], b.get("font", S.text))
	# Some systems set every button label in a heavier weight.
	if S.has("btn_font"):
		k.fn("Button", "font", bold if S.btn_font == "bold" else medium)
	k.co("Button", "font_hover_color", b.font_hover)
	k.co_many("Button", ["font_pressed_color", "font_hover_pressed_color"], b.font_pressed)
	k.co("Button", "font_disabled_color", b.font_dis)
	k.co("Button", "icon_disabled_color", Color(1, 1, 1, 0.35))
	k.cn("Button", "h_separation", 6)

	# Pop-up button: same body as a push button with up/down chevrons.
	k.ic("OptionButton", "arrow", g(S.popup_glyph, S.text2, 16.0 if S.popup_glyph == "updown" else 12.0))
	k.cn("OptionButton", "arrow_margin", maxi(S.pad_h - 6, 6))
	k.cn("OptionButton", "modulate_arrow", 0)
	k.co("OptionButton", "font_hover_color", b.get("font", S.text))
	k.co_many("OptionButton", ["font_pressed_color", "font_hover_pressed_color"], b.get("font", S.text))

	k.co("MenuButton", "font_hover_color", S.text)
	k.co("MenuButton", "font_pressed_color", S.text)

	# Primary (default) action.
	k.variation("PrimaryButton", "Button")
	var no_b := {"border": 0}
	k.st("PrimaryButton", "normal", _button_box(S.accent, CLEAR, false, no_b))
	k.st("PrimaryButton", "hover", _button_box(S.accent_hi, CLEAR, false, no_b))
	k.st_many("PrimaryButton", ["pressed", "hover_pressed"], _button_box(S.accent_lo, CLEAR, false, no_b))
	k.st("PrimaryButton", "disabled", _button_box(Color(S.accent, 0.35), CLEAR, false, no_b))
	k.co_many("PrimaryButton", ["font_color", "font_focus_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color"], S.on_accent)
	k.co("PrimaryButton", "font_disabled_color", Color(S.on_accent, 0.7))
	k.fn("PrimaryButton", "font", medium)

	# Toggle button: an ordinary button that fills with the accent while on.
	# Button has one style for "held down" and "toggled on", so this is its
	# own variation rather than the default.
	k.variation("ToggleButton", "Button")
	k.st("ToggleButton", "pressed", _button_box(S.accent, CLEAR, false, no_b))
	k.st("ToggleButton", "hover_pressed", _button_box(S.accent_hi, CLEAR, false, no_b))
	k.co_many("ToggleButton", ["font_pressed_color", "font_hover_pressed_color", "icon_pressed_color", "icon_hover_pressed_color"], S.on_accent)

	# Quiet filled button with no outline, for secondary keys and actions,
	# and one tinted with the accent, for the ones that stand out a little.
	k.variation("SubtleButton", "Button")
	k.st("SubtleButton", "normal", _button_box(ink(0.055), CLEAR, false, no_b))
	k.st("SubtleButton", "hover", _button_box(ink(0.09), CLEAR, false, no_b))
	k.st_many("SubtleButton", ["pressed", "hover_pressed"], _button_box(ink(0.14), CLEAR, false, no_b))
	k.st("SubtleButton", "disabled", _button_box(ink(0.03), CLEAR, false, no_b))
	k.co_many("SubtleButton", ["font_color", "font_focus_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color"], S.text)
	k.variation("TintButton", "Button")
	# Stronger where the ordinary button is already tinted (Material).
	var tint: float = S.get("tint_strength", 0.15)
	k.st("TintButton", "normal", _button_box(Color(S.accent, tint), CLEAR, false, no_b))
	k.st("TintButton", "hover", _button_box(Color(S.accent, tint + 0.07), CLEAR, false, no_b))
	k.st_many("TintButton", ["pressed", "hover_pressed"], _button_box(Color(S.accent, tint + 0.15), CLEAR, false, no_b))
	k.st("TintButton", "disabled", _button_box(Color(S.accent, tint * 0.5), CLEAR, false, no_b))
	var tint_ink: Color = S.accent.lerp(S.text, 0.35)
	k.co_many("TintButton", ["font_color", "font_focus_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "icon_normal_color", "icon_hover_color", "icon_pressed_color", "icon_focus_color"], tint_ink)

	k.variation("DangerButton", "Button")
	k.co_many("DangerButton", ["font_color", "font_focus_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color"], S.danger)

	# Borderless button (toolbars, inline actions).
	for t in ["FlatButton", "FlatMenuButton"]:
		k.variation(t, "Button" if t == "FlatButton" else "MenuButton")
		k.st("FlatButton" if t == "FlatButton" else t, "normal", k.empty({"mh": S.pad_h_small, "mv": S.pad_v}))
		k.st(t, "hover", k.flat(ink(0.06), S.r_ctl, {"mh": S.pad_h_small, "mv": S.pad_v}))
		k.st_many(t, ["pressed", "hover_pressed"], k.flat(ink(0.12), S.r_ctl, {"mh": S.pad_h_small, "mv": S.pad_v}))
		k.st(t, "disabled", k.empty({"mh": S.pad_h_small, "mv": S.pad_v}))
		k.co_many(t, ["font_hover_color", "font_pressed_color", "font_hover_pressed_color"], S.text)
		k.co(t, "font_disabled_color", S.text_dis)

	# Floating toolbar button.
	k.variation("GlassButton", "Button")
	var gl: Dictionary = S.glass
	var go := {"mh": S.pad_h_small, "mv": S.pad_v, "border": 1, "border_color": gl.border, "shadow": gl.shadow_size, "shadow_color": gl.shadow, "shadow_offset": Vector2(0, 1)}
	k.st("GlassButton", "normal", k.flat(gl.bg, S.r_glass, go))
	k.st("GlassButton", "hover", k.flat(gl.hover, S.r_glass, go))
	k.st_many("GlassButton", ["pressed", "hover_pressed"], k.flat(gl.pressed, S.r_glass, go))
	k.st("GlassButton", "disabled", k.flat(gl.bg, S.r_glass, go))
	k.co_many("GlassButton", ["font_hover_color", "font_pressed_color", "font_hover_pressed_color"], S.text)
	k.co("GlassButton", "font_disabled_color", S.text_dis)

	# Colour well: a small framed swatch.
	var well := k.flat(S.field.bg, S.r_field, {"border": 1, "border_color": S.field.border, "m": 4})
	k.st_many("ColorPickerButton", ["normal", "hover", "pressed", "disabled"], well)
	k.st("ColorPickerButton", "focus", focus_ring(S.r_field))
	k.co("ColorPickerButton", "font_hover_color", S.text)
	k.co("ColorPickerButton", "font_pressed_color", S.text)


# --- Check boxes, radios, switches -----------------------------------------

func _box_icon(state: String, radio: bool, disabled: bool) -> DPITexture:
	var c: Dictionary = S.check
	var on := state != "off"
	var body := ""
	var shape := '<circle cx="8" cy="8" r="7.5" %s/>' if radio else '<rect x="0.5" y="0.5" width="15" height="15" rx="' + str(c.radius) + '" %s/>'
	if on:
		body += shape % k.fill(S.accent)
		if radio:
			body += '<circle cx="8" cy="8" r="2.9" %s/>' % k.fill(S.on_accent)
		elif state == "mixed":
			body += '<path d="M4.5 8h7" fill="none" %s stroke-width="1.9" stroke-linecap="round"/>' % k.stroke(S.on_accent)
		else:
			body += '<path d="M4.3 8.4l2.5 2.6 4.9-5.7" fill="none" %s stroke-width="1.9" stroke-linecap="round" stroke-linejoin="round"/>' % k.stroke(S.on_accent)
	else:
		var bw: float = c.get("border_w", 1.0)
		var inset := bw / 2.0
		var outline := '<circle cx="8" cy="8" r="%s" %%s/>' % (8.0 - inset) if radio else '<rect x="%s" y="%s" width="%s" height="%s" rx="%s" %%s/>' % [inset, inset, 16.0 - bw, 16.0 - bw, c.radius]
		body += outline % (k.fill(c.bg) + " " + k.stroke(c.border) + ' stroke-width="%s"' % bw)
	if disabled:
		body = '<g opacity="0.4">%s</g>' % body
	return k.svg(body, c.size, c.size, 16, 16)


func _switch_icon(on: bool, disabled: bool, mirrored: bool = false) -> DPITexture:
	var w: float = S.switch.w
	var h: float = S.switch.h
	var kw: float = S.switch.knob_w
	var kh: float = h - 4.0
	if S.switch.get("kind", "") == "material":
		# Outlined track with a small knob when off; filled, with a larger
		# knob, when on.
		var mx := (w - h / 2.0) if on != mirrored else h / 2.0
		var mb := ""
		if on:
			mb = '<rect width="%s" height="%s" rx="%s" %s/><circle cx="%s" cy="%s" r="%s" %s/>' % [w, h, h / 2.0, k.fill(S.accent), mx, h / 2.0, h * 0.36, k.fill(S.on_accent)]
		else:
			mb = '<rect x="1" y="1" width="%s" height="%s" rx="%s" %s %s stroke-width="2"/><circle cx="%s" cy="%s" r="%s" %s/>' % [w - 2.0, h - 2.0, (h - 2.0) / 2.0, k.fill(S.switch.off), k.stroke(S.switch.outline), mx, h / 2.0, h * 0.25, k.fill(S.switch.outline)]
		if disabled:
			mb = '<g opacity="0.4">%s</g>' % mb
		return k.svg(mb, w, h)
	if S.style == "fluent":
		# Outlined pill with a small dot when off, filled with accent when on.
		var cx := (w - h / 2.0) if on != mirrored else h / 2.0
		var fb := ""
		if on:
			fb = '<rect width="%s" height="%s" rx="%s" %s/><circle cx="%s" cy="%s" r="6" %s/>' % [w, h, h / 2.0, k.fill(S.accent), cx, h / 2.0, k.fill(S.on_accent)]
		else:
			fb = '<rect x="0.5" y="0.5" width="%s" height="%s" rx="%s" %s %s/><circle cx="%s" cy="%s" r="6" %s/>' % [w - 1.0, h - 1.0, (h - 1.0) / 2.0, k.fill(S.check.bg), k.stroke(S.check.border), cx, h / 2.0, k.fill(S.check.border)]
		if disabled:
			fb = '<g opacity="0.4">%s</g>' % fb
		return k.svg(fb, w, h)
	var body := '<rect x="0" y="0" width="%s" height="%s" rx="%s" %s/>' % [w, h, h / 2.0, k.fill(S.accent if on else S.switch.off)]
	var right := on != mirrored
	var kx := (w - kw - 2.0) if right else 2.0
	body += '<rect x="%s" y="2.8" width="%s" height="%s" rx="%s" fill="#000" fill-opacity="0.12"/>' % [kx, kw, kh, kh / 2.0]
	body += '<rect x="%s" y="2" width="%s" height="%s" rx="%s" fill="#fff"/>' % [kx, kw, kh, kh / 2.0]
	if disabled:
		body = '<g opacity="0.4">%s</g>' % body
	return k.svg(body, w, h)


func _toggles() -> void:
	for t in ["CheckBox", "CheckButton"]:
		k.st_many(t, ["normal", "pressed", "disabled", "hover", "hover_pressed"], k.empty({"mh": 2, "mv": 3}))
		k.st(t, "focus", k.empty())
		k.co_many(t, ["font_color", "font_pressed_color", "font_hover_color", "font_hover_pressed_color", "font_focus_color"], S.text)
		k.co(t, "font_disabled_color", S.text_dis)
		k.cn(t, "h_separation", 7)
	k.ic("CheckBox", "checked", _box_icon("on", false, false))
	k.ic("CheckBox", "checked_disabled", _box_icon("on", false, true))
	k.ic("CheckBox", "unchecked", _box_icon("off", false, false))
	k.ic("CheckBox", "unchecked_disabled", _box_icon("off", false, true))
	k.ic("CheckBox", "radio_checked", _box_icon("on", true, false))
	k.ic("CheckBox", "radio_checked_disabled", _box_icon("on", true, true))
	k.ic("CheckBox", "radio_unchecked", _box_icon("off", true, false))
	k.ic("CheckBox", "radio_unchecked_disabled", _box_icon("off", true, true))

	k.ic("CheckButton", "checked", _switch_icon(true, false))
	k.ic("CheckButton", "checked_disabled", _switch_icon(true, true))
	k.ic("CheckButton", "unchecked", _switch_icon(false, false))
	k.ic("CheckButton", "unchecked_disabled", _switch_icon(false, true))
	k.ic("CheckButton", "checked_mirrored", _switch_icon(true, false, true))
	k.ic("CheckButton", "checked_disabled_mirrored", _switch_icon(true, true, true))
	k.ic("CheckButton", "unchecked_mirrored", _switch_icon(false, false, true))
	k.ic("CheckButton", "unchecked_disabled_mirrored", _switch_icon(false, true, true))


# --- Text inputs ------------------------------------------------------------

func _field_box(bg: Color, border: Color, extra: Dictionary = {}) -> StyleBox:
	var o := {"mh": S.field.pad_h, "mv": S.pad_v, "border": 1, "border_color": border}
	o.merge(extra, true)
	if S.style == "fluent":
		# Fluent text box: hairline frame with a stronger bottom edge.
		var body := '<rect x="0.5" y="0.5" width="23" height="23" rx="3.5" %s %s/><path d="M3 23.5h18" fill="none" %s/>' % [k.fill(bg), k.stroke(border), k.stroke(S.field.strong)]
		return k.nine(body, 24, 24, [5, 5, 5, 5], o)
	return k.flat(bg, S.r_field, o)


func _field_focus(extra: Dictionary = {}) -> StyleBox:
	if S.style == "fluent":
		# Focused: solid fill and a 2px accent line hugging the bottom edge.
		var o := {"mh": S.field.pad_h, "mv": S.pad_v}
		o.merge(extra, true)
		var body := '<rect width="24" height="24" rx="4" %s/><rect width="24" height="22.2" rx="4" %s/><path d="M0.5 20V4A3.5 3.5 0 014 0.5h16A3.5 3.5 0 0123.5 4v16" fill="none" %s/>' % [k.fill(S.accent), k.fill(S.field.focus_bg), k.stroke(S.field.border)]
		return k.nine(body, 24, 24, [5, 5, 5, 5], o)
	if S.focus_mode == "ring":
		return focus_ring(S.r_field)
	var o := {"border": 2, "border_color": S.focus_border}
	o.merge(extra, true)
	return _field_box(S.field.bg, S.focus_border, o)


func _text_inputs() -> void:
	var f: Dictionary = S.field
	k.st("LineEdit", "normal", _field_box(f.bg, f.border))
	k.st("LineEdit", "read_only", _field_box(f.dis_bg, f.border))
	k.st("LineEdit", "focus", _field_focus())
	k.co("LineEdit", "font_color", S.text)
	k.co("LineEdit", "font_selected_color", S.text)
	k.co("LineEdit", "font_uneditable_color", S.text_dis)
	k.co("LineEdit", "font_placeholder_color", S.text3)
	k.co("LineEdit", "caret_color", S.accent)
	k.co("LineEdit", "selection_color", S.sel_text)
	k.co("LineEdit", "clear_button_color", S.text2)
	k.co("LineEdit", "clear_button_color_pressed", S.text)
	k.cn("LineEdit", "caret_width", S.caret_w)
	var clear_body := '<circle cx="8" cy="8" r="6.5" fill="#fff" fill-opacity="0.3"/><path d="M5.7 5.7l4.6 4.6M10.3 5.7l-4.6 4.6" fill="none" stroke="#fff" stroke-width="1.4" stroke-linecap="round"/>'
	k.ic("LineEdit", "clear", k.svg(clear_body, 16, 16))

	# A line edit without chrome, for use inside SearchBox and custom rows.
	k.variation("BareLineEdit", "LineEdit")
	k.st_many("BareLineEdit", ["normal", "focus", "read_only"], k.empty({"mh": 0, "mv": 0}))

	for t in ["TextEdit"]:
		k.st(t, "normal", _field_box(f.bg, f.border, {"m": 8}))
		k.st(t, "read_only", _field_box(f.dis_bg, f.border, {"m": 8}))
		k.st(t, "focus", _field_focus({"m": 8}))
		k.co(t, "background_color", CLEAR)
		k.co(t, "font_color", S.text)
		k.co(t, "font_selected_color", S.text)
		k.co(t, "font_readonly_color", S.text_dis)
		k.co(t, "font_placeholder_color", S.text3)
		k.co(t, "selection_color", S.sel_text)
		k.co(t, "current_line_color", ink(0.04))
		k.co(t, "caret_color", S.accent)
		k.co(t, "word_highlighted_color", ink(0.08))
		k.co(t, "search_result_color", Color(1.0, 0.8, 0.0, 0.35))
		k.co(t, "search_result_border_color", Color(1.0, 0.8, 0.0, 0.6))
		k.cn(t, "caret_width", S.caret_w)
		k.cn(t, "line_spacing", 4)
	k.co("CodeEdit", "line_number_color", S.text3)
	# A code edit that fills a window (a text editor's page): no box of
	# its own, and room around the text.
	k.variation("DocumentEdit", "CodeEdit")
	k.st_many("DocumentEdit", ["normal", "focus", "read_only"], k.empty({"mh": 6, "mv": 6}))
	k.co("CodeEdit", "completion_background_color", S.menu.bg)
	k.co("CodeEdit", "completion_selected_color", Color(S.accent, 0.3))
	k.co("CodeEdit", "completion_existing_color", Color(S.accent, 0.15))
	k.co("CodeEdit", "completion_scroll_color", ink(0.3))
	k.co("CodeEdit", "completion_scroll_hovered_color", ink(0.5))
	k.co("CodeEdit", "code_folding_color", S.text3)
	k.ic("CodeEdit", "can_fold", g("chevron_down", Color.WHITE, 14))
	k.ic("CodeEdit", "folded", g("chevron_right", Color.WHITE, 14))
	k.ic("CodeEdit", "can_fold_code_region", g("chevron_down", Color.WHITE, 14))
	k.ic("CodeEdit", "folded_code_region", g("chevron_right", Color.WHITE, 14))
	k.ic("CodeEdit", "folded_eol_icon", g("ellipsis", Color.WHITE, 14, 2.2))
	k.co("CodeEdit", "brace_mismatch_color", S.danger)
	k.co("CodeEdit", "line_length_guideline_color", S.sep)
	k.co("CodeEdit", "bookmark_color", S.accent)
	k.co("CodeEdit", "breakpoint_color", S.danger)
	k.st("CodeEdit", "completion", k.flat(S.menu.bg, S.r_field, {"border": 1, "border_color": S.menu.border, "m": 4}))

	# Stepper.
	var small := 10.0
	k.ic("SpinBox", "up", g("chevron_up", Color.WHITE, small, 2.0))
	k.ic("SpinBox", "down", g("chevron_down", Color.WHITE, small, 2.0))
	for s in ["up_hover", "up_pressed", "up_disabled"]:
		k.ic("SpinBox", s, g("chevron_up", Color.WHITE, small, 2.0))
	for s in ["down_hover", "down_pressed", "down_disabled"]:
		k.ic("SpinBox", s, g("chevron_down", Color.WHITE, small, 2.0))
	k.ic("SpinBox", "updown", g("updown", S.text2))
	for d in ["up", "down"]:
		k.co("SpinBox", d + "_icon_modulate", S.text2)
		k.co("SpinBox", d + "_hover_icon_modulate", S.text)
		k.co("SpinBox", d + "_pressed_icon_modulate", S.accent)
		k.co("SpinBox", d + "_disabled_icon_modulate", S.text_dis)
		k.st("SpinBox", d + "_background", k.empty())
		k.st("SpinBox", d + "_background_hovered", k.flat(ink(0.07), 4))
		k.st("SpinBox", d + "_background_pressed", k.flat(ink(0.13), 4))
		k.st("SpinBox", d + "_background_disabled", k.empty())
	k.st("SpinBox", "field_and_buttons_separator", k.empty())
	k.st("SpinBox", "up_down_buttons_separator", k.empty())
	k.cn("SpinBox", "buttons_width", 18)
	k.cn("SpinBox", "field_and_buttons_separation", 4)
	k.cn("SpinBox", "set_min_buttons_width_from_icons", 0)


# --- Sliders & progress -----------------------------------------------------

func _knob(disabled: bool, vertical: bool) -> DPITexture:
	var kw: float = S.slider.knob_w
	var kh: float = S.slider.knob_h
	if vertical:
		var tmp := kw
		kw = kh
		kh = tmp
	var pad := 3.0
	var r: float = minf(kw, kh) / 2.0
	var body := ""
	for layer in [[1.5, 0.05], [0.75, 0.08], [0.0, 0.10]]:
		var e: float = layer[0]
		body += '<rect x="%s" y="%s" width="%s" height="%s" rx="%s" fill="#000" fill-opacity="%s"/>' % [pad - e, pad - e + 1.0, kw + e * 2, kh + e * 2, r + e, layer[1]]
	var knob: Color = S.slider.knob_dis if disabled else S.slider.knob
	body += '<rect x="%s" y="%s" width="%s" height="%s" rx="%s" %s %s stroke-width="0.5"/>' % [pad, pad, kw, kh, r, k.fill(knob), k.stroke(S.slider.knob_border)]
	if S.style == "fluent":
		body += '<circle cx="%s" cy="%s" r="%s" %s/>' % [pad + kw / 2.0, pad + kh / 2.0, minf(kw, kh) * 0.29, k.fill(S.text3 if disabled else S.accent)]
	return k.svg(body, kw + pad * 2, kh + pad * 2)


func _ranges() -> void:
	var t: float = S.slider.thick
	var r := int(ceil(t / 2.0))
	for vertical in [false, true]:
		var type := "VSlider" if vertical else "HSlider"
		var m := {"mh": t / 2.0} if vertical else {"mv": t / 2.0}
		k.st(type, "slider", k.flat(S.track, r, m))
		k.st(type, "grabber_area", k.flat(S.accent, r, m))
		k.st(type, "grabber_area_highlight", k.flat(S.accent, r, m))
		k.ic(type, "grabber", _knob(false, vertical))
		k.ic(type, "grabber_highlight", _knob(false, vertical))
		k.ic(type, "grabber_disabled", _knob(true, vertical))
		var tick := '<rect x="0" y="0" width="%s" height="%s" rx="0.5" %s/>' % [4 if vertical else 1, 1 if vertical else 4, k.fill(ink(0.3))]
		k.ic(type, "tick", k.svg(tick, 4 if vertical else 1, 1 if vertical else 4))
		k.cn(type, "center_grabber", 0)

	k.st("ProgressBar", "background", k.flat(S.get("progress_track", S.track), r, {"mv": t / 2.0, "mh": 0}))
	k.st("ProgressBar", "fill", k.flat(S.accent, r))
	k.co("ProgressBar", "font_color", S.text)
	k.fs("ProgressBar", "font_size", S.small_size)


func _scrollbars() -> void:
	var thumb := ink(0.28)
	var thumb_hi := ink(0.45)
	for vertical in [false, true]:
		var type := "VScrollBar" if vertical else "HScrollBar"
		var m := {"mh": 4.0, "mv": 2.0} if vertical else {"mh": 2.0, "mv": 4.0}
		var e := [1, 0, 1, 0] if vertical else [0, 1, 0, 1]
		var o := {"expands": e}
		o.merge(m)
		k.st(type, "scroll", k.empty({"mh": 2.0, "mv": 2.0}))
		k.st(type, "scroll_focus", k.empty({"mh": 2.0, "mv": 2.0}))
		k.st(type, "grabber", k.flat(thumb, 6, m))
		k.st(type, "grabber_highlight", k.flat(thumb_hi, 6, m))
		k.st(type, "grabber_pressed", k.flat(thumb_hi, 6, m))
		var blank := k.svg("", 1, 1)
		for i in ["increment", "increment_highlight", "increment_pressed", "decrement", "decrement_highlight", "decrement_pressed"]:
			k.ic(type, i, blank)
	k.st("ScrollContainer", "panel", k.empty())
	k.st("ScrollContainer", "focus", k.empty())


# --- Trees & lists ----------------------------------------------------------

func _lists() -> void:
	var f: Dictionary = S.field
	var row_sel: StyleBox = k.flat(S.row_sel, S.r_row)
	if S.style == "fluent":
		# Subtle fill with the accent pill indicator on the left.
		var rb := '<rect width="16" height="32" rx="4" %s/><rect x="0" y="8" width="3" height="16" rx="1.5" %s/>' % [k.fill(S.row_sel), k.fill(S.accent)]
		row_sel = k.nine(rb, 16, 32, [6, 8, 6, 8])
	var row_hover := k.flat(S.row_hover, S.r_row)
	# A list's box looks like a text field's unless the theme says otherwise.
	var lp: Dictionary = S.get("list", {})
	var panel := k.flat(lp.get("bg", f.bg), S.r_field, {"border": 1, "border_color": lp.get("border", f.border), "m": 5})
	for t in ["Tree", "ItemList"]:
		k.st(t, "panel", panel)
		k.st(t, "focus", k.empty())
		k.st(t, "hovered", row_hover)
		k.st_many(t, ["selected", "selected_focus", "hovered_selected", "hovered_selected_focus"], row_sel)
		k.st_many(t, ["cursor", "cursor_unfocused"], k.empty())
		if t == "ItemList":
			# A row that can't be chosen has no fill, under the pointer or not.
			k.st_many(t, ["disabled", "disabled_hovered"], k.empty())
			k.co(t, "font_disabled_hovered_color", S.text_dis)
		k.co(t, "font_color", S.text)
		k.co(t, "font_hovered_color", S.text)
		k.co_many(t, ["font_selected_color", "font_hovered_selected_color"], S.row_sel_font)
		k.co(t, "font_disabled_color", S.text_dis)
		k.co(t, "guide_color", CLEAR)
		k.co(t, "scroll_hint_color", CLEAR)
		k.cn(t, "h_separation", 6)
	# Tree adds v_separation above and below a row, ItemList only between rows.
	k.cn("Tree", "v_separation", S.row_pad)
	k.cn("ItemList", "v_separation", S.row_pad + 2)
	if S.style == "fluent":
		# Half of this is the gap before a row's contents: enough to clear the
		# accent pill at the row's left edge.
		k.cn("ItemList", "h_separation", 18)
	k.st("Tree", "hovered_dimmed", k.flat(Color(S.row_hover, S.row_hover.a * 0.5), S.r_row))
	k.co("Tree", "font_hovered_dimmed_color", S.text)
	k.st("Tree", "button_hover", k.flat(ink(0.08), 4))
	k.st("Tree", "button_pressed", k.flat(ink(0.14), 4))
	var title := k.flat(CLEAR, 0, {"borders": [0, 0, 0, 1], "border_color": S.sep, "mh": 8, "mv": 5})
	k.st_many("Tree", ["title_button_normal", "title_button_hover", "title_button_pressed"], title)
	k.st("Tree", "custom_button", k.flat(ink(0.06), 5, {"mh": 6}))
	k.st("Tree", "custom_button_hover", k.flat(ink(0.1), 5, {"mh": 6}))
	k.st("Tree", "custom_button_pressed", k.flat(ink(0.15), 5, {"mh": 6}))
	k.co("Tree", "title_button_color", S.text2)
	k.co("Tree", "drop_position_color", S.accent)
	k.co("Tree", "drop_on_item_color", Color(S.accent, 0.4))
	k.co("Tree", "relationship_line_color", ink(0.15))
	k.co("Tree", "parent_hl_line_color", ink(0.3))
	k.co("Tree", "children_hl_line_color", ink(0.2))
	k.co("Tree", "custom_button_font_highlight", S.accent)
	k.cn("Tree", "draw_guides", 0)
	k.cn("Tree", "draw_relationship_lines", 0)
	k.cn("Tree", "item_margin", 16)
	k.cn("Tree", "inner_item_margin_left", 6)
	k.cn("Tree", "inner_item_margin_right", 6)
	k.cn("Tree", "icon_h_separation", 6)
	k.cn("Tree", "check_h_separation", 6)
	k.cn("Tree", "button_margin", 6)
	k.fs("Tree", "title_button_font_size", S.small_size)
	k.fn("Tree", "title_button_font", medium)
	k.ic("Tree", "arrow", g("chevron_down", S.text2, 12, 2.0))
	k.ic("Tree", "arrow_collapsed", g("chevron_right", S.text2, 12, 2.0))
	k.ic("Tree", "arrow_collapsed_mirrored", g("chevron_left", S.text2, 12, 2.0))
	k.ic("Tree", "select_arrow", g("updown", S.text2))
	k.ic("Tree", "updown", g("updown", S.text2))
	k.ic("Tree", "checked", _box_icon("on", false, false))
	k.ic("Tree", "checked_disabled", _box_icon("on", false, true))
	k.ic("Tree", "unchecked", _box_icon("off", false, false))
	k.ic("Tree", "unchecked_disabled", _box_icon("off", false, true))
	k.ic("Tree", "indeterminate", _box_icon("mixed", false, false))
	k.ic("Tree", "indeterminate_disabled", _box_icon("mixed", false, true))
	k.cn("ItemList", "icon_margin", 6)
	k.cn("ItemList", "line_separation", 3)

	# Source lists (sidebars): no box, roomier rows.
	k.variation("SidebarTree", "Tree")
	k.st("SidebarTree", "panel", k.empty({"m": 0}))
	k.cn("SidebarTree", "v_separation", S.row_pad + 2)
	k.cn("SidebarTree", "item_margin", 2)
	k.variation("SidebarList", "ItemList")
	k.st("SidebarList", "panel", k.empty({"m": 0}))
	k.cn("SidebarList", "v_separation", S.row_pad + 6)

	# Borderless table for window content (file lists and the like).
	k.variation("PlainTree", "Tree")
	k.st("PlainTree", "panel", k.empty({"m": 0}))
	k.cn("PlainTree", "v_separation", S.row_pad + 1)
	# Multi-select file list: Tree selects cell by cell, so the cells must
	# join into one unbroken row.
	k.variation("FileTree", "Tree")
	k.st("FileTree", "panel", k.empty({"m": 0}))
	k.cn("FileTree", "v_separation", S.row_pad + 1)
	k.cn("FileTree", "h_separation", 0)
	k.cn("FileTree", "inner_item_margin_left", 6)
	k.cn("FileTree", "inner_item_margin_right", 8)
	k.st_many("FileTree", ["selected", "selected_focus", "hovered_selected", "hovered_selected_focus"], k.flat(S.row_sel, 0))
	k.st("FileTree", "hovered", k.flat(S.row_hover, 0))
	k.variation("PlainList", "ItemList")
	k.st("PlainList", "panel", k.empty({"m": 0}))
	# A grid of icons, not rows: keep the plain gap between its columns.
	k.cn("PlainList", "h_separation", 6)


# --- Tabs -------------------------------------------------------------------

func _tabs() -> void:
	var tb: Dictionary = S.tabs
	var m := {"mh": S.pad_h, "mv": S.pad_v - 1}
	for t in ["TabContainer", "TabBar"]:
		var sel_o := m.duplicate()
		sel_o["capsule_h"] = ctl_h - 2.0
		if tb.sel_border.a > 0.0:
			sel_o.merge({"border": 1, "border_color": tb.sel_border})
		if tb.sel_shadow.a > 0.0:
			sel_o.merge({"shadow": 2, "shadow_color": tb.sel_shadow, "shadow_offset": Vector2(0, 1)})
		if S.style == "fluent" or S.get("tab_style", "") == "underline":
			# Pivot style: accent underline under the selected tab.
			k.st(t, "tab_selected", k.flat(CLEAR, 0, m.merged({"borders": [0, 0, 0, 2], "border_color": S.accent})))
		else:
			k.st(t, "tab_selected", k.flat(tb.sel, S.r_ctl, sel_o))
		k.st(t, "tab_hovered", k.flat(tb.hover, S.r_ctl, m))
		k.st(t, "tab_unselected", k.empty(m))
		k.st(t, "tab_disabled", k.empty(m))
		k.st(t, "tab_focus", k.empty())
		k.co(t, "font_selected_color", tb.font_sel)
		k.co(t, "font_hovered_color", S.text)
		k.co(t, "font_unselected_color", S.text)
		k.co(t, "font_disabled_color", S.text_dis)
		k.co(t, "drop_mark_color", S.accent)
		k.ic(t, "increment", g("chevron_right", S.text3))
		k.ic(t, "increment_highlight", g("chevron_right", S.text))
		k.ic(t, "decrement", g("chevron_left", S.text3))
		k.ic(t, "decrement_highlight", g("chevron_left", S.text))
	k.cn("TabBar", "h_separation", 6)
	k.ic("TabBar", "close", g("close", S.text2, 12, 1.6))
	k.st("TabBar", "button_highlight", k.flat(ink(0.08), 4))
	k.st("TabBar", "button_pressed", k.flat(ink(0.14), 4))
	k.st("TabContainer", "panel", k.flat(S.group, S.r_group, {"border": 1, "border_color": S.group_border, "m": 14}))
	k.st("TabContainer", "tabbar_background", k.empty({"mb": 8}))
	k.cn("TabContainer", "side_margin", 0)
	k.ic("TabContainer", "menu", g("ellipsis", S.text2, 16, 2.4))
	k.ic("TabContainer", "menu_highlight", g("ellipsis", S.text, 16, 2.4))

	# Track for a TabBar used as a segmented control.
	k.variation("SegmentedBar", "PanelContainer")
	k.st("SegmentedBar", "panel", k.flat(ink(0.06), S.r_ctl if S.r_ctl > 50 else S.r_ctl + 2, {"m": 2}))
	# Its tabs. A theme whose tabs are underlined may still fill the chosen
	# segment (Material's segmented button).
	k.variation("SegmentedTabs", "TabBar")
	if S.has("segment"):
		k.st("SegmentedTabs", "tab_selected", k.flat(S.segment.sel, S.r_ctl, m.merged({"capsule_h": ctl_h - 2.0})))
		k.co("SegmentedTabs", "font_selected_color", S.segment.font)


# --- Menus, popups, tooltips ------------------------------------------------

func _menus() -> void:
	var mn: Dictionary = S.menu
	var panel := k.flat(mn.bg, S.r_menu, {"keep_flat": true, "border": 1, "border_color": mn.border, "m": 5, "shadow": 16, "shadow_color": mn.shadow, "shadow_offset": Vector2(0, 6)})
	k.st("PopupMenu", "panel", panel)
	k.st("PopupMenu", "hover", k.flat(mn.hover, S.get("r_menu_row", S.r_row)))
	k.st("PopupMenu", "separator", k.line(S.sep, 1, false, -8))
	k.st("PopupMenu", "labeled_separator_left", k.line(S.sep, 1, false, -8))
	k.st("PopupMenu", "labeled_separator_right", k.line(S.sep, 1, false, -8))
	k.co("PopupMenu", "font_color", S.text)
	k.co("PopupMenu", "font_hover_color", mn.font_hover)
	k.co("PopupMenu", "font_accelerator_color", S.text3)
	k.co("PopupMenu", "font_disabled_color", S.text_dis)
	k.co("PopupMenu", "font_separator_color", S.text2)
	k.cn("PopupMenu", "v_separation", S.menu_pad)
	k.cn("PopupMenu", "h_separation", 8)
	k.cn("PopupMenu", "item_start_padding", 10)
	k.cn("PopupMenu", "item_end_padding", 10)
	k.cn("PopupMenu", "indent", 12)
	k.fs("PopupMenu", "font_separator_size", S.small_size)
	var blank := k.svg("", 14, 14)
	var chk := g("check", S.text, 14, 1.9)
	k.ic("PopupMenu", "checked", chk)
	k.ic("PopupMenu", "radio_checked", chk)
	k.ic("PopupMenu", "checked_disabled", g("check", S.text_dis, 14, 1.9))
	k.ic("PopupMenu", "radio_checked_disabled", g("check", S.text_dis, 14, 1.9))
	for i in ["unchecked", "unchecked_disabled", "radio_unchecked", "radio_unchecked_disabled"]:
		k.ic("PopupMenu", i, blank)
	k.ic("PopupMenu", "indeterminate", g("minus", S.text, 14, 1.9))
	k.ic("PopupMenu", "indeterminate_disabled", g("minus", S.text_dis, 14, 1.9))
	k.ic("PopupMenu", "submenu", g("chevron_right", S.text2, 12, 2.0))
	k.ic("PopupMenu", "submenu_mirrored", g("chevron_left", S.text2, 12, 2.0))
	k.ic("PopupMenu", "search", g("search", S.text2))

	k.st("PopupPanel", "panel", k.flat(mn.bg, S.get("r_card", S.r_menu), {"keep_flat": true, "border": 1, "border_color": mn.border, "m": 12, "shadow": 16, "shadow_color": mn.shadow, "shadow_offset": Vector2(0, 6)}))
	# The same surface for cards drawn inside a window, where a border is safe.
	k.variation("CardPanel", "PanelContainer")
	k.st("CardPanel", "panel", k.flat(mn.get("card", mn.bg), S.get("r_card", S.r_menu), {"border": 1, "border_color": mn.border, "m": 12, "shadow": 16, "shadow_color": mn.shadow, "shadow_offset": Vector2(0, 6)}))
	k.st("PopupDialog", "panel", k.flat(mn.bg, S.get("r_card", S.r_menu), {"border": 1, "border_color": mn.border, "m": 12}))

	k.st("TooltipPanel", "panel", k.flat(S.tooltip.bg, 6, {"keep_flat": true, "border": 1, "border_color": S.tooltip.border, "mh": 7, "mv": 4, "shadow": 6, "shadow_color": Color(0, 0, 0, 0.12), "shadow_offset": Vector2(0, 2)}))
	k.co("TooltipLabel", "font_color", S.tooltip.font)
	k.co("TooltipLabel", "font_shadow_color", CLEAR)
	k.fs("TooltipLabel", "font_size", S.small_size)

	var mb := {"mh": 9, "mv": 3}
	k.st("MenuBar", "normal", k.empty(mb))
	k.st("MenuBar", "disabled", k.empty(mb))
	k.st("MenuBar", "hover", k.flat(ink(0.08), 5, mb))
	k.st("MenuBar", "pressed", k.flat(ink(0.13), 5, mb))
	k.co_many("MenuBar", ["font_color", "font_pressed_color", "font_hover_color", "font_focus_color", "font_hover_pressed_color"], S.text)
	k.co("MenuBar", "font_disabled_color", S.text_dis)
	k.cn("MenuBar", "h_separation", 2)


# --- Panels -----------------------------------------------------------------

func _panels() -> void:
	var group := k.flat(S.group, S.r_group, {"border": 1, "border_color": S.group_border})
	k.st("Panel", "panel", group)
	k.st("PanelContainer", "panel", group)

	k.variation("GroupBox", "PanelContainer")
	k.st("GroupBox", "panel", k.flat(S.group, S.r_group, {"border": 1, "border_color": S.group_border, "mh": S.group_pad_h, "mv": S.group_pad_v}))

	# Window made of parts: WindowFrame draws fill, border and shadow, then
	# either a ContentPanel fills it or a SidebarPanel + DetailPanel pair does.
	# On glass themes the sidebar is translucent: give it a GlassBackdrop and
	# it shows the blurred scene from behind the window.
	var rw: int = S.r_window
	k.variation("WindowFrame", "PanelContainer")
	k.st("WindowFrame", "panel", k.flat(S.get("frame_bg", S.bg), rw, {"border": 1, "border_color": S.window_border, "shadow": 44, "shadow_color": S.window_shadow, "shadow_offset": Vector2(0, 18)}))
	k.variation("ContentPanel", "PanelContainer")
	k.st("ContentPanel", "panel", k.flat(S.get("content_bg", S.bg), rw))
	# Opaque content layer for the lower part of a window, below its bars.
	k.variation("LayerPanel", "PanelContainer")
	k.st("LayerPanel", "panel", k.flat(S.get("layer", S.bg), 0, {"corners": [0, 0, rw, rw]}))
	var dt: Dictionary = S.detail
	k.variation("DetailPanel", "PanelContainer")
	k.st("DetailPanel", "panel", k.flat(dt.bg, 0, {"corners": dt.corners, "borders": dt.borders, "border_color": dt.border}))

	k.variation("WindowPanel", "PanelContainer")
	k.st("WindowPanel", "panel", k.flat(S.bg, S.r_window, {"border": 1, "border_color": S.window_border, "shadow": 44, "shadow_color": S.window_shadow, "shadow_offset": Vector2(0, 18)}))

	# Background for the contents of a plain Window (its viewport is opaque).
	# Plain window fill for an app that runs in a real OS window.
	k.variation("WindowBackground", "PanelContainer")
	k.st("WindowBackground", "panel", k.flat(S.bg, 0))

	k.variation("WindowBody", "PanelContainer")
	k.st("WindowBody", "panel", k.flat(S.bg, 0, {"corners": [0, 0, S.r_window, S.r_window], "mh": 16, "mt": 6, "mb": 16}))

	k.variation("SidebarPanel", "PanelContainer")
	k.st("SidebarPanel", "panel", k.flat(S.sidebar, 0, {"corners": [S.r_window, 0, 0, S.r_window], "borders": [0, 0, 1 if S.sidebar_border.a > 0.0 else 0, 0], "border_color": S.sidebar_border, "m": 10}))

	k.variation("ToolbarPanel", "PanelContainer")
	k.st("ToolbarPanel", "panel", k.flat(S.toolbar, 0, {"borders": [0, 0, 0, 1], "border_color": S.toolbar_border, "mh": 12, "mv": 9}))

	var gl: Dictionary = S.glass
	k.variation("GlassPanel", "PanelContainer")
	k.st("GlassPanel", "panel", k.flat(gl.bg, S.r_glass, {"border": 1, "border_color": gl.border, "shadow": gl.shadow_size, "shadow_color": gl.shadow, "shadow_offset": Vector2(0, 1), "mh": 4, "mv": 2, "capsule_h": ctl_h + 4.0}))

	# A clearer glass surface for bars floating over busy content.
	k.variation("GlassBar", "PanelContainer")
	k.st("GlassBar", "panel", k.flat(gl.clear, S.r_glass, {"border": 1, "border_color": gl.clear_border, "shadow": 12, "shadow_color": gl.shadow, "shadow_offset": Vector2(0, 4), "mh": 4, "mv": 2, "capsule_h": ctl_h + 12.0}))

	k.variation("SearchBox", "PanelContainer")
	var so := {"border": 1, "border_color": S.search.border, "mh": 9, "mv": S.pad_v}
	if S.search.shadow.a > 0.0:
		so.merge({"shadow": 3, "shadow_color": S.search.shadow, "shadow_offset": Vector2(0, 1)})
	k.st("SearchBox", "panel", k.flat(S.search.bg, S.r_search, so))

	k.st("HSeparator", "separator", k.line(S.sep, 1))
	k.st("VSeparator", "separator", k.line(S.sep, 1, true))
	k.cn("HSeparator", "separation", 1)
	k.cn("VSeparator", "separation", 1)

	var blank := k.svg("", 1, 1)
	for t in ["SplitContainer", "HSplitContainer", "VSplitContainer"]:
		k.cn(t, "separation", 1)
		k.cn(t, "minimum_grab_thickness", 8)
		k.cn(t, "autohide", 1)
		k.st(t, "split_bar_background", k.flat(S.sep, 0))
	for i in ["h_grabber", "v_grabber", "h_touch_dragger", "v_touch_dragger"]:
		k.ic("SplitContainer", i, blank)
	for t in ["HSplitContainer", "VSplitContainer"]:
		k.ic(t, "grabber", blank)
		k.ic(t, "touch_dragger", blank)

	var fo := {"mh": 10, "mv": 7}
	k.st("FoldableContainer", "title_panel", k.flat(S.group, S.r_group, fo.merged({"corners": [S.r_group, S.r_group, 0, 0], "border": 1, "border_color": S.group_border})))
	k.st("FoldableContainer", "title_hover_panel", k.flat(S.group.blend(ink(0.04)), S.r_group, fo.merged({"corners": [S.r_group, S.r_group, 0, 0], "border": 1, "border_color": S.group_border})))
	k.st("FoldableContainer", "title_collapsed_panel", k.flat(S.group, S.r_group, fo.merged({"border": 1, "border_color": S.group_border})))
	k.st("FoldableContainer", "title_collapsed_hover_panel", k.flat(S.group.blend(ink(0.04)), S.r_group, fo.merged({"border": 1, "border_color": S.group_border})))
	k.st("FoldableContainer", "panel", k.flat(S.group, S.r_group, {"corners": [0, 0, S.r_group, S.r_group], "borders": [1, 0, 1, 1], "border_color": S.group_border, "m": 12}))
	k.st("FoldableContainer", "focus", k.empty())
	k.co_many("FoldableContainer", ["font_color", "hover_font_color", "collapsed_font_color"], S.text)
	k.fn("FoldableContainer", "font", medium)
	k.cn("FoldableContainer", "h_separation", 6)
	k.ic("FoldableContainer", "expanded_arrow", g("chevron_down", S.text2, 12, 2.0))
	k.ic("FoldableContainer", "expanded_arrow_mirrored", g("chevron_down", S.text2, 12, 2.0))
	k.ic("FoldableContainer", "folded_arrow", g("chevron_right", S.text2, 12, 2.0))
	k.ic("FoldableContainer", "folded_arrow_mirrored", g("chevron_left", S.text2, 12, 2.0))


# --- Windows & dialogs ------------------------------------------------------

func _windows() -> void:
	var th: int = S.title_h
	var o := {"border": 1, "border_color": S.window_border, "shadow": 20, "shadow_color": Color(S.window_shadow, S.window_shadow.a * 0.8), "shadow_offset": Vector2(0, 6), "expands": [1, th, 1, 1]}
	k.st("Window", "embedded_border", k.flat(S.bg, S.r_window, o))
	var o2 := o.duplicate()
	o2.shadow = 14
	o2.shadow_offset = Vector2(0, 4)
	o2.shadow_color = Color(S.window_shadow, S.window_shadow.a * 0.5)
	k.st("Window", "embedded_unfocused_border", k.flat(S.bg, S.r_window, o2))
	k.co("Window", "title_color", S.text)
	k.fn("Window", "title_font", bold)
	k.fs("Window", "title_font_size", S.font_size)
	k.cn("Window", "title_height", th)
	k.cn("Window", "resize_margin", 5)
	k.cn("Window", "close_h_offset", 14 + (th - 14) / 2)
	k.cn("Window", "close_v_offset", 14 + (th - 14) / 2)
	var close := '<circle cx="7" cy="7" r="7" %s/><path d="M4.4 4.4l5.2 5.2M9.6 4.4l-5.2 5.2" fill="none" %s stroke-width="1.4" stroke-linecap="round"/>'
	if S.style == "fluent":
		close = '<circle cx="7" cy="7" r="7" %s/><path d="M2.5 2.5l9 9M11.5 2.5l-9 9" fill="none" %s stroke-width="1" stroke-linecap="round"/>'
		k.ic("Window", "close", k.svg(close % [k.fill(CLEAR), k.stroke(S.text)], 14, 14))
		k.ic("Window", "close_pressed", k.svg(close % [k.fill(CLEAR), k.stroke(S.text2)], 14, 14))
		return _dialogs()
	k.ic("Window", "close", k.svg(close % [k.fill(ink(0.08)), k.stroke(S.text2)], 14, 14))
	k.ic("Window", "close_pressed", k.svg(close % [k.fill(ink(0.18)), k.stroke(S.text)], 14, 14))
	_dialogs()


func _dialogs() -> void:
	var body := k.flat(S.bg, 0, {"corners": [0, 0, S.r_window, S.r_window], "mh": 18, "mt": 6, "mb": 16})
	k.st("AcceptDialog", "panel", body)
	k.cn("AcceptDialog", "buttons_separation", 10)

	# File dialog glyphs. Folder/file are white because they get tinted.
	var fd := {
		"parent_folder": "arrow_up", "back_folder": "chevron_left", "forward_folder": "chevron_right",
		"reload": "reload", "favorite": "star", "toggle_hidden": "eye", "toggle_filename_filter": "search",
		"thumbnail_mode": "grid", "list_mode": "list", "create_folder": "new_folder", "sort": "sort",
		"favorite_up": "arrow_up", "favorite_down": "arrow_down", "load": "folder", "save": "download",
		"clear": "close", "menu_copy_path": "copy", "menu_delete": "trash", "menu_new_folder": "new_folder",
		"menu_refresh": "reload", "menu_show_in_file_manager": "folder", "menu_open_bundle": "folder",
	}
	for i in fd:
		k.ic("FileDialog", i, g(fd[i], S.text))
	k.ic("FileDialog", "folder", g("folder", Color.WHITE))
	k.ic("FileDialog", "file", g("file", Color.WHITE))
	k.ic("FileDialog", "folder_thumbnail", g("folder", Color.WHITE, 64, 0.8))
	k.ic("FileDialog", "file_thumbnail", g("file", Color.WHITE, 64, 0.8))
	k.co("FileDialog", "folder_icon_color", S.accent)
	k.co("FileDialog", "file_icon_color", S.text2)
	k.co("FileDialog", "file_disabled_color", S.text_dis)


func _misc() -> void:
	k.co("ColorPicker", "focused_not_editing_cursor_color", Color(S.accent, 0.4))
	k.st("ColorPicker", "sample_focus", focus_ring(4))
	var pick := {"draw_center": false, "border": 2, "border_color": S.focus_border}
	k.st("ColorPicker", "picker_focus_rectangle", k.flat(CLEAR, 2, pick))
	k.st("ColorPicker", "picker_focus_circle", k.flat(CLEAR, 200, pick))
	k.st("ColorPresetButton", "preset_focus", k.flat(CLEAR, 4, pick))
	k.ic("ColorPicker", "folded_arrow", g("chevron_right", S.text2, 12, 2.0))
	k.ic("ColorPicker", "expanded_arrow", g("chevron_down", S.text2, 12, 2.0))
	k.ic("ColorPicker", "menu_option", g("ellipsis", S.text, 16, 2.4))
	k.ic("ColorPicker", "add_preset", g("plus", S.text))
	k.ic("ColorPicker", "screen_picker", g("eyedropper", S.text))
	k.ic("ColorPicker", "color_copy", g("copy", S.text))
	k.ic("ColorPicker", "shape_circle", g("info", S.text))
	k.ic("ColorPicker", "shape_rect", g("grid", S.text))
	k.ic("ColorPicker", "shape_rect_wheel", g("sun", S.text))

	k.st("GraphEdit", "panel", k.flat(S.bg, 0))
	k.st("GraphEdit", "menu_panel", k.flat(S.glass.bg, S.r_field, {"border": 1, "border_color": S.glass.border, "m": 4}))
	k.co("GraphEdit", "connection_rim_color", CLEAR)
	k.co("GraphEdit", "grid_minor", ink(0.04))
	k.co("GraphEdit", "grid_major", ink(0.09))
	k.co("GraphEdit", "selection_fill", Color(S.accent, 0.15))
	k.co("GraphEdit", "selection_stroke", Color(S.accent, 0.7))
	var gn := {"border": 1, "border_color": S.field.border}
	k.st("GraphNode", "panel", k.flat(S.field.bg, S.r_field, gn.merged({"corners": [0, 0, S.r_field, S.r_field], "m": 10})))
	k.st("GraphNode", "panel_selected", k.flat(S.field.bg, S.r_field, {"corners": [0, 0, S.r_field, S.r_field], "m": 10, "border": 1, "border_color": S.accent}))
	k.st("GraphNode", "titlebar", k.flat(S.group.blend(ink(0.05)), S.r_field, gn.merged({"corners": [S.r_field, S.r_field, 0, 0], "mh": 10, "mv": 5})))
	# Tinted, not filled: the title's colour can't change with selection, so
	# it has to read on both.
	k.st("GraphNode", "titlebar_selected", k.flat(S.field.bg.blend(Color(S.accent, 0.28)), S.r_field, {"corners": [S.r_field, S.r_field, 0, 0], "mh": 10, "mv": 5, "border": 1, "border_color": S.accent}))
	k.st("GraphNode", "panel_focus", k.flat(CLEAR, S.r_field, {"draw_center": false, "border": 2, "border_color": S.focus_border}))
	k.st_many("GraphNode", ["slot", "slot_selected"], k.empty())
	k.co("GraphNode", "resizer_color", S.text3)
	k.st("GraphEdit", "panel_focus", k.empty())
	k.co("GraphEdit", "activity", S.accent)
	for pair in [["zoom_out", "minus"], ["zoom_in", "plus"], ["zoom_reset", "search"], ["grid_toggle", "grid"], ["minimap_toggle", "sidebar"], ["snapping_toggle", "pin"], ["layout", "list"]]:
		k.ic("GraphEdit", pair[0], g(pair[1], S.text))
	# A frame around a group of nodes.
	k.st("GraphFrame", "panel", k.flat(ink(0.04), S.r_field, gn.merged({"corners": [0, 0, S.r_field, S.r_field], "m": 10})))
	k.st("GraphFrame", "panel_selected", k.flat(Color(S.accent, 0.08), S.r_field, {"corners": [0, 0, S.r_field, S.r_field], "m": 10, "border": 1, "border_color": S.accent}))
	k.st("GraphFrame", "titlebar", k.flat(ink(0.08), S.r_field, gn.merged({"corners": [S.r_field, S.r_field, 0, 0], "mh": 10, "mv": 5})))
	k.st("GraphFrame", "titlebar_selected", k.flat(Color(S.accent, 0.28), S.r_field, {"corners": [S.r_field, S.r_field, 0, 0], "mh": 10, "mv": 5, "border": 1, "border_color": S.accent}))
	k.co("GraphFrame", "resizer_color", S.text3)
	k.co("GraphFrameTitleLabel", "font_color", S.text)
	k.co("GraphFrameTitleLabel", "font_shadow_color", CLEAR)
	k.fn("GraphFrameTitleLabel", "font", medium)
	k.st("GraphEditMinimap", "panel", k.flat(S.menu.bg, S.r_field, {"border": 1, "border_color": S.field.border, "m": 4}))
	k.st("GraphEditMinimap", "camera", k.flat(Color(S.accent, 0.16), 2, {"border": 1, "border_color": S.accent}))
	k.st("GraphEditMinimap", "node", k.flat(ink(0.32), 2))
	k.co("GraphEditMinimap", "resizer_color", S.text3)
	k.co("GraphNodeTitleLabel", "font_color", S.text)
	k.co("GraphNodeTitleLabel", "font_shadow_color", CLEAR)
	k.fn("GraphNodeTitleLabel", "font", medium)


func _icon_library() -> void:
	for name in GLYPHS:
		k.ic("Icons", name, g(name, S.text))
		k.ic("IconsSecondary", name, g(name, S.text2))
		k.ic("IconsAccent", name, g(name, S.accent))
		k.ic("IconsOnAccent", name, g(name, S.on_accent))
