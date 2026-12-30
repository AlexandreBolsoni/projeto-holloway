class_name BattlefrontGeometry
extends RefCounted
## Geometria única das frentes de batalha dos dois modos. A linha pintada pelo shader do mapa e as
## miniaturas 3D usam estes mesmos valores, por isso os tanques ficam sempre sobre a linha.
## Unidade "iso" do shader: 1 iso = 1024 px do mapa lógico (2048 x 1024).

const PX_PER_ISO: float = 1024.0
const GRID_W: int = 512
const GRID_H: int = 256
const CELL_PX: float = 4.0
const MAX_WARS: int = 8
## Meia largura procurada para cada lado e passo da amostragem ao longo da linha, em px.
const SCAN_HALF_PX: float = 130.0
const SCAN_STEP_PX: float = 2.0
## Abaixo deste progresso a luta já acontece no território de quem atacou (igual ao shader).
const COUNTER_THRESHOLD: float = -0.02
## Avanço por trimestre (em %) que conta como ritmo máximo, e ritmo abaixo do qual a frente está parada.
const FULL_RATE_DELTA: float = 30.0
const STALEMATE_RATE: float = 0.08


static var _hulls_cache: Dictionary = {}


## Pontos extremos, em 8 direções, da maior massa de terra de cada país: bastam para projetar o
## território em qualquer eixo. Ilhas e pontas do outro lado da borda do mapa ficam de fora; com
## elas, 30% dos Estados Unidos cairia no meio da Ásia.
static func build_hulls(grid: PackedByteArray, max_idx: int) -> Dictionary:
	if grid.size() != GRID_W * GRID_H:
		return {}
	var cache_key: String = "%d|%d" % [hash(grid), max_idx]
	if _hulls_cache.has(cache_key):
		return _hulls_cache[cache_key] as Dictionary
	# Metade da resolução já basta e mantém o cálculo leve
	var w: int = GRID_W / 2
	var h: int = GRID_H / 2
	var owners: PackedByteArray = PackedByteArray()
	owners.resize(w * h)
	for y: int in range(h):
		for x: int in range(w):
			var idx: int = int(grid[y * 2 * GRID_W + x * 2])
			owners[y * w + x] = idx if idx <= max_idx else 0
	var hulls: Dictionary = {}
	var best_size: Dictionary = {}
	for start: int in range(w * h):
		var idx: int = int(owners[start])
		if idx == 0:
			continue
		var stack: PackedInt32Array = PackedInt32Array([start])
		var pts: Array = []
		var best: Array[float] = []
		var size: int = 0
		owners[start] = 0
		while not stack.is_empty():
			var cell: int = stack[stack.size() - 1]
			stack.resize(stack.size() - 1)
			size += 1
			var cx: int = cell % w
			var cy: int = cell / w
			var pt: Vector2 = Vector2(float(cx) * 2.0 + 0.5, float(cy) * 2.0 + 0.5) * CELL_PX / PX_PER_ISO
			var keys: Array[float] = [-pt.x, pt.x, -pt.y, pt.y, -pt.x - pt.y, pt.x + pt.y, pt.y - pt.x, pt.x - pt.y]
			if pts.is_empty():
				pts = [pt, pt, pt, pt, pt, pt, pt, pt]
				best = keys
			else:
				for k: int in range(8):
					if keys[k] > best[k]:
						best[k] = keys[k]
						pts[k] = pt
			for ny: int in range(maxi(0, cy - 1), mini(h, cy + 2)):
				for nx: int in range(maxi(0, cx - 1), mini(w, cx + 2)):
					var next_cell: int = ny * w + nx
					if int(owners[next_cell]) == idx:
						owners[next_cell] = 0
						stack.append(next_cell)
		if size > int(best_size.get(idx, 0)):
			best_size[idx] = size
			hulls[idx] = pts
	_hulls_cache[cache_key] = hulls
	return hulls


## Início e fim do território ao longo de uma direção.
static func project_span(hulls: Dictionary, idx: int, fallback_iso: Vector2, dir: Vector2) -> Vector2:
	if not hulls.has(idx):
		var c: float = fallback_iso.dot(dir)
		return Vector2(c - 0.035, c + 0.035)
	var lo: float = 1e9
	var hi: float = -1e9
	for pt_v: Variant in (hulls[idx] as Array):
		var proj: float = (pt_v as Vector2).dot(dir)
		lo = minf(lo, proj)
		hi = maxf(hi, proj)
	if hi - lo < 0.008:
		var mid: float = (lo + hi) * 0.5
		return Vector2(mid - 0.015, mid + 0.015)
	return Vector2(lo, hi)


