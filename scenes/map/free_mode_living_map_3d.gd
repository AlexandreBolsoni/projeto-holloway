class_name FreeModeLivingMap3D
extends Node3D
## Camada 3D de Mapa Vivo para o MODO LIVRE (Zero-Bloat para 2-4 GB RAM):
## - Orientação 100% FRONTAL (ida de frente e volta de frente!) via Node3D pai + Sprite3D(AXIS_Y) + look_at_from_position.
## - Navegação Oceânica REAL por Máscara Terra/Mar (256x128 = 32 KB) com A* estritamente aquático
##   e wrap-around horizontal no Pacífico (±180°): ex. Brasil -> Cabo Horn (sul da Argentina) -> Pacífico Oeste
##   -> borda esquerda/direita -> Japão, NUNCA cruzando continentes ou ilhas como a Indonésia!
## - 3 Tipos Distintos de Rotas Animadas:
##   1) ROTAS MERCANTIS & PASSAGEIROS (Verde/Âmbar): priorizando países com tratados ativos + rotas globais.
##   2) ROTAS DIPLOMÁTICAS (Ciano/Branco luminoso): voos oficiais em arco.
##   3) ROTAS DE GUERRA (Vermelho pulsante) & TROPAS 3D (Tanques com sombra patrulhando e avançando em guerras!).

const ResourceCacheScript = preload("res://core/resource_cache.gd")
const TacticalMiniatureMeshes3DScript = preload("res://scenes/map/tactical_miniature_meshes_3d.gd")
const FREE_MODE_ERA: int = 3  # O Modo Livre se passa em 2026+
const PATROL_FROM_ZOOM: float = 10.0
const StrategicRoutePlannerScript = preload("res://core/strategic_route_planner.gd")
const GeographicTopologyServiceScript = preload("res://core/geographic_topology_service.gd")
const BaseArtLayerScript = preload("res://scenes/map/base_art_layer.gd")
const Battlefront3DScript = preload("res://scenes/map/battlefront_3d.gd")
const BattlefrontGeometryScript = preload("res://scenes/map/battlefront_geometry.gd")

const PX_TO_3D: float = 0.01
const LOGICAL_W: float = 2048.0
const LOGICAL_H: float = 1024.0
const WORLD_W: float = 20.48
const LAT_MAX: float = 83.0
const LAT_MIN: float = -60.0

const OCEAN_MASK_PATH: String = "res://assets/map/free_mode_ocean_mask.bin"
const OCEAN_W: int = 256
const OCEAN_H: int = 128
const FREE_HITGRID_PATH: String = "res://assets/map/free_mode_hitgrid.bin"
const HITGRID_W: int = 512
const HITGRID_H: int = 256

static var _hitgrid_bytes: PackedByteArray = PackedByteArray()
static var _country_geo_cache: Dictionary = {}

const TEX_SHIP: String = "res://assets/units/warship_top.png"
const TEX_WAKE: String = "res://assets/units/wake_foam.png"
const TEX_AIR_CIVIL: String = "res://assets/units/aircraft_diplomat.png"
const TEX_AIR_WAR: String = "res://assets/units/aircraft_era3.png"
const TEX_TANK: String = "res://assets/units/tank_top.png"

# Real coastal port anchors (lon, lat) — snapped automatically to nearest open ocean cell in free_mode_ocean_mask.bin
const PORT_INFO: Dictionary = {
	"bra": {"ll": Vector2(-46.0, -24.2)},      # Porto de Santos
	"bra_ne": {"ll": Vector2(-37.8, -3.5)},    # Porto de Fortaleza
	"arg": {"ll": Vector2(-56.5, -35.8)},
	"col": {"ll": Vector2(-76.0, 11.2)},
	"ven": {"ll": Vector2(-66.5, 11.4)},
	"mex": {"ll": Vector2(-95.0, 19.6)},
	"usa": {"ll": Vector2(-73.0, 40.2)},
	"can": {"ll": Vector2(-62.5, 44.2)},
	"gbr": {"ll": Vector2(-2.0, 50.2)},
	"fra": {"ll": Vector2(5.2, 42.8)},
	"esp": {"ll": Vector2(-6.2, 35.9)},
	"deu": {"ll": Vector2(7.5, 54.4)},
	"ita": {"ll": Vector2(10.0, 43.2)},
	"pol": {"ll": Vector2(18.6, 55.0)},
	"ukr": {"ll": Vector2(31.0, 45.8)},
	"sen": {"ll": Vector2(-18.2, 14.7)},
	"mar": {"ll": Vector2(-8.4, 33.6)},
	"nga": {"ll": Vector2(3.4, 5.4)},
	"ago": {"ll": Vector2(12.2, -9.0)},
	"zaf": {"ll": Vector2(18.0, -35.2)},
	"egy": {"ll": Vector2(29.8, 32.0)},
	"tur": {"ll": Vector2(27.5, 39.2)},
	"isr": {"ll": Vector2(34.2, 32.1)},
	"pse": {"ll": Vector2(33.8, 31.6)},
	"sau": {"ll": Vector2(38.5, 21.0)},
	"irq": {"ll": Vector2(49.2, 29.2)},
	"irn": {"ll": Vector2(56.8, 25.6)},
	"pak": {"ll": Vector2(66.5, 24.0)},
	"ind": {"ll": Vector2(72.0, 18.4)},
	"idn": {"ll": Vector2(106.5, -5.2)},
	"vnm": {"ll": Vector2(108.5, 10.6)},
	"chn": {"ll": Vector2(122.6, 31.0)},
	"kor": {"ll": Vector2(129.6, 34.8)},
	"prk": {"ll": Vector2(128.4, 39.2)},
	"jpn": {"ll": Vector2(140.4, 35.0)},
	"aus": {"ll": Vector2(152.2, -33.8)}
}

## No nível alto cada país mostra todas as bases que sustenta. No nível leve, uma parte delas:
## a fração mantém as potências com mais bases do que os demais.

var camera_3d: Camera3D
var _trade_root: Node3D
var _diplomacy_root: Node3D
var _war_root: Node3D
var _troops_root: Node3D

var _trade_agents: Array = []
var _diplomatic_agents: Array = []
var _troop_markers: Array = []
## Navios, aviões e linhas de rota acompanham o zoom: [nó, escala] e [material, meia largura].
var _zoom_units: Array = []
var _zoom_lines: Array = []
var _unit_zoom: float = 1.0
var _patrol_root: Node3D
var _air_patrol_agents: Array = []
var _naval_patrol_agents: Array = []
## Bases do mapa: [{"site", "own"}]; quem desenha é a BaseArtLayer, no mapa plano.
var base_marks: Array = []
var _facilities_stats: Dictionary = {
	"depots": 0,
	"airbases": 0,
	"navals": 0,
	"supports": 0,
	"compact_markers": 0,
	"commercial_planes": 0,
	"military_fighters": 0,
	"air_patrols": 0,
	"naval_patrols": 0
}

var _anchors: Dictionary = {}
var _anim_time: float = 0.0
var _speed_scale: float = 1.0
var _last_signature: String = ""
static var _war_hulls: Dictionary = {}   # extremos de cada país, para projetar as frentes
static var _detail_high_static: bool = true
var _map_key_light: DirectionalLight3D

static var _ocean_mask: PackedByteArray = PackedByteArray()
static var _coast_penalty: PackedFloat32Array = PackedFloat32Array()
static var _route_cache: Dictionary = {}


static func lonlat_to_px(lon: float, lat: float) -> Vector2:
	var clat: float = clampf(lat, LAT_MIN, LAT_MAX)
	return Vector2(
		((lon + 180.0) / 360.0) * (LOGICAL_W - 1.0),
		((LAT_MAX - clat) / (LAT_MAX - LAT_MIN)) * (LOGICAL_H - 1.0)
	)


static func px_to_3d(px: Vector2, height: float = 0.0) -> Vector3:
	return Vector3(px.x * PX_TO_3D, height, px.y * PX_TO_3D)


