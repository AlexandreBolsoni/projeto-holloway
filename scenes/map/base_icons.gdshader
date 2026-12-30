shader_type canvas_item;
// Ícones das bases, sempre do mesmo tamanho na tela. INSTANCE_CUSTOM = (ícone, é do jogador, é das principais, 0).
uniform sampler2D icons : filter_linear_mipmap, repeat_disable;
uniform float cells = 7.0;
uniform float icon_px = 60.0;   // largura na tela
uniform float cam_zoom = 2.0;
uniform float show = 1.0;       // some quando o desenho aparece
uniform float detail = 0.0;     // 0 de longe: só as principais do jogador; 1 a meia distância: todas as dele
uniform float foreign = 0.0;    // as dos outros países aparecem depois, menores e mais fracas
uniform vec4 ink : source_color = vec4(0.94, 0.90, 0.80, 1.0);
varying vec3 info;

void vertex() {
	info = INSTANCE_CUSTOM.xyz;
	float size = mix(0.80, 1.0, detail);
	VERTEX *= icon_px * size * mix(0.72, 1.0, info.y) / max(cam_zoom, 0.1);
}

vec4 cell(float index, vec2 uv) {
	return texture(icons, vec2((index + clamp(uv.x, 0.01, 0.99)) / cells, uv.y));
}

void fragment() {
	vec4 full = cell(floor(info.x + 0.5), UV);
	vec4 far = info.z > 0.5 ? full : cell(cells - 1.0, UV); // as demais viram um ponto
	float own = step(0.5, info.y);
	vec4 c = mix(full, mix(far, full, detail), own);
	float alpha = mix(0.60 * foreign, 1.0, own);
	// vermelho = desenho claro; o resto é a sombra
	COLOR = vec4(ink.rgb * c.r, c.a * alpha * show * ink.a);
}
