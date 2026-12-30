// Fronteiras lisas em qualquer zoom, a partir do campo de distâncias de tools/bake_region_field.mjs.
// Uma única leitura interpolada dá as distâncias e, longe das fronteiras, também o dono do ponto.
// Só junto delas são lidos mais pontos, para o dono acompanhar a linha lisa e não o quadriculado.
uniform sampler2D region_tex : filter_linear, repeat_disable;

const float REGION_RANGE = 6.0; // alcance do campo, em pixels do mapa 2048x1024
const int REGION_NEUTRAL = 127;
const int REGION_OCEAN = 0;

ivec3 region_signs(vec3 field) {
	return ivec3(step(vec3(0.50196), field));
}

// border_d: distância até a fronteira mais próxima; coast_d: até o litoral, positiva em terra.
// As duas em pixels do mapa. Retorna o dono: 1..N, REGION_NEUTRAL ou REGION_OCEAN.
int sample_region(vec2 uv, out float border_d, out float coast_d) {
	vec4 smooth_texel = texture(region_tex, uv);
	vec3 field = smooth_texel.rgb;
	vec3 sd = (field * 255.0 - 128.0) / 127.0 * REGION_RANGE;
	coast_d = sd.b;
	border_d = min(abs(sd.b), sd.b > 0.0 ? min(abs(sd.r), abs(sd.g)) : REGION_RANGE);
	if (border_d >= 1.5) {
		// Os 4 pontos vizinhos têm o mesmo dono: a interpolação não altera o valor
		return 255 - int(smooth_texel.a * 255.0 + 0.5);
	}

	ivec2 size = textureSize(region_tex, 0);
	vec2 pos = uv * vec2(size) - 0.5;
	ivec2 cell = ivec2(floor(pos));
	vec2 f = fract(pos);
	ivec2 near = ivec2(step(vec2(0.5), f));
	ivec2 last = size - 1;
	vec4 texel = texelFetch(region_tex, clamp(cell + near, ivec2(0), last), 0);
	bool land = sd.b > 0.0;
	ivec3 want = land ? region_signs(field) : ivec3(0);
	if (region_signs(texel.rgb) != want) {
		// Escolhe o vizinho do mesmo lado; terra ou mar pesa mais que o país
		int best = -1;
		for (int i = 0; i < 4; i++) {
			vec4 t = texelFetch(region_tex, clamp(cell + ivec2(i & 1, i >> 1), ivec2(0), last), 0);
			ivec3 same = ivec3(equal(region_signs(t.rgb), want));
			int score = same.b * 4 + same.r + same.g;
			if (score > best) {
				best = score;
				texel = t;
			}
		}
		if (best < 4) {
			return land ? REGION_NEUTRAL : REGION_OCEAN;
		}
	}
	return 255 - int(texel.a * 255.0 + 0.5);
}

// Traço com serrilhado suavizado; tudo em pixels de tela.
float region_line(float d_px, float half_w) {
	return 1.0 - smoothstep(max(half_w - 0.75, 0.0), half_w + 0.75, d_px);
}

// Faixa interna de destaque (jogador, seleção, guerra): borda cheia e brilho que some para dentro.
float region_highlight(float d_px, float px_per_map) {
	float solid = clamp(px_per_map * 1.3, 2.0, 5.0);
	float glow = exp(-d_px / clamp(px_per_map * 2.2, 3.0, 13.0)) * 0.42;
	return max(region_line(d_px, solid), glow);
}

// Divisas entre países e litoral, desenhados por cima de tudo. Onde já há destaque, o traço fica leve.
vec3 apply_region_lines(vec3 col, float border_d, float coast_d, float px_per_map, vec3 line_col, float highlight) {
	float coast_px = abs(coast_d) * px_per_map;
	if (min(border_d * px_per_map, coast_px) > 2.6) {
		return col; // longe de qualquer traço (o mais largo termina em 2,45 px)
	}
	float land_line = coast_d > 0.0 ? region_line(border_d * px_per_map, clamp(px_per_map * 0.30, 0.55, 1.3)) * 0.62 : 0.0;
	float coast_line = region_line(coast_px, clamp(px_per_map * 0.38, 0.7, 1.7)) * 0.86;
	return mix(col, line_col, max(land_line, coast_line) * (1.0 - 0.75 * highlight));
}