static func _ensure_ocean_mask() -> void:
	if _ocean_mask.size() == OCEAN_W * OCEAN_H:
		return
	if FileAccess.file_exists(OCEAN_MASK_PATH):
		_ocean_mask = FileAccess.get_file_as_bytes(OCEAN_MASK_PATH)
	if _ocean_mask.size() != OCEAN_W * OCEAN_H:
		_ocean_mask = PackedByteArray()
		_ocean_mask.resize(OCEAN_W * OCEAN_H)
		_ocean_mask.fill(0)
	# Precompute coastal proximity penalty so ships cruise gracefully off beaches in open sea
	_coast_penalty = PackedFloat32Array()
	_coast_penalty.resize(OCEAN_W * OCEAN_H)
	for gy: int in range(OCEAN_H):
		for gx: int in range(OCEAN_W):
			var idx: int = gy * OCEAN_W + gx
			if _ocean_mask[idx] != 0:
				_coast_penalty[idx] = 999.0
				continue
			var near1: bool = false
			var near2: bool = false
			for dy: int in range(-2, 3):
				var ny: int = gy + dy
				if ny < 0 or ny >= OCEAN_H:
					continue
				for dx: int in range(-2, 3):
					if dx == 0 and dy == 0:
						continue
					var nx: int = (gx + dx + OCEAN_W) % OCEAN_W
					if _ocean_mask[ny * OCEAN_W + nx] != 0:
						if absi(dx) <= 1 and absi(dy) <= 1:
							near1 = true
							break
						else:
							near2 = true
				if near1:
					break
			_coast_penalty[idx] = 0.65 if near1 else (0.18 if near2 else 0.0)


static func _grid_to_3d(gx: int, gy: int, height: float = 0.05) -> Vector3:
	var px_x: float = (float(gx) + 0.5) * (LOGICAL_W / float(OCEAN_W))
	var px_y: float = (float(gy) + 0.5) * (LOGICAL_H / float(OCEAN_H))
	return Vector3(px_x * PX_TO_3D, height, px_y * PX_TO_3D)


static func _world_to_grid(pt3: Vector3) -> Vector2i:
	var gx: int = int(floorf(pt3.x * float(OCEAN_W) / WORLD_W))
	gx = ((gx % OCEAN_W) + OCEAN_W) % OCEAN_W
	var gy: int = clampi(int(floorf(pt3.z * float(OCEAN_H) / (LOGICAL_H * PX_TO_3D))), 0, OCEAN_H - 1)
	return Vector2i(gx, gy)


static func _lonlat_to_ocean_cell(lon: float, lat: float) -> Vector2i:
	_ensure_ocean_mask()
	var px: Vector2 = lonlat_to_px(lon, lat)
	var gx: int = clampi(int(roundf((px.x / (LOGICAL_W - 1.0)) * float(OCEAN_W - 1))), 0, OCEAN_W - 1)
	var gy: int = clampi(int(roundf((px.y / (LOGICAL_H - 1.0)) * float(OCEAN_H - 1))), 0, OCEAN_H - 1)
	if _ocean_mask[gy * OCEAN_W + gx] == 0:
		return Vector2i(gx, gy)
	for r: int in range(1, 8):
		var best_cell: Vector2i = Vector2i(-1, -1)
		var best_d2: int = 999999
		for dy: int in range(-r, r + 1):
			var ny: int = gy + dy
			if ny < 0 or ny >= OCEAN_H:
				continue
			for dx: int in range(-r, r + 1):
				if absi(dx) != r and absi(dy) != r:
					continue
				var nx: int = (gx + dx + OCEAN_W) % OCEAN_W
				if _ocean_mask[ny * OCEAN_W + nx] == 0:
					var d2: int = dx * dx + dy * dy
					if d2 < best_d2:
						best_d2 = d2
						best_cell = Vector2i(nx, ny)
		if best_cell.x >= 0:
			return best_cell
	return Vector2i(gx, gy)


static func is_world_point_ocean(pt3: Vector3) -> bool:
	_ensure_ocean_mask()
	var g: Vector2i = _world_to_grid(pt3)
	return _ocean_mask[g.y * OCEAN_W + g.x] == 0


static func is_route_strictly_ocean(pts: Array[Vector3]) -> bool:
	_ensure_ocean_mask()
	if pts.size() < 2:
		return false
	for i: int in range(pts.size()):
		if not is_world_point_ocean(pts[i]):
			return false
		if i + 1 < pts.size():
			var a: Vector3 = pts[i]
			var b: Vector3 = pts[i + 1]
			# Skip Pacific antimeridian wrap jump
			if absf(b.x - a.x) > WORLD_W * 0.5:
				continue
			for step_i: int in range(1, 4):
				var mid: Vector3 = a.lerp(b, float(step_i) * 0.25)
				if not is_world_point_ocean(mid):
					return false
	return true


static func does_route_wrap_pacific(pts: Array[Vector3]) -> bool:
	for i: int in range(pts.size() - 1):
		if absf(pts[i + 1].x - pts[i].x) > WORLD_W * 0.5:
			return true
	return false


func _ready() -> void:
	_ensure_ocean_mask()
	var env_node: WorldEnvironment = WorldEnvironment.new()
	var env: Environment = Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env_node.environment = env
	add_child(env_node)

	_map_key_light = DirectionalLight3D.new()
	add_child(_map_key_light)

	var map_rim_light: DirectionalLight3D = DirectionalLight3D.new()
	map_rim_light.rotation_degrees = Vector3(-28.0, -142.0, 0.0)
	map_rim_light.light_color = Color("#7DD3FC")
	add_child(map_rim_light)
	TacticalMiniatureMeshes3DScript.configure_map_lighting(env, _map_key_light, map_rim_light)

	camera_3d = Camera3D.new()
	camera_3d.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera_3d.keep_aspect = Camera3D.KEEP_HEIGHT
	camera_3d.near = 0.1
	camera_3d.far = 60.0
	camera_3d.position = Vector3(10.24, 14.0, 5.12)
	camera_3d.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
	add_child(camera_3d)

	_trade_root = Node3D.new()
	_trade_root.name = "TradeAndCivilRoutes"
	add_child(_trade_root)

	_diplomacy_root = Node3D.new()
	_diplomacy_root.name = "DiplomaticRoutes"
	add_child(_diplomacy_root)

	_war_root = Battlefront3DScript.new()
	_war_root.name = "WarRoutes"
	add_child(_war_root)

	_troops_root = Node3D.new()
	_troops_root.name = "GarrisonTroops"
	add_child(_troops_root)

	# Tanques das bases: só de perto, junto com o desenho delas
	_patrol_root = Node3D.new()
	_patrol_root.name = "BasePatrols"
	_patrol_root.visible = false
	add_child(_patrol_root)


func set_anchors(anchors_dict: Dictionary) -> void:
	_anchors = anchors_dict.duplicate(true)


func set_speed_scale(mult: float) -> void:
	_speed_scale = clampf(mult, 0.25, 6.0)


func set_3d_detail_high(high: bool) -> void:
	if _detail_high_static == high:
		return
	_detail_high_static = high
	_last_signature = ""


func set_performance_tier(tier: String) -> void:
	if _map_key_light != null:
		TacticalMiniatureMeshes3DScript.apply_sun_quality(_map_key_light, tier)


func get_living_3d_stats() -> Dictionary:
	var out: Dictionary = _facilities_stats.duplicate(true)
	out["route_counts"] = get_route_counts()
	return out


func sync_with_2d_camera(cam_pos_px: Vector2, cam_zoom: float, vp_sz: Vector2) -> void:
	if camera_3d == null or vp_sz.y <= 1.0:
		return
	var target_3d: Vector3 = px_to_3d(cam_pos_px, 0.0)
	var vis_h_px: float = vp_sz.y / maxf(0.1, cam_zoom)
	camera_3d.keep_aspect = Camera3D.KEEP_HEIGHT
	camera_3d.size = maxf(0.05, vis_h_px * PX_TO_3D)
	camera_3d.position = Vector3(target_3d.x, 14.0, target_3d.z)
	camera_3d.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
	if _war_root != null:
		_war_root.call("set_camera_zoom", cam_zoom)
	_patrol_root.visible = cam_zoom >= PATROL_FROM_ZOOM
	var unit_zoom: float = TacticalMiniatureMeshes3DScript.get_unit_zoom_scale(cam_zoom)
	if absf(unit_zoom - _unit_zoom) > 0.004:
		_unit_zoom = unit_zoom
		_apply_unit_zoom()


