class_name GameState
extends RefCounted

const HelicopterProgramScript = preload("res://core/helicopter_program.gd")
const CatalogLoaderScript = preload("res://core/catalog_loader.gd")
const SeededRngScript = preload("res://core/seeded_rng.gd")
const DifficultyConfigScript = preload("res://core/difficulty_config.gd")
const AlternateHistoryDirectorScript = preload("res://core/alternate_history_director.gd")
const MilitaryOobSystemScript = preload("res://core/military_oob_system.gd")

const MINISTRIES: Array[String] = ["defense", "economy", "health", "science"]

const PHASE_TABLE: Dictionary = {
	1: {
		"index": 1,
		"id": "era_1_ww2",
		"era": 1,
		"name": "2ª Guerra Mundial · Aço & Pólvora",
		"short_label": "2ª GUERRA",
		"start_year": 1938,
		"end_year": 1945,
		"max_turns": 32,
		"is_peace": false,
		"is_infinite": false
	},
	2: {
		"index": 2,
		"id": "peace_1_rebuild",
		"era": 1,
		"name": "Paz I · Reconstrução & Diplomacia",
		"short_label": "PAZ I · RECONSTRUÇÃO",
		"start_year": 1946,
		"end_year": 1952,
		"max_turns": 28,
		"is_peace": true,
		"is_infinite": false
	},
	3: {
		"index": 3,
		"id": "era_2_coldwar",
		"era": 2,
		"name": "Guerra Fria · Cortina & Átomo",
		"short_label": "GUERRA FRIA",
		"start_year": 1953,
		"end_year": 1989,
		"max_turns": 48,
		"is_peace": false,
		"is_infinite": false
	},
	4: {
		"index": 4,
		"id": "peace_2_global",
		"era": 2,
		"name": "Paz II · Globalização, Chips & IA",
		"short_label": "PAZ II · CHIPS & IA",
		"start_year": 1990,
		"end_year": 2024,
		"max_turns": 44,
		"is_peace": true,
		"is_infinite": false
	},
	5: {
		"index": 5,
		"id": "era_3_ww3",
		"era": 3,
		"name": "3ª Guerra Mundial · Guerra Tecnológica",
		"short_label": "3ª GUERRA TECH",
		"start_year": 2025,
		"end_year": 2035,
		"max_turns": 40,
		"is_peace": false,
		"is_infinite": false
	},
	6: {
		"index": 6,
		"id": "endgame_infinite",
		"era": 3,
		"name": "Nova Ordem Global (2035+)",
		"short_label": "NOVA ORDEM 2035+",
		"start_year": 2035,
		"end_year": 9999,
		"max_turns": 0,
		"is_peace": false,
		"is_infinite": true
	}
}

var campaign_id: String = ""
var seed: int = 193801
var rng_state: int = 193801
var difficulty_mode: String = "medium"
var timeline_mode: String = "historical"
var active_alt_scenarios: Array = []
var alt_history_bulletins: Array = []
var ai_bilateral_relations: Dictionary = {}

var phase_index: int = 1
var phase_id: String = "era_1_ww2"
var is_peace_phase: bool = false
var is_endgame_infinite: bool = false
var era: int = 1
var turn: int = 1
var current_week: int = 1
var total_turns_elapsed: int = 0
var year: int = 1938
var quarter: int = 1
var max_turns_in_era: int = 32
var era_transition_ready: bool = false
var victory_completed: bool = false
var game_over: bool = false
var ending_record: Variant = null
var achieved_victory_record: Variant = null
var global_tension: float = 38.0

var player_country_id: String = ""
var player_bloc: String = "non_aligned"
var bloc_alignment_support: Dictionary = {
	"target_bloc": "",
	"level": 0
}

# Era 2 / Era 3 geopolitical & tech state
var cold_war_poles: Dictionary = {}
var arms_race_index: float = 0.0
var espionage_level: float = 20.0
var nuclear_clock: float = 0.0
var nuclear_countdown: int = 0
var cyber_defense_level: float = 25.0
var era_history: Array = []
var campaign_promises: Array = []

# Diplomatic Mission, Realpolitik, Events & Market state (schema v3–v4)
var diplomacy_rng_state: int = 194592
var event_rng_state: int = 236228
var active_diplomatic_mission: Variant = null
var last_diplomatic_outcome: Variant = null
var secret_pacts: Dictionary = {}
var conquered_tributes: Dictionary = {}
var military_access_authorizations: Array = []
var next_access_seq: int = 1
var pending_random_event: Variant = null
var seen_random_event_ids: Array = []
var random_event_cooldown_weeks: int = 4
var pending_loan_repayments: Array = []
var pending_occupation_choice: Variant = null
var market_purchases_this_turn: Dictionary = {}
var oil_industry_level: int = 0
var player_invasions_launched: int = 0
var defensive_fronts_lost_in_era: int = 0
var collapse_streaks: Dictionary = {
	"low_approval": 0,
	"low_loyalty": 0,
	"bankruptcy": 0
}

# v0.8 Pacing, Megaprojects, Periodic Elections & Anti-Snowball state (schema v5)
var active_megaproject: Variant = null
var paused_megaprojects: Dictionary = {}
var completed_megaproject_ids: Array[String] = []
var completed_megaproject_counts: Dictionary = {}
var war_exhaustion_turns: int = 0
var anti_hegemony_coalition: Dictionary = {
	"active": false,
	"members": [],
	"calm_turns": 0
}
var turns_since_last_election: int = 0
var pending_midterm_election: bool = false
var pending_ai_sabotage_warning: Variant = null
var easy_reconstructions_used: int = 0

# v0.9 Storylets, Intergenerational Scars, Dramatic Director & Living Diplomacy (schema v6)
var memory_tags: Array = []
var memory_ledger: Dictionary = {}
var seen_storylet_ids: Array = []
var completed_unique_storylet_ids: Array = []
var pending_storylet: Variant = null
var storylet_cooldown_turns: int = 1
var campaign_heat: float = 20.0
var comfortable_streak_turns: int = 0
var faustian_cooldown_turns: int = 0
var alt_bulletin_acknowledged: bool = false
var active_flashpoint: Variant = null
var pending_clarification_dispatch: Variant = null
var flashpoint_cooldown_turns: int = 2
var clarification_cooldown_turns: int = 3
var active_inbound_diplomatic_mission: Variant = null
var pending_inbound_dilemma: Variant = null
var inbound_mission_cooldown_weeks: int = 8
var embargoed_by_countries: Dictionary = {}

