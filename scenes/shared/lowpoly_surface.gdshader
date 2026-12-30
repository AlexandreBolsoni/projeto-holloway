shader_type spatial;
render_mode cull_back, diffuse_lambert, specular_schlick_ggx;

// Versão detalhada do lowpoly_matte para a oficina (níveis médio, alto e ultra): mesma pintura por vértice,
// mais mapa de normais, rugosidade e desgaste de assets/hangar/surface_detail.png.
// COLOR.rgb = pintura já com oclusão de ambiente, COLOR.a = área com a cor da nação,
// UV.x = tipo de superfície (fosco, vidro, luz, metal). As malhas não têm UV de textura: a imagem é
// projetada pelos três lados do modelo.
#include "res://scenes/shared/surface_detail.gdshaderinc"

uniform vec3 faction_color : source_color = vec3(0.25, 0.45, 0.75);
uniform bool vertex_painted = true; // falso para cilindros e caixas do próprio motor: usam só tint_color
uniform vec3 tint_color : source_color = vec3(1.0);
uniform float grain_contrast = 1.0; // quanto a sujeira fina varia a cor
uniform float paint_roughness = 0.60;
uniform float wear_amount = 0.75; // lascas e riscos que mostram o metal
uniform float grime_height = 0.0; // altura da poeira que sobe do chão; 0 = limpo
uniform float gloss_floor_y = -100.0; // piso abaixo desta altura vira epóxi polido
uniform sampler2D planar_tex : filter_linear, repeat_disable;
uniform float planar_mix = 0.0;

void fragment() {
	vec3 paint = vertex_painted ? COLOR.rgb : tint_color;
	vec3 base = mix(paint, paint * faction_color, vertex_painted ? COLOR.a : 0.0);
	float kind = vertex_painted ? UV.x : 0.0;
	vec3 n = normalize(local_normal);
	if (kind > 0.5 && kind < 0.75) {
		EMISSION = base;
		ALBEDO = vec3(0.0);
		ROUGHNESS = 1.0;
	} else if (kind > 0.25 && kind <= 0.5) {
		// Vidro: quase espelho, deixa o HDRI aparecer
		ALBEDO = base * 0.95;
		ROUGHNESS = 0.06;
		METALLIC = 0.12;
		SPECULAR = 0.9;
	} else {
		vec3 bent;
		vec2 detail = sample_surface(n, bent);
		NORMAL = normalize((VIEW_MATRIX * vec4(MODEL_NORMAL_MATRIX * bent, 0.0)).xyz);
		float grain = detail.x - 0.5;
		if (kind > 0.75) {
			METALLIC = 0.70;
			ROUGHNESS = clamp(0.40 + grain * 0.7, 0.12, 1.0);
			SPECULAR = 0.6;
			ALBEDO = base * (1.0 + grain * 0.25);
		} else if (gloss_floor_y > -99.0 && n.y > 0.9 && local_pos.y < gloss_floor_y) {
			float wet = clamp(0.36 + grain * 0.55, 0.14, 0.8);
			ALBEDO = base * (1.0 + grain * 0.30 * grain_contrast);
			ROUGHNESS = wet;
			SPECULAR = 0.55;
			if (planar_mix > 0.01) {
				vec4 refl = texture(planar_tex, vec2(SCREEN_UV.x, 1.0 - SCREEN_UV.y) + NORMAL.xy * 0.02);
				float facing = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0);
				EMISSION = refl.rgb * refl.a * planar_mix * (0.55 + facing * 1.3) * (1.0 - wet);
			}
		} else {
			// Lascas só na tinta: borracha e peças quase pretas continuam foscas
			float is_paint = smoothstep(0.05, 0.16, max(base.r, max(base.g, base.b)));
			float chip = detail.y * wear_amount * is_paint;
			float dust = grime_height > 0.0 ? (1.0 - smoothstep(0.0, grime_height, local_pos.y)) * clamp(0.55 + grain * 1.6, 0.0, 1.0) * 0.55 : 0.0;
			vec3 col = base * (1.0 + grain * 0.32 * grain_contrast);
			col = mix(col, vec3(0.50, 0.50, 0.47), chip * 0.72);
			col = mix(col, vec3(0.43, 0.36, 0.26), dust);
			ALBEDO = col;
			METALLIC = chip * 0.55;
			ROUGHNESS = clamp(mix(paint_roughness, 0.92, dust) + grain * 0.55 + (1.0 - is_paint) * 0.22 - chip * 0.20, 0.16, 1.0);
			SPECULAR = 0.42;
		}
	}
}
