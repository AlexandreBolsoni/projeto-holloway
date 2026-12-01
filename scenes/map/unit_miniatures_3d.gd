class_name UnitMiniatures3D
extends Node3D

const HollowayThemeScript = preload("res://scenes/theme/holloway_theme.gd")
const ResourceCacheScript = preload("res://core/resource_cache.gd")

# 1 logical pixel on 2048x1024 map = 0.01 units in 3D space (20.48 x 10.24 world)
const PX_TO_3D: float = 0.01
const LOGICAL_W: float = 2048.0
const LOGICAL_H: float = 1024.0
const LAT_MAX: float = 83.0
const LAT_MIN: float = -60.0

const TEX_WARSHIP: String = "res://assets/units/warship_top.png"
const TEX_WAKE: String = "res://assets/units/wake_foam.png"
const TEX_AIR_ERA1: String = "res://assets/units/aircraft_era1.png"
const TEX_AIR_ERA2: String = "res://assets/units/aircraft_era2.png"
const TEX_AIR_ERA3: String = "res://assets/units/aircraft_era3.png"
const TEX_AIR_DIPLOMAT: String = "res://assets/units/aircraft_diplomat.png"
const TEX_TANK: String = "res://assets/units/tank_top.png"
const TEX_SUMMIT: String = "res://assets/units/summit_meeting.png"

var camera_3d: Camera3D
var key_light: DirectionalLight3D
var ships_root: Node3D
var aircraft_root: Node3D
var shadows_root: Node3D
var tanks_root: Node3D
var arcs_root: Node3D
var diplomacy_root: Node3D
var inbound_diplomacy_root: Node3D
var flashpoint_root: Node3D

var _dip_plane_node: Node3D
var _dip_shadow_node: Node3D
var _dip_summit_badge: Sprite3D
var _dip_route_arc: MeshInstance3D
var _dip_arc_key: String = ""

var _inb_route_arc: MeshInstance3D
var _inb_shadow_node: Node3D
var _inb_plane_node: Node3D
var _inb_arc_key: String = ""

var _fp_route_arc: MeshInstance3D
var _fp_convoy_ship: Node3D
var _fp_sub_node: Node3D
var _fp_intruder_plane: Node3D
var _fp_intruder_tank: Node3D
var _fp_blast_ring: MeshInstance3D
var _fp_arc_key: String = ""

var _ship_agents: Array = []
var _air_orbits: Array = []
var _air_transports: Array = []
var _front_tanks: Array = []
var _wake_sprites: Array = []
var _state_ref: RefCounted
var _anchors_ref: Dictionary = {}
var _last_signature: String = ""
var _anim_time: float = 0.0
var animation_speed_scale: float = 1.0
var _secondary_shadows_enabled: bool = true
var _anim_fps_cap: int = 60
var _anim_accum_sec: float = 0.0


func set_animation_speed_scale(mult: float) -> void:
	animation_speed_scale = clampf(mult, 0.0, 12.0)


func set_animation_fps_cap(fps_cap: int) -> void:
	_anim_fps_cap = clampi(fps_cap, 15, 120)
	_anim_accum_sec = 0.0


func set_secondary_shadows_enabled(enabled: bool) -> void:
	_secondary_shadows_enabled = enabled
	if shadows_root != null:
		shadows_root.visible = enabled


func _ready() -> void:
	var env_node: WorldEnvironment = WorldEnvironment.new()
	var env: Environment = Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#DCE6F2")
	env.ambient_light_energy = 1.0
	env_node.environment = env
	add_child(env_node)

	camera_3d = Camera3D.new()
	camera_3d.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera_3d.keep_aspect = Camera3D.KEEP_HEIGHT
	camera_3d.near = 0.1
	camera_3d.far = 60.0
	camera_3d.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
	add_child(camera_3d)

	key_light = DirectionalLight3D.new()
	key_light.rotation_degrees = Vector3(-65.0, 28.0, 0.0)
	key_light.light_energy = 1.25
	add_child(key_light)

	shadows_root = Node3D.new()
	shadows_root.name = "ShadowsRoot"
	add_child(shadows_root)

	ships_root = Node3D.new()
	ships_root.name = "ShipsRoot"
	add_child(ships_root)

	tanks_root = Node3D.new()
	tanks_root.name = "TanksRoot"
	add_child(tanks_root)

	arcs_root = Node3D.new()
	arcs_root.name = "ArcsRoot"
	add_child(arcs_root)

	aircraft_root = Node3D.new()
	aircraft_root.name = "AircraftRoot"
	add_child(aircraft_root)

	diplomacy_root = Node3D.new()
	diplomacy_root.name = "DiplomacyRoot"
	add_child(diplomacy_root)
	_setup_diplomatic_actors()

	inbound_diplomacy_root = Node3D.new()
	inbound_diplomacy_root.name = "InboundDiplomacyRoot"
	add_child(inbound_diplomacy_root)
	_setup_inbound_diplomatic_actors()

	flashpoint_root = Node3D.new()
	flashpoint_root.name = "FlashpointRoot"
	add_child(flashpoint_root)
	_setup_flashpoint_actors()


static func lonlat_to_logical_px(lon: float, lat: float) -> Vector2:
	var clat: float = clampf(lat, LAT_MIN, LAT_MAX)
	var px: float = ((lon + 180.0) / 360.0) * (LOGICAL_W - 1.0)
	var py: float = ((LAT_MAX - clat) / (LAT_MAX - LAT_MIN)) * (LOGICAL_H - 1.0)
	return Vector2(px, py)


func sync_with_2d_camera(cam_pos_px: Vector2, cam_zoom: float, viewport_size: Vector2) -> void:
	if camera_3d == null or viewport_size.y <= 1.0:
		return
	var target_3d: Vector3 = _px_to_3d(cam_pos_px, 0.0)
	var vis_height_px: float = viewport_size.y / maxf(0.1, cam_zoom)
	# Exact 1:1 orthographic height match (zero min-clamp distortion and pure -90° zenith eliminates drag drift!)
	camera_3d.keep_aspect = Camera3D.KEEP_HEIGHT
	camera_3d.size = maxf(0.05, vis_height_px * PX_TO_3D)
	camera_3d.position = Vector3(target_3d.x, 14.0, target_3d.z)
	camera_3d.rotation_degrees = Vector3(-90.0, 0.0, 0.0)


func sync_with_visible_map_bounds(center_px: Vector2, vis_height_px: float) -> void:
	if camera_3d == null or vis_height_px <= 1.0:
		return
	var target_3d: Vector3 = _px_to_3d(center_px, 0.0)
	camera_3d.keep_aspect = Camera3D.KEEP_HEIGHT
	camera_3d.size = maxf(0.05, vis_height_px * PX_TO_3D)
	camera_3d.position = Vector3(target_3d.x, 14.0, target_3d.z)
	camera_3d.rotation_degrees = Vector3(-90.0, 0.0, 0.0)