## Descreve uma guerra para o shader e para as miniaturas. `rate` vai de -1 (atacante recuando rápido)
## a +1 (atacante avançando rápido); `offensive` é +1 / -1 / 0 conforme quem lançou ofensiva.
static func make_war(
	id: String, att_idx: int, tgt_idx: int, attacker_px: Vector2, origin_px: Vector2, target_px: Vector2,
	hulls: Dictionary, prog: float, rate: float, att_color: Color, def_color: Color, focus: bool, offensive: int
) -> Dictionary:
	var dir: Vector2 = target_px - origin_px
	dir = Vector2.RIGHT if dir.length() < 3.0 else dir.normalized()
	return {
		"id": id, "att_idx": att_idx, "tgt_idx": tgt_idx, "dir": dir,
		"tgt_span": project_span(hulls, tgt_idx, target_px / PX_PER_ISO, dir),
		"att_span": project_span(hulls, att_idx, attacker_px / PX_PER_ISO, -dir),
		"attacker_px": attacker_px, "origin_px": origin_px, "target_px": target_px,
		"prog": clampf(prog, -1.0, 1.0), "rate": clampf(rate, -1.0, 1.0),
		"seed": float(absi(id.hash()) % 1000) / 1000.0,
		"att_color": att_color, "def_color": def_color, "focus": focus, "offensive": offensive
	}


## Guerras ativas do Modo Livre, as do jogador primeiro.
static func collect_free_mode_wars(state: RefCounted, anchors: Dictionary, hulls: Dictionary) -> Array:
	var mine: Array = []
	var others: Array = []
	for w_v: Variant in state.active_wars:
		var w: Dictionary = w_v as Dictionary
		if str(w.get("status", "")) != "active":
			continue
		var att_id: String = str(w.get("attacker_id", ""))
		var def_id: String = str(w.get("defender_id", ""))
		var tid: String = str(w.get("target_territory_id", ""))
		var att_idx: int = int((state.territories.get(att_id, {}) as Dictionary).get("map_index", 0))
		var tgt_idx: int = int((state.territories.get(tid, {}) as Dictionary).get("map_index", 0))
		if att_idx < 1 or tgt_idx < 1:
			continue
		# A tropa parte do último país da rota, que pode ser um aliado
		var origin_id: String = att_id
		var route: Array = w.get("route_path", []) as Array
		if route.size() >= 2 and anchors.has(str(route[route.size() - 2])):
			origin_id = str(route[route.size() - 2])
		var offensive: int = 0
		if bool(w.get("offensive_boost", false)):
			offensive = 1 if str(w.get("offensive_actor", "")) == att_id else -1
		var focus: bool = att_id == state.player_country_id or def_id == state.player_country_id
		(mine if focus else others).append(make_war(
			str(w.get("id", "")), att_idx, tgt_idx, anchor_px(anchors, att_id), anchor_px(anchors, origin_id), anchor_px(anchors, tid),
			hulls, float(w.get("progress", 0.0)) / 100.0, float(w.get("last_delta", 0.0)) / FULL_RATE_DELTA,
			Color.html(str((state.nations.get(att_id, {}) as Dictionary).get("map_color", "#2E8B57"))),
			Color.html(str((state.nations.get(def_id, {}) as Dictionary).get("map_color", "#C24641"))),
			focus, offensive
		))
	return mine + others


