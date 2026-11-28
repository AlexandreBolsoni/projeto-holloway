class_name TurnEngine
extends RefCounted

const SeededRngScript = preload("res://core/seeded_rng.gd")
const CabinetSystemScript = preload("res://core/cabinet_system.gd")
const EconomySystemScript = preload("res://core/economy_system.gd")
const WeaponDesignerScript = preload("res://core/weapon_designer.gd")
const ProductionPlannerScript = preload("res://core/production_planner.gd")
const BlocAIScript = preload("res://core/bloc_ai.gd")
const CombatResolverScript = preload("res://core/combat_resolver.gd")
const CrisisDirectorScript = preload("res://core/crisis_director.gd")
const CandidacySystemScript = preload("res://core/candidacy_system.gd")
const DiplomacySystemScript = preload("res://core/diplomacy_system.gd")
const RandomEventSystemScript = preload("res://core/random_event_system.gd")
const EndingSystemScript = preload("res://core/ending_system.gd")
const SaveManagerScript = preload("res://core/save_manager.gd")


static func set_budget(
	state: RefCounted,
	defense: int,
	industry: int,
	health: int,
	science: int,
	spending_rate: float = 1.0
) -> Dictionary:
	var total: int = defense + industry + health + science
	if total != 100:
		return {"ok": false, "message": "A soma do orçamento das 4 pastas deve ser exatamente 100%% (atual: %d%%)." % total}
	if defense < 0 or industry < 0 or health < 0 or science < 0:
		return {"ok": false, "message": "Percentuais do orçamento não podem ser negativos."}
	state.budget["defense"] = defense
	state.budget["industry"] = industry
	state.budget["health"] = health
	state.budget["science"] = science
	state.budget["spending_rate"] = clampf(spending_rate, 0.85, 1.20)
	return {"ok": true, "message": "Orçamento nacional atualizado."}


