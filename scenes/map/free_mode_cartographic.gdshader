shader_type canvas_item;

// Shader Cartográfico do Modo Livre (40 Nações + Pacote A + Pacote B v1.3):
// - map_fx_quality == 0 (ultra_light / eco): cor, relevo e dono do ponto, sem efeitos.
// - map_fx_quality == 1 (balanced): soma a profundidade do mar, com ondas e brilho.
// - map_fx_quality >= 2 (high / ultra): relevo com o dobro da definição, cáusticas costeiras, atmosfera e Color Grading.
#include "res://scenes/map/map_regions.gdshaderinc"
#include "res://scenes/map/map_terrain.gdshaderinc"
#include "res://scenes/map/map_clouds.gdshaderinc"
#include "res://scenes/map/map_near.gdshaderinc"

uniform int map_fx_quality = 1;
uniform vec3 light_dir = vec3(-0.62, -0.58, 0.53);

// Pacote B (v1.3)
uniform int era_grade_id = 3;
uniform float color_grade_strength = 0.0;
uniform float caustics_strength = 0.0;
uniform float scatter_strength = 0.0;

uniform vec4 country_colors[41];
uniform float country_war[41];
uniform int selected_index = 0;
uniform int player_index = 0;

// GEO-5 (v1.4): Fronteiras Dinamicas Bidirecionais com Linha de Frente Luminosa
uniform int active_war_count = 0;
uniform vec4 active_war_meta[8];
uniform vec4 active_war_dir[8];
uniform vec4 active_war_att_span[8];
uniform vec4 active_war_att_color[8];
uniform vec4 active_war_def_color[8];

uniform vec4 era_ocean_tint : source_color = vec4(0.068, 0.108, 0.156, 1.0);
uniform vec4 era_light_tint : source_color = vec4(0.860, 0.910, 0.980, 1.0);
uniform vec4 accent_color : source_color = vec4(0.878, 0.682, 0.290, 1.0);
uniform vec4 danger_color : source_color = vec4(0.980, 0.502, 0.502, 1.0);
uniform float pulse_phase = 0.0;

bool is_in_conflict(int cid) {
	if (cid < 1 || cid > 40) {
		return false;
	}
	return country_war[cid] > 0.5;
}

vec3 shade_ocean_fx(vec2 uv, vec3 base_rgb, vec3 l_dir, float relief) {
	float bathy = texture(depth_tex, uv).r;
	float water_rough = 0.20 + bathy * 0.16 + abs(uv.y - 0.58) * 0.08;

	vec3 shelf_col = mix(era_ocean_tint.rgb * 1.85, vec3(0.13, 0.38, 0.54), 0.54);
	vec3 mid_col = mix(base_rgb * 0.90, mix(era_ocean_tint.rgb * 1.45, vec3(0.095, 0.235, 0.375), 0.58), 0.78);
	vec3 abyss_col = mix(era_ocean_tint.rgb * 1.05, vec3(0.058, 0.148, 0.255), 0.62);

	float shelf_t = smoothstep(0.0, 0.38, bathy);
	float abyss_t = smoothstep(0.38, 0.95, bathy);
	vec3 col = mix(shelf_col, mid_col, shelf_t);
	col = mix(col, abyss_col, abyss_t);
	col *= 1.0 + relief * 0.42; // montanhas, fossas e taludes do fundo do mar

	float shallow_mask = 1.0 - smoothstep(0.0, 0.32, bathy);
	float coast_lift = (1.0 - smoothstep(0.0, 0.22, bathy)) * 0.082;
	col += vec3(0.08, 0.24, 0.34) * coast_lift;
	if (scatter_strength > 0.01) {
		col += vec3(0.05, 0.24, 0.32) * shallow_mask * 0.11 * scatter_strength;
	}

	vec2 p = uv * vec2(2048.0, 1024.0) * 0.055;
	float phase1 = dot(p, vec2(0.84, 0.54)) + pulse_phase * 0.62;
	float phase2 = dot(p, vec2(-0.46, 0.89)) * 1.37 - pulse_phase * 0.48;
	float w1 = sin(phase1);
	float w2 = sin(phase2);
	float c1 = cos(phase1);
	float c2 = cos(phase2);
	float wave_dx = 0.082 * c1 - 0.058 * c2;
	float wave_dy = 0.052 * c1 + 0.072 * c2;
	vec3 wn = normalize(vec3(wave_dx, wave_dy, 1.0));

	vec3 half_vec = normalize(l_dir + vec3(0.0, 0.0, 1.0));
	float ndoth = clamp(dot(wn, half_vec), 0.0, 1.0);
	float spec_pow = mix(36.0, 14.0, water_rough);
	float glint_strength = (map_fx_quality >= 2) ? 0.30 : 0.22;
	float glint = pow(ndoth, spec_pow) * mix(glint_strength, glint_strength * 0.56, water_rough);
	float shimmer = (w1 * 0.55 + w2 * 0.45) * ((map_fx_quality >= 2) ? 0.036 : 0.026);

	float caustics = 0.0;
	if (caustics_strength > 0.01 && shallow_mask > 0.01) {
		vec2 cp = uv * vec2(2048.0, 1024.0) * 0.16;
		cp += vec2(sin(cp.y * 0.58 + pulse_phase * 0.45), cos(cp.x * 0.62 - pulse_phase * 0.38)) * 0.85;
		float ca1 = sin(cp.x * 1.15 + cp.y * 0.72 + pulse_phase * 0.78);
		float ca2 = sin(-cp.x * 0.78 + cp.y * 1.28 - pulse_phase * 0.65);
		float ca3 = sin((cp.x - cp.y) * 0.92 + pulse_phase * 0.52);
		float net = 1.0 - abs(ca1 + ca2 + ca3 * 0.65) * 0.38;
		caustics = pow(clamp(net, 0.0, 1.0), 4.5) * shallow_mask * 0.068 * caustics_strength;
	}

	col += era_light_tint.rgb * (glint + caustics) + vec3(0.06, 0.14, 0.22) * shimmer;
	return col;
}