func _add_zoom_unit(actor: Node3D, base_scale: float) -> void:
	_zoom_units.append([actor, base_scale])
	actor.scale = Vector3.ONE * base_scale * _unit_zoom


func _apply_unit_zoom() -> void:
	_zoom_units = _zoom_units.filter(func(e: Array) -> bool: return is_instance_valid(e[0]))
	for unit: Array in _zoom_units:
		(unit[0] as Node3D).scale = Vector3.ONE * float(unit[1]) * _unit_zoom
	for line: Array in _zoom_lines:
		(line[0] as StandardMaterial3D).grow_amount = float(line[1]) * _unit_zoom


func spawn_diplomatic_flight(from_id: String, to_id: String) -> void:
	var p0: Vector2 = _get_country_px(from_id)
	var p1: Vector2 = _get_country_px(to_id)
	if p0.distance_to(p1) < 10.0:
		return
	var arc_pts: Array[Vector3] = _build_arc_3d(p0, p1, 0.50, 18)
	var line_mesh: Node3D = _make_route_ribbons([arc_pts], Color("#5CE1FF"), 0.022)
	_diplomacy_root.add_child(line_mesh)
	var plane: Node3D = _create_plane_actor(TEX_AIR_CIVIL, 0.00145, Color("#E6F7FF"), 12)
	_diplomacy_root.add_child(plane)
	_add_zoom_unit(plane, 1.0)
	_diplomatic_agents.append({
		"segs": [arc_pts],
		"seg_lens": [_polyline_length(arc_pts)],
		"total_len": _polyline_length(arc_pts),
		"line": line_mesh,
		"actor": plane,
		"t": 0.0,
		"duration": 5.5
	})


func rebuild_from_state(state: RefCounted) -> void:
	if state == null:
		return
	sync_wars(state)
	var sig: String = _compute_signature(state)
	if sig == _last_signature and not _trade_agents.is_empty():
		return
	_last_signature = sig

	_clear_node(_trade_root)
	_clear_node(_troops_root)
	_trade_agents.clear()
	_troop_markers.clear()
	_zoom_units.clear()
	_zoom_lines.clear()
	_clear_node(_patrol_root)
	_air_patrol_agents.clear()
	_naval_patrol_agents.clear()
	base_marks.clear()
	_facilities_stats = {
		"depots": 0,
		"airbases": 0,
		"navals": 0,
		"supports": 0,
		"compact_markers": 0,
		"commercial_planes": 0,
		"military_fighters": 0,
		"air_patrols": 0,
		"naval_patrols": 0
	}

	var pid: String = state.player_country_id

	# 1. COLLECT PLAYER TREATY PARTNERS (Priority for merchant ships & civil flights!)
	var treaty_partners: Array[String] = []
	for tr_v: Variant in state.treaties:
		var tr: Dictionary = tr_v as Dictionary
		if str(tr.get("status", "")) != "active":
			continue
		var pa: String = str(tr.get("party_a", ""))
		var pb: String = str(tr.get("party_b", ""))
		if pa == pid and not treaty_partners.has(pb):
			treaty_partners.append(pb)
		elif pb == pid and not treaty_partners.has(pa):
			treaty_partners.append(pa)

	# 2. MERCANTILE & PASSENGER OCEAN ROUTES (Strict Water-Only A* + Pacific Wrap-Around!)
	var ship_pairs: Array = []
	if pid == "bra":
		# Cabotagem doméstica real: Porto de Santos <-> Porto de Fortaleza 100% no Atlântico!
		ship_pairs.append({"a": "bra", "b": "bra_ne", "kind": "passenger", "priority": true})

	for partner_id: String in treaty_partners:
		if PORT_INFO.has(pid) and PORT_INFO.has(partner_id) and ship_pairs.size() < 5:
			ship_pairs.append({"a": pid, "b": partner_id, "kind": "cargo", "priority": true})

	# Ambient global ocean routes (including Brazil -> Cape Horn -> West Pacific Wrap -> Japan!)
	var global_hubs: Array = [
		{"a": pid if PORT_INFO.has(pid) else "bra", "b": "jpn" if pid != "jpn" else "bra", "kind": "cargo", "priority": false},
		{"a": pid if PORT_INFO.has(pid) else "bra", "b": "esp" if pid != "esp" else "usa", "kind": "passenger", "priority": false},
		{"a": "chn", "b": "jpn", "kind": "cargo", "priority": false}
	]
	for gh_v: Variant in global_hubs:
		if ship_pairs.size() >= 6:
			break
		var gh: Dictionary = gh_v as Dictionary
		if str(gh["a"]) != str(gh["b"]) and PORT_INFO.has(str(gh["a"])) and PORT_INFO.has(str(gh["b"])):
			ship_pairs.append(gh)

	for sp_i: int in range(ship_pairs.size()):
		var sp: Dictionary = ship_pairs[sp_i] as Dictionary
		var pts: Array[Vector3] = build_ocean_route_3d(str(sp["a"]), str(sp["b"]))
		var segs: Array = _split_wrapped_segments(pts)
		var is_prio: bool = bool(sp["priority"])
		var is_pass: bool = (str(sp["kind"]) == "passenger")
		var line_col: Color = Color("#4FE3A4") if is_prio else Color("#9EB4C8")
		var ribbon_node: Node3D = _make_route_ribbons(segs, line_col, 0.016 if is_prio else 0.011)
		_trade_root.add_child(ribbon_node)

		var ship_col: Color = Color("#F5D782") if is_pass else (Color("#5EEAD4") if is_prio else Color("#CBD5E1"))
		var ship_actor: Node3D = _create_ship_actor(ship_col, "cargo")
		_add_zoom_unit(ship_actor, TacticalMiniatureMeshes3DScript.SCALE_CARGO_SHIP)
		_trade_root.add_child(ship_actor)
		var lens: Array[float] = []
		var tot_len: float = 0.0
		for seg_v: Variant in segs:
			var sl: float = _polyline_length(seg_v as Array[Vector3])
			lens.append(sl)
			tot_len += sl
		_trade_agents.append({
			"segs": segs,
			"seg_lens": lens,
			"total_len": maxf(0.01, tot_len),
			"actor": ship_actor,
			"phase": float(sp_i) * 0.23,
			"speed": 0.046 if is_pass else 0.036
		})

	# 3. COMMERCIAL & PASSENGER AIR ROUTES (Smooth arcs, nose strictly forward out & back!)
	var air_targets: Array[String] = []
	for tp_id: String in treaty_partners:
		if air_targets.size() < 3:
			air_targets.append(tp_id)
	for fallback_c: String in ["usa", "esp", "jpn", "fra"]:
		if air_targets.size() >= 4:
			break
		if fallback_c != pid and not air_targets.has(fallback_c) and state.nations.has(fallback_c):
			air_targets.append(fallback_c)

	for ai_i: int in range(air_targets.size()):
		var dest_id: String = air_targets[ai_i]
		var pa_px: Vector2 = _get_country_px(pid)
		var pb_px: Vector2 = _get_country_px(dest_id)
		var arc: Array[Vector3] = _build_arc_3d(pa_px, pb_px, 0.40, 18)
		var is_partner: bool = treaty_partners.has(dest_id)
		var air_ribbon: Node3D = _make_route_ribbons([arc], Color("#F6C76B") if is_partner else Color("#7DD3FC"), 0.013 if is_partner else 0.009)
		_trade_root.add_child(air_ribbon)
		var plane_actor: Node3D = _create_plane_actor(TEX_AIR_CIVIL, 0.00125, Color("#FFF7E0") if (ai_i % 2 == 0) else Color("#BAE6FD"), 10)
		_trade_root.add_child(plane_actor)
		_add_zoom_unit(plane_actor, 1.0)
		_facilities_stats["commercial_planes"] = int(_facilities_stats["commercial_planes"]) + 1
		var alen: float = maxf(0.01, _polyline_length(arc))
		_trade_agents.append({
			"segs": [arc],
			"seg_lens": [alen],
			"total_len": alen,
			"actor": plane_actor,
			"phase": float(ai_i) * 0.29,
			"speed": 0.080
		})

	# 5. SPECIALIZED 3D BASES (LandDepot3D, AirbaseRunway3D, NavalBase3D, CompactTacticalMarker3D) + DYNAMIC PATROLS (v1.7.2 F5!)
	_ensure_hitgrid_geo_cache()
	var air_patrol_budget: int = 6
	var naval_patrol_budget: int = 6
	var ordered_tids: Array[String] = state.get_owned_territories(pid)
	for tid_v: Variant in state.territories.keys():
		var tid_s: String = str(tid_v)
		if not ordered_tids.has(tid_s):
			ordered_tids.append(tid_s)

	var shown_bases: int = 0
	for tid: String in ordered_tids:
		var td: Dictionary = state.territories[tid] as Dictionary
		var owner_id: String = str(td.get("owner_id", tid))
		var is_player_base: bool = (owner_id == pid)
		var map_idx: int = int(td.get("map_index", 0))
		var owner_nation: Dictionary = state.nations.get(owner_id, {}) as Dictionary
		var is_coastal_owner: bool = bool(owner_nation.get("is_coastal", PORT_INFO.has(tid)))
		var plan: Dictionary = StrategicRoutePlannerScript.get_country_plan(
			"free_mode", tid, owner_nation, 2 if is_coastal_owner else 0
		)
		var tank_col: Color = Color("#4CC9F0") if is_player_base else Color("#CBD5E1")

		if not plan.is_empty():
			if bool(plan.get("use_compact_symbol", false)):
				base_marks.append({"site": {"kind": "outpost", "px": plan["polylabel_px"]}, "own": is_player_base})
				_facilities_stats["compact_markers"] = int(_facilities_stats["compact_markers"]) + 1
				shown_bases += 1
				continue

			# 5A-5C. Instalações terrestres, aéreas, navais e de apoio nos lugares conferidos contra a fronteira
			var air_limit: int = 0
			var nav_limit: int = 0
			var sites: Array = TacticalMiniatureMeshes3DScript.interleave_sites(plan)
			for site_v: Variant in sites:
				var site: Dictionary = site_v as Dictionary
				var kind: String = str(site.get("kind", "depot"))
				var family: String = str((TacticalMiniatureMeshes3DScript.FACILITIES[kind] as Dictionary)["family"])
				base_marks.append({"site": site, "own": is_player_base})
				_facilities_stats[family] = int(_facilities_stats[family]) + 1
				shown_bases += 1
				if family == "airbases":
					air_limit += 1
				elif family == "navals":
					nav_limit += 1
				# Tanque em patrulha: todas as bases blindadas do jogador e a principal dos demais países
				if kind == "depot" or (kind == "outpost" and is_player_base):
					_add_depot_patrol(site, map_idx, tank_col, shown_bases)

			# 5D. Patrulha Aérea Soberana de Caça Militar (Decolagem -> Perímetro -> Pouso em Base Aérea!)
			var air_wps_raw: Array = plan.get("air_patrol_waypoints_px", []) as Array
			if air_wps_raw.size() >= 2 and air_limit > 0 and (is_player_base or _air_patrol_agents.size() < air_patrol_budget):
				var air_pts: Array[Vector3] = []
				for wp_v: Variant in air_wps_raw:
					var wp_arr: Array = wp_v as Array
					if wp_arr.size() >= 2:
						air_pts.append(px_to_3d(Vector2(float(wp_arr[0]), float(wp_arr[1])), 0.24))
				if air_pts.size() >= 2:
					var fighter_col: Color = Color("#38BDF8") if is_player_base else Color("#94A3B8")
					var fighter_actor: Node3D = TacticalMiniatureMeshes3DScript.create_military_fighter_actor(fighter_col, FREE_MODE_ERA, _detail_high_static, TacticalMiniatureMeshes3DScript.SCALE_FIGHTER, true)
					_troops_root.add_child(fighter_actor)
					_add_zoom_unit(fighter_actor, 1.0)
					_facilities_stats["military_fighters"] = int(_facilities_stats["military_fighters"]) + 1
					_facilities_stats["air_patrols"] = int(_facilities_stats["air_patrols"]) + 1
					_air_patrol_agents.append({
						"actor": fighter_actor,
						"pts": air_pts,
						"total_len": maxf(0.01, _polyline_length(air_pts)),
						"phase": float(_air_patrol_agents.size()) * 0.27,
						"speed": 0.072 if is_player_base else 0.058
					})

			# 5E. Patrulha Naval Costeira (Estaleiro -> Águas Navegáveis -> Retorno/Atracação!)
			var nav_wps_raw: Array = plan.get("naval_patrol_waypoints_px", []) as Array
			if is_coastal_owner and nav_wps_raw.size() >= 2 and nav_limit > 0 and (is_player_base or _naval_patrol_agents.size() < naval_patrol_budget):
				var nav_pts: Array[Vector3] = []
				for nw_v: Variant in nav_wps_raw:
					var nw_arr: Array = nw_v as Array
					if nw_arr.size() >= 2:
						nav_pts.append(px_to_3d(Vector2(float(nw_arr[0]), float(nw_arr[1])), 0.052))
				if nav_pts.size() >= 2:
					var navy_col: Color = Color("#60A5FA") if is_player_base else Color("#94A3B8")
					var navy_ship: Node3D = _create_ship_actor(navy_col)
					_add_zoom_unit(navy_ship, TacticalMiniatureMeshes3DScript.SCALE_WARSHIP)
					_troops_root.add_child(navy_ship)
					_facilities_stats["naval_patrols"] = int(_facilities_stats["naval_patrols"]) + 1
					_naval_patrol_agents.append({
						"actor": navy_ship,
						"pts": nav_pts,
						"total_len": maxf(0.01, _polyline_length(nav_pts)),
						"phase": float(_naval_patrol_agents.size()) * 0.31,
						"speed": 0.048 if is_player_base else 0.038
					})

	_process(0.0)


