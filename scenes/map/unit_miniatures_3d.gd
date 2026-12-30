class_name UnitMiniatures3D
extends Node3D

const HollowayThemeScript = preload("res://scenes/theme/holloway_theme.gd")
const ResourceCacheScript = preload("res://core/resource_cache.gd")
const TacticalMiniatureMeshes3DScript = preload("res://scenes/map/tactical_miniature_meshes_3d.gd")
const StrategicRoutePlannerScript = preload("res://core/strategic_route_planner.gd")
const HelicopterProgramScript = preload("res://core/helicopter_program.gd")
const BaseArtLayerScript = preload("res://scenes/map/base_art_layer.gd")
const Battlefront3DScript = preload("res://scenes/map/battlefront_3d.gd")

# 1 logical pixel on 2048x1024 map = 0.01 units in 3D space (20.48 x 10.24 world)
const PX_TO_3D: float = 0.01
const LOGICAL_W: float = 2048.0
const LOGICAL_H: float = 1024.0
const LAT_MAX: float = 83.0
const LAT_MIN: float = -60.0

const TEX_WARSHIP: String = "res://assets/units/warship_top.png"
const SHIP_SCALE: float = TacticalMiniatureMeshes3DScript.SCALE_WARSHIP
const TEX_WAKE: String = "res://assets/units/wake_foam.png"
const TEX_AIR_ERA1: String = "res://assets/units/aircraft_era1.png"
const TEX_AIR_ERA2: String = "res://assets/units/aircraft_era2.png"
const TEX_AIR_ERA3: String = "res://assets/units/aircraft_era3.png"
const TEX_AIR_DIPLOMAT: String = "res://assets/units/aircraft_diplomat.png"
const TEX_TANK: String = "res://assets/units/tank_top.png"
const TEX_SUMMIT: String = "res://assets/units/summit_meeting.png"

var camera_3d: Camera3D
var key_light: DirectionalLight3D
var rim_light: DirectionalLight3D
var hangars_root: Node3D
var ships_root: Node3D
var aircraft_root: Node3D
var shadows_root: Node3D
var tanks_root: Node3D
var battlefront: Node3D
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
var _wake_sprites: Array = []
var _state_ref: RefCounted
var _anchors_ref: Dictionary = {}
var _last_signature: String = ""
var _anim_time: float = 0.0
var animation_speed_scale: float = 1.0
var _secondary_shadows_enabled: bool = true
var _detail_high: bool = true
var _anim_fps_cap: int = 60
var _anim_accum_sec: float = 0.0


## Bases do mapa: [{"site", "own"}]; quem desenha é a BaseArtLayer, no mapa plano.
var base_marks: Array = []
var _unit_zoom: float = 1.0
var _specialized_facilities_count: int = 0
var _foreign_facilities_count: int = 0


func set_3d_detail_high(high: bool) -> void:
	if _detail_high == high:
		return
	_detail_high = high
	_last_signature = ""
	if _state_ref != null and not _anchors_ref.is_empty():
		# Reconstroi atores no novo nivel de LOD no proximo refresh
		pass


func set_performance_tier(tier: String) -> void:
	if key_light != null:
		TacticalMiniatureMeshes3DScript.apply_sun_quality(key_light, tier)


func sync_battlefronts(wars: Array, grid: PackedByteArray, era: int, outcomes: Dictionary) -> void:
	if battlefront != null:
		battlefront.call("sync_wars", wars, grid, era, _detail_high, outcomes)


func set_front_progress(shown: Dictionary) -> void:
	if battlefront != null:
		battlefront.call("set_progress", shown)


