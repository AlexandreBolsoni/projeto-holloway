shader_type canvas_item;

// Shader Liquid Glass Mobile (gl_compatibility — escalável de Mali-G52/2GB RAM até 120Hz):
// - quality_level = 0 (Econômico): 1 leitura mipmap + refração suave + brilho especular líquido
// - quality_level = 1 (Equilibrado): Blur Kawase 5-tap + refração de borda + highlight superior
// - quality_level = 2 (Alta/Ultra): Blur Kawase 9-tap + refração ótica completa + destaque prismático
// Usa local_pos (VERTEX) + SCREEN_UV para funcionar em 100% dos PanelContainer (StyleBoxFlat) e ColorRect,
// preservando cantos arredondados e sombras projetadas sem bordas rígidas!

uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform int quality_level = 1;
uniform vec4 tint_color : source_color = vec4(0.09, 0.11, 0.15, 0.72);
uniform vec4 sheen_color : source_color = vec4(0.95, 0.90, 0.78, 0.14);
uniform float blur_radius = 1.8;
uniform float refraction_strength = 0.0045;
uniform float frost_mix = 0.72;

varying vec2 local_pos;

void vertex() {
	local_pos = VERTEX;
}

void fragment() {
	vec4 base_px = COLOR;
	// Preserve soft drop-shadow outer fringe cleanly without distorting behind shadows
	if (base_px.a < 0.45) {
		COLOR = base_px;
	} else {
		// Smooth liquid lens refraction using screen-space curvature + subtle optical meniscus
		vec2 screen_centered = SCREEN_UV * 2.0 - vec2(1.0);
		float radial = clamp(dot(screen_centered, screen_centered) * 0.5, 0.0, 1.0);
		vec2 ripple = vec2(sin(local_pos.y * 0.012), cos(local_pos.x * 0.009)) * 0.35;
		vec2 refract_off = (screen_centered * radial + ripple) * refraction_strength;
		vec2 suv = clamp(SCREEN_UV + refract_off, vec2(0.002), vec2(0.998));

		vec2 px = SCREEN_PIXEL_SIZE * max(1.0, blur_radius * 2.4);
		vec3 glass_bg;

		if (quality_level <= 0) {
			// Eco mode: single fast bilinear fetch (ideal for Mali-G52 / PowerVR / low-RAM Android)
			glass_bg = textureLod(screen_tex, suv, 2.2).rgb;
		} else if (quality_level == 1) {
			// Balanced 60 FPS mode: 5-tap Kawase dual-diagonal blur
			vec3 c0 = textureLod(screen_tex, suv, 1.8).rgb;
			vec3 c1 = textureLod(screen_tex, clamp(suv + vec2( px.x,  px.y), vec2(0.002), vec2(0.998)), 1.8).rgb;
			vec3 c2 = textureLod(screen_tex, clamp(suv + vec2(-px.x,  px.y), vec2(0.002), vec2(0.998)), 1.8).rgb;
			vec3 c3 = textureLod(screen_tex, clamp(suv + vec2( px.x, -px.y), vec2(0.002), vec2(0.998)), 1.8).rgb;
			vec3 c4 = textureLod(screen_tex, clamp(suv + vec2(-px.x, -px.y), vec2(0.002), vec2(0.998)), 1.8).rgb;
			glass_bg = (c0 * 2.0 + c1 + c2 + c3 + c4) / 6.0;
		} else {
			// High / Ultra mode: 9-tap soft optical blur
			vec2 px2 = px * 1.65;
			vec3 c0 = textureLod(screen_tex, suv, 2.0).rgb;
			vec3 c1 = textureLod(screen_tex, clamp(suv + vec2( px.x,  px.y), vec2(0.002), vec2(0.998)), 2.0).rgb;
			vec3 c2 = textureLod(screen_tex, clamp(suv + vec2(-px.x,  px.y), vec2(0.002), vec2(0.998)), 2.0).rgb;
			vec3 c3 = textureLod(screen_tex, clamp(suv + vec2( px.x, -px.y), vec2(0.002), vec2(0.998)), 2.0).rgb;
			vec3 c4 = textureLod(screen_tex, clamp(suv + vec2(-px.x, -px.y), vec2(0.002), vec2(0.998)), 2.0).rgb;
			vec3 c5 = textureLod(screen_tex, clamp(suv + vec2( px2.x,  0.0), vec2(0.002), vec2(0.998)), 2.0).rgb;
			vec3 c6 = textureLod(screen_tex, clamp(suv + vec2(-px2.x,  0.0), vec2(0.002), vec2(0.998)), 2.0).rgb;
			vec3 c7 = textureLod(screen_tex, clamp(suv + vec2( 0.0,  px2.y), vec2(0.002), vec2(0.998)), 2.0).rgb;
			vec3 c8 = textureLod(screen_tex, clamp(suv + vec2( 0.0, -px2.y), vec2(0.002), vec2(0.998)), 2.0).rgb;
			glass_bg = (c0 * 2.0 + c1 + c2 + c3 + c4 + c5 + c6 + c7 + c8) / 10.0;
		}

		// Slight luminance boost to keep refracted map hues rich under dark smoked glass
		glass_bg = mix(glass_bg, glass_bg * 1.12, 0.35);

		// Combine refracted background with dark readable glass tint
		vec3 frosted = mix(glass_bg, tint_color.rgb, clamp(frost_mix, 0.45, 0.92));

		// Soft liquid specular sheen along top crest + 3.5px optical meniscus (works on StyleBoxFlat!)
		float y_px = max(local_pos.y, 0.0);
		float top_sheen = exp(-y_px * 0.042) * sheen_color.a;
		float top_meniscus = smoothstep(3.5, 0.0, y_px) * (sheen_color.a * 0.70);
		float caustic = (0.5 + 0.5 * sin(local_pos.x * 0.0055 + local_pos.y * 0.003)) * (sheen_color.a * 0.16);
		vec3 final_rgb = frosted + sheen_color.rgb * (top_sheen + top_meniscus + caustic);

		float mask_alpha = smoothstep(0.45, 0.72, base_px.a);
		COLOR = vec4(final_rgb, mask_alpha * clamp(tint_color.a + 0.24, 0.76, 0.98));
	}
}