# v1.0 Retention, Hidden Mastery Ladder (1-10), Legacy Directives & Weekly Challenges
var mastery_level: int = 0
var active_legacy_dossier_id: String = ""
var weekly_challenge_meta: Variant = null

var nation: Dictionary = {}
var budget: Dictionary = {}
var cabinet: Dictionary = {}
var unlocked_part_ids: Array[String] = []
var blueprints: Array = []
var production_queue: Array = []
var auto_production_rules: Array = []
var auto_recruit_config: Dictionary = {
	"enabled": false,
	"target_divisions": 12,
	"min_treasury_reserve": 40.0
}
var active_warnings: Array = []
var active_crises: Array = []
var crisis_cooldowns: Dictionary = {}
var fronts: Array = []
var ai_wars: Array = []
var ai_nations: Dictionary = {}
var era_legacy: Variant = null
var last_turn_report: Variant = null

# Transient per-turn player modifiers consumed during TurnEngine execution
var pending_diplomatic_cooling: float = 0.0
var next_blueprint_seq: int = 1
var next_order_seq: int = 1
var next_front_seq: int = 1
var next_ai_war_seq: int = 1


static func create_new(
	country_id: String,
	catalog: RefCounted,
	campaign_seed: int = 193801,
	p_difficulty_mode: String = "medium",
	p_timeline_mode: String = "historical",
	forced_alt_scenarios: Array = [],
	p_mastery_level: int = 0
) -> RefCounted:
	var gs: RefCounted = new()
	var country: Dictionary = catalog.get_country(country_id)
	if country.is_empty():
		return gs

	var rng: RefCounted = SeededRngScript.new(campaign_seed)
	gs.seed = campaign_seed
	gs.rng_state = rng.state
	gs.diplomacy_rng_state = SeededRngScript.new(campaign_seed + 7919).state
	gs.event_rng_state = SeededRngScript.new(campaign_seed + 42427).state
	gs.difficulty_mode = DifficultyConfigScript.normalize_mode(p_difficulty_mode)
	gs.timeline_mode = AlternateHistoryDirectorScript.normalize_timeline(p_timeline_mode)
	gs.active_alt_scenarios = []
	gs.alt_history_bulletins = []
	gs.ai_bilateral_relations = {}
	gs.active_diplomatic_mission = null
	gs.last_diplomatic_outcome = null
	gs.secret_pacts = {}
	gs.conquered_tributes = {}
	gs.pending_random_event = null
	gs.seen_random_event_ids = []
	gs.random_event_cooldown_weeks = 4
	gs.pending_loan_repayments = []
	gs.pending_occupation_choice = null
	gs.market_purchases_this_turn = {}
	gs.oil_industry_level = 0
	gs.player_invasions_launched = 0
	gs.defensive_fronts_lost_in_era = 0
	gs.collapse_streaks = {"low_approval": 0, "low_loyalty": 0, "bankruptcy": 0}
	gs.active_megaproject = null
	gs.paused_megaprojects = {}
	gs.completed_megaproject_ids.clear()
	gs.completed_megaproject_counts = {}
	gs.war_exhaustion_turns = 0
	gs.anti_hegemony_coalition = {"active": false, "members": [], "calm_turns": 0}
	gs.turns_since_last_election = 0
	gs.pending_midterm_election = false
	gs.pending_ai_sabotage_warning = null
	gs.easy_reconstructions_used = 0
	gs.memory_tags = []
	gs.memory_ledger = {}
	gs.seen_storylet_ids = []
	gs.completed_unique_storylet_ids = []
	gs.pending_storylet = null
	gs.storylet_cooldown_turns = 1
	gs.campaign_heat = 20.0
	gs.comfortable_streak_turns = 0
	gs.faustian_cooldown_turns = 0
	gs.alt_bulletin_acknowledged = false
	gs.active_flashpoint = null
	gs.pending_clarification_dispatch = null
	gs.flashpoint_cooldown_turns = 2
	gs.clarification_cooldown_turns = 3
	gs.active_inbound_diplomatic_mission = null
	gs.pending_inbound_dilemma = null
	gs.inbound_mission_cooldown_weeks = 8
	gs.embargoed_by_countries = {}
	gs.mastery_level = clampi(p_mastery_level, 0, DifficultyConfigScript.MAX_MASTERY_LEVEL)
	gs.active_legacy_dossier_id = ""
	gs.weekly_challenge_meta = null
	gs.campaign_id = "camp_%s_%d" % [country_id, campaign_seed]
	gs.phase_index = 1
	gs.phase_id = "era_1_ww2"
	gs.is_peace_phase = false
	gs.is_endgame_infinite = false
	gs.era = 1
	gs.turn = 1
	gs.current_week = 1
	gs.total_turns_elapsed = 0
	gs.year = 1938
	gs.quarter = 1
	gs.max_turns_in_era = 32
	gs.era_transition_ready = false
	gs.victory_completed = false
	gs.game_over = false
	gs.ending_record = null
	gs.achieved_victory_record = null
	gs.global_tension = clampf(38.0 + float(DifficultyConfigScript.get_mastery_modifiers(gs.mastery_level).get("initial_tension_bonus", 0.0)), 0.0, 100.0)
	gs.player_country_id = country_id
	gs.player_bloc = str(country.get("bloc", "non_aligned"))
	gs.bloc_alignment_support = {"target_bloc": "", "level": 0}
	gs.cold_war_poles = {}
	gs.arms_race_index = 0.0
	gs.espionage_level = 20.0
	gs.nuclear_clock = 0.0
	gs.nuclear_countdown = 0
	gs.cyber_defense_level = 25.0
	gs.era_history = []

	var diff_params: Dictionary = DifficultyConfigScript.get_params(gs.difficulty_mode)
	var start_tr_mult: float = float(diff_params.get("starting_treasury_mult", 1.0))

	var stats: Dictionary = country.get("starting_stats", {}) as Dictionary
	var output: Dictionary = country.get("resource_output", {}) as Dictionary
	gs.nation = {
		"treasury": roundf(float(stats.get("treasury", 100.0)) * start_tr_mult * 10.0) / 10.0,
		"approval": float(stats.get("approval", 60.0)),
		"industry": float(stats.get("industry", 40.0)),
		"health": float(stats.get("health", 50.0)),
		"sanitation": float(stats.get("sanitation", 50.0)),
		"research": float(stats.get("research", 35.0)),
		"research_points": 20.0,
		"population_index": float(stats.get("population_index", 50.0)),
		"divisions": int(stats.get("divisions", 4)),
		"is_coastal": bool(country.get("is_coastal", true)),
		"stockpile": {
			"ore": roundf(float(output.get("ore", 10.0)) * 2.6),
			"oil": roundf(float(output.get("oil", 6.0)) * 2.6),
			"food": roundf(float(output.get("food", 10.0)) * 2.8)
		}
	}
	MilitaryOobSystemScript.ensure_nation_oob(gs.nation, country_id, "story_mode", bool(country.get("is_coastal", true)), {}, [], false, 1)

	gs.budget = {
		"defense": 25,
		"industry": 25,
		"health": 25,
		"science": 25,
		"spending_rate": 1.0
	}

	gs.cabinet = {}
	for ministry: String in MINISTRIES:
		var candidates: Array = catalog.get_ministers_by_ministry(ministry)
		if not candidates.is_empty():
			var first_min: Dictionary = candidates[0] as Dictionary
			gs.cabinet[ministry] = {
				"minister_id": str(first_min.get("id", "")),
				"current_loyalty": float(first_min.get("loyalty", 70.0)),
				"appointed_on_turn": 1
			}

	gs.unlocked_part_ids = catalog.get_default_unlocked_part_ids(1)
	gs.blueprints = []
	gs.production_queue = []
	gs.auto_production_rules = []
	gs.auto_recruit_config = {
		"enabled": false,
		"target_divisions": 12,
		"min_treasury_reserve": 40.0
	}
	gs.active_warnings = []
	gs.active_crises = []
	gs.crisis_cooldowns = {}
	gs.fronts = []
	gs.ai_wars = []
	gs.ai_nations = {}

	for c_var: Variant in catalog.countries:
		var c: Dictionary = c_var as Dictionary
		var cid: String = str(c.get("id", ""))
		if cid == country_id:
			continue
		var c_bloc: String = str(c.get("bloc", "non_aligned"))
		var c_stats: Dictionary = c.get("starting_stats", {}) as Dictionary
		var base_rel: float = _initial_relation(gs.player_bloc, c_bloc)
		gs.ai_nations[cid] = {
			"country_id": cid,
			"bloc": c_bloc,
			"weapon_tier": 1,
			"military_power": float(int(c_stats.get("divisions", 5)) * 16 + int(float(c_stats.get("industry", 40.0)) * 0.45)),
			"tech_power": float(c_stats.get("research", 45.0)),
			"relation_with_player": base_rel,
			"stance": relation_to_stance(base_rel)
		}

	if gs.timeline_mode == AlternateHistoryDirectorScript.TIMELINE_DIVERGENT or not forced_alt_scenarios.is_empty():
		AlternateHistoryDirectorScript.apply_timeline_setup(gs, catalog, gs.timeline_mode, forced_alt_scenarios)

	gs.era_legacy = null
	gs.last_turn_report = null
	gs.pending_diplomatic_cooling = 0.0
	gs.next_blueprint_seq = 1
	gs.next_order_seq = 1
	gs.next_front_seq = 1
	gs.next_ai_war_seq = 1
	return gs