vec3 apply_modern_color_grade(vec3 c) {
	if (color_grade_strength <= 0.005) {
		return c;
	}
	float lum = dot(c, vec3(0.299, 0.587, 0.114));
	vec3 shadows = c * vec3(0.92, 0.98, 1.06);
	vec3 highlights = c * vec3(0.98, 1.03, 1.07);
	vec3 graded = mix(shadows, highlights, smoothstep(0.15, 0.75, lum));
	return mix(c, clamp(graded, vec3(0.0), vec3(1.0)), color_grade_strength * 0.50);
}

vec3 apply_bidirectional_frontlines(vec2 uv, int cid, vec3 col, float base_lum, float relief_fac, float px_iso) {
	if (active_war_count <= 0 || cid < 1 || cid > 40) {
		return col;
	}
	vec2 p_iso = vec2(uv.x * 2.0, uv.y);
	float pulse = 0.72 + 0.28 * sin(pulse_phase * 4.4);
	for (int i = 0; i < 8; i++) {
		if (i >= active_war_count) {
			break;
		}
		vec4 meta = active_war_meta[i];
		int att_cid = int(round(meta.x));
		int tgt_cid = int(round(meta.y));
		float prog = clamp(meta.z, -1.0, 1.0);
		if (cid != tgt_cid && cid != att_cid) {
			continue;
		}
		vec4 dir_span = active_war_dir[i];
		vec2 dir = dir_span.xy;
		vec2 perp = vec2(-dir.y, dir.x);
		float p_perp = dot(p_iso, perp);
		float wave_norm = sin(p_perp * 135.0 + pulse_phase * 0.85) * 0.032 + sin(p_perp * 275.0 - pulse_phase * 1.25) * 0.015;

		bool apply_here = false;
		vec3 invader_rgb = vec3(0.0);
		float span_min = 0.0;
		float span_max = 0.01;
		float s_proj = 0.0;
		float adv_frac = 0.0;
		vec3 glow_tint = vec3(1.0, 0.52, 0.18);

		if (cid == tgt_cid && prog >= -0.02) {
			apply_here = true;
			invader_rgb = active_war_att_color[i].rgb;
			span_min = dir_span.z;
			span_max = max(span_min + 0.004, dir_span.w);
			s_proj = dot(p_iso, dir);
			adv_frac = clamp(max(prog, 0.035), 0.035, 0.97);
			glow_tint = mix(vec3(1.0, 0.45, 0.14), invader_rgb * 1.35, 0.38);
		} else if (cid == att_cid && prog < -0.02) {
			apply_here = true;
			invader_rgb = active_war_def_color[i].rgb;
			vec4 att_span = active_war_att_span[i];
			span_min = att_span.x;
			span_max = max(span_min + 0.004, att_span.y);
			s_proj = dot(p_iso, -dir);
			adv_frac = clamp(-prog, 0.035, 0.97);
			glow_tint = mix(vec3(1.0, 0.24, 0.22), invader_rgb * 1.35, 0.35);
		}

		if (!apply_here) {
			continue;
		}

		float span_len = max(span_max - span_min, 0.004);
		float seed = active_war_att_span[i].z;
		// Mesma ondulação de BattlefrontGeometry.bulge: os tanques 3D seguem esta linha
		float bulge = (sin(p_perp * 47.0 + seed * 6.28) * 0.6 + sin(p_perp * 103.0 + seed * 11.0) * 0.4)
			* min(span_len * 0.10, 0.011) * smoothstep(0.0, 0.12, abs(prog));
		float front_s = mix(span_min, span_max, adv_frac) + bulge + wave_norm * min(span_len * 0.55, 0.024);
		// Ritmo de quem ocupa este território: positivo ganhando terreno, negativo perdendo
		float drive = active_war_att_span[i].w * (cid == tgt_cid ? 1.0 : -1.0);
		float signed_d = s_proj - front_s;
		float abs_d = abs(signed_d);

		float occ_mask = 1.0 - smoothstep(-0.0022, 0.0014, signed_d);
		if (occ_mask > 0.001) {
			vec3 occ_rgb = mix(invader_rgb, mix(vec3(dot(invader_rgb, vec3(0.299, 0.587, 0.114))), invader_rgb, 0.55) * 0.88, tone_strength);
			vec3 occ_col = occ_rgb * (0.86 + base_lum * 1.08) * relief_fac;
			float stripe = smoothstep(0.32, 0.68, sin(s_proj * 300.0 + abs(fract(p_perp * 16.0) - 0.5) * 7.0 - pulse_phase * 3.4 * drive) * 0.5 + 0.5);
			occ_col = mix(occ_col, occ_col * 1.18 + occ_rgb * 0.12, stripe * (0.16 + 0.22 * abs(drive)));
			// Terreno recém-tomado brilha atrás da linha enquanto a ocupação avança
			occ_col += invader_rgb * exp(signed_d * 60.0) * 0.45 * max(drive, 0.0) * pulse;
			col = mix(col, occ_col, occ_mask * (0.86 - 0.30 * tone_strength * smoothstep(5.0, 17.0, 1.0 / (px_iso * 1024.0))));
		}

		// Largura em pixels de tela: de perto a linha não vira uma faixa, de longe ela não some
		float halo = exp(-abs_d / clamp(0.0095, 3.0 * px_iso, 14.0 * px_iso)) * 0.72 * pulse;
		float core_w = clamp(0.0044, 1.6 * px_iso, 5.0 * px_iso);
		float core = smoothstep(core_w, core_w * 0.16, abs_d);
		float sparks = pow(0.5 + 0.5 * sin(p_perp * 380.0 + pulse_phase * 3.8 + float(i) * 1.7), 6.0) * smoothstep(core_w * 1.9, core_w * 0.2, abs_d);
		col = mix(col, glow_tint, clamp(halo * 0.72, 0.0, 0.82));
		col += glow_tint * halo * 0.42;
		col = mix(col, vec3(1.0, 0.96, 0.82), clamp(core * 0.92 + sparks * 0.45, 0.0, 1.0));
	}
	return col;
}

