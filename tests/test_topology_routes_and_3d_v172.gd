class_name TestTopologyRoutesAnd3DV172
extends RefCounted

const GeographicTopologyServiceScript = preload("res://core/geographic_topology_service.gd")
const StrategicRoutePlannerScript = preload("res://core/strategic_route_planner.gd")
const TacticalMiniatureMeshes3DScript = preload("res://scenes/map/tactical_miniature_meshes_3d.gd")
const MapZoomDetailControllerScript = preload("res://scenes/map/map_zoom_detail_controller.gd")
const ForceInspectorDrawerScript = preload("res://scenes/ui/force_inspector_drawer.gd")
const FreeModeLivingMap3DScript = preload("res://scenes/map/free_mode_living_map_3d.gd")
const UnitMiniatures3DScript = preload("res://scenes/map/unit_miniatures_3d.gd")
const CatalogLoaderScript = preload("res://core/catalog_loader.gd")
const GameStateScript = preload("res://core/game_state.gd")
const FreeModeStateScript = preload("res://core/free_mode/free_mode_state.gd")
const FreeModeShellScript = preload("res://scenes/ui/free_mode_shell.gd")
const CartographicCamera2DScript = preload("res://scenes/map/cartographic_camera_2d.gd")


static func _make_grid(w: int, h: int, rows: Array) -> PackedInt32Array:
	var g: PackedInt32Array = PackedInt32Array()
	g.resize(w * h)
	g.fill(0)
	for y: int in range(mini(h, rows.size())):
		var row: Array = rows[y] as Array
		for x: int in range(mini(w, row.size())):
			g[y * w + x] = int(row[x])
	return g


static func _count_mesh_instances(node: Node) -> int:
	var cnt: int = 1 if node is MeshInstance3D else 0
	for c: Node in node.get_children():
		cnt += _count_mesh_instances(c)
	return cnt


static func _count_fonts_below_22(node: Node) -> int:
	var bad: int = 0
	if node is Control:
		var ctrl: Control = node as Control
		if ctrl.has_theme_font_size_override("font_size"):
			var fsz: int = ctrl.get_theme_font_size("font_size")
			if fsz > 0 and fsz < 22:
				bad += 1
	for c: Node in node.get_children():
		bad += _count_fonts_below_22(c)
	return bad


