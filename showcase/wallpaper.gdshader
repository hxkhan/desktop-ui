shader_type canvas_item;
// Soft flowing gradient used behind the demo window.
uniform vec4 color_a : source_color = vec4(0.05, 0.25, 0.75, 1.0);
uniform vec4 color_b : source_color = vec4(0.25, 0.65, 0.95, 1.0);
uniform vec4 color_c : source_color = vec4(0.85, 0.93, 1.0, 1.0);
uniform vec4 color_d : source_color = vec4(0.02, 0.10, 0.40, 1.0);
uniform float flow = 1.0;

void fragment() {
	vec2 p = UV;
	p.x *= 1.6;
	float w1 = sin(p.x * 2.2 + p.y * 1.4 + 0.6) * 0.5 + 0.5;
	float w2 = sin(p.x * 1.3 - p.y * 3.1 + 2.0 + w1 * 1.5 * flow) * 0.5 + 0.5;
	float w3 = sin((p.x + p.y) * 2.6 + w2 * 2.5 * flow) * 0.5 + 0.5;
	vec3 col = mix(color_a.rgb, color_b.rgb, smoothstep(0.1, 0.9, w1));
	col = mix(col, color_d.rgb, smoothstep(0.35, 1.0, w2) * 0.75);
	col = mix(col, color_c.rgb, smoothstep(0.72, 1.0, w3) * 0.55);
	// Crisp-edged ribbons give glass something to blur.
	float ribbon = sin((p.x * 1.1 + p.y * 2.3 + w1 * 1.4) * 5.0);
	col = mix(col, col * 1.22 + 0.04, smoothstep(0.0, 0.03, ribbon) * 0.32 * flow);
	float streak = sin((p.x * 2.6 - p.y * 1.2 + w2 * 0.8) * 9.0);
	col = mix(col, color_c.rgb, smoothstep(0.93, 0.96, streak) * 0.22 * flow);
	COLOR = vec4(col, 1.0);
}
