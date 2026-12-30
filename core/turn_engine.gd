class_name TurnEngine
extends RefCounted

const SeededRngScript = preload("res://core/seeded_rng.gd")
const CabinetSystemScript = preload("res://core/cabinet_system.gd")
const EconomySystemScript = preload("res://core/economy_system.gd")
const WeaponDesignerScript = preload("res://core/weapon_designer.gd")
const ProductionPlannerScript = preload("res://core/production_planner.gd")
const MegaprojectSystemScript = preload("res://core/megaproject_system.gd")
const BlocAIScript = preload("res://core/bloc_ai.gd")
const CombatResolverScript = preload("res://core/combat_resolver.gd")
const CrisisDirectorScript = preload("res://core/crisis_director.gd")
const CandidacySystemScript = preload("res://core/candidacy_system.gd")
const DiplomacySystemScript = preload("res://core/diplomacy_system.gd")
const RandomEventSystemScript = preload("res://core/random_event_system.gd")
const DramaticDirectorScript = preload("res://core/dramatic_director.gd")
const NeutralityFlashpointsScript = preload("res://core/neutrality_flashpoints.gd")
const EndingSystemScript = preload("res://core/ending_system.gd")
const WeeklyChallengeSystemScript = preload("res://core/weekly_challenge_system.gd")
const MilitaryOobSystemScript = preload("res://core/military_oob_system.gd")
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
			"message": "3ª Guerra concluída em 2035! Confira o Dossiê Epílogo ou continue na Nova Ordem Global (2035+).",
			"report": state.last_turn_report,
			"ending": state.ending_record
		}
	if state.era_transition_ready:
		return {
			"ok": false,
			"message": "Fase %d (%s) concluída no Turno %d. Acione a transição para avançar à próxima fase." % [
				state.phase_index,
				state.get_phase_short_label(),
				state.max_turns_in_era
			],
			"report": state.last_turn_report
		}

	var rng: RefCounted = SeededRngScript.new(state.rng_state)
	var processed_turn: int = state.turn
	var processed_date: String = state.get_date_label()

	state.market_purchases_this_turn = {}
	state.random_event_cooldown_weeks = maxi(0, state.random_event_cooldown_weeks - 4)
	state.flashpoint_cooldown_turns = maxi(0, state.flashpoint_cooldown_turns - 1)
	state.clarification_cooldown_turns = maxi(0, state.clarification_cooldown_turns - 1)
	state.inbound_mission_cooldown_weeks = maxi(0, state.inbound_mission_cooldown_weeks - 4)

	var pre_multipliers: Dictionary = CabinetSystemScript.compute_multipliers(state, catalog)

	# STAGE 1: Resource collection and national maintenance
	var economy_report: Dictionary = EconomySystemScript.process_turn(state, catalog, pre_multipliers)

	# STAGE 2: Cabinet multipliers, engagement approval and loyalty updates
	var cabinet_report: Dictionary = CabinetSystemScript.apply_turn_effects(state, catalog)

	# STAGE 3: Consolidate player actions (weapon production + Megaprojects + safe automation + OOB personnel)
	var completed_units: Array[String] = WeaponDesignerScript.advance_production(state)
	if state.nation.has("force_structure"):
		var has_sup_s: bool = float(economy_report.get("supply_factor", 1.0)) >= 0.85
		MilitaryOobSystemScript.process_personnel_turn(
			state.nation, state.player_country_id,
			float(state.nation.get("health", 55.0)),
			float(state.nation.get("sanitation", 55.0)),
			has_sup_s, state.get_active_fronts_count() == 0
		)
		MilitaryOobSystemScript.rebalance_equipment_allocations(state.nation, state.blueprints, state.era)
	var megaproject_report: Dictionary = MegaprojectSystemScript.advance_turn(state, catalog)
	var automation_events: Array[String] = []
	for ap_ev: String in ProductionPlannerScript.process_auto_production(state, catalog, "quarterly"):
		automation_events.append(ap_ev)
	for ar_ev: String in ProductionPlannerScript.process_auto_recruit(state, catalog):
		automation_events.append(ar_ev)

	# STAGE 4: Bloc AI reactions, Anti-Hegemonic Coalition, Sabotage & Global Tension (0-100)
	var bloc_report: Dictionary = BlocAIScript.process_turn(state, catalog, rng)

	# STAGE 5: Active fronts combat resolution, War Fatigue, Crisis Director, Periodic Elections & Autosave
	var combat_reports: Array = CombatResolverScript.resolve_fronts(
		state,
		cabinet_report.get("multipliers", pre_multipliers) as Dictionary,
		float(economy_report.get("supply_factor", 1.0)),
		rng
	)
	var war_fatigue_report: Dictionary = EconomySystemScript.apply_war_fatigue_step(state)
	var crisis_report: Dictionary = CrisisDirectorScript.evaluate_turn(state, catalog)
	var promise_events: Array = []
	if not state.campaign_promises.is_empty():
		promise_events = CandidacySystemScript.evaluate_promises_for_turn(state)

	if typeof(state.active_diplomatic_mission) == TYPE_DICTIONARY:
		DiplomacySystemScript.advance_diplomatic_mission(state, catalog, 6.5)
	if typeof(state.active_inbound_diplomatic_mission) == TYPE_DICTIONARY:
		DiplomacySystemScript.advance_inbound_ai_mission(state, catalog, 3.0)

	var secret_pact_scandals: Array = []
	if not state.secret_pacts.is_empty():
		secret_pact_scandals = DiplomacySystemScript.evaluate_secret_pacts_turn(state, catalog)

	# Stage 5B: Dramatic Pacing Director (Faustian Rescue / Comfort Twist / Intergenerational Scars / Storylets)
	var dramatic_pacing: Dictionary = DramaticDirectorScript.evaluate_turn_pacing(
		state,
		catalog,
		float(economy_report.get("net_treasury", 0.0)),
		false
	)

	# Stage 5C: Neutrality Flashpoints or Accidental Friendly-Fire Clarification Dispatches when unblocked
	if not bool(dramatic_pacing.get("triggered", false)) and state.get_unresolved_crises().is_empty() and state.pending_storylet == null:
		if state.player_bloc == "non_aligned" and not state.is_peace_phase:
			NeutralityFlashpointsScript.try_trigger_flashpoint(state, catalog)
		elif not state.is_peace_phase:
			NeutralityFlashpointsScript.try_trigger_clarification_dispatch(state, catalog)

	# Continuous recurring events in Endgame Infinite (2035+) when no event is currently pending
	if state.is_endgame_infinite and state.pending_random_event == null and state.turn % 3 == 0:
		RandomEventSystemScript.try_trigger_organic_event(state, catalog, true)

	state.rng_state = rng.state
	state.total_turns_elapsed += 1
	state.turns_since_last_election += 1
	state.current_week = 1

	# Trigger Periodic Mid-Term / Peace Election every 16 turns in Peace Phases or Endgame Infinite (when at peace)
	var election_triggered: bool = false
	if (state.is_peace_phase or state.is_endgame_infinite) and state.turns_since_last_election >= 16 and state.get_active_fronts_count() == 0:
		state.pending_midterm_election = true
		election_triggered = true

	var loan_repayments: Array[String] = RandomEventSystemScript.process_matured_loans(state)

	# Check Phase completion across the 6 Phases (Phase 6 has max_turns_in_era == 0 -> infinite!)
	var is_weekly: bool = (typeof(state.weekly_challenge_meta) == TYPE_DICTIONARY)
	if not state.is_endgame_infinite and state.max_turns_in_era > 0 and state.turn >= state.max_turns_in_era:
		state.era_transition_ready = true
		if is_weekly or state.phase_index >= 5:
			state.victory_completed = true
		state.era_legacy = _build_era_legacy(state, catalog)
	else:
		state.turn += 1
		state.apply_phase_calendar_for_turn(state.turn)

	var defeat_warnings: Array[String] = []
	var wf_warn: String = str(war_fatigue_report.get("warning", ""))
	if not wf_warn.is_empty():
		defeat_warnings.append(wf_warn)
	if state.victory_completed:
		var v_rec: Dictionary = WeeklyChallengeSystemScript.evaluate_weekly_challenge_ending(state, catalog) if is_weekly else EndingSystemScript.evaluate_victory_ending(state, catalog)
		state.achieved_victory_record = v_rec.duplicate(true)
	else:
		var def_res: Dictionary = EndingSystemScript.update_turn_streaks_and_check_defeat(state, catalog)
		for w_str: Variant in (def_res.get("warnings", []) as Array):
			defeat_warnings.append(str(w_str))

	var report: Dictionary = {
		"phase_index": state.phase_index,
		"phase_id": state.phase_id,
		"era": state.era,
		"turn": processed_turn,
		"total_turns_elapsed": state.total_turns_elapsed,
		"date_label": processed_date,
		"next_date_label": state.get_date_label(),
		"economy": economy_report,
		"cabinet": cabinet_report,
		"completed_tanks": completed_units,
		"megaproject": megaproject_report,
		"war_fatigue": war_fatigue_report,
		"election_triggered": election_triggered,
		"automation_events": automation_events,
		"bloc_ai": bloc_report,
		"combat_reports": combat_reports,
		"crises": crisis_report,
		"promise_events": promise_events,
		"secret_pact_scandals": secret_pact_scandals,
		"dramatic_pacing": dramatic_pacing,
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
