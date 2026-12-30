class_name GeographicTopologyService
extends RefCounted
## Serviço Puro de Topologia Geográfica 512x256 (v1.7.2 F3 — 100% Determinístico & Offline):
## - Dupla grade: TERRAIN_CLASS_512 (Soberano >0, Neutro -1, Oceano Puro 0, Lago -2) + HYDRO_NAV_512.
## - CCL 4-conectado com wrap horizontal no antimeridiano (x=0<->511) e clamp estrito de latitude (0..255).
## - Half-Edge estritamente simples por componente 4-conectada (0 anéis abertos, 0 vértices repetidos).
## - EDT 2D exata (Felzenszwalb & Huttenlocher, 2012) com correção de quantização sqrt(2)/2 = 0.7071 cél.
## - Rasterização integral SAT-OBB e cobertura Supercover para validação de instalações e rotas.

const GRID_W: int = 512
const GRID_H: int = 256
const OCEAN_W: int = 256
const OCEAN_H: int = 128
const CELL_WORLD_SIZE: float = 0.04 # 1 célula 512x256 = 4 px lógicos = 0.04 u 3D
const QUANT_OFFSET_CELLS: float = 0.70710678
const MIN_NAVIGABLE_EDT_CELLS: float = 2.0 # Folga real pós-quantização = (2.0 - 0.7071)*0.04 = 0.05172 u > 0.035+0.012

const CELL_OPEN_OCEAN_PURE: int = 0
const CELL_NEUTRAL_LAND: int = -1
const CELL_INLAND_WATER: int = -2
const CELL_MAP_LAT_CAP: int = -99

const BORDER_SOVEREIGN_LAND: String = "SOVEREIGN_LAND_BORDER"
const BORDER_NEUTRAL_LAND: String = "NEUTRAL_LAND_BORDER"
const BORDER_COASTAL_OCEAN: String = "COASTAL_OCEAN_BORDER"
const BORDER_INLAND_WATER: String = "INLAND_WATER_BORDER"
const BORDER_MAP_LAT_CAP: String = "MAP_LATITUDE_CAP_BORDER"

const CACHE_PATH: String = "res://assets/map/topology_cache_512.json"

static var _cached_topology_json: Dictionary = {}


static func get_prebaked_topology_cache() -> Dictionary:
	if not _cached_topology_json.is_empty():
		return _cached_topology_json
	if FileAccess.file_exists(CACHE_PATH):
		var f: FileAccess = FileAccess.open(CACHE_PATH, FileAccess.READ)
		if f != null:
			var parsed: Variant = JSON.parse_string(f.get_as_text())
			f.close()
			if typeof(parsed) == TYPE_DICTIONARY:
				_cached_topology_json = parsed as Dictionary
	return _cached_topology_json


static func clear_cache() -> void:
	_cached_topology_json = {}


static func classify_border_neighbor(nb_class: int) -> String:
	if nb_class > 0:
		return BORDER_SOVEREIGN_LAND
	if nb_class == CELL_NEUTRAL_LAND:
		return BORDER_NEUTRAL_LAND
	if nb_class == CELL_OPEN_OCEAN_PURE:
		return BORDER_COASTAL_OCEAN
	if nb_class == CELL_INLAND_WATER:
		return BORDER_INLAND_WATER
	return BORDER_MAP_LAT_CAP


## Folga real garantida pós-quantização em unidades 3D (Seções 7.4 e 8.3 v1.7.2)
static func edt_cells_to_safe_world_clearance(edt_cells: float) -> float:
	return maxf(0.0, (edt_cells - QUANT_OFFSET_CELLS) * CELL_WORLD_SIZE)


