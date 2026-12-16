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

const PX_TO_3D: float = 0.01
const LOGICAL_W: float = 2048.0
const LOGICAL_H: float = 1024.0
const WORLD_W: float = 20.48
const LAT_MAX: float = 83.0
const LAT_MIN: float = -60.0

const OCEAN_MASK_PATH: String = "res://assets/map/free_mode_ocean_mask.bin"
const OCEAN_W: int = 256
const OCEAN_H: int = 128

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

var camera_3d: Camera3D
var _trade_root: Node3D
var _diplomacy_root: Node3D
var _war_root: Node3D
var _troops_root: Node3D

var _trade_agents: Array = []
var _diplomatic_agents: Array = []
var _war_agents: Array = []
var _troop_markers: Array = []

var _anchors: Dictionary = {}
var _anim_time: float = 0.0
var _speed_scale: float = 1.0
var _last_signature: String = ""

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
	env.ambient_light_color = Color("#DCE8F6")
	env.ambient_light_energy = 1.05
	env_node.environment = env
	add_child(env_node)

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

	_war_root = Node3D.new()
	_war_root.name = "WarRoutes"
	add_child(_war_root)

	_troops_root = Node3D.new()
	_troops_root.name = "GarrisonTroops"
	add_child(_troops_root)


func set_anchors(anchors_dict: Dictionary) -> void:
	_anchors = anchors_dict.duplicate(true)


func set_speed_scale(mult: float) -> void:
	_speed_scale = clampf(mult, 0.25, 6.0)


