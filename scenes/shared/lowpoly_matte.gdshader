shader_type spatial;
render_mode cull_back, diffuse_lambert, specular_schlick_ggx;

// Flat matte look shared by every model built with tools/blender/build_models.py.
// COLOR.rgb = paint with baked ambient occlusion, COLOR.a = nation colour mask,
// UV.x = surface kind (matte, glass, glow, metal).
uniform vec3 faction_color : source_color = vec3(0.25, 0.45, 0.75);

void fragment() {
	// The Compatibility renderer shades in display space, so the sRGB paint is used as it is.
	vec3 paint = COLOR.rgb;
	vec3 base = mix(paint, paint * faction_color, COLOR.a);
	ROUGHNESS = 0.86;
	SPECULAR = 0.18;
	if (UV.x > 0.75) {
		METALLIC = 0.35;
		ROUGHNESS = 0.42;
	} else if (UV.x > 0.5) {
		EMISSION = base;
		base = vec3(0.0);
	} else if (UV.x > 0.25) {
		ROUGHNESS = 0.16;
		SPECULAR = 0.7;
	}
	ALBEDO = base;
}
