// Detalhe de perto, criado por cálculo a partir do que o mapa já sabe: relevo, distância da costa e dono.
// Não usa imagem nova. Fora do zoom de perto nada disto é calculado.
uniform float near_strength = 1.0;
uniform bool near_simple = false; // níveis leves: só mata, chão, areia, deserto e neve, com menos leituras

float nhash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

// Ruído pronto em assets/map/near_noise.png: uma leitura no lugar de dezenas de contas.
uniform sampler2D near_noise_tex : filter_linear_mipmap, repeat_enable;

float vnoise(vec2 p) {
	return texture(near_noise_tex, p / 64.0).r;
}

float fbm3(vec2 p) {
	return texture(near_noise_tex, p / 64.0).g;
}

// Desvio pequeno do ponto lido: a costa e a divisa deixam de ser retas de perto.
vec2 near_warp(vec2 uv, float px_per_map) {
	float k = smoothstep(4.0, 10.0, px_per_map) * near_strength;
	if (k <= 0.01) {
		return uv;
	}
	vec2 p = uv * vec2(2048.0, 1024.0);
	vec2 q = vec2(fbm3(p * 1.15), fbm3(p * 1.15 + 31.7)) - 0.5;
	return uv + q * 1.25 * k / vec2(2048.0, 1024.0);
}

// Talhões de lavoura: retângulos de tamanhos variados, em grupos com a mesma direção.
vec3 field_plots(vec2 p, float px_per_map) {
	vec2 w = p + (vec2(vnoise(p * 0.8), vnoise(p * 0.8 + 19.0)) - 0.5) * 0.35;
	float a = 0.35 + nhash(floor(w * 0.16)) * 1.2;
	vec2 q = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a))) * w * 0.52;
	vec2 id = floor(q);
	vec2 f = fract(q);
	vec2 cell = vec2(1.0);
	for (int i = 0; i < 3; i++) {
		// corta o talhão ao meio, ora de pé, ora deitado, conforme o sorteio
		float h = nhash(id * 1.7 + float(i) * 13.1);
		if (h < 0.42) {
			id.x += step(0.5, f.x) * 0.31 + 0.1;
			f.x = fract(f.x * 2.0);
			cell.x *= 0.5;
		} else if (h < 0.86) {
			id.y += step(0.5, f.y) * 0.37 + 0.1;
			f.y = fract(f.y * 2.0);
			cell.y *= 0.5;
		}
	}
	float tone = nhash(id * 3.1 + 3.7);
	vec2 e = min(f, 1.0 - f) * cell / 0.52;
	float hedge = smoothstep(0.0, 1.6 / px_per_map + 0.012, min(e.x, e.y));
	float rows = 0.5 + 0.5 * sin((tone > 0.5 ? q.x : q.y) * 150.0);
	return vec3(tone, hedge, rows * smoothstep(20.0, 30.0, px_per_map));
}

// Clima do ponto, lido da cor do terreno (world_base_neutral.png): x deserto, y neve, z frio, w verde.
vec4 near_climate(vec3 base) {
	vec3 c = base * 255.0;
	float desert = smoothstep(7.0, 20.0, c.r - c.b);
	float snow = smoothstep(82.0, 112.0, c.b);
	float cold = smoothstep(56.0, 72.0, c.b) * (1.0 - desert);
	float lush = smoothstep(2.0, 12.0, c.g - c.r);
	return vec4(desert, snow, cold, lush);
}

float wood_mask(vec2 p, float rough, vec4 clim) {
	float big = fbm3(p * 0.13) + (fbm3(p * 0.62 + 5.0) - 0.5) * 0.40 + (vnoise(p * 4.6) - 0.5) * 0.12;
	float soft = mix(0.09, 0.035, smoothstep(0.03, 0.20, rough));
	float bias = mix(-0.09, 0.02, clim.w) - clim.x * 0.60 - clim.z * 0.10 - clim.y * 0.45;
	return smoothstep(0.56 - soft, 0.56 + soft, big + rough * 0.34 + bias);
}

