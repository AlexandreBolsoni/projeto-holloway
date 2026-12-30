class_name TestHelicopterProgram
extends RefCounted
## Oficina de helicópteros: abertura em 1946 no modo história, disponibilidade no Modo Livre,
## regras de sustentação, potência e alcance, produção, combate, ordem de batalha e saves antigos.

const CatalogLoaderScript = preload("res://core/catalog_loader.gd")
const GameStateScript = preload("res://core/game_state.gd")
const FreeModeStateScript = preload("res://core/free_mode/free_mode_state.gd")
const FreeModeNationalOpsScript = preload("res://core/free_mode/free_mode_national_ops.gd")
const HelicopterProgramScript = preload("res://core/helicopter_program.gd")
const WeaponDesignerScript = preload("res://core/weapon_designer.gd")
const ProductionPlannerScript = preload("res://core/production_planner.gd")
const MilitaryOobSystemScript = preload("res://core/military_oob_system.gd")
const VehicleNamerScript = preload("res://core/vehicle_namer.gd")
const WorkshopTabScript = preload("res://scenes/ui/workshop_tab.gd")

const STARTER: Dictionary = {"fuselage": "hf_e1_open_truss", "rotor": "hr_e1_two_blade_wood", "engine": "heng_e1_flat_six", "mission": "hm_e1_observer_radio"}