func _setup_diplomatic_actors() -> void:
	_dip_route_arc = MeshInstance3D.new()
	_dip_route_arc.visible = false
	diplomacy_root.add_child(_dip_route_arc)

	_dip_shadow_node = _create_shadow_sprite(TEX_AIR_DIPLOMAT, 0.00145)
	_dip_shadow_node.visible = false
	diplomacy_root.add_child(_dip_shadow_node)

	_dip_plane_node = _create_aircraft_sprite(Color("#F6F3EA"), 0, true)
	_dip_plane_node.visible = false
	diplomacy_root.add_child(_dip_plane_node)

	_dip_summit_badge = _make_flat_sprite(TEX_SUMMIT, 0.00155, Color.WHITE, 8)
	_dip_summit_badge.visible = false
	diplomacy_root.add_child(_dip_summit_badge)


func _setup_inbound_diplomatic_actors() -> void:
	_inb_route_arc = MeshInstance3D.new()
	_inb_route_arc.name = "InboundRouteArc"
	_inb_route_arc.visible = false
	inbound_diplomacy_root.add_child(_inb_route_arc)

	_inb_shadow_node = _create_shadow_sprite(TEX_AIR_DIPLOMAT, 0.00142)
	_inb_shadow_node.name = "InboundShadow"
	_inb_shadow_node.visible = false
	inbound_diplomacy_root.add_child(_inb_shadow_node)

	_inb_plane_node = _create_aircraft_sprite(Color("#9CD6FF"), 0, true)
	_inb_plane_node.name = "InboundPlane"
	_inb_plane_node.visible = false
	inbound_diplomacy_root.add_child(_inb_plane_node)


func _setup_flashpoint_actors() -> void:
	_fp_route_arc = MeshInstance3D.new()
	_fp_route_arc.name = "FlashpointRouteArc"
	_fp_route_arc.visible = false
	flashpoint_root.add_child(_fp_route_arc)

	var convoy_bundle: Dictionary = _create_ship_actor(HollowayThemeScript.ACCENT_HOVER)
	_fp_convoy_ship = convoy_bundle["root"] as Node3D
	_fp_convoy_ship.name = "FlashpointConvoyShip"
	_fp_convoy_ship.visible = false
	flashpoint_root.add_child(_fp_convoy_ship)

	var sub_bundle: Dictionary = _create_ship_actor(HollowayThemeScript.STATUS_DANGER.darkened(0.28))
	_fp_sub_node = sub_bundle["root"] as Node3D
	_fp_sub_node.name = "FlashpointSubmarine"
	_fp_sub_node.scale = Vector3(0.86, 0.86, 0.86)
	_fp_sub_node.visible = false
	flashpoint_root.add_child(_fp_sub_node)

	_fp_intruder_plane = _create_aircraft_sprite(HollowayThemeScript.STATUS_DANGER.lightened(0.14), 1, false)
	_fp_intruder_plane.name = "FlashpointIntruderPlane"
	_fp_intruder_plane.visible = false
	flashpoint_root.add_child(_fp_intruder_plane)

	_fp_intruder_tank = _create_tank_sprite(HollowayThemeScript.STATUS_WARN)
	_fp_intruder_tank.name = "FlashpointIntruderTank"
	_fp_intruder_tank.visible = false
	flashpoint_root.add_child(_fp_intruder_tank)

	_fp_blast_ring = MeshInstance3D.new()
	_fp_blast_ring.name = "FlashpointBlastRing"
	_fp_blast_ring.mesh = _build_ring_mesh(0.12, 0.22, 28)
	var bmat: StandardMaterial3D = StandardMaterial3D.new()
	bmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bmat.cull_mode = BaseMaterial3D.CULL_DISABLED
	bmat.albedo_color = Color(1.0, 0.36, 0.22, 0.85)
	_fp_blast_ring.material_override = bmat
	_fp_blast_ring.visible = false
	flashpoint_root.add_child(_fp_blast_ring)


