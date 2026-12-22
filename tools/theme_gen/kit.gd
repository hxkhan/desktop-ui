extends RefCounted
## Small helper layer over Theme used by the theme generators.
## Keeps style box / icon construction terse and de-duplicates SVG textures.

var theme := Theme.new()
## Height used for capsule shapes (radius >= 50) that are drawn as textures.
var capsule_h := 28.0
var _tex_cache := {}


# --- Theme item setters -----------------------------------------------------

func st(type: StringName, item: StringName, sb: StyleBox) -> void:
	theme.set_stylebox(item, type, sb)


func ic(type: StringName, item: StringName, tex: Texture2D) -> void:
	theme.set_icon(item, type, tex)


func co(type: StringName, item: StringName, c: Color) -> void:
	theme.set_color(item, type, c)


func cn(type: StringName, item: StringName, v: int) -> void:
	theme.set_constant(item, type, v)


func fs(type: StringName, item: StringName, v: int) -> void:
	theme.set_font_size(item, type, v)


func fn(type: StringName, item: StringName, f: Font) -> void:
	theme.set_font(item, type, f)


func variation(type: StringName, base: StringName) -> void:
	theme.set_type_variation(type, base)


## Sets the same value for several items of one type.
func co_many(type: StringName, items: Array, c: Color) -> void:
	for i in items:
		co(type, i, c)


func st_many(type: StringName, items: Array, sb: StyleBox) -> void:
	for i in items:
		st(type, i, sb)


# --- Style boxes ------------------------------------------------------------

## Options: border (int) or borders [l,t,r,b], border_color, mh/mv or ml/mt/mr/mb
## (content margins), corners [tl,tr,br,bl], shadow (size), shadow_color,
## shadow_offset, expand (all sides) or expands [l,t,r,b], draw_center,
## capsule_h (height of a capsule shape), keep_flat (never a texture; drops
## the border).
##
## A rounded shape with a hairline border is returned as a vector nine-patch
## (see _vector_box): StyleBoxFlat draws such borders as sub-pixel geometry
## that breaks up along curves unless 2D MSAA is on.
func flat(bg: Color, radius: int = 0, o: Dictionary = {}) -> StyleBox:
	if _needs_vector(radius, o):
		return _vector_box(bg, radius, o)
	if (o.has("border") or o.has("borders")) and not _has_border(o):
		# An invisible border is still drawn, and its anti-aliasing leaves a
		# dark fringe on the curves of a light shape. Keep only its width, as
		# the content margin a border would have given.
		o = o.duplicate()
		var width: int = o.get("border", 0)
		o.erase("border")
		o.erase("borders")
		if width > 0 and not o.has("m"):
			o["m"] = width
	var detail := 8
	if o.get("keep_flat", false) and _has_border(o) and (radius > 0 or o.has("corners")):
		# Popup panels must stay a StyleBoxFlat: Godot reads its shadow to pad
		# the popup window and make it transparent. Its hairline border holds
		# together only with many corner segments and a colour pre-blended
		# with the fill (a translucent ring would show the scene behind).
		# Even then the shadow leaks through the seams on the curves, which
		# shows as dark specks on a light panel, so only a border lighter
		# than the fill is kept; light panels rely on their shadow.
		o = o.duplicate()
		var edge: Color = bg.blend(o.border_color)
		if edge.get_luminance() > bg.get_luminance():
			o.border_color = edge
			detail = 20
		else:
			o.erase("border")
			o.erase("borders")
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.set_corner_radius_all(radius)
	if o.has("corners"):
		sb.corner_radius_top_left = o.corners[0]
		sb.corner_radius_top_right = o.corners[1]
		sb.corner_radius_bottom_right = o.corners[2]
		sb.corner_radius_bottom_left = o.corners[3]
	sb.corner_detail = detail if radius > 0 or o.has("corners") else 1
	sb.anti_aliasing = true
	if o.has("border"):
		sb.set_border_width_all(o.border)
	if o.has("borders"):
		sb.border_width_left = o.borders[0]
		sb.border_width_top = o.borders[1]
		sb.border_width_right = o.borders[2]
		sb.border_width_bottom = o.borders[3]
	if o.has("border_color"):
		sb.border_color = o.border_color
	_margins(sb, o)
	if o.has("shadow"):
		sb.shadow_size = o.shadow
		sb.shadow_color = o.get("shadow_color", Color(0, 0, 0, 0.2))
		sb.shadow_offset = o.get("shadow_offset", Vector2.ZERO)
	if o.has("expand"):
		sb.set_expand_margin_all(o.expand)
	if o.has("expands"):
		sb.expand_margin_left = o.expands[0]
		sb.expand_margin_top = o.expands[1]
		sb.expand_margin_right = o.expands[2]
		sb.expand_margin_bottom = o.expands[3]
	if o.has("draw_center"):
		sb.draw_center = o.draw_center
	return sb