static func run(t: RefCounted, tree: SceneTree) -> void:
	var catalog: RefCounted = CatalogLoaderScript.new()
	catalog.load_all()

	# 1. A lista fixa de peças iniciais coincide com o catálogo
	var free_ids: Array[String] = []
	for p_v: Variant in catalog.helicopter_parts:
		var p: Dictionary = p_v as Dictionary
		if int(p["research_cost"]) == 0:
			free_ids.append(str(p["id"]))
	free_ids.sort()
	var starter_ids: Array[String] = HelicopterProgramScript.STARTER_PART_IDS.duplicate()
	starter_ids.sort()
	t.assert_eq(free_ids, starter_ids, "Peças iniciais de helicóptero coincidem com o catálogo")

	# 2. Modo história: fechada na 2ª Guerra, aberta na Paz I
	var gs: RefCounted = GameStateScript.create_new("bra", catalog, 4242, "medium", "historical")
	t.assert_false(HelicopterProgramScript.is_available(gs), "Oficina de helicópteros fechada em 1938")
	var early: Dictionary = WeaponDesignerScript.create_vehicle_blueprint(gs, catalog, "helicopter", "Cedo Demais", STARTER)
	t.assert_false(bool(early["ok"]), "Não registra helicóptero antes de 1946")
	t.assert_true(str(early["message"]).contains("1946"), "Aviso informa quando a oficina abre")
	gs.nation["research_points"] = 500.0
	t.assert_false(bool(WeaponDesignerScript.unlock_part(gs, catalog, "hf_e1_rescue_pod")["ok"]), "Não pesquisa peça de helicóptero antes de 1946")
	t.assert_eq(float(gs.nation["research_points"]), 500.0, "Pesquisa recusada não gasta P&D")
	gs.apply_phase_setup(2)
	t.assert_eq(gs.year, HelicopterProgramScript.FIRST_STORY_YEAR, "Paz I começa no ano anunciado")
	t.assert_true(HelicopterProgramScript.is_available(gs), "Oficina aberta na Paz I")
	t.assert_true(bool(WeaponDesignerScript.unlock_part(gs, catalog, "hf_e1_rescue_pod")["ok"]), "Pesquisa liberada a partir de 1946")
	t.assert_false(bool(WeaponDesignerScript.unlock_part(gs, catalog, "hf_e2_tandem_heavy")["ok"]), "Peça da Era 2 continua bloqueada na Era 1")
	var made: Dictionary = WeaponDesignerScript.create_vehicle_blueprint(gs, catalog, "helicopter", "", STARTER)
	t.assert_true(bool(made["ok"]), "Helicóptero pioneiro aprovado só com peças iniciais")
	var bp: Dictionary = made["blueprint"] as Dictionary
	t.assert_true(str(bp["name"]).begins_with("Helicóptero"), "Nome padrão do protótipo")

	# 3. Engenharia: cada gargalo é explicado com alternativa concreta
	var ok_ev: Dictionary = WeaponDesignerScript.evaluate_helicopter_design("hf_e2_utility_assault", "hr_e2_two_blade_wide", "heng_e2_single_turboshaft", "hm_e2_rocket_pods", 120.0, 120.0, catalog)
	t.assert_true(bool(ok_ev["can_build"]) and (ok_ev["warning_codes"] as Array).is_empty(), "Utilitário equilibrado é aprovado sem alertas")
	var heavy: Dictionary = WeaponDesignerScript.evaluate_helicopter_design("hf_e2_tandem_heavy", "hr_e1_two_blade_wood", "heng_e2_triple_heavy", "hm_e2_dipping_sonar", 120.0, 120.0, catalog)
	t.assert_true((heavy["blocking_codes"] as Array).has("WEIGHT_EXCEEDS_LIFT"), "Rotor pequeno não sustenta cargueiro pesado")
	t.assert_true(str((heavy["opinions"] as Array)[0]).contains("Sugestão") and str((heavy["opinions"] as Array)[0]).contains("'"), "Parecer sugere um rotor do catálogo")
	var weak: Dictionary = WeaponDesignerScript.evaluate_helicopter_design("hf_e2_tandem_heavy", "hr_e2_seven_blade_lift", "heng_e1_flat_six", "hm_e1_observer_radio", 120.0, 120.0, catalog)
	t.assert_eq(weak["blocking_codes"], ["INSUFFICIENT_ROTOR_POWER"], "Motor fraco é o único bloqueio")
	var short_r: Dictionary = WeaponDesignerScript.evaluate_helicopter_design("hf_e1_open_truss", "hr_e1_four_blade_heavy", "heng_e1_early_turboshaft", "hm_e2_dipping_sonar", 120.0, 120.0, catalog)
	t.assert_eq((short_r["stats"] as Dictionary)["effective_range_km"], 220, "Alcance soma fuselagem, motor e missão")
	t.assert_true(bool(short_r["can_build"]), "Alcance exatamente no mínimo é aceito")
	var too_short: Dictionary = catalog.parts_by_id["hf_e1_open_truss"] as Dictionary
	var kept_range: int = int(too_short["range_km"])
	too_short["range_km"] = kept_range - 1
	var denied: Dictionary = WeaponDesignerScript.evaluate_helicopter_design("hf_e1_open_truss", "hr_e1_four_blade_heavy", "heng_e1_early_turboshaft", "hm_e2_dipping_sonar", 120.0, 120.0, catalog)
	too_short["range_km"] = kept_range
	t.assert_eq(denied["blocking_codes"], ["INSUFFICIENT_RANGE"], "Um quilômetro abaixo do mínimo bloqueia por alcance")
	t.assert_true(str(WeaponDesignerScript.evaluate_helicopter_design("", "", "", "", 50.0, 50.0, catalog)["opinions"][0]).contains("Rotor"), "Peça ausente cita os slots corretos")

	# 4. Evolução: a melhor aeronave de cada era supera a anterior
	var best: Array[float] = [0.0, 0.0, 0.0]
	var kit_by_era: Dictionary = {}
	for era: int in range(1, 4):
		kit_by_era[era] = {}
		for slot: String in ["fuselage", "rotor", "engine", "mission"]:
			(kit_by_era[era] as Dictionary)[slot] = catalog.get_parts_by_slot(slot, "helicopter").filter(func(p: Dictionary) -> bool: return int(p["era_unlocked"]) == era)
		var kit: Dictionary = kit_by_era[era] as Dictionary
		t.assert_eq((kit["fuselage"] as Array).size(), 8, "Era %d oferece 8 fuselagens de helicóptero" % era)
		for i: int in range(4):
			var ev: Dictionary = WeaponDesignerScript.evaluate_helicopter_design(str(((kit["fuselage"] as Array)[i] as Dictionary)["id"]), str(((kit["rotor"] as Array)[i] as Dictionary)["id"]), str(((kit["engine"] as Array)[i] as Dictionary)["id"]), str(((kit["mission"] as Array)[i] as Dictionary)["id"]), 200.0, 200.0, catalog)
			t.assert_true(bool(ev["can_build"]), "Conjunto de referência %d da Era %d é viável" % [i, era])
			best[era - 1] = maxf(best[era - 1], float((ev["stats"] as Dictionary)["combat_score"]))
		# Nenhuma fuselagem é enfeite: todas voam com alguma combinação de peças da própria era, e nenhuma é pior que outra em tudo
		for f_v: Variant in (kit["fuselage"] as Array):
			var fus: Dictionary = f_v as Dictionary
			t.assert_true(_has_viable_design(str(fus["id"]), kit, catalog), "'%s' tem projeto viável com peças da Era %d" % [fus["id"], era])
			for g_v: Variant in (kit["fuselage"] as Array):
				t.assert_false(_is_dominated(fus, g_v as Dictionary), "'%s' tem alguma vantagem sobre '%s'" % [fus["id"], (g_v as Dictionary)["id"]])
	t.assert_true(best[0] < best[1] and best[1] < best[2], "Poder de combate cresce de era em era")

	# 5. Produção, contagem e ordem de batalha
	gs.nation["treasury"] = 900.0
	t.assert_true(bool(WeaponDesignerScript.start_production(gs, str(bp["id"]))["ok"]), "Helicóptero entra na linha de produção")
	t.assert_eq(int((ProductionPlannerScript.compute_global_summary(gs)["queued_by_type"] as Dictionary)["helicopter"]), 1, "Fila mostra o helicóptero")
	for i: int in range(5):
		WeaponDesignerScript.advance_production(gs)
	t.assert_eq(gs.get_total_units_in_service("helicopter"), 1, "Helicóptero entregue")
	t.assert_eq(gs.get_total_units_in_service("aircraft"), 0, "Helicóptero não é contado como avião")

	var nation: Dictionary = {"force_structure": {"equipment_maintenance": {}, "formations": {
		"armored": [_formation("t1", "armored", 14000)], "air": [_formation("a1", "air", 3500)], "naval": [_formation("n1", "naval", 2800)]}}}
	MilitaryOobSystemScript.rebalance_equipment_allocations(nation, [
		{"id": "jet", "vehicle_type": "aircraft", "units_in_service": 1, "era_designed": 3, "stats": {"combat_score": 80.0}},
		{"id": "heli", "vehicle_type": "helicopter", "units_in_service": 5, "era_designed": 3, "stats": {"combat_score": 60.0}}
	], 3)
	var forms: Dictionary = (nation["force_structure"] as Dictionary)["formations"] as Dictionary
	var got: Dictionary = {}
	for a_v: Variant in ((forms["air"] as Array)[0] as Dictionary)["allocated_batches"]:
		got[str((a_v as Dictionary)["blueprint_id"])] = int((a_v as Dictionary)["qty"])
	t.assert_eq(got, {"jet": 1, "heli": 2}, "Ala aérea completa os 3 lotes com aviões e helicópteros")
	t.assert_true((((forms["armored"] as Array)[0] as Dictionary)["allocated_batches"] as Array).is_empty(), "Helicóptero não equipa divisão blindada")
	t.assert_true((((forms["naval"] as Array)[0] as Dictionary)["allocated_batches"] as Array).is_empty(), "Helicóptero não equipa esquadra")

	# 6. Saves antigos ganham as peças iniciais sem duplicar
	var old_save: Dictionary = gs.to_dict()
	old_save["unlocked_part_ids"] = ["ch_light_riveted"]
	var loaded: RefCounted = GameStateScript.from_dict(old_save)
	for pid: String in HelicopterProgramScript.STARTER_PART_IDS:
		t.assert_eq(loaded.unlocked_part_ids.count(pid), 1, "Save antigo recebe '%s' uma vez" % pid)

	# 7. Modo Livre: disponível desde o início, inclusive em save antigo
	var free_catalog: RefCounted = CatalogLoaderScript.new()
	free_catalog.load_all()

	var fs: RefCounted = FreeModeStateScript.create_new("bra", 77)
	t.assert_true(HelicopterProgramScript.is_available(fs), "Modo Livre tem helicópteros desde o início")
	for pid: String in HelicopterProgramScript.STARTER_PART_IDS:
		t.assert_true(fs.unlocked_part_ids.has(pid), "Modo Livre começa com '%s'" % pid)
	t.assert_true(bool(FreeModeNationalOpsScript.evaluate_design(fs, free_catalog, "helicopter", STARTER)["valid"]), "Modo Livre avalia helicóptero")
	var free_old: Dictionary = fs.to_dict()
	free_old["unlocked_part_ids"] = ["ch_light_riveted"]
	(free_old["arsenal"] as Dictionary).erase("helicopter")
	var fs2: RefCounted = FreeModeStateScript.from_dict(free_old)
	t.assert_true(fs2.unlocked_part_ids.has("hf_e1_open_truss"), "Save antigo do Modo Livre recebe as peças")
	t.assert_eq(int(fs2.arsenal.get("helicopter", -1)), 0, "Arsenal antigo ganha a contagem de helicópteros")

	# 8. Nomes culturais próprios em todas as nações com catálogo de nomes
	for cid: String in VehicleNamerScript.NAMES_BY_COUNTRY.keys():
		t.assert_true(VehicleNamerScript.HELICOPTER_NAMES.has(cid), "Nomes de helicóptero para '%s'" % cid)
		for role: String in ["light", "medium", "heavy", "advanced"]:
			t.assert_false(((VehicleNamerScript.HELICOPTER_NAMES[cid] as Dictionary).get(role, []) as Array).is_empty(), "Nomes '%s' de '%s'" % [role, cid])

	# 9. Aba: prévia bloqueada na guerra, oficina completa depois
	var tab: Control = WorkshopTabScript.new() as Control
	tree.root.add_child(tab)
	await tree.process_frame
	var ui_state: RefCounted = GameStateScript.create_new("bra", catalog, 4242, "medium", "historical")
	tab.call("refresh", ui_state, catalog)
	tab.call("_select_vehicle", "helicopter")
	t.assert_true(tab.find_child("HelicopterProgramLockedCard", true, false) != null, "Aba mostra a prévia do programa em 1938")
	t.assert_true(tab.find_child("RegisterPrototypeButton", true, false) == null, "Sem botão de registro antes de 1946")
	ui_state.apply_phase_setup(2)
	tab.call("refresh", ui_state, catalog)
	t.assert_true(tab.find_child("HelicopterProgramLockedCard", true, false) == null, "Prévia some em 1946")
	tab.call("open_page", "fuselage")
	t.assert_true(tab.find_child("PartRow_hf_e1_open_truss", true, false) != null, "Peças de helicóptero listadas em 1946")
	tab.call("open_page", "")
	t.assert_false((tab.find_child("RegisterPrototypeButton", true, false) as Button).disabled, "Projeto inicial pode ser registrado")
	tree.root.remove_child(tab)
	tab.queue_free()


static func _formation(id: String, branch: String, troops: int) -> Dictionary:
	return {"id": id, "branch": branch, "assignment_type": "reserve", "assignment_target": "", "operational_troops": troops, "readiness": 1.0, "allocated_batches": []}


static func _has_viable_design(fuselage_id: String, kit: Dictionary, catalog: RefCounted) -> bool:
	for r_v: Variant in (kit["rotor"] as Array):
		for e_v: Variant in (kit["engine"] as Array):
			for m_v: Variant in (kit["mission"] as Array):
				if bool(WeaponDesignerScript.evaluate_helicopter_design(fuselage_id, str((r_v as Dictionary)["id"]), str((e_v as Dictionary)["id"]), str((m_v as Dictionary)["id"]), 200.0, 200.0, catalog)["can_build"]):
					return true
	return false


static func _is_dominated(a: Dictionary, b: Dictionary) -> bool:
	if a["id"] == b["id"]:
		return false
	for k: String in ["range_km", "hp", "defense", "stealth", "cyber_bonus"]:
		if float(a[k]) > float(b[k]):
			return false
	for k: String in ["research_cost", "weight", "industrial_cost", "complexity"]:
		if float(a[k]) < float(b[k]):
			return false
	return true