func rebuild_miniatures(state: RefCounted, catalog: RefCounted, anchors: Dictionary) -> void:
	_state_ref = state
	_anchors_ref = anchors
	if state == null or catalog == null or anchors.is_empty():
		_last_signature = ""
		_clear_all_units()
		_update_diplomatic_mission_visuals()
		_update_inbound_diplomatic_visuals()
		_update_flashpoint_visuals()
		return

	# Preserve live ship/aircraft positions unless structural unit/front topology actually changed!
	var sig: String = _compute_topology_signature(state)
	if sig == _last_signature and ships_root.get_child_count() > 0:
		_update_diplomatic_mission_visuals()
		_update_inbound_diplomatic_visuals()
		_update_flashpoint_visuals()
		return
	_last_signature = sig

	_clear_all_units()

	var cur_era: int = state.era
	var era_pal: Dictionary = HollowayThemeScript.get_era_palette(cur_era)
	if key_light != null:
		key_light.light_color = era_pal["light_color"] as Color

	var player_id: String = state.player_country_id
	var player_col: Color = HollowayThemeScript.get_bloc_color(state.player_bloc).lightened(0.22)

	# 1. Detailed Top-Down Warships + Animated White Foam Wake along Ocean-Validated Coastal Routes
	for c_var: Variant in catalog.countries:
		var c_def: Dictionary = c_var as Dictionary
		var cid: String = str(c_def.get("id", ""))
		if not bool(c_def.get("is_coastal", false)):
			continue
		var routes: Array = c_def.get("coast_patrol_routes", []) as Array
		if routes.is_empty():
			continue

		var is_player: bool = (cid == player_id)
		var bloc_id: String = state.player_bloc if is_player else str((state.ai_nations.get(cid, c_def) as Dictionary).get("bloc", "non_aligned"))
		var ship_col: Color = HollowayThemeScript.ACCENT_HOVER if is_player else HollowayThemeScript.get_bloc_color(bloc_id).lightened(0.28)
		var ships_per_route: int = (1 + mini(1, state.get_total_units_in_service("ship"))) if is_player else 1

		for r_idx: int in range(routes.size()):
			var raw_route: Array = routes[r_idx] as Array
			if raw_route.size() < 2:
				continue
			var wps_3d: Array[Vector3] = []
			for wp_var: Variant in raw_route:
				var wp: Dictionary = wp_var as Dictionary
				var px_pt: Vector2 = lonlat_to_logical_px(float(wp.get("lon", 0.0)), float(wp.get("lat", 0.0)))
				wps_3d.append(_px_to_3d(px_pt, 0.025))

			for s_idx: int in range(ships_per_route):
				var ship_bundle: Dictionary = _create_ship_actor(ship_col)
				var ship_node: Node3D = ship_bundle["root"] as Node3D
				var wake_sp: Sprite3D = ship_bundle["wake"] as Sprite3D
				ships_root.add_child(ship_node)
				if wake_sp != null:
					_wake_sprites.append(wake_sp)
				var cycle_span: float = float(maxi(1, (wps_3d.size() - 1) * 2))
				var init_prog: float = fmod(float(r_idx) * 0.7 + float(s_idx) * (cycle_span * 0.45) + float(absi(cid.hash()) % 7) * 0.25, cycle_span)
				_ship_agents.append({
					"node": ship_node,
					"waypoints": wps_3d,
					"progress": init_prog,
					"speed": 0.22 if is_player else 0.16
				})
				_position_ship_at_progress(ship_node, wps_3d, init_prog)

	# 2. Era-Specific Detailed Top-Down Aircraft + Displaced Projected Ground Shadows
	var p_anc: Dictionary = anchors.get(player_id, {}) as Dictionary
	var p_px_dict: Dictionary = p_anc.get("pixel", {}) as Dictionary
	var p_center_3d: Vector3 = _px_to_3d(Vector2(float(p_px_dict.get("x", 1024.0)), float(p_px_dict.get("y", 512.0))), 0.26)
	var era_air_tex: String = _get_era_aircraft_tex_path(cur_era)

	var air_patrol_count: int = 1 + mini(2, state.get_total_units_in_service("aircraft"))
	for a_idx: int in range(air_patrol_count):
		var plane: Node3D = _create_aircraft_sprite(HollowayThemeScript.ACCENT_HOVER, cur_era, false)
		var shadow: Node3D = _create_shadow_sprite(era_air_tex, 0.00125)
		aircraft_root.add_child(plane)
		shadows_root.add_child(shadow)
		_air_orbits.append({
			"node": plane,
			"shadow": shadow,
			"center": p_center_3d,
			"radius": 0.34 + float(a_idx) * 0.13,
			"angle": float(a_idx) * TAU * 0.5,
			"speed": 0.92
		})

	# 3. Detailed Top-Down Armored Tanks: Homeland Garrison + Active Combat Fronts
	var home_tank: Node3D = _create_tank_sprite(player_col)
	home_tank.position = Vector3(p_center_3d.x - 0.17, 0.03, p_center_3d.z + 0.14)
	home_tank.rotation.y = -0.45
	tanks_root.add_child(home_tank)

	for f_var: Variant in state.fronts:
		var front: Dictionary = f_var as Dictionary
		if str(front.get("status", "")) != "active":
			continue
		var opp_id: String = str(front.get("opponent_country_id", ""))
		if not anchors.has(opp_id):
			continue
		var o_px: Dictionary = (anchors[opp_id] as Dictionary).get("pixel", {}) as Dictionary
		var opp_3d: Vector3 = _px_to_3d(Vector2(float(o_px.get("x", 0.0)), float(o_px.get("y", 0.0))), 0.035)
		var player_ground: Vector3 = Vector3(p_center_3d.x, 0.035, p_center_3d.z)
		var front_mid: Vector3 = player_ground.lerp(opp_3d, 0.64)
		var dir_to_enemy: Vector3 = (opp_3d - player_ground).normalized()

		_add_flight_arc(Vector3(player_ground.x, 0.20, player_ground.z), Vector3(opp_3d.x, 0.20, opp_3d.z), HollowayThemeScript.STATUS_DANGER, 0.44)
		var strike_plane: Node3D = _create_aircraft_sprite(HollowayThemeScript.STATUS_DANGER.lightened(0.18), cur_era, false)
		var strike_shadow: Node3D = _create_shadow_sprite(era_air_tex, 0.00125)
		aircraft_root.add_child(strike_plane)
		shadows_root.add_child(strike_shadow)
		_air_transports.append({
			"node": strike_plane,
			"shadow": strike_shadow,
			"start": Vector3(player_ground.x, 0.24, player_ground.z),
			"end": Vector3(opp_3d.x, 0.24, opp_3d.z),
			"phase": 0.25,
			"speed": 0.26
		})

		var is_offensive: bool = bool(front.get("offensive_launched", false))
		var p_tank: Node3D = _create_tank_sprite(HollowayThemeScript.ACCENT_HOVER)
		tanks_root.add_child(p_tank)
		p_tank.look_at_from_position(front_mid - dir_to_enemy * 0.16, opp_3d, Vector3.UP)

		var e_tank: Node3D = _create_tank_sprite(HollowayThemeScript.STATUS_DANGER.lightened(0.15))
		tanks_root.add_child(e_tank)
		e_tank.look_at_from_position(front_mid + dir_to_enemy * 0.16, player_ground, Vector3.UP)

		_front_tanks.append({
			"p": p_tank,
			"e": e_tank,
			"base_p": p_tank.position,
			"base_e": e_tank.position,
			"dir": dir_to_enemy,
			"offensive": is_offensive,
			"start_p": player_ground,
			"end_p": front_mid
		})

		# Extra assault column marching toward the front when player hits "ENVIAR / LANÇAR OFENSIVA"!
		if is_offensive:
			var assault_tank: Node3D = _create_tank_sprite(HollowayThemeScript.STATUS_OK.lightened(0.18))
			tanks_root.add_child(assault_tank)
			assault_tank.look_at_from_position(player_ground.lerp(front_mid, 0.35), opp_3d, Vector3.UP)
			_front_tanks.append({
				"p": assault_tank,
				"e": null,
				"base_p": assault_tank.position,
				"base_e": Vector3.ZERO,
				"dir": dir_to_enemy,
				"offensive": true,
				"march_column": true,
				"start_p": player_ground,
				"end_p": front_mid - dir_to_enemy * 0.12
			})

	# Autonomous AI-vs-AI War Sorties & Tank Skirmishes (USA x Japan, Germany x UK/USSR, etc.)
	for aw_var: Variant in state.ai_wars:
		var aw: Dictionary = aw_var as Dictionary
		if str(aw.get("status", "")) != "active":
			continue
		var att_id: String = str(aw.get("attacker_id", ""))
		var def_id: String = str(aw.get("defender_id", ""))
		if not anchors.has(att_id) or not anchors.has(def_id):
			continue
		var a_px_d: Dictionary = (anchors[att_id] as Dictionary).get("pixel", {}) as Dictionary
		var d_px_d: Dictionary = (anchors[def_id] as Dictionary).get("pixel", {}) as Dictionary
		var att_3d: Vector3 = _px_to_3d(Vector2(float(a_px_d.get("x", 0.0)), float(a_px_d.get("y", 0.0))), 0.035)
		var def_3d: Vector3 = _px_to_3d(Vector2(float(d_px_d.get("x", 0.0)), float(d_px_d.get("y", 0.0))), 0.035)
		var aw_mid: Vector3 = att_3d.lerp(def_3d, 0.50)
		var aw_dir: Vector3 = (def_3d - att_3d).normalized()

		_add_flight_arc(Vector3(att_3d.x, 0.20, att_3d.z), Vector3(def_3d.x, 0.20, def_3d.z), HollowayThemeScript.STATUS_WARN, 0.40)
		var aw_plane: Node3D = _create_aircraft_sprite(HollowayThemeScript.STATUS_WARN.lightened(0.18), cur_era, false)
		var aw_shadow: Node3D = _create_shadow_sprite(era_air_tex, 0.00122)
		aircraft_root.add_child(aw_plane)
		shadows_root.add_child(aw_shadow)
		_air_transports.append({
			"node": aw_plane,
			"shadow": aw_shadow,
			"start": Vector3(att_3d.x, 0.23, att_3d.z),
			"end": Vector3(def_3d.x, 0.23, def_3d.z),
			"phase": 0.55,
			"speed": 0.24
		})

		var t_att: Node3D = _create_tank_sprite(HollowayThemeScript.STATUS_WARN)
		tanks_root.add_child(t_att)
		t_att.look_at_from_position(aw_mid - aw_dir * 0.14, def_3d, Vector3.UP)

		var t_def: Node3D = _create_tank_sprite(HollowayThemeScript.ACCENT_SCIENCE)
		tanks_root.add_child(t_def)
		t_def.look_at_from_position(aw_mid + aw_dir * 0.14, att_3d, Vector3.UP)
		_front_tanks.append({"p": t_att, "e": t_def, "base_p": t_att.position, "base_e": t_def.position, "dir": aw_dir})

	_process(0.0)
	_update_diplomatic_mission_visuals()
	_update_inbound_diplomatic_visuals()
	_update_flashpoint_visuals()