## Tanque que sai do pátio da base, patrulha dentro da fronteira e volta.
func _add_depot_patrol(site: Dictionary, map_idx: int, tank_col: Color, order: int) -> void:
	# Todas as bases blindadas são desenhadas com uma estrada reta que sai do meio pelo portão de baixo
	var art_w: float = float((site["art"] as Array)[2]) if site.has("art") else 20.0
	var center_3d: Vector3 = px_to_3d(BaseArtLayerScript.get_site_px(site), 0.062)
	var step: Vector3 = Vector3(0.0, 0.0, art_w * PX_TO_3D)
	var p_home: Vector3 = center_3d + step * 0.06
	var can_patrol: bool = _is_3d_point_inside_country(center_3d + step * 0.62, map_idx)
	var p_post: Vector3 = center_3d + step * (0.60 if can_patrol else 0.30)
	var tr_actor: Node3D = _create_tank_actor(tank_col)
	# Mesmo tamanho dos tanques desenhados nesta base
	var drawn_len: float = art_w * (0.075 if str(site["kind"]) == "depot" else 0.11)
	tr_actor.scale = Vector3.ONE * (drawn_len / TacticalMiniatureMeshes3DScript.TANK_LENGTH_PX)
	_patrol_root.add_child(tr_actor)
	_place_facing_forward(tr_actor, p_home, p_post)
	_troop_markers.append({
		"actor": tr_actor,
		"turret": tr_actor.get_node_or_null("TurretPivot"),
		"p_home": p_home,
		"p_ctrl": p_home.lerp(p_post, 0.5),
		"p_post": p_post,
		"heading": Vector3.BACK,
		"can_patrol": true,
		"center": center_3d,
		"phase": float(order) * 1.37
	})