static func _initial_relation(player_bloc_id: String, other_bloc_id: String) -> float:
	if player_bloc_id == other_bloc_id and player_bloc_id != "non_aligned":
		return 45.0
	if player_bloc_id == "sovereign_league" and other_bloc_id == "non_aligned":
		return 15.0
	if other_bloc_id == "sovereign_league" and player_bloc_id == "non_aligned":
		return 15.0
	if player_bloc_id == "non_aligned" or other_bloc_id == "non_aligned":
		return 5.0
	if player_bloc_id == "pacific_empire" or other_bloc_id == "pacific_empire":
		return -35.0
	if (player_bloc_id == "allies" and other_bloc_id == "axis") or (player_bloc_id == "axis" and other_bloc_id == "allies"):
		return -42.0
	if (player_bloc_id == "axis" and other_bloc_id == "comintern") or (player_bloc_id == "comintern" and other_bloc_id == "axis"):
		return -35.0
	return -10.0


func compute_initial_bloc_relation(player_bloc_id: String, other_bloc_id: String) -> float:
	return _initial_relation(player_bloc_id, other_bloc_id)


static func relation_to_stance(relation: float) -> String:
	if relation >= 40.0:
		return "allied"
	if relation >= 15.0:
		return "friendly"
	if relation > -20.0:
		return "neutral"
	if relation > -45.0:
		return "tense"
	return "hostile"


func get_era_deprecation_factor(era_designed: int) -> float:
	var age: int = era - era_designed
	if age <= 0:
		return 1.0
	if age == 1:
		return 0.78
	return 0.55


func get_pole_leader_name(bloc_id: String, catalog: RefCounted) -> String:
	if cold_war_poles.has(bloc_id):
		var pole: Dictionary = cold_war_poles[bloc_id] as Dictionary
		var leader_name: String = str(pole.get("leader_name", ""))
		if not leader_name.is_empty():
			return leader_name
		var lid: String = str(pole.get("leader_id", ""))
		var c: Dictionary = catalog.get_country(lid)
		if not c.is_empty():
			return str(c.get("name", lid.to_upper()))
	return "Polo Alfa" if bloc_id == "pole_alpha" else "Polo Beta"


func get_bloc_display_name(bloc_id: String, catalog: RefCounted) -> String:
	match bloc_id:
		"allies":
			return "Bloco Aliado"
		"axis":
			return "Bloco do Eixo"
		"comintern":
			return "Bloco Oriental"
		"sovereign_league":
			return "Liga Soberana do Sul"
		"pacific_empire":
			return "Império do Pacífico"
		"pole_alpha":
			return "Polo %s" % get_pole_leader_name("pole_alpha", catalog)
		"pole_beta":
			return "Polo %s" % get_pole_leader_name("pole_beta", catalog)
		_:
			return "Não-Alinhado"


func get_total_tanks_in_service() -> int:
	return get_total_units_in_service("tank")


func get_total_units_in_service(vehicle_type: String = "") -> int:
	var total: int = 0
	for bp_var: Variant in blueprints:
		var bp: Dictionary = bp_var as Dictionary
		if not vehicle_type.is_empty() and str(bp.get("vehicle_type", "tank")) != vehicle_type:
			continue
		total += int(bp.get("units_in_service", 0))
	return total


func get_total_assigned_divisions() -> int:
	var total: int = 0
	for f_var: Variant in fronts:
		var front: Dictionary = f_var as Dictionary
		if str(front.get("status", "")) == "active":
			total += int(front.get("player_divisions_assigned", 0))
	return total