func _process(raw_delta: float) -> void:
	# Em Ultra-Leve (24 Hz) / Econômico (30 Hz), acumula delta e pula quadros intermediários para economizar CPU/GPU mobile!
	if raw_delta > 0.0 and _anim_fps_cap < 55 and DisplayServer.get_name() != "headless":
		_anim_accum_sec += raw_delta
		var min_step: float = 1.0 / float(_anim_fps_cap)
		if _anim_accum_sec < min_step:
			return
		raw_delta = _anim_accum_sec
		_anim_accum_sec = 0.0

	var delta: float = raw_delta * animation_speed_scale
	_anim_time += delta

	# 1. Ping-pong (ida-e-volta) coastal patrol + animated foam wake pulse (strictly over ocean)
	for s_var: Variant in _ship_agents:
		var s: Dictionary = s_var as Dictionary
		var node: Node3D = s["node"] as Node3D
		var wps: Array = s["waypoints"] as Array
		if wps.size() < 2:
			continue
		var cycle_len: float = float((wps.size() - 1) * 2)
		var prog: float = fmod(float(s["progress"]) + delta * float(s["speed"]), cycle_len)
		s["progress"] = prog
		_position_ship_at_progress(node, wps, prog)

	var wake_pulse: float = 1.0 + 0.15 * sin(_anim_time * 5.2)
	for w_var: Variant in _wake_sprites:
		var wsp: Sprite3D = w_var as Sprite3D
		if is_instance_valid(wsp):
			wsp.scale = Vector3(1.0, 1.0, wake_pulse)
			wsp.modulate.a = 0.56 + 0.16 * sin(_anim_time * 4.4)

	# 2. Circular air patrols + displaced ground shadow
	for o_var: Variant in _air_orbits:
		var o: Dictionary = o_var as Dictionary
		var plane: Node3D = o["node"] as Node3D
		var shadow: Node3D = o["shadow"] as Node3D
		var ang: float = float(o["angle"]) + delta * float(o["speed"])
		o["angle"] = ang
		var rad: float = float(o["radius"])
		var center: Vector3 = o["center"] as Vector3
		var pos: Vector3 = center + Vector3(cos(ang) * rad, 0.0, sin(ang) * rad)
		var next_pos: Vector3 = center + Vector3(cos(ang + 0.12) * rad, 0.0, sin(ang + 0.12) * rad)
		plane.look_at_from_position(pos, next_pos, Vector3.UP)
		if shadow != null:
			var sh_pos: Vector3 = Vector3(pos.x + 0.085, 0.012, pos.z + 0.095)
			var sh_next: Vector3 = Vector3(next_pos.x + 0.085, 0.012, next_pos.z + 0.095)
			shadow.look_at_from_position(sh_pos, sh_next, Vector3.UP)

	# 3. Round-trip strike sorties (ping-pong 0->1->0 so strike planes never teleport either!)
	for tr_var: Variant in _air_transports:
		var tr: Dictionary = tr_var as Dictionary
		var plane: Node3D = tr["node"] as Node3D
		var shadow: Node3D = tr["shadow"] as Node3D
		var ph: float = fmod(float(tr["phase"]) + delta * float(tr["speed"]), 2.0)
		tr["phase"] = ph
		var outbound: bool = (ph < 1.0)
		var local_t: float = ph if outbound else (ph - 1.0)
		var from_pt: Vector3 = (tr["start"] as Vector3) if outbound else (tr["end"] as Vector3)
		var to_pt: Vector3 = (tr["end"] as Vector3) if outbound else (tr["start"] as Vector3)
		var alt_arc: float = sin(local_t * PI) * 0.36
		var pos: Vector3 = from_pt.lerp(to_pt, local_t) + Vector3(0.0, alt_arc, 0.0)
		var flat_target: Vector3 = Vector3(to_pt.x, pos.y, to_pt.z)
		if pos.distance_to(flat_target) > 0.004:
			plane.look_at_from_position(pos, flat_target, Vector3.UP)
		else:
			plane.position = pos
		if shadow != null:
			var sh_off: float = 0.075 + alt_arc * 0.16
			var sh_pos: Vector3 = Vector3(pos.x + sh_off, 0.012, pos.z + sh_off * 1.1)
			var sh_target: Vector3 = Vector3(to_pt.x + sh_off, 0.012, to_pt.z + sh_off * 1.1)
			if sh_pos.distance_to(sh_target) > 0.004:
				shadow.look_at_from_position(sh_pos, sh_target, Vector3.UP)
			else:
				shadow.position = sh_pos
			var sh_sc: float = clampf(1.0 - alt_arc * 0.35, 0.68, 1.0)
			shadow.scale = Vector3(sh_sc, 1.0, sh_sc)

	# 4. Subtle armored recoil & advancing offensive columns on active fronts
	var recoil_wave: float = sin(_anim_time * 4.5) * 0.018
	for ft_var: Variant in _front_tanks:
		var ft: Dictionary = ft_var as Dictionary
		var p_node: Node3D = ft["p"] as Node3D
		var e_node_var: Variant = ft.get("e", null)
		var d: Vector3 = ft["dir"] as Vector3
		if bool(ft.get("march_column", false)):
			var st_p: Vector3 = ft["start_p"] as Vector3
			var en_p: Vector3 = ft["end_p"] as Vector3
			var m_t: float = fmod(_anim_time * 0.32, 1.0)
			p_node.position = st_p.lerp(en_p, m_t)
		else:
			var boost: float = 1.6 if bool(ft.get("offensive", false)) else 1.0
			p_node.position = (ft["base_p"] as Vector3) + d * (recoil_wave * boost)
			if e_node_var is Node3D:
				(e_node_var as Node3D).position = (ft["base_e"] as Vector3) - d * recoil_wave

	# 5. Live Diplomatic Mission Continuous Flight & Summit Icon (Zero Teleport!)
	_update_diplomatic_mission_visuals()

	# 6. AI-Initiated Inbound Diplomatic Flight & Neutrality Flashpoint 3D Actors
	_update_inbound_diplomatic_visuals()
	_update_flashpoint_visuals()


