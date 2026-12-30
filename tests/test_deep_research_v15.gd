class_name TestDeepResearchV15
extends RefCounted
## Suíte 26 — Evolução Gráfica v1.5 (Deep Research G1–G6):
## Valida:
## - G1: Imagem única 512x512 com normais, rugosidade e desgaste (surface_detail.png).
## - G2: ReflectionProbe UPDATE_ONCE escalonado exclusivamente em high/ultra.
## - G3: Budget de partículas de solda GPUParticles3D e feedback de montagem.
## - G4: Color Grading por Era (Environment.adjustment_*) sem ativar Glow/SSAO no GLES3.
## - G5: Biblioteca 3D compartilhada com LOD (redução >= 30% de triângulos em LOD Low)
##       e paridade 3D completa no Modo História (navios, aviões, tanques e hangar Quonset 3D).
## - G6: Micro-Escalador Dinâmico de Resolução 3D com recuperação automática no PerformanceManager.

const PerformanceManagerScript = preload("res://core/performance_manager.gd")
const CatalogLoaderScript = preload("res://core/catalog_loader.gd")
const GameStateScript = preload("res://core/game_state.gd")
const VehicleHangar3DScript = preload("res://scenes/workshop/vehicle_hangar_3d.gd")
const TacticalMiniatureMeshes3DScript = preload("res://scenes/map/tactical_miniature_meshes_3d.gd")
const UnitMiniatures3DScript = preload("res://scenes/map/unit_miniatures_3d.gd")


static func _has_mesh_instance_descendant(node: Node) -> bool:
	if node is MeshInstance3D or (node is MultiMeshInstance3D and (node as MultiMeshInstance3D).multimesh.instance_count > 0):
		return true
	for ch: Node in node.get_children():
		if _has_mesh_instance_descendant(ch):
			return true
	return false