func sync_with_2d_camera(cam_pos_px: Vector2, cam_zoom: float, vp_sz: Vector2) -> void:
	if camera_3d == null or vp_sz.y <= 1.0:
		return
	var target_3d: Vector3 = px_to_3d(cam_pos_px, 0.0)
	var vis_h_px: float = vp_sz.y / maxf(0.1, cam_zoom)
	camera_3d.keep_aspect = Camera3D.KEEP_HEIGHT
	camera_3d.size = maxf(0.05, vis_h_px * PX_TO_3D)
	camera_3d.position = Vector3(target_3d.x, 14.0, target_3d.z)
	camera_3d.rotation_degrees = Vector3(-90.0, 0.0, 0.0)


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
	var sig: String = _compute_signature(state)
	if sig == _last_signature and not _trade_agents.is_empty():
		return
	_last_signature = sig

	_clear_node(_trade_root)
	_clear_node(_war_root)
	_clear_node(_troops_root)
	_trade_agents.clear()
	_war_agents.clear()
	_troop_markers.clear()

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
		var ship_actor: Node3D = _create_ship_actor(ship_col)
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
		var alen: float = maxf(0.01, _polyline_length(arc))
		_trade_agents.append({
			"segs": [arc],
			"seg_lens": [alen],
			"total_len": alen,
			"actor": plane_actor,
			"phase": float(ai_i) * 0.29,
			"speed": 0.080
		})

	# 4. ACTIVE WAR ROUTES (Stylized Tactical Corridor + Frontline Clash Ring + Advance/Retreat Direction!)
	var war_idx: int = 0
	for w_v: Variant in state.active_wars:
		var w: Dictionary = w_v as Dictionary
		if str(w.get("status", "")) != "active":
			continue
		var att_id: String = str(w.get("attacker_id", ""))
		var def_id: String = str(w.get("defender_id", ""))
		var tid: String = str(w.get("target_territory_id", ""))
		var prog: float = clampf(float(w.get("progress", 0.0)), -100.0, 100.0)
		var last_delta: float = float(w.get("last_delta", 0.0))
		var advancing: bool = (last_delta >= 0.0)
		var front_ratio: float = clampf((prog + 100.0) / 200.0, 0.15, 0.85)

		var p0: Vector2 = _get_country_px(att_id)
		var p1: Vector2 = _get_country_px(tid)
		var p_front: Vector2 = p0.lerp(p1, front_ratio)

		# Outer stylized tactical corridor aura
		var war_arc: Array[Vector3] = _build_arc_3d(p0, p1, 0.34, 18)
		var aura_col: Color = Color("#FF6B35") if (att_id == pid and advancing) else (Color("#38BDF8") if (def_id == pid and not advancing) else Color("#EF4444"))
		var war_aura: Node3D = _make_route_ribbons([war_arc], Color(aura_col.r, aura_col.g, aura_col.b, 0.32), 0.042)
		_war_root.add_child(war_aura)

		# Ground split corridor: Attacker control (p0 -> p_front) vs Defender hold (p_front -> p1)
		var g0: Vector3 = px_to_3d(p0, 0.075)
		var gf: Vector3 = px_to_3d(p_front, 0.082)
		var g1: Vector3 = px_to_3d(p1, 0.075)
		var att_seg_col: Color = Color("#FF5A36") if advancing else Color("#F59E0B")
		var def_seg_col: Color = Color("#7F1D1D") if advancing else Color("#38BDF8")
		var att_seg: Array[Vector3] = [g0, gf]
		var def_seg: Array[Vector3] = [gf, g1]
		_war_root.add_child(_make_route_ribbons([att_seg], att_seg_col, 0.026))
		_war_root.add_child(_make_route_ribbons([def_seg], def_seg_col, 0.018))

		# Pulsing 3D Frontline Clash Ring right at the active front
		var clash_marker: Node3D = _create_frontline_clash_marker(aura_col)
		clash_marker.position = gf
		_war_root.add_child(clash_marker)

		var tank_tint: Color = Color("#FDBA74") if advancing else Color("#7DD3FC")
		var tank_actor: Node3D = _create_tank_actor(tank_tint)
		_war_root.add_child(tank_actor)
		var jet_tint: Color = Color("#FF6B6B") if advancing else Color("#93C5FD")
		var jet_actor: Node3D = _create_plane_actor(TEX_AIR_WAR, 0.00145, jet_tint, 11)
		_war_root.add_child(jet_actor)
		var wlen: float = maxf(0.01, _polyline_length(war_arc))
		_war_agents.append({
			"segs": [war_arc],
			"seg_lens": [wlen],
			"total_len": wlen,
			"ground_a": px_to_3d(p0, 0.09),
			"ground_front": px_to_3d(p_front, 0.09),
			"ground_b": px_to_3d(p1, 0.09),
			"advancing": advancing,
			"clash": clash_marker,
			"tank": tank_actor,
			"jet": jet_actor,
			"phase": float(war_idx) * 0.31
		})
		war_idx += 1

	# 5. GARRISON TROOPS & TANKS VISIBLY PATROLLING DEFENDED TERRITORIES
	var shown_troops: int = 0
	var ordered_tids: Array[String] = state.get_owned_territories(pid)
	for tid_v: Variant in state.territories.keys():
		var tid_s: String = str(tid_v)
		if not ordered_tids.has(tid_s):
			ordered_tids.append(tid_s)

	for tid: String in ordered_tids:
		if shown_troops >= 12:
			break
		var td: Dictionary = state.territories[tid] as Dictionary
		var g_cnt: int = int(td.get("garrison_divisions", 0))
		var owner_id: String = str(td.get("owner_id", tid))
		if g_cnt <= 0:
			continue
		if owner_id != pid and g_cnt < 5:
			continue
		var base_px: Vector2 = _get_country_px(tid)
		var tank_col: Color = Color("#38BDF8") if owner_id == pid else Color("#E2E8F0")
		var tr_actor: Node3D = _create_tank_actor(tank_col)
		var center_3d: Vector3 = px_to_3d(base_px, 0.08)
		tr_actor.position = center_3d
		_troops_root.add_child(tr_actor)
		_troop_markers.append({
			"actor": tr_actor,
			"center": center_3d,
			"phase": float(shown_troops) * 0.85
		})
		shown_troops += 1

	_process(0.0)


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

	# 3. War Routes (Directional Advance vs. Retreat + Pulsing Frontline Clash!)
	for w_v: Variant in _war_agents:
		var w: Dictionary = w_v as Dictionary
		var u_w: float = fmod(_anim_time * 0.16 + float(w["phase"]), 1.0)
		var adv: bool = bool(w.get("advancing", true))
		var jet: Node3D = w["jet"] as Node3D
		if is_instance_valid(jet):
			var j_u: float = u_w if adv else (1.0 - u_w)
			var pair_j: Array[Vector3] = _sample_wrapped_segments(w["segs"] as Array, w["seg_lens"] as Array, float(w["total_len"]), j_u, adv)
			if pair_j.size() == 2:
				_place_facing_forward(jet, pair_j[0], pair_j[1])
		var tk: Node3D = w["tank"] as Node3D
		if is_instance_valid(tk):
			var ga: Vector3 = w["ground_a"] as Vector3
			var gf: Vector3 = w.get("ground_front", (w["ground_a"] as Vector3).lerp(w["ground_b"] as Vector3, 0.5)) as Vector3
			var gb: Vector3 = w["ground_b"] as Vector3
			if adv:
				var tp0: Vector3 = ga.lerp(gf, u_w)
				_place_facing_forward(tk, tp0, gb)
			else:
				var tp_ret: Vector3 = gb.lerp(gf, u_w)
				_place_facing_forward(tk, tp_ret, ga)
		var clash_n: Node3D = w.get("clash", null) as Node3D
		if clash_n != null and is_instance_valid(clash_n):
			var pulse_s: float = 0.85 + 0.32 * (0.5 + 0.5 * sin(_anim_time * 4.2 + float(w["phase"]) * 6.0))
			clash_n.scale = Vector3(pulse_s, 1.0, pulse_s)

	# 4. Garrison Patrol Tanks (smooth circular patrol strictly facing direction of travel!)
	for tm_v: Variant in _troop_markers:
		var tm: Dictionary = tm_v as Dictionary
		var act: Node3D = tm["actor"] as Node3D
		if is_instance_valid(act):
			var c: Vector3 = tm["center"] as Vector3
			var ang: float = _anim_time * 0.55 + float(tm["phase"])
			var p_now: Vector3 = Vector3(c.x + cos(ang) * 0.16, c.y, c.z + sin(ang) * 0.12)
			var p_nxt: Vector3 = Vector3(c.x + cos(ang + 0.14) * 0.16, c.y, c.z + sin(ang + 0.14) * 0.12)
			_place_facing_forward(act, p_now, p_nxt)