func get_free_divisions() -> int:
	var total_divs: int = int(nation.get("divisions", 0))
	return maxi(0, total_divs - get_total_assigned_divisions())


func get_active_fronts_count() -> int:
	var count: int = 0
	for f_var: Variant in fronts:
		var front: Dictionary = f_var as Dictionary
		if str(front.get("status", "")) == "active":
			count += 1
	return count


func get_min_cabinet_loyalty() -> float:
	var min_val: float = 100.0
	for ministry: String in cabinet.keys():
		var slot: Dictionary = cabinet[ministry] as Dictionary
		var loy: float = float(slot.get("current_loyalty", 100.0))
		if loy < min_val:
			min_val = loy
	return min_val


func get_avg_cabinet_loyalty() -> float:
	if cabinet.is_empty():
		return 70.0
	var sum_val: float = 0.0
	var cnt: int = 0
	for ministry: String in cabinet.keys():
		var slot: Dictionary = cabinet[ministry] as Dictionary
		sum_val += float(slot.get("current_loyalty", 70.0))
		cnt += 1
	return (sum_val / float(cnt)) if cnt > 0 else 70.0


func get_unresolved_crises() -> Array:
	var list: Array = []
	for c_var: Variant in active_crises:
		var c: Dictionary = c_var as Dictionary
		if not bool(c.get("resolved", false)):
			list.append(c)
	return list


func get_date_label() -> String:
	return "%d T%d" % [year, quarter]


func get_week_label() -> String:
	return "SEM %02d/12" % clampi(current_week, 1, 12)


static func get_phase_meta(p_idx: int) -> Dictionary:
	var clamped: int = clampi(p_idx, 1, 6)
	return (PHASE_TABLE[clamped] as Dictionary).duplicate(true)


func get_phase_display_name() -> String:
	var meta: Dictionary = get_phase_meta(phase_index)
	return str(meta.get("name", "Fase %d" % phase_index))


func get_phase_short_label() -> String:
	var meta: Dictionary = get_phase_meta(phase_index)
	return str(meta.get("short_label", "FASE %d" % phase_index))


func apply_phase_setup(p_idx: int) -> void:
	var clamped: int = clampi(p_idx, 1, 6)
	var meta: Dictionary = get_phase_meta(clamped)
	phase_index = clamped
	phase_id = str(meta["id"])
	era = int(meta["era"])
	is_peace_phase = bool(meta["is_peace"])
	is_endgame_infinite = bool(meta["is_infinite"])
	max_turns_in_era = int(meta["max_turns"])
	turn = 1
	apply_phase_calendar_for_turn(1)


func apply_phase_calendar_for_turn(turn_num: int) -> void:
	var t_idx: int = maxi(0, turn_num - 1)
	var meta: Dictionary = get_phase_meta(phase_index)
	var s_yr: int = int(meta["start_year"])
	if phase_index == 3:
		# 1953..1989 across 48 turns (37 calendar years)
		year = s_yr + floori(float(t_idx * 37) / 48.0)
		quarter = (t_idx % 4) + 1
	elif phase_index == 4:
		# 1990..2024 across 44 turns (35 calendar years)
		year = s_yr + floori(float(t_idx * 35) / 44.0)
		quarter = (t_idx % 4) + 1
	else:
		# Quarterly progression (+1Q per turn) for Phases 1, 2, 5, and 6 (2035+ infinite)
		year = s_yr + floori(float(t_idx) / 4.0)
		quarter = (t_idx % 4) + 1