static func run(t: RefCounted, tree: SceneTree) -> void:
	# =========================================================================
	# 1. F3.1 — HALF-EDGE ESTRITAMENTE SIMPLES POR COMPONENTE (5 PADRÕES SINTÉTICOS)
	# =========================================================================
	# 1a. Tabuleiro 2x2 (1 na diagonal principal)
	var g_check: PackedInt32Array = _make_grid(4, 4, [
		[0, 0, 0, 0],
		[0, 1, 0, 0],
		[0, 0, 1, 0],
		[0, 0, 0, 0]
	])
	var r_check: Dictionary = GeographicTopologyServiceScript.extract_components_and_rings(g_check, 4, 4, false)
	t.assert_eq(int(r_check["components"]), 2, "F3: Tabuleiro 2x2 gera 2 componentes 4-conectadas")
	t.assert_eq(int(r_check["open_rings"]), 0, "F3: Tabuleiro 2x2 possui 0 anéis abertos")
	t.assert_eq(int(r_check["repeated_vertices"]), 0, "F3: Tabuleiro 2x2 possui 0 vértices repetidos (0 figura-8)")

	# 1b. Vértice de 4 países distintos
	var g_quad: PackedInt32Array = _make_grid(4, 4, [
		[0, 0, 0, 0],
		[0, 1, 2, 0],
		[0, 3, 4, 0],
		[0, 0, 0, 0]
	])
	var r_quad: Dictionary = GeographicTopologyServiceScript.extract_components_and_rings(g_quad, 4, 4, false)
	t.assert_eq(int(r_quad["components"]), 4, "F3: Vértice de 4 países gera 4 componentes")
	t.assert_eq(int(r_quad["open_rings"]), 0, "F3: Vértice de 4 países possui 0 anéis abertos")
	t.assert_eq(int(r_quad["repeated_vertices"]), 0, "F3: Vértice de 4 países possui 0 vértices repetidos")

	# 1c. Sela C-pinch (componente única com furo tocando vértice diagonal)
	var g_pinch: PackedInt32Array = _make_grid(5, 5, [
		[1, 1, 1, 1, 0],
		[1, 0, 1, 1, 0],
		[1, 1, 0, 1, 0],
		[1, 1, 1, 1, 0],
		[0, 0, 0, 0, 0]
	])
	var r_pinch: Dictionary = GeographicTopologyServiceScript.extract_components_and_rings(g_pinch, 5, 5, false)
	t.assert_eq(int(r_pinch["components"]), 1, "F3: C-pinch é 1 componente 4-conectada")
	t.assert_eq(int(r_pinch["open_rings"]), 0, "F3: C-pinch possui 0 anéis abertos")
	t.assert_eq(int(r_pinch["repeated_vertices"]), 0, "F3: C-pinch possui 0 vértices repetidos (outer e holes separados)")

	# 1d. Donut (enclave interno)
	var g_donut: PackedInt32Array = _make_grid(5, 5, [
		[0, 0, 0, 0, 0],
		[0, 1, 1, 1, 0],
		[0, 1, 0, 1, 0],
		[0, 1, 1, 1, 0],
		[0, 0, 0, 0, 0]
	])
	var r_donut: Dictionary = GeographicTopologyServiceScript.extract_components_and_rings(g_donut, 5, 5, false)
	t.assert_eq(int(r_donut["outer_rings"]), 1, "F3: Donut possui 1 anel externo")
	t.assert_eq(int(r_donut["hole_rings"]), 1, "F3: Donut possui 1 anel interno (hole)")
	t.assert_eq(int(r_donut["open_rings"]), 0, "F3: Donut possui 0 anéis abertos")

	# 1e. Wrap no antimeridiano (x=0 conectado a x=w-1)
	var g_wrap: PackedInt32Array = _make_grid(6, 4, [
		[0, 0, 0, 0, 0, 0],
		[1, 0, 0, 0, 0, 1],
		[1, 0, 0, 0, 0, 1],
		[0, 0, 0, 0, 0, 0]
	])
	var r_wrap: Dictionary = GeographicTopologyServiceScript.extract_components_and_rings(g_wrap, 6, 4, true)
	t.assert_eq(int(r_wrap["components"]), 1, "F3: Wrap horizontal une x=0 e x=w-1 em 1 componente")
	t.assert_eq(int(r_wrap["open_rings"]), 0, "F3: Wrap horizontal possui 0 anéis abertos")
	t.assert_eq(int(r_wrap["repeated_vertices"]), 0, "F3: Wrap horizontal possui 0 vértices repetidos")

	# =========================================================================
	# 2. F3.2 — QUANTIZAÇÃO EDT, SAT-OBB INTEGRAL & SUPERCOVER
	# =========================================================================
	var clear_2: float = GeographicTopologyServiceScript.edt_cells_to_safe_world_clearance(2.0)
	t.assert_true(clear_2 > 0.047, "F3: EDT_ocean >= 2.0 garante folga real pós-quantização > 0.047 u (obtido=%.5f)" % clear_2)

	var terrain_test: PackedInt32Array = PackedInt32Array()
	terrain_test.resize(512 * 256)
	terrain_test.fill(0)
	for yy: int in range(100, 140):
		for xx: int in range(200, 240):
			terrain_test[yy * 512 + xx] = 7
	var empty_strait: PackedByteArray = PackedByteArray()
	var obb_ok: bool = GeographicTopologyServiceScript.verify_full_obb_footprint(
		terrain_test, empty_strait, 7, 220.0, 120.0, 0.35, 0.20, 0.22, 0.80, 0.25, true
	)
	t.assert_true(obb_ok, "F3: SAT-OBB aprova instalação inteiramente no interior soberano")

	# Injeta enclave estrangeiro de 1 célula dentro da pegada rotacionada
	terrain_test[120 * 512 + 221] = 9
	var obb_bad: bool = GeographicTopologyServiceScript.verify_full_obb_footprint(
		terrain_test, empty_strait, 7, 220.0, 120.0, 0.35, 0.20, 0.22, 0.80, 0.25, true
	)
	t.assert_false(obb_bad, "F3: SAT-OBB rejeita pegada que intersecta 1 célula estrangeira interna")

	var super_ok: bool = GeographicTopologyServiceScript.verify_segment_supercover(
		205.0, 110.0, 235.0, 110.0,
		func(gx: int, gy: int) -> bool: return terrain_test[gy * 512 + gx] == 7
	)
	var super_bad: bool = GeographicTopologyServiceScript.verify_segment_supercover(
		205.0, 120.0, 235.0, 120.0,
		func(gx: int, gy: int) -> bool: return terrain_test[gy * 512 + gx] == 7
	)
	t.assert_true(super_ok, "F3: Supercover aprova segmento 100% soberano")
	t.assert_false(super_bad, "F3: Supercover rejeita segmento que cruza enclave estrangeiro")

	# =========================================================================
	# 3. F3.3 — CACHE PRÉ-ASSADO topology_cache_512.json & STRATEGIC ROUTE PLANNER
	# =========================================================================
	var cache: Dictionary = GeographicTopologyServiceScript.get_prebaked_topology_cache()
	var fm_topo: Dictionary = cache.get("free_mode", {}) as Dictionary
	var sm_topo: Dictionary = cache.get("story_mode", {}) as Dictionary
	t.assert_eq(fm_topo.size(), 40, "F3: topology_cache_512.json contém exatamente 40 países no Modo Livre")
	t.assert_eq(sm_topo.size(), 9, "F3: topology_cache_512.json contém exatamente 9 países no Modo História")

	for ll_id: String in ["eth", "kaz", "bol"]:
		var ll_plan: Dictionary = StrategicRoutePlannerScript.get_country_plan("free_mode", ll_id, {"is_coastal": false, "industry": 60.0, "treasury": 120.0, "divisions": 6}, 0)
		t.assert_eq((ll_plan.get("navals", []) as Array).size(), 0, "F3: País sem litoral '%s' tem 0 bases navais" % ll_id)

	var che_plan: Dictionary = StrategicRoutePlannerScript.get_country_plan("story_mode", "che", {"is_coastal": false, "industry": 65.0, "treasury": 150.0, "divisions": 4}, 0)
	t.assert_eq((che_plan.get("navals", []) as Array).size(), 0, "F3: Suíça (che) sem litoral tem 0 bases navais")
	for che_air_v: Variant in (che_plan.get("airbases", []) as Array):
		t.assert_eq(str((che_air_v as Dictionary).get("kind", "")), "airstrip", "F3: Suíça (che) só recebe pista curta, que cabe na fronteira")
	t.assert_eq(str(che_plan.get("air_patrol_mission", "")), StrategicRoutePlannerScript.AIR_MISSION_TACTICAL_SYMBOL, "F3: Suíça (che) usa prontidão aérea tática sem vazar fronteiras")

	var pse_plan: Dictionary = StrategicRoutePlannerScript.get_country_plan("free_mode", "pse", {"is_coastal": true, "industry": 30.0, "treasury": 50.0, "divisions": 2}, 1)
	var isr_plan: Dictionary = StrategicRoutePlannerScript.get_country_plan("free_mode", "isr", {"is_coastal": true, "industry": 75.0, "treasury": 160.0, "divisions": 6}, 1)
	# v2.0: microestados recebem postos pequenos conferidos pixel a pixel, no lugar do símbolo
	t.assert_true((pse_plan.get("depots", []) as Array).size() >= 1 and not bool(pse_plan.get("use_compact_symbol", false)), "F3: Microestado pse recebe posto avançado próprio")
	t.assert_true((isr_plan.get("depots", []) as Array).size() >= 1 and not bool(isr_plan.get("use_compact_symbol", false)), "F3: Microestado isr recebe posto avançado próprio")

	var irq_plan: Dictionary = StrategicRoutePlannerScript.get_country_plan("free_mode", "irq", {"is_coastal": true, "industry": 55.0, "treasury": 120.0, "divisions": 6, "force_structure": {"infantry_divisions": 4, "armored_divisions": 2, "air_wings": 1, "naval_squadrons": 1}}, 1)
	var gbr_plan: Dictionary = StrategicRoutePlannerScript.get_country_plan("free_mode", "gbr", {"is_coastal": true, "industry": 85.0, "treasury": 240.0, "divisions": 10, "force_structure": {"infantry_divisions": 6, "armored_divisions": 4, "air_wings": 3, "naval_squadrons": 3}}, 2)
	var bra_plan: Dictionary = StrategicRoutePlannerScript.get_country_plan("free_mode", "bra", {"is_coastal": true, "industry": 75.0, "treasury": 200.0, "divisions": 10, "force_structure": {"infantry_divisions": 7, "armored_divisions": 3, "air_wings": 2, "naval_squadrons": 2}}, 2)
	t.assert_true((irq_plan.get("navals", []) as Array).size() >= 1, "F3: Iraque (irq) encontra saída naval válida no Golfo Pérsico")
	t.assert_true((gbr_plan.get("navals", []) as Array).size() >= 1, "F3: Reino Unido (gbr) possui estaleiros navais aprovados")
	t.assert_true((bra_plan.get("depots", []) as Array).size() >= 2, "F3: Brasil (bra) distribui múltiplos depósitos de blindados")
	t.assert_true((bra_plan.get("airbases", []) as Array).size() >= 1, "F3: Brasil (bra) possui bases aéreas aprovadas no SAT-OBB")
	t.assert_true((bra_plan.get("air_patrol_waypoints_px", []) as Array).size() >= 2, "F3: Brasil (bra) possui waypoints de patrulha aérea soberana")

	# =========================================================================
	# 4. F4.1 — 7 MODELOS 3D, LOD >= 35%, DRAW CALLS <= 3 & DISTINÇÃO COMERCIAL/MILITAR
	# =========================================================================
	var lod_stats: Dictionary = TacticalMiniatureMeshes3DScript.get_lod_stats()
	t.assert_true(float(lod_stats.get("lod_reduction_pct", 0.0)) >= 35.0, "F4: Redução de triângulos LOD >= 35.0%% (obtido=%.1f%%)" % float(lod_stats.get("lod_reduction_pct", 0.0)))

	var depot_n: Node3D = TacticalMiniatureMeshes3DScript.create_land_depot_base(true, true, 0.55)
	var air_n: Node3D = TacticalMiniatureMeshes3DScript.create_airbase_runway_base(true, true, 0.55)
	var nav_n: Node3D = TacticalMiniatureMeshes3DScript.create_naval_shipyard_base(true, true, 0.55)
	for base_n: Node3D in [depot_n, air_n, nav_n]:
		var dc: int = _count_mesh_instances(base_n)
		t.assert_true(dc <= 3, "F4: Base '%s' respeita teto <= 3 draw calls (obtido=%d)" % [base_n.name, dc])
		t.assert_true(base_n.get_node_or_null("MacroCore") != null, "F4: Base '%s' possui nó MacroCore" % base_n.name)
		t.assert_true(base_n.get_node_or_null("RegionalLayer") != null, "F4: Base '%s' possui nó RegionalLayer" % base_n.name)
		t.assert_true(base_n.get_node_or_null("TacticalLayer") != null, "F4: Base '%s' possui nó TacticalLayer" % base_n.name)

	var comm_plane: Node3D = TacticalMiniatureMeshes3DScript.create_commercial_airliner_actor(Color("#2563EB"), false, true, 1.0, false)
	var diplo_plane: Node3D = TacticalMiniatureMeshes3DScript.create_commercial_airliner_actor(Color("#E5B342"), true, true, 1.0, false)
	var mil_fighter: Node3D = TacticalMiniatureMeshes3DScript.create_military_fighter_actor(Color("#EF4444"), 2, true, 1.0, false)
	t.assert_eq(str(comm_plane.get_meta("aircraft_role", "")), "commercial", "F4: Avião comercial identificado com aircraft_role == 'commercial'")
	t.assert_eq(str(diplo_plane.get_meta("aircraft_role", "")), "diplomatic", "F4: Avião diplomático identificado com aircraft_role == 'diplomatic'")
	t.assert_eq(str(mil_fighter.get_meta("aircraft_role", "")), "military", "F4: Caça militar identificado com aircraft_role == 'military'")
	t.assert_true(comm_plane.name != mil_fighter.name, "F4: Malha/ator comercial e militar são distintos")
	comm_plane.free()
	diplo_plane.free()
	mil_fighter.free()

	# =========================================================================
	# 5. F4.2 — MapZoomDetailController: HISTERESE, INICIALIZAÇÃO CONSERVADORA & 6 GATILHOS
	# =========================================================================
	var proj_px: float = MapZoomDetailControllerScript.compute_projected_px_logical(0.30, 1.0)
	t.assert_true(absf(proj_px - 30.0) < 0.01, "F4: projected_px_logical == 100 * d_world * cam_zoom (30.0 px)")

	# Inicialização conservadora dentro das bandas [19,22) e [35,40)
	var init_band1: int = MapZoomDetailControllerScript.evaluate_stage(-1, 20.5, 2)
	var init_band2: int = MapZoomDetailControllerScript.evaluate_stage(-1, 37.5, 2)
	t.assert_eq(init_band1, MapZoomDetailControllerScript.STAGE_MACRO, "F4: Inicialização conservadora em 20.5 px permanece MACRO")
	t.assert_eq(init_band2, MapZoomDetailControllerScript.STAGE_REGIONAL, "F4: Inicialização conservadora em 37.5 px permanece REGIONAL")

	# Histerese anti-tremor (sem flicker)
	var hold_reg: int = MapZoomDetailControllerScript.evaluate_stage(MapZoomDetailControllerScript.STAGE_REGIONAL, 20.0, 2)
	var drop_mac: int = MapZoomDetailControllerScript.evaluate_stage(MapZoomDetailControllerScript.STAGE_REGIONAL, 18.8, 2)
	var hold_tac: int = MapZoomDetailControllerScript.evaluate_stage(MapZoomDetailControllerScript.STAGE_TACTICAL, 36.5, 2)
	var drop_reg: int = MapZoomDetailControllerScript.evaluate_stage(MapZoomDetailControllerScript.STAGE_TACTICAL, 34.5, 2)
	t.assert_eq(hold_reg, MapZoomDetailControllerScript.STAGE_REGIONAL, "F4: Histerese segura REGIONAL em 20.0 px (> 19 px)")
	t.assert_eq(drop_mac, MapZoomDetailControllerScript.STAGE_MACRO, "F4: Histerese cai para MACRO em 18.8 px (<= 19 px)")
	t.assert_eq(hold_tac, MapZoomDetailControllerScript.STAGE_TACTICAL, "F4: Histerese segura TACTICAL em 36.5 px (> 35 px)")
	t.assert_eq(drop_reg, MapZoomDetailControllerScript.STAGE_REGIONAL, "F4: Histerese cai para REGIONAL em 34.5 px (<= 35 px)")

	# 6 Gatilhos Reativos
	var zc: RefCounted = MapZoomDetailControllerScript.new()
	zc.call("register_facility", depot_n, 0.25, true)
	zc.call("sync_camera_and_viewport", 2.0, Vector2(1080, 1920)) # 50 px -> TACTICAL
	var eval1: int = int((zc.call("get_debug_stats") as Dictionary)["evaluations"])
	t.assert_true((depot_n.get_node("TacticalLayer") as Node3D).visible, "F4: Em 50 px lógicos, TacticalLayer fica visível")
	# Gatilho 2/3: viewport/aspecto 9:16 -> 9:20
	zc.call("sync_camera_and_viewport", 2.0, Vector2(1080, 2400))
	var eval2: int = int((zc.call("get_debug_stats") as Dictionary)["evaluations"])
	t.assert_true(eval2 > eval1, "F4: Mudança de viewport/aspecto 9:16->9:20 dispara reavaliação")
	# Gatilho 4: facility scale
	zc.call("notify_facility_scale_changed", depot_n, 0.12)
	var eval3: int = int((zc.call("get_debug_stats") as Dictionary)["evaluations"])
	t.assert_true(eval3 > eval2, "F4: Mudança de escala de instalação dispara reavaliação")
	# Gatilho 5: performance tier ultra_light (teto REGIONAL)
	zc.call("notify_facility_scale_changed", depot_n, 0.30)
	zc.call("notify_performance_tier_changed", "ultra_light")
	t.assert_false((depot_n.get_node("TacticalLayer") as Node3D).visible, "F4: Tier ultra_light aplica teto STAGE_REGIONAL (oculta TacticalLayer)")
	# Gatilho 6: resolução interna 3D
	var eval4: int = int((zc.call("get_debug_stats") as Dictionary)["evaluations"])
	zc.call("notify_internal_3d_resolution_changed", 0.72, 2)
	var eval5: int = int((zc.call("get_debug_stats") as Dictionary)["evaluations"])
	t.assert_true(eval5 > eval4, "F4: Mudança de resolução interna 3D dispara reavaliação")
	depot_n.free()
	air_n.free()
	nav_n.free()

	# =========================================================================
	# 6. F2 — UI VERTICAL DO OOB (ForceInspectorDrawer em Modo História & Modo Livre)
	# =========================================================================
	var cat: RefCounted = CatalogLoaderScript.new()
	cat.load_all()
	var gs: RefCounted = GameStateScript.create_new("bra", cat, 17201)
	var drawer: Control = ForceInspectorDrawerScript.new()
	tree.root.add_child(drawer)
	await tree.process_frame
	drawer.call("open_for_category", "troops", gs, cat)
	await tree.process_frame
	t.assert_true(drawer.find_child("OobPersonnelCard", true, false) != null, "F2: ForceInspectorDrawer renderiza OobPersonnelCard no Modo História")
	t.assert_true(drawer.find_child("OobBranchCard_infantry", true, false) != null, "F2: ForceInspectorDrawer renderiza card de Infantaria")
	t.assert_true(drawer.find_child("OobBranchCard_armored", true, false) != null, "F2: ForceInspectorDrawer renderiza card de Blindados")
	t.assert_true(drawer.find_child("OobBranchCard_air", true, false) != null, "F2: ForceInspectorDrawer renderiza card de Alas Aéreas")
	t.assert_true(drawer.find_child("OobBranchCard_naval", true, false) != null, "F2: ForceInspectorDrawer renderiza card de Esquadras Navais")
	t.assert_eq(_count_fonts_below_22(drawer), 0, "F2: ForceInspectorDrawer mantém 0 fontes < 22px (acessibilidade portrait)")

	var fms: RefCounted = FreeModeStateScript.create_new("bra", 17202)
	drawer.call("open_for_category", "troops", fms, cat)
	await tree.process_frame
	t.assert_true(drawer.find_child("OobPersonnelCard", true, false) != null, "F2: ForceInspectorDrawer renderiza OobPersonnelCard no Modo Livre")
	t.assert_eq(_count_fonts_below_22(drawer), 0, "F2: ForceInspectorDrawer no Modo Livre mantém 0 fontes < 22px")
	drawer.call("open_for_category", "tank", fms, cat)
	await tree.process_frame
	t.assert_eq(_count_fonts_below_22(drawer), 0, "F2: Aba Tanques do ForceInspectorDrawer mantém 0 fontes < 22px")
	drawer.queue_free()
	await tree.process_frame

	# =========================================================================
	# 7. F5 — INTEGRAÇÃO NOS MAPAS VIVOS 3D (FreeModeLivingMap3D & UnitMiniatures3D)
	# =========================================================================
	var living: Node3D = FreeModeLivingMap3DScript.new()
	tree.root.add_child(living)
	await tree.process_frame
	var fm_anchors: Dictionary = {}
	for cid_k: Variant in fms.nations.keys():
		var cid_s: String = str(cid_k)
		var nd_fm: Dictionary = fms.nations[cid_s] as Dictionary
		var lon_v: float = float(nd_fm.get("lon", 0.0))
		var lat_v: float = float(nd_fm.get("lat", 0.0))
		var px_v: Vector2 = FreeModeLivingMap3DScript.lonlat_to_px(lon_v, lat_v)
		fm_anchors[cid_s] = {"pixel": {"x": px_v.x, "y": px_v.y}}
	living.call("set_anchors", fm_anchors)
	living.call("rebuild_from_state", fms)
	living.call("sync_with_2d_camera", Vector2(1024, 512), 1.8, Vector2(1080, 1920))
	var l_stats: Dictionary = living.call("get_living_3d_stats") as Dictionary
	t.assert_true(int(l_stats.get("depots", 0)) >= 1, "F5: FreeModeLivingMap3D instancia LandDepot3D especializados")
	t.assert_true(int(l_stats.get("airbases", 0)) >= 1, "F5: FreeModeLivingMap3D instancia AirbaseRunway3D especializados")
	t.assert_true(int(l_stats.get("navals", 0)) >= 1, "F5: FreeModeLivingMap3D instancia NavalBase3D em países costeiros")
	t.assert_true(int(l_stats.get("commercial_planes", 0)) >= 1, "F5: FreeModeLivingMap3D instancia aviões comerciais civis distintos")
	t.assert_true(int(l_stats.get("military_fighters", 0)) >= 1, "F5: FreeModeLivingMap3D instancia caças militares da Força Aérea")
	t.assert_true((living.get("base_marks") as Array).size() >= 1, "F5: bases do Modo Livre chegam à camada do mapa")
	living.queue_free()

	# Story Mode UnitMiniatures3D
	var u3d: Node3D = UnitMiniatures3DScript.new()
	tree.root.add_child(u3d)
	await tree.process_frame
	var sm_anchors: Dictionary = {
		"bra": {"pixel": {"x": 740.0, "y": 640.0}},
		"usa": {"pixel": {"x": 460.0, "y": 290.0}},
		"che": {"pixel": {"x": 1070.0, "y": 250.0}}
	}
	u3d.call("rebuild_miniatures", gs, cat, sm_anchors)
	u3d.call("sync_with_2d_camera", Vector2(740, 640), 2.2, Vector2(1080, 1920))
	var p_stats: Dictionary = u3d.call("get_3d_parity_stats") as Dictionary
	t.assert_eq(int(p_stats.get("hangars_count", 0)), 1, "F5: UnitMiniatures3D preserva hangars_count == 1 (zero regressão Suíte 26)")
	t.assert_true(int(p_stats.get("specialized_facilities_count", 0)) >= 1, "F5: UnitMiniatures3D instancia instalações especializadas v1.7.2 no Modo História")
	u3d.queue_free()
	await tree.process_frame

	# =========================================================================
	# 8. REGRESSÃO: ZERO SOBREPOSIÇÃO DE BASES, ZOOM MÁXIMO >= 10x & MODO DEV SEM CRASH
	# =========================================================================
	var bra_depots: Array = bra_plan.get("depots", []) as Array
	var bra_airs: Array = bra_plan.get("airbases", []) as Array
	var any_overlap: bool = false
	for dp_v: Variant in bra_depots:
		var dp: Dictionary = dp_v as Dictionary
		var dpx: Array = dp.get("px", [0.0, 0.0]) as Array
		for ap_v: Variant in bra_airs:
			var ap: Dictionary = ap_v as Dictionary
			var apx: Array = ap.get("px", [0.0, 0.0]) as Array
			if Vector2(float(dpx[0]), float(dpx[1])).distance_to(Vector2(float(apx[0]), float(apx[1]))) < 18.0:
				any_overlap = true
	t.assert_false(any_overlap, "F5: Nenhuma base aérea sobrepõe depósito terrestre no Brasil")
	t.assert_true(CartographicCamera2DScript.BASE_MAX_ZOOM >= 10.0, "F5: Câmera permite zoom tático aprofundado (>= 10x)")

	var shell: Control = FreeModeShellScript.new()
	tree.root.add_child(shell)
	await tree.process_frame
	var fms_dev: RefCounted = FreeModeStateScript.create_new("bra", 17209)
	shell.call("enter_free_mode", fms_dev, null, cat)
	await tree.process_frame
	var dev_res: Dictionary = shell.call("enable_dev_sandbox_mode") as Dictionary
	if OS.has_feature("editor"):
		t.assert_true(bool(dev_res.get("ok", false)), "Modo Dev no Modo Livre ativa sem crash no Editor Godot")
		t.assert_true(int(dev_res.get("unlocked_count", 0)) >= 100, "Modo Dev libera todas as peças da Oficina sem P&D")
		t.assert_true(float((fms_dev.nations["bra"] as Dictionary).get("research_points", 0.0)) >= 9999.0, "Modo Dev define research_points >= 9999 sem crash")
	var pause_m: Control = shell.find_child("FreeModePauseMenuModal", true, false) as Control
	t.assert_true(pause_m != null and not pause_m.visible, "Modal de pausa permanece fechado (sem bloquear cliques no Modo Livre)")
	shell.queue_free()
	await tree.process_frame