## Atualiza as frentes sem reconstruir o resto do mapa (também a cada semana de combate).
func sync_wars(state: RefCounted) -> void:
	if _war_root == null:
		return
	_ensure_hitgrid_geo_cache()
	if _war_hulls.is_empty():
		_war_hulls = BattlefrontGeometryScript.build_hulls(_hitgrid_bytes, 40)
	_war_root.call(
		"sync_wars", BattlefrontGeometryScript.collect_free_mode_wars(state, _anchors, _war_hulls), _hitgrid_bytes,
		FREE_MODE_ERA, _detail_high_static, BattlefrontGeometryScript.collect_free_mode_outcomes(state, _anchors)
	)


## Move as frentes já desenhadas, sem reconstruir o mapa. Valores de -1 a +1 por guerra.
func set_front_progress(shown: Dictionary) -> void:
	if _war_root != null:
		_war_root.call("set_progress", shown)


func get_front_ground_positions() -> Dictionary:
	return _war_root.call("get_front_positions") as Dictionary if _war_root != null else {}


func _process(delta: float) -> void:
	if DisplayServer.get_name() == "headless":
		return
	_anim_time += delta * _speed_scale

	# 1. Trade Ships & Commercial/Passenger Flights (Nose-Forward Outbound & Return, Pacific Wrap Seamless!)
	for ag_v: Variant in _trade_agents:
		var ag: Dictionary = ag_v as Dictionary
		var segs: Array = ag["segs"] as Array
		var lens: Array = ag["seg_lens"] as Array
		var total_len: float = float(ag["total_len"])
		var raw_u: float = fmod(_anim_time * float(ag["speed"]) + float(ag["phase"]), 2.0)
		var outbound: bool = (raw_u <= 1.0)
		var u: float = raw_u if outbound else (2.0 - raw_u)
		var pair: Array[Vector3] = _sample_wrapped_segments(segs, lens, total_len, u, outbound)
		var actor: Node3D = ag["actor"] as Node3D
		if is_instance_valid(actor) and pair.size() == 2:
			_place_facing_forward(actor, pair[0], pair[1])

	# 2. Diplomatic Flights (Nose-Forward one-way arc)
	var alive_dip: Array = []
	for d_v: Variant in _diplomatic_agents:
		var d: Dictionary = d_v as Dictionary
		d["t"] = float(d["t"]) + delta
		var frac: float = clampf(float(d["t"]) / float(d["duration"]), 0.0, 1.0)
		var pair_d: Array[Vector3] = _sample_wrapped_segments(d["segs"] as Array, d["seg_lens"] as Array, float(d["total_len"]), frac, true)
		var act_d: Node3D = d["actor"] as Node3D
		if is_instance_valid(act_d) and pair_d.size() == 2:
			_place_facing_forward(act_d, pair_d[0], pair_d[1])
		if frac < 1.0:
			alive_dip.append(d)
		else:
			if is_instance_valid(d["line"] as Object):
				(d["line"] as Node).queue_free()
			if is_instance_valid(act_d):
				act_d.queue_free()
	_diplomatic_agents = alive_dip

	# 3. Frentes de batalha
	_war_root.call("advance", delta * _speed_scale)

	# 4. Garrison Tanks at Military Hangars (Parked & Scanning -> Organic Patrol Lane -> Pause -> Return to Hangar!)
	for tm_v: Variant in _troop_markers:
		var tm: Dictionary = tm_v as Dictionary
		var act: Node3D = tm["actor"] as Node3D
		if not is_instance_valid(act):
			continue
		var p_home: Vector3 = tm.get("p_home", tm["center"]) as Vector3
		var can_pat: bool = bool(tm.get("can_patrol", true))
		var is_parked: bool = not can_pat
		if can_pat:
			var p_ctrl: Vector3 = tm.get("p_ctrl", p_home + Vector3(0.08, 0.0, 0.04)) as Vector3
			var p_post: Vector3 = tm.get("p_post", p_home + Vector3(0.16, 0.0, 0.0)) as Vector3
			var cyc: float = fmod(_anim_time * 0.12 + float(tm["phase"]), 1.0)
			var t_curve: float = 0.0
			var moving_out: bool = true
			if cyc < 0.38:
				t_curve = 0.0
				is_parked = true
			elif cyc < 0.58:
				var u_out: float = (cyc - 0.38) / 0.20
				t_curve = u_out * u_out * (3.0 - 2.0 * u_out)
				moving_out = true
			elif cyc < 0.80:
				t_curve = 1.0
				is_parked = true
			else:
				var u_in: float = (cyc - 0.80) / 0.20
				t_curve = 1.0 - (u_in * u_in * (3.0 - 2.0 * u_in))
				moving_out = false
			var inv_t: float = 1.0 - t_curve
			var pos_now: Vector3 = p_home * (inv_t * inv_t) + p_ctrl * (2.0 * inv_t * t_curve) + p_post * (t_curve * t_curve)
			var tan_v: Vector3 = 2.0 * (1.0 - t_curve) * (p_ctrl - p_home) + 2.0 * t_curve * (p_post - p_ctrl)
			if not moving_out and not is_parked:
				tan_v = -tan_v
			if tan_v.length_squared() < 0.00001:
				tan_v = tm.get("heading", Vector3.FORWARD) as Vector3
			_place_facing_forward(act, pos_now, pos_now + tan_v.normalized() * 0.10)
		else:
			var h_dir: Vector3 = tm.get("heading", Vector3.FORWARD) as Vector3
			_place_facing_forward(act, p_home, p_home + h_dir * 0.10)

		var tur: Node3D = tm.get("turret", null) as Node3D
		if tur != null and is_instance_valid(tur):
			var scan_amp: float = 0.58 if is_parked else 0.16
			tur.rotation.y = sin(_anim_time * 1.15 + float(tm["phase"]) * 3.0) * scan_amp

	# 5. Dynamic Sovereign Air Force Fighter Patrols (Takeoff -> Perimeter Patrol -> Landing at Base!)
	for ap_v: Variant in _air_patrol_agents:
		var ap: Dictionary = ap_v as Dictionary
		var f_act: Node3D = ap["actor"] as Node3D
		var pts: Array[Vector3] = ap["pts"] as Array[Vector3]
		if not is_instance_valid(f_act) or pts.size() < 2:
			continue
		var t_len: float = float(ap["total_len"])
		var raw_cyc: float = fmod(_anim_time * float(ap["speed"]) + float(ap["phase"]), 2.0)
		var out_dir: bool = (raw_cyc <= 1.0)
		var phase_u: float = raw_cyc if out_dir else (2.0 - raw_cyc)
		var flight_u: float = clampf((phase_u - 0.12) / 0.76, 0.0, 1.0)
		var alt_factor: float = sin(flight_u * PI)
		var d_now: float = flight_u * t_len
		var eps_a: float = minf(0.10, maxf(0.01, t_len * 0.04))
		var p_now: Vector3 = _sample_polyline_by_dist(pts, d_now)
		p_now.y = 0.088 + 0.18 * clampf(alt_factor * 2.2, 0.0, 1.0)
		var p_nxt: Vector3 = _sample_polyline_by_dist(pts, minf(t_len, d_now + eps_a)) if out_dir else _sample_polyline_by_dist(pts, maxf(0.0, d_now - eps_a))
		p_nxt.y = p_now.y
		_place_facing_forward(f_act, p_now, p_nxt)

	# 6. Dynamic Coastal Navy Warship Patrols (Shipyard Dock -> Navigable Coast -> Return & Dock!)
	for np_v: Variant in _naval_patrol_agents:
		var np: Dictionary = np_v as Dictionary
		var s_act: Node3D = np["actor"] as Node3D
		var n_pts: Array[Vector3] = np["pts"] as Array[Vector3]
		if not is_instance_valid(s_act) or n_pts.size() < 2:
			continue
		var n_len: float = float(np["total_len"])
		var raw_nc: float = fmod(_anim_time * float(np["speed"]) + float(np["phase"]), 2.0)
		var n_out: bool = (raw_nc <= 1.0)
		var n_u: float = raw_nc if n_out else (2.0 - raw_nc)
		var sail_u: float = clampf((n_u - 0.16) / 0.68, 0.0, 1.0)
		var dn_now: float = sail_u * n_len
		var eps_n: float = minf(0.09, maxf(0.01, n_len * 0.04))
		var pn_now: Vector3 = _sample_polyline_by_dist(n_pts, dn_now)
		var pn_nxt: Vector3 = _sample_polyline_by_dist(n_pts, minf(n_len, dn_now + eps_n)) if n_out else _sample_polyline_by_dist(n_pts, maxf(0.0, dn_now - eps_n))
		_place_facing_forward(s_act, pn_now, pn_nxt)