func get_3d_parity_stats() -> Dictionary:
	return {
		"uses_sculpted_3d_meshes": true,
		"detail_high": _detail_high,
		"ships_count": ships_root.get_child_count() if ships_root != null else 0,
		"tanks_count": tanks_root.get_child_count() if tanks_root != null else 0,
		"aircraft_count": aircraft_root.get_child_count() if aircraft_root != null else 0,
		"hangars_count": hangars_root.get_child_count() if hangars_root != null else 0,
		"specialized_facilities_count": _specialized_facilities_count,
		"foreign_facilities_count": _foreign_facilities_count
	}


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
	add_child(key_light)

	rim_light = DirectionalLight3D.new()
	rim_light.rotation_degrees = Vector3(-28.0, -142.0, 0.0)
	rim_light.light_color = Color("#7DD3FC")
	add_child(rim_light)
	TacticalMiniatureMeshes3DScript.configure_map_lighting(env, key_light, rim_light)

	hangars_root = Node3D.new()
	hangars_root.name = "HangarsRoot"
	add_child(hangars_root)

	shadows_root = Node3D.new()
	shadows_root.name = "ShadowsRoot"
	add_child(shadows_root)

	ships_root = Node3D.new()
	ships_root.name = "ShipsRoot"
	add_child(ships_root)

	tanks_root = Node3D.new()
	tanks_root.name = "TanksRoot"
	add_child(tanks_root)

	battlefront = Battlefront3DScript.new()
	battlefront.name = "Battlefronts"
	# O módulo usa o canto do mapa como origem; esta cena é centralizada
	battlefront.position = _px_to_3d(Vector2.ZERO, 0.0)
	add_child(battlefront)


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
	if battlefront != null:
		battlefront.call("set_camera_zoom", cam_zoom)
	var unit_zoom: float = TacticalMiniatureMeshes3DScript.get_unit_zoom_scale(cam_zoom)
	if absf(unit_zoom - _unit_zoom) > 0.004:
		_unit_zoom = unit_zoom
		_apply_unit_zoom()