static func advance_turn(
	state: RefCounted,
	catalog: RefCounted,
	autosave_enabled: bool = true,
	autosave_path: String = SaveManagerScript.DEFAULT_SAVE_PATH
) -> Dictionary:
	if state.game_over:
		return {
			"ok": false,
			"game_over": true,
			"message": "Campanha encerrada por queda de Estado.",
			"report": state.last_turn_report,
			"ending": state.ending_record
		}
	if state.victory_completed:
		return {
			"ok": false,
			"message": "Campanha das 3 Eras concluída (60 turnos).",
			"report": state.last_turn_report,
			"ending": state.ending_record
		}
	if state.era_transition_ready:
		return {
			"ok": false,
			"message": "Era %d concluída (Turno %d). Acione a transição para avançar à Era %d." % [state.era, state.max_turns_in_era, state.era + 1],
			"report": state.last_turn_report
		}

	var rng: RefCounted = SeededRngScript.new(state.rng_state)
	var processed_turn: int = state.turn
	var processed_date: String = state.get_date_label()

	state.market_purchases_this_turn = {}
	state.random_event_cooldown_weeks = maxi(0, state.random_event_cooldown_weeks - 4)

	var pre_multipliers: Dictionary = CabinetSystemScript.compute_multipliers(state, catalog)

	# STAGE 1: Resource collection and national maintenance
	var economy_report: Dictionary = EconomySystemScript.process_turn(state, catalog, pre_multipliers)

	# STAGE 2: Cabinet multipliers, engagement approval and loyalty updates
	var cabinet_report: Dictionary = CabinetSystemScript.apply_turn_effects(state, catalog)

	# STAGE 3: Consolidate player actions (advance weapon production queue + safe automation)
	var completed_units: Array[String] = WeaponDesignerScript.advance_production(state)
	var automation_events: Array[String] = []
	for ap_ev: String in ProductionPlannerScript.process_auto_production(state, catalog, "quarterly"):
		automation_events.append(ap_ev)
	for ar_ev: String in ProductionPlannerScript.process_auto_recruit(state, catalog):
		automation_events.append(ar_ev)

	# STAGE 4: Bloc AI reactions, global tension (0-100) and front openings
	var bloc_report: Dictionary = BlocAIScript.process_turn(state, catalog, rng)

	# STAGE 5: Active fronts combat resolution, crisis director, loans, defeat/victory check & autosave
	var combat_reports: Array = CombatResolverScript.resolve_fronts(
		state,
		cabinet_report.get("multipliers", pre_multipliers) as Dictionary,
		float(economy_report.get("supply_factor", 1.0)),
		rng
	)
	var crisis_report: Dictionary = CrisisDirectorScript.evaluate_turn(state, catalog)
	var promise_events: Array = []
	if not state.campaign_promises.is_empty():
		promise_events = CandidacySystemScript.evaluate_promises_for_turn(state)

	if typeof(state.active_diplomatic_mission) == TYPE_DICTIONARY:
		DiplomacySystemScript.advance_diplomatic_mission(state, catalog, 6.5)

	var secret_pact_scandals: Array = []
	if not state.secret_pacts.is_empty():
		secret_pact_scandals = DiplomacySystemScript.evaluate_secret_pacts_turn(state, catalog)

	state.rng_state = rng.state
	state.total_turns_elapsed += 1
	state.current_week = 1

	var loan_repayments: Array[String] = RandomEventSystemScript.process_matured_loans(state)

	# Check Era completion (20 quarterly turns per era -> 60 turns total)
	if state.turn >= state.max_turns_in_era:
		state.era_transition_ready = true
		if state.era >= 3:
			state.victory_completed = true
		state.era_legacy = _build_era_legacy(state, catalog)
	else:
		state.turn += 1
		state.quarter += 1
		if state.quarter > 4:
			state.quarter = 1
			state.year += 1

	var defeat_warnings: Array[String] = []
	if state.victory_completed:
		EndingSystemScript.evaluate_victory_ending(state, catalog)
	else:
		var def_res: Dictionary = EndingSystemScript.update_turn_streaks_and_check_defeat(state, catalog)
		for w_str: Variant in (def_res.get("warnings", []) as Array):
			defeat_warnings.append(str(w_str))

	var report: Dictionary = {
		"era": state.era,
		"turn": processed_turn,
		"total_turns_elapsed": state.total_turns_elapsed,
		"date_label": processed_date,
		"next_date_label": state.get_date_label(),
		"economy": economy_report,
		"cabinet": cabinet_report,
		"completed_tanks": completed_units,
		"automation_events": automation_events,
		"bloc_ai": bloc_report,
		"combat_reports": combat_reports,
		"crises": crisis_report,
		"promise_events": promise_events,
		"secret_pact_scandals": secret_pact_scandals,
		"loan_repayments": loan_repayments,
		"defeat_warnings": defeat_warnings,
		"era_transition_ready": state.era_transition_ready,
		"victory_completed": state.victory_completed,
		"game_over": state.game_over,
		"ending_record": state.ending_record
	}
	state.last_turn_report = report

	var save_result: Dictionary = {"ok": true, "skipped": true}
	if autosave_enabled:
		save_result = SaveManagerScript.save_game(state, autosave_path)

	return {
		"ok": true,
		"report": report,
		"autosave": save_result
	}


static func _build_era_legacy(state: RefCounted, catalog: RefCounted) -> Dictionary:
	var preserved_ids: Array = []
	for bp_var: Variant in state.blueprints:
		var bp: Dictionary = bp_var as Dictionary
		preserved_ids.append(str(bp.get("id", "")))

	var def_slot: Dictionary = state.cabinet.get("defense", {}) as Dictionary
	var def_min: Dictionary = catalog.get_minister_for_era(str(def_slot.get("minister_id", "")), state.era)
	var dominant_doctrine: String = str(def_min.get("doctrine_label", "Doutrina Nacional"))

	var score: float = (
		float(state.nation.get("industry", 0.0)) * 2.0
		+ float(state.nation.get("research", 0.0)) * 2.0
		+ float(state.nation.get("health", 0.0)) * 1.2
		+ float(state.nation.get("sanitation", 0.0)) * 1.2
		+ float(state.nation.get("approval", 0.0)) * 1.5
		+ float(state.get_total_units_in_service()) * 25.0
	)
	return {
		"era_completed": state.era,
		"era1_completed": state.era >= 1,
		"all_eras_completed": state.victory_completed,
		"total_turns_elapsed": state.total_turns_elapsed,
		"final_score": roundf(score * 10.0) / 10.0,
		"dominant_doctrine": dominant_doctrine,
		"preserved_blueprint_ids": preserved_ids
	}
