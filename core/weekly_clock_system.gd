class_name WeeklyClockSystem
extends RefCounted
## Relógio Contínuo Semanal Híbrido (Pausa / 1x / 5x / 10x):
## - Cada Turno Trimestral equivale a 12 Semanas (3 meses).
## - O jogador pode avançar semana a semana assistindo ao mundo vivo (ataques em tempo real, guerras IA×IA, missões, eventos orgânicos)
##   OU clicar em "AVANÇAR TURNO" a qualquer instante para saltar direto ao fim do trimestre.

const SeededRngScript = preload("res://core/seeded_rng.gd")
const CurrencyFormatterScript = preload("res://core/currency_formatter.gd")
const TurnEngineScript = preload("res://core/turn_engine.gd")
const BlocAIScript = preload("res://core/bloc_ai.gd")
const CabinetSystemScript = preload("res://core/cabinet_system.gd")
const CombatResolverScript = preload("res://core/combat_resolver.gd")
const DiplomacySystemScript = preload("res://core/diplomacy_system.gd")
const RandomEventSystemScript = preload("res://core/random_event_system.gd")
const NeutralityFlashpointsScript = preload("res://core/neutrality_flashpoints.gd")
const ProductionPlannerScript = preload("res://core/production_planner.gd")
const SaveManagerScript = preload("res://core/save_manager.gd")

const WEEKS_PER_QUARTER: int = 12

const SPEED_PAUSED: int = 0
const SPEED_1X: int = 1
const SPEED_5X: int = 5
const SPEED_10X: int = 10


static func cycle_speed(current_speed: int) -> int:
	match current_speed:
		SPEED_PAUSED:
			return SPEED_1X
		SPEED_1X:
			return SPEED_5X
		SPEED_5X:
			return SPEED_10X
		_:
			return SPEED_PAUSED


static func cycle_active_speed(current_active_speed: int) -> int:
	match current_active_speed:
		SPEED_1X:
			return SPEED_5X
		SPEED_5X:
			return SPEED_10X
		_:
			return SPEED_1X


static func get_speed_short_label(speed_mode: int) -> String:
	match speed_mode:
		SPEED_5X:
			return "5x"
		SPEED_10X:
			return "10x"
		_:
			return "1x"


static func get_speed_label(speed_mode: int) -> String:
	match speed_mode:
		SPEED_1X:
			return "1x"
		SPEED_5X:
			return "5x"
		SPEED_10X:
			return "10x"
		_:
			return "PAUSA"


static func get_seconds_per_week(speed_mode: int) -> float:
	match speed_mode:
		SPEED_1X:
			return 1.35
		SPEED_5X:
			return 0.27
		SPEED_10X:
			return 0.135
		_:
			return 999999.0


static func get_map_animation_scale(speed_mode: int) -> float:
	match speed_mode:
		SPEED_PAUSED:
			return 0.20
		SPEED_1X:
			return 1.0
		SPEED_5X:
			return 3.2
		SPEED_10X:
			return 6.0
		_:
			return 1.0


static func tick(
	state: RefCounted,
	catalog: RefCounted,
	accum_sec: float,
	delta_sec: float,
	speed_mode: int,
	autosave_enabled: bool = true,
	autosave_path: String = SaveManagerScript.DEFAULT_SAVE_PATH
) -> Dictionary:
	if state == null or speed_mode <= SPEED_PAUSED or delta_sec <= 0.0:
		return {"accum_sec": accum_sec, "weeks_advanced": 0, "quarter_completed": false, "events": []}

	if _is_clock_blocked_by_modal(state):
		return {"accum_sec": 0.0, "weeks_advanced": 0, "quarter_completed": false, "events": []}

	var step_sec: float = get_seconds_per_week(speed_mode)
	var rem: float = accum_sec + delta_sec
	var weeks_adv: int = 0
	var q_completed: bool = false
	var events: Array = []
	var last_tr: Dictionary = {}

	var safety: int = 0
	while rem >= step_sec and safety < 4:
		rem -= step_sec
		safety += 1
		var w_res: Dictionary = advance_one_week(state, catalog, autosave_enabled, -1.0, autosave_path)
		weeks_adv += 1
		for ev_var: Variant in (w_res.get("events", []) as Array):
			events.append(str(ev_var))
		if bool(w_res.get("quarter_completed", false)):
			q_completed = true
			last_tr = w_res.get("turn_result", {}) as Dictionary
		if _is_clock_blocked_by_modal(state):
			rem = 0.0
			break

	return {
		"accum_sec": rem,
		"weeks_advanced": weeks_adv,
		"quarter_completed": q_completed,
		"events": events,
		"last_turn_result": last_tr
	}


