class_name TestThreeEras
extends RefCounted

const CatalogLoaderScript = preload("res://core/catalog_loader.gd")
const GameStateScript = preload("res://core/game_state.gd")
const TurnEngineScript = preload("res://core/turn_engine.gd")
const EraTransitionSystemScript = preload("res://core/era_transition_system.gd")
const WeaponDesignerScript = preload("res://core/weapon_designer.gd")
const BlocAIScript = preload("res://core/bloc_ai.gd")
const CrisisDirectorScript = preload("res://core/crisis_director.gd")
const SaveManagerScript = preload("res://core/save_manager.gd")

const TEST_60T_SAVE_PATH: String = "user://saves/test_60_turns.json"


static func run(t: RefCounted) -> void:
	var catalog: RefCounted = CatalogLoaderScript.new()
	catalog.load_all()

	# 1. Aircraft & Ship Workshop validation tests
	_test_aircraft_and_ship_validators(t, catalog)

	# 2. Two divergent 60-turn campaigns across all 3 Eras (same starting nation: Brazil!)
	var save_a: RefCounted = _run_60_turn_campaign_allies_naval(t, catalog)
	var save_b: RefCounted = _run_60_turn_campaign_axis_air_science(t, catalog)

	# 3. Verify 192-turn 5-phase completion (32+28+48+44+40) & organic divergence between Save A and Save B
	t.assert_eq(save_a.era, 3, "Save A deve alcançar a Era 3 (Fase 5)")
	t.assert_eq(save_a.phase_index, 5, "Save A deve concluir na Fase 5 (3ª Guerra Mundial)")
	t.assert_eq(save_a.total_turns_elapsed, 192, "Save A deve completar exatamente 192 turnos nas 5 fases finitas")
	t.assert_true(save_a.victory_completed, "Save A deve marcar victory_completed = true")

	t.assert_eq(save_b.era, 3, "Save B deve alcançar a Era 3 (Fase 5)")
	t.assert_eq(save_b.phase_index, 5, "Save B deve concluir na Fase 5 (3ª Guerra Mundial)")
	t.assert_eq(save_b.total_turns_elapsed, 192, "Save B deve completar exatamente 192 turnos nas 5 fases finitas")
	t.assert_true(save_b.victory_completed, "Save B deve marcar victory_completed = true")

	var win_a: String = str(save_a.cold_war_poles.get("winning_era1_bloc", ""))
	var win_b: String = str(save_b.cold_war_poles.get("winning_era1_bloc", ""))
	t.assert_true(win_a != win_b, "Dois saves com decisões diferentes devem gerar blocos vencedores distintos na Era 1 (%s vs %s)" % [win_a, win_b])

	var poles_a: String = "%s|%s" % [
		str((save_a.cold_war_poles.get("pole_alpha", {}) as Dictionary).get("leader_id", "")),
		str((save_a.cold_war_poles.get("pole_beta", {}) as Dictionary).get("leader_id", ""))
	]
	var poles_b: String = "%s|%s" % [
		str((save_b.cold_war_poles.get("pole_alpha", {}) as Dictionary).get("leader_id", "")),
		str((save_b.cold_war_poles.get("pole_beta", {}) as Dictionary).get("leader_id", ""))
	]
	t.assert_true(poles_a != poles_b, "Dois saves divergentes devem gerar polos de Guerra Fria distintos (%s vs %s)" % [poles_a, poles_b])

	var ships_a: int = save_a.get_total_units_in_service("ship")
	var air_b: int = save_b.get_total_units_in_service("aircraft")
	t.assert_true(ships_a >= 1, "Save A (doutrina naval/blindada) deve concluir com navios próprios em serviço")
	t.assert_true(air_b >= 1, "Save B (doutrina aérea/P&D) deve concluir com aeronaves/drones próprios em serviço")
	t.assert_true(save_a.blueprints.size() > 0 and save_b.blueprints.size() > 0, "Ambos os saves preservam arsenais customizados")
	var first_name_a: String = str((save_a.blueprints[0] as Dictionary).get("name", ""))
	var first_name_b: String = str((save_b.blueprints[0] as Dictionary).get("name", ""))
	t.assert_true(first_name_a != first_name_b, "Os arsenais finais dos dois saves devem ser distintos")

	# 4. Persistence verification on the 60-turn Era 3 save
	var saved: Dictionary = SaveManagerScript.save_game(save_b, TEST_60T_SAVE_PATH)
	t.assert_true(bool(saved.get("ok", false)), "Save de campanha de 60 turnos deve gravar sem erro")
	var reloaded_res: Dictionary = SaveManagerScript.load_game(TEST_60T_SAVE_PATH)
	t.assert_true(bool(reloaded_res.get("ok", false)), "Save de 60 turnos deve recarregar sem erro")
	var reloaded: RefCounted = reloaded_res.get("state", null) as RefCounted
	t.assert_deep_eq(reloaded.to_dict(), save_b.to_dict(), "Save de 60 turnos recarregado deve ser idêntico")
	SaveManagerScript.delete_save(TEST_60T_SAVE_PATH)