func _update_diplomatic_mission_visuals() -> void:
	if _dip_plane_node == null:
		return
	if _state_ref == null or typeof(_state_ref.active_diplomatic_mission) != TYPE_DICTIONARY or _anchors_ref.is_empty():
		_dip_plane_node.visible = false
		_dip_shadow_node.visible = false
		_dip_summit_badge.visible = false
		_dip_route_arc.visible = false
		_dip_arc_key = ""
		return

	var mission: Dictionary = _state_ref.active_diplomatic_mission as Dictionary
	var target_id: String = str(mission.get("target_country_id", ""))
	var player_id: String = _state_ref.player_country_id
	if not _anchors_ref.has(player_id) or not _anchors_ref.has(target_id):
		_dip_plane_node.visible = false
		_dip_shadow_node.visible = false
		_dip_summit_badge.visible = false
		_dip_route_arc.visible = false
		return

	var p_px: Dictionary = (_anchors_ref[player_id] as Dictionary).get("pixel", {}) as Dictionary
	var t_px: Dictionary = (_anchors_ref[target_id] as Dictionary).get("pixel", {}) as Dictionary
	var home_3d: Vector3 = _px_to_3d(Vector2(float(p_px.get("x", 1024.0)), float(p_px.get("y", 512.0))), 0.26)
	var dest_3d: Vector3 = _px_to_3d(Vector2(float(t_px.get("x", 1024.0)), float(t_px.get("y", 512.0))), 0.26)

	var arc_k: String = "%s->%s" % [player_id, target_id]
	if _dip_arc_key != arc_k:
		_dip_arc_key = arc_k
		_rebuild_diplomatic_arc(home_3d, dest_3d)
	_dip_route_arc.visible = true

	var phase: String = str(mission.get("phase", "flying_outbound"))
	var t: float = clampf(float(mission.get("phase_progress", 0.0)), 0.0, 1.0)

	_dip_plane_node.visible = true
	_dip_shadow_node.visible = true

	if phase == "flying_outbound":
		_dip_summit_badge.visible = false
		var alt: float = sin(t * PI) * 0.34
		var pos: Vector3 = home_3d.lerp(dest_3d, t) + Vector3(0.0, alt, 0.0)
		var look_to: Vector3 = Vector3(dest_3d.x, pos.y, dest_3d.z)
		if pos.distance_to(look_to) > 0.003:
			_dip_plane_node.look_at_from_position(pos, look_to, Vector3.UP)
		else:
			_dip_plane_node.position = pos
		_place_diplomatic_shadow(pos, dest_3d, alt)
	elif phase == "meeting_at_target":
		# Parked at target capital (NO teleport!) while pulsing Summit Emblem appears
		var landed_pos: Vector3 = Vector3(dest_3d.x, 0.10, dest_3d.z)
		var home_flat: Vector3 = Vector3(home_3d.x, 0.10, home_3d.z)
		if landed_pos.distance_to(home_flat) > 0.003:
			_dip_plane_node.look_at_from_position(landed_pos, home_flat, Vector3.UP)
		else:
			_dip_plane_node.position = landed_pos
		_place_diplomatic_shadow(landed_pos, home_3d, 0.02)

		_dip_summit_badge.visible = true
		var pulse_s: float = 1.0 + 0.18 * sin(_anim_time * 6.5)
		_dip_summit_badge.position = Vector3(dest_3d.x, 0.36, dest_3d.z - 0.16)
		_dip_summit_badge.scale = Vector3(pulse_s, pulse_s, pulse_s)
	elif phase == "flying_return":
		_dip_summit_badge.visible = false
		var alt_ret: float = sin(t * PI) * 0.34
		var pos_ret: Vector3 = dest_3d.lerp(home_3d, t) + Vector3(0.0, alt_ret, 0.0)
		var look_home: Vector3 = Vector3(home_3d.x, pos_ret.y, home_3d.z)
		if pos_ret.distance_to(look_home) > 0.003:
			_dip_plane_node.look_at_from_position(pos_ret, look_home, Vector3.UP)
		else:
			_dip_plane_node.position = pos_ret
		_place_diplomatic_shadow(pos_ret, home_3d, alt_ret)
	else:
		# briefing_at_home
		_dip_summit_badge.visible = false
		var home_landed: Vector3 = Vector3(home_3d.x, 0.10, home_3d.z)
		var dest_flat: Vector3 = Vector3(dest_3d.x, 0.10, dest_3d.z)
		if home_landed.distance_to(dest_flat) > 0.003:
			_dip_plane_node.look_at_from_position(home_landed, dest_flat, Vector3.UP)
		else:
			_dip_plane_node.position = home_landed
		_place_diplomatic_shadow(home_landed, dest_3d, 0.02)


func _place_diplomatic_shadow(plane_pos: Vector3, heading_target: Vector3, alt: float) -> void:
	var off: float = 0.05 + alt * 0.18
	var sh_p: Vector3 = Vector3(plane_pos.x + off, 0.014, plane_pos.z + off * 1.1)
	var sh_t: Vector3 = Vector3(heading_target.x + off, 0.014, heading_target.z + off * 1.1)
	if sh_p.distance_to(sh_t) > 0.003:
		_dip_shadow_node.look_at_from_position(sh_p, sh_t, Vector3.UP)
	else:
		_dip_shadow_node.position = sh_p
	var sc: float = clampf(1.0 - alt * 0.32, 0.70, 1.0)
	_dip_shadow_node.scale = Vector3(sc, 1.0, sc)


