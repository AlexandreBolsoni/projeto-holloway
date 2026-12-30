// Relevo da terra e do fundo do mar, a partir das imagens de tools/bake_terrain_detail.mjs.
// O relevo já vem iluminado em um canal: 0,5 é plano, acima é encosta clara, abaixo é sombra ou vale.
uniform sampler2D relief_tex : filter_linear_mipmap, repeat_disable; // mundo todo, ou só a metade oeste
uniform sampler2D relief_east_tex : filter_linear_mipmap, repeat_disable;
uniform bool relief_split = false; // níveis alto e ultra: duas metades com o dobro da definição
uniform sampler2D depth_tex : filter_linear_mipmap, repeat_disable; // 0 = litoral, 1 = 6000 m ou mais
uniform float relief_strength = 0.58;
uniform float micro_noise_strength = 0.0;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

// Inclinação de um ruído suave no ponto, calculada direto: uma conta só em vez de comparar dois pontos.
vec2 noise_slope(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return 6.0 * f * (1.0 - f) * (vec2(b - a, c - a) + (a - b - c + d) * u.yx);
}

// Cor do oceano aberto com a grade náutica de 15 graus, em traço de um pixel de tela em qualquer zoom.
// Não vem da imagem de cores: ali a terra passa um pouco da costa para não deixar borda escura.
vec3 open_ocean(vec2 uv, float px_uv) {
	float polar = abs(83.0 - uv.y * 143.14) / 90.0;
	vec2 cells = vec2(uv.x * 24.0117, (83.0 - uv.y * 143.14) / 15.0);
	vec2 dist = abs(fract(cells + 0.5) - 0.5) / vec2(12.0059, 9.5427); // em fração da altura do mapa
	float line = 1.0 - smoothstep(0.4, 1.4, min(dist.x, dist.y) / px_uv);
	return (vec3(16.0, 25.0, 36.0) - vec3(3.0, 4.0, 5.0) * polar + vec3(7.0, 9.0, 11.0) * line) / 255.0;
}

float relief_tap(vec2 uv, vec2 dx, vec2 dy) {
	if (!relief_split) {
		return textureGrad(relief_tex, uv, dx, dy).r;
	}
	// A conta de tamanho vem de fora: na emenda das metades ela não pode ser medida
	vec2 grad_x = dx * vec2(2.0, 1.0);
	vec2 grad_y = dy * vec2(2.0, 1.0);
	if (uv.x < 0.5) {
		return textureGrad(relief_tex, vec2(uv.x * 2.0, uv.y), grad_x, grad_y).r;
	}
	return textureGrad(relief_east_tex, vec2(uv.x * 2.0 - 1.0, uv.y), grad_x, grad_y).r;
}

// Interpolação cúbica em 5 leituras: de perto, as serras ficam com contorno em vez de losangos borrados
float relief_cubic(vec2 uv, vec2 dx, vec2 dy) {
	vec2 size = vec2(8192.0, 4096.0);
	vec2 pos = uv * size;
	vec2 center = floor(pos - 0.5) + 0.5;
	vec2 f = pos - center;
	vec2 w0 = f * (-0.5 + f * (1.0 - 0.5 * f));
	vec2 w1 = 1.0 + f * f * (-2.5 + 1.5 * f);
	vec2 w2 = f * (0.5 + f * (2.0 - 1.5 * f));
	vec2 w3 = f * f * (-0.5 + 0.5 * f);
	vec2 w12 = w1 + w2;
	vec2 p0 = (center - 1.0) / size;
	vec2 p12 = (center + w2 / w12) / size;
	vec2 p3 = (center + 2.0) / size;
	vec3 sum = vec3(relief_tap(p12, dx, dy), 1.0, 0.0) * (w12.x * w12.y);
	sum += vec3(relief_tap(vec2(p12.x, p0.y), dx, dy), 1.0, 0.0) * (w12.x * w0.y);
	sum += vec3(relief_tap(vec2(p0.x, p12.y), dx, dy), 1.0, 0.0) * (w0.x * w12.y);
	sum += vec3(relief_tap(vec2(p3.x, p12.y), dx, dy), 1.0, 0.0) * (w3.x * w12.y);
	sum += vec3(relief_tap(vec2(p12.x, p3.y), dx, dy), 1.0, 0.0) * (w12.x * w3.y);
	return sum.x / sum.y;
}

// Encostas pequenas que o dado de altitude não tem. Só aparecem onde o relevo já é acidentado, e só
// quando cada ponto da imagem passa a ocupar vários pixels da tela.
float micro_relief(vec2 uv, float px_per_map, float relief) {
	float strength = smoothstep(4.0, 9.0, px_per_map) * smoothstep(0.04, 0.44, abs(relief)) * micro_noise_strength;
	if (strength <= 0.01) {
		return 0.0;
	}
	vec2 p = uv * vec2(2048.0, 1024.0);
	p += vec2(sin(p.y * 1.3 + p.x * 0.4), sin(p.x * 1.1 - p.y * 0.5)) * 0.45;
	vec2 slope = noise_slope(p * 1.7) + noise_slope(p * 3.9 + 31.0) * 0.55;
	return dot(slope, vec2(0.30, 0.28)) * strength * 0.26;
}

// Relevo do ponto, de -1 (sombra) a 1 (encosta iluminada). `cubic` só nos níveis alto e ultra.
float sample_relief(vec2 uv, vec2 dx, vec2 dy, float px_per_map, bool cubic) {
	float r = cubic && relief_split && px_per_map > 4.5 ? relief_cubic(uv, dx, dy) : relief_tap(uv, dx, dy);
	return (r - 0.5) * 2.0;
}

// Quanto o relevo clareia ou escurece a cor do terreno; `ridge` é o brilho extra das cristas.
float land_relief_factor(float relief, out float ridge) {
	ridge = max(relief, 0.0) * relief_strength;
	return clamp(1.0 + relief * relief_strength * (relief > 0.0 ? 0.95 : 1.12), 0.42, 1.55);
}
