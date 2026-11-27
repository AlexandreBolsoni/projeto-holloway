shader_type canvas_item;

uniform sampler2D grad_tex : source_color, filter_linear, repeat_disable;
uniform vec2 rect_size = vec2(320.0, 20.0);
uniform float fill_ratio : hint_range(0.0, 1.0) = 0.5;
uniform float marker_ratio = -1.0;
uniform vec4 track_color : source_color = vec4(0.045, 0.055, 0.070, 0.78);
uniform vec4 border_color : source_color = vec4(1.0, 1.0, 1.0, 0.10);
uniform vec4 marker_color : source_color = vec4(1.0, 0.98, 0.92, 0.96);

void fragment() {
	vec2 sz = max(rect_size, vec2(8.0, 6.0));
	vec2 p = UV * sz;
	float r = sz.y * 0.5;

	// Anti-aliased SDF rounded capsule for outer track (zero corner distortion at any width)
	vec2 q_outer = vec2(clamp(p.x, r, max(r, sz.x - r)), r);
	float dist_outer = length(p - q_outer) - r;
	float outer_alpha = 1.0 - smoothstep(-0.85, 0.85, dist_outer);

	if (outer_alpha <= 0.002) {
		COLOR = vec4(0.0);
	} else {
		float rim = smoothstep(-1.8, -0.4, dist_outer);
		vec4 col = mix(track_color, vec4(border_color.rgb, 1.0), rim * border_color.a);

		// Continuous gradient fill with rounded tip, subtle overhead sheen & leading glow
		float clamped_fill = clamp(fill_ratio, 0.0, 1.0);
		if (clamped_fill > 0.004) {
			float fill_w = max(sz.y * 0.38, clamped_fill * sz.x);
			float rf = min(r, fill_w * 0.5);
			vec2 q_fill = vec2(clamp(p.x, rf, max(rf, fill_w - rf)), r);
			float dist_fill = length(p - q_fill) - rf;
			float fill_mask = 1.0 - smoothstep(-0.85, 0.85, dist_fill);

			float grad_u = clamp(p.x / max(1.0, fill_w), 0.0, 1.0);
			vec4 g_sample = texture(grad_tex, vec2(grad_u, 0.5));
			float sheen = smoothstep(0.56, 0.06, UV.y) * 0.13;
			float tip_glow = exp(-abs(p.x - fill_w) * 0.28) * 0.16;
			vec3 lit_rgb = clamp(g_sample.rgb + vec3(sheen + tip_glow), vec3(0.0), vec3(1.0));
			col = mix(col, vec4(lit_rgb, 1.0), fill_mask);
		}

		// Optional vertical luminous target/limit marker (e.g. 50% election majority or engineering limit)
		if (marker_ratio >= 0.0 && marker_ratio <= 1.0) {
			float mx = clamp(marker_ratio, 0.02, 0.98) * sz.x;
			float m_dist = abs(p.x - mx);
			float m_core = 1.0 - smoothstep(1.0, 2.2, m_dist);
			float m_halo = exp(-m_dist * 0.30) * 0.30;
			float m_strength = clamp(m_core + m_halo, 0.0, 1.0);
			col.rgb = mix(col.rgb, marker_color.rgb, m_strength * marker_color.a);
		}

		COLOR = vec4(col.rgb, col.a * outer_alpha);
	}
}
