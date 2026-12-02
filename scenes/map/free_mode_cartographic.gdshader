shader_type canvas_item;

// Shader Cartográfico do Modo Livre (40 Nações + Posse Dinâmica por owner_id · Zero-Bloat 2-4 GB RAM):
// Reutiliza world_base.png e world_borders.png e lê apenas 3 texturas por pixel!
// Canal R codifica idx * 6 (1..40), G > 0.5 indica território ativo, B > 0.5 indica borda interna pré-assada.
uniform sampler2D id_tex : filter_nearest, repeat_disable;
uniform sampler2D border_tex : filter_linear_mipmap, repeat_disable;

uniform vec4 country_colors[41];
uniform float country_war[41];
uniform int selected_index = 0;
uniform int player_index = 0;

uniform vec4 era_ocean_tint : source_color = vec4(0.068, 0.108, 0.156, 1.0);
uniform vec4 era_light_tint : source_color = vec4(0.860, 0.910, 0.980, 1.0);
uniform vec4 accent_color : source_color = vec4(0.878, 0.682, 0.290, 1.0);
uniform vec4 danger_color : source_color = vec4(0.980, 0.502, 0.502, 1.0);
uniform float pulse_phase = 0.0;

int decode_free_mode_id(vec4 sample_id) {
	if (sample_id.g < 0.5) {
		return 0;
	}
	int idx = int(floor((sample_id.r * 255.0 + 3.0) / 6.0));
	if (idx < 1 || idx > 40) {
		return 0;
	}
	return idx;
}

bool is_in_conflict(int cid) {
	if (cid < 1 || cid > 40) {
		return false;
	}
	return country_war[cid] > 0.5;
}

void fragment() {
	vec4 base = texture(TEXTURE, UV);
	vec4 id_sample = texture(id_tex, UV);
	vec4 border_sample = texture(border_tex, UV);

	bool is_ocean = (id_sample.r < 0.02 && id_sample.g < 0.02 && id_sample.b < 0.02);
	int cid = decode_free_mode_id(id_sample);

	vec3 col = base.rgb;
	if (is_ocean) {
		col = mix(col, era_ocean_tint.rgb, 0.36);
	} else if (cid >= 1 && cid <= 40) {
		vec3 owner_col = country_colors[cid].rgb;
		float lum = dot(base.rgb, vec3(0.299, 0.587, 0.114));
		vec3 shaded_owner = owner_col * (0.78 + lum * 1.32);
		col = mix(base.rgb, shaded_owner, 0.78);

		bool is_inner_edge = (id_sample.b > 0.5);
		if (is_in_conflict(cid)) {
			float pulse = 0.5 + 0.5 * sin(pulse_phase * 3.5);
			col = mix(col, danger_color.rgb, is_inner_edge ? (0.72 + 0.22 * pulse) : (0.12 + 0.08 * pulse));
		} else if (cid == selected_index) {
			if (is_inner_edge) {
				col = mix(col, accent_color.rgb, 0.94);
			}
		} else if (cid == player_index) {
			if (is_inner_edge) {
				col = mix(col, accent_color.rgb, 0.70);
			}
		}
	} else {
		col = mix(col, col * era_light_tint.rgb, 0.14);
	}

	vec3 border_col = mix(vec3(0.42, 0.52, 0.63), era_light_tint.rgb, 0.24);
	col = mix(col, border_col, border_sample.a * 0.76);

	COLOR = vec4(col, 1.0);
}