func to_dict() -> Dictionary:
	var unlocked_copy: Array = []
	for part_id: String in unlocked_part_ids:
		unlocked_copy.append(part_id)
	var mp_ids_copy: Array = []
	for mid: String in completed_megaproject_ids:
		mp_ids_copy.append(mid)
	return {
		"campaign_id": campaign_id,
		"seed": seed,
		"rng_state": rng_state,
		"difficulty_mode": difficulty_mode,
		"timeline_mode": timeline_mode,
		"active_alt_scenarios": active_alt_scenarios.duplicate(true),
		"alt_history_bulletins": alt_history_bulletins.duplicate(true),
		"ai_bilateral_relations": ai_bilateral_relations.duplicate(true),
		"phase_index": phase_index,
		"phase_id": phase_id,
		"is_peace_phase": is_peace_phase,
		"is_endgame_infinite": is_endgame_infinite,
		"era": era,
		"turn": turn,
		"current_week": current_week,
		"total_turns_elapsed": total_turns_elapsed,
		"year": year,
		"quarter": quarter,
		"max_turns_in_era": max_turns_in_era,
		"era_transition_ready": era_transition_ready,
		"victory_completed": victory_completed,
		"game_over": game_over,
		"ending_record": ending_record.duplicate(true) if typeof(ending_record) == TYPE_DICTIONARY else null,
		"achieved_victory_record": achieved_victory_record.duplicate(true) if typeof(achieved_victory_record) == TYPE_DICTIONARY else null,
		"global_tension": global_tension,
		"player_country_id": player_country_id,
		"player_bloc": player_bloc,
		"bloc_alignment_support": bloc_alignment_support.duplicate(true),
		"cold_war_poles": cold_war_poles.duplicate(true),
		"arms_race_index": arms_race_index,
		"espionage_level": espionage_level,
		"nuclear_clock": nuclear_clock,
		"nuclear_countdown": nuclear_countdown,
		"cyber_defense_level": cyber_defense_level,
		"era_history": era_history.duplicate(true),
		"campaign_promises": campaign_promises.duplicate(true),
		"diplomacy_rng_state": diplomacy_rng_state,
		"event_rng_state": event_rng_state,
		"active_diplomatic_mission": active_diplomatic_mission.duplicate(true) if typeof(active_diplomatic_mission) == TYPE_DICTIONARY else null,
		"last_diplomatic_outcome": last_diplomatic_outcome.duplicate(true) if typeof(last_diplomatic_outcome) == TYPE_DICTIONARY else null,
		"secret_pacts": secret_pacts.duplicate(true),
		"conquered_tributes": conquered_tributes.duplicate(true),
		"pending_random_event": pending_random_event.duplicate(true) if typeof(pending_random_event) == TYPE_DICTIONARY else null,
		"seen_random_event_ids": seen_random_event_ids.duplicate(true),
		"random_event_cooldown_weeks": random_event_cooldown_weeks,
		"pending_loan_repayments": pending_loan_repayments.duplicate(true),
		"pending_occupation_choice": pending_occupation_choice.duplicate(true) if typeof(pending_occupation_choice) == TYPE_DICTIONARY else null,
		"market_purchases_this_turn": market_purchases_this_turn.duplicate(true),
		"oil_industry_level": oil_industry_level,
		"player_invasions_launched": player_invasions_launched,
		"defensive_fronts_lost_in_era": defensive_fronts_lost_in_era,
		"collapse_streaks": collapse_streaks.duplicate(true),
		"active_megaproject": active_megaproject.duplicate(true) if typeof(active_megaproject) == TYPE_DICTIONARY else null,
		"paused_megaprojects": paused_megaprojects.duplicate(true),
		"completed_megaproject_ids": mp_ids_copy,
		"completed_megaproject_counts": completed_megaproject_counts.duplicate(true),
		"war_exhaustion_turns": war_exhaustion_turns,
		"anti_hegemony_coalition": anti_hegemony_coalition.duplicate(true),
		"turns_since_last_election": turns_since_last_election,
		"pending_midterm_election": pending_midterm_election,
		"pending_ai_sabotage_warning": pending_ai_sabotage_warning.duplicate(true) if typeof(pending_ai_sabotage_warning) == TYPE_DICTIONARY else null,
		"easy_reconstructions_used": easy_reconstructions_used,
		"memory_tags": memory_tags.duplicate(true),
		"memory_ledger": memory_ledger.duplicate(true),
		"seen_storylet_ids": seen_storylet_ids.duplicate(true),
		"completed_unique_storylet_ids": completed_unique_storylet_ids.duplicate(true),
		"pending_storylet": pending_storylet.duplicate(true) if typeof(pending_storylet) == TYPE_DICTIONARY else null,
		"storylet_cooldown_turns": storylet_cooldown_turns,
		"campaign_heat": campaign_heat,
		"comfortable_streak_turns": comfortable_streak_turns,
		"faustian_cooldown_turns": faustian_cooldown_turns,
		"alt_bulletin_acknowledged": alt_bulletin_acknowledged,
		"active_flashpoint": active_flashpoint.duplicate(true) if typeof(active_flashpoint) == TYPE_DICTIONARY else null,
		"pending_clarification_dispatch": pending_clarification_dispatch.duplicate(true) if typeof(pending_clarification_dispatch) == TYPE_DICTIONARY else null,
		"flashpoint_cooldown_turns": flashpoint_cooldown_turns,
		"clarification_cooldown_turns": clarification_cooldown_turns,
		"active_inbound_diplomatic_mission": active_inbound_diplomatic_mission.duplicate(true) if typeof(active_inbound_diplomatic_mission) == TYPE_DICTIONARY else null,
		"pending_inbound_dilemma": pending_inbound_dilemma.duplicate(true) if typeof(pending_inbound_dilemma) == TYPE_DICTIONARY else null,
		"inbound_mission_cooldown_weeks": inbound_mission_cooldown_weeks,
		"embargoed_by_countries": embargoed_by_countries.duplicate(true),
		"mastery_level": mastery_level,
		"active_legacy_dossier_id": active_legacy_dossier_id,
		"weekly_challenge_meta": weekly_challenge_meta.duplicate(true) if typeof(weekly_challenge_meta) == TYPE_DICTIONARY else null,
		"nation": nation.duplicate(true),
		"budget": budget.duplicate(true),
		"cabinet": cabinet.duplicate(true),
		"unlocked_part_ids": unlocked_copy,
		"blueprints": blueprints.duplicate(true),
		"production_queue": production_queue.duplicate(true),
		"auto_production_rules": auto_production_rules.duplicate(true),
		"auto_recruit_config": auto_recruit_config.duplicate(true),
		"active_warnings": active_warnings.duplicate(true),
		"active_crises": active_crises.duplicate(true),
		"crisis_cooldowns": crisis_cooldowns.duplicate(true),
		"fronts": fronts.duplicate(true),
		"ai_wars": ai_wars.duplicate(true),
		"ai_nations": ai_nations.duplicate(true),
		"era_legacy": era_legacy.duplicate(true) if typeof(era_legacy) == TYPE_DICTIONARY else null,
		"last_turn_report": last_turn_report.duplicate(true) if typeof(last_turn_report) == TYPE_DICTIONARY else null,
		"pending_diplomatic_cooling": pending_diplomatic_cooling,
		"next_blueprint_seq": next_blueprint_seq,
		"next_order_seq": next_order_seq,
		"next_front_seq": next_front_seq,
		"next_ai_war_seq": next_ai_war_seq,
		"military_access_authorizations": military_access_authorizations.duplicate(true),
		"next_access_seq": next_access_seq
	}


static func sanitize_display_name(raw_name: String, max_len: int = 32) -> String:
	var cleaned: String = ""
	var trimmed: String = raw_name.strip_edges()
	for i: int in range(trimmed.length()):
		var code: int = trimmed.unicode_at(i)
		if code >= 32 and code != 127:
			cleaned += trimmed.substr(i, 1)
		if cleaned.length() >= max_len:
			break
	return cleaned.strip_edges()


static func _safe_float(raw_v: Variant, fallback: float, min_v: float, max_v: float) -> float:
	if typeof(raw_v) != TYPE_FLOAT and typeof(raw_v) != TYPE_INT:
		return clampf(fallback, min_v, max_v)
	var f: float = float(raw_v)
	if not is_finite(f):
		return clampf(fallback, min_v, max_v)
	return clampf(f, min_v, max_v)