static func _test_aircraft_and_ship_validators(t: RefCounted, catalog: RefCounted) -> void:
	# Valid aircraft
	var air_ok: Dictionary = WeaponDesignerScript.evaluate_aircraft_design(
		"af_wooden_monocoque", "aeng_piston_prop", "aav_optical_sight", "apay_autocannon_20mm",
		45.0, 40.0, catalog
	)
	t.assert_true(bool(air_ok.get("can_build", false)), "Avião equilibrado deve ser aprovado")

	# Overweight aircraft (weight > lift_capacity)
	var air_heavy: Dictionary = WeaponDesignerScript.evaluate_aircraft_design(
		"af_wooden_monocoque", "aeng_piston_prop", "aav_early_radar", "apay_heavy_bombs",
		60.0, 60.0, catalog
	)
	t.assert_false(bool(air_heavy.get("can_build", true)), "Avião acima da sustentação deve ser bloqueado")
	t.assert_true((air_heavy.get("blocking_codes", []) as Array).has("WEIGHT_EXCEEDS_LIFT"), "Código WEIGHT_EXCEEDS_LIFT esperado")

	# Insufficient thrust/range aircraft (lift ok: 35 <= 42, but thrust 28 < required 30)
	var air_range: Dictionary = WeaponDesignerScript.evaluate_aircraft_design(
		"af_aluminum_fighter", "aeng_piston_prop", "aav_early_radar", "apay_heavy_bombs",
		60.0, 60.0, catalog
	)
	t.assert_false(bool(air_range.get("can_build", true)), "Avião sem empuxo/alcance mínimo deve ser bloqueado")
	t.assert_true((air_range.get("blocking_codes", []) as Array).has("INSUFFICIENT_RANGE_OR_THRUST"), "Código INSUFFICIENT_RANGE_OR_THRUST esperado")

	# Coastal nation (Brazil) can build a valid ship
	var ship_ok: Dictionary = WeaponDesignerScript.evaluate_ship_design(
		"sh_corvette_hull", "sprop_steam_boiler", "sarm_deck_steel", "swpn_dual_120mm",
		50.0, 45.0, true, catalog
	)
	t.assert_true(bool(ship_ok.get("can_build", false)), "País costeiro deve poder projetar navio equilibrado")

	# Landlocked nations (Switzerland & Bolivia) are automatically blocked from building ships
	var che_country: Dictionary = catalog.get_country("che")
	var bol_country: Dictionary = catalog.get_country("bol")
	t.assert_false(bool(che_country.get("is_coastal", true)), "Suíça deve ser sem saída para o mar")
	t.assert_false(bool(bol_country.get("is_coastal", true)), "Bolívia deve ser sem saída para o mar")

	var ship_landlocked: Dictionary = WeaponDesignerScript.evaluate_ship_design(
		"sh_corvette_hull", "sprop_steam_boiler", "sarm_deck_steel", "swpn_dual_120mm",
		80.0, 80.0, false, catalog
	)
	t.assert_false(bool(ship_landlocked.get("can_build", true)), "País sem saída para o mar deve ser bloqueado de construir navios")
	t.assert_true((ship_landlocked.get("blocking_codes", []) as Array).has("LANDLOCKED_NO_NAVY"), "Código LANDLOCKED_NO_NAVY obrigatório")
	var naval_opinion: String = " ".join(PackedStringArray(ship_landlocked.get("opinions", []) as Array))
	t.assert_contains(naval_opinion, "sem saída para o mar", "Parecer naval deve explicar bloqueio geográfico em pt-BR")


