// Nuvens procedurais do mapa (assets/map/cloud_layer.png) com sombra no chão e luz do sol a noroeste.
// Só aparecem de longe: ao aproximar, somem para não cobrir bases e tropas. Sobre a terra são mais finas,
// e fronteiras, seleção e frentes de guerra são desenhadas depois delas.
uniform sampler2D cloud_tex : filter_linear_mipmap, repeat_enable;
uniform float cloud_strength = 0.0;

vec3 apply_clouds(vec3 col, vec2 uv, float time, float px_per_map, bool is_ocean, vec3 sun_tint) {
	float fade = cloud_strength * (1.0 - smoothstep(2.4, 5.5, px_per_map));
	if (fade <= 0.01) {
		return col;
	}
	float lod = max(0.0, log2(0.75 / px_per_map));
	vec2 p = uv * vec2(3.0, 1.5) + vec2(-time * 0.0011, time * 0.00012);
	vec4 cloud = textureLod(cloud_tex, p, lod);
	float shadow = textureLod(cloud_tex, p - vec2(0.020, 0.024), lod + 1.0).r;
	float cover = fade * (is_ocean ? 0.48 : 0.24);
	col *= 1.0 - shadow * (1.0 - cloud.r) * fade * (is_ocean ? 0.34 : 0.26);
	// Beirada fina deixa a luz passar e fica mais quente; o miolo é branco-acinzentado
	vec3 lit = mix(vec3(0.42, 0.48, 0.56), mix(vec3(0.80, 0.85, 0.90), sun_tint, 0.35), cloud.g);
	return mix(col, lit, cloud.r * cover);
}