vec3 near_land(vec3 col, vec3 base, vec2 uv, float relief, float coast_d, float px_per_map, vec3 light_tint) {
	float k = smoothstep(5.0, 17.0, px_per_map) * near_strength;
	if (k <= 0.01) {
		return col;
	}
	vec2 p = uv * vec2(2048.0, 1024.0);
	float lum = dot(col, vec3(0.299, 0.587, 0.114));
	// de perto a cor do país vira só um tom do chão; azul e ciano perdem mais, para a terra não parecer mar
	float watery = smoothstep(0.0, 0.10, col.b - max(col.r, col.g * 0.92));
	col = mix(col, lum * vec3(1.03, 1.02, 0.88), 0.18 + 0.52 * watery);
	float rough = abs(relief);
	vec4 clim = near_climate(base);
	if (near_simple) {
		float g = vnoise(p * 7.0);
		float wd = smoothstep(0.46, 0.66, fbm3(p * 0.28) + rough * 0.34 + mix(-0.09, 0.02, clim.w) - clim.x * 0.60 - clim.z * 0.10 - clim.y * 0.45);
		vec3 c = mix(col, lum * vec3(0.86, 1.03, 0.80), 0.45) * (0.84 + g * 0.22);
		c = mix(c, lum * vec3(0.72, 0.98, 0.70) * (0.62 + g * 0.42), wd * 0.75);
		c = mix(c, mix(col, lum * vec3(1.26, 1.08, 0.80), 0.62) * (0.95 + g * 0.10), clim.x);
		c = mix(c, mix(col, vec3(0.93, 0.98, 1.04) * (lum * 1.55 + 0.07), 0.84), clamp(clim.y + clim.z * 0.45, 0.0, 1.0));
		c = mix(c, vec3(0.56, 0.54, 0.46), (1.0 - smoothstep(0.14, 0.30, coast_d)) * 0.85);
		return mix(col, c, k);
	}
	// mata: densa na serra, em manchas no plano; a borda faz sombra do lado oposto à luz
	float wood = wood_mask(p, rough, clim);
	float wood_s = wood_mask(p + vec2(-0.09, -0.08), rough, clim);
	float canopy = vnoise(p * 8.0) * 0.55 + vnoise(p * 19.0) * 0.45;
	vec3 wood_col = mix(col, lum * mix(vec3(0.72, 0.98, 0.70), vec3(0.62, 0.82, 0.74), clim.z), 0.6) * (0.50 + canopy * 0.62);
	// lavoura: só em partes do plano, longe da mata e da serra
	vec3 plot = field_plots(p, px_per_map);
	float farm = smoothstep(0.46, 0.58, fbm3(p * 0.19 + 70.0)) * smoothstep(0.24, 0.10, rough) * smoothstep(0.8, 1.5, coast_d) * step(0.22, plot.x) * (1.0 - clim.x) * (1.0 - clim.z);
	vec3 farm_col = mix(lum * vec3(0.72, 0.92, 0.70), lum * vec3(1.10, 1.12, 0.84), smoothstep(0.22, 1.0, plot.x)) * (0.95 + plot.z * 0.09);
	farm_col = mix(lum * vec3(0.60, 0.76, 0.58), farm_col, plot.y);
	// chão aberto: variação larga e grão curto
	float grain = vnoise(p * 6.0) * 0.55 + vnoise(p * 15.0) * 0.45;
	vec3 out_col = mix(col, lum * vec3(0.86, 1.03, 0.80), 0.45) * (0.78 + fbm3(p * 0.6 + 30.0) * 0.26) * (0.92 + grain * 0.16);
	// deserto: dunas compridas, com lado claro e lado de sombra, só onde é plano
	float dune = sin(dot(p, vec2(2.1, 3.4)) + fbm3(p * 0.5) * 9.0 + vnoise(p * 1.7) * 2.2);
	vec3 dry = mix(col, lum * vec3(1.26, 1.08, 0.80), 0.62) * (0.90 + fbm3(p * 0.34 + 12.0) * 0.20 + grain * 0.05);
	dry *= 1.0 + dune * 0.085 * smoothstep(0.26, 0.06, rough) * smoothstep(0.42, 0.62, fbm3(p * 0.16 + 9.0));
	out_col = mix(out_col, dry, clim.x);
	// frio: tundra desbotada e neve, que falha nas encostas de sombra
	float cover = clamp(clim.y + clim.z * (0.22 + 0.42 * smoothstep(0.30, 0.76, fbm3(p * 0.33 + 50.0))), 0.0, 1.0) * smoothstep(-0.55, -0.05, relief);
	out_col = mix(out_col, mix(col, vec3(0.93, 0.98, 1.04) * (lum * 1.55 + 0.07), 0.84) * (0.95 + grain * 0.08), cover);
	out_col = mix(out_col, farm_col, farm * 0.80);
	out_col *= 1.0 - 0.38 * clamp(wood_s - wood, 0.0, 1.0);
	out_col = mix(out_col, wood_col, wood * mix(0.62, 0.88, smoothstep(0.03, 0.22, rough)) * (1.0 - farm * 0.8));
	// praia onde a costa é baixa, costão onde há serra
	float w = 0.16 + vnoise(p * 0.8) * 0.26;
	float sand = 1.0 - smoothstep(w * 0.6, w, coast_d + (grain - 0.5) * 0.08);
	float cliff = smoothstep(0.12, 0.34, rough);
	vec3 sand_col = mix(vec3(0.56, 0.54, 0.46), vec3(0.30, 0.31, 0.29), cliff) * mix(vec3(1.0), light_tint, 0.4) * (0.88 + grain * 0.22);
	out_col = mix(out_col, sand_col, sand * 0.90);
	return mix(col, out_col, k);
}

