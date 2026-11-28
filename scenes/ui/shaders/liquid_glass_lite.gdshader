shader_type canvas_item;

// Shader Liquid Glass Analítico Zero-Copy (Ultra-Leve 2 GB RAM / Econômico 3–4 GB RAM):
// - ZERO hint_screen_texture, ZERO BackBufferCopy, ZERO glGenerateMipmap (evita tile-flush em GPUs TBDR Mali/Adreno/PowerVR).
// - Mantém 100% da estética Liquid Glass sem bordas rígidas: translucidez fumê calibrada,
//   profundidade ótica vertical, menisco luminoso superior de 3.5px e cáustica suave.

uniform int quality_level = 0;
uniform vec4 tint_color : source_color = vec4(0.09, 0.11, 0.15, 0.84);
uniform vec4 sheen_color : source_color = vec4(0.95, 0.90, 0.78, 0.16);
uniform float blur_radius = 0.0;
uniform float refraction_strength = 0.0;
uniform float frost_mix = 0.78;

varying vec2 local_pos;

void vertex() {
	local_pos = VERTEX;
}

void fragment() {
	vec4 base_px = COLOR;
	if (base_px.a < 0.45) {
		COLOR = base_px;
	} else {
		float y_px = max(local_pos.y, 0.0);
		// Profundidade vítrea suave: topo levemente mais iluminado, base ligeiramente mais densa
		float depth_grad = clamp(y_px * 0.0022, 0.0, 1.0);
		vec3 glass_body = mix(tint_color.rgb * 1.14, tint_color.rgb * 0.86, depth_grad);

		// Brilho especular líquido no topo + filete ótico de 3.5px (zero borda sólida rígida)
		float top_sheen = exp(-y_px * 0.045) * (sheen_color.a * 1.15);
		float top_meniscus = smoothstep(3.5, 0.0, y_px) * (sheen_color.a * 0.85);
		float caustic = (0.5 + 0.5 * sin(local_pos.x * 0.005 + y_px * 0.0035)) * (sheen_color.a * 0.14);

		vec3 final_rgb = glass_body + sheen_color.rgb * (top_sheen + top_meniscus + caustic);
		float mask_alpha = smoothstep(0.45, 0.72, base_px.a);
		COLOR = vec4(final_rgb, mask_alpha * clamp(tint_color.a + 0.18, 0.84, 0.96));
	}
}