static func run(t: RefCounted, tree: SceneTree) -> void:
	# 1. Contratos de Tier v1.5 no PerformanceManager (proteção 2-4 GB RAM + escalonamento LOD/Probe/Solda/Cor)
	var ul: Dictionary = PerformanceManagerScript.get_tier_specs(PerformanceManagerScript.PRESET_ULTRA_LIGHT)
	var eco: Dictionary = PerformanceManagerScript.get_tier_specs(PerformanceManagerScript.PRESET_ECO)
	var bal: Dictionary = PerformanceManagerScript.get_tier_specs(PerformanceManagerScript.PRESET_BALANCED)
	var hi: Dictionary = PerformanceManagerScript.get_tier_specs(PerformanceManagerScript.PRESET_HIGH)
	var ult: Dictionary = PerformanceManagerScript.get_tier_specs(PerformanceManagerScript.PRESET_ULTRA)

	for low_v: Variant in [ul, eco]:
		var sp: Dictionary = low_v as Dictionary
		var tn: String = str(sp.get("tier", ""))
		t.assert_false(bool(sp.get("hangar_reflection_probe", true)), "%s: reflection_probe=false" % tn)
		t.assert_false(bool(sp.get("hangar_color_grading", true)), "%s: color_grading=false" % tn)
		t.assert_eq(int(sp.get("hangar_weld_sparks", -1)), 0, "%s: weld_sparks=0" % tn)
		t.assert_false(bool(sp.get("map_3d_detail_high", true)), "%s: map_3d_detail_high=false (usa LOD Low)" % tn)
		t.assert_true(float(sp.get("mesh_lod_threshold", 0.0)) >= 2.5, "%s: mesh_lod_threshold agressivo (>=2.5)" % tn)

	t.assert_false(bool(bal.get("hangar_reflection_probe", true)), "balanced: reflection_probe=false")
	t.assert_true(bool(bal.get("hangar_color_grading", false)), "balanced: color_grading=true")
	t.assert_true(int(bal.get("hangar_weld_sparks", 0)) >= 8, "balanced: weld_sparks >= 8")
	t.assert_true(bool(bal.get("map_3d_detail_high", false)), "balanced: map_3d_detail_high=true")

	for top_v: Variant in [hi, ult]:
		var sp2: Dictionary = top_v as Dictionary
		var tn2: String = str(sp2.get("tier", ""))
		t.assert_true(bool(sp2.get("hangar_reflection_probe", false)), "%s: reflection_probe=true" % tn2)
		t.assert_true(bool(sp2.get("hangar_color_grading", false)), "%s: color_grading=true" % tn2)
		t.assert_true(int(sp2.get("hangar_weld_sparks", 0)) >= 18, "%s: weld_sparks >= 18" % tn2)
		t.assert_true(float(sp2.get("mesh_lod_threshold", 9.0)) <= 1.0, "%s: mesh_lod_threshold refinado (<=1.0)" % tn2)

	# 2. G6 — Micro-Escalador Dinâmico de Resolução 3D (atua entre 20-22 ms sem derrubar tier e recupera depois!)
	var pm: RefCounted = PerformanceManagerScript.new()
	pm.call("configure_from_setting", PerformanceManagerScript.PRESET_HIGH)
	var base_sc: float = float(pm.call("get_effective_3d_scale"))
	t.assert_true(absf(base_sc - 1.25) < 0.01, "G6: escala inicial high = 1.25")

	var scaled_down: float = -1.0
	for _i: int in range(120):
		var dt_slow: float = 0.021 # 21 ms (~47 FPS -> acima de 20 ms, abaixo de 22 ms de queda de tier!)
		var dg: Dictionary = pm.call("record_frame_delta", dt_slow) as Dictionary
		t.assert_true(dg.is_empty(), "G6: 21 ms não deve derrubar o tier inteiro")
		var ns: float = float(pm.call("record_dynamic_resolution_delta", dt_slow))
		if ns > 0.0:
			scaled_down = ns
			break
	t.assert_true(scaled_down > 0.0 and scaled_down < base_sc, "G6: micro-escalador reduziu scaling_3d_scale suavemente (%.2f < %.2f)" % [scaled_down, base_sc])
	t.assert_true(float(pm.call("get_dynamic_resolution_multiplier")) < 0.95, "G6: multiplicador dinâmico reduzido")

	var recovered: float = -1.0
	for _j: int in range(420):
		var dt_fast: float = 0.014 # ~71 FPS estáveis
		pm.call("record_frame_delta", dt_fast)
		var rs: float = float(pm.call("record_dynamic_resolution_delta", dt_fast))
		if rs > 0.0:
			recovered = rs
			break
	t.assert_true(recovered >= base_sc - 0.01, "G6: micro-escalador recuperou escala 3D após estabilidade (%.2f)" % recovered)
	t.assert_true(absf(float(pm.call("get_dynamic_resolution_multiplier")) - 1.0) < 0.01, "G6: multiplicador restaurado para 1.0")

	# 3. G1 + G2 + G3 + G4 no Hangar 3D
	var cat: RefCounted = CatalogLoaderScript.new()
	cat.load_all()
	var hangar: Node3D = VehicleHangar3DScript.new() as Node3D
	tree.root.add_child(hangar)
	await tree.process_frame

	hangar.call("apply_pacote_b_specs", ul)
	var st_ul: Dictionary = hangar.call("get_render_stats") as Dictionary
	t.assert_eq(int(st_ul.get("surface_detail_level", -1)), 0, "G1: ultra_light fica na pintura fosca")
	t.assert_false(bool(st_ul.get("has_color_grading", true)), "G4: ultra_light não ativa color grading")
	t.assert_eq(int(st_ul.get("weld_sparks_budget", -1)), 0, "G3: ultra_light weld_sparks=0")

	hangar.call("apply_pacote_b_specs", ult)
	var st_ult: Dictionary = hangar.call("get_render_stats") as Dictionary
	t.assert_eq(int(st_ult.get("surface_detail_level", 0)), 2, "G1: ultra usa normais, rugosidade e desgaste nas três projeções")
	t.assert_true(bool(st_ult.get("reflection_probe_enabled", false)), "G2: ReflectionProbe habilitado em ultra")
	t.assert_true(bool(st_ult.get("has_color_grading", false)), "G4: Color Grading ativo em ultra")
	t.assert_eq(int(st_ult.get("weld_sparks_budget", 0)), 24, "G3: budget de faíscas de solda = 24 em ultra")
	t.assert_false(bool(st_ult.get("ssao_enabled", true)), "Invariante GLES3: SSAO permanece false")
	t.assert_false(bool(st_ult.get("glow_enabled", true)), "Invariante GLES3: Glow permanece false")

	# Verificar progressão de saturação do Color Grading por Era 1 -> 2 -> 3
	var tank_p: Dictionary = {"chassis": "ch_light_riveted", "engine": "eng_gas_inline", "armor": "arm_thin_plate", "armament": "wpn_37mm_rapid"}
	hangar.call("update_vehicle", "tank", tank_p, cat, 1, true, false, "bra")
	var env_h: Environment = hangar.get("_env") as Environment
	var sat_e1: float = env_h.adjustment_saturation
	hangar.call("update_vehicle", "tank", tank_p, cat, 2, true, false, "bra")
	var sat_e2: float = env_h.adjustment_saturation
	hangar.call("update_vehicle", "tank", tank_p, cat, 3, true, false, "bra")
	var sat_e3: float = env_h.adjustment_saturation
	t.assert_true(sat_e1 < sat_e2 and sat_e2 < sat_e3, "G4: Color Grading diferencia Era 1 (%.2f) < Era 2 (%.2f) < Era 3 (%.2f)" % [sat_e1, sat_e2, sat_e3])

	tree.root.remove_child(hangar)
	hangar.queue_free()
	await tree.process_frame

	# 4. G5 — Biblioteca 3D Compartilhada com LOD + Paridade 3D Completa no Modo História
	var lod_st: Dictionary = TacticalMiniatureMeshes3DScript.get_lod_stats()
	t.assert_true(int(lod_st.get("mesh_keys_count", 0)) >= 12, "G5: biblioteca compartilhada possui >= 12 malhas 3D (atual: %d)" % int(lod_st.get("mesh_keys_count", 0)))
	t.assert_true(int(lod_st.get("high_total_tris", 0)) > int(lod_st.get("low_total_tris", 999999)), "G5: LOD High possui mais triângulos que LOD Low")
	t.assert_true(float(lod_st.get("lod_reduction_pct", 0.0)) >= 30.0, "G5: LOD Low reduz triângulos em >= 30%% (atual: %.1f%%)" % float(lod_st.get("lod_reduction_pct", 0.0)))

	var f_anc: FileAccess = FileAccess.open("res://assets/map/map_anchors.json", FileAccess.READ)
	t.assert_true(f_anc != null, "G5: map_anchors.json existe e pode ser lido")
	var anchors: Dictionary = (JSON.parse_string(f_anc.get_as_text()) as Dictionary).get("countries", {}) as Dictionary
	f_anc.close()
	var st_bra: RefCounted = GameStateScript.create_new("bra", cat, 193805)
	var minis: Node3D = UnitMiniatures3DScript.new() as Node3D
	minis.call("_ready")
	minis.call("rebuild_miniatures", st_bra, cat, anchors)

	var p_st: Dictionary = minis.call("get_3d_parity_stats") as Dictionary
	t.assert_true(bool(p_st.get("uses_sculpted_3d_meshes", false)), "G5: Modo História usa malhas 3D esculpidas")
	t.assert_eq(int(p_st.get("hangars_count", 0)), 1, "G5: Modo História instancia Hangar Quonset 3D na capital")
	t.assert_true(_has_mesh_instance_descendant(minis.get_node("ShipsRoot")), "G5: Navios do Modo História usam MeshInstance3D esculpido")
	t.assert_true(_has_mesh_instance_descendant(minis.get_node("AircraftRoot")), "G5: Aeronaves do Modo História usam MeshInstance3D esculpido")
	t.assert_true(_has_mesh_instance_descendant(minis.get_node("TanksRoot")), "G5: Tanques do Modo História usam MeshInstance3D esculpido")
	t.assert_true((minis.get("base_marks") as Array).size() >= 1, "G5: bases do Modo História chegam à camada do mapa")

	minis.call("set_3d_detail_high", false)
	t.assert_false(bool((minis.call("get_3d_parity_stats") as Dictionary).get("detail_high", true)), "G5: alternância LOD Low aplicada ao Modo História")
	minis.free()