func get_route_counts() -> Dictionary:
	return {
		"trade_and_civil": _trade_agents.size(),
		"diplomatic": _diplomatic_agents.size(),
		"war": int(_war_root.call("get_war_count")) if _war_root != null else 0,
		"troops": _troop_markers.size()
	}


## Computes a guaranteed 100% WATER-ONLY maritime route using 256x128 land/sea A* with Pacific ±180° wrap-around!
func build_ocean_route_3d(port_a: String, port_b: String) -> Array[Vector3]:
	_ensure_ocean_mask()
	var cache_key: String = "%s>%s" % [port_a, port_b]
	if _route_cache.has(cache_key):
		return (_route_cache[cache_key] as Array[Vector3]).duplicate()

	var info_a: Dictionary = PORT_INFO.get(port_a, {"ll": Vector2(-46.0, -24.2)}) as Dictionary
	var info_b: Dictionary = PORT_INFO.get(port_b, {"ll": Vector2(-6.2, 35.9)}) as Dictionary
	var ll_a: Vector2 = info_a["ll"] as Vector2
	var ll_b: Vector2 = info_b["ll"] as Vector2
	var start_g: Vector2i = _lonlat_to_ocean_cell(ll_a.x, ll_a.y)
	var goal_g: Vector2i = _lonlat_to_ocean_cell(ll_b.x, ll_b.y)

	var cells: Array[Vector2i] = _astar_ocean_grid(start_g, goal_g)
	var pts: Array[Vector3] = []
	if cells.is_empty():
		pts.append(_grid_to_3d(start_g.x, start_g.y, 0.05))
		pts.append(_grid_to_3d(goal_g.x, goal_g.y, 0.05))
	else:
		# Keep every point on water cells, lightly decimating redundant collinear steps
		var simplified: Array[Vector2i] = [cells[0]]
		for i: int in range(1, cells.size() - 1):
			var prev: Vector2i = simplified[simplified.size() - 1]
			var cur: Vector2i = cells[i]
			var nxt: Vector2i = cells[i + 1]
			var d1x: int = cur.x - prev.x
			var d2x: int = nxt.x - cur.x
			var wraps: bool = (absi(d1x) > 1 or absi(d2x) > 1)
			var same_dir: bool = (not wraps and d1x == d2x and (cur.y - prev.y) == (nxt.y - cur.y))
			if not same_dir:
				simplified.append(cur)
		if cells.size() > 1:
			simplified.append(cells[cells.size() - 1])

		for g: Vector2i in simplified:
			pts.append(_grid_to_3d(g.x, g.y, 0.05))

		# Gentle 1-pass water-safe smoothing (only moves a vertex if it & both half-segments stay strictly in ocean!)
		if pts.size() >= 4:
			var smoothed: Array[Vector3] = pts.duplicate()
			for i: int in range(1, pts.size() - 1):
				var p_prev: Vector3 = pts[i - 1]
				var p_cur: Vector3 = pts[i]
				var p_next: Vector3 = pts[i + 1]
				if absf(p_cur.x - p_prev.x) > WORLD_W * 0.5 or absf(p_next.x - p_cur.x) > WORLD_W * 0.5:
					continue
				var cand: Vector3 = p_prev * 0.25 + p_cur * 0.50 + p_next * 0.25
				if is_world_point_ocean(cand) and is_world_point_ocean(p_prev.lerp(cand, 0.5)) and is_world_point_ocean(cand.lerp(p_next, 0.5)):
					smoothed[i] = cand
			pts = smoothed

	_route_cache[cache_key] = pts.duplicate()
	return pts


static func _astar_ocean_grid(start: Vector2i, goal: Vector2i) -> Array[Vector2i]:
	var total: int = OCEAN_W * OCEAN_H
	var start_i: int = start.y * OCEAN_W + start.x
	var goal_i: int = goal.y * OCEAN_W + goal.x
	if start_i == goal_i:
		return [start]

	var g_score: PackedFloat32Array = PackedFloat32Array()
	g_score.resize(total)
	g_score.fill(1e20)

	var came_from: PackedInt32Array = PackedInt32Array()
	came_from.resize(total)
	came_from.fill(-1)

	var closed: PackedByteArray = PackedByteArray()
	closed.resize(total)
	closed.fill(0)

	# Binary Min-Heap stored as parallel PackedInt32Array (node) + PackedFloat32Array (f-score)
	var heap_nodes: Array[int] = []
	var heap_f: Array[float] = []

	g_score[start_i] = 0.0
	heap_nodes.append(start_i)
	heap_f.append(_ocean_heuristic(start.x, start.y, goal.x, goal.y))

	const DIRS_X: Array[int] = [-1, 1, 0, 0, -1, 1, -1, 1]
	const DIRS_Y: Array[int] = [0, 0, -1, 1, -1, -1, 1, 1]
	const DIRS_COST: Array[float] = [1.0, 1.0, 1.0, 1.0, 1.41421356, 1.41421356, 1.41421356, 1.41421356]

	var found: bool = false
	while not heap_nodes.is_empty():
		# Pop min from binary heap
		var cur: int = heap_nodes[0]
		var last_n: int = heap_nodes.pop_back()
		var last_f: float = heap_f.pop_back()
		if not heap_nodes.is_empty():
			heap_nodes[0] = last_n
			heap_f[0] = last_f
			var p: int = 0
			var sz: int = heap_nodes.size()
			while true:
				var l: int = p * 2 + 1
				var r: int = l + 1
				var sm: int = p
				if l < sz and heap_f[l] < heap_f[sm]:
					sm = l
				if r < sz and heap_f[r] < heap_f[sm]:
					sm = r
				if sm == p:
					break
				var tn: int = heap_nodes[p]
				var tf: float = heap_f[p]
				heap_nodes[p] = heap_nodes[sm]
				heap_f[p] = heap_f[sm]
				heap_nodes[sm] = tn
				heap_f[sm] = tf
				p = sm

		if closed[cur] != 0:
			continue
		closed[cur] = 1
		if cur == goal_i:
			found = true
			break

		var cx: int = cur % OCEAN_W
		@warning_ignore("integer_division")
		var cy: int = cur / OCEAN_W
		var base_g: float = g_score[cur]

		for d: int in range(8):
			var dx: int = DIRS_X[d]
			var dy: int = DIRS_Y[d]
			var ny: int = cy + dy
			if ny < 0 or ny >= OCEAN_H:
				continue
			var nx: int = (cx + dx + OCEAN_W) % OCEAN_W
			var ni: int = ny * OCEAN_W + nx
			if closed[ni] != 0 or _ocean_mask[ni] != 0:
				continue
			# Prevent diagonal corner-cutting across land pixels/islands!
			if dx != 0 and dy != 0:
				if _ocean_mask[cy * OCEAN_W + nx] != 0 or _ocean_mask[ny * OCEAN_W + cx] != 0:
					continue
			var step_g: float = base_g + DIRS_COST[d] + _coast_penalty[ni]
			if step_g < g_score[ni]:
				g_score[ni] = step_g
				came_from[ni] = cur
				var nf: float = step_g + _ocean_heuristic(nx, ny, goal.x, goal.y)
				# Push onto binary min-heap
				heap_nodes.append(ni)
				heap_f.append(nf)
				var c: int = heap_nodes.size() - 1
				while c > 0:
					@warning_ignore("integer_division")
					var par: int = (c - 1) / 2
					if heap_f[c] >= heap_f[par]:
						break
					var tn2: int = heap_nodes[par]
					var tf2: float = heap_f[par]
					heap_nodes[par] = heap_nodes[c]
					heap_f[par] = heap_f[c]
					heap_nodes[c] = tn2
					heap_f[c] = tf2
					c = par

	if not found:
		return []

	var rev: Array[Vector2i] = []
	var k: int = goal_i
	while k != -1:
		var kx: int = k % OCEAN_W
		@warning_ignore("integer_division")
		var ky: int = k / OCEAN_W
		rev.append(Vector2i(kx, ky))
		if k == start_i:
			break
		k = came_from[k]
	rev.reverse()
	return rev