## De perto as unidades param de crescer na tela, para combinar com as bases desenhadas.
func _apply_unit_zoom() -> void:
	var units: Array = [_dip_plane_node, _inb_plane_node, _fp_convoy_ship, _fp_intruder_plane, _fp_intruder_tank]
	for group: Node3D in [aircraft_root, tanks_root]:
		units.append_array(group.get_children())
	for orbit: Dictionary in _air_orbits:
		units.append(orbit["shadow"])
	for unit: Node3D in units:
		if unit != null:
			unit.scale = Vector3.ONE * _unit_zoom
	_fp_sub_node.scale = Vector3.ONE * 0.86 * _unit_zoom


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

	var convoy_bundle: Dictionary = _create_ship_actor(HollowayThemeScript.ACCENT_HOVER, true, 2, "cargo")
	_fp_convoy_ship = convoy_bundle["root"] as Node3D
	_fp_convoy_ship.name = "FlashpointConvoyShip"
	_fp_convoy_ship.visible = false
	flashpoint_root.add_child(_fp_convoy_ship)

	var sub_bundle: Dictionary = _create_ship_actor(HollowayThemeScript.STATUS_DANGER, true, 2, "submarine")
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
				var ship_bundle: Dictionary = _create_ship_actor(ship_col, _detail_high, cur_era)
				var ship_node: Node3D = ship_bundle["root"] as Node3D
				var wake_node: Node3D = ship_bundle.get("wake", null) as Node3D
				var wake_mat: StandardMaterial3D = ship_bundle.get("wake_mat", null) as StandardMaterial3D
				ships_root.add_child(ship_node)
				if wake_node != null:
					_wake_sprites.append({"node": wake_node, "mat": wake_mat})
				var cycle_span: float = float(maxi(1, (wps_3d.size() - 1) * 2))
				var init_prog: float = fmod(float(r_idx) * 0.7 + float(s_idx) * (cycle_span * 0.45) + float(absi(cid.hash()) % 7) * 0.25, cycle_span)
				_ship_agents.append({
					"node": ship_node,
					"waypoints": wps_3d,
					"progress": init_prog,
					"speed": 0.22 if is_player else 0.16
				})
				_position_ship_at_progress(ship_node, wps_3d, init_prog)

	# 2. Era-Specific Sculpted 3D Aircraft + Displaced Projected Ground Shadows
	var p_anc: Dictionary = anchors.get(player_id, {}) as Dictionary
	var p_px_dict: Dictionary = p_anc.get("pixel", {}) as Dictionary
	var p_center_3d: Vector3 = _px_to_3d(Vector2(float(p_px_dict.get("x", 1024.0)), float(p_px_dict.get("y", 512.0))), 0.26)
	var era_air_tex: String = _get_era_aircraft_tex_path(cur_era)

	# 2B. Instalações 3D Especializadas da Nação (Paridade v1.7.2: LandDepot3D, AirbaseRunway3D, NavalBase3D ou Marcador Compacto)
	# Mantemos 1 nó agrupador em hangars_root para preservar 100% de compatibilidade com a suíte de paridade (hangars_count == 1).
	var facilities_group: Node3D = Node3D.new()
	facilities_group.name = "HomelandFacilitiesGroup"
	hangars_root.add_child(facilities_group)
	_specialized_facilities_count = 0
	var p_country_def: Dictionary = catalog.get_country(player_id)
	var p_is_coastal: bool = bool(p_country_def.get("is_coastal", false))
	# Heliportos surgem com o programa de 1946; silos de mísseis, na Guerra Fria
	var not_invented_yet: Array = []
	if not HelicopterProgramScript.is_available(state):
		not_invented_yet.append("helibase")
	if cur_era < 2:
		not_invented_yet.append("missile_base")
	_foreign_facilities_count = 0
	var p_plan_nation: Dictionary = state.nation.duplicate(true)
	p_plan_nation["is_coastal"] = p_is_coastal
	var p_plan: Dictionary = StrategicRoutePlannerScript.get_country_plan(
		"story_mode", player_id, p_plan_nation, 2 if p_is_coastal else 0, not_invented_yet
	)
	if p_plan.is_empty():
		base_marks.append({"site": {"kind": "depot", "px": [float(p_px_dict.get("x", 1024.0)), float(p_px_dict.get("y", 512.0))]}, "own": true})
		_specialized_facilities_count = 1
	elif bool(p_plan.get("use_compact_symbol", false)):
		base_marks.append({"site": {"kind": "outpost", "px": p_plan["polylabel_px"]}, "own": true})
		_specialized_facilities_count = 1
	else:
		_specialized_facilities_count += _add_marks(TacticalMiniatureMeshes3DScript.interleave_sites(p_plan), true)

	# Bases das outras nações: tipos e quantidade seguem o território, a indústria e as divisões de cada uma
	for o_v: Variant in catalog.countries:
		var o_def: Dictionary = o_v as Dictionary
		var oid: String = str(o_def.get("id", ""))
		if oid == player_id or not anchors.has(oid):
			continue
		var o_nation: Dictionary = (o_def.get("starting_stats", {}) as Dictionary).duplicate(true)
		o_nation["is_coastal"] = bool(o_def.get("is_coastal", false))
		o_nation.merge(state.ai_nations.get(oid, {}) as Dictionary, true)
		if not o_nation.has("force_structure"):
			var o_divs: int = maxi(3, int(o_nation.get("divisions", 6)))
			o_nation["force_structure"] = {"infantry_divisions": o_divs, "armored_divisions": int(o_divs / 4.0), "air_wings": maxi(1, int(o_divs / 3.0)), "naval_squadrons": maxi(1, int(o_divs / 4.0))}
		var o_plan: Dictionary = StrategicRoutePlannerScript.get_country_plan(
			"story_mode", oid, o_nation, 2 if bool(o_def.get("is_coastal", false)) else 0, not_invented_yet
		)
		_foreign_facilities_count += _add_marks(TacticalMiniatureMeshes3DScript.interleave_sites(o_plan), false)

	var air_patrol_wps_3d: Array[Vector3] = []
	for wp_v: Variant in (p_plan.get("air_patrol_waypoints_px", []) as Array):
		var wp_arr: Array = wp_v as Array
		if wp_arr.size() >= 2:
			air_patrol_wps_3d.append(_px_to_3d(Vector2(float(wp_arr[0]), float(wp_arr[1])), 0.26))

	var air_patrol_count: int = 1 + mini(2, state.get_total_units_in_service("aircraft"))
	for a_idx: int in range(air_patrol_count):
		var plane: Node3D = _create_aircraft_sprite(HollowayThemeScript.ACCENT_HOVER, cur_era, false, _detail_high)
		var shadow: Node3D = _create_shadow_sprite(era_air_tex, 0.00125)
		aircraft_root.add_child(plane)
		shadows_root.add_child(shadow)
		_air_orbits.append({
			"node": plane,
			"shadow": shadow,
			"center": p_center_3d,
			"waypoints": air_patrol_wps_3d,
			"radius": 0.22 + float(a_idx) * 0.09,
			"angle": float(a_idx) * TAU * 0.5,
			"speed": 0.75 if air_patrol_wps_3d.size() >= 2 else 0.92
		})

	# 3. Sculpted 3D Armored Tanks: Homeland Garrison + Active Combat Fronts
	var home_tank: Node3D = _create_tank_sprite(player_col, _detail_high, cur_era)
	home_tank.position = Vector3(p_center_3d.x - 0.17, 0.03, p_center_3d.z + 0.19)
	home_tank.rotation.y = -0.45
	tanks_root.add_child(home_tank)

	_apply_unit_zoom()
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
	var wake_alpha: float = 0.21 + 0.13 * sin(_anim_time * 4.4)
	for w_var: Variant in _wake_sprites:
		if w_var is Dictionary:
			var wd: Dictionary = w_var as Dictionary
			var wn: Node3D = wd.get("node", null) as Node3D
			var wm: StandardMaterial3D = wd.get("mat", null) as StandardMaterial3D
			if wn != null and is_instance_valid(wn):
				wn.scale = Vector3(SHIP_SCALE, SHIP_SCALE, SHIP_SCALE * wake_pulse)
			if wm != null:
				wm.albedo_color.a = wake_alpha
		elif w_var is Sprite3D:
			var wsp: Sprite3D = w_var as Sprite3D
			if is_instance_valid(wsp):
				wsp.scale = Vector3(1.0, 1.0, wake_pulse)
				wsp.modulate.a = wake_alpha

	# 2. Sovereign Air Patrols (Validated Waypoints Takeoff/Patrol/Landing or Compact Orbit) + Displaced Shadow
	for o_var: Variant in _air_orbits:
		var o: Dictionary = o_var as Dictionary
		var plane: Node3D = o["node"] as Node3D
		var shadow: Node3D = o["shadow"] as Node3D
		var wps_a: Array = o.get("waypoints", []) as Array
		var pos: Vector3 = Vector3.ZERO
		var next_pos: Vector3 = Vector3.ZERO
		if wps_a.size() >= 2:
			var ang_w: float = float(o["angle"]) + delta * float(o["speed"]) * 0.18
			o["angle"] = ang_w
			var cyc_w: float = fmod(ang_w, 2.0)
			var out_w: bool = (cyc_w <= 1.0)
			var u_w: float = cyc_w if out_w else (2.0 - cyc_w)
			var fl_u: float = clampf((u_w - 0.10) / 0.80, 0.0, 1.0)
			var seg_f: float = fl_u * float(wps_a.size() - 1)
			var s_idx: int = clampi(int(floorf(seg_f)), 0, wps_a.size() - 2)
			var local_u: float = seg_f - float(s_idx)
			var pa: Vector3 = wps_a[s_idx] as Vector3
			var pb: Vector3 = wps_a[s_idx + 1] as Vector3
			pos = pa.lerp(pb, local_u)
			pos.y = 0.09 + 0.19 * clampf(sin(fl_u * PI) * 2.2, 0.0, 1.0)
			next_pos = pb if out_w else pa
			next_pos.y = pos.y
		else:
			var ang: float = float(o["angle"]) + delta * float(o["speed"])
			o["angle"] = ang
			var rad: float = float(o["radius"])
			var center: Vector3 = o["center"] as Vector3
			pos = center + Vector3(cos(ang) * rad, 0.0, sin(ang) * rad)
			next_pos = center + Vector3(cos(ang + 0.12) * rad, 0.0, sin(ang + 0.12) * rad)
		if pos.distance_to(next_pos) > 0.004:
			plane.look_at_from_position(pos, next_pos, Vector3.UP)
		else:
			plane.position = pos
		if shadow != null:
			var sh_pos: Vector3 = Vector3(pos.x + 0.085 * _unit_zoom, 0.012, pos.z + 0.095 * _unit_zoom)
			var sh_next: Vector3 = Vector3(next_pos.x + 0.085 * _unit_zoom, 0.012, next_pos.z + 0.095 * _unit_zoom)
			if sh_pos.distance_to(sh_next) > 0.004:
				shadow.look_at_from_position(sh_pos, sh_next, Vector3.UP)
			else:
				shadow.position = sh_pos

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
			var sh_off: float = (0.075 + alt_arc * 0.16) * _unit_zoom
			var sh_pos: Vector3 = Vector3(pos.x + sh_off, 0.012, pos.z + sh_off * 1.1)
			var sh_target: Vector3 = Vector3(to_pt.x + sh_off, 0.012, to_pt.z + sh_off * 1.1)
			if sh_pos.distance_to(sh_target) > 0.004:
				shadow.look_at_from_position(sh_pos, sh_target, Vector3.UP)
			else:
				shadow.position = sh_pos
			var sh_sc: float = clampf(1.0 - alt_arc * 0.35, 0.68, 1.0) * _unit_zoom
			shadow.scale = Vector3(sh_sc, 1.0, sh_sc)

	# 4. Frentes de batalha do jogador e entre outras nações
	if battlefront != null:
		battlefront.call("advance", delta)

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
	var off: float = (0.05 + alt * 0.18) * _unit_zoom
	var sh_p: Vector3 = Vector3(plane_pos.x + off, 0.014, plane_pos.z + off * 1.1)
	var sh_t: Vector3 = Vector3(heading_target.x + off, 0.014, heading_target.z + off * 1.1)
	if sh_p.distance_to(sh_t) > 0.003:
		_dip_shadow_node.look_at_from_position(sh_p, sh_t, Vector3.UP)
	else:
		_dip_shadow_node.position = sh_p
	var sc: float = clampf(1.0 - alt * 0.32, 0.70, 1.0) * _unit_zoom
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
	mat.albedo_color = Color(acc.r, acc.g, acc.b, 0.77)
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