func _has_border(o: Dictionary) -> bool:
	if o.get("border_color", Color.BLACK).a <= 0.0:
		return false
	if o.get("border", 0) > 0:
		return true
	if o.has("borders"):
		for b in o.borders:
			if b > 0:
				return true
	return false


func _needs_vector(radius: int, o: Dictionary) -> bool:
	if o.get("keep_flat", false) or not o.get("draw_center", true) or not _has_border(o):
		return false
	if o.has("corners"):
		for c in o.corners:
			if c > 0:
				return true
		return false
	return radius > 0


## Rounded box with border and optional shadow, rasterised from SVG and
## stretched as a nine-patch. Corner radii are fixed, so a capsule is sized
## for `capsule_h` and becomes a rounded rectangle on taller controls.
func _vector_box(bg: Color, radius: int, o: Dictionary) -> StyleBoxTexture:
	var radii: Array = []
	if o.has("corners"):
		radii = o.corners.duplicate()
	else:
		var r := float(radius)
		if radius >= 50:
			r = floorf(float(o.get("capsule_h", capsule_h)) / 2.0)
		radii = [r, r, r, r]
	var sides: Array = [1, 1, 1, 1]
	var bw := float(o.get("border", 1))
	if o.has("borders") and not o.has("border"):
		sides = o.borders
		bw = 1.0
	var all_sides: bool = sides[0] > 0 and sides[1] > 0 and sides[2] > 0 and sides[3] > 0
	var bc: Color = o.get("border_color", Color.BLACK)

	var big := 0.0
	for r in radii:
		big = maxf(big, r)
	big = maxf(big, bw + 1.0)
	var sh := float(o.get("shadow", 0))
	var off: Vector2 = o.get("shadow_offset", Vector2.ZERO)
	var pad := ceilf(sh + maxf(absf(off.x), absf(off.y))) if sh > 0.0 else 0.0
	var core := big * 2.0 + 4.0
	var size := core + pad * 2.0
	var box := Rect2(pad, pad, core, core)

	var body := ""
	if sh > 0.0:
		# Stacked translucent outlines approximate a soft shadow, masked so it
		# never shows through a translucent fill.
		var sc: Color = o.get("shadow_color", Color(0, 0, 0, 0.2))
		var n := clampi(int(ceil(sh / 2.0)), 3, 16)
		var a := 1.0 - pow(1.0 - sc.a, 1.0 / n)
		var layers := ""
		for i in n:
			var e := sh * float(i + 1) / n
			var rr: Array = radii.map(func(r: float) -> float: return r + e)
			var rect := Rect2(box.position + off, box.size).grow(e)
			layers += '<path d="%s" fill="#%s" fill-opacity="%s"/>' % [_round_path(rect, rr), sc.to_html(false), _n(a)]
		body += '<mask id="m"><rect width="%s" height="%s" fill="#fff"/><path d="%s" fill="#000"/></mask><g mask="url(#m)">%s</g>' % [_n(size), _n(size), _round_path(box, radii), layers]

	if all_sides:
		var inset := box.grow(-bw / 2.0)
		var rr: Array = radii.map(func(r: float) -> float: return maxf(r - bw / 2.0, 0.0))
		body += '<path d="%s" %s %s stroke-width="%s"/>' % [_round_path(inset, rr), fill(bg), stroke(bc), _n(bw)]
	else:
		body += '<path d="%s" %s/>' % [_round_path(box, radii), fill(bg)]
		body += '<path d="%s" fill="none" %s stroke-width="1"/>' % [_side_paths(box.grow(-0.5), radii, sides), stroke(bc)]

	var sb := StyleBoxTexture.new()
	sb.texture = svg(body, size, size)
	var tm := pad + big + 1.0
	for side in ["left", "top", "right", "bottom"]:
		sb.set("texture_margin_" + side, tm)
	var ex: Array = o.get("expands", [0, 0, 0, 0])
	if o.has("expand"):
		ex = [o.expand, o.expand, o.expand, o.expand]
	sb.expand_margin_left = pad + ex[0]
	sb.expand_margin_top = pad + ex[1]
	sb.expand_margin_right = pad + ex[2]
	sb.expand_margin_bottom = pad + ex[3]
	# Default content margins to the border width, as StyleBoxFlat does.
	sb.set_content_margin_all(bw if all_sides else 0.0)
	_margins(sb, o)
	# Read by GlassBackdrop, which cannot get radii from a texture.
	sb.set_meta("radii", radii)
	sb.set_meta("bg_alpha", bg.a)
	sb.set_meta("bg", bg)
	return sb