static func _ocean_heuristic(x0: int, y0: int, x1: int, y1: int) -> float:
	var dx: int = absi(x1 - x0)
	dx = mini(dx, OCEAN_W - dx) # Horizontal wrap-around across the Pacific antimeridian (±180°)
	var dy: int = absi(y1 - y0)
	return float(maxi(dx, dy)) + 0.41421356 * float(mini(dx, dy))


## Splits a polyline cleanly at any horizontal Pacific wrap jump so ribbons NEVER draw across continents!
static func _split_wrapped_segments(pts: Array[Vector3]) -> Array:
	var segs: Array = []
	if pts.is_empty():
		return segs
	var cur: Array[Vector3] = [pts[0]]
	for i: int in range(1, pts.size()):
		var prev: Vector3 = pts[i - 1]
		var nxt: Vector3 = pts[i]
		if absf(nxt.x - prev.x) > WORLD_W * 0.5:
			# Exiting left edge (x -> 0.0) and entering right edge (x -> WORLD_W), or vice versa
			var exit_left: bool = (prev.x < WORLD_W * 0.5)
			var d_prev: float = prev.x if exit_left else (WORLD_W - prev.x)
			var d_nxt: float = (WORLD_W - nxt.x) if exit_left else nxt.x
			var frac: float = d_prev / maxf(0.0001, d_prev + d_nxt)
			var edge_z: float = lerpf(prev.z, nxt.z, frac)
			var edge_y: float = lerpf(prev.y, nxt.y, frac)
			var exit_pt: Vector3 = Vector3(0.0 if exit_left else WORLD_W, edge_y, edge_z)
			var enter_pt: Vector3 = Vector3(WORLD_W if exit_left else 0.0, edge_y, edge_z)
			cur.append(exit_pt)
			if cur.size() >= 2:
				segs.append(cur)
			cur = [enter_pt, nxt]
		else:
			cur.append(nxt)
	if cur.size() >= 2:
		segs.append(cur)
	return segs


static func _polyline_length(pts: Array[Vector3]) -> float:
	var total: float = 0.0
	for i: int in range(pts.size() - 1):
		total += pts[i].distance_to(pts[i + 1])
	return total


static func _sample_polyline_by_dist(pts: Array[Vector3], dist: float) -> Vector3:
	if pts.is_empty():
		return Vector3.ZERO
	if pts.size() == 1 or dist <= 0.0:
		return pts[0]
	var acc: float = 0.0
	for i: int in range(pts.size() - 1):
		var seg_d: float = pts[i].distance_to(pts[i + 1])
		if acc + seg_d >= dist and seg_d > 0.00001:
			var t: float = clampf((dist - acc) / seg_d, 0.0, 1.0)
			return pts[i].lerp(pts[i + 1], t)
		acc += seg_d
	return pts[pts.size() - 1]


static func _sample_wrapped_segments(segs: Array, seg_lens: Array, total_len: float, u: float, outbound: bool) -> Array[Vector3]:
	if segs.is_empty():
		return []
	var target_d: float = clampf(u, 0.0, 1.0) * total_len
	var acc: float = 0.0
	var chosen_idx: int = segs.size() - 1
	var local_d: float = 0.0
	for i: int in range(segs.size()):
		var sl: float = float(seg_lens[i]) if i < seg_lens.size() else 0.01
		if target_d <= acc + sl or i == segs.size() - 1:
			chosen_idx = i
			local_d = clampf(target_d - acc, 0.0, sl)
			break
		acc += sl
	var seg: Array[Vector3] = segs[chosen_idx] as Array[Vector3]
	var slen: float = float(seg_lens[chosen_idx]) if chosen_idx < seg_lens.size() else 0.01
	var eps: float = minf(0.12, maxf(0.01, slen * 0.04))
	var pos_now: Vector3 = _sample_polyline_by_dist(seg, local_d)
	var pos_next: Vector3 = pos_now
	if outbound:
		if local_d + eps <= slen:
			pos_next = _sample_polyline_by_dist(seg, local_d + eps)
		else:
			# Right at segment exit: keep exact tangent direction so ship stays nose-forward across the wrap edge!
			var prev_p: Vector3 = _sample_polyline_by_dist(seg, maxf(0.0, local_d - eps))
			pos_next = pos_now + (pos_now - prev_p)
	else:
		if local_d - eps >= 0.0:
			pos_next = _sample_polyline_by_dist(seg, local_d - eps)
		else:
			var ahead_p: Vector3 = _sample_polyline_by_dist(seg, minf(slen, local_d + eps))
			pos_next = pos_now + (pos_now - ahead_p)
	return [pos_now, pos_next]


static func _place_facing_forward(actor: Node3D, pos: Vector3, next_pos: Vector3) -> void:
	actor.position = pos
	var dx: float = next_pos.x - pos.x
	var dz: float = next_pos.z - pos.z
	if dx * dx + dz * dz > 0.000001:
		# Local -Z points strictly toward next_pos while PRESERVING actor.scale 100% (works in or out of tree!)
		actor.rotation = Vector3(0.0, atan2(-dx, -dz), 0.0)


static func _make_flat_sprite(tex_path: String, px_size: float, tint: Color, priority: int) -> Sprite3D:
	var sp: Sprite3D = Sprite3D.new()
	# AXIS_Y aligns the top of the sprite (nose/bow/cannon) strictly to local -Z, matching look_at_from_position!
	sp.axis = Vector3.AXIS_Y
	sp.pixel_size = px_size
	sp.shaded = false
	sp.transparent = true
	sp.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED
	sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	sp.modulate = tint
	sp.render_priority = priority
	var tex: Texture2D = ResourceCacheScript.get_texture(tex_path)
	if tex != null:
		sp.texture = tex
	return sp


static func _ensure_hitgrid_geo_cache() -> void:
	if not _country_geo_cache.is_empty():
		return
	if _hitgrid_bytes.is_empty() and FileAccess.file_exists(FREE_HITGRID_PATH):
		_hitgrid_bytes = FileAccess.get_file_as_bytes(FREE_HITGRID_PATH)
	if _hitgrid_bytes.size() != HITGRID_W * HITGRID_H:
		return
	var interior_by_idx: Dictionary = {}
	var counts: Dictionary = {}
	for gy: int in range(1, HITGRID_H - 1):
		var row: int = gy * HITGRID_W
		for gx: int in range(1, HITGRID_W - 1):
			var idx: int = int(_hitgrid_bytes[row + gx])
			if idx < 1 or idx > 40:
				continue
			counts[idx] = int(counts.get(idx, 0)) + 1
			# Strictly interior pixel (all 4 cardinal neighbors belong to same country!)
			if int(_hitgrid_bytes[row + gx - 1]) == idx and int(_hitgrid_bytes[row + gx + 1]) == idx and int(_hitgrid_bytes[row - HITGRID_W + gx]) == idx and int(_hitgrid_bytes[row + HITGRID_W + gx]) == idx:
				if not interior_by_idx.has(idx):
					interior_by_idx[idx] = []
				(interior_by_idx[idx] as Array).append(Vector2i(gx, gy))
	for idx_v: Variant in counts.keys():
		var idx: int = int(idx_v)
		var px_cnt: int = int(counts[idx])
		var span_px: float = sqrt(float(maxi(1, px_cnt))) * 4.0
		# Proportional scale: Turkey (~55px span) -> ~0.48x (fits comfortably inside Anatolia!), Russia -> 0.84x with 5 hangars!
		var b_scale: float = clampf(span_px / 112.0, 0.34, 0.86)
		var h_cnt: int = 1
		if px_cnt >= 3200:
			h_cnt = 5 # Russia
		elif px_cnt >= 1650:
			h_cnt = 4 # USA, China, Canada
		elif px_cnt >= 950:
			h_cnt = 3 # Brazil, Australia, India
		elif px_cnt >= 420:
			h_cnt = 2 # Argentina, Kazakhstan, Saudi Arabia, Mexico, Indonesia
		var pts: Array = interior_by_idx.get(idx, []) as Array
		pts.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.x < b.x if a.x != b.x else a.y < b.y)
		_country_geo_cache[idx] = {
			"pixel_count": px_cnt,
			"span_px": span_px,
			"base_scale": b_scale,
			"hangar_count": h_cnt,
			"interior_pts": pts
		}