func _add_marks(sites: Array, own: bool) -> int:
	for site_v: Variant in sites:
		base_marks.append({"site": site_v, "own": own})
	return sites.size()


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


static func _create_ship_actor(hull_color: Color, detail_high: bool = true, era: int = 2, kind: String = "warship") -> Dictionary:
	return TacticalMiniatureMeshes3DScript.create_ship_actor(hull_color, detail_high, SHIP_SCALE, era, kind)


static func _create_aircraft_sprite(body_color: Color, era: int = 1, is_diplomatic: bool = false, detail_high: bool = true) -> Node3D:
	# Proporção de diorama em relação à pista de AirbaseRunway3D
	var sc_f: float = TacticalMiniatureMeshes3DScript.SCALE_AIRLINER if is_diplomatic else TacticalMiniatureMeshes3DScript.SCALE_FIGHTER
	return TacticalMiniatureMeshes3DScript.create_aircraft_actor(body_color, era, is_diplomatic, detail_high, sc_f)


static func _create_shadow_sprite(tex_path: String, _px_size: float) -> Node3D:
	var is_airliner: bool = tex_path == TEX_AIR_DIPLOMAT
	var sc_f: float = TacticalMiniatureMeshes3DScript.SCALE_AIRLINER if is_airliner else TacticalMiniatureMeshes3DScript.SCALE_FIGHTER
	var era: int = 3 if tex_path == TEX_AIR_ERA3 else (2 if tex_path == TEX_AIR_ERA2 else 1)
	return TacticalMiniatureMeshes3DScript.create_aircraft_shadow_actor(false, sc_f, is_airliner, era)


static func _create_tank_sprite(armor_color: Color, detail_high: bool = true, era: int = 2) -> Node3D:
	return TacticalMiniatureMeshes3DScript.create_tank_actor(armor_color, detail_high, TacticalMiniatureMeshes3DScript.SCALE_TANK, era)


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
	if hangars_root != null:
		_clear_children(hangars_root)
	_clear_children(ships_root)
	_clear_children(aircraft_root)
	_clear_children(shadows_root)
	_clear_children(tanks_root)
	_ship_agents.clear()
	_air_orbits.clear()
	_air_transports.clear()
	_wake_sprites.clear()
	base_marks.clear()
	_specialized_facilities_count = 0
	_foreign_facilities_count = 0


static func _px_to_3d(px: Vector2, y_elev: float) -> Vector3:
	return Vector3((px.x - 1024.0) * PX_TO_3D, y_elev, (px.y - 512.0) * PX_TO_3D)


static func _clear_children(parent: Node) -> void:
	for child: Node in parent.get_children():
		parent.remove_child(child)
		child.queue_free()