## SVG path of a rectangle with per-corner radii [tl, tr, br, bl].
func _round_path(r: Rect2, radii: Array) -> String:
	var x0 := r.position.x
	var y0 := r.position.y
	var x1 := r.end.x
	var y1 := r.end.y
	var tl: float = radii[0]
	var tr: float = radii[1]
	var br: float = radii[2]
	var bl: float = radii[3]
	var d := "M%s %s" % [_n(x0 + tl), _n(y0)]
	d += "L%s %s" % [_n(x1 - tr), _n(y0)]
	if tr > 0.0:
		d += "A%s %s 0 0 1 %s %s" % [_n(tr), _n(tr), _n(x1), _n(y0 + tr)]
	d += "L%s %s" % [_n(x1), _n(y1 - br)]
	if br > 0.0:
		d += "A%s %s 0 0 1 %s %s" % [_n(br), _n(br), _n(x1 - br), _n(y1)]
	d += "L%s %s" % [_n(x0 + bl), _n(y1)]
	if bl > 0.0:
		d += "A%s %s 0 0 1 %s %s" % [_n(bl), _n(bl), _n(x0), _n(y1 - bl)]
	d += "L%s %s" % [_n(x0), _n(y0 + tl)]
	if tl > 0.0:
		d += "A%s %s 0 0 1 %s %s" % [_n(tl), _n(tl), _n(x0 + tl), _n(y0)]
	return d + "Z"


## Open paths along the bordered sides [l, t, r, b], joined by corner arcs
## where two bordered sides meet.
func _side_paths(r: Rect2, radii: Array, sides: Array) -> String:
	var x0 := r.position.x
	var y0 := r.position.y
	var x1 := r.end.x
	var y1 := r.end.y
	var tl: float = maxf(radii[0] - 0.5, 0.0)
	var tr: float = maxf(radii[1] - 0.5, 0.0)
	var br: float = maxf(radii[2] - 0.5, 0.0)
	var bl: float = maxf(radii[3] - 0.5, 0.0)
	var l: bool = sides[0] > 0
	var t: bool = sides[1] > 0
	var rt: bool = sides[2] > 0
	var b: bool = sides[3] > 0
	var d := ""
	if t:
		d += "M%s %sL%s %s" % [_n(x0 + tl), _n(y0), _n(x1 - tr), _n(y0)]
	if t and rt and tr > 0.0:
		d += "M%s %sA%s %s 0 0 1 %s %s" % [_n(x1 - tr), _n(y0), _n(tr), _n(tr), _n(x1), _n(y0 + tr)]
	if rt:
		d += "M%s %sL%s %s" % [_n(x1), _n(y0 + tr), _n(x1), _n(y1 - br)]
	if rt and b and br > 0.0:
		d += "M%s %sA%s %s 0 0 1 %s %s" % [_n(x1), _n(y1 - br), _n(br), _n(br), _n(x1 - br), _n(y1)]
	if b:
		d += "M%s %sL%s %s" % [_n(x1 - br), _n(y1), _n(x0 + bl), _n(y1)]
	if b and l and bl > 0.0:
		d += "M%s %sA%s %s 0 0 1 %s %s" % [_n(x0 + bl), _n(y1), _n(bl), _n(bl), _n(x0), _n(y1 - bl)]
	if l:
		d += "M%s %sL%s %s" % [_n(x0), _n(y1 - bl), _n(x0), _n(y0 + tl)]
	if l and t and tl > 0.0:
		d += "M%s %sA%s %s 0 0 1 %s %s" % [_n(x0), _n(y0 + tl), _n(tl), _n(tl), _n(x0 + tl), _n(y0)]
	return d


