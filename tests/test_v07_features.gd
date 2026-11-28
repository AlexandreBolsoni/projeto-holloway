class_name TestV07Features
extends RefCounted
## Suíte 13 (v0.7.0) — Otimização Extrema, Cores Unificadas de Alianças, Formação de Gabinete,
## Oficina 144 Peças, Paginação 4 em 4, Nomes Culturais, Ciclo de Vida, Automação & Barra Lateral.

const CatalogLoaderScript = preload("res://core/catalog_loader.gd")
const GameStateScript = preload("res://core/game_state.gd")
const BlocAIScript = preload("res://core/bloc_ai.gd")
const CabinetSystemScript = preload("res://core/cabinet_system.gd")
const EconomySystemScript = preload("res://core/economy_system.gd")
const WeaponDesignerScript = preload("res://core/weapon_designer.gd")
const VehicleNamerScript = preload("res://core/vehicle_namer.gd")
const ProductionPlannerScript = preload("res://core/production_planner.gd")
const DiplomacySystemScript = preload("res://core/diplomacy_system.gd")
const TurnEngineScript = preload("res://core/turn_engine.gd")
const HollowayThemeScript = preload("res://scenes/theme/holloway_theme.gd")
const IconRegistryScript = preload("res://scenes/theme/icon_registry.gd")
const MapTabScript = preload("res://scenes/ui/map_tab.gd")
const WorkshopTabScript = preload("res://scenes/ui/workshop_tab.gd")
const CabinetFormationScreenScript = preload("res://scenes/ui/cabinet_formation_screen.gd")
const ForceInspectorDrawerScript = preload("res://scenes/ui/force_inspector_drawer.gd")
const CrisisModalScript = preload("res://scenes/ui/crisis_modal.gd")
const VehicleHangar3DScript = preload("res://scenes/workshop/vehicle_hangar_3d.gd")
const WorldMap25DScript = preload("res://scenes/map/world_map_25d.gd")
const TopHudScript = preload("res://scenes/ui/top_hud.gd")


static func _color_dist(a: Color, b: Color) -> float:
	return Vector3(a.r, a.g, a.b).distance_to(Vector3(b.r, b.g, b.b))