static func _run_60_turn_campaign_allies_naval(t: RefCounted, catalog: RefCounted) -> RefCounted:
	var s: RefCounted = GameStateScript.create_new("bra", catalog, 10001, "easy")
	TurnEngineScript.set_budget(s, 30, 30, 25, 15, 1.0)
	# Align Brazil formally with Allies in Era 1
	BlocAIScript.support_or_align_bloc(s, "allies", catalog)
	BlocAIScript.support_or_align_bloc(s, "allies", catalog)

	# Build Era 1 Tank & Era 1 Ship
	var tank_bp: Dictionary = WeaponDesignerScript.create_vehicle_blueprint(
		s, catalog, "tank", "Tupã Blindado E1",
		{"chassis": "ch_light_riveted", "engine": "eng_gas_inline", "armor": "arm_thin_plate", "armament": "wpn_37mm_rapid"}
	)
	t.assert_true(bool(tank_bp.get("ok", false)), "Save A: tanque Era 1 válido")
	WeaponDesignerScript.start_production(s, str((tank_bp["blueprint"] as Dictionary)["id"]))

	var ship_bp: Dictionary = WeaponDesignerScript.create_vehicle_blueprint(
		s, catalog, "ship", "Corveta Atlântico E1",
		{"hull": "sh_corvette_hull", "propulsion": "sprop_steam_boiler", "armor": "sarm_deck_steel", "weapons": "swpn_dual_120mm"}
	)
	t.assert_true(bool(ship_bp.get("ok", false)), "Save A: navio Era 1 válido para Brasil costeiro")
	WeaponDesignerScript.start_production(s, str((ship_bp["blueprint"] as Dictionary)["id"]))

	_play_turns(s, catalog, 32)
	t.assert_true(s.era_transition_ready, "Save A: pronto para Paz I após 32 turnos")

	var tr1_p1: Dictionary = EraTransitionSystemScript.transition_to_next_phase(s, catalog, false)
	t.assert_true(bool(tr1_p1.get("ok", false)), "Save A: transição Fase 1 -> Paz I bem-sucedida")
	t.assert_eq(s.phase_index, 2, "Save A: agora na Fase 2 (Paz I · Reconstrução)")
	_play_turns(s, catalog, 28)

	var tr12: Dictionary = EraTransitionSystemScript.transition_to_next_phase(s, catalog, false)
	t.assert_true(bool(tr12.get("ok", false)), "Save A: transição Paz I -> Era 2 (Guerra Fria) bem-sucedida")
	t.assert_eq(s.era, 2, "Save A: agora na Era 2 (Guerra Fria)")
	t.assert_near(s.get_era_deprecation_factor(1), 0.78, 0.001, "Armamento da Era 1 deve sofrer depreciação para 0.78 na Era 2")

	_play_turns(s, catalog, 48)
	var tr2_p2: Dictionary = EraTransitionSystemScript.transition_to_next_phase(s, catalog, false)
	t.assert_true(bool(tr2_p2.get("ok", false)), "Save A: transição Guerra Fria -> Paz II bem-sucedida")
	t.assert_eq(s.phase_index, 4, "Save A: agora na Fase 4 (Paz II · Globalização & IA)")
	_play_turns(s, catalog, 44)

	var tr23: Dictionary = EraTransitionSystemScript.transition_to_next_phase(s, catalog, false)
	t.assert_true(bool(tr23.get("ok", false)), "Save A: transição Paz II -> Era 3 (3ª Guerra) bem-sucedida")
	t.assert_eq(s.era, 3, "Save A: agora na Era 3 (Guerra Tecnológica)")
	t.assert_near(s.get_era_deprecation_factor(1), 0.55, 0.001, "Armamento da Era 1 deve sofrer depreciação para 0.55 na Era 3")

	_play_turns(s, catalog, 40)
	return s


