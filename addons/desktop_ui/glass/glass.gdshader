shader_type canvas_item;
// Frosted glass: blurs and saturates whatever was drawn behind the node,
// masked to a rounded rectangle. Tint and border come from the panel on top.

uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap, repeat_disable;
uniform float blur : hint_range(0.0, 6.0) = 3.5;
uniform float saturation : hint_range(0.0, 3.0) = 1.6;
uniform float brightness : hint_range(0.5, 1.5) = 1.0;
uniform vec2 rect_size = vec2(100.0);
// bottom-right, top-right, bottom-left, top-left
uniform vec4 radii = vec4(0.0);

float rounded_box(vec2 p, vec2 half_size, vec4 r) {
	r.xy = (p.x > 0.0) ? r.xy : r.zw;
	r.x = (p.y > 0.0) ? r.x : r.y;
	vec2 q = abs(p) - half_size + r.x;
	return min(max(q.x, q.y), 0.0) + length(max(q, 0.0)) - r.x;
}

void fragment() {
	vec2 step_uv = SCREEN_PIXEL_SIZE * exp2(blur) * 0.8;
	vec3 col = vec3(0.0);
	float total = 0.0;
	for (int x = -2; x <= 2; x++) {
		for (int y = -2; y <= 2; y++) {
			float w = exp(-float(x * x + y * y) * 0.35);
			col += textureLod(screen_tex, SCREEN_UV + vec2(float(x), float(y)) * step_uv, blur).rgb * w;
			total += w;
		}
	}
	col /= total;
	float luma = dot(col, vec3(0.299, 0.587, 0.114));
	col = mix(vec3(luma), col, saturation) * brightness;

	float d = rounded_box(UV * rect_size - rect_size * 0.5, rect_size * 0.5, radii);
	// Specular rim: a thin brighter edge, as on Liquid Glass.
	col += vec3(0.08) * smoothstep(-2.5, -0.5, d) * step(0.5, max(max(radii.x, radii.y), max(radii.z, radii.w)) - 20.0);
	COLOR = vec4(clamp(col, 0.0, 1.0), 1.0 - smoothstep(-0.75, 0.75, d));
}