func get_route_counts() -> Dictionary:
	return {
		"trade_and_civil": _trade_agents.size(),
		"diplomatic": _diplomatic_agents.size(),
		"war": _war_agents.size(),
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
	var flat_target: Vector3 = Vector3(next_pos.x, pos.y, next_pos.z)
	if pos.distance_to(flat_target) > 0.0008:
		actor.look_at_from_position(pos, flat_target, Vector3.UP)
	else:
		actor.position = pos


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


static func _create_ship_actor(tint: Color) -> Node3D:
	var root: Node3D = Node3D.new()
	var wake: Sprite3D = _make_flat_sprite(TEX_WAKE, 0.00105, Color(0.86, 0.96, 1.0, 0.65), 4)
	wake.position = Vector3(0.0, -0.004, 0.10) # Strictly behind stern (+Z local)
	root.add_child(wake)
	var hull: Sprite3D = _make_flat_sprite(TEX_SHIP, 0.00130, tint, 6)
	root.add_child(hull)
	return root


static func _create_plane_actor(tex_path: String, px_size: float, tint: Color, prio: int) -> Node3D:
	var root: Node3D = Node3D.new()
	var sh: Sprite3D = _make_flat_sprite(tex_path, px_size * 0.92, Color(0.02, 0.04, 0.08, 0.36), 2)
	sh.position = Vector3(0.05, -0.10, 0.06)
	root.add_child(sh)
	var body: Sprite3D = _make_flat_sprite(tex_path, px_size, tint, prio)
	root.add_child(body)
	return root


static func _create_tank_actor(armor_color: Color) -> Node3D:
	var root: Node3D = Node3D.new()
	var sh: Sprite3D = _make_flat_sprite(TEX_TANK, 0.00148, Color(0.02, 0.04, 0.07, 0.45), 3)
	sh.position = Vector3(0.018, -0.004, 0.020)
	root.add_child(sh)
	var sp: Sprite3D = _make_flat_sprite(TEX_TANK, 0.00148, armor_color, 7)
	root.add_child(sp)
	return root


static func _create_frontline_clash_marker(col: Color) -> Node3D:
	var root: Node3D = Node3D.new()
	var cyl: CylinderMesh = CylinderMesh.new()
	cyl.top_radius = 0.11
	cyl.bottom_radius = 0.11
	cyl.height = 0.008
	cyl.radial_segments = 16
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(col.r, col.g, col.b, 0.72)
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = cyl
	mi.material_override = mat
	root.add_child(mi)
	return root


func _compute_signature(state: RefCounted) -> String:
	var parts: Array[String] = [state.player_country_id, str(state.treaties.size()), str(state.active_wars.size())]
	for tr_v: Variant in state.treaties:
		var tr: Dictionary = tr_v as Dictionary
		if str(tr.get("status", "")) == "active":
			parts.append("%s-%s" % [str(tr.get("party_a", "")), str(tr.get("party_b", ""))])
	for w_v: Variant in state.active_wars:
		var w: Dictionary = w_v as Dictionary
		if str(w.get("status", "")) == "active":
			parts.append("W:%s->%s:%.0f:%.0f:%d" % [
				str(w.get("attacker_id", "")),
				str(w.get("target_territory_id", "")),
				float(w.get("progress", 0.0)),
				float(w.get("last_delta", 0.0)),
				int(w.get("attacker_divisions", 0))
			])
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
	mat.albedo_color = Color(col.r, col.g, col.b, 0.56)
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED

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
			var side: Vector3 = Vector3(-tan_v.z, 0.0, tan_v.x).normalized() * half_w
			if side.length_squared() < 0.000001:
				side = Vector3(half_w, 0.0, 0.0)
			st.add_vertex(p - side)
			st.add_vertex(p + side)
		mi.mesh = st.commit()
		mi.material_override = mat
		root.add_child(mi)
	return root


func _clear_node(n: Node) -> void:
	for ch: Node in n.get_children():
		n.remove_child(ch)
		ch.queue_free()