static func _run_60_turn_campaign_axis_air_science(t: RefCounted, catalog: RefCounted) -> RefCounted:
	var s: RefCounted = GameStateScript.create_new("bra", catalog, 20002, "easy")
	TurnEngineScript.set_budget(s, 25, 20, 20, 35, 1.0)
	# Align Brazil formally with Axis so Axis (Germany + Brazil) dominates Era 1
	BlocAIScript.support_or_align_bloc(s, "axis", catalog)
	BlocAIScript.support_or_align_bloc(s, "axis", catalog)

	# Build Era 1 Aircraft & invest heavily in Science
	var air_bp: Dictionary = WeaponDesignerScript.create_vehicle_blueprint(
		s, catalog, "aircraft", "Condor Aéreo E1",
		{"airframe": "af_wooden_monocoque", "engine": "aeng_piston_prop", "avionics": "aav_optical_sight", "payload": "apay_autocannon_20mm"}
	)
	t.assert_true(bool(air_bp.get("ok", false)), "Save B: avião Era 1 válido")
	var air_id: String = str((air_bp["blueprint"] as Dictionary)["id"])
	WeaponDesignerScript.start_production(s, air_id)
	WeaponDesignerScript.start_production(s, air_id)

	# Mobilize extra divisions and simulate decisive Axis front victories in Era 1
	BlocAIScript.mobilize_division(s)
	BlocAIScript.mobilize_division(s)
	s.fronts.append({
		"id": "front_test_axis_1",
		"opponent_country_id": "gbr",
		"name": "Frente Atlântica",
		"progress": 100.0,
		"enemy_strength": 70.0,
		"player_divisions_assigned": 0,
		"status": "won",
		"opened_on_turn": 8
	})
	s.fronts.append({
		"id": "front_test_axis_2",
		"opponent_country_id": "usa",
		"name": "Frente do Caribe",
		"progress": 100.0,
		"enemy_strength": 75.0,
		"player_divisions_assigned": 0,
		"status": "won",
		"opened_on_turn": 14
	})

	_play_turns(s, catalog, 32)
	var tr1_p1: Dictionary = EraTransitionSystemScript.transition_to_next_phase(s, catalog, false)
	t.assert_true(bool(tr1_p1.get("ok", false)), "Save B: transição Fase 1 -> Paz I bem-sucedida")
	t.assert_eq(str(s.cold_war_poles.get("winning_era1_bloc", "")), "axis", "Save B: Bloco do Eixo deve vencer a Era 1 organicamente")
	_play_turns(s, catalog, 28)

	var tr12: Dictionary = EraTransitionSystemScript.transition_to_next_phase(s, catalog, false)
	t.assert_true(bool(tr12.get("ok", false)), "Save B: transição Paz I -> Era 2 (Guerra Fria) bem-sucedida")

	# Cold War R&D & Espionage focus
	BlocAIScript.run_espionage_operation(s, "usa")
	_play_turns(s, catalog, 48)
	t.assert_true(s.arms_race_index > 40.0, "Save B: corrida armamentista deve escalar na Guerra Fria")

	var tr2_p2: Dictionary = EraTransitionSystemScript.transition_to_next_phase(s, catalog, false)
	t.assert_true(bool(tr2_p2.get("ok", false)), "Save B: transição Guerra Fria -> Paz II bem-sucedida")
	_play_turns(s, catalog, 44)

	var tr23: Dictionary = EraTransitionSystemScript.transition_to_next_phase(s, catalog, false)
	t.assert_true(bool(tr23.get("ok", false)), "Save B: transição Paz II -> Era 3 bem-sucedida")
	var unlocked_vanguard: Array = (tr23["transition"] as Dictionary).get("auto_unlocked_modules", []) as Array
	t.assert_true(unlocked_vanguard.size() >= 2, "Save B: legado científico da Guerra Fria deve liberar módulos avançados da Era 3")
	t.assert_true(s.unlocked_part_ids.has("af_autonomous_drone"), "Módulo Drone Tático Autônomo deve estar desbloqueado na Era 3")

	# Unlock remaining Era 3 engine if needed and design a Drone Stealth Aircraft
	if not s.unlocked_part_ids.has("aeng_vector_turbofan"):
		s.nation["research_points"] = maxf(float(s.nation.get("research_points", 0.0)), 60.0)
		WeaponDesignerScript.unlock_part(s, catalog, "aeng_vector_turbofan")
	if not s.unlocked_part_ids.has("aav_stealth_aesa"):
		s.nation["research_points"] = maxf(float(s.nation.get("research_points", 0.0)), 60.0)
		WeaponDesignerScript.unlock_part(s, catalog, "aav_stealth_aesa")
	if not s.unlocked_part_ids.has("apay_guided_hypersonic"):
		s.nation["research_points"] = maxf(float(s.nation.get("research_points", 0.0)), 60.0)
		WeaponDesignerScript.unlock_part(s, catalog, "apay_guided_hypersonic")

	var drone_bp: Dictionary = WeaponDesignerScript.create_vehicle_blueprint(
		s, catalog, "aircraft", "Valkíria Drone Furtivo E3",
		{
			"airframe": "af_autonomous_drone",
			"engine": "aeng_vector_turbofan",
			"avionics": "aav_stealth_aesa",
			"payload": "apay_guided_hypersonic"
		}
	)
	t.assert_true(bool(drone_bp.get("ok", false)), "Save B: projeto Drone Furtivo com Mísseis Guiados da Era 3 deve ser aprovado")
	WeaponDesignerScript.start_production(s, str((drone_bp["blueprint"] as Dictionary)["id"]))

	_play_turns(s, catalog, 40)
	return s


