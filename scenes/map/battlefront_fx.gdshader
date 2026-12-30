shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

// Efeitos planos da frente de batalha, vistos de cima. fx_time vem do jogo e segue a velocidade do relógio.
// 0 = explosões, 1 = setas de avanço, 2 = linha de suprimento, 3 = onda de conquista, 4 = disparos, 5 = base colorida das unidades.
uniform int fx_kind = 0;
uniform float fx_time = 0.0;
uniform vec4 tint = vec4(1.0);
uniform float strength = 1.0;
uniform float size_boost = 1.0;
uniform vec2 spread = vec2(0.2, 0.1);
uniform float strip_len = 1.0;

varying vec4 inst;
varying float life;
varying float shot_seed;

float hash11(float p) {
	p = fract(p * 0.1031);
	p *= p + 33.33;
	return fract(p * (p + p));
}

void vertex() {
	inst = INSTANCE_CUSTOM;
	life = 0.0;
	shot_seed = 0.0;
	if (fx_kind == 0) {
		// inst = (fase, ritmo, tamanho, quanto de fumaça)
		float c = fx_time * inst.y + inst.x * 7.0;
		life = fract(c);
		shot_seed = floor(c) + inst.x * 91.0;
		vec2 place = vec2(hash11(shot_seed + 3.1), hash11(shot_seed + 57.7)) - 0.5;
		float grow = inst.z * size_boost * (0.45 + 0.75 * sqrt(life));
		VERTEX.xz = VERTEX.xz * grow + place * spread;
		VERTEX.y += life * 0.03;
	}
}

void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	float d = length(q);
	vec3 col = tint.rgb;
	float a = 0.0;
	if (fx_kind == 0) {
		float ang = atan(q.y, q.x);
		float edge = 0.78 + 0.13 * sin(ang * 5.0 + shot_seed) + 0.09 * sin(ang * 9.0 - shot_seed * 1.7);
		float body = 1.0 - smoothstep(edge * 0.55, edge, d);
		float fire = 1.0 - smoothstep(0.20, 0.46, life);
		vec3 flame = mix(vec3(1.0, 0.38, 0.08), vec3(1.0, 0.95, 0.70), clamp(1.25 - d * 1.6 - life * 1.6, 0.0, 1.0));
		col = mix(vec3(0.17, 0.16, 0.16), flame, fire);
		a = body * mix(inst.w * 0.62 * (1.0 - smoothstep(0.30, 0.92, life)), 1.0, fire) * strength;
	} else if (fx_kind == 1) {
		float wave = fract(UV.y * 3.0 - abs(q.x) * 0.75 + fx_time * 1.15);
		float band = smoothstep(0.0, 0.06, wave) * (1.0 - smoothstep(0.34, 0.42, wave));
		float side = 1.0 - smoothstep(0.86, 0.98, abs(q.x));
		a = band * side * sin(UV.y * 3.14159) * strength * tint.a;
	} else if (fx_kind == 2) {
		float dash = fract(UV.y * strip_len * 9.0 + fx_time * 0.9);
		float on = smoothstep(0.0, 0.10, dash) * (1.0 - smoothstep(0.52, 0.62, dash));
		a = on * (1.0 - smoothstep(0.55, 1.0, abs(q.x))) * smoothstep(0.0, 0.10, UV.y) * strength * tint.a;
	} else if (fx_kind == 3) {
		float r1 = 1.0 - smoothstep(0.0, 0.10, abs(d - strength));
		float r2 = 1.0 - smoothstep(0.0, 0.07, abs(d - strength * 0.62));
		float wash = (1.0 - smoothstep(strength * 0.6, strength, d)) * 0.28;
		a = clamp(r1 + r2 * 0.7 + wash, 0.0, 1.0) * (1.0 - strength) * 1.35 * step(d, 1.0);
	} else if (fx_kind == 4) {
		col = inst.rgb;
		a = (1.0 - smoothstep(0.15, 1.0, d)) * inst.a;
	} else {
		float edge = length(max(abs(q) - 0.55, 0.0)) / 0.45;
		col = mix(inst.rgb, vec3(1.0), smoothstep(0.62, 0.74, edge) * 0.55);
		a = (1.0 - smoothstep(0.90, 1.0, edge)) * 0.92;
	}
	ALBEDO = col;
	ALPHA = clamp(a, 0.0, 1.0);
}
