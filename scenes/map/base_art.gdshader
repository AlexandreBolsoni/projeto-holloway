shader_type canvas_item;
// Desenho das bases visto de cima. INSTANCE_CUSTOM = retângulo na folha da época (x, y, largura, altura).
uniform sampler2D sheet : filter_linear_mipmap, repeat_disable;
uniform float show = 0.0;
varying vec2 sheet_uv;

void vertex() {
	sheet_uv = INSTANCE_CUSTOM.xy + UV * INSTANCE_CUSTOM.zw;
}

void fragment() {
	vec4 c = texture(sheet, sheet_uv);
	COLOR = vec4(c.rgb, c.a * show);
}