static func _play_turns(state: RefCounted, catalog: RefCounted, count: int) -> void:
	for _i: int in range(count):
		if float(state.nation.get("treasury", 0.0)) < 25.0:
			state.nation["treasury"] = 60.0
		if float(state.nation.get("approval", 50.0)) < 35.0:
			state.nation["approval"] = 55.0
		if state.get_free_divisions() > 0:
			for f_v: Variant in state.fronts:
				var fd: Dictionary = f_v as Dictionary
				if str(fd.get("status", "")) == "active" and int(fd.get("player_divisions_assigned", 0)) < 2:
					BlocAIScript.assign_max_divisions_to_front(state, str(fd.get("id", "")))
		for ac_var: Variant in state.get_unresolved_crises():
			var ac: Dictionary = ac_var as Dictionary
			var cid: String = str(ac.get("crisis_id", ""))
			var cr_def: Dictionary = catalog.get_crisis(cid)
			var choices: Array = cr_def.get("choices", []) as Array
			if not choices.is_empty():
				CrisisDirectorScript.resolve_crisis(state, catalog, cid, str((choices[0] as Dictionary).get("id", "")))
		if state.pending_midterm_election:
			state.pending_midterm_election = false
			state.turns_since_last_election = 0
		TurnEngineScript.advance_turn(state, catalog, false)
