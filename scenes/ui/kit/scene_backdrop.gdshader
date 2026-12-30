shader_type canvas_item;
// Fundo dos menus em um passo só: cena pronta, brilho que se move, degradês, corte diagonal e revelação do carregamento.

uniform vec2 size_px = vec2(1080.0, 2337.0);
uniform vec4 image_rect = vec4(0.0, 0.0, 1080.0, 2337.0);
uniform vec4 base_color : source_color = vec4(0.08, 0.04, 0.01, 1.0);
uniform float side_fade = 0.0;
uniform vec4 fade_color : source_color = vec4(0.08, 0.04, 0.01, 1.0);
uniform vec2 top_fade = vec2(-2.0, -1.0);
uniform vec2 bottom_fade = vec2(90000.0, 90001.0);
uniform float bottom_strength = 1.0;
uniform float top_strength = 1.0;
uniform vec4 veil_color : source_color = vec4(0.0, 0.0, 0.0, 0.0);
uniform vec4 glow_color : source_color = vec4(1.0, 0.69, 0.29, 0.0);
uniform vec4 glow_rect = vec4(0.0, 0.0, 800.0, 1100.0);
uniform float glow_travel = 277.0;
uniform float glow_period = 6.5;
uniform float glow_phase = 0.0;
uniform float cut_top = 0.0;
uniform float reveal = 1.0;
uniform vec4 clip_px = vec4(-1.0, -1.0, 90000.0, 90000.0);

void fragment() {
	vec2 p = UV * size_px;
	if (p.x < clip_px.x || p.y < clip_px.y || p.x > clip_px.z || p.y > clip_px.w) {
		discard;
	}
	vec2 iuv = (p - image_rect.xy) / image_rect.zw;
	vec3 col = base_color.rgb;
	// Em cena reduzida o relevo vizinho continua um pouco além da borda, espelhado, para nunca cortar o país.
	float spill = side_fade > 0.0 ? 0.06 : 0.0;
	if (iuv.x >= -spill && iuv.x <= 1.0 + spill && iuv.y >= 0.0 && iuv.y <= 1.0) {
		vec3 img = texture(TEXTURE, vec2(1.0 - abs(1.0 - abs(iuv.x)), iuv.y)).rgb;
		if (iuv.x > reveal) {
			img = vec3(dot(img, vec3(0.299, 0.587, 0.114)) * 0.34);
		}
		float edge = 1.0;
		if (side_fade > 0.0) {
			edge = smoothstep(-0.055, 0.03, iuv.x) * smoothstep(-0.055, 0.03, 1.0 - iuv.x) * smoothstep(0.0, side_fade * 0.5, iuv.y);
		}
		col = mix(col, img, edge);
	}
	col = mix(col, veil_color.rgb, veil_color.a);
	if (glow_color.a > 0.0) {
		float s = 0.5 - 0.5 * cos(3.14159265 * (TIME + glow_phase) / glow_period);
		vec2 c = glow_rect.xy + glow_rect.zw * 0.5 + vec2(mix(-glow_travel, glow_travel, s), 0.0);
		float g = max(0.0, 1.0 - length((p - c) / (glow_rect.zw * 0.5)));
		vec3 add = glow_color.rgb * g * glow_color.a * mix(0.5, 1.0, s);
		col = 1.0 - (1.0 - col) * (1.0 - add);
	}
	col = mix(col, fade_color.rgb, top_strength * (1.0 - smoothstep(top_fade.x, top_fade.y, p.y)));
	col = mix(col, fade_color.rgb, bottom_strength * smoothstep(bottom_fade.x, bottom_fade.y, p.y));
	float a = 1.0;
	if (cut_top > 0.0) {
		a = clamp(p.y - cut_top * (1.0 - UV.x) + 0.5, 0.0, 1.0);
	}
	COLOR = vec4(col, a * COLOR.a);
}