static func _get_country_geo_metrics(map_idx: int, _fallback_px: Vector2) -> Dictionary:
	_ensure_hitgrid_geo_cache()
	if _country_geo_cache.has(map_idx):
		return _country_geo_cache[map_idx] as Dictionary
	return {"pixel_count": 120, "span_px": 44.0, "base_scale": 0.44, "hangar_count": 1, "interior_pts": []}


static func _pick_spread_interior_sites(map_idx: int, desired_count: int, fallback_px: Vector2) -> Array:
	_ensure_hitgrid_geo_cache()
	if not _country_geo_cache.has(map_idx):
		return [fallback_px]
	var pts: Array = (_country_geo_cache[map_idx] as Dictionary).get("interior_pts", []) as Array
	if pts.is_empty():
		return [fallback_px]
	var k: int = clampi(desired_count, 1, mini(5, pts.size()))
	var out: Array = []
	var n: int = pts.size()
	for i: int in range(k):
		var seg_start: int = int(floorf(float(i) * float(n) / float(k)))
		var seg_end: int = maxi(seg_start + 1, int(floorf(float(i + 1) * float(n) / float(k))))
		var sum_x: float = 0.0
		var sum_y: float = 0.0
		var seg_cnt: int = 0
		for j: int in range(seg_start, mini(seg_end, n)):
			var p: Vector2i = pts[j] as Vector2i
			sum_x += float(p.x)
			sum_y += float(p.y)
			seg_cnt += 1
		var cx: float = sum_x / float(maxi(1, seg_cnt))
		var cy: float = sum_y / float(maxi(1, seg_cnt))
		var best_p: Vector2i = pts[clampi(int((seg_start + seg_end) / 2), 0, n - 1)] as Vector2i
		var best_d2: float = 1e12
		var stride: int = maxi(1, int(seg_cnt / 48))
		for j2: int in range(seg_start, mini(seg_end, n), stride):
			var q: Vector2i = pts[j2] as Vector2i
			var d2: float = (float(q.x) - cx) * (float(q.x) - cx) + (float(q.y) - cy) * (float(q.y) - cy)
			if d2 < best_d2:
				best_d2 = d2
				best_p = q
		out.append(Vector2((float(best_p.x) + 0.5) * (LOGICAL_W / float(HITGRID_W)), (float(best_p.y) + 0.5) * (LOGICAL_H / float(HITGRID_H))))
	return out


static func _is_3d_point_inside_country(pt3: Vector3, map_idx: int) -> bool:
	if map_idx < 1 or _hitgrid_bytes.size() != HITGRID_W * HITGRID_H:
		return false
	var gx: int = clampi(int(roundf((pt3.x / WORLD_W) * float(HITGRID_W - 1))), 0, HITGRID_W - 1)
	var gy: int = clampi(int(roundf((pt3.z / (LOGICAL_H * PX_TO_3D)) * float(HITGRID_H - 1))), 0, HITGRID_H - 1)
	return int(_hitgrid_bytes[gy * HITGRID_W + gx]) == map_idx


static func _create_ship_actor(tint: Color, kind: String = "warship") -> Node3D:
	var bundle: Dictionary = TacticalMiniatureMeshes3DScript.create_ship_actor(tint, _detail_high_static, 1.0, FREE_MODE_ERA, kind)
	return bundle["root"] as Node3D


static func _create_plane_actor(_tex_path: String, _px_size: float, tint: Color, _prio: int) -> Node3D:
	if _tex_path == TEX_AIR_WAR:
		return TacticalMiniatureMeshes3DScript.create_military_fighter_actor(tint, FREE_MODE_ERA, _detail_high_static, TacticalMiniatureMeshes3DScript.SCALE_FIGHTER, true)
	var is_diplomatic: bool = (_prio >= 12)
	return TacticalMiniatureMeshes3DScript.create_commercial_airliner_actor(tint, is_diplomatic, _detail_high_static, TacticalMiniatureMeshes3DScript.SCALE_AIRLINER, true)


static func _create_tank_actor(armor_color: Color) -> Node3D:
	return TacticalMiniatureMeshes3DScript.create_tank_actor(armor_color, _detail_high_static, 1.0, FREE_MODE_ERA)


func _compute_signature(state: RefCounted) -> String:
	var pn: Dictionary = state.nations.get(state.player_country_id, {}) as Dictionary
	var parts: Array[String] = [
		state.player_country_id, str(state.treaties.size()), str(state.active_wars.size()),
		# O número de bases depende da indústria, das divisões e do território do jogador
		"B%d:%d:%d" % [int(float(pn.get("industry", 0.0)) / 8.0), int(pn.get("divisions", 0)), state.get_owned_territories(state.player_country_id).size()]
	]
	for tr_v: Variant in state.treaties:
		var tr: Dictionary = tr_v as Dictionary
		if str(tr.get("status", "")) == "active":
			parts.append("%s-%s" % [str(tr.get("party_a", "")), str(tr.get("party_b", ""))])
	return "|".join(PackedStringArray(parts))


func _get_country_px(cid: String) -> Vector2:
	if _anchors.has(cid):
		var px_d: Dictionary = (_anchors[cid] as Dictionary).get("pixel", {}) as Dictionary
		return Vector2(float(px_d.get("x", 1024.0)), float(px_d.get("y", 512.0)))
	if PORT_INFO.has(cid):
		var ll: Vector2 = (PORT_INFO[cid] as Dictionary)["ll"] as Vector2
		return lonlat_to_px(ll.x, ll.y)
	return Vector2(1024.0, 512.0)


func _build_arc_3d(p0: Vector2, p1: Vector2, peak_h: float, steps: int) -> Array[Vector3]:
	var pts: Array[Vector3] = []
	var mid: Vector2 = (p0 + p1) * 0.5
	var ctrl: Vector2 = mid + Vector2(0.0, -clampf(p0.distance_to(p1) * 0.10, 14.0, 62.0))
	for i: int in range(steps + 1):
		var t: float = float(i) / float(steps)
		var inv: float = 1.0 - t
		var q: Vector2 = p0 * (inv * inv) + ctrl * (2.0 * inv * t) + p1 * (t * t)
		var h: float = 0.08 + sin(t * PI) * peak_h
		pts.append(px_to_3d(q, h))
	return pts


func _make_route_ribbons(segs: Array, col: Color, half_w: float) -> Node3D:
	var root: Node3D = Node3D.new()
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(col.r, col.g, col.b, 0.31)
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	# A malha é só a linha do meio; a largura vem do material e acompanha o zoom
	mat.grow = true
	mat.grow_amount = half_w * _unit_zoom
	_zoom_lines.append([mat, half_w])

	for seg_v: Variant in segs:
		var pts: Array[Vector3] = seg_v as Array[Vector3]
		if pts.size() < 2:
			continue
		var mi: MeshInstance3D = MeshInstance3D.new()
		var st: SurfaceTool = SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
		for i: int in range(pts.size()):
			var p: Vector3 = pts[i]
			var tan_v: Vector3 = (pts[mini(i + 1, pts.size() - 1)] - pts[maxi(i - 1, 0)])
			var side: Vector3 = Vector3(-tan_v.z, 0.0, tan_v.x).normalized()
			if side.length_squared() < 0.000001:
				side = Vector3.RIGHT
			st.set_normal(-side)
			st.add_vertex(p)
			st.set_normal(side)
			st.add_vertex(p)
		mi.mesh = st.commit()
		mi.material_override = mat
		root.add_child(mi)
	return root


func _clear_node(n: Node) -> void:
	for ch: Node in n.get_children():
		n.remove_child(ch)
		ch.queue_free()