static func _build_ribbon_arc_mesh(start_pt: Vector3, end_pt: Vector3, arch_h: float, half_w: float = 0.016, steps: int = 26) -> ArrayMesh:
	# Solid flat ribbon (PRIMITIVE_TRIANGLES) instead of 1px PRIMITIVE_LINE_STRIP:
	# eliminates OpenGL ES line blinking & pixel-snapping flicker while panning on mobile!
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var flat_dir: Vector3 = Vector3(end_pt.x - start_pt.x, 0.0, end_pt.z - start_pt.z)
	if flat_dir.length_squared() < 0.000001:
		flat_dir = Vector3.RIGHT
	flat_dir = flat_dir.normalized()
	var side_vec: Vector3 = Vector3(-flat_dir.z, 0.0, flat_dir.x) * half_w

	var pts: Array[Vector3] = []
	for i: int in range(steps + 1):
		var u: float = float(i) / float(steps)
		var p: Vector3 = start_pt.lerp(end_pt, u)
		p.y += sin(u * PI) * arch_h
		pts.append(p)

	for i: int in range(steps):
		var p0: Vector3 = pts[i]
		var p1: Vector3 = pts[i + 1]
		var a: Vector3 = p0 - side_vec
		var b: Vector3 = p0 + side_vec
		var c: Vector3 = p1 + side_vec
		var d: Vector3 = p1 - side_vec
		st.set_normal(Vector3.UP)
		st.add_vertex(a)
		st.set_normal(Vector3.UP)
		st.add_vertex(c)
		st.set_normal(Vector3.UP)
		st.add_vertex(b)
		st.set_normal(Vector3.UP)
		st.add_vertex(a)
		st.set_normal(Vector3.UP)
		st.add_vertex(d)
		st.set_normal(Vector3.UP)
		st.add_vertex(c)
	return st.commit()


func _rebuild_diplomatic_arc(start_pt: Vector3, end_pt: Vector3) -> void:
	_dip_route_arc.mesh = _build_ribbon_arc_mesh(start_pt, end_pt, 0.34, 0.017, 28)
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var acc: Color = HollowayThemeScript.ACCENT_PRIMARY
	mat.albedo_color = Color(acc.r, acc.g, acc.b, 0.88)
	_dip_route_arc.material_override = mat


static func _build_ring_mesh(inner_r: float, outer_r: float, segs: int = 28) -> ArrayMesh:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i: int in range(segs):
		var a0: float = (float(i) / float(segs)) * TAU
		var a1: float = (float(i + 1) / float(segs)) * TAU
		var i0: Vector3 = Vector3(cos(a0) * inner_r, 0.0, sin(a0) * inner_r)
		var o0: Vector3 = Vector3(cos(a0) * outer_r, 0.0, sin(a0) * outer_r)
		var i1: Vector3 = Vector3(cos(a1) * inner_r, 0.0, sin(a1) * inner_r)
		var o1: Vector3 = Vector3(cos(a1) * outer_r, 0.0, sin(a1) * outer_r)
		st.set_normal(Vector3.UP)
		st.add_vertex(i0)
		st.set_normal(Vector3.UP)
		st.add_vertex(o0)
		st.set_normal(Vector3.UP)
		st.add_vertex(o1)
		st.set_normal(Vector3.UP)
		st.add_vertex(i0)
		st.set_normal(Vector3.UP)
		st.add_vertex(o1)
		st.set_normal(Vector3.UP)
		st.add_vertex(i1)
	return st.commit()


func _update_inbound_diplomatic_visuals() -> void:
	if _inb_plane_node == null:
		return
	if _state_ref == null or typeof(_state_ref.active_inbound_diplomatic_mission) != TYPE_DICTIONARY or _anchors_ref.is_empty():
		_inb_plane_node.visible = false
		_inb_shadow_node.visible = false
		_inb_route_arc.visible = false
		_inb_arc_key = ""
		return

	var mission: Dictionary = _state_ref.active_inbound_diplomatic_mission as Dictionary
	var sender_id: String = str(mission.get("sender_country_id", ""))
	var player_id: String = _state_ref.player_country_id
	if not _anchors_ref.has(sender_id) or not _anchors_ref.has(player_id):
		_inb_plane_node.visible = false
		_inb_shadow_node.visible = false
		_inb_route_arc.visible = false
		return

	var s_px: Dictionary = (_anchors_ref[sender_id] as Dictionary).get("pixel", {}) as Dictionary
	var p_px: Dictionary = (_anchors_ref[player_id] as Dictionary).get("pixel", {}) as Dictionary
	var start_3d: Vector3 = _px_to_3d(Vector2(float(s_px.get("x", 1024.0)), float(s_px.get("y", 512.0))), 0.28)
	var home_3d: Vector3 = _px_to_3d(Vector2(float(p_px.get("x", 1024.0)), float(p_px.get("y", 512.0))), 0.28)
	var sender_bloc: String = str(mission.get("sender_bloc", "non_aligned"))
	var b_col: Color = HollowayThemeScript.get_bloc_color(sender_bloc).lightened(0.24)

	var arc_k: String = "%s=>%s:%s" % [sender_id, player_id, sender_bloc]
	if _inb_arc_key != arc_k:
		_inb_arc_key = arc_k
		_inb_route_arc.mesh = _build_ribbon_arc_mesh(start_3d, home_3d, 0.36, 0.016, 28)
		var mat: StandardMaterial3D = StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		mat.albedo_color = Color(b_col.r, b_col.g, b_col.b, 0.85)
		_inb_route_arc.material_override = mat
	_inb_route_arc.visible = true

	var t: float = clampf(float(mission.get("progress", 0.0)), 0.0, 1.0)
	var alt: float = sin(t * PI) * 0.36
	var pos: Vector3 = start_3d.lerp(home_3d, t) + Vector3(0.0, alt, 0.0)
	var look_to: Vector3 = Vector3(home_3d.x, pos.y, home_3d.z)
	_inb_plane_node.visible = true
	if pos.distance_to(look_to) > 0.003:
		_inb_plane_node.look_at_from_position(pos, look_to, Vector3.UP)
	else:
		_inb_plane_node.position = pos

	_inb_shadow_node.visible = _secondary_shadows_enabled
	if _secondary_shadows_enabled:
		var off: float = 0.06 + alt * 0.16
		var sh_p: Vector3 = Vector3(pos.x + off, 0.015, pos.z + off * 1.1)
		var sh_t: Vector3 = Vector3(home_3d.x + off, 0.015, home_3d.z + off * 1.1)
		if sh_p.distance_to(sh_t) > 0.003:
			_inb_shadow_node.look_at_from_position(sh_p, sh_t, Vector3.UP)
		else:
			_inb_shadow_node.position = sh_p