static func run(t: RefCounted, tree: SceneTree) -> void:
	var catalog: RefCounted = CatalogLoaderScript.new()
	catalog.load_all()

	# 1. Unified Unmistakable Bloc Colors
	t.assert_true(HollowayThemeScript.BLOC_AXIS != HollowayThemeScript.BLOC_COMINTERN,
		"v0.7: Eixo e Comintern possuem cores distintas no mapa")
	t.assert_true(_color_dist(HollowayThemeScript.BLOC_AXIS, HollowayThemeScript.BLOC_COMINTERN) > 0.35,
		"v0.7: Distância perceptual de cor Eixo vs Comintern > 0.35")
	t.assert_true(_color_dist(HollowayThemeScript.BLOC_ALLIES, HollowayThemeScript.BLOC_COMINTERN) > 0.35,
		"v0.7: Distância perceptual de cor Aliados vs Comintern > 0.35")
	t.assert_true(HollowayThemeScript.get_bloc_color("allies") == HollowayThemeScript.BLOC_ALLIES,
		"v0.7: get_bloc_color('allies') retorna BLOC_ALLIES")
	t.assert_true(HollowayThemeScript.get_bloc_color("comintern") == HollowayThemeScript.BLOC_COMINTERN,
		"v0.7: get_bloc_color('comintern') retorna BLOC_COMINTERN")

	# 2. Bloc Member Roster Listing (BlocAI + MapTab UI)
	var st: RefCounted = GameStateScript.create_new("bra", catalog, 202607)
	var allies_members: Array = BlocAIScript.get_bloc_members(st, catalog, "allies")
	var axis_members: Array = BlocAIScript.get_bloc_members(st, catalog, "axis")
	var comintern_members: Array = BlocAIScript.get_bloc_members(st, catalog, "comintern")
	t.assert_true(allies_members.size() >= 2, "v0.7: Aliados lista >= 2 membros na Era 1 (EUA + Reino Unido)")
	t.assert_true(axis_members.size() >= 2, "v0.7: Eixo lista >= 2 membros na Era 1 (Alemanha + Japão)")
	t.assert_true(comintern_members.size() >= 1, "v0.7: Comintern lista >= 1 membro na Era 1 (URSS)")

	var map_tab: Control = MapTabScript.new()
	tree.root.add_child(map_tab)
	map_tab.size = Vector2(1080.0, 900.0)
	map_tab.refresh(st, catalog, "usa")
	await tree.process_frame
	var allies_lbl: Node = map_tab.find_child("BlocMembersLabel_allies", true, false)
	var allies_sw: Node = map_tab.find_child("BlocColorSwatch_allies", true, false)
	t.assert_true(allies_lbl != null and (allies_lbl as Label).text.contains("Estados Unidos"),
		"v0.7: MapTab exibe lista explícita de membros dos Aliados ao escolher bloco")
	t.assert_true(allies_sw != null and (allies_sw as ColorRect).color == HollowayThemeScript.BLOC_ALLIES,
		"v0.7: MapTab exibe swatch com a cor exata do bloco Aliados")

	# When aligned, player joins bloc roster
	st.player_bloc = "allies"
	var allies_with_bra: Array = BlocAIScript.get_bloc_members(st, catalog, "allies")
	var has_bra: bool = false
	for m_v: Variant in allies_with_bra:
		if str((m_v as Dictionary).get("id", "")) == "bra":
			has_bra = true
	t.assert_true(has_bra, "v0.7: Ao alinhar-se aos Aliados, Brasil passa a constar na lista e cor dos Aliados")
	map_tab.refresh(st, catalog, "bra")
	await tree.process_frame
	var player_roster_lbl: Node = map_tab.find_child("BlocMembersLabel_allies", true, false)
	t.assert_true(player_roster_lbl != null and (player_roster_lbl as Label).text.contains("Brasil"),
		"v0.7: MapTab exibe a lista unificada da aliança do jogador após alinhamento")
	map_tab.queue_free()
	await tree.process_frame

	# 3. Enriched Ministers + Contextual Geopolitical Cabinet Analysis
	t.assert_eq(catalog.ministers.size(), 16, "v0.7: Catálogo mantém os 16 ministros enriquecidos (4 por pasta)")
	var all_enriched: bool = true
	for m_v: Variant in catalog.ministers:
		var m_d: Dictionary = m_v as Dictionary
		if str(m_d.get("education", "")).is_empty() or (m_d.get("pros", []) as Array).is_empty() or (m_d.get("cons", []) as Array).is_empty() or str(m_d.get("switch_advice", "")).is_empty():
			all_enriched = false
	t.assert_true(all_enriched, "v0.7: Todos os 16 ministros possuem formação, prós, contras e orientação de troca")

	var ctx_peace: Dictionary = CabinetSystemScript.analyze_global_context(st, catalog)
	t.assert_true(not str(ctx_peace.get("pressure_label", "")).is_empty(),
		"v0.7: analyze_global_context gera diagnóstico geopolítico")
	t.assert_true(not str(ctx_peace.get("summary_pt", "")).is_empty(),
		"v0.7: analyze_global_context resume pressão política e tensões externas")

	var war_st: RefCounted = GameStateScript.create_new("bra", catalog, 202607)
	war_st.global_tension = 85.0
	war_st.fronts.append({"id": "front_test_deu", "enemy_id": "deu", "status": "active", "progress": 0.0})
	var ctx_war: Dictionary = CabinetSystemScript.analyze_global_context(war_st, catalog)
	t.assert_true(int(ctx_war.get("player_fronts", 0)) > 0, "v0.7: Contexto detecta estado de guerra ativa")
	var def_hawk: Dictionary = catalog.get_minister_for_era("min_def_3", 1)
	var def_dove: Dictionary = catalog.get_minister_for_era("min_def_4", 1)
	var fit_hawk: Dictionary = CabinetSystemScript.evaluate_candidate_fit(war_st, catalog, def_hawk)
	var fit_dove: Dictionary = CabinetSystemScript.evaluate_candidate_fit(war_st, catalog, def_dove)
	t.assert_true(int(fit_hawk.get("fit_score", 0)) >= int(fit_dove.get("fit_score", 0)),
		"v0.7: Em guerra total, perfil de mobilização total tem aderência contextual >= perfil austero")
	t.assert_true(not str(fit_hawk.get("reason_pt", "")).is_empty(),
		"v0.7: evaluate_candidate_fit explica a razão da adequação ao cenário")

	# 4. CabinetFormationScreen Post-Election Flow + Minimum Font Size >= 22px
	var form_st: RefCounted = GameStateScript.create_new("bra", catalog, 202607)
	var form_screen: Control = CabinetFormationScreenScript.new()
	tree.root.add_child(form_screen)
	form_screen.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	form_screen.size = Vector2(1080.0, 1920.0)
	form_screen.visible = true
	form_screen.start_for_state(form_st, catalog, null)
	await tree.process_frame
	t.assert_eq(form_screen.get_selected_count(), 0, "v0.7: Tela de Formação começa sem ministros pré-selecionados")

	# Validate all visible labels in CabinetFormationScreen have font_size >= 22px
	var min_font_ok: bool = true
	var bad_label: String = ""
	var queue: Array[Node] = [form_screen]
	while not queue.is_empty():
		var cur: Node = queue.pop_front()
		if cur is Label and (cur as Label).is_visible_in_tree():
			var fs: int = (cur as Label).get_theme_font_size("font_size")
			if fs > 0 and fs < 22:
				min_font_ok = false
				bad_label = "%s (%dpx)" % [cur.name, fs]
		for ch: Node in cur.get_children():
			queue.append(ch)
	t.assert_true(min_font_ok, "v0.7: CabinetFormationScreen mantém fontes visíveis >= 22px (%s)" % bad_label)

	form_screen.select_recommended_for_all()
	await tree.process_frame
	t.assert_eq(form_screen.get_selected_count(), 4, "v0.7: Recomendação contextual preenche as 4 pastas do gabinete")

	var appointed_res: Dictionary = CabinetSystemScript.appoint_initial_cabinet(form_st, catalog, {
		"defense": "min_def_1",
		"economy": "min_eco_1",
		"health": "min_hea_1",
		"science": "min_sci_1"
	})
	t.assert_true(bool(appointed_res.get("ok", false)), "v0.7: appoint_initial_cabinet nomeia as 4 pastas gratuitamente na posse")
	t.assert_eq(str((form_st.cabinet["defense"] as Dictionary).get("minister_id", "")), "min_def_1",
		"v0.7: Ministro de Defesa escolhido na formação é gravado corretamente no estado")

	form_screen.queue_free()
	await tree.process_frame

	# 5. Icon Registry Integrity
	t.assert_true(IconRegistryScript.get_all_icon_ids().size() >= 60,
		"v0.7: IconRegistry indexa >= 60 ícones Phosphor offline")
	t.assert_true(IconRegistryScript.get_icon("tank") != null and IconRegistryScript.get_icon("handshake") != null,
		"v0.7: IconRegistry carrega ícones Phosphor SVG sem falhas")

	# 6. Phase 4: Cultural Military Naming (Brazil & other powers)
	var bra_tank_name: String = VehicleNamerScript.suggest_name("bra", "tank", 1, {
		"chassis": "ch_light_riveted", "engine": "eng_gas_inline", "armor": "arm_thin_plate", "armament": "wpn_37mm_rapid"
	}, catalog, [])
	var bra_air_name: String = VehicleNamerScript.suggest_name("bra", "aircraft", 1, {
		"airframe": "af_wooden_monocoque", "engine": "aeng_piston_prop", "avionics": "aav_optical_sight", "payload": "apay_autocannon_20mm"
	}, catalog, [])
	var bra_ship_name: String = VehicleNamerScript.suggest_name("bra", "ship", 1, {
		"hull": "sh_corvette_hull", "propulsion": "sprop_steam_boiler", "armor": "sarm_deck_steel", "weapons": "swpn_dual_120mm"
	}, catalog, [])
	t.assert_false(bra_tank_name.contains("Mk."), "v0.7: Nome brasileiro de tanque não usa genérico 'Mk.' (%s)" % bra_tank_name)
	t.assert_true(bra_tank_name.length() >= 4 and bra_air_name.length() >= 4 and bra_ship_name.length() >= 4,
		"v0.7: VehicleNamer gera designações culturais para tanques, aviões e navios")
	var bra_tank_name2: String = VehicleNamerScript.suggest_name("bra", "tank", 1, {
		"chassis": "ch_light_riveted", "engine": "eng_gas_inline", "armor": "arm_thin_plate", "armament": "wpn_37mm_rapid"
	}, catalog, [{"name": bra_tank_name}])
	t.assert_true(bra_tank_name2 != bra_tank_name, "v0.7: VehicleNamer evita colisão com projetos já existentes")

	# 7. Phase 4: Workshop Lifecycle (Pause/Cancel/Archive/Retire/Export) + Fiscal Relief
	var ws: RefCounted = GameStateScript.create_new("bra", catalog, 202607)
	var bp_res: Dictionary = WeaponDesignerScript.create_blueprint(
		ws, catalog, bra_tank_name, "ch_light_riveted", "eng_gas_inline", "arm_thin_plate", "wpn_37mm_rapid"
	)
	t.assert_true(bool(bp_res.get("ok", false)), "v0.7: Registro de protótipo com nome cultural funciona")
	var bp_id: String = str((bp_res.get("blueprint", {}) as Dictionary).get("id", ""))
	var cost_bd: Dictionary = WeaponDesignerScript.get_production_cost_breakdown((bp_res["blueprint"] as Dictionary)["stats"] as Dictionary)
	t.assert_true(float(cost_bd.get("total_treasury_cost", 0.0)) > 0.0 and int(cost_bd.get("production_turns", 0)) >= 2,
		"v0.7: Breakdown explícito de custo unitário de produção calculado corretamente")

	var st_prod: Dictionary = WeaponDesignerScript.start_production(ws, bp_id)
	t.assert_true(bool(st_prod.get("ok", false)), "v0.7: Início de produção cria ordem ativa")
	var ord_id: String = str((st_prod.get("order", {}) as Dictionary).get("id", ""))
	var mults_ws: Dictionary = CabinetSystemScript.compute_multipliers(ws, catalog)
	var prev_active: Dictionary = EconomySystemScript.preview_turn(ws, catalog, mults_ws)

	# Pause order -> reduces production cost immediately and freezes turns_remaining
	var p_res: Dictionary = WeaponDesignerScript.toggle_pause_production(ws, ord_id)
	t.assert_true(bool(p_res.get("ok", false)) and bool(p_res.get("paused", false)), "v0.7: Ordem de produção pausada com sucesso")
	var prev_paused: Dictionary = EconomySystemScript.preview_turn(ws, catalog, mults_ws)
	t.assert_true(float(prev_paused.get("net_treasury", 0.0)) > float(prev_active.get("net_treasury", 0.0)),
		"v0.7: Pausar ordem alivia imediatamente o cálculo de despesas/saldo")
	var turns_before_adv: int = int((ws.production_queue[0] as Dictionary).get("turns_remaining", 0))
	WeaponDesignerScript.advance_production(ws)
	t.assert_eq(int((ws.production_queue[0] as Dictionary).get("turns_remaining", 0)), turns_before_adv,
		"v0.7: Ordem pausada não avança nem consome turno na fábrica")

	# Cancel order -> 60% refund treasury + ore
	var tr_before_cancel: float = float(ws.nation.get("treasury", 0.0))
	var ore_before_cancel: float = float((ws.nation["stockpile"] as Dictionary).get("ore", 0.0))
	var c_res: Dictionary = WeaponDesignerScript.cancel_production_order(ws, ord_id)
	t.assert_true(bool(c_res.get("ok", false)), "v0.7: Cancelamento de produção bem-sucedido")
	t.assert_eq(ws.production_queue.size(), 0, "v0.7: Ordem cancelada removida da fila")
	t.assert_true(float(ws.nation.get("treasury", 0.0)) > tr_before_cancel and float((ws.nation["stockpile"] as Dictionary).get("ore", 0.0)) > ore_before_cancel,
		"v0.7: Cancelamento reembolsa 60% do investimento em Caixa e Minério")

	# Retire & Export obsolete units
	(ws.blueprints[0] as Dictionary)["units_in_service"] = 3
	ws.era = 2
	var ore_before_ret: float = float((ws.nation["stockpile"] as Dictionary).get("ore", 0.0))
	var ret_res: Dictionary = WeaponDesignerScript.retire_obsolete_units(ws, bp_id, 1)
	t.assert_true(bool(ret_res.get("ok", false)), "v0.7: Aposentar unidade defasada funciona")
	t.assert_eq(int((ws.blueprints[0] as Dictionary).get("units_in_service", 0)), 2, "v0.7: Aposentar reduz 1 unidade em serviço")
	t.assert_true(float((ws.nation["stockpile"] as Dictionary).get("ore", 0.0)) > ore_before_ret,
		"v0.7: Aposentar unidade recicla minério de volta ao estoque")

	var tr_before_exp: float = float(ws.nation.get("treasury", 0.0))
	var exp_res: Dictionary = WeaponDesignerScript.export_obsolete_units(ws, catalog, bp_id, 1)
	t.assert_true(bool(exp_res.get("ok", false)), "v0.7: Exportar unidade defasada para outra nação funciona")
	t.assert_eq(int((ws.blueprints[0] as Dictionary).get("units_in_service", 0)), 1, "v0.7: Exportar reduz 1 unidade em serviço")
	t.assert_true(float(ws.nation.get("treasury", 0.0)) > tr_before_exp, "v0.7: Exportar gera receita imediata em Caixa ($M)")

	# Archive & Restore blueprint
	var ar_res: Dictionary = WeaponDesignerScript.archive_blueprint(ws, bp_id, true)
	t.assert_true(bool(ar_res.get("ok", false)) and bool((ws.blueprints[0] as Dictionary).get("archived", false)),
		"v0.7: Arquivar protótipo antigo marca archived = true")
	var blocked_prod: Dictionary = WeaponDesignerScript.start_production(ws, bp_id)
	t.assert_false(bool(blocked_prod.get("ok", true)), "v0.7: Protótipo arquivado bloqueia nova produção até ser restaurado")
	WeaponDesignerScript.archive_blueprint(ws, bp_id, false)

	# 8. Phase 4: Production Automation (max 4 projects + budget check) & Auto-Recruit Divisions
	var ap_res: Dictionary = ProductionPlannerScript.set_auto_production_rule(ws, bp_id, true, "quarterly", 1)
	t.assert_true(bool(ap_res.get("ok", false)), "v0.7: Regra de auto-produção ativada com sucesso")
	ws.nation["treasury"] = 250.0
	(ws.nation["stockpile"] as Dictionary)["ore"] = 80.0
	(ws.nation["stockpile"] as Dictionary)["food"] = 80.0
	var auto_ev: Array[String] = ProductionPlannerScript.process_auto_production(ws, catalog, "quarterly")
	t.assert_true(ws.production_queue.size() >= 1 and not auto_ev.is_empty(),
		"v0.7: Auto-produção enfileira automaticamente quando há superávit fiscal")

	# Enforce max 4 auto projects
	for k: int in range(4):
		var extra_bp: Dictionary = WeaponDesignerScript.create_blueprint(
			ws, catalog, "Extra %d" % k, "ch_light_riveted", "eng_gas_inline", "arm_thin_plate", "wpn_37mm_rapid"
		)
		var eid: String = str((extra_bp["blueprint"] as Dictionary)["id"])
		var r_k: Dictionary = ProductionPlannerScript.set_auto_production_rule(ws, eid, true, "quarterly", 1)
		if k < 3:
			t.assert_true(bool(r_k.get("ok", false)), "v0.7: Permite marcar projeto automático #%d (até 4)" % (k + 2))
		else:
			t.assert_false(bool(r_k.get("ok", true)), "v0.7: Bloqueia 5º projeto em auto-produção (limite máximo = 4)")

	# Auto-recruit divisions with fiscal safety
	var divs_before: int = int(ws.nation.get("divisions", 0))
	ProductionPlannerScript.set_auto_recruit_config(ws, true, divs_before + 3, 40.0)
	var rec_evs: Array[String] = ProductionPlannerScript.process_auto_recruit(ws, catalog)
	t.assert_eq(int(ws.nation.get("divisions", 0)), divs_before + 1,
		"v0.7: Auto-recrutamento forma +1 divisão quando o saldo projetado é positivo")
	t.assert_true(not rec_evs.is_empty(), "v0.7: Auto-recrutamento registra evento no relatório")
	# When broke, auto-recruit must NOT recruit
	ws.nation["treasury"] = 18.0
	var divs_broke: int = int(ws.nation.get("divisions", 0))
	ProductionPlannerScript.process_auto_recruit(ws, catalog)
	t.assert_eq(int(ws.nation.get("divisions", 0)), divs_broke,
		"v0.7: Auto-recrutamento respeita trava fiscal e não recruta sem reserva mínima")

	# Global production summary & Persistence round-trip
	var gsum: Dictionary = ProductionPlannerScript.compute_global_summary(ws)
	t.assert_eq(int(gsum.get("auto_rules_enabled", 0)), 4, "v0.7: Painel Global contabiliza 4 regras automáticas ativas")
	var roundtrip: RefCounted = GameStateScript.from_dict(ws.to_dict())
	t.assert_deep_eq(roundtrip.to_dict(), ws.to_dict(), "v0.7: Persistência to_dict/from_dict preserva 100% dos novos campos v0.7")

	# 9. Phase 4 UI: WorkshopTab 4-per-page pagination in Era 3 (12 parts = 3 pages)
	var w_ui: Control = WorkshopTabScript.new()
	tree.root.add_child(w_ui)
	w_ui.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	w_ui.size = Vector2(1080.0, 1600.0)
	ws.era = 3
	w_ui.refresh(ws, catalog, null)
	await tree.process_frame
	var pg_lbl: Node = w_ui.find_child("SlotPageLabel", true, false)
	t.assert_true(pg_lbl != null and (pg_lbl as Label).text.contains("Pág 1/3"),
		"v0.7: WorkshopTab pagina 12 peças da Era 3 de 4 em 4 ('Pág 1/3')")
	var gpanel: Node = w_ui.find_child("GlobalProductionPanel", true, false)
	t.assert_true(gpanel != null, "v0.7: WorkshopTab renderiza Painel Global de Produção consolidado")
	w_ui.set_active_slot_page(1)
	await tree.process_frame
	var pg_lbl2: Node = w_ui.find_child("SlotPageLabel", true, false)
	t.assert_true(pg_lbl2 != null and (pg_lbl2 as Label).text.contains("Pág 2/3"),
		"v0.7: Paginação da Oficina avança corretamente para 'Pág 2/3'")
	w_ui.queue_free()
	await tree.process_frame

	# 10. Phase 5 UI: ForceInspectorDrawer across all 4 categories + >= 22px fonts
	var f_drawer: ColorRect = ForceInspectorDrawerScript.new()
	tree.root.add_child(f_drawer)
	f_drawer.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	f_drawer.size = Vector2(1080.0, 1920.0)
	for f_cat: String in ["tank", "aircraft", "ship", "troops"]:
		f_drawer.open_for_category(f_cat, ws, catalog, null)
		await tree.process_frame
		var ft: Node = f_drawer.find_child("ForceInspectorTitle", true, false)
		t.assert_true(f_drawer.visible and ft != null, "v0.7: ForceInspectorDrawer abre corretamente para '%s'" % f_cat)
		var f_ok: bool = true
		var f_q: Array[Node] = [f_drawer]
		while not f_q.is_empty():
			var nd: Node = f_q.pop_front()
			if (nd is Label or nd is Button) and (nd as Control).is_visible_in_tree():
				var fs2: int = (nd as Control).get_theme_font_size("font_size")
				if fs2 > 0 and fs2 < 22:
					f_ok = false
			for ch2: Node in nd.get_children():
				f_q.append(ch2)
		t.assert_true(f_ok, "v0.7: ForceInspectorDrawer ('%s') mantém todas as fontes >= 22px" % f_cat)
	f_drawer.close_drawer()
	t.assert_false(f_drawer.visible, "v0.7: ForceInspectorDrawer fecha corretamente")
	f_drawer.queue_free()
	await tree.process_frame

	# 11. Hybrid 3D Workshop Hangar (Tactical Maquette: Merged SurfaceTool, ACES, Studio Sky IBL, Contact Shadow)
	var hangar: Node3D = VehicleHangar3DScript.new()
	tree.root.add_child(hangar)
	await tree.process_frame
	var hangar_configs: Array = [
		{"v": "tank", "era": 2, "p": {"chassis": "ch_mbt_wheeled_recon", "engine": "eng_e2_biturbo_v12", "armor": "arm_e2_ceramic_composite", "armament": "wpn_e2_105mm_l7"}},
		{"v": "tank", "era": 3, "p": {"chassis": "ch_autonomous_ugv", "engine": "eng_hybrid_stealth", "armor": "arm_active_cyber", "armament": "wpn_e3_tactical_railgun"}},
		{"v": "aircraft", "era": 3, "p": {"airframe": "af_e3_flying_wing", "engine": "aeng_vector_turbofan", "avionics": "aav_e2_awacs_link", "payload": "apay_guided_hypersonic"}},
		{"v": "ship", "era": 2, "p": {"hull": "sh_e2_sub_hunter", "propulsion": "sprop_nuclear_reactor", "armor": "sarm_ciws_shield", "weapons": "swpn_e2_heavy_slbm"}},
		{"v": "ship", "era": 2, "p": {"hull": "sh_e2_carrier_deck", "propulsion": "sprop_e2_dual_nuclear", "armor": "sarm_e2_sam_umbrella", "weapons": "swpn_cruise_vls"}},
		{"v": "ship", "era": 3, "p": {"hull": "sh_stealth_trimaran", "propulsion": "sprop_hybrid_electric", "armor": "sarm_cyber_aegis", "weapons": "swpn_e3_dual_railgun"}}
	]
	for hc_v: Variant in hangar_configs:
		var hc: Dictionary = hc_v as Dictionary
		hangar.call("update_vehicle", str(hc["v"]), hc["p"] as Dictionary, catalog, int(hc["era"]), true, false, "bra")
		var rstats: Dictionary = hangar.call("get_render_stats") as Dictionary
		var dc: int = int(rstats.get("mesh_draw_calls", 99))
		t.assert_true(dc >= 2 and dc <= 12,
			"v0.7 Hangar 3D (%s E%d): malhas mescladas mantêm draw calls enxutos (2..12, obtido %d)" % [str(hc["v"]), int(hc["era"]), dc])
		t.assert_true(bool(rstats.get("tonemap_aces", false)), "v0.7 Hangar 3D: ACES Filmic Tonemap ativo")
		t.assert_true(bool(rstats.get("has_studio_sky_ibl", false)), "v0.7 Hangar 3D: Sky IBL de estúdio ativo para reflexo PBR")
		t.assert_true(bool(rstats.get("has_contact_shadow", false)), "v0.7 Hangar 3D: sombra de contato analítica ativa")
		t.assert_true(bool(rstats.get("has_micro_texture", false)), "v0.7 Hangar 3D: micro-textura de chapa metálica carregada")
		t.assert_true(bool(rstats.get("solid_outward_winding", false)), "v0.7 Hangar 3D: geometria 100% sólida com winding horário verificado")
	hangar.queue_free()
	await tree.process_frame

	# 12. Diplomatic Mission Completion Result Pop-up (CrisisModal.show_diplomatic_outcome)
	var dip_st: RefCounted = GameStateScript.create_new("bra", catalog, 202607)
	var start_m: Dictionary = DiplomacySystemScript.start_diplomatic_mission(dip_st, catalog, "usa")
	t.assert_true(bool(start_m.get("ok", false)), "v0.7: Missão Diplomática iniciada contra EUA")
	var adv_m: Dictionary = DiplomacySystemScript.advance_diplomatic_mission(dip_st, catalog, 60.0)
	t.assert_true(bool(adv_m.get("completed", false)), "v0.7: Missão Diplomática concluída com sucesso")
	var dip_outcome: Dictionary = adv_m.get("outcome", {}) as Dictionary
	t.assert_true(not str(dip_outcome.get("outcome_id", "")).is_empty(), "v0.7: Resultado diplomático possui outcome_id único")
	t.assert_true(float(dip_outcome.get("relation_delta", 0.0)) > 0.0, "v0.7: Resultado diplomático expõe delta estruturado de relação")

	var cmodal: ColorRect = CrisisModalScript.new()
	tree.root.add_child(cmodal)
	cmodal.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	cmodal.size = Vector2(1080.0, 1920.0)
	cmodal.call("show_diplomatic_outcome", dip_outcome, 1)
	await tree.process_frame
	t.assert_true(cmodal.visible, "v0.7: Pop-up de resultado da Missão Diplomática abre automaticamente")
	t.assert_true(cmodal.find_child("DiplomaticOutcomeSummaryCard", true, false) != null,
		"v0.7: Pop-up exibe cartão estruturado com resultados da missão")
	t.assert_true(cmodal.find_child("AcknowledgeDiplomaticOutcomeBtn", true, false) != null,
		"v0.7: Pop-up exibe botão de confirmação da missão diplomática")
	var dip_fonts_ok: bool = true
	var d_q: Array[Node] = [cmodal]
	while not d_q.is_empty():
		var dn: Node = d_q.pop_front()
		if (dn is Label or dn is Button) and (dn as Control).is_visible_in_tree():
			var dfs: int = (dn as Control).get_theme_font_size("font_size")
			if dfs > 0 and dfs < 22:
				dip_fonts_ok = false
		for dch: Node in dn.get_children():
			d_q.append(dch)
	t.assert_true(dip_fonts_ok, "v0.7: Pop-up de Missão Diplomática mantém todas as fontes >= 22px")
	cmodal.queue_free()
	await tree.process_frame

	# 13. Map Conflict Percentage Tags, Screen-Space Layering Above Miniatures, Anti-Collision & Borderless Inter-Bold Typography
	var map_st: RefCounted = GameStateScript.create_new("bra", catalog, 202608)
	map_st.fronts.append({
		"id": "front_bra_deu",
		"opponent_country_id": "deu",
		"status": "active",
		"progress": 18.0,
		"player_divisions_assigned": 4,
		"enemy_divisions": 3,
		"offensive_launched": true
	})
	map_st.ai_wars.append({
		"id": "ai_war_usa_jpn",
		"attacker_id": "usa",
		"defender_id": "jpn",
		"status": "active",
		"progress": -24.0
	})
	var wmap: Node2D = WorldMap25DScript.new()
	tree.root.add_child(wmap)
	await tree.process_frame
	wmap.call("on_viewport_resized", Vector2(1080.0, 1920.0))
	wmap.call("set_ui_pan_margins", 190.0, 460.0)
	wmap.call("populate_countries", catalog, map_st)
	wmap.call("focus_country", catalog, "bra", true)
	wmap.call("refresh_state", catalog, map_st)
	await tree.process_frame

	var overlay_idx: int = int(wmap.call("get_overlay_layer_index"))
	var mini_idx: int = int(wmap.call("get_miniatures_layer_index"))
	t.assert_true(overlay_idx > mini_idx,
		"v0.7 Mapa: camada de tags (%d) renderiza estritamente acima das miniaturas 3D (%d)" % [overlay_idx, mini_idx])

	var badges: Array = wmap.call("get_conflict_badges") as Array
	t.assert_true(badges.size() >= 1, "v0.7 Mapa: badges de conflito ativo são instanciadas")
	var found_18_pct: bool = false
	var badge_rects: Array[Rect2] = []
	for b_v: Variant in badges:
		var bc: Control = b_v as Control
		if bc != null and bc.visible:
			var b_lbl: Label = bc.find_child("ConflictTextLabel", true, false) as Label
			if b_lbl != null and b_lbl.text.contains("18%"):
				found_18_pct = true
			t.assert_true(bc.position.x >= 16.0 and bc.position.x + bc.size.x <= 1080.0 - 110.0,
				"v0.7 Mapa: tag de conflito respeita margem segura horizontal longe da barra lateral")
			t.assert_true(bc.position.y >= 190.0 and bc.position.y + bc.size.y <= 1920.0 - 460.0,
				"v0.7 Mapa: tag de conflito permanece dentro da faixa visível entre TopHud e MapTab")
			badge_rects.append(Rect2(bc.position, bc.size))
	t.assert_true(found_18_pct, "v0.7 Mapa: tag do front ativo exibe a porcentagem conquistada ('+18%')")

	# Verify ALL map labels have outline_size == 0 (no dark border) and font_size >= 22px, and country pills don't overlap conflict tags
	var zero_outline_ok: bool = true
	var map_min_font_ok: bool = true
	var no_overlap_ok: bool = true
	var overlay_layer: Node = wmap.find_child("MapOverlayTagsLayer", true, false)
	t.assert_true(overlay_layer != null, "v0.7 Mapa: CanvasLayer dedicado MapOverlayTagsLayer presente")
	if overlay_layer != null:
		var mq: Array[Node] = [overlay_layer]
		while not mq.is_empty():
			var mn: Node = mq.pop_front()
			if mn is Label:
				var ml: Label = mn as Label
				if ml.get_theme_constant("outline_size") != 0:
					zero_outline_ok = false
				var mfs: int = ml.get_theme_font_size("font_size")
				if mfs > 0 and mfs < 22:
					map_min_font_ok = false
			elif mn is PanelContainer and mn.name.begins_with("CountryPill_") and (mn as Control).visible:
				var cr: Rect2 = Rect2((mn as Control).position, (mn as Control).size)
				for br: Rect2 in badge_rects:
					if cr.intersects(br):
						no_overlap_ok = false
			for mch: Node in mn.get_children():
				mq.append(mch)
	t.assert_true(zero_outline_ok, "v0.7 Mapa: todas as tags de países e conflito usam tipografia limpa sem borda escura (outline_size == 0)")
	t.assert_true(map_min_font_ok, "v0.7 Mapa: todas as tags de países e conflito mantêm fonte >= 22px")
	t.assert_true(no_overlap_ok, "v0.7 Mapa: solucionador anticolisão impede sobreposição entre tags de conflito e nomes de países")
	wmap.queue_free()
	await tree.process_frame

	# 14. Regression Guard: TopHud WarningStripButton + IconRegistry.apply_button_icon NEVER explode with autowrap_mode
	var warn_st: RefCounted = GameStateScript.create_new("bra", catalog, 1938)
	warn_st.active_warnings.append({
		"id": "warn_supply_shortage",
		"title": "Escassez Crítica de Combustível",
		"message": "Reservas de petróleo em queda acelerada.",
		"turns_remaining": 1
	})
	var hud_host: Control = Control.new()
	hud_host.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	hud_host.size = Vector2(1080.0, 1920.0)
	tree.root.add_child(hud_host)
	var thud: PanelContainer = TopHudScript.new()
	hud_host.add_child(thud)
	await tree.process_frame
	thud.call("refresh", warn_st, catalog)
	await tree.process_frame
	var top_min_h: float = maxf(thud.get_combined_minimum_size().y, thud.custom_minimum_size.y)
	thud.position = Vector2.ZERO
	thud.size = Vector2(1080.0, top_min_h)
	await tree.process_frame
	var wbtn: Button = thud.find_child("WarningStripButton", true, false) as Button
	t.assert_true(wbtn != null and wbtn.visible, "v0.7 TopHud: faixa de alerta fica visível quando há alerta ativo")
	if wbtn != null:
		t.assert_false(wbtn.expand_icon, "v0.7 IconRegistry: botões com ícone não usam expand_icon ilimitado (previne explosão de layout)")
		t.assert_true(wbtn.get_theme_constant("icon_max_width") >= 18 and wbtn.get_theme_constant("icon_max_width") <= 48,
			"v0.7 IconRegistry: icon_max_width sempre limitado (obtido %d)" % wbtn.get_theme_constant("icon_max_width"))
		t.assert_true(wbtn.size.y <= 140.0,
			"v0.7 TopHud: WarningStripButton permanece compacto (<= 140px, obtido %.0fpx)" % wbtn.size.y)
	t.assert_true(top_min_h <= 360.0 and thud.size.y <= 360.0,
		"v0.7 TopHud: altura total com alerta ativo nunca esmaga o conteúdo inferior (<= 360px, obtido %.0fpx)" % top_min_h)
	hud_host.queue_free()
	await tree.process_frame

	# 15. Mobile Touch Scrollability Guard (WorkshopTab) & Map Drag 1:1 Sync + Solid Ribbon Arcs
	var ws_scroll_ui: Control = WorkshopTabScript.new()
	tree.root.add_child(ws_scroll_ui)
	ws_scroll_ui.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	ws_scroll_ui.size = Vector2(1080.0, 1480.0)
	ws_scroll_ui.refresh(ws, catalog, null)
	await tree.process_frame
	var ws_sc: ScrollContainer = ws_scroll_ui.find_child("WorkshopScrollContainer", true, false) as ScrollContainer
	t.assert_true(ws_sc != null, "v0.7 Oficina: ScrollContainer nomeado presente")
	if ws_sc != null:
		t.assert_false(ws_sc.follow_focus, "v0.7 Oficina: follow_focus=false evita salto inesperado de rolagem no celular")
		t.assert_true(ws_sc.scroll_deadzone >= 6, "v0.7 Oficina: scroll_deadzone configurado para toque mobile (%d)" % ws_sc.scroll_deadzone)
		var blocking_panels: int = 0
		var sq: Array[Node] = [ws_sc]
		while not sq.is_empty():
			var sn: Node = sq.pop_front()
			if sn != ws_sc and (sn is PanelContainer or sn is SubViewportContainer):
				if (sn as Control).mouse_filter == Control.MOUSE_FILTER_STOP:
					blocking_panels += 1
			for sch: Node in sn.get_children():
				sq.append(sch)
		t.assert_eq(blocking_panels, 0,
			"v0.7 Oficina: nenhum PanelContainer ou HangarViewportContainer bloqueia arrasto vertical (MOUSE_FILTER_STOP=%d)" % blocking_panels)
	ws_scroll_ui.queue_free()
	await tree.process_frame

	# Map 1:1 Drag Sync (no 1-frame lag between 2D camera & 3D miniatures) + Solid Triangle Ribbon Arcs
	var sync_map: Node2D = WorldMap25DScript.new()
	tree.root.add_child(sync_map)
	await tree.process_frame
	sync_map.call("on_viewport_resized", Vector2(1080.0, 1920.0))
	sync_map.call("set_ui_pan_margins", 190.0, 460.0)
	sync_map.call("populate_countries", catalog, map_st)
	sync_map.call("focus_country", catalog, "bra", true)
	sync_map.call("refresh_state", catalog, map_st)
	await tree.process_frame

	var drag_touch: InputEventScreenTouch = InputEventScreenTouch.new()
	drag_touch.index = 0
	drag_touch.pressed = true
	drag_touch.position = Vector2(540.0, 960.0)
	sync_map.call("handle_viewport_input", drag_touch, drag_touch.position)

	var drag_ev: InputEventScreenDrag = InputEventScreenDrag.new()
	drag_ev.index = 0
	drag_ev.position = Vector2(440.0, 880.0)
	drag_ev.relative = Vector2(-100.0, -80.0)
	sync_map.call("handle_viewport_input", drag_ev, drag_ev.position)

	var cam2d: Camera2D = sync_map.get("_camera_2d") as Camera2D
	var mini3d: Node3D = sync_map.get("_miniatures_3d") as Node3D
	if cam2d != null and mini3d != null:
		var cam3d: Camera3D = mini3d.get("camera_3d") as Camera3D
		t.assert_true(cam2d.position.distance_to(cam2d.get("target_pos") as Vector2) < 0.01,
			"v0.7 Mapa: arrasto de dedo mantém position == target_pos 1:1 sem briga de lerp")
		if cam3d != null:
			var expected_x: float = (cam2d.position.x - 1024.0) * 0.01
			var expected_z: float = (cam2d.position.y - 512.0) * 0.01
			t.assert_true(absf(cam3d.position.x - expected_x) < 0.01 and absf(cam3d.position.z - expected_z) < 0.01,
				"v0.7 Mapa: Camera3D sincroniza no MESMO frame com Camera2D (zero lag de 1 frame)")
		var arcs_root: Node3D = mini3d.get("arcs_root") as Node3D
		if arcs_root != null and arcs_root.get_child_count() > 0:
			var first_arc: MeshInstance3D = arcs_root.get_child(0) as MeshInstance3D
			t.assert_true(first_arc != null and first_arc.mesh is ArrayMesh,
				"v0.7 Mapa: linhas/arcos de rota usam fita sólida (ArrayMesh PRIMITIVE_TRIANGLES) sem flicker de linha 1px")
	sync_map.queue_free()
	await tree.process_frame