## Nine-patch style box from an SVG body. `tm` = texture margins [l,t,r,b].
func nine(body: String, w: float, h: float, tm: Array, o: Dictionary = {}) -> StyleBoxTexture:
	var sb := StyleBoxTexture.new()
	sb.texture = svg(body, w, h)
	sb.texture_margin_left = tm[0]
	sb.texture_margin_top = tm[1]
	sb.texture_margin_right = tm[2]
	sb.texture_margin_bottom = tm[3]
	_margins(sb, o)
	return sb


func empty(o: Dictionary = {}) -> StyleBoxEmpty:
	var sb := StyleBoxEmpty.new()
	_margins(sb, o)
	return sb


func line(c: Color, thickness: int = 1, vertical: bool = false, grow: float = 0.0) -> StyleBoxLine:
	var sb := StyleBoxLine.new()
	sb.color = c
	sb.thickness = thickness
	sb.vertical = vertical
	sb.grow_begin = grow
	sb.grow_end = grow
	return sb


func _margins(sb: StyleBox, o: Dictionary) -> void:
	if o.has("m"):
		sb.set_content_margin_all(o.m)
	if o.has("mh"):
		sb.content_margin_left = o.mh
		sb.content_margin_right = o.mh
	if o.has("mv"):
		sb.content_margin_top = o.mv
		sb.content_margin_bottom = o.mv
	for pair in [["ml", "content_margin_left"], ["mt", "content_margin_top"], ["mr", "content_margin_right"], ["mb", "content_margin_bottom"]]:
		if o.has(pair[0]):
			sb.set(pair[1], o[pair[0]])


# --- SVG icons --------------------------------------------------------------

## Builds a resolution independent texture from an SVG body.
func svg(body: String, w: float, h: float, vb_w: float = -1.0, vb_h: float = -1.0) -> DPITexture:
	if vb_w < 0.0:
		vb_w = w
	if vb_h < 0.0:
		vb_h = h
	var src := '<svg xmlns="http://www.w3.org/2000/svg" width="%s" height="%s" viewBox="0 0 %s %s">%s</svg>' % [_n(w), _n(h), _n(vb_w), _n(vb_h), body]
	if _tex_cache.has(src):
		return _tex_cache[src]
	var tex := DPITexture.create_from_string(src)
	_tex_cache[src] = tex
	return tex


## A 16x16 line glyph drawn with the given colour, scaled to `size`.
func glyph(path_body: String, c: Color, size: float = 16.0, width: float = 1.5) -> DPITexture:
	var body := '<g fill="none" %s stroke-width="%s" stroke-linecap="round" stroke-linejoin="round">%s</g>' % [stroke(c), _n(width), path_body]
	return svg(body, size, size, 16, 16)


func fill(c: Color) -> String:
	return 'fill="#%s" fill-opacity="%s"' % [c.to_html(false), _n(c.a)]


func stroke(c: Color) -> String:
	return 'stroke="#%s" stroke-opacity="%s"' % [c.to_html(false), _n(c.a)]


func _n(v: float) -> String:
	return String.num(v, 3)