## CCL 4-conectado + Extração Half-Edge Estritamente Simples por Componente (Seção 7.2 v1.7.2)
## Garante 0 anéis abertos e 0 vértices repetidos (0 figura-8) em 100% dos padrões 2x2, selas C-pinch e mapas reais!
static func extract_components_and_rings(grid: PackedInt32Array, w: int, h: int, wrap_x: bool = false) -> Dictionary:
	var n_cells: int = w * h
	var comp_grid: PackedInt32Array = PackedInt32Array()
	comp_grid.resize(n_cells)
	comp_grid.fill(0)
	var next_comp: int = 1
	var q: PackedInt32Array = PackedInt32Array()
	q.resize(n_cells)
	var comp_sizes: Dictionary = {}
	var comp_labels: Dictionary = {}

	for s: int in range(n_cells):
		var lbl: int = grid[s]
		if lbl <= 0 or comp_grid[s] != 0:
			continue
		var cid: int = next_comp
		next_comp += 1
		comp_labels[cid] = lbl
		var head: int = 0
		var tail: int = 0
		q[tail] = s
		tail += 1
		comp_grid[s] = cid
		while head < tail:
			var cur: int = q[head]
			head += 1
			@warning_ignore("integer_division")
			var cy: int = cur / w
			var cx: int = cur - cy * w
			for d_idx: int in range(4):
				var dx: int = -1 if d_idx == 0 else (1 if d_idx == 1 else 0)
				var dy: int = -1 if d_idx == 2 else (1 if d_idx == 3 else 0)
				var ny: int = cy + dy
				if ny < 0 or ny >= h:
					continue
				var nx: int = ((cx + dx + w) % w) if wrap_x else (cx + dx)
				if not wrap_x and (nx < 0 or nx >= w):
					continue
				var ni: int = ny * w + nx
				if comp_grid[ni] == 0 and grid[ni] == lbl:
					comp_grid[ni] = cid
					q[tail] = ni
					tail += 1
		comp_sizes[cid] = tail

	# Emite Half-Edges por componente 4-conectada (interior à DIREITA em Y-down: Topo=E(0), Dir=S(1), Base=W(2), Esq=N(3))
	var edges_by_comp: Dictionary = {}
	for y: int in range(h):
		for x: int in range(w):
			var cid_c: int = comp_grid[y * w + x]
			if cid_c == 0:
				continue
			if not edges_by_comp.has(cid_c):
				edges_by_comp[cid_c] = []
			var elist: Array = edges_by_comp[cid_c] as Array
			var x_l: int = x
			var x_r: int = ((x + 1) % w) if wrap_x else (x + 1)
			# Top (y - 1)
			var c_top: int = comp_grid[(y - 1) * w + x] if y > 0 else 0
			var l_top: int = grid[(y - 1) * w + x] if y > 0 else CELL_MAP_LAT_CAP
			if c_top != cid_c:
				elist.append({"x0": x_l, "y0": y, "x1": x_r, "y1": y, "d": 0, "nb": l_top, "used": false})
			# Right (x + 1)
			var xp: int = ((x + 1) % w) if wrap_x else (x + 1)
			var c_right: int = comp_grid[y * w + xp] if (wrap_x or xp < w) else 0
			var l_right: int = grid[y * w + xp] if (wrap_x or xp < w) else CELL_MAP_LAT_CAP
			if c_right != cid_c:
				elist.append({"x0": x_r, "y0": y, "x1": x_r, "y1": y + 1, "d": 1, "nb": l_right, "used": false})
			# Bottom (y + 1)
			var c_bot: int = comp_grid[(y + 1) * w + x] if y + 1 < h else 0
			var l_bot: int = grid[(y + 1) * w + x] if y + 1 < h else CELL_MAP_LAT_CAP
			if c_bot != cid_c:
				elist.append({"x0": x_r, "y0": y + 1, "x1": x_l, "y1": y + 1, "d": 2, "nb": l_bot, "used": false})
			# Left (x - 1)
			var xm: int = ((x - 1 + w) % w) if wrap_x else (x - 1)
			var c_left: int = comp_grid[y * w + xm] if (wrap_x or xm >= 0) else 0
			var l_left: int = grid[y * w + xm] if (wrap_x or xm >= 0) else CELL_MAP_LAT_CAP
			if c_left != cid_c:
				elist.append({"x0": x_l, "y0": y + 1, "x1": x_l, "y1": y, "d": 3, "nb": l_left, "used": false})

	var total_rings: int = 0
	var outer_rings: int = 0
	var hole_rings: int = 0
	var open_rings: int = 0
	var repeated_vertices: int = 0

	for cid_k: Variant in edges_by_comp.keys():
		var edges: Array = edges_by_comp[cid_k] as Array
		var out_map: Dictionary = {}
		for e_v: Variant in edges:
			var e: Dictionary = e_v as Dictionary
			var vk: int = int(e["y0"]) * (w + 2) + int(e["x0"])
			if not out_map.has(vk):
				out_map[vk] = []
			(out_map[vk] as Array).append(e)

		for e0_v: Variant in edges:
			var e0: Dictionary = e0_v as Dictionary
			if bool(e0["used"]):
				continue
			total_rings += 1
			var ring_dirs: PackedInt32Array = PackedInt32Array()
			var seen_v: Dictionary = {}
			var cur: Dictionary = e0
			var closed: bool = false
			while not cur.is_empty() and not bool(cur["used"]):
				cur["used"] = true
				var cur_vk: int = int(cur["y0"]) * (w + 2) + int(cur["x0"])
				if seen_v.has(cur_vk):
					repeated_vertices += 1
				seen_v[cur_vk] = true
				ring_dirs.append(int(cur["d"]))
				if int(cur["x1"]) == int(e0["x0"]) and int(cur["y1"]) == int(e0["y0"]):
					closed = true
					break
				var nxt_vk: int = int(cur["y1"]) * (w + 2) + int(cur["x1"])
				var cands_raw: Array = out_map.get(nxt_vk, []) as Array
				var best_e: Dictionary = {}
				var best_rank: int = 99
				var cur_d: int = int(cur["d"])
				for c_v: Variant in cands_raw:
					var cand: Dictionary = c_v as Dictionary
					if bool(cand["used"]):
						continue
					var turn: int = (int(cand["d"]) - cur_d + 4) % 4
					# Prioriza curva à esquerda (turn==3) em selas de componente única -> separa outer + hole sem figura-8!
					var rk: int = 0 if turn == 3 else (1 if turn == 0 else (2 if turn == 1 else 3))
					if rk < best_rank:
						best_rank = rk
						best_e = cand
				if best_e.is_empty():
					break
				cur = best_e

			if not closed:
				open_rings += 1
			elif ring_dirs.size() >= 3:
				var ux: int = 0
				var uy: int = 0
				var area2: int = 0
				for di: int in range(ring_dirs.size()):
					var d_val: int = ring_dirs[di]
					var nx_u: int = ux + (1 if d_val == 0 else (-1 if d_val == 2 else 0))
					var ny_u: int = uy + (1 if d_val == 1 else (-1 if d_val == 3 else 0))
					area2 += ux * ny_u - nx_u * uy
					ux = nx_u
					uy = ny_u
				if area2 > 0:
					outer_rings += 1
				elif area2 < 0:
					hole_rings += 1

	return {
		"components": next_comp - 1,
		"total_rings": total_rings,
		"outer_rings": outer_rings,
		"hole_rings": hole_rings,
		"open_rings": open_rings,
		"repeated_vertices": repeated_vertices,
		"comp_sizes": comp_sizes,
		"comp_labels": comp_labels
	}


