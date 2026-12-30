// Detalhe de superfície projetado pelos três lados, para malhas sem UV de textura.
uniform sampler2D surface_tex : repeat_enable, filter_linear_mipmap;
uniform float detail_scale = 1.15; // repetições por unidade
uniform float normal_strength = 0.50;
uniform bool three_sided = true; // false = só o lado dominante: uma leitura em vez de três

varying vec3 local_pos;
varying vec3 local_normal;

void vertex() {
	local_pos = VERTEX;
	local_normal = NORMAL;
}

// Devolve (rugosidade, desgaste) e a normal inclinada pelo relevo fino.
vec2 sample_surface(vec3 n, out vec3 bent) {
	vec3 p = local_pos * detail_scale;
	vec3 w = abs(n);
	if (!three_sided) {
		bool side_x = w.x > w.y && w.x > w.z;
		bool top = !side_x && w.y > w.z;
		vec2 uv = side_x ? p.zy : (top ? p.xz : p.xy);
		vec4 t = texture(surface_tex, uv);
		vec2 s = (t.rg - 0.5) * 2.0 * normal_strength;
		bent = normalize(n + (side_x ? vec3(0.0, s.y, s.x) : (top ? vec3(s.x, 0.0, s.y) : vec3(s, 0.0))));
		return t.ba;
	}
	w = w * w * w;
	w /= w.x + w.y + w.z;
	vec4 tx = texture(surface_tex, p.zy);
	vec4 ty = texture(surface_tex, p.xz + 0.37);
	vec4 tz = texture(surface_tex, p.xy + 0.71);
	vec2 sx = (tx.rg - 0.5) * w.x, sy = (ty.rg - 0.5) * w.y, sz = (tz.rg - 0.5) * w.z;
	bent = normalize(n + vec3(sy.x + sz.x, sx.y + sz.y, sx.x + sy.y) * 2.0 * normal_strength);
	return tx.ba * w.x + ty.ba * w.y + tz.ba * w.z;
}