void fragment() {
	float px_iso = max(fwidth(UV.y), 0.00001); // tamanho de um pixel da tela, medido fora dos desvios
	vec4 base = texture(TEXTURE, UV);
	float px_per_map = 1.0 / (px_iso * 1024.0); // pixels de tela por pixel do mapa
	float border_d;
	float coast_d;
	int owner = sample_region(near_warp(UV, px_per_map), border_d, coast_d);

	bool is_ocean = owner == REGION_OCEAN;
	float relief = sample_relief(UV, dFdx(UV), dFdy(UV), px_per_map, map_fx_quality >= 2 && !is_ocean);
	if (is_ocean) {
		base.rgb = open_ocean(UV, px_iso);
	}
	int cid = owner <= 40 ? owner : 0;
	float base_lum = dot(base.rgb, vec3(0.299, 0.587, 0.114));
	float land_relief_fac = 1.0;

	vec3 col = base.rgb;
	if (map_fx_quality <= 0) {
		if (is_ocean) {
			col = mix(col, era_ocean_tint.rgb, 0.36) * (1.0 + relief * 0.42);
		} else if (cid >= 1 && cid <= 40) {
			vec3 owner_col = country_tone(country_colors[cid].rgb);
			vec3 shaded_owner = owner_col * (0.78 + base_lum * 1.32);
			col = mix(base.rgb, shaded_owner, 0.78);
		} else {
			col = mix(col, col * era_light_tint.rgb, 0.14);
		}
		if (!is_ocean) {
			float ridge_low = 0.0;
			land_relief_fac = land_relief_factor(relief, ridge_low);
			col *= land_relief_fac;
			col = near_land(col, base.rgb, UV, relief, coast_d, px_per_map, era_light_tint.rgb);
		} else {
			col = near_sea(col, UV, coast_d, px_per_map, pulse_phase, era_light_tint.rgb);
		}
	} else {
		vec3 l_dir = normalize(light_dir);
		if (is_ocean) {
			col = near_sea(shade_ocean_fx(UV, base.rgb, l_dir, relief), UV, coast_d, px_per_map, pulse_phase, era_light_tint.rgb);
		} else {
			float ridge_hi = 0.0;
			land_relief_fac = land_relief_factor(relief + micro_relief(UV, px_per_map, relief), ridge_hi);
			if (cid >= 1 && cid <= 40) {
				vec3 owner_col = country_colors[cid].rgb;
				owner_col = country_tone(owner_col);
			vec3 base_owner = owner_col * (0.82 + base_lum * 1.12);
				col = mix(base.rgb, base_owner, 0.80) * land_relief_fac;
				col += era_light_tint.rgb * ridge_hi * 0.080;
			} else {
				col = mix(base.rgb, base.rgb * era_light_tint.rgb, 0.14) * land_relief_fac;
				col += era_light_tint.rgb * ridge_hi * 0.060;
			}
			col = near_land(col, base.rgb, UV, relief, coast_d, px_per_map, era_light_tint.rgb);
		}
		if (scatter_strength > 0.01) {
			float polar_haze = smoothstep(0.36, 0.50, abs(UV.y - 0.5)) * 0.12 * scatter_strength;
			float sun_scatter = clamp(1.0 - length((UV - vec2(0.18, 0.22)) * vec2(1.2, 1.6)), 0.0, 1.0) * 0.042 * scatter_strength;
			col = mix(col, mix(era_ocean_tint.rgb * 1.38, vec3(0.42, 0.58, 0.74), 0.35), polar_haze);
			col += era_light_tint.rgb * sun_scatter;
		}
		col = apply_clouds(col, UV, pulse_phase, px_per_map, is_ocean, era_light_tint.rgb);
	}

	col = canvas_tone(col, 3); // antes das frentes e do contorno: vermelho e dourado ficam vivos
	float highlight = 0.0;
	// GEO-5: Fronteiras Dinamicas Bidirecionais (avanco/recuo proporcional ao progress)
	if (!is_ocean && cid >= 1 && cid <= 40 && active_war_count > 0) {
		col = apply_bidirectional_frontlines(UV, cid, col, base_lum, land_relief_fac, px_iso);
	}

	// Bordas internas, selecao e guerra sempre compostas apos relevo/oceano
	if (!is_ocean && cid >= 1 && cid <= 40) {
		highlight = near_outline(region_highlight(border_d * px_per_map, px_per_map), border_d, coast_d, px_per_map);
		if (is_in_conflict(cid)) {
			float pulse = 0.5 + 0.5 * sin(pulse_phase * 3.5);
			float interior_wash = (active_war_count > 0) ? (0.04 + 0.03 * pulse) : (0.12 + 0.08 * pulse);
			col = mix(col, danger_color.rgb, max(highlight * (0.72 + 0.22 * pulse), interior_wash));
		} else if (cid == selected_index) {
			col = mix(col, accent_color.rgb, highlight * 0.94);
		} else if (cid == player_index) {
			col = mix(col, accent_color.rgb, highlight * 0.70);
		} else {
			highlight = 0.0;
		}
	}

	vec3 border_col = mix(vec3(0.42, 0.52, 0.63), era_light_tint.rgb, 0.24);
	col = apply_region_lines(col, border_d, coast_d, px_per_map, border_col, highlight);

	if (map_fx_quality > 0) {
		col = apply_modern_color_grade(col);
	}

	COLOR = vec4(col, 1.0);
}
