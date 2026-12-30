class_name TestOobAndCombatV172
extends RefCounted

const MilitaryOobSystemScript = preload("res://core/military_oob_system.gd")
const CatalogLoaderScript = preload("res://core/catalog_loader.gd")
const GameStateScript = preload("res://core/game_state.gd")
const SaveManagerScript = preload("res://core/save_manager.gd")
const FreeModeStateScript = preload("res://core/free_mode/free_mode_state.gd")
const FreeModeTurnEngineScript = preload("res://core/free_mode/free_mode_turn_engine.gd")
const TerritoryControlSystemScript = preload("res://core/free_mode/territory_control_system.gd")
const WeaponDesignerScript = preload("res://core/weapon_designer.gd")


static func run(t: RefCounted) -> void:
	# 1. Catálogo Demográfico Canônico (40 Modo Livre + 9 Modo História, Brasil consistente 213M vs 41.2M!)
	t.assert_near(MilitaryOobSystemScript.get_canonical_demographic_base_m("bra", "free_mode"), 213.0, 0.01, "F1: Brasil Modo Livre 2026 = 213.0M")
	t.assert_near(MilitaryOobSystemScript.get_canonical_demographic_base_m("bra", "story_mode"), 41.2, 0.01, "F1: Brasil Modo História 1939 = 41.2M")
	t.assert_near(MilitaryOobSystemScript.get_canonical_demographic_base_m("isr", "free_mode"), 13.5, 0.01, "F1: Israel Modo Livre usa piso explícito 13.5M")
	t.assert_near(MilitaryOobSystemScript.get_canonical_demographic_base_m("che", "story_mode"), 6.5, 0.01, "F1: Suíça Era 1 usa piso explícito 6.5M")

	# 2. Equação de Conservação Estável (6 compartimentos em B_mil) durante ciclo Paz -> Parcial -> Guerra Total -> Paz!
	var n_test: Dictionary = {
		"id": "tst", "treasury": 500.0, "industry": 60.0, "health": 65.0, "sanitation": 65.0,
		"research": 60.0, "divisions": 5, "is_coastal": true,
		"stockpile": {"ore": 200.0, "oil": 200.0, "food": 200.0}
	}
	MilitaryOobSystemScript.ensure_nation_oob(n_test, "che", "free_mode", false, {}, [], false, 3)
	var b_mil_init: int = int((n_test["force_structure"]["personnel"] as Dictionary)["accounting_cohort_pool"])
	t.assert_true(bool(MilitaryOobSystemScript.validate_invariants(n_test)["ok"]), "F1: invariantes iniciais válidas")

	# Transição Paz -> Parcial -> Guerra Total -> Combate -> Paz
	var r_par: Dictionary = MilitaryOobSystemScript.set_mobilization_posture(n_test, "partial", true, 75.0)
	t.assert_true(bool(r_par["ok"]), "F1: transição para Mobilização Parcial permitida em guerra")
	var r_tot: Dictionary = MilitaryOobSystemScript.set_mobilization_posture(n_test, "total_war", true, 85.0)
	t.assert_true(bool(r_tot["ok"]), "F1: transição para Guerra Total permitida em guerra")
	var rec_r: Dictionary = MilitaryOobSystemScript.enqueue_recruit(n_test, "infantry", false)
	t.assert_true(bool(rec_r["ok"]), "F1: recrutamento de Infantaria em Guerra Total")
	MilitaryOobSystemScript.process_personnel_turn(n_test, "che", 65.0, 65.0, true, false)
	var cas_r: Dictionary = MilitaryOobSystemScript.apply_combat_casualties(n_test, "infantry", "", 15000)
	t.assert_eq(int(cas_r["dead"]) + int(cas_r["wounded"]), 15000, "F1: baixas separadas exatamente em 40% mortos + 60% feridos")
	t.assert_eq(int(cas_r["dead"]), 6000, "F1: 40% baixas permanentes = 6.000")
	t.assert_eq(int(cas_r["wounded"]), 9000, "F1: 60% feridos indisponíveis = 9.000")
	var r_pz: Dictionary = MilitaryOobSystemScript.set_mobilization_posture(n_test, "peace", false, 20.0)
	t.assert_true(bool(r_pz["ok"]), "F1: retorno de Guerra Total para Paz")
	t.assert_eq(int((n_test["force_structure"]["personnel"] as Dictionary)["accounting_cohort_pool"]), b_mil_init, "F1: B_mil permanece 100% invariante no ciclo Paz->Parcial->Guerra->Paz")
	t.assert_true(bool(MilitaryOobSystemScript.validate_invariants(n_test)["ok"]), "F1: zero perda de registros humanos após retorno à Paz")

	# 3. Conversões com efetivo REAL existente s_actual (insuficiência e excedente sem perda) + bloqueio naval landlocked
	var blk_nav: Dictionary = MilitaryOobSystemScript.enqueue_conversion(n_test, "infantry", "naval", false)
	t.assert_false(bool(blk_nav["ok"]), "F1: conversão para Esquadra Naval bloqueada em país sem litoral")
	# Desfalcar uma infantaria em reserva para 9.000 e converter para Blindada (14.000)
	var n_conv: Dictionary = {"id": "bra", "treasury": 300.0, "industry": 62.0, "divisions": 4, "is_coastal": true, "stockpile": {"ore": 100.0, "oil": 100.0, "food": 100.0}}
	MilitaryOobSystemScript.ensure_nation_oob(n_conv, "bra", "free_mode", true, {}, [], false, 3)
	var inf_arr: Array = (n_conv["force_structure"]["formations"] as Dictionary)["infantry"] as Array
	(inf_arr[0] as Dictionary)["operational_troops"] = 9000
	MilitaryOobSystemScript._recompute_derived_fields(n_conv, true)
	var conv1: Dictionary = MilitaryOobSystemScript.enqueue_conversion(n_conv, "infantry", "armored", true)
	t.assert_true(bool(conv1["ok"]), "F1: conversão Infantaria desfalcada (9.000) -> Blindada (14.000)")
	t.assert_eq(int(conv1["s_actual"]), 9000, "F1: conversão usou efetivo real s_actual=9.000")
	t.assert_eq(int(conv1["drawn_from_res"]), 5000, "F1: puxou exatamente 5.000 da reserva para completar 14.000")
	t.assert_true(bool(MilitaryOobSystemScript.validate_invariants(n_conv)["ok"]), "F1: conservação intacta após conversão com insuficiência")

	# Converter Infantaria (12.000) -> Ala Aérea (3.500): excedente 8.500 (85%=7225 civ, 15%=1275 inelig)
	var conv2: Dictionary = MilitaryOobSystemScript.enqueue_conversion(n_conv, "infantry", "air", true)
	t.assert_true(bool(conv2["ok"]), "F1: conversão Infantaria (12.000) -> Ala Aérea (3.500)")
	t.assert_eq(int(conv2["surplus_to_civ"]), 7225, "F1: 85% do excedente (8.500) devolvido à reserva civil")
	t.assert_eq(int(conv2["surplus_to_inelig"]), 1275, "F1: 15% do excedente movido para desmobilizados inelegíveis")
	t.assert_true(bool(MilitaryOobSystemScript.validate_invariants(n_conv)["ok"]), "F1: conservação intacta após conversão com excedente")

	# Desmobilização 85%/15% com conservação exata
	var dem_r: Dictionary = MilitaryOobSystemScript.demobilize_formation(n_conv, "infantry", true)
	t.assert_true(bool(dem_r["ok"]), "F1: desmobilização em reserva permitida")
	t.assert_true(bool(MilitaryOobSystemScript.validate_invariants(n_conv)["ok"]), "F1: conservação fechada após desmobilização 85%/15%")

	# 4. Todos os 8 Exemplos Numéricos da Tabela 5.4 (Fórmula Definitiva de Combate!)
	var bp_std: Dictionary = {"bp_std": {"id": "bp_std", "era_designed": 3, "stats": {"combat_score": 50.0}}}
	var bp_mod: Dictionary = {"bp_mod": {"id": "bp_mod", "era_designed": 3, "stats": {"combat_score": 75.0}}}
	var bp_obs: Dictionary = {"bp_obs": {"id": "bp_obs", "era_designed": 1, "stats": {"combat_score": 48.0}}} # Era 1 na Era 3 -> dep=0.45 -> Q=21.6
	var bp_air: Dictionary = {"bp_air": {"id": "bp_air", "era_designed": 3, "stats": {"combat_score": 80.0}}}

	# Caso 1: Sem equipamentos -> 9.10 (NUNCA zero!)
	var c1: Dictionary = MilitaryOobSystemScript.compute_formation_combat_power({"branch": "armored", "operational_troops": 14000, "readiness": 1.0, "allocated_batches": []}, bp_std, 3)
	t.assert_near(float(c1["power"]), 9.10, 0.02, "F1 Caso 1: Blindada sem equipamentos = 9.10 (não zera)")
	# Caso 2: Cobertura 50% padrão -> 17.55
	var c2: Dictionary = MilitaryOobSystemScript.compute_formation_combat_power({"branch": "armored", "operational_troops": 14000, "readiness": 1.0, "allocated_batches": [{"blueprint_id": "bp_std", "qty": 1}]}, bp_std, 3)
	t.assert_near(float(c2["power"]), 17.55, 0.02, "F1 Caso 2: Blindada cobertura 50% padrão = 17.55")
	# Caso 3: Cobertura 100% moderna (score=75) -> 31.85
	var c3: Dictionary = MilitaryOobSystemScript.compute_formation_combat_power({"branch": "armored", "operational_troops": 14000, "readiness": 1.0, "allocated_batches": [{"blueprint_id": "bp_mod", "qty": 2}]}, bp_mod, 3)
	t.assert_near(float(c3["power"]), 31.85, 0.02, "F1 Caso 3: Blindada 100% moderna = 31.85")
	# Caso 4: Baixa prontidão (0.45 aplicada 1x) -> 11.70
	var c4: Dictionary = MilitaryOobSystemScript.compute_formation_combat_power({"branch": "armored", "operational_troops": 14000, "readiness": 0.45, "allocated_batches": [{"blueprint_id": "bp_std", "qty": 2}]}, bp_std, 3)
	t.assert_near(float(c4["power"]), 11.70, 0.02, "F1 Caso 4: Baixa prontidão 0.45 (1x) = 11.70")
	# Caso 5A: Desfalcada 30% -> 7.80 (sem piso de 40%!)
	var c5a: Dictionary = MilitaryOobSystemScript.compute_formation_combat_power({"branch": "armored", "operational_troops": 4200, "readiness": 1.0, "allocated_batches": [{"blueprint_id": "bp_std", "qty": 2}]}, bp_std, 3)
	t.assert_near(float(c5a["power"]), 7.80, 0.02, "F1 Caso 5A: Desfalcada 30% = 7.80 (sem piso de 40%)")
	# Caso 5B: Quadro colapsado 15% (<25%) -> 2.34, combat_effective=false
	var c5b: Dictionary = MilitaryOobSystemScript.compute_formation_combat_power({"branch": "armored", "operational_troops": 2100, "readiness": 1.0, "allocated_batches": [{"blueprint_id": "bp_std", "qty": 2}]}, bp_std, 3)
	t.assert_near(float(c5b["power"]), 2.34, 0.02, "F1 Caso 5B: Colapsada 15% = 2.34")
	t.assert_false(bool(c5b["combat_effective"]), "F1 Caso 5B: unidade com 15% marcada COMBAT_INEFFECTIVE")
	# Caso 6: Obsoleto Era 1 na Era 3 -> 19.35
	var c6: Dictionary = MilitaryOobSystemScript.compute_formation_combat_power({"branch": "armored", "operational_troops": 14000, "readiness": 1.0, "allocated_batches": [{"blueprint_id": "bp_obs", "qty": 2}]}, bp_obs, 3)
	t.assert_near(float(c6["power"]), 19.35, 0.02, "F1 Caso 6: Obsoleto Era 1 na Era 3 = 19.35")
	# Caso 7: Combinação terrestre (50% obsoleto + 60% pessoal + 55% prontidão) -> 4.70
	var c7: Dictionary = MilitaryOobSystemScript.compute_formation_combat_power({"branch": "armored", "operational_troops": 8400, "readiness": 0.55, "allocated_batches": [{"blueprint_id": "bp_obs", "qty": 1}]}, bp_obs, 3)
	t.assert_near(float(c7["power"]), 4.70, 0.02, "F1 Caso 7: Combinação terrestre crítica = 4.70")
	# Caso 8: Combinação Ala Aérea (2/3 elite 80 + 80% pessoal + 75% prontidão) -> 11.84
	var c8: Dictionary = MilitaryOobSystemScript.compute_formation_combat_power({"branch": "air", "operational_troops": 2800, "readiness": 0.75, "allocated_batches": [{"blueprint_id": "bp_air", "qty": 2}]}, bp_air, 3)
	t.assert_near(float(c8["power"]), 11.84, 0.02, "F1 Caso 8: Combinação Ala Aérea = 11.84")

	# 5. Alocação Exclusiva por Formação Individual (Frente Prioritária recebe 2/2, Reserva recebe 0/2!)
	var n_al: Dictionary = {"id": "bra", "treasury": 200.0, "industry": 62.0, "divisions": 8, "is_coastal": true, "stockpile": {"ore": 50.0, "oil": 50.0, "food": 50.0}}
	MilitaryOobSystemScript.ensure_nation_oob(n_al, "bra", "free_mode", true, {}, [], false, 3)
	var arms_al: Array = (n_al["force_structure"]["formations"] as Dictionary)["armored"] as Array
	(arms_al[0] as Dictionary)["assignment_type"] = "reserve"
	(arms_al[0] as Dictionary)["assignment_target"] = ""
	(arms_al[1] as Dictionary)["assignment_type"] = "front"
	(arms_al[1] as Dictionary)["assignment_target"] = "war_1"
	var bps_al: Array = [{"id": "bp_t1", "vehicle_type": "tank", "era_designed": 3, "units_in_service": 2, "archived": false, "stats": {"combat_score": 70.0}}]
	MilitaryOobSystemScript.rebalance_equipment_allocations(n_al, bps_al, 3, {}, [{"id": "war_1", "target_territory_id": "arg", "progress": 15.0}], {}, "bra")
	t.assert_eq(((arms_al[1] as Dictionary)["allocated_batches"] as Array).size(), 1, "F1: Blindada na Frente Ativa recebeu prioridade 1")
	t.assert_eq(int((((arms_al[1] as Dictionary)["allocated_batches"] as Array)[0] as Dictionary)["qty"]), 2, "F1: Frente Ativa recebeu 2/2 lotes (100%)")
	t.assert_eq(((arms_al[0] as Dictionary)["allocated_batches"] as Array).size(), 0, "F1: Blindada na Reserva recebeu 0/2 (zero dupla alocação)")
	t.assert_true(bool(MilitaryOobSystemScript.validate_invariants(n_al, bps_al)["ok"]), "F1: invariante de não-duplicação aprovada")

	# 6. Paridade IA pay-as-you-step (zero progresso sem pagamento, pausa e cancelamento 60%)
	var n_ai: Dictionary = {"id": "arg", "treasury": 100.0, "industry": 60.0, "research": 55.0, "divisions": 8, "is_coastal": true, "stockpile": {"ore": 30.0, "oil": 30.0, "food": 30.0}}
	MilitaryOobSystemScript.ensure_nation_oob(n_ai, "arg", "free_mode", true, {}, [], false, 3)
	# Zera estoque de tanques IA para forçar abertura de ordem
	(n_ai["force_structure"]["ai_equipment_pool"] as Dictionary)["tank"]["operational"] = 0
	MilitaryOobSystemScript.process_ai_equipment_turn(n_ai, false) # Abre ordem (steps_done=0)
	t.assert_true(((n_ai["force_structure"]["ai_production_orders"] as Array).size()) >= 1, "F1: IA abriu ordem discreta de equipamento")
	var tr_before_step: float = float(n_ai["treasury"])
	var step1: Dictionary = MilitaryOobSystemScript.process_ai_equipment_turn(n_ai, false)
	t.assert_true(float(step1["paid_treasury"]) > 0.0 and float(n_ai["treasury"]) < tr_before_step, "F1: IA pagou parcela real antes de avançar steps_done")
	# Sem caixa/minério -> pausa sem avançar steps_done
	n_ai["treasury"] = 0.0
	var steps_before_pause: int = int(((n_ai["force_structure"]["ai_production_orders"] as Array)[0] as Dictionary)["steps_done"])
	MilitaryOobSystemScript.process_ai_equipment_turn(n_ai, false)
	var steps_after_pause: int = int(((n_ai["force_structure"]["ai_production_orders"] as Array)[0] as Dictionary)["steps_done"])
	t.assert_eq(steps_after_pause, steps_before_pause, "F1: IA sem caixa pausa com ZERO avanço de progresso")

	# 7. Migração Conservadora v1 -> v2 (Modo Livre) e v6 -> v7 (Modo História) — ZERO ramos inventados!
	var fm_st: RefCounted = FreeModeStateScript.create_new("bra", 202699)
	var raw_v1: Dictionary = fm_st.to_dict()
	raw_v1["schema_version"] = 1
	for cid_v: Variant in (raw_v1["nations"] as Dictionary).keys():
		((raw_v1["nations"] as Dictionary)[str(cid_v)] as Dictionary).erase("force_structure")
	var fm_mig: RefCounted = FreeModeStateScript.from_dict(raw_v1)
	var bra_mig: Dictionary = fm_mig.nations["bra"] as Dictionary
	t.assert_eq(int((bra_mig["force_structure"] as Dictionary)["armored_divisions"]), 0, "F1 Migração v1->v2: zero blindados inventados")
	t.assert_eq(int((bra_mig["force_structure"] as Dictionary)["air_wings"]), 0, "F1 Migração v1->v2: zero alas aéreas inventadas")
	t.assert_eq(int((bra_mig["force_structure"] as Dictionary)["naval_squadrons"]), 0, "F1 Migração v1->v2: zero esquadras navais inventadas")
	t.assert_eq(int(bra_mig["divisions"]), int((bra_mig["force_structure"] as Dictionary)["infantry_divisions"]), "F1 Migração v1->v2: todas as divisões legadas preservadas como infantaria")

	# 8. Trava costeira unificada F0-B em WeaponDesigner para país sem litoral no Modo Livre (Etiópia)
	var cat: RefCounted = CatalogLoaderScript.new()
	cat.load_all()
	var fm_eth: RefCounted = FreeModeStateScript.create_new("eth", 202677)
	var ship_try: Dictionary = WeaponDesignerScript.create_vehicle_blueprint(
		fm_eth, cat, "ship", "Navio Impossível",
		{"hull": "sh_corvette_hull", "propulsion": "sprop_diesel_marine", "armor": "sarm_deck_steel", "weapons": "swpn_dual_120mm"}
	)
	t.assert_false(bool(ship_try["ok"]), "F0-B/F1: Etiópia (sem litoral) bloqueada de projetar navio no Modo Livre")

	# 9. Avanço de 4 turnos no Modo Livre verificando invariantes em todas as 40 nações!
	for _tk: int in range(4):
		FreeModeTurnEngineScript.advance_turn(fm_st, false)
	var all_ok: bool = true
	for cid_chk: Variant in fm_st.nations.keys():
		var nd_chk: Dictionary = fm_st.nations[str(cid_chk)] as Dictionary
		if not bool(MilitaryOobSystemScript.validate_invariants(nd_chk)["ok"]):
			all_ok = false
			break
	t.assert_true(all_ok, "F1: todas as 40 nações preservam invariantes OOB e conservação após 4 turnos")