func _update_flashpoint_visuals() -> void:
	if _fp_convoy_ship == null:
		return
	if _state_ref == null or typeof(_state_ref.active_flashpoint) != TYPE_DICTIONARY:
		_fp_route_arc.visible = false
		_fp_convoy_ship.visible = false
		_fp_sub_node.visible = false
		_fp_intruder_plane.visible = false
		_fp_intruder_tank.visible = false
		_fp_blast_ring.visible = false
		_fp_arc_key = ""
		return

	var fp: Dictionary = _state_ref.active_flashpoint as Dictionary
	var anim_type: String = str(fp.get("anim_type", "naval_convoy_torpedo"))
	var prog: float = clampf(float(fp.get("anim_progress", fp.get("progress", 0.0))), 0.0, 1.0)
	var orig_d: Dictionary = fp.get("origin_px", {"x": 1024.0, "y": 512.0}) as Dictionary
	var inter_d: Dictionary = fp.get("intercept_px", {"x": 1024.0, "y": 512.0}) as Dictionary
	var dest_d: Dictionary = fp.get("dest_px", {"x": 1024.0, "y": 512.0}) as Dictionary
	var agg_d: Dictionary = fp.get("aggressor_px", {"x": 1024.0, "y": 512.0}) as Dictionary

	var orig_3d: Vector3 = _px_to_3d(Vector2(float(orig_d.get("x", 1024.0)), float(orig_d.get("y", 512.0))), 0.045)
	var inter_3d: Vector3 = _px_to_3d(Vector2(float(inter_d.get("x", 1024.0)), float(inter_d.get("y", 512.0))), 0.045)
	var dest_3d: Vector3 = _px_to_3d(Vector2(float(dest_d.get("x", 1024.0)), float(dest_d.get("y", 512.0))), 0.045)
	var agg_3d: Vector3 = _px_to_3d(Vector2(float(agg_d.get("x", 1024.0)), float(agg_d.get("y", 512.0))), 0.045)

	_fp_convoy_ship.visible = false
	_fp_sub_node.visible = false
	_fp_intruder_plane.visible = false
	_fp_intruder_tank.visible = false
	_fp_route_arc.visible = false
	_fp_blast_ring.visible = false

	var fp_key: String = "%s:%s" % [str(fp.get("id", "")), anim_type]
	if anim_type == "naval_convoy_torpedo" or anim_type == "port_blockade":
		if _fp_arc_key != fp_key:
			_fp_arc_key = fp_key
			_fp_route_arc.mesh = _build_ribbon_arc_mesh(orig_3d + Vector3(0.0, 0.04, 0.0), dest_3d + Vector3(0.0, 0.04, 0.0), 0.04, 0.014, 24)
			var rmat: StandardMaterial3D = StandardMaterial3D.new()
			rmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			rmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			rmat.cull_mode = BaseMaterial3D.CULL_DISABLED
			rmat.albedo_color = Color(0.95, 0.72, 0.25, 0.72)
			_fp_route_arc.material_override = rmat
		_fp_route_arc.visible = true

		var ship_t: float = clampf(prog / 0.65, 0.0, 1.0)
		var ship_pos: Vector3 = orig_3d.lerp(inter_3d, ship_t)
		_fp_convoy_ship.visible = true
		if ship_pos.distance_to(dest_3d) > 0.004:
			_fp_convoy_ship.look_at_from_position(ship_pos, dest_3d, Vector3.UP)
		else:
			_fp_convoy_ship.position = ship_pos

		var sub_dir: Vector3 = (agg_3d - inter_3d)
		if sub_dir.length_squared() < 0.0001:
			sub_dir = Vector3(1.0, 0.0, 0.4)
		var sub_start: Vector3 = inter_3d + sub_dir.normalized() * 0.95
		var sub_t: float = clampf((prog - 0.14) / 0.51, 0.0, 1.0)
		var sub_pos: Vector3 = sub_start.lerp(inter_3d + sub_dir.normalized() * 0.14, sub_t)
		_fp_sub_node.visible = (prog >= 0.12)
		if sub_pos.distance_to(inter_3d) > 0.004:
			_fp_sub_node.look_at_from_position(sub_pos, inter_3d, Vector3.UP)
		else:
			_fp_sub_node.position = sub_pos

		if prog >= 0.62:
			_show_flashpoint_blast_ring(inter_3d, (prog - 0.62) / 0.38, Color(1.0, 0.38, 0.18, 0.90))
	elif anim_type == "airspace_intrusion":
		var air_start: Vector3 = Vector3(agg_3d.x, 0.28, agg_3d.z)
		var air_end: Vector3 = Vector3(inter_3d.x, 0.28, inter_3d.z)
		if _fp_arc_key != fp_key:
			_fp_arc_key = fp_key
			_fp_route_arc.mesh = _build_ribbon_arc_mesh(air_start, air_end, 0.26, 0.015, 22)
			var amat: StandardMaterial3D = StandardMaterial3D.new()
			amat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			amat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			amat.cull_mode = BaseMaterial3D.CULL_DISABLED
			amat.albedo_color = Color(0.95, 0.30, 0.28, 0.80)
			_fp_route_arc.material_override = amat
		_fp_route_arc.visible = true

		var air_t: float = clampf(prog / 0.72, 0.0, 1.0)
		var air_pos: Vector3 = air_start.lerp(air_end, air_t) + Vector3(0.0, sin(air_t * PI) * 0.24, 0.0)
		_fp_intruder_plane.visible = true
		var flat_air_end: Vector3 = Vector3(air_end.x, air_pos.y, air_end.z)
		if air_pos.distance_to(flat_air_end) > 0.004:
			_fp_intruder_plane.look_at_from_position(air_pos, flat_air_end, Vector3.UP)
		else:
			_fp_intruder_plane.position = air_pos
		if prog >= 0.55:
			_show_flashpoint_blast_ring(inter_3d, (prog - 0.55) / 0.45, Color(1.0, 0.55, 0.18, 0.88))
	else:
		# border_armor_buildup / capital_counterintel
		var tk_dir: Vector3 = (agg_3d - inter_3d)
		if tk_dir.length_squared() < 0.0001:
			tk_dir = Vector3(1.0, 0.0, 0.0)
		var tk_start: Vector3 = inter_3d + tk_dir.normalized() * 0.70
		var tk_t: float = clampf(prog / 0.65, 0.0, 1.0)
		var tk_pos: Vector3 = tk_start.lerp(inter_3d, tk_t)
		_fp_intruder_tank.visible = true
		if tk_pos.distance_to(inter_3d) > 0.004:
			_fp_intruder_tank.look_at_from_position(tk_pos, inter_3d, Vector3.UP)
		else:
			_fp_intruder_tank.position = tk_pos
		if prog >= 0.52:
			_show_flashpoint_blast_ring(inter_3d, (prog - 0.52) / 0.48, Color(0.95, 0.42, 0.24, 0.88))


func _show_flashpoint_blast_ring(center_3d: Vector3, local_t: float, ring_col: Color) -> void:
	_fp_blast_ring.visible = true
	_fp_blast_ring.position = Vector3(center_3d.x, 0.09, center_3d.z)
	var pulse: float = 0.45 + clampf(local_t, 0.0, 1.0) * 1.45 + 0.18 * sin(_anim_time * 7.5)
	_fp_blast_ring.scale = Vector3(pulse, 1.0, pulse)
	var mat: StandardMaterial3D = _fp_blast_ring.material_override as StandardMaterial3D
	if mat != null:
		mat.albedo_color = Color(ring_col.r, ring_col.g, ring_col.b, clampf(0.92 - local_t * 0.30, 0.42, 0.92))