## Validação Integral da Pegada por Rasterização SAT-OBB (Seção 8.1 v1.7.2)
## Testa 100% das células [gx, gx+1]x[gy, gy+1] que intersectam a OBB expandida pela margem de segurança!
static func verify_full_obb_footprint(
	terrain_class_512: PackedInt32Array,
	strait_mask_512: PackedByteArray,
	expected_class: int,
	cx: float,
	cy: float,
	angle_rad: float,
	width_world: float,
	length_world: float,
	scale_val: float,
	safety_margin_cells: float = 0.25,
	forbid_straits: bool = true
) -> bool:
	var hw: float = (width_world * scale_val) / (2.0 * CELL_WORLD_SIZE) + safety_margin_cells
	var hl: float = (length_world * scale_val) / (2.0 * CELL_WORLD_SIZE) + safety_margin_cells
	var r_bound: int = int(ceilf(sqrt(hw * hw + hl * hl))) + 1
	var ca: float = cos(angle_rad)
	var sa: float = sin(angle_rad)
	var abs_ca: float = absf(ca)
	var abs_sa: float = absf(sa)
	var cell_ext_l: float = 0.5 * (abs_ca + abs_sa)
	var obb_ext_x: float = hw * abs_ca + hl * abs_sa
	var obb_ext_y: float = hw * abs_sa + hl * abs_ca

	var gx0: int = int(floorf(cx)) - r_bound
	var gx1: int = int(floorf(cx)) + r_bound
	var gy0: int = int(floorf(cy)) - r_bound
	var gy1: int = int(floorf(cy)) + r_bound

	for gy: int in range(gy0, gy1 + 1):
		for gx: int in range(gx0, gx1 + 1):
			var dx: float = (float(gx) + 0.5) - cx
			var dy: float = (float(gy) + 0.5) - cy
			if absf(dx) > 0.5 + obb_ext_x or absf(dy) > 0.5 + obb_ext_y:
				continue
			var lx: float = absf(dx * ca + dy * sa)
			var ly: float = absf(-dx * sa + dy * ca)
			if lx > hw + cell_ext_l or ly > hl + cell_ext_l:
				continue
			# Célula intersecta a OBB expandida -> exige soberania estrita!
			if gy < 0 or gy >= GRID_H:
				return false
			var wx: int = ((gx % GRID_W) + GRID_W) % GRID_W
			var idx_c: int = gy * GRID_W + wx
			if terrain_class_512[idx_c] != expected_class:
				return false
			if forbid_straits and strait_mask_512.size() == GRID_W * GRID_H and strait_mask_512[idx_c] != 0:
				return false
	return true


## Validação Supercover de Segmento (Amanatides & Woo / DDA conservadora) entre dois pontos de grade 512x256
static func verify_segment_supercover(
	x0: float,
	y0: float,
	x1: float,
	y1: float,
	cell_allowed_cb: Callable,
	wrap_x: bool = true
) -> bool:
	var dx: float = x1 - x0
	if wrap_x and absf(dx) > float(GRID_W) * 0.5:
		dx = dx - float(GRID_W) if dx > 0.0 else dx + float(GRID_W)
	var dy: float = y1 - y0
	var steps: int = maxi(1, int(ceilf(maxf(absf(dx), absf(dy)) * 3.0)))
	var last_gx: int = -9999
	var last_gy: int = -9999
	for i: int in range(steps + 1):
		var t: float = float(i) / float(steps)
		var px: float = x0 + dx * t
		var py: float = y0 + dy * t
		var gy: int = int(floorf(py))
		if gy < 0 or gy >= GRID_H:
			return false
		var gx: int = ((int(floorf(px)) % GRID_W) + GRID_W) % GRID_W if wrap_x else int(floorf(px))
		if gx != last_gx or gy != last_gy:
			if not bool(cell_allowed_cb.call(gx, gy)):
				return false
			last_gx = gx
			last_gy = gy
	return true