static func from_dict(data: Dictionary) -> RefCounted:
	var gs: RefCounted = new()
	gs.campaign_id = sanitize_display_name(str(data.get("campaign_id", "")), 64)
	gs.seed = int(data.get("seed", 193801))
	gs.rng_state = int(data.get("rng_state", gs.seed))
	gs.difficulty_mode = DifficultyConfigScript.normalize_mode(str(data.get("difficulty_mode", "medium")))
	gs.timeline_mode = AlternateHistoryDirectorScript.normalize_timeline(str(data.get("timeline_mode", "historical")))
	gs.active_alt_scenarios = _dup_array(data.get("active_alt_scenarios", []))
	gs.alt_history_bulletins = _dup_array(data.get("alt_history_bulletins", []))
	gs.ai_bilateral_relations = (data.get("ai_bilateral_relations", {}) as Dictionary).duplicate(true)

	gs.era = clampi(int(data.get("era", 1)), 1, 3)
	var default_phase: int = 1 if gs.era == 1 else (3 if gs.era == 2 else 5)
	gs.phase_index = clampi(int(data.get("phase_index", default_phase)), 1, 6)
	var p_meta: Dictionary = get_phase_meta(gs.phase_index)
	gs.phase_id = str(data.get("phase_id", p_meta["id"]))
	gs.is_peace_phase = bool(data.get("is_peace_phase", p_meta["is_peace"]))
	gs.is_endgame_infinite = bool(data.get("is_endgame_infinite", p_meta["is_infinite"]))
	gs.era = clampi(int(data.get("era", int(p_meta["era"]))), 1, 3)
	gs.turn = maxi(1, int(data.get("turn", 1)))
	gs.current_week = clampi(int(data.get("current_week", 1)), 1, 12)
	gs.total_turns_elapsed = maxi(0, int(data.get("total_turns_elapsed", maxi(0, gs.turn - 1))))
	gs.year = clampi(int(data.get("year", 1938)), 1938, 9999)
	gs.quarter = clampi(int(data.get("quarter", 1)), 1, 4)
	var raw_max_t: int = int(data.get("max_turns_in_era", int(p_meta["max_turns"])))
	gs.max_turns_in_era = 0 if gs.is_endgame_infinite else clampi(raw_max_t, 1, 200)
	gs.era_transition_ready = bool(data.get("era_transition_ready", false))
	gs.victory_completed = bool(data.get("victory_completed", false))
	gs.game_over = bool(data.get("game_over", false))
	var end_var: Variant = data.get("ending_record", null)
	gs.ending_record = (end_var as Dictionary).duplicate(true) if typeof(end_var) == TYPE_DICTIONARY else null
	var ach_var: Variant = data.get("achieved_victory_record", null)
	gs.achieved_victory_record = (ach_var as Dictionary).duplicate(true) if typeof(ach_var) == TYPE_DICTIONARY else null
	gs.global_tension = _safe_float(data.get("global_tension", 38.0), 38.0, 0.0, 100.0)
	gs.player_country_id = str(data.get("player_country_id", ""))
	gs.player_bloc = str(data.get("player_bloc", "non_aligned"))
	var raw_bas: Dictionary = data.get("bloc_alignment_support", {}) as Dictionary
	gs.bloc_alignment_support = {
		"target_bloc": str(raw_bas.get("target_bloc", "")),
		"level": clampi(int(raw_bas.get("level", 0)), 0, 2)
	}
	gs.cold_war_poles = (data.get("cold_war_poles", {}) as Dictionary).duplicate(true)
	gs.nuclear_clock = _safe_float(data.get("nuclear_clock", 0.0), 0.0, 0.0, 100.0)
	gs.nuclear_countdown = clampi(int(data.get("nuclear_countdown", 0)), 0, 3)
	gs.arms_race_index = _safe_float(data.get("arms_race_index", 0.0), 0.0, 0.0, 100.0)
	gs.espionage_level = _safe_float(data.get("espionage_level", 20.0), 20.0, 0.0, 100.0)
	gs.cyber_defense_level = _safe_float(data.get("cyber_defense_level", 25.0), 25.0, 0.0, 100.0)
	gs.era_history = _dup_array(data.get("era_history", []))
	gs.campaign_promises = _dup_array(data.get("campaign_promises", []))
	gs.diplomacy_rng_state = int(data.get("diplomacy_rng_state", SeededRngScript.new(gs.seed + 7919).state))
	gs.event_rng_state = int(data.get("event_rng_state", SeededRngScript.new(gs.seed + 42427).state))

	var adm_var: Variant = data.get("active_diplomatic_mission", null)
	gs.active_diplomatic_mission = (adm_var as Dictionary).duplicate(true) if typeof(adm_var) == TYPE_DICTIONARY else null
	var ldo_var: Variant = data.get("last_diplomatic_outcome", null)
	gs.last_diplomatic_outcome = (ldo_var as Dictionary).duplicate(true) if typeof(ldo_var) == TYPE_DICTIONARY else null
	gs.secret_pacts = (data.get("secret_pacts", {}) as Dictionary).duplicate(true)
	gs.conquered_tributes = (data.get("conquered_tributes", {}) as Dictionary).duplicate(true)
	gs.military_access_authorizations = _dup_array(data.get("military_access_authorizations", []))
	gs.next_access_seq = maxi(1, int(data.get("next_access_seq", 1)))

	var pre_var: Variant = data.get("pending_random_event", null)
	gs.pending_random_event = (pre_var as Dictionary).duplicate(true) if typeof(pre_var) == TYPE_DICTIONARY else null
	gs.seen_random_event_ids = _dup_array(data.get("seen_random_event_ids", []))
	gs.random_event_cooldown_weeks = clampi(int(data.get("random_event_cooldown_weeks", 4)), 0, 52)
	gs.pending_loan_repayments = _dup_array(data.get("pending_loan_repayments", []))
	var poc_var: Variant = data.get("pending_occupation_choice", null)
	gs.pending_occupation_choice = (poc_var as Dictionary).duplicate(true) if typeof(poc_var) == TYPE_DICTIONARY else null
	gs.market_purchases_this_turn = (data.get("market_purchases_this_turn", {}) as Dictionary).duplicate(true)
	gs.oil_industry_level = clampi(int(data.get("oil_industry_level", 0)), 0, 3)
	gs.player_invasions_launched = maxi(0, int(data.get("player_invasions_launched", 0)))
	gs.defensive_fronts_lost_in_era = maxi(0, int(data.get("defensive_fronts_lost_in_era", 0)))
	var raw_streaks: Dictionary = data.get("collapse_streaks", {}) as Dictionary
	gs.collapse_streaks = {
		"low_approval": maxi(0, int(raw_streaks.get("low_approval", 0))),
		"low_loyalty": maxi(0, int(raw_streaks.get("low_loyalty", 0))),
		"bankruptcy": maxi(0, int(raw_streaks.get("bankruptcy", 0)))
	}
	var amp_var: Variant = data.get("active_megaproject", null)
	gs.active_megaproject = (amp_var as Dictionary).duplicate(true) if typeof(amp_var) == TYPE_DICTIONARY else null
	gs.paused_megaprojects = (data.get("paused_megaprojects", {}) as Dictionary).duplicate(true)
	gs.completed_megaproject_ids.clear()
	var raw_cmp: Variant = data.get("completed_megaproject_ids", [])
	if typeof(raw_cmp) == TYPE_ARRAY:
		for cmp_item: Variant in (raw_cmp as Array):
			gs.completed_megaproject_ids.append(str(cmp_item))
	gs.completed_megaproject_counts = (data.get("completed_megaproject_counts", {}) as Dictionary).duplicate(true)
	for cmp_id: String in gs.completed_megaproject_ids:
		if not gs.completed_megaproject_counts.has(cmp_id):
			gs.completed_megaproject_counts[cmp_id] = 1
	gs.war_exhaustion_turns = maxi(0, int(data.get("war_exhaustion_turns", 0)))
	var raw_coal: Variant = data.get("anti_hegemony_coalition", {})
	var coal_d: Dictionary = (raw_coal as Dictionary) if typeof(raw_coal) == TYPE_DICTIONARY else {}
	gs.anti_hegemony_coalition = {
		"active": bool(coal_d.get("active", false)),
		"members": _dup_array(coal_d.get("members", [])),
		"calm_turns": maxi(0, int(coal_d.get("calm_turns", 0)))
	}
	gs.turns_since_last_election = maxi(0, int(data.get("turns_since_last_election", 0)))
	gs.pending_midterm_election = bool(data.get("pending_midterm_election", false))
	var sab_var: Variant = data.get("pending_ai_sabotage_warning", null)
	gs.pending_ai_sabotage_warning = (sab_var as Dictionary).duplicate(true) if typeof(sab_var) == TYPE_DICTIONARY else null
	gs.easy_reconstructions_used = maxi(0, int(data.get("easy_reconstructions_used", 0)))

	gs.memory_tags = _dup_array(data.get("memory_tags", []))
	gs.memory_ledger = (data.get("memory_ledger", {}) as Dictionary).duplicate(true)
	gs.seen_storylet_ids = _dup_array(data.get("seen_storylet_ids", []))
	gs.completed_unique_storylet_ids = _dup_array(data.get("completed_unique_storylet_ids", []))
	var pst_var: Variant = data.get("pending_storylet", null)
	gs.pending_storylet = (pst_var as Dictionary).duplicate(true) if typeof(pst_var) == TYPE_DICTIONARY else null
	gs.storylet_cooldown_turns = maxi(0, int(data.get("storylet_cooldown_turns", 1)))
	gs.campaign_heat = _safe_float(data.get("campaign_heat", 20.0), 20.0, 0.0, 100.0)
	gs.comfortable_streak_turns = maxi(0, int(data.get("comfortable_streak_turns", 0)))
	gs.faustian_cooldown_turns = maxi(0, int(data.get("faustian_cooldown_turns", 0)))
	gs.alt_bulletin_acknowledged = bool(data.get("alt_bulletin_acknowledged", false))
	var afp_var: Variant = data.get("active_flashpoint", null)
	gs.active_flashpoint = (afp_var as Dictionary).duplicate(true) if typeof(afp_var) == TYPE_DICTIONARY else null
	var pcd_var: Variant = data.get("pending_clarification_dispatch", null)
	gs.pending_clarification_dispatch = (pcd_var as Dictionary).duplicate(true) if typeof(pcd_var) == TYPE_DICTIONARY else null
	gs.flashpoint_cooldown_turns = maxi(0, int(data.get("flashpoint_cooldown_turns", 2)))
	gs.clarification_cooldown_turns = maxi(0, int(data.get("clarification_cooldown_turns", 3)))
	var aim_var: Variant = data.get("active_inbound_diplomatic_mission", null)
	gs.active_inbound_diplomatic_mission = (aim_var as Dictionary).duplicate(true) if typeof(aim_var) == TYPE_DICTIONARY else null
	var pid_var: Variant = data.get("pending_inbound_dilemma", null)
	gs.pending_inbound_dilemma = (pid_var as Dictionary).duplicate(true) if typeof(pid_var) == TYPE_DICTIONARY else null
	gs.inbound_mission_cooldown_weeks = maxi(0, int(data.get("inbound_mission_cooldown_weeks", 8)))
	gs.embargoed_by_countries = (data.get("embargoed_by_countries", {}) as Dictionary).duplicate(true)
	gs.mastery_level = clampi(int(data.get("mastery_level", 0)), 0, DifficultyConfigScript.MAX_MASTERY_LEVEL)
	gs.active_legacy_dossier_id = str(data.get("active_legacy_dossier_id", ""))
	var wcm_var: Variant = data.get("weekly_challenge_meta", null)
	gs.weekly_challenge_meta = (wcm_var as Dictionary).duplicate(true) if typeof(wcm_var) == TYPE_DICTIONARY else null

	gs.nation = (data.get("nation", {}) as Dictionary).duplicate(true)
	gs.nation["treasury"] = _safe_float(gs.nation.get("treasury", 100.0), 100.0, -99999.0, 999999.0)
	gs.nation["approval"] = _safe_float(gs.nation.get("approval", 60.0), 60.0, 0.0, 100.0)
	gs.nation["industry"] = _safe_float(gs.nation.get("industry", 40.0), 40.0, 0.0, 100.0)
	gs.nation["health"] = _safe_float(gs.nation.get("health", 50.0), 50.0, 0.0, 100.0)
	gs.nation["sanitation"] = _safe_float(gs.nation.get("sanitation", 50.0), 50.0, 0.0, 100.0)
	gs.nation["research"] = _safe_float(gs.nation.get("research", 35.0), 35.0, 0.0, 100.0)
	gs.nation["research_points"] = _safe_float(gs.nation.get("research_points", 20.0), 20.0, 0.0, 99999.0)
	gs.nation["population_index"] = _safe_float(gs.nation.get("population_index", 50.0), 50.0, 0.0, 100.0)
	gs.nation["divisions"] = clampi(int(gs.nation.get("divisions", 4)), 0, 999)
	var stock_d: Dictionary = (gs.nation.get("stockpile", {}) as Dictionary).duplicate(true)
	stock_d["ore"] = _safe_float(stock_d.get("ore", 0.0), 0.0, 0.0, 99999.0)
	stock_d["oil"] = _safe_float(stock_d.get("oil", 0.0), 0.0, 0.0, 99999.0)
	stock_d["food"] = _safe_float(stock_d.get("food", 0.0), 0.0, 0.0, 99999.0)
	gs.nation["stockpile"] = stock_d
	var is_c_loaded: bool = bool(gs.nation.get("is_coastal", gs.player_country_id != "che" and gs.player_country_id != "bol"))
	MilitaryOobSystemScript.ensure_nation_oob(gs.nation, gs.player_country_id, "story_mode", is_c_loaded, {}, [], true, gs.era)

	# Sanitize budget so 4 sectors are always valid ints summing to exactly 100%
	var raw_bud: Dictionary = (data.get("budget", {}) as Dictionary).duplicate(true)
	var b_def: int = clampi(int(raw_bud.get("defense", 25)), 5, 70)
	var b_ind: int = clampi(int(raw_bud.get("industry", 25)), 5, 70)
	var b_hlt: int = clampi(int(raw_bud.get("health", 25)), 5, 70)
	var b_sci: int = clampi(int(raw_bud.get("science", 25)), 5, 70)
	var b_sum: int = b_def + b_ind + b_hlt + b_sci
	if b_sum != 100:
		var diff: int = 100 - b_sum
		b_ind = clampi(b_ind + diff, 5, 70)
		var rem: int = 100 - (b_def + b_ind + b_hlt + b_sci)
		if rem != 0:
			b_def = 25
			b_ind = 25
			b_hlt = 25
			b_sci = 25
	gs.budget = {
		"defense": b_def,
		"industry": b_ind,
		"health": b_hlt,
		"science": b_sci,
		"spending_rate": _safe_float(raw_bud.get("spending_rate", 1.0), 1.0, 0.85, 1.25)
	}

	gs.cabinet = (data.get("cabinet", {}) as Dictionary).duplicate(true)
	for m_key: String in gs.cabinet.keys():
		var m_slot: Dictionary = gs.cabinet[m_key] as Dictionary
		if m_slot.has("appointed_on_turn"):
			m_slot["appointed_on_turn"] = maxi(1, int(m_slot["appointed_on_turn"]))
		if m_slot.has("current_loyalty"):
			m_slot["current_loyalty"] = _safe_float(m_slot["current_loyalty"], 70.0, 0.0, 100.0)
		gs.cabinet[m_key] = m_slot

	gs.unlocked_part_ids.clear()
	var raw_unlocked: Variant = data.get("unlocked_part_ids", [])
	if typeof(raw_unlocked) == TYPE_ARRAY:
		for item: Variant in (raw_unlocked as Array):
			gs.unlocked_part_ids.append(str(item))
	HelicopterProgramScript.grant_starter_parts(gs.unlocked_part_ids)

	gs.blueprints = _dup_array(data.get("blueprints", []))
	for i: int in range(gs.blueprints.size()):
		var bp: Dictionary = gs.blueprints[i] as Dictionary
		bp["name"] = sanitize_display_name(str(bp.get("name", "Modelo")), 32)
		bp["created_turn"] = maxi(1, int(bp.get("created_turn", 1)))
		bp["era_designed"] = clampi(int(bp.get("era_designed", 1)), 1, 3)
		bp["units_in_service"] = maxi(0, int(bp.get("units_in_service", 0)))
		bp["archived"] = bool(bp.get("archived", false))
		gs.blueprints[i] = bp

	gs.production_queue = _dup_array(data.get("production_queue", []))
	for j: int in range(gs.production_queue.size()):
		var pq: Dictionary = gs.production_queue[j] as Dictionary
		pq["paused"] = bool(pq.get("paused", false))
		gs.production_queue[j] = pq

	gs.auto_production_rules = []
	var enabled_rules_cnt: int = 0
	for r_v: Variant in _dup_array(data.get("auto_production_rules", [])):
		if typeof(r_v) != TYPE_DICTIONARY:
			continue
		var r: Dictionary = r_v as Dictionary
		var r_bp_id: String = str(r.get("blueprint_id", ""))
		if r_bp_id.is_empty():
			continue
		var r_en: bool = bool(r.get("enabled", false))
		if r_en:
			if enabled_rules_cnt >= 4:
				r_en = false
			else:
				enabled_rules_cnt += 1
		var r_cad: String = "weekly" if str(r.get("cadence", "quarterly")) == "weekly" else "quarterly"
		gs.auto_production_rules.append({
			"blueprint_id": r_bp_id,
			"enabled": r_en,
			"cadence": r_cad,
			"quantity": clampi(int(r.get("quantity", 1)), 1, 4)
		})

	var raw_ar: Variant = data.get("auto_recruit_config", {})
	var ar_d: Dictionary = (raw_ar as Dictionary) if typeof(raw_ar) == TYPE_DICTIONARY else {}
	gs.auto_recruit_config = {
		"enabled": bool(ar_d.get("enabled", false)),
		"target_divisions": clampi(int(ar_d.get("target_divisions", 12)), 2, 60),
		"min_treasury_reserve": _safe_float(ar_d.get("min_treasury_reserve", 40.0), 40.0, 20.0, 400.0)
	}
	gs.active_warnings = _dup_array(data.get("active_warnings", []))
	gs.active_crises = _dup_array(data.get("active_crises", []))
	gs.crisis_cooldowns = (data.get("crisis_cooldowns", {}) as Dictionary).duplicate(true)
	gs.fronts = _dup_array(data.get("fronts", []))
	gs.ai_wars = _dup_array(data.get("ai_wars", []))
	gs.ai_nations = (data.get("ai_nations", {}) as Dictionary).duplicate(true)
	for ai_k: String in gs.ai_nations.keys():
		var ai_entry: Dictionary = (gs.ai_nations[ai_k] as Dictionary).duplicate(true)
		if not ai_entry.has("weapon_tier"):
			ai_entry["weapon_tier"] = gs.era
		gs.ai_nations[ai_k] = ai_entry

	var legacy_var: Variant = data.get("era_legacy", null)
	gs.era_legacy = (legacy_var as Dictionary).duplicate(true) if typeof(legacy_var) == TYPE_DICTIONARY else null

	var report_var: Variant = data.get("last_turn_report", null)
	gs.last_turn_report = (report_var as Dictionary).duplicate(true) if typeof(report_var) == TYPE_DICTIONARY else null

	gs.pending_diplomatic_cooling = _safe_float(data.get("pending_diplomatic_cooling", 0.0), 0.0, 0.0, 50.0)
	gs.next_blueprint_seq = maxi(1, int(data.get("next_blueprint_seq", 1)))
	gs.next_order_seq = maxi(1, int(data.get("next_order_seq", 1)))
	gs.next_front_seq = maxi(1, int(data.get("next_front_seq", 1)))
	gs.next_ai_war_seq = maxi(1, int(data.get("next_ai_war_seq", 1)))
	return gs


static func _dup_array(value: Variant) -> Array:
	if typeof(value) == TYPE_ARRAY:
		return (value as Array).duplicate(true)
	return []