// De perto o contorno dourado da costa afina, para a praia aparecer.
float near_outline(float highlight, float border_d, float coast_d, float px_per_map) {
	float k = smoothstep(9.0, 20.0, px_per_map) * near_strength * (1.0 - smoothstep(0.02, 0.10, abs(abs(coast_d) - border_d)));
	float thin = region_line(abs(border_d * px_per_map - 1.5), 0.9) * 0.62;
	return mix(highlight, thin, k);
}

vec3 near_sea(vec3 col, vec2 uv, float coast_d, float px_per_map, float phase, vec3 light_tint) {
	float k = smoothstep(4.5, 10.0, px_per_map) * near_strength;
	if (k <= 0.01) {
		return col;
	}
	vec2 p = uv * vec2(2048.0, 1024.0);
	float d = -coast_d;
	// água rasa clareia perto da areia
	float n = fbm3(p * 1.6 + vec2(phase * 0.05, 0.0));
	vec3 out_col = mix(col, vec3(0.17, 0.40, 0.44), exp(-d * 1.25) * 0.66 * (0.72 + n * 0.5));
	// ondulação curta
	float sw = sin(dot(p, vec2(4.1, 7.6)) + n * 9.0 + phase * 0.8) * 0.5 + 0.5;
	float sw2 = sin(dot(p, vec2(-6.3, 10.4)) + n * 14.0 - phase * 0.6) * 0.5 + 0.5;
	out_col *= 0.95 + 0.10 * sw * sw2 + 0.05 * n;
	// espuma: uma linha na areia e duas ondas que chegam
	float broken = smoothstep(0.38, 0.62, vnoise(p * 3.4 + phase * 0.06));
	float foam = smoothstep(0.13, 0.02, d) * (0.55 + 0.45 * broken);
	for (int i = 0; i < 2; i++) {
		float c = 0.24 + 0.24 * float(i) + (n - 0.5) * 0.16 + sin(phase * 0.5 + float(i) * 2.0) * 0.03;
		foam += smoothstep(0.045, 0.0, abs(d - c)) * broken * (0.55 - 0.22 * float(i));
	}
	out_col = mix(out_col, vec3(0.80, 0.88, 0.88) * light_tint, clamp(foam, 0.0, 1.0) * 0.70);
	return mix(col, out_col, k);
}

// Tom de cada era, o mesmo das telas do canvas.
uniform float tone_strength = 1.0;

// Cor do país menos viva: o mapa fica sóbrio e o contorno do jogador se destaca.
vec3 country_tone(vec3 c) {
	return mix(c, mix(vec3(dot(c, vec3(0.299, 0.587, 0.114))), c, 0.52) * 0.86, tone_strength);
}
vec3 canvas_tone(vec3 c, int era) {
	vec3 t = c;
	if (era == 1) {
		vec3 sepia = vec3(dot(c, vec3(0.393, 0.769, 0.189)), dot(c, vec3(0.349, 0.686, 0.168)), dot(c, vec3(0.272, 0.534, 0.131)));
		t = mix(c, sepia, 0.55);
		t = mix(vec3(dot(t, vec3(0.213, 0.715, 0.072))), t, 0.95) * 1.02;
	} else if (era == 2) {
		t = mix(vec3(dot(c, vec3(0.213, 0.715, 0.072))), c, 0.9);
	} else {
		t = (c * 0.95 - 0.5) * 1.08 + 0.5;
	}
	return mix(c, clamp(t, 0.0, 1.0), tone_strength);
}