static func _position_ship_at_progress(node: Node3D, wps: Array, prog: float) -> void:
	var seg_count: int = wps.size() - 1
	if seg_count <= 0:
		return
	var raw_seg: int = clampi(int(floorf(prog)), 0, seg_count * 2 - 1)
	var local_t: float = prog - floorf(prog)
	var idx0: int = 0
	var idx1: int = 1
	if raw_seg < seg_count:
		idx0 = raw_seg
		idx1 = raw_seg + 1
	else:
		var rev_step: int = raw_seg - seg_count
		idx0 = seg_count - rev_step
		idx1 = idx0 - 1
	var a: Vector3 = wps[idx0] as Vector3
	var b: Vector3 = wps[idx1] as Vector3
	var pos: Vector3 = a.lerp(b, local_t)
	if pos.distance_to(b) > 0.004:
		node.look_at_from_position(pos, b, Vector3.UP)
	else:
		node.position = pos


func _add_flight_arc(start_pt: Vector3, end_pt: Vector3, color: Color, arch_h: float) -> void:
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = _build_ribbon_arc_mesh(start_pt, end_pt, arch_h, 0.015, 24)
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.albedo_color = Color(color.r, color.g, color.b, 0.86)
	mi.material_override = mat
	arcs_root.add_child(mi)


static func _create_ship_actor(hull_color: Color) -> Dictionary:
	var root: Node3D = Node3D.new()
	var custom_glb: Node3D = _try_instantiate_optional_glb("warship")
	var wake_sp: Sprite3D = _make_flat_sprite(TEX_WAKE, 0.00135, Color(0.92, 0.98, 1.0, 0.65), 1)
	wake_sp.position = Vector3(0.0, -0.004, 0.22)
	root.add_child(wake_sp)

	if custom_glb != null:
		root.add_child(custom_glb)
	else:
		var ship_sp: Sprite3D = _make_flat_sprite(TEX_WARSHIP, 0.00148, hull_color, 3)
		root.add_child(ship_sp)
	return {"root": root, "wake": wake_sp}


static func _create_aircraft_sprite(body_color: Color, era: int = 1, is_diplomatic: bool = false) -> Node3D:
	var root: Node3D = Node3D.new()
	var glb_name: String = "aircraft_diplomat" if is_diplomatic else ("aircraft_era%d" % clampi(era, 1, 3))
	var custom_glb: Node3D = _try_instantiate_optional_glb(glb_name)
	if custom_glb != null:
		root.add_child(custom_glb)
		return root

	var tex_p: String = TEX_AIR_DIPLOMAT if is_diplomatic else _get_era_aircraft_tex_path(era)
	var px_sz: float = 0.00145 if is_diplomatic else 0.00128
	var sp: Sprite3D = _make_flat_sprite(tex_p, px_sz, body_color, 6 if is_diplomatic else 5)
	root.add_child(sp)
	return root


static func _create_shadow_sprite(tex_path: String, px_size: float) -> Node3D:
	var root: Node3D = Node3D.new()
	var sp: Sprite3D = _make_flat_sprite(tex_path, px_size, Color(0.02, 0.04, 0.07, 0.46), 0)
	root.add_child(sp)
	return root


static func _create_tank_sprite(armor_color: Color) -> Node3D:
	var root: Node3D = Node3D.new()
	var custom_glb: Node3D = _try_instantiate_optional_glb("tank")
	if custom_glb != null:
		root.add_child(custom_glb)
		return root

	var sh: Sprite3D = _make_flat_sprite(TEX_TANK, 0.00112, Color(0.02, 0.04, 0.07, 0.42), 2)
	sh.position = Vector3(0.016, -0.004, 0.018)
	root.add_child(sh)

	var sp: Sprite3D = _make_flat_sprite(TEX_TANK, 0.00112, armor_color, 4)
	root.add_child(sp)
	return root


static func _make_flat_sprite(tex_path: String, px_size: float, tint: Color, priority: int) -> Sprite3D:
	var sp: Sprite3D = Sprite3D.new()
	sp.axis = Vector3.AXIS_Y
	sp.pixel_size = px_size
	sp.shaded = false
	sp.transparent = true
	sp.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED
	# Orthogonal top-down sprites don't benefit from anisotropic filtering; LINEAR_WITH_MIPMAPS saves GPU bandwidth on mobile
	sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	sp.modulate = tint
	sp.render_priority = priority
	var tex: Texture2D = ResourceCacheScript.get_texture(tex_path)
	if tex != null:
		sp.texture = tex
	return sp


static func _get_era_aircraft_tex_path(era: int) -> String:
	if era >= 3:
		return TEX_AIR_ERA3
	if era == 2:
		return TEX_AIR_ERA2
	return TEX_AIR_ERA1


static func _try_instantiate_optional_glb(model_stem: String) -> Node3D:
	var glb_path: String = "res://assets/" + "models/" + model_stem + ".glb"
	if ResourceLoader.exists(glb_path):
		var packed: PackedScene = load(glb_path) as PackedScene
		if packed != null:
			var inst: Node = packed.instantiate()
			if inst is Node3D:
				return inst as Node3D
	return null


static func _compute_topology_signature(state: RefCounted) -> String:
	var active_f: Array[String] = []
	for f_var: Variant in state.fronts:
		var f: Dictionary = f_var as Dictionary
		if str(f.get("status", "")) == "active":
			active_f.append("%s:%d" % [str(f.get("opponent_country_id", "")), 1 if bool(f.get("offensive_launched", false)) else 0])
	var ai_blocs: Array[String] = []
	for cid: String in state.ai_nations.keys():
		var ai: Dictionary = state.ai_nations[cid] as Dictionary
		ai_blocs.append("%s:%s" % [cid, str(ai.get("bloc", ""))])
	var aw_tags: Array[String] = []
	for aw_v: Variant in state.ai_wars:
		var aw_d: Dictionary = aw_v as Dictionary
		if str(aw_d.get("status", "")) == "active":
			aw_tags.append("%s-%s" % [str(aw_d.get("attacker_id", "")), str(aw_d.get("defender_id", ""))])
	return "%s|e%d|%s|s%d|a%d|f:%s|w:%s|b:%s" % [
		state.player_country_id,
		state.era,
		state.player_bloc,
		state.get_total_units_in_service("ship"),
		state.get_total_units_in_service("aircraft"),
		",".join(PackedStringArray(active_f)),
		",".join(PackedStringArray(aw_tags)),
		",".join(PackedStringArray(ai_blocs))
	]


func _clear_all_units() -> void:
	_clear_children(ships_root)
	_clear_children(aircraft_root)
	_clear_children(shadows_root)
	_clear_children(tanks_root)
	_clear_children(arcs_root)
	_ship_agents.clear()
	_air_orbits.clear()
	_air_transports.clear()
	_front_tanks.clear()
	_wake_sprites.clear()


static func _px_to_3d(px: Vector2, y_elev: float) -> Vector3:
	return Vector3((px.x - 1024.0) * PX_TO_3D, y_elev, (px.y - 512.0) * PX_TO_3D)


static func _clear_children(parent: Node) -> void:
	for child: Node in parent.get_children():
		parent.remove_child(child)
		child.queue_free()
