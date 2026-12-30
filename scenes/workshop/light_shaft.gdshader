shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

// Raios de luz da porta do hangar. Volume de verdade não existe neste renderizador: são planos somados à
// imagem, com faixas de largura irregular que andam devagar, como poeira no ar.
uniform vec4 shaft_color : source_color = vec4(1.0, 0.9, 0.75, 1.0);
uniform float shaft_opacity = 0.55;

float band(float x) {
	return 0.5 + 0.5 * sin(x);
}

void fragment() {
	float layer = floor(UV.x / 3.0);
	vec2 uv = vec2(UV.x - layer * 3.0, UV.y);
	float t = TIME * 0.05;
	float x = uv.x * 9.0 + layer * 2.3;
	float streaks = band(x * 1.7 + t) * band(x * 2.9 - t * 1.7 + 1.0) * 0.8 + band(x * 0.8 + 2.0) * 0.35;
	float sides = smoothstep(0.0, 0.22, uv.x) * smoothstep(1.0, 0.78, uv.x);
	float fall = smoothstep(0.0, 0.12, uv.y) * pow(1.0 - uv.y, 1.4);
	ALBEDO = shaft_color.rgb;
	ALPHA = streaks * sides * fall * shaft_opacity;
}
