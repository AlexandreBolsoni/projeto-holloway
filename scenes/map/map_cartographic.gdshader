shader_type canvas_item;

uniform sampler2D id_tex : filter_nearest, repeat_disable;
uniform sampler2D border_tex : filter_linear_mipmap, repeat_disable;

uniform vec4 country_colors[10];
uniform int selected_index = 0;
uniform int player_index = 0;
uniform int conflict_mask = 0;

uniform vec4 era_ocean_tint : source_color = vec4(0.075, 0.110, 0.149, 1.0);
uniform vec4 era_light_tint : source_color = vec4(1.0, 0.894, 0.710, 1.0);
uniform vec4 accent_color : source_color = vec4(0.878, 0.682, 0.290, 1.0);
uniform vec4 danger_color : source_color = vec4(0.980, 0.502, 0.502, 1.0);
uniform float pulse_phase = 0.0;

int decode_playable_id(vec4 sample_id) {
	if (sample_id.g < 0.5) {
		return 0;
	}
	int idx = int( floor((sample_id.r * 255.0 + 14.0) / 28.0) );
	if (idx < 1 || idx > 9) {
		return 0;
	}
	return idx;
}

void fragment() {
	vec4 base = texture(TEXTURE, UV);
	vec4 id_sample = texture(id_tex, UV);
	vec4 border_sample = texture(border_tex, UV);

	bool is_ocean = (id_sample.r < 0.02 && id_sample.g < 0.02 && id_sample.b < 0.02);
	int cid = decode_playable_id(id_sample);

	vec3 col = base.rgb;
	if (is_ocean) {
		col = mix(col, era_ocean_tint.rgb, 0.38);
	} else if (cid >= 1 && cid <= 9) {
		vec3 bloc_col = country_colors[cid].rgb;
		float lum = dot(base.rgb, vec3(0.299, 0.587, 0.114));
		vec3 shaded_bloc = bloc_col * (0.80 + lum * 1.35);
		col = mix(base.rgb, shaded_bloc, 0.76);

		// Crisp inner contour along playable border without covering country labels
		vec2 texel = vec2(1.0 / 2048.0, 1.0 / 1024.0) * 1.5;
		int n1 = decode_playable_id(texture(id_tex, UV + vec2(texel.x, 0.0)));
		int n2 = decode_playable_id(texture(id_tex, UV - vec2(texel.x, 0.0)));
		int n3 = decode_playable_id(texture(id_tex, UV + vec2(0.0, texel.y)));
		int n4 = decode_playable_id(texture(id_tex, UV - vec2(0.0, texel.y)));
		bool is_inner_edge = (n1 != cid || n2 != cid || n3 != cid || n4 != cid);

		bool in_conflict = ((conflict_mask & (1 << cid)) != 0);
		if (in_conflict) {
			float pulse = 0.5 + 0.5 * sin(pulse_phase * 3.5);
			col = mix(col, danger_color.rgb, is_inner_edge ? (0.68 + 0.25 * pulse) : (0.10 + 0.08 * pulse));
		} else if (cid == selected_index) {
			col = mix(col, accent_color.rgb, is_inner_edge ? 0.88 : 0.14);
		} else if (cid == player_index) {
			col = mix(col, accent_color.rgb, is_inner_edge ? 0.62 : 0.06);
		}
	} else {
		col = mix(col, col * era_light_tint.rgb, 0.15);
	}

	// 4K anti-aliased coastlines and borders
	vec3 border_col = mix(vec3(0.42, 0.52, 0.63), era_light_tint.rgb, 0.24);
	col = mix(col, border_col, border_sample.a * 0.76);

	COLOR = vec4(col, 1.0);
}