## Guerras do Modo Livre que terminaram em conquista ou defesa: id -> {px, color} com a cor do vencedor.
static func collect_free_mode_outcomes(state: RefCounted, anchors: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	for w_v: Variant in state.active_wars:
		var w: Dictionary = w_v as Dictionary
		var status: String = str(w.get("status", ""))
		if status != "attacker_won" and status != "defender_held":
			continue
		var winner: String = str(w.get("attacker_id" if status == "attacker_won" else "defender_id", ""))
		out[str(w.get("id", ""))] = {
			"px": anchor_px(anchors, str(w.get("target_territory_id", ""))),
			"color": Color.html(str((state.nations.get(winner, {}) as Dictionary).get("map_color", "#FFFFFF")))
		}
	return out


## As vistas 3D têm fundo transparente e já chegam com a cor multiplicada pela transparência.
static func make_overlay_material() -> CanvasItemMaterial:
	var mat: CanvasItemMaterial = CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_PREMULT_ALPHA
	return mat


static func anchor_px(anchors: Dictionary, id: String) -> Vector2:
	var px: Dictionary = (anchors.get(id, {}) as Dictionary).get("pixel", {}) as Dictionary
	return Vector2(float(px.get("x", 1024.0)), float(px.get("y", 512.0)))


## Envia as guerras ao shader do mapa. Retorna o vetor meta (z = progresso) para as atualizações leves.
static func apply_uniforms(mat: ShaderMaterial, wars: Array) -> Array[Vector4]:
	var meta: Array[Vector4] = []
	var dirs: Array[Vector4] = []
	var att_colors: Array[Color] = []
	var def_colors: Array[Color] = []
	for i: int in range(MAX_WARS):
		if i < wars.size():
			var w: Dictionary = wars[i] as Dictionary
			var dir: Vector2 = w["dir"] as Vector2
			var ts: Vector2 = w["tgt_span"] as Vector2
			meta.append(Vector4(float(w["att_idx"]), float(w["tgt_idx"]), float(w["prog"]), 1.0))
			dirs.append(Vector4(dir.x, dir.y, ts.x, ts.y))
			att_colors.append(w["att_color"] as Color)
			def_colors.append(w["def_color"] as Color)
		else:
			meta.append(Vector4.ZERO)
			dirs.append(Vector4(1.0, 0.0, 0.0, 0.01))
			att_colors.append(Color.WHITE)
			def_colors.append(Color.WHITE)
	mat.set_shader_parameter("active_war_count", mini(wars.size(), MAX_WARS))
	mat.set_shader_parameter("active_war_meta", meta)
	mat.set_shader_parameter("active_war_dir", dirs)
	mat.set_shader_parameter("active_war_att_color", att_colors)
	mat.set_shader_parameter("active_war_def_color", def_colors)
	apply_rates(mat, wars)
	return meta


## Só o ritmo da frente mudou (combate semanal).
static func apply_rates(mat: ShaderMaterial, wars: Array) -> void:
	var att_spans: Array[Vector4] = []
	for i: int in range(MAX_WARS):
		if i < wars.size():
			var w: Dictionary = wars[i] as Dictionary
			var span: Vector2 = w["att_span"] as Vector2
			att_spans.append(Vector4(span.x, span.y, float(w["seed"]), float(w["rate"])))
		else:
			att_spans.append(Vector4(0.0, 0.01, 0.0, 0.0))
	mat.set_shader_parameter("active_war_att_span", att_spans)


## Frente parada: o mapa mostra só troca de tiros e os cartões não falam em avanço nem recuo.
static func is_stalemate(quarterly_delta: float) -> bool:
	return absf(quarterly_delta) < STALEMATE_RATE * FULL_RATE_DELTA


static func is_counter_invasion(prog: float) -> bool:
	return prog < COUNTER_THRESHOLD


## Posição da linha ao longo de `dir`, em iso, sem a ondulação.
static func front_along(war: Dictionary, prog: float) -> float:
	if is_counter_invasion(prog):
		var a: Vector2 = war["att_span"] as Vector2
		return -lerpf(a.x, maxf(a.x + 0.004, a.y), clampf(-prog, 0.035, 0.97))
	var t: Vector2 = war["tgt_span"] as Vector2
	return lerpf(t.x, maxf(t.x + 0.004, t.y), clampf(maxf(prog, 0.035), 0.035, 0.97))


## Saliências da linha na coordenada lateral `p` (iso). Mesma fórmula do shader.
static func bulge(war: Dictionary, prog: float, p: float) -> float:
	var counter: bool = is_counter_invasion(prog)
	var span: Vector2 = (war["att_span"] if counter else war["tgt_span"]) as Vector2
	var amp: float = minf(maxf(span.y - span.x, 0.004) * 0.10, 0.011) * smoothstep(0.0, 0.12, absf(prog))
	var sd: float = float(war["seed"])
	var v: float = (sin(p * 47.0 + sd * 6.28) * 0.6 + sin(p * 103.0 + sd * 11.0) * 0.4) * amp
	return -v if counter else v


## Trecho contínuo da linha que está dentro do país em disputa: {center, length} em iso.
## Entre vários trechos vence o maior, com preferência pelos próximos do centro do país.
static func front_run(war: Dictionary, prog: float, grid: PackedByteArray) -> Dictionary:
	var counter: bool = is_counter_invasion(prog)
	var idx: int = int(war["att_idx"] if counter else war["tgt_idx"])
	var dir: Vector2 = war["dir"] as Vector2
	var perp: Vector2 = Vector2(-dir.y, dir.x)
	var home: float = ((war["attacker_px"] if counter else war["target_px"]) as Vector2).dot(perp) / PX_PER_ISO
	var along: float = front_along(war, prog)
	var best: Dictionary = {"center": home, "length": 0.012, "inside": false}
	if grid.size() != GRID_W * GRID_H:
		return best
	var best_score: float = -1e9
	var steps: int = int(SCAN_HALF_PX / SCAN_STEP_PX)
	var start: float = NAN
	for i: int in range(-steps, steps + 2):
		var p: float = home + float(i) * SCAN_STEP_PX / PX_PER_ISO
		var pos: Vector2 = (dir * (along + bulge(war, prog, p)) + perp * p) * PX_PER_ISO
		var inside: bool = i <= steps and owner_at(grid, pos) == idx
		if inside and is_nan(start):
			start = p
		elif not inside and not is_nan(start):
			var length: float = p - start
			var center: float = (p + start) * 0.5 - SCAN_STEP_PX * 0.5 / PX_PER_ISO
			var score: float = length - absf(center - home) * 0.6
			if score > best_score:
				best_score = score
				best = {"center": center, "length": length, "inside": true}
			start = NAN
	return best


static func owner_at(grid: PackedByteArray, px: Vector2) -> int:
	var gy: int = int(px.y / CELL_PX)
	if gy < 0 or gy >= GRID_H:
		return 0
	return int(grid[gy * GRID_W + posmod(int(floorf(px.x / CELL_PX)), GRID_W)])