static func _is_clock_blocked_by_modal(state: RefCounted) -> bool:
	if state.game_over or state.victory_completed or state.era_transition_ready or state.pending_midterm_election:
		return true
	if not state.get_unresolved_crises().is_empty():
		return true
	if typeof(state.pending_random_event) == TYPE_DICTIONARY:
		return true
	if typeof(state.pending_storylet) == TYPE_DICTIONARY:
		return true
	if typeof(state.pending_inbound_dilemma) == TYPE_DICTIONARY:
		return true
	if typeof(state.pending_clarification_dispatch) == TYPE_DICTIONARY:
		return true
	if typeof(state.active_flashpoint) == TYPE_DICTIONARY:
		var fp_d: Dictionary = state.active_flashpoint as Dictionary
		if str(fp_d.get("phase", "")) == "awaiting_decision":
			return true
	if typeof(state.pending_occupation_choice) == TYPE_DICTIONARY:
		return true
	return false


static func advance_one_week(
	state: RefCounted,
	catalog: RefCounted,
	autosave_enabled: bool = true,
	forced_attack_roll: float = -1.0,
	autosave_path: String = SaveManagerScript.DEFAULT_SAVE_PATH
) -> Dictionary:
	var events: Array[String] = []
	var rng: RefCounted = SeededRngScript.new(state.diplomacy_rng_state)

	if state.current_week < WEEKS_PER_QUARTER:
		state.current_week += 1
		state.random_event_cooldown_weeks = maxi(0, state.random_event_cooldown_weeks - 1)
		state.inbound_mission_cooldown_weeks = maxi(0, state.inbound_mission_cooldown_weeks - 1)
		var wk: int = state.current_week

		# 0. AI-Initiated Inbound Diplomatic Flight (Week 3 or Week 11 when cooldown elapsed)
		if (wk == 3 or wk == 11) and forced_attack_roll < 0.0 and not _is_clock_blocked_by_modal(state):
			var inb_res: Dictionary = DiplomacySystemScript.try_start_inbound_ai_mission(state, catalog, "", false)
			if bool(inb_res.get("ok", false)):
				var inb_m: Dictionary = inb_res.get("mission", {}) as Dictionary
				events.append("MISSÃO DIPLOMÁTICA ESTRANGEIRA: Aeronave de %s a caminho da capital!" % str(inb_m.get("sender_name", "Potência")))

		# 1. Mid-quarter AI-vs-AI live skirmishes & war outbreaks + weekly auto-production (Week 4 and Week 8)
		if wk == 4 or wk == 8:
			var w_evs: Array = BlocAIScript.process_ai_wars_step(state, catalog, rng, 0.30)
			for we_v: Variant in w_evs:
				events.append(str(we_v))
			for auto_ev: String in ProductionPlannerScript.process_auto_production(state, catalog, "weekly"):
				events.append(auto_ev)

		# 1B. Weekly Active Battlefront Progression (every 2 weeks when fronts are fighting!)
		if (wk % 2) == 0 and state.get_active_fronts_count() > 0:
			var has_engaged: bool = false
			for f_chk_v: Variant in state.fronts:
				var f_chk: Dictionary = f_chk_v as Dictionary
				if str(f_chk.get("status", "")) == "active" and (int(f_chk.get("player_divisions_assigned", 0)) > 0 or bool(f_chk.get("offensive_launched", false))):
					has_engaged = true
					break
			if has_engaged:
				var wk_mults: Dictionary = CabinetSystemScript.compute_multipliers(state, catalog)
				var stock_w: Dictionary = state.nation.get("stockpile", {}) as Dictionary
				var wk_supply: float = 1.0 if (float(stock_w.get("oil", 0.0)) >= 2.0 and float(stock_w.get("food", 0.0)) >= 4.0) else 0.65
				var wk_reports: Array = CombatResolverScript.resolve_fronts(state, wk_mults, wk_supply, rng, 0.20, true)
				for wr_v: Variant in wk_reports:
					var wr: Dictionary = wr_v as Dictionary
					var st_w: String = str(wr.get("status", "active"))
					if st_w == "won":
						events.append("VITÓRIA NA FRENTE: %s conquistada na Semana %02d/12!" % [str(wr.get("front_name", "Frente")), wk])
					elif st_w == "lost":
						events.append("FRENTE ROMPIDA: %s perdida na Semana %02d/12!" % [str(wr.get("front_name", "Frente")), wk])
					elif absf(float(wr.get("delta_progress", 0.0))) >= 0.5:
						events.append("FRENTE %s: %s%% (Progresso %.0f%%)" % [
							str(wr.get("front_name", "Frente")),
							CurrencyFormatterScript.dec(float(wr.get("delta_progress", 0.0)), true),
							float(wr.get("progress", 0.0))
						])

		# 2. Organic Random Event or Bilateral Diplomatic Dilemma (Week 5 or Week 9, even when stable!)
		if (wk == 5 or wk == 9) and forced_attack_roll < 0.0:
			var organic_ev: Dictionary = RandomEventSystemScript.try_trigger_organic_event(state, catalog, false)
			if not organic_ev.is_empty():
				events.append("%s: %s" % [
					RandomEventSystemScript.get_family_badge_pt(str(organic_ev.get("family", ""))),
					str(organic_ev.get("title", "Evento Nacional"))
				])

		# 2B. Neutrality Flashpoint on Week 7 when non-aligned and world tension is burning
		if wk == 7 and forced_attack_roll < 0.0 and state.player_bloc == "non_aligned" and not state.is_peace_phase and not _is_clock_blocked_by_modal(state):
			var fp_ev: Dictionary = NeutralityFlashpointsScript.try_trigger_flashpoint(state, catalog)
			if not fp_ev.is_empty():
				events.append("INCIDENTE DE NEUTRALIDADE: %s!" % str(fp_ev.get("title", "Alerta Estratégico")))

		# 3. Mid-quarter Surprise Hostile Attack against Player (Week 6 or Week 10 — only happens in real-time weekly flow!)
		if (wk == 6 or wk == 10) and not state.is_peace_phase and state.get_active_fronts_count() < 2:
			var attack_tension_min: float = 58.0 if state.era == 1 else (78.0 if state.era == 2 else 62.0)
			if state.global_tension >= attack_tension_min or forced_attack_roll >= 0.0:
				var attacker_id: String = _pick_mid_turn_attacker(state)
				if not attacker_id.is_empty():
					var prob: float = clampf(0.18 + (state.global_tension - 50.0) * 0.008, 0.14, 0.55)
					var roll_v: float = forced_attack_roll if forced_attack_roll >= 0.0 else rng.next_float()
					if roll_v < prob:
						var new_front: Dictionary = BlocAIScript.open_front(state, catalog, attacker_id)
						var att_name: String = str(catalog.get_country(attacker_id).get("name", attacker_id.to_upper()))
						var def_aid: Dictionary = DiplomacySystemScript.apply_allied_defense_on_attack(state, catalog)
						var ally_suffix: String = ""
						if int(def_aid.get("ally_count", 0)) > 0:
							ally_suffix = " · Aliados enviaram escolta e suprimentos de defesa!"
						events.append("ATAQUE NA SEMANA %02d/12: %s abriu %s!%s" % [
							wk,
							att_name,
							str(new_front.get("name", "frente")),
							ally_suffix
						])

		state.diplomacy_rng_state = rng.state
		return {
			"ok": true,
			"quarter_completed": false,
			"week": state.current_week,
			"events": events
		}

	state.diplomacy_rng_state = rng.state
	var t_res: Dictionary = TurnEngineScript.advance_turn(state, catalog, autosave_enabled, autosave_path)
	state.current_week = 1
	if bool(t_res.get("ok", false)) and typeof(t_res.get("report", null)) == TYPE_DICTIONARY:
		var rep: Dictionary = t_res["report"] as Dictionary
		var bloc_rep: Dictionary = rep.get("bloc_ai", {}) as Dictionary
		for aw_ev: Variant in (bloc_rep.get("ai_war_events", []) as Array):
			events.append(str(aw_ev))
		for nw_v: Variant in (rep.get("defeat_warnings", []) as Array):
			if str(nw_v).contains("NUCLEAR"):
				events.append(str(nw_v))
		for of_v: Variant in (bloc_rep.get("opened_fronts", []) as Array):
			var of_d: Dictionary = of_v as Dictionary
			events.append("Nova frente aberta no fechamento do trimestre: %s!" % str(of_d.get("name", "Frente")))

	return {
		"ok": bool(t_res.get("ok", false)),
		"quarter_completed": true,
		"week": state.current_week,
		"turn_result": t_res,
		"events": events
	}


static func _pick_mid_turn_attacker(state: RefCounted) -> String:
	var best_id: String = ""
	var lowest_rel: float = -35.0
	for cid: String in state.ai_nations.keys():
		if DiplomacySystemScript.has_active_front_against(state, cid):
			continue
		var ai: Dictionary = state.ai_nations[cid] as Dictionary
		var bloc_id: String = str(ai.get("bloc", "non_aligned"))
		if bloc_id == "non_aligned":
			continue
		if state.player_bloc != "non_aligned" and bloc_id == state.player_bloc:
			continue
		var rel: float = float(ai.get("relation_with_player", 0.0))
		if rel <= lowest_rel:
			lowest_rel = rel
			best_id = cid
	return best_id
